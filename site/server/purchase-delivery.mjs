import { normalizeEmail, issueLicense } from './licensing.mjs';
import { hashIdentifier } from './identifiers.mjs';

// The charm always hangs: everything here is delivery ceremony, never a
// gate. The personalization token carries only a display name; the optional
// ownership stamp is a signed license the app verifies offline.

function displayName(session, email) {
  const name = String(session.customer_details?.name || '').trim();
  return name || email.split('@')[0];
}

export function entitlementFromCheckoutSession(
  session,
  now = Math.floor(Date.now() / 1000),
) {
  const email = normalizeEmail(session.customer_details?.email || session.customer_email);
  if (!email) throw new Error('paid checkout has no valid email');
  return {
    id: `ent_${hashIdentifier(session.id).slice(0, 24)}`,
    email,
    displayName: displayName(session, email),
    kind: 'personal',
    status: 'active',
    stripeSessionId: session.id,
    stripeCustomerId: typeof session.customer === 'string' ? session.customer : null,
    stripePaymentIntentId: typeof session.payment_intent === 'string' ? session.payment_intent : null,
    createdAt: new Date(now * 1000).toISOString(),
    updatedAt: new Date(now * 1000).toISOString(),
  };
}

// Presentation-only token: just the display name, base64url. The download
// page also accepts the older `name|reference` shape from launch-era emails;
// both decode to a leading name and the rest is ignored.
export function presentationToken(name) {
  return Buffer.from(String(name || ''), 'utf8').toString('base64url');
}

// Optional ownership stamp, signed so nobody can invent an owner locally.
// No expiry: a buyer opening their welcome email next year still gets their
// name. Sharing the link stamps the buyer's own name — accepted loophole.
export function mintOwnershipStamp(
  { entitlementId, licensedTo, kind = 'personal', now = Math.floor(Date.now() / 1000) },
  privateKey,
) {
  return issueLicense(
    {
      licenseId: `lic_${hashIdentifier(`${entitlementId}/${now}`).slice(0, 24)}`,
      entitlementId,
      licensedTo,
      kind,
      issuedAt: now,
    },
    privateKey,
  );
}

export function paidDownloadPath(entitlement, stampToken) {
  const params = new URLSearchParams({ d: presentationToken(entitlement.displayName) });
  if (stampToken) params.set('y', stampToken);
  return `/you-just-got-lucky?${params}`;
}
