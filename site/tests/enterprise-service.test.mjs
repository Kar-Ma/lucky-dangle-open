import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import { ADMIN_LINK_SENT, ADMIN_NOT_RECOGNIZED, EnterpriseService } from '../server/enterprise-service.mjs';
import { issueClaim } from '../server/licensing.mjs';

const { privateKey } = generateKeyPairSync('ed25519');
const SECRET = 'claim-secret-for-tests';
const NOW = 1_800_000_000;

function makeStore({ seatLimit = 3 } = {}) {
  const invitations = new Map();
  const org = {
    slug: 'preview-org',
    name: 'Preview Test Org',
    domain: 'example.com',
    adminEmail: 'admin@example.com',
    seatLimit,
    status: 'active',
  };
  return {
    invitations,
    org,
    async rateLimit() { return { allowed: true, remaining: 5 }; },
    async findOrganizationByAdminEmail(email) {
      return email === org.adminEmail ? org : null;
    },
    async getOrganization(slug) { return slug === org.slug ? org : null; },
    async allocateInvitation(slug, email) {
      if (org.status !== 'active') return 'inactive';
      if (invitations.has(email)) return 'existing';
      if (invitations.size >= org.seatLimit) return 'full';
      invitations.set(email, { email, sent: null });
      return 'invited';
    },
    async listInvitations() {
      return [...invitations.values()].map((invite) => ({
        email: invite.email,
        invitedAt: 'now',
        lastSentAt: invite.sent ? 'now' : null,
        needsResend: invite.sent !== true,
      }));
    },
    async markInvitationSent(slug, email, ok) {
      const invite = invitations.get(email);
      if (invite) invite.sent = ok;
    },
    async releaseInvitation(slug, email) { return invitations.delete(email); },
  };
}

function makeMailer({ failFor = new Set() } = {}) {
  const sent = [];
  return {
    sent,
    async sendEnterpriseInvite(mail) {
      if (failFor.has(mail.to)) throw new Error('send failed');
      sent.push(mail);
    },
    async sendAdminLink(mail) { sent.push(mail); },
  };
}

function makeService(store, mailer) {
  return new EnterpriseService({
    store,
    mailer,
    claimSecret: SECRET,
    licensePrivateKey: privateKey,
    now: () => NOW,
  });
}

function adminClaim() {
  return issueClaim({
    entitlementId: 'org:preview-org',
    audience: 'enterprise-admin',
    issuedAt: NOW,
    expiresAt: NOW + 900,
  }, SECRET);
}

test('admin request says clearly when an email manages no team', async () => {
  const service = makeService(makeStore(), makeMailer());
  const result = await service.requestAdminLink({ email: 'stranger@example.com' });
  assert.deepEqual(result, ADMIN_NOT_RECOGNIZED);
  assert.match(result.message, /does not manage/);
});

test('admin request sends a link to the administrator', async () => {
  const mailer = makeMailer();
  const service = makeService(makeStore(), mailer);
  const result = await service.requestAdminLink({ email: 'admin@example.com' });
  assert.deepEqual(result, ADMIN_LINK_SENT);
  assert.equal(mailer.sent.length, 1);
  assert.equal(mailer.sent[0].slug, 'preview-org');
});

test('bulk invite parses, dedupes, and reports every address', async () => {
  const store = makeStore();
  const mailer = makeMailer();
  const service = makeService(store, mailer);
  const result = await service.inviteMembers({
    slug: 'preview-org',
    claim: adminClaim(),
    addresses: 'A@example.com\n b@example.com, a@example.com; not-an-email\nc@example.com\nd@example.com',
  });
  assert.deepEqual(result.invited.map((i) => i.email), ['a@example.com', 'b@example.com', 'c@example.com']);
  assert.ok(result.invited.every((i) => i.sent));
  assert.deepEqual(result.invalid, ['not-an-email']);
  assert.deepEqual(result.noSeats, ['d@example.com']);
  assert.equal(mailer.sent.length, 3);
  assert.ok(mailer.sent[0].stampToken.startsWith('ldl1.'));
});

test('re-inviting an existing address consumes no extra seat', async () => {
  const service = makeService(makeStore(), makeMailer());
  await service.inviteMembers({ slug: 'preview-org', claim: adminClaim(), addresses: 'a@example.com' });
  const again = await service.inviteMembers({ slug: 'preview-org', claim: adminClaim(), addresses: 'a@example.com' });
  assert.deepEqual(again.existing, ['a@example.com']);
  assert.equal(again.invited.length, 0);
});

test('a failed send keeps the allocation and marks it for resending', async () => {
  const store = makeStore();
  const service = makeService(store, makeMailer({ failFor: new Set(['a@example.com']) }));
  const result = await service.inviteMembers({
    slug: 'preview-org', claim: adminClaim(), addresses: 'a@example.com\nb@example.com',
  });
  assert.deepEqual(result.invited, [
    { email: 'a@example.com', sent: false },
    { email: 'b@example.com', sent: true },
  ]);
  const dashboard = await service.getDashboard({ slug: 'preview-org', claim: adminClaim() });
  assert.equal(dashboard.allocated, 2);
  assert.equal(dashboard.invitations.find((i) => i.email === 'a@example.com').needsResend, true);
});

test('release frees the seat and a replacement can be invited', async () => {
  const service = makeService(makeStore({ seatLimit: 1 }), makeMailer());
  await service.inviteMembers({ slug: 'preview-org', claim: adminClaim(), addresses: 'a@example.com' });
  const released = await service.releaseInvitation({
    slug: 'preview-org', claim: adminClaim(), email: 'a@example.com',
  });
  assert.equal(released.released, true);
  const replacement = await service.inviteMembers({
    slug: 'preview-org', claim: adminClaim(), addresses: 'b@example.com',
  });
  assert.equal(replacement.invited.length, 1);
});

test('tampered or wrong-audience claims are rejected', async () => {
  const service = makeService(makeStore(), makeMailer());
  await assert.rejects(service.getDashboard({ slug: 'preview-org', claim: 'ldc1.bad.bad' }));
  const wrongAudience = issueClaim({
    entitlementId: 'org:preview-org', audience: 'activate', issuedAt: NOW, expiresAt: NOW + 900,
  }, SECRET);
  await assert.rejects(service.getDashboard({ slug: 'preview-org', claim: wrongAudience }));
});
