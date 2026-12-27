import { EmailVault } from './email-vault.mjs';
import { hashIdentifier } from './identifiers.mjs';

function iso(value) {
  if (!value) return null;
  return value instanceof Date ? value.toISOString() : new Date(value).toISOString();
}

function identifierHash(existingHash, rawValue, label, hash) {
  if (typeof existingHash === 'string' && existingHash.length > 0) return existingHash;
  if (typeof rawValue !== 'string' || rawValue.length === 0) {
    throw new Error(`${label} is missing`);
  }
  return hash(rawValue);
}

function entitlementFromRow(row) {
  if (!row) return null;
  return {
    id: row.id,
    emailHash: row.email_hash,
    displayName: row.display_name,
    kind: row.kind,
    status: row.status,
    stripeSessionId: row.stripe_session_id,
    stripeCustomerId: row.stripe_customer_id,
    stripePaymentIntentId: row.stripe_payment_intent_id,
    createdAt: iso(row.created_at),
    updatedAt: iso(row.updated_at),
  };
}

function organizationFromRow(row) {
  if (!row) return null;
  return {
    slug: row.slug,
    name: row.name,
    domain: row.domain,
    adminEmailHash: row.admin_email_hash,
    seatLimit: Number(row.seat_limit),
    status: row.status,
    stripeSessionId: row.stripe_session_id,
    stripePaymentIntentId: row.stripe_payment_intent_id,
    createdAt: iso(row.created_at),
    updatedAt: iso(row.updated_at),
  };
}

export class PostgresStore {
  constructor({ sql, encryptionKey }) {
    if (!sql?.query) throw new Error('Postgres query client is missing');
    this.sql = sql;
    this.vault = new EmailVault(encryptionKey);
    this.nextCleanupAt = 0;
  }

  async query(text, params = []) {
    return this.sql.query(text, params);
  }

  async cleanupExpired() {
    const now = Date.now();
    if (now < this.nextCleanupAt) return;
    this.nextCleanupAt = now + 5 * 60 * 1000;
    try {
      await this.query(`
        WITH expired_claims AS (
          DELETE FROM licensing_pending_organization_claims
          WHERE expires_at <= CURRENT_TIMESTAMP
          RETURNING 1
        ), expired_limits AS (
          DELETE FROM licensing_rate_limits
          WHERE expires_at <= CURRENT_TIMESTAMP
          RETURNING 1
        ), expired_webhooks AS (
          DELETE FROM licensing_webhook_events
          WHERE expires_at <= CURRENT_TIMESTAMP
          RETURNING 1
        )
        SELECT
          (SELECT COUNT(*) FROM expired_claims) AS claims,
          (SELECT COUNT(*) FROM expired_limits) AS limits,
          (SELECT COUNT(*) FROM expired_webhooks) AS webhooks
      `);
    } catch (error) {
      this.nextCleanupAt = 0;
      throw error;
    }
  }

  async putEntitlement(entitlement) {
    const emailHash = identifierHash(
      entitlement.emailHash,
      entitlement.email,
      'Entitlement email identity',
      (email) => this.vault.lookupHash(email),
    );
    if (!entitlement.displayName) throw new Error('Entitlement display name is missing');
    const [row] = await this.query(`
      INSERT INTO licensing_entitlements (
        id, email_hash, display_name, kind, status,
        stripe_session_id, stripe_customer_id, stripe_payment_intent_id,
        created_at, updated_at
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
      ON CONFLICT (id) DO UPDATE SET
        email_hash = EXCLUDED.email_hash,
        display_name = EXCLUDED.display_name,
        kind = EXCLUDED.kind,
        status = EXCLUDED.status,
        stripe_session_id = EXCLUDED.stripe_session_id,
        stripe_customer_id = EXCLUDED.stripe_customer_id,
        stripe_payment_intent_id = EXCLUDED.stripe_payment_intent_id,
        updated_at = EXCLUDED.updated_at
      RETURNING *
    `, [
      entitlement.id,
      emailHash,
      entitlement.displayName,
      entitlement.kind,
      entitlement.status,
      entitlement.stripeSessionId || null,
      entitlement.stripeCustomerId || null,
      entitlement.stripePaymentIntentId || null,
      entitlement.createdAt,
      entitlement.updatedAt,
    ]);
    return entitlementFromRow(row);
  }

