import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import {
  entitlementFromCheckoutSession,
  mintOwnershipStamp,
  paidDownloadPath,
  presentationToken,
} from '../server/purchase-delivery.mjs';
import { verifyLicense } from '../server/licensing.mjs';

const { privateKey, publicKey } = generateKeyPairSync('ed25519');

const paidSession = {
  id: 'cs_test_delivery',
  payment_status: 'paid',
  customer_details: { email: 'Buyer@Example.com', name: 'Priya Sharma' },
  customer: 'cus_1',
  payment_intent: 'pi_1',
};

test('entitlement is derived from a paid checkout session', () => {
  const entitlement = entitlementFromCheckoutSession(paidSession, 1_800_000_000);
  assert.equal(entitlement.email, 'buyer@example.com');
  assert.equal(entitlement.displayName, 'Priya Sharma');
  assert.equal(entitlement.kind, 'personal');
  assert.equal(entitlement.status, 'active');
  assert.equal(entitlement.stripeSessionId, 'cs_test_delivery');
});

test('checkout without an email is rejected', () => {
  assert.throws(() => entitlementFromCheckoutSession({ ...paidSession, customer_details: {} }));
});

test('presentation token carries only the display name', () => {
  const token = presentationToken('Priya Sharma');
  const decoded = Buffer.from(token, 'base64url').toString('utf8');
  assert.equal(decoded, 'Priya Sharma');
  assert.ok(!decoded.includes('cs_'), 'no stripe references in the token');
  // Launch-era tokens were "name|reference"; both shapes yield the name as
  // the leading |-separated field.
  assert.equal(decoded.split('|')[0], 'Priya Sharma');
});

test('ownership stamp is a verifiable license with no expiry field', () => {
  const stamp = mintOwnershipStamp(
    { entitlementId: 'ent_1', licensedTo: 'Priya Sharma', now: 1_800_000_000 },
    privateKey,
  );
  const payload = verifyLicense(stamp, publicKey);
  assert.equal(payload.kind, 'personal');
  assert.equal(payload.name, 'Priya Sharma');
  assert.equal(payload.iat, 1_800_000_000);
  assert.equal(payload.exp, undefined);
});

test('organization stamps carry the company name', () => {
  const stamp = mintOwnershipStamp(
    { entitlementId: 'org:example-co', licensedTo: 'EXAMPLE-CO', kind: 'organization', now: 1_800_000_000 },
    privateKey,
  );
  const payload = verifyLicense(stamp, publicKey);
  assert.equal(payload.kind, 'organization');
  assert.equal(payload.name, 'EXAMPLE-CO');
});

test('download path carries presentation and stamp parameters', () => {
  const entitlement = entitlementFromCheckoutSession(paidSession);
  const path = paidDownloadPath(entitlement, 'ldl1.stamp');
  const url = new URL(path, 'https://luckydangle.app');
  assert.equal(url.pathname, '/you-just-got-lucky');
  assert.equal(Buffer.from(url.searchParams.get('d'), 'base64url').toString('utf8'), 'Priya Sharma');
  assert.equal(url.searchParams.get('y'), 'ldl1.stamp');
});

test('download path omits the stamp when none is available', () => {
  const entitlement = entitlementFromCheckoutSession(paidSession);
  const url = new URL(paidDownloadPath(entitlement, null), 'https://luckydangle.app');
  assert.equal(url.searchParams.get('y'), null);
});
