import { issueClaim, normalizeEmail, verifyClaim } from './licensing.mjs';
import { hashIdentifier } from './identifiers.mjs';
import { mintOwnershipStamp } from './purchase-delivery.mjs';

// Honest sign-in replies: this endpoint only answers for a handful of known
// company administrators, so clear messages beat oracle-proofing here. The
// rate limits below remain the defense against bulk probing (deliberate
// relaxation of the soft-activation-era generic reply, Sept 1).
export const ADMIN_LINK_SENT = Object.freeze({
  ok: true,
  sent: true,
  message: 'Your link is on its way. Check your inbox.',
});
export const ADMIN_NOT_RECOGNIZED = Object.freeze({
  ok: true,
  sent: false,
  message: 'This email does not manage a Lucky Dangle team. Check for typos, or use the address the license was set up with. Stuck? Email hello@luckydangle.com.',
});
export const ADMIN_RATE_LIMITED = Object.freeze({
  ok: true,
  sent: false,
  message: 'Too many tries just now. Wait a few minutes and try again.',
});

// Honor-system enterprise seats: invitations are administrator-created
// allocations and recordkeeping. Nothing here gates the app.
export class EnterpriseService {
  constructor({
    store,
    mailer,
    claimSecret,
    licensePrivateKey,
    now = () => Math.floor(Date.now() / 1000),
  }) {
    this.store = store;
    this.mailer = mailer;
    this.claimSecret = claimSecret;
    this.licensePrivateKey = licensePrivateKey;
    this.now = now;
  }

  async requestAdminLink({ email: rawEmail, networkSource = 'unknown' }) {
    const email = normalizeEmail(rawEmail);
    if (!email) return ADMIN_NOT_RECOGNIZED;
    const [emailRate, sourceRate] = await Promise.all([
      this.store.rateLimit('admin-email', email, 5, 3600),
      this.store.rateLimit('admin-source', networkSource, 20, 3600),
    ]);
    if (!emailRate.allowed || !sourceRate.allowed) return ADMIN_RATE_LIMITED;
    const organization = await this.store.findOrganizationByAdminEmail(email);
    if (!organization || organization.status !== 'active') return ADMIN_NOT_RECOGNIZED;
    const issuedAt = this.now();
    const claim = issueClaim(
      {
        entitlementId: `org:${organization.slug}`,
        audience: 'enterprise-admin',
        issuedAt,
        expiresAt: issuedAt + 15 * 60,
      },
      this.claimSecret,
    );
    await this.mailer.sendAdminLink({
      to: email,
      organizationName: organization.name,
      slug: organization.slug,
      claim,
      idempotencyKey: `admin/${organization.slug}/${Math.floor(issuedAt / 60)}`,
    });
    return ADMIN_LINK_SENT;
  }

  async authorizedOrganization(slug, claim) {
    const payload = verifyClaim(claim, this.claimSecret, this.now(), 'enterprise-admin');
    if (payload.sub !== `org:${slug}`) throw new Error('invalid administrator link');
    const organization = await this.store.getOrganization(slug);
    if (!organization || organization.status !== 'active') throw new Error('access unavailable');
    return organization;
  }

  async getDashboard({ slug, claim }) {
    const organization = await this.authorizedOrganization(slug, claim);
    const invitations = await this.store.listInvitations(slug);
    return {
      name: organization.name,
      slug,
      seatLimit: organization.seatLimit,
      allocated: invitations.length,
      invitations,
    };
  }

  // Bulk entry: one address per line, or comma/semicolon separated.
  // Nothing is silently dropped: every address comes back as invited,
  // existing, invalid, or noSeats. Send failures keep the allocation and
  // surface as needsResend on the dashboard.
  async inviteMembers({ slug, claim, addresses }) {
    const organization = await this.authorizedOrganization(slug, claim);
    const results = { invited: [], existing: [], invalid: [], noSeats: [] };
    const seen = new Set();
    for (const raw of String(addresses || '').split(/[\n,;]+/)) {
      const trimmed = raw.trim();
      if (!trimmed) continue;
      const email = normalizeEmail(trimmed);
      if (!email) {
        results.invalid.push(trimmed.slice(0, 80));
        continue;
      }
      if (seen.has(email)) continue;
      seen.add(email);
      const status = await this.store.allocateInvitation(slug, email);
      if (status === 'invited') {
        // A failed send never aborts the bulk run or loses the allocation:
        // the dashboard shows the row as needing a resend.
        const sent = await this.deliverInvite(organization, email)
          .then(() => true)
          .catch(() => false);
        results.invited.push({ email, sent });
      } else if (status === 'existing') {
        results.existing.push(email);
      } else if (status === 'full') {
        results.noSeats.push(email);
      } else {
        throw new Error('invitation allocation failed');
      }
    }
    return { ok: true, ...results };
  }

  async resendInvitation({ slug, claim, email: rawEmail }) {
    const organization = await this.authorizedOrganization(slug, claim);
    const email = normalizeEmail(rawEmail);
    if (!email) throw new Error('invalid employee email');
    const invitations = await this.store.listInvitations(slug);
    if (!invitations.some((invite) => invite.email === email)) {
      throw new Error('employee has not been invited');
    }
    const sent = await this.deliverInvite(organization, email)
      .then(() => true)
      .catch(() => false);
    return { ok: true, sent };
  }

  async releaseInvitation({ slug, claim, email: rawEmail }) {
    await this.authorizedOrganization(slug, claim);
    const email = normalizeEmail(rawEmail);
    if (!email) throw new Error('invalid employee email');
    return { ok: true, released: await this.store.releaseInvitation(slug, email) };
  }

  async deliverInvite(organization, email) {
    const stampToken = mintOwnershipStamp(
      {
        entitlementId: `org:${organization.slug}`,
        licensedTo: organization.name,
        kind: 'organization',
        now: this.now(),
      },
      this.licensePrivateKey,
    );
    try {
      await this.mailer.sendEnterpriseInvite({
        to: email,
        organizationName: organization.name,
        slug: organization.slug,
        stampToken,
        idempotencyKey: `invite/${organization.slug}/${hashIdentifier(email)}/${Math.floor(this.now() / 60)}`,
      });
      await this.store.markInvitationSent(organization.slug, email, true);
    } catch (error) {
      await this.store.markInvitationSent(organization.slug, email, false);
      throw error;
    }
  }
}
