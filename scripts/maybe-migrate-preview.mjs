#!/usr/bin/env node
// Operational helper: applies the idempotent site/sql migrations to the
// PRACTICE database during a Vercel Preview build, but only when the deploy
// explicitly opts in with --build-env PREVIEW_RUN_MIGRATION=1. It refuses to
// run anywhere else and never touches the shared/production DATABASE_URL.
// Production migrations stay a deliberate local step (npm run db:migrate
// with the production URL in the shell), per the runbook.
import { readFile, readdir } from 'node:fs/promises';

const env = process.env;
if (env.PREVIEW_RUN_MIGRATION !== '1') process.exit(0);
if (env.VERCEL_ENV !== 'preview' || !env.PREVIEW_DATABASE_URL) {
  console.log('[preview-migrate] refused: preview build with PREVIEW_DATABASE_URL required');
  process.exit(0);
}

const { createNeonClient } = await import('../site/server/neon-client.mjs');
const dir = new URL('../site/sql/', import.meta.url);
const files = (await readdir(dir)).filter((f) => f.endsWith('.sql')).sort();
const client = createNeonClient(env.PREVIEW_DATABASE_URL);
try {
  await client.connect();
  for (const file of files) {
    await client.query(await readFile(new URL(file, dir), 'utf8'));
    console.log(`[preview-migrate] applied ${file}`);
  }
  // Test fixture, PRACTICE BRANCH ONLY: point the copied example row's
  // administrator at the test inbox so the real branded admin page can be
  // exercised end to end without emailing a real customer.
  if (env.PREVIEW_FIXTURE_MIRCHI_ADMIN === '1' && env.DATA_ENCRYPTION_KEY) {
    const { EmailVault } = await import('../site/server/email-vault.mjs');
    const vault = new EmailVault(env.DATA_ENCRYPTION_KEY);
    await client.query(
      'UPDATE licensing_organizations SET admin_email_hash = $1 WHERE slug = $2',
      [vault.lookupHash('owner@example.com'), 'example-co'],
    );
    await client.query(
      'UPDATE licensing_organizations SET admin_email_hash = $1 WHERE slug = $2',
      [vault.lookupHash('parked-admin@preview.invalid'), 'preview-org'],
    );
    console.log('[preview-migrate] example-co practice admin points at the test inbox');
  }
  if (env.PREVIEW_PRINT_REACH === '1') {
    const { rows } = await client.query(
      'SELECT day, feed, app_version, hits FROM reach_counters ORDER BY day DESC, feed LIMIT 20',
    );
    console.log(`[preview-migrate] reach: ${JSON.stringify(rows)}`);
  }
} finally {
  await client.end();
}
