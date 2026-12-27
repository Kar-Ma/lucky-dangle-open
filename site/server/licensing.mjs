import {
  createHmac,
  createPrivateKey,
  createPublicKey,
  sign,
  timingSafeEqual,
  verify,
} from 'node:crypto';

// Server-only primitives for the soft-activation contract in LICENSING.md.
// Claims are short-lived HMAC tokens consumed by our own API. Licenses use
// Ed25519 because the apps must verify them offline with only a public key.

const CLAIM_PREFIX = 'ldc1';
const LICENSE_PREFIX = 'ldl1';
const MAX_CLAIM_LIFETIME_SECONDS = 30 * 24 * 60 * 60;
const CLAIM_AUDIENCES = new Set(['activate', 'purchase-activate', 'enterprise-admin']);

function base64url(value) {
  return Buffer.from(value).toString('base64url');
}

function decodeBase64url(value) {
  if (!/^[A-Za-z0-9_-]+$/.test(value)) throw new Error('invalid base64url');
  return Buffer.from(value, 'base64url');
}

function parseToken(token, expectedPrefix) {
  if (typeof token !== 'string') throw new Error('token must be a string');
  const parts = token.split('.');
  if (parts.length !== 3 || parts[0] !== expectedPrefix) {
    throw new Error('invalid token format');
  }
  const payloadBytes = decodeBase64url(parts[1]);
  const signature = decodeBase64url(parts[2]);
  let payload;
  try {
    payload = JSON.parse(payloadBytes.toString('utf8'));
  } catch {
    throw new Error('invalid token payload');
  }
  return { payload, payloadBytes, signature, signedPart: `${parts[0]}.${parts[1]}` };
}

function assertNonEmptyString(value, field, maxLength = 256) {
  if (typeof value !== 'string' || value.length === 0 || value.length > maxLength) {
    throw new Error(`invalid ${field}`);
  }
}

function validateClaimPayload(payload) {
  if (!payload || payload.v !== 1 || !CLAIM_AUDIENCES.has(payload.aud)) {
    throw new Error('invalid claim');
  }
  assertNonEmptyString(payload.sub, 'claim subject');
  if (!Number.isSafeInteger(payload.iat) || !Number.isSafeInteger(payload.exp)) {
    throw new Error('invalid claim time');
  }
  if (payload.exp <= payload.iat || payload.exp - payload.iat > MAX_CLAIM_LIFETIME_SECONDS) {
    throw new Error('invalid claim lifetime');
  }
}

function validateLicensePayload(payload) {
  if (!payload || payload.v !== 1) throw new Error('invalid license');
  if (!['personal', 'organization', 'legacy'].includes(payload.kind)) {
    throw new Error('invalid license kind');
  }
  assertNonEmptyString(payload.id, 'license id');
  assertNonEmptyString(payload.sub, 'license subject');
  assertNonEmptyString(payload.name, 'licensed name', 160);
  if (!Number.isSafeInteger(payload.iat)) throw new Error('invalid license time');
}

export function normalizeEmail(value) {
  if (typeof value !== 'string') return null;
  const email = value.trim().toLowerCase();
  if (email.length < 3 || email.length > 254 || /\s/.test(email)) return null;
  const at = email.lastIndexOf('@');
  if (at <= 0 || at === email.length - 1 || !email.slice(at + 1).includes('.')) return null;
  return email;
}

export function emailMatchesDomain(value, domain) {
  const email = normalizeEmail(value);
  const expected = typeof domain === 'string' ? domain.trim().toLowerCase() : '';
  return email !== null && expected.length > 0 && email.endsWith(`@${expected}`);
}

export function issueClaim({ entitlementId, issuedAt, expiresAt, audience = 'activate' }, secret) {
  assertNonEmptyString(secret, 'claim secret', 4096);
  const payload = { v: 1, aud: audience, sub: entitlementId, iat: issuedAt, exp: expiresAt };
  validateClaimPayload(payload);
  const payloadPart = base64url(JSON.stringify(payload));
  const signedPart = `${CLAIM_PREFIX}.${payloadPart}`;
  const signature = createHmac('sha256', secret).update(signedPart).digest();
  return `${signedPart}.${base64url(signature)}`;
}

export function verifyClaim(
  token,
  secret,
  now = Math.floor(Date.now() / 1000),
  expectedAudience = 'activate',
) {
  assertNonEmptyString(secret, 'claim secret', 4096);
  const parsed = parseToken(token, CLAIM_PREFIX);
  const expected = createHmac('sha256', secret).update(parsed.signedPart).digest();
  if (expected.length !== parsed.signature.length || !timingSafeEqual(expected, parsed.signature)) {
    throw new Error('invalid claim signature');
  }
  validateClaimPayload(parsed.payload);
  const expectedAudiences = Array.isArray(expectedAudience) ? expectedAudience : [expectedAudience];
  if (!expectedAudiences.includes(parsed.payload.aud)) throw new Error('invalid claim audience');
  if (parsed.payload.exp <= now) throw new Error('expired claim');
  return parsed.payload;
}

export function issueLicense({ licenseId, entitlementId, licensedTo, kind, issuedAt }, privateKey) {
  const payload = {
    v: 1,
    kind,
    id: licenseId,
    sub: entitlementId,
    name: licensedTo,
    iat: issuedAt,
  };
  validateLicensePayload(payload);
  const payloadPart = base64url(JSON.stringify(payload));
  const signedPart = `${LICENSE_PREFIX}.${payloadPart}`;
  const key = privateKey?.type === 'private' && privateKey.asymmetricKeyType
    ? privateKey
    : createPrivateKey(privateKey);
  if (key.asymmetricKeyType !== 'ed25519') throw new Error('license key must be Ed25519');
  const signature = sign(null, Buffer.from(signedPart), key);
  return `${signedPart}.${base64url(signature)}`;
}

export function verifyLicense(token, publicKey) {
  const parsed = parseToken(token, LICENSE_PREFIX);
  const key = publicKey?.type === 'public' && publicKey.asymmetricKeyType
    ? publicKey
    : createPublicKey(publicKey);
  if (key.asymmetricKeyType !== 'ed25519') throw new Error('license key must be Ed25519');
  if (!verify(null, Buffer.from(parsed.signedPart), key, parsed.signature)) {
    throw new Error('invalid license signature');
  }
  validateLicensePayload(parsed.payload);
  return parsed.payload;
}

export const tokenContract = Object.freeze({
  claimPrefix: CLAIM_PREFIX,
  licensePrefix: LICENSE_PREFIX,
  maxClaimLifetimeSeconds: MAX_CLAIM_LIFETIME_SECONDS,
});
