#!/usr/bin/env node
import { readFile, readdir } from 'node:fs/promises';
import { createNeonClient } from '../site/server/neon-client.mjs';

const connectionString = process.env.DATABASE_URL;
if (!connectionString) throw new Error('Missing DATABASE_URL');

const dir = new URL('../site/sql/', import.meta.url);
const files = (await readdir(dir)).filter((f) => f.endsWith('.sql')).sort();
const client = createNeonClient(connectionString);
try {
  await client.connect();
  for (const file of files) {
    await client.query(await readFile(new URL(file, dir), 'utf8'));
    console.log(`applied ${file}`);
  }
  console.log('Lucky Dangle delivery schema is ready.');
} finally {
  await client.end();
}