  async recordGiftRefund(paymentIntent) {
    await this.query('INSERT INTO gift_refunds VALUES ($1) ON CONFLICT DO NOTHING', [paymentIntent]);
  }

  async getEntitlement(id) {
    const [row] = await this.query(
      'SELECT * FROM licensing_entitlements WHERE id = $1',
      [id],
    );
    return entitlementFromRow(row);
  }

  async findEntitlementByEmail(email) {
    const [row] = await this.query(`
      SELECT * FROM licensing_entitlements
      WHERE email_hash = $1
      ORDER BY (status = 'active') DESC, updated_at DESC
      LIMIT 1
    `, [this.vault.lookupHash(email)]);
    return entitlementFromRow(row);
  }

  async findEntitlementByStripeReference(reference) {
    if (!reference) return null;
    const [row] = await this.query(`
      SELECT * FROM licensing_entitlements
      WHERE stripe_session_id = $1 OR stripe_payment_intent_id = $1
      LIMIT 1
    `, [reference]);
    return entitlementFromRow(row);
  }

  async setEntitlementStatus(id, status) {
    const [row] = await this.query(`
      UPDATE licensing_entitlements
      SET status = $2, updated_at = CURRENT_TIMESTAMP
      WHERE id = $1
      RETURNING *
    `, [id, status]);
    return entitlementFromRow(row);
  }

  async putOrganization(organization) {
    const adminEmailHash = identifierHash(
      organization.adminEmailHash,
      organization.adminEmail,
      'Organization administrator identity',
      (email) => this.vault.lookupHash(email),
    );
    const [row] = await this.query(`
      INSERT INTO licensing_organizations (
        slug, name, domain, admin_email_hash, seat_limit, status,
        stripe_session_id, stripe_payment_intent_id, created_at, updated_at
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
      ON CONFLICT (slug) DO UPDATE SET
        name = EXCLUDED.name,
        domain = EXCLUDED.domain,
        admin_email_hash = EXCLUDED.admin_email_hash,
        seat_limit = EXCLUDED.seat_limit,
        status = EXCLUDED.status,
        stripe_session_id = EXCLUDED.stripe_session_id,
        stripe_payment_intent_id = EXCLUDED.stripe_payment_intent_id,
        updated_at = EXCLUDED.updated_at
      RETURNING *
    `, [
      organization.slug,
      organization.name,
      organization.domain,
      adminEmailHash,
      organization.seatLimit,
      organization.status,
      organization.stripeSessionId || null,
      organization.stripePaymentIntentId || null,
      organization.createdAt,
      organization.updatedAt,
    ]);
    return organizationFromRow(row);
  }

  async getOrganization(slug) {
    const [row] = await this.query(
      'SELECT * FROM licensing_organizations WHERE slug = $1',
      [slug],
    );
    return organizationFromRow(row);
  }

  async findOrganizationByDomain(domain) {
    const [row] = await this.query(
      'SELECT * FROM licensing_organizations WHERE domain = $1 LIMIT 1',
      [domain],
    );
    return organizationFromRow(row);
  }

  async findOrganizationByAdminEmail(email) {
    const [row] = await this.query(
      'SELECT * FROM licensing_organizations WHERE admin_email_hash = $1 LIMIT 1',
      [this.vault.lookupHash(email)],
    );
    return organizationFromRow(row);
  }

  async findOrganizationByStripeReference(reference) {
    if (!reference) return null;
    const [row] = await this.query(`
      SELECT * FROM licensing_organizations
      WHERE stripe_session_id = $1 OR stripe_payment_intent_id = $1
      LIMIT 1
    `, [reference]);
    return organizationFromRow(row);
  }

  async setOrganizationStatus(slug, status) {
    const [row] = await this.query(`
      UPDATE licensing_organizations
      SET status = $2, updated_at = CURRENT_TIMESTAMP
      WHERE slug = $1
      RETURNING *
    `, [slug, status]);
    return organizationFromRow(row);
  }

