import { readRawBody, sendJSON } from '../server/http.mjs';
import { createDeliveryRuntime, stampPrivateKey } from '../server/runtime.mjs';
import { processStripeEvent, verifyStripeSignature } from '../server/stripe-webhook.mjs';

// Signature verification needs the exact raw request bytes. The Next-style
// `config.api.bodyParser` export is NOT honored for plain Vercel functions
// (verified empirically Sept 1: req.body arrived pre-parsed and raw-body
// reads failed). The project therefore sets NODEJS_HELPERS=0 in Vercel,
// which disables body pre-parsing for every function; all handlers use the
// helper-independent utilities in server/http.mjs. Production must get this
// variable together with this branch's first deploy — never against code
// that still uses req.query/res.redirect helpers.

export default async function handler(req, res) {
  if (req.method !== 'POST') return sendJSON(res, 405, { error: 'method not allowed' });
  try {
    const rawBody = await readRawBody(req);
    verifyStripeSignature(
      rawBody,
      req.headers['stripe-signature'],
      process.env.STRIPE_WEBHOOK_SECRET,
    );
    const event = JSON.parse(rawBody.toString('utf8'));
    const { store, mailer } = createDeliveryRuntime();
    const result = await processStripeEvent(event, store, undefined, mailer, stampPrivateKey());
    return sendJSON(res, 200, { received: true, ...result });
  } catch (error) {
    console.error('Stripe webhook failed', error?.message || error);
    return sendJSON(res, 400, { received: false });
  }
}
