// Run after PUBLIC_GIFTS_ENABLED=1 npm run build, with Chrome installed.
// All external payment and email traffic is intercepted. SQL, HTTP handlers,
// webhook verification, pages, downloads and browser interaction are real.
import assert from 'node:assert/strict';
import { mock } from 'node:test';
import { createServer } from 'node:http';
import { readFile, readdir, stat } from 'node:fs/promises';
import { createHmac, generateKeyPairSync, randomBytes } from 'node:crypto';
import { PGlite } from '@electric-sql/pglite';
import { chromium } from 'playwright-core';

const site = new URL('../../', import.meta.url);
const db = new PGlite();
for (const file of (await readdir(new URL('sql/', site))).sort()) {
  await db.exec(await readFile(new URL('sql/' + file, site), 'utf8'));
}
mock.module(new URL('server/neon-client.mjs', site).href, { namedExports: {
  createNeonSql: () => ({ query: async (sql, params) => (await db.query(sql, params)).rows }),
} });
const { default: gift } = await import('../../api/gift.js');
const { default: returned } = await import('../../api/lucky-token.js');
const { default: webhook } = await import('../../api/stripe-webhook.js');
const sessions = new Map(), emails = new Map();
const acceptedKeys = [];
let failRecipient = false;
const localFetch = globalThis.fetch;
globalThis.fetch = async (target, options) => {
  const url = new URL(target);
  if (url.hostname === 'api.stripe.com') return Response.json(sessions.get(url.pathname.split('/').pop()));
  if (url.hostname === 'api.resend.com') {
    const key = options.headers['Idempotency-Key'];
    if (failRecipient && key.endsWith('/recipient')) return new Response('', { status: 503 });
    acceptedKeys.push(key);
    emails.set(key, JSON.parse(options.body));
    return Response.json({ id: key });
  }
  throw new Error('Unexpected remote request');
};
const server = createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  const handlers = { '/api/gift': gift, '/api/lucky-token': returned, '/api/stripe-webhook': webhook };
  if (handlers[url.pathname]) return handlers[url.pathname](req, res);
  if (url.pathname.startsWith('/checkout/')) return res.end('Test checkout');
  try {
    let path = new URL('dist' + url.pathname, site);
    if ((await stat(path)).isDirectory()) path = new URL(path.href.replace(/\/?$/, '/') + 'index.html');
    const mime = { js: 'application/javascript', css: 'text/css', html: 'text/html', png: 'image/png' };
    res.setHeader('content-type', mime[path.pathname.split('.').pop()] || 'application/octet-stream');
    res.end(await readFile(path));
  } catch { res.writeHead(404).end(); }
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const origin = 'http://127.0.0.1:' + server.address().port;
Object.assign(process.env, { DATABASE_URL: 'test', PUBLIC_ORIGIN: origin, STRIPE_WEBHOOK_SECRET: 'test',
  DATA_ENCRYPTION_KEY: randomBytes(32).toString('base64url'), ACTIVATION_CLAIM_SECRET: 'test',
  RESEND_API_KEY: 'test', LICENSE_PRIVATE_KEY_PEM: generateKeyPairSync('ed25519').privateKey.export({ type: 'pkcs8', format: 'pem' }),
  GIFT_CHECKOUT: origin + '/checkout/global', GIFT_CHECKOUT_INR: origin + '/checkout/india' });

async function notify(id, type, object) {
  const raw = JSON.stringify({ id, type, data: { object } });
  const timestamp = Math.floor(Date.now()/1000);
  const mac = createHmac('sha256','test').update(timestamp + '.' + raw).digest('hex');
  return localFetch(origin + '/api/stripe-webhook', { method: 'POST', body: raw,
    headers: { 'stripe-signature': 't=' + timestamp + ',v1=' + mac } });
}

