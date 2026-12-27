#!/usr/bin/env node
import { normalizeEmail } from '../site/server/licensing.mjs';
import { createNeonSql } from '../site/server/neon-client.mjs';
import { PostgresStore } from '../site/server/postgres-store.mjs';

function parseArgs() {
  const [command, ...rest] = process.argv.slice(2);
  const values = { command, apply: rest.includes('--apply') };
  for (let index = 0; index < rest.length; index += 1) {
    if (rest[index] === '--apply') continue;
    if (!rest[index].startsWith('--') || rest[index + 1] === undefined) {
      throw new Error('Options must be written as --name value');
    }
    values[rest[index].slice(2)] = rest[index + 1];
    index += 1;
  }
  return values;
}

function usage() {
  return [
    'Read-only:',
    '  entitlement --email buyer@example.com',
    '  organization --slug company-slug',
    '',
    'Repairs (preview by default; add --apply to write):',
    '  set-entitlement-status --id ent_... --status active|refunded|blocked',
    '  set-organization-status --slug company-slug --status pending|active|refunded|blocked',
    '  release-seat --slug company-slug --email employee@example.com',
  ].join('\n');
}

const input = parseArgs();
if (!process.env.DATABASE_URL || !process.env.DATA_ENCRYPTION_KEY) {
  throw new Error('Missing DATABASE_URL or DATA_ENCRYPTION_KEY');
}
const store = new PostgresStore({
  sql: createNeonSql(process.env.DATABASE_URL),
  encryptionKey: process.env.DATA_ENCRYPTION_KEY,
});

let result;
if (input.command === 'entitlement') {
  const email = normalizeEmail(input.email);
  if (!email) throw new Error('A valid --email is required');
  result = await store.findEntitlementByEmail(email);
} else if (input.command === 'organization') {
  if (!/^[a-z0-9-]+$/.test(input.slug || '')) throw new Error('A valid --slug is required');
  const organization = await store.getOrganization(input.slug);
  result = organization ? {
    ...organization,
    invitations: await store.listInvitations(input.slug),
  } : null;
} else if (input.command === 'set-entitlement-status') {
  if (!input.id || !['active', 'refunded', 'blocked'].includes(input.status)) {
    throw new Error('Valid --id and --status are required');
  }
  if (!input.apply) {
    result = { dryRun: true, action: input.command, id: input.id, status: input.status };
  } else {
    result = await store.setEntitlementStatus(input.id, input.status);
  }
} else if (input.command === 'set-organization-status') {
  if (!/^[a-z0-9-]+$/.test(input.slug || '') ||
      !['pending', 'active', 'refunded', 'blocked'].includes(input.status)) {
    throw new Error('Valid --slug and --status are required');
  }
  if (!input.apply) {
    result = { dryRun: true, action: input.command, slug: input.slug, status: input.status };
  } else {
    result = await store.setOrganizationStatus(input.slug, input.status);
  }
} else if (input.command === 'release-seat') {
  const email = normalizeEmail(input.email);
  if (!/^[a-z0-9-]+$/.test(input.slug || '') || !email) {
    throw new Error('Valid --slug and --email are required');
  }
  if (!input.apply) {
    result = { dryRun: true, action: input.command, slug: input.slug, email };
  } else {
    result = { released: await store.releaseOrganizationMember(input.slug, email) };
  }
} else {
  throw new Error(`Unknown command.\n\n${usage()}`);
}

console.log(JSON.stringify(result, null, 2));
