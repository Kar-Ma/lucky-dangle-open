import test from 'node:test';
import assert from 'node:assert/strict';
import { createHmac, generateKeyPairSync } from 'node:crypto';
import { processStripeEvent, verifyStripeSignature } from '../server/stripe-webhook.mjs';

const { privateKey } = generateKeyPairSync('ed25519');

function makeStore() {
  const state = {
    entitlements: new Map(),
    organizations: new Map(),
    webhooks: new Set(),
    statuses: [],
  };
  return {
    state,
    async acquireWebhook(id) {
      if (state.webhooks.has(id)) return false;
      state.webhooks.add(id);
      return true;
    },
    async completeWebhook() {},
    async recordGiftRefund() {},
    async releaseWebhook(id) { state.webhooks.delete(id); },
    async putEntitlement(entitlement) {
      state.entitlements.set(entitlement.id, entitlement);
      return entitlement;
    },
    async getOrganization(slug) { return state.organizations.get(slug) || null; },
    async putOrganization(org) { state.organizations.set(org.slug, org); return org; },
    async findEntitlementByStripeReference(reference) {
      return [...state.entitlements.values()]
        .find((e) => e.stripePaymentIntentId === reference) || null;
    },
    async findOrganizationByStripeReference(reference) {
      return [...state.organizations.values()]
        .find((o) => o.stripePaymentIntentId === reference) || null;
    },
    async setEntitlementStatus(id, status) {
      state.statuses.push([id, status]);
      const entitlement = state.entitlements.get(id);
      if (entitlement) entitlement.status = status;
      return entitlement;
    },
    async setOrganizationStatus(slug, status) { state.statuses.push([slug, status]); },
  };
}

function makeMailer() {
  const sent = [];
  return { sent, async sendPurchaseWelcome(mail) { sent.push(mail); } };
}

const paidEvent = {
  id: 'evt_1',
  type: 'checkout.session.completed',
  data: { object: {
    id: 'cs_1',
    payment_status: 'paid',
    customer_details: { email: 'buyer@example.com', name: 'Priya' },
    payment_intent: 'pi_1',
    metadata: {},
  } },
};

test('paid checkout records the entitlement and sends one welcome email', async () => {
  const store = makeStore();
  const mailer = makeMailer();
  const result = await processStripeEvent(paidEvent, store, 1_800_000_000, mailer, privateKey);
  assert.ok(result.entitlement);
  assert.equal(store.state.entitlements.size, 1);
  assert.equal(mailer.sent.length, 1);
  assert.equal(mailer.sent[0].to, 'buyer@example.com');
  assert.ok(mailer.sent[0].stampToken.startsWith('ldl1.'));
  assert.ok(mailer.sent[0].nameToken.length > 0);
});

test('duplicate events are absorbed without a second email', async () => {
  const store = makeStore();
  const mailer = makeMailer();
  await processStripeEvent(paidEvent, store, 1_800_000_000, mailer, privateKey);
  const second = await processStripeEvent(paidEvent, store, 1_800_000_000, mailer, privateKey);
  assert.equal(second.duplicate, true);
  assert.equal(mailer.sent.length, 1);
});

test('unpaid sessions are ignored', async () => {
  const store = makeStore();
  const event = structuredClone(paidEvent);
  event.id = 'evt_unpaid';
  event.data.object.payment_status = 'unpaid';
  const result = await processStripeEvent(event, store, 1_800_000_000, makeMailer(), privateKey);
  assert.equal(result.ignored, true);
  assert.equal(store.state.entitlements.size, 0);
});

test('organization checkout activates the provisioned organization', async () => {
  const store = makeStore();
  store.state.organizations.set('example-co', {
    slug: 'example-co', status: 'pending', seatLimit: 101,
  });
  const event = structuredClone(paidEvent);
  event.id = 'evt_org';
  event.data.object.metadata = { license_kind: 'organization', organization_slug: 'example-co' };
  const result = await processStripeEvent(event, store, 1_800_000_000, makeMailer(), privateKey);
  assert.equal(result.organization, 'example-co');
  assert.equal(store.state.organizations.get('example-co').status, 'active');
});

test('full refunds flip the ledger; partial refunds do not', async () => {
  const store = makeStore();
  await processStripeEvent(paidEvent, store, 1_800_000_000, makeMailer(), privateKey);
  const partial = await processStripeEvent({
    id: 'evt_partial',
    type: 'charge.refunded',
    data: { object: { refunded: false, amount: 777, amount_refunded: 300, payment_intent: 'pi_1' } },
  }, store);
  assert.equal(partial.partialRefund, true);
  assert.equal(store.state.statuses.length, 0);
  const full = await processStripeEvent({
    id: 'evt_full',
    type: 'charge.refunded',
    data: { object: { refunded: true, amount: 777, amount_refunded: 777, payment_intent: 'pi_1' } },
  }, store);
  assert.ok(full.refunded);
  assert.deepEqual(store.state.statuses.at(-1)?.[1], 'refunded');
});

test('signatures verify and reject correctly', () => {
  const secret = 'whsec_test';
  const body = Buffer.from('{"ok":true}');
  const t = 1_800_000_000;
  const sig = createHmac('sha256', secret).update(`${t}.`).update(body).digest('hex');
  verifyStripeSignature(body, `t=${t},v1=${sig}`, secret, t);
  assert.throws(() => verifyStripeSignature(body, `t=${t},v1=${'0'.repeat(64)}`, secret, t));
  assert.throws(() => verifyStripeSignature(body, `t=${t},v1=${sig}`, secret, t + 3600));
});