let browser;
try {
  browser = await chromium.launch({ channel: 'chrome', headless: true });
  const context = await browser.newContext({ timezoneId: 'Europe/Amsterdam', permissions: ['clipboard-read','clipboard-write'] });
  context.setDefaultTimeout(10000);
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  for (const [index, [name,email]] of [['',''],['Maya',''],['','friend@example.test'],['Zoë','friend@example.test']].entries()) {
    await page.goto(origin);
    await page.getByRole('link', { name: 'Gift Lucky Dangle', exact: true }).click();
    await page.getByLabel('Recipient’s name').fill(name);
    await page.getByLabel('Recipient’s email').fill(email);
    await page.getByRole('button', { name: 'Continue to checkout' }).click();
    await page.waitForURL('**/checkout/global?*');
    const session = { id: 'cs_test_' + index, payment_intent: 'pi_' + index, metadata: { license_kind: 'gift' },
      payment_status: 'unpaid', customer_details: { name: 'The Buyer', email: 'buyer@example.test' },
      client_reference_id: new URL(page.url()).searchParams.get('client_reference_id') };
    assert.ok(session.client_reference_id);
    sessions.set(session.id, session);
    const returnUrl = origin + '/api/lucky-token?session_id=' + session.id;
    assert.equal((await notify('waiting'+index, 'checkout.session.completed', session)).status,200);
    await page.goto(returnUrl);
    assert.ok(page.url().endsWith('#pending'));
    session.payment_status = 'paid';
    // Alternate webhook-first (buyer closed checkout) and redirect-first.
    if (index % 2) await page.goto(returnUrl);
    failRecipient = index === 3;
    const event = 'paid'+index;
    const result = await notify(event, 'checkout.session.async_payment_succeeded', session);
    assert.equal(result.status, failRecipient ? 400 : 200);
    if (failRecipient) {
      failRecipient = false;
      assert.equal((await notify(event,'checkout.session.async_payment_succeeded',session)).status,200);
    }
    await page.goto(returnUrl);
    assert.match(new URL(page.url()).hash,/^#[\w-]{32}$/);
    const originalToken = new URL(page.url()).hash;
    await page.goto(returnUrl + '&gift=1');
    await page.getByRole('heading', { name: 'Your gift is ready' }).waitFor();
    assert.equal(new URL(page.url()).hash, originalToken);
    const share = page.getByRole('button', { name: 'Copy gift link' });
    await share.click();
    const link = await page.evaluate(() => navigator.clipboard.readText());
    const buyerMail = emails.get('gift/' + session.id + '/buyer');
    assert.deepEqual(buyerMail.to, ['buyer@example.test']);
    assert.ok(buyerMail.text.includes(link));
    const recipientMail = emails.get('gift/' + session.id + '/recipient');
    assert.equal(Boolean(recipientMail), Boolean(email));
    if (email) { assert.deepEqual(recipientMail.to,[email]); assert.ok(recipientMail.text.includes(link)); }
    await page.goto(link);
    if (!name) {
      await page.getByText('Add your name to the gift').click();
      await page.getByLabel('Your name').fill('Friend');
      await page.getByRole('button',{name:'Save name'}).click();
    }
    await page.getByRole('heading', { name: 'A little luck for ' + (name || 'Friend'), exact:true }).waitFor();
    await page.getByRole('link',{name:'Get Lucky Dangle'}).click();
    await page.getByRole('button',{name:'Make it '+(name || 'Friend')+'’s'}).waitFor();
    for (const platform of ['mac','windows']) {
      const installer = await page.locator('[data-download-platform='+platform+']').getAttribute('href');
      assert.ok((await stat(new URL('dist'+installer,site))).size > 10000);
    }
    assert.equal((await notify('replay'+index,'checkout.session.completed',session)).status,200);
    assert.equal((await db.query('SELECT count(*)::int AS n FROM gift_orders WHERE session_id=$1',[session.id])).rows[0].n,1);
    await notify('partial'+index,'charge.refunded',{payment_intent:session.payment_intent,amount:777,amount_refunded:300});
    await page.goto(link);
    await page.getByRole('link',{name:'Get Lucky Dangle'}).waitFor();
    await notify('full'+index,'charge.refunded',{payment_intent:session.payment_intent,refunded:true});
    await page.reload();
    await page.getByText('This gift is unavailable.').waitFor();
    await page.goto(returnUrl);
    assert.ok(page.url().endsWith('#unavailable'));
    console.log('Passed checkout, emails, sharing, downloads, retries and refunds for optional fields:',index);
  }
  const mobile = await browser.newContext({ timezoneId:'Asia/Kolkata',userAgent:'Mozilla/5.0 (iPhone)',viewport:{width:390,height:844} });
  const phone = await mobile.newPage();
  await phone.goto(origin+'/gift');
  await phone.getByText('₹201',{exact:true}).waitFor();
  await phone.getByRole('button',{name:'Continue to checkout'}).click();
  await phone.waitForURL('**/checkout/india?*');
  const mobileSession = { ...sessions.get('cs_test_0'), id:'cs_test_phone',payment_intent:'pi_phone',
    client_reference_id:new URL(phone.url()).searchParams.get('client_reference_id') };
  sessions.set(mobileSession.id,mobileSession);
  await notify('mobile-paid','checkout.session.completed',mobileSession);
  const mobileLink = emails.get('gift/cs_test_phone/buyer').text.split('\n').pop();
  await mobile.addInitScript(() => Object.defineProperty(navigator, 'share', {value:async data => { window.sharedGift = data.url; }}));
  await phone.goto(mobileLink);
  await phone.getByRole('button',{name:'Send to my computer'}).click();
  assert.equal(await phone.evaluate(()=>window.sharedGift),mobileLink);
  await phone.getByRole('link',{name:'Get Lucky Dangle'}).click();
  await phone.getByRole('button',{name:'Send it to your desk'}).click();
  assert.equal(await phone.evaluate(()=>window.sharedGift),mobileLink);
  assert.equal(acceptedKeys.length, new Set(acceptedKeys).size);
  const promo = { ...mobileSession, id: 'cs_test_promo', payment_status: 'no_payment_required',
    amount_total: 0, payment_intent: null };
  assert.equal((await notify('promo-paid','checkout.session.completed',promo)).status,200);
  assert.ok(emails.has('gift/cs_test_promo/buyer'));
  assert.deepEqual(errors,[]);
  console.log('Passed India checkout routing.');
} finally {
  await browser?.close();
  server.closeAllConnections();
  await new Promise(resolve=>server.close(resolve));
  await db.close();
}
