import { randomBytes } from 'node:crypto';
import { normalizeEmail } from './licensing.mjs';
import { mintOwnershipStamp, paidDownloadPath } from './purchase-delivery.mjs';

export const isGift = session => session.metadata?.license_kind === 'gift';
const token = () => randomBytes(24).toString('base64url');

export function recipientDetails(name = '', email = '') {
  if (typeof name !== 'string' || typeof email !== 'string') throw new Error('Invalid gift details');
  name = name.trim();
  email = email.trim();
  if (name.length > 60 || /[<>|\p{Cc}]/u.test(name)) throw new Error('Use a name of up to 60 characters.');
  if (email && (!normalizeEmail(email) || !/^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(email))) {
    throw new Error('Check the recipient’s email address.');
  }
  return { name, email: normalizeEmail(email) };
}

export async function beginGift(store, details, paymentLink) {
  const checkout = new URL(paymentLink);
  await store.query("DELETE FROM gift_drafts WHERE created_at < now() - interval '60 days'");
  const reference = token();
  await store.query('INSERT INTO gift_drafts (id,name,recipient_cipher) VALUES ($1,$2,$3)',
    [reference, details.name, details.email ? store.vault.encrypt(details.email) : null]);
  checkout.searchParams.set('client_reference_id', reference);
  return checkout.href;
}

export async function paidGift(store, session) {
  // A fully discounted checkout has no PaymentIntent or refundable charge.
  const paymentReference = session.payment_status === 'no_payment_required' && session.amount_total === 0
    ? session.id : session.payment_status === 'paid' && session.payment_intent;
  if (!isGift(session) || !paymentReference) {
    throw new Error('Gift payment is pending');
  }
  const [existing] = await store.query('SELECT * FROM gift_orders WHERE session_id=$1', [session.id]);
  if (existing) return existing;
  const [draft] = await store.query('SELECT * FROM gift_drafts WHERE id=$1', [session.client_reference_id || '']);
  // A directly opened gift checkout is still a valid unnamed, shareable gift.
  const [order] = await store.query(`INSERT INTO gift_orders
    (session_id,payment_intent,token,name,recipient_cipher) VALUES ($1,$2,$3,$4,$5)
    ON CONFLICT (session_id) DO UPDATE SET session_id=EXCLUDED.session_id RETURNING *`,
    [session.id, paymentReference, token(), draft?.name || '', draft?.recipient_cipher || null]);
  return order;
}

export async function activeGift(store, giftToken) {
  if (!/^[\w-]{32}$/.test(giftToken)) return null;
  const [gift] = await store.query(`SELECT g.* FROM gift_orders g WHERE token=$1
    AND NOT EXISTS (SELECT 1 FROM gift_refunds r WHERE r.payment_intent=g.payment_intent)`, [giftToken]);
  return gift;
}

export async function deliverGift(store, mailer, session) {
  const order = await paidGift(store, session);
  if (!await activeGift(store, order.token)) return;
  const url = new URL('/gift/open#' + order.token, mailer.origin).href;
  const buyer = normalizeEmail(session.customer_details?.email || session.customer_email);
  async function send(role, address, subject, introduction) {
    if (!address || order[role + '_sent']) return;
    await mailer.send({ to: address, subject, text: introduction + '\n\n' + url,
      idempotencyKey: 'gift/' + session.id + '/' + role });
    await store.query(role === 'buyer'
      ? 'UPDATE gift_orders SET buyer_sent=true WHERE session_id=$1'
      : 'UPDATE gift_orders SET recipient_sent=true WHERE session_id=$1', [session.id]);
  }
  if (!buyer) throw new Error('Missing buyer email');
  const results = await Promise.allSettled([
    send('buyer', buyer, 'Your Lucky Dangle gift link', 'Your gift is ready. Share this link whenever you like.'),
    send('recipient', order.recipient_cipher && store.vault.decrypt(order.recipient_cipher),
      'Someone sent you a Lucky Dangle', (order.name ? 'Hi ' + order.name + ',\n\n' : '') +
      'Someone gave you Lucky Dangle, a lucky charm for your Mac or Windows screen. Open your gift:'),
  ]);
  if (results.some(result => result.status === 'rejected')) throw new Error('Gift email needs retry');
}

export function giftDownload(order, key) {
  let stamp;
  if (order.name) {
    try {
      stamp = mintOwnershipStamp({ entitlementId: 'gift_' + order.token, licensedTo: order.name }, key());
    } catch {
      console.error('Gift ownership stamp unavailable');
    }
  }
  return paidDownloadPath({ displayName: order.name }, stamp) + '#gift=' + order.token;
}
