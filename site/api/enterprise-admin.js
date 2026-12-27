import { queryParam, readJSON, sendJSON } from '../server/http.mjs';
import { createDeliveryRuntime } from '../server/runtime.mjs';

// Administrator dashboard API, reachable only with a live emailed claim.
// GET returns the dashboard; POST with {invite} bulk-allocates invitations,
// POST with {resend} re-sends one; DELETE releases a seat.
export default async function handler(req, res) {
  try {
    const { enterprise } = createDeliveryRuntime();
    if (req.method === 'GET') {
      const result = await enterprise.getDashboard({
        slug: queryParam(req, 'slug'),
        claim: queryParam(req, 'token'),
      });
      return sendJSON(res, 200, { ok: true, ...result });
    }
    if (req.method === 'POST') {
      const body = await readJSON(req);
      const base = { slug: String(body.slug || ''), claim: String(body.token || '') };
      if (typeof body.invite === 'string') {
        return sendJSON(res, 200, await enterprise.inviteMembers({
          ...base,
          addresses: body.invite,
        }));
      }
      if (typeof body.resend === 'string') {
        return sendJSON(res, 200, await enterprise.resendInvitation({
          ...base,
          email: body.resend,
        }));
      }
      return sendJSON(res, 400, { ok: false, error: 'Nothing to do.' });
    }
    if (req.method === 'DELETE') {
      const body = await readJSON(req);
      return sendJSON(res, 200, await enterprise.releaseInvitation({
        slug: String(body.slug || ''),
        claim: String(body.token || ''),
        email: body.email,
      }));
    }
    return sendJSON(res, 405, { error: 'method not allowed' });
  } catch (error) {
    console.error('administrator request failed', error?.message || error);
    return sendJSON(res, 401, { ok: false, error: 'This administrator link is invalid or has expired.' });
  }
}
