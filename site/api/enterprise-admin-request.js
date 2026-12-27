import { networkSource, readJSON, sendJSON } from '../server/http.mjs';
import { createDeliveryRuntime } from '../server/runtime.mjs';

export default async function handler(req, res) {
  if (req.method !== 'POST') return sendJSON(res, 405, { error: 'method not allowed' });
  try {
    const body = await readJSON(req);
    const { enterprise } = createDeliveryRuntime();
    const result = await enterprise.requestAdminLink({
      email: body.email,
      networkSource: networkSource(req),
    });
    return sendJSON(res, 200, result);
  } catch (error) {
    console.error('admin link request failed', error?.message || error);
    return sendJSON(res, 200, {
      ok: true,
      sent: false,
      message: 'Something went wrong on our side. Try again in a minute.',
    });
  }
}
