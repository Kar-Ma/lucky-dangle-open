import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import test from 'node:test';
import {
  emailMatchesDomain,
  issueClaim,
  issueLicense,
  normalizeEmail,
  tokenContract,
  verifyClaim,
  verifyLicense,
} from '../server/licensing.mjs';

const claimSecret = 'test-only-secret-with-enough-entropy';
const { privateKey, publicKey } = generateKeyPairSync('ed25519');

test('normalizes buyer emails without accepting malformed input', () => {
  assert.equal(normalizeEmail('  Priya@Example.COM '), 'priya@example.com');
  assert.equal(normalizeEmail('no-domain@localhost'), null);
  assert.equal(normalizeEmail('two words@example.com'), null);
  assert.equal(normalizeEmail(null), null);
});

test('organization domain matching is exact and case-insensitive', () => {
  assert.equal(emailMatchesDomain('Ada.Admin@EXAMPLE-CO.COM', 'example-co.com'), true);
  assert.equal(emailMatchesDomain('a@notexample-co.com', 'example-co.com'), false);
  assert.equal(emailMatchesDomain('a@example-co.com.evil.test', 'example-co.com'), false);
});

test('claim round-trips and expires', () => {
  const token = issueClaim(
    { entitlementId: 'ent_personal_123', issuedAt: 1_800_000_000, expiresAt: 1_800_000_900 },
    claimSecret,
  );
  assert.equal(token.split('.')[0], tokenContract.claimPrefix);
  assert.deepEqual(verifyClaim(token, claimSecret, 1_800_000_899), {
    v: 1,
    aud: 'activate',
    sub: 'ent_personal_123',
    iat: 1_800_000_000,
    exp: 1_800_000_900,
  });
  assert.throws(() => verifyClaim(token, claimSecret, 1_800_000_900), /expired claim/);
});

test('claim rejects tampering and excessive lifetime', () => {
  const token = issueClaim(
    { entitlementId: 'ent_personal_123', issuedAt: 1_800_000_000, expiresAt: 1_800_000_900 },
    claimSecret,
  );
  const tampered = token.replace('ldc1.', 'ldc1.A');
  assert.throws(() => verifyClaim(tampered, claimSecret, 1_800_000_001));
  assert.throws(
    () => issueClaim(
      {
        entitlementId: 'ent_personal_123',
        issuedAt: 1_800_000_000,
        expiresAt: 1_800_000_000 + tokenContract.maxClaimLifetimeSeconds + 1,
      },
      claimSecret,
    ),
    /invalid claim lifetime/,
  );
});

test('admin claims cannot be used for app activation', () => {
  const token = issueClaim(
    {
      entitlementId: 'org:example-co',
      audience: 'enterprise-admin',
      issuedAt: 1_800_000_000,
      expiresAt: 1_800_000_900,
    },
    claimSecret,
  );
  assert.throws(
    () => verifyClaim(token, claimSecret, 1_800_000_001),
    /invalid claim audience/,
  );
  assert.equal(
    verifyClaim(token, claimSecret, 1_800_000_001, 'enterprise-admin').sub,
    'org:example-co',
  );
});

test('purchase claims can live for 30 days but remain separate from admin claims', () => {
  const token = issueClaim(
    {
      entitlementId: 'ent:ent_personal_123',
      audience: 'purchase-activate',
      issuedAt: 1_800_000_000,
      expiresAt: 1_800_000_000 + tokenContract.maxClaimLifetimeSeconds,
    },
    claimSecret,
  );
  assert.equal(
    verifyClaim(
      token,
      claimSecret,
      1_800_000_001,
      ['activate', 'purchase-activate'],
    ).aud,
    'purchase-activate',
  );
  assert.throws(
    () => verifyClaim(token, claimSecret, 1_800_000_001, 'enterprise-admin'),
    /invalid claim audience/,
  );
});

test('offline license round-trips with Ed25519 and carries no email', () => {
  const token = issueLicense(
    {
      licenseId: 'lic_123',
      entitlementId: 'ent_personal_123',
      licensedTo: 'Priya',
      kind: 'personal',
      issuedAt: 1_800_000_000,
    },
    privateKey,
  );
  assert.equal(token.split('.')[0], tokenContract.licensePrefix);
  const payload = verifyLicense(token, publicKey);
  assert.deepEqual(payload, {
    v: 1,
    kind: 'personal',
    id: 'lic_123',
    sub: 'ent_personal_123',
    name: 'Priya',
    iat: 1_800_000_000,
  });
  assert.equal(token.includes('@'), false);
});

test('license rejects a different key and invalid fields', () => {
  const token = issueLicense(
    {
      licenseId: 'lic_123',
      entitlementId: 'ent_personal_123',
      licensedTo: 'Priya',
      kind: 'legacy',
      issuedAt: 1_800_000_000,
    },
    privateKey,
  );
  const other = generateKeyPairSync('ed25519');
  assert.throws(() => verifyLicense(token, other.publicKey), /invalid license signature/);
  assert.throws(
    () => issueLicense(
      {
        licenseId: 'lic_123',
        entitlementId: 'ent_personal_123',
        licensedTo: 'Priya',
        kind: 'device-locked',
        issuedAt: 1_800_000_000,
      },
      privateKey,
    ),
    /invalid license kind/,
  );
});
