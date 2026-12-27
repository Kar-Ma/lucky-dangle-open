import { beginGift, activeGift, giftDownload, recipientDetails } from '../server/gifts.mjs';
import { networkSource, readJSON, sendJSON } from '../server/http.mjs';
import { createStore, stampPrivateKey } from '../server/runtime.mjs';

export default async function handler(req, res) {
  if (req.method !== 'POST') return sendJSON(res, 405, { error: 'Use POST.' });
  if (!req.headers['content-type']?.startsWith('application/json')) return sendJSON(res, 415, {});
  try {
    const data = await readJSON(req, 2048);
    if (data.action === 'buy') {
      const url = data.currency === 'INR' ? process.env.GIFT_CHECKOUT_INR : process.env.GIFT_CHECKOUT;
      if (!url) return sendJSON(res, 503, { error: 'Gift checkout is unavailable right now.' });
      let details;
      try { details = recipientDetails(data.name, data.email); }
      catch (error) { return sendJSON(res, 400, { error: error.message }); }
      const store = createStore();
      if (!(await store.rateLimit('gift-start', networkSource(req), 40, 3600)).allowed) {
        return sendJSON(res, 429, { error: 'Please try again later.' });
      }
      return sendJSON(res, 200, { url: await beginGift(store, details, url) });
    }
    if (data.action === 'status') {
      if (typeof data.session !== 'string' || !/^cs_[A-Za-z0-9_]{1,250}$/.test(data.session)) {
        return sendJSON(res, 400, {});
      }
      const store = createStore();
      const [order] = await store.query('SELECT token FROM gift_orders WHERE session_id=$1', [data.session]);
      if (!order) return sendJSON(res, 202, { status: 'pending' });
      const active = await activeGift(store, order.token);
      return sendJSON(res, 200, active ? { token: active.token } : { status: 'unavailable' });
    }
    if (data.action !== 'open' && data.action !== 'name') return sendJSON(res, 400, {});
    const store = createStore();
    let gift = await activeGift(store, data.token);
    if (!gift) return sendJSON(res, 404, { error: 'This gift is unavailable.' });
    if (data.action === 'name' && !gift.name) {
      let details;
      try { details = recipientDetails(data.name); }
      catch (error) { return sendJSON(res, 400, { error: error.message }); }
      if (!details.name) return sendJSON(res, 400, { error: 'Enter a name.' });
      await store.query("UPDATE gift_orders SET name=$2 WHERE token=$1 AND name=''", [data.token, details.name]);
      gift = await activeGift(store, data.token);
      if (!gift) return sendJSON(res, 404, { error: 'This gift is unavailable.' });
    }
    return sendJSON(res, 200, { name: gift.name, download: giftDownload(gift, stampPrivateKey) });
  } catch {
    return sendJSON(res, 503, { error: 'Something went wrong. Please try again.' });
  }
}
