import { isGift, deliverGift } from './gifts.mjs';
import { createHmac, timingSafeEqual } from 'node:crypto';
import {
  entitlementFromCheckoutSession,
  mintOwnershipStamp,
  presentationToken,
} from './purchase-delivery.mjs';

export function verifyStripeSignature(
  rawBody,
  signatureHeader,
  secret,
  now = Math.floor(Date.now() / 1000),
  toleranceSeconds = 300,
) {
  const fields = String(signatureHeader || '').split(',').map((part) => part.split('='));
  const timestamp = Number(fields.find(([key]) => key === 't')?.[1]);
  const signatures = fields.filter(([key]) => key === 'v1').map(([, value]) => value);
  if (!Number.isSafeInteger(timestamp) || signatures.length === 0 || Math.abs(now - timestamp) > toleranceSeconds) {
    throw new Error('invalid Stripe signature');
  }
  const expected = createHmac('sha256', secret)
    .update(`${timestamp}.`)
    .update(rawBody)
    .digest('hex');
  const expectedBytes = Buffer.from(expected, 'hex');
  const matches = signatures.some((signature) => {
    if (!/^[a-f0-9]{64}$/i.test(signature)) return false;
    const actual = Buffer.from(signature, 'hex');
    return actual.length === expectedBytes.length && timingSafeEqual(actual, expectedBytes);
  });
  if (!matches) throw new Error('invalid Stripe signature');
}

export async function processStripeEvent(
  event,
  store,
  now = Math.floor(Date.now() / 1000),
  mailer = null,
  stampPrivateKey = null,
) {
  if (!event?.id || !event?.type || !event?.data?.object) throw new Error('invalid Stripe event');
  const acquired = await store.acquireWebhook(event.id);
  if (!acquired) return { duplicate: true };
  try {
    const object = event.data.object;
    if (['checkout.session.completed', 'checkout.session.async_payment_succeeded'].includes(event.type)) {
      if (!['paid', 'no_payment_required'].includes(object.payment_status)) {
        await store.completeWebhook(event.id);
        return { ignored: true };
      }
      if (isGift(object)) {
        await deliverGift(store, mailer, object);
        await store.completeWebhook(event.id);
        return { gift: true };
      }
      if (object.metadata?.license_kind === 'organization') {
        const slug = object.metadata.organization_slug;
        const organization = await store.getOrganization(slug);
        if (!organization) throw new Error('organization is not provisioned');
        organization.status = 'active';
        organization.stripeSessionId = object.id;
        organization.stripePaymentIntentId = object.payment_intent || null;
        organization.updatedAt = new Date(now * 1000).toISOString();
        await store.putOrganization(organization);
        await store.completeWebhook(event.id);
        return { organization: slug };
      }
      const entitlement = entitlementFromCheckoutSession(object, now);
      await store.putEntitlement(entitlement);
      if (mailer) {
        const stampToken = stampPrivateKey
          ? mintOwnershipStamp({
              entitlementId: entitlement.id,
              licensedTo: entitlement.displayName,
              now,
            }, stampPrivateKey)
          : null;
        await mailer.sendPurchaseWelcome({
          to: entitlement.email,
          displayName: entitlement.displayName,
          nameToken: presentationToken(entitlement.displayName),
          stampToken,
          idempotencyKey: `purchase/${event.id}`,
        });
      }
      await store.completeWebhook(event.id);
      return { entitlement: entitlement.id };
    }
    if (event.type === 'charge.refunded') {
      // The /discount video offer deliberately issues partial refunds; those
      // buyers still own the app. Only a fully refunded charge flips the
      // ledger, and even that never touches an installed app.
      const fullyRefunded = object.refunded === true || (
        Number.isFinite(object.amount) && Number.isFinite(object.amount_refunded) &&
        object.amount_refunded >= object.amount
      );
      if (!fullyRefunded) {
        await store.completeWebhook(event.id);
        return { ignored: true, partialRefund: true };
      }
      const paymentIntent = typeof object.payment_intent === 'string' ? object.payment_intent : null;
      if (paymentIntent) await store.recordGiftRefund(paymentIntent);
      const entitlement = await store.findEntitlementByStripeReference(paymentIntent);
      const organization = entitlement ? null : await store.findOrganizationByStripeReference?.(paymentIntent);
      if (entitlement) await store.setEntitlementStatus(entitlement.id, 'refunded');
      if (organization) await store.setOrganizationStatus(organization.slug, 'refunded');
      await store.completeWebhook(event.id);
      return { refunded: entitlement?.id || organization?.slug || null };
    }
    await store.completeWebhook(event.id);
    return { ignored: true };
  } catch (error) {
    await store.releaseWebhook(event.id);
    throw error;
  }
}
