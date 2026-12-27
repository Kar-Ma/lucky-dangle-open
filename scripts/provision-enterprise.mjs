#!/usr/bin/env node
import { normalizeEmail } from '../site/server/licensing.mjs';
import { createNeonSql } from '../site/server/neon-client.mjs';
import { PostgresStore } from '../site/server/postgres-store.mjs';

function args() {
  const values = {};
  for (let index = 2; index < process.argv.length; index += 2) {
    const key = process.argv[index]?.replace(/^--/, '');
    const value = process.argv[index + 1];
    if (!key || value === undefined) throw new Error('Arguments must be --name value pairs');
    values[key] = value;
  }
  return values;
}

const input = args();
const adminEmail = normalizeEmail(input.admin);
const domain = String(input.domain || '').trim().toLowerCase();
const slug = String(input.slug || '').trim().toLowerCase();
const seats = Number(input.seats);
const stripeSessionId = input['stripe-session'] || null;
const stripePaymentIntentId = input['stripe-payment-intent'] || null;
if (!input.name || !adminEmail || !/^[a-z0-9.-]+$/.test(domain) ||
    !/^[a-z0-9-]+$/.test(slug) || !Number.isSafeInteger(seats) || seats < 1) {
  throw new Error('Required: --slug, --name, --domain, --admin, and a positive integer --seats');
}
if (!adminEmail.endsWith(`@${domain}`)) throw new Error('Administrator email must use the company domain');
if (stripeSessionId && !/^cs_[A-Za-z0-9_]+$/.test(stripeSessionId)) {
  throw new Error('--stripe-session must be a Stripe Checkout Session ID');
}
if (stripePaymentIntentId && !/^pi_[A-Za-z0-9_]+$/.test(stripePaymentIntentId)) {
  throw new Error('--stripe-payment-intent must be a Stripe Payment Intent ID');
}

if (!process.env.DATABASE_URL || !process.env.DATA_ENCRYPTION_KEY) {
  throw new Error('Missing DATABASE_URL or DATA_ENCRYPTION_KEY');
}
const store = new PostgresStore({
  sql: createNeonSql(process.env.DATABASE_URL),
  encryptionKey: process.env.DATA_ENCRYPTION_KEY,
});
const now = new Date().toISOString();
const organization = {
  slug,
  name: input.name,
  domain,
  adminEmail,
  seatLimit: seats,
  status: input.status === 'active' ? 'active' : 'pending',
  stripeSessionId,
  stripePaymentIntentId,
  createdAt: now,
  updatedAt: now,
};
const stored = await store.putOrganization(organization);
console.log(JSON.stringify(stored, null, 2));
