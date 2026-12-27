import { isGift, paidGift, activeGift } from '../server/gifts.mjs';
import { createStore } from '../server/runtime.mjs';
// Stripe checkout lands here: /api/lucky-token?session_id={CHECKOUT_SESSION_ID}
// (the placeholder is substituted by Stripe in the payment link's success
// URL). The function verifies the paid session and redirects to the
// personalized download page with a presentation name and the optional
// "Make it yours" stamp. Every failure lands on the plain page instead — a
// buyer who just paid must never see a technical error, and no database or
// mail dependency may spoil the redirect.
import { queryParam, redirect } from '../server/http.mjs';
import {
  entitlementFromCheckoutSession,
  mintOwnershipStamp,
  paidDownloadPath,
} from '../server/purchase-delivery.mjs';
import { createNeonSql } from '../server/neon-client.mjs';
import { PostgresStore } from '../server/postgres-store.mjs';
import { resolveDatabaseUrl, stampPrivateKey } from '../server/runtime.mjs';

export default async function handler(req, res) {
  const fallback = queryParam(req, 'gift') === '1' ? '/gift/ready#pending' : '/you-just-got-lucky';
  res.setHeader('Cache-Control', 'no-store');
  try {
    const sessionId = queryParam(req, 'session_id');
    if (!/^cs_[A-Za-z0-9_]+$/.test(sessionId)) throw new Error('bad session id');
    if (queryParam(req, 'gift') === '1') {
      return redirect(res, '/gift/ready#session=' + sessionId);
    }
    const r = await fetch(
      `https://api.stripe.com/v1/checkout/sessions/${sessionId}`,
      { headers: { Authorization: `Bearer ${process.env.STRIPE_SECRET_KEY}` } }
    );
    if (!r.ok) throw new Error(`stripe ${r.status}`);
    const session = await r.json();
    if (isGift(session)) {
      if (session.payment_status !== 'paid') return redirect(res, '/gift/ready#pending');
      try {
        const store = createStore();
        const order = await paidGift(store, session);
        const gift = await activeGift(store, order.token);
        return redirect(res, '/gift/ready#' + (gift?.token || 'unavailable'));
      } catch {
        return redirect(res, '/gift/ready#pending');
      }
    }
    if (!['paid', 'no_payment_required'].includes(session.payment_status)) {
      throw new Error('checkout is not paid');
    }
    if (session.metadata?.license_kind === 'organization') {
      throw new Error('organization checkout uses its provisioned delivery path');
    }
    const entitlement = entitlementFromCheckoutSession(session);

    // The ledger write is best-effort: a database problem must never stand
    // between a paid buyer and their download page.
    try {
      const store = new PostgresStore({
        sql: createNeonSql(resolveDatabaseUrl()),
        encryptionKey: process.env.DATA_ENCRYPTION_KEY,
      });
      await store.putEntitlement(entitlement);
    } catch (error) {
      console.error('entitlement ledger write skipped', error?.message || error);
    }

    let stampToken = null;
    try {
      stampToken = mintOwnershipStamp(
        { entitlementId: entitlement.id, licensedTo: entitlement.displayName },
        stampPrivateKey(),
      );
    } catch (error) {
      console.error('ownership stamp skipped', error?.message || error);
    }
    redirect(res, paidDownloadPath(entitlement, stampToken));
  } catch (error) {
    console.error('paid return fell back to plain page', error?.message || error);
    redirect(res, fallback);
  }
}