  // Enterprise seats are explicit administrator-created invitations. The
  // allocation is atomic in SQL (org row lock + count + insert) and
  // re-inviting the same normalized email never consumes another seat.
  async allocateInvitation(slug, email) {
    const [row] = await this.query(
      'SELECT allocate_licensing_invitation($1, $2, $3) AS status',
      [slug, this.vault.lookupHash(email), this.vault.encrypt(email)],
    );
    return row?.status || 'error';
  }

  async listInvitations(slug) {
    const rows = await this.query(`
      SELECT email_ciphertext, invited_at, last_sent_at, last_send_failed
      FROM licensing_invitations
      WHERE organization_slug = $1
      ORDER BY invited_at, email_hash
    `, [slug]);
    return rows.map((row) => ({
      email: this.vault.decrypt(row.email_ciphertext),
      invitedAt: iso(row.invited_at),
      lastSentAt: iso(row.last_sent_at),
      needsResend: Boolean(row.last_send_failed) || !row.last_sent_at,
    })).sort((a, b) => a.email.localeCompare(b.email));
  }

  async markInvitationSent(slug, email, ok) {
    await this.query(`
      UPDATE licensing_invitations
      SET last_sent_at = CASE WHEN $3 THEN CURRENT_TIMESTAMP ELSE last_sent_at END,
          last_send_failed = NOT $3
      WHERE organization_slug = $1 AND email_hash = $2
    `, [slug, this.vault.lookupHash(email), ok]);
  }

  async releaseInvitation(slug, email) {
    const rows = await this.query(`
      DELETE FROM licensing_invitations
      WHERE organization_slug = $1 AND email_hash = $2
      RETURNING email_hash
    `, [slug, this.vault.lookupHash(email)]);
    return rows.length > 0;
  }

  async rateLimit(scope, identifier, limit, windowSeconds) {
    await this.cleanupExpired();
    const [row] = await this.query(`
      INSERT INTO licensing_rate_limits (scope, identifier_hash, request_count, expires_at)
      VALUES ($1, $2, 1, CURRENT_TIMESTAMP + ($3 * INTERVAL '1 second'))
      ON CONFLICT (scope, identifier_hash) DO UPDATE SET
        request_count = CASE
          WHEN licensing_rate_limits.expires_at <= CURRENT_TIMESTAMP THEN 1
          ELSE licensing_rate_limits.request_count + 1
        END,
        expires_at = CASE
          WHEN licensing_rate_limits.expires_at <= CURRENT_TIMESTAMP
            THEN CURRENT_TIMESTAMP + ($3 * INTERVAL '1 second')
          ELSE licensing_rate_limits.expires_at
        END
      RETURNING request_count
    `, [scope, hashIdentifier(identifier), windowSeconds]);
    const count = Number(row.request_count);
    return { allowed: count <= limit, remaining: Math.max(0, limit - count) };
  }

  async acquireWebhook(eventId) {
    await this.cleanupExpired();
    const rows = await this.query(`
      INSERT INTO licensing_webhook_events (event_id, state, expires_at)
      VALUES ($1, 'working', CURRENT_TIMESTAMP + INTERVAL '5 minutes')
      ON CONFLICT (event_id) DO UPDATE SET
        state = 'working',
        expires_at = CURRENT_TIMESTAMP + INTERVAL '5 minutes'
      WHERE licensing_webhook_events.expires_at <= CURRENT_TIMESTAMP
      RETURNING event_id
    `, [eventId]);
    return rows.length > 0;
  }

  async completeWebhook(eventId) {
    await this.query(`
      UPDATE licensing_webhook_events
      SET state = 'done', expires_at = CURRENT_TIMESTAMP + INTERVAL '7 days'
      WHERE event_id = $1
    `, [eventId]);
  }

  async releaseWebhook(eventId) {
    await this.query(`
      DELETE FROM licensing_webhook_events
      WHERE event_id = $1 AND state = 'working'
    `, [eventId]);
  }
}

export { hashIdentifier } from './identifiers.mjs';
