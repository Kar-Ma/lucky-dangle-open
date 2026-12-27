import { Client, neon } from '@neondatabase/serverless';

export function createNeonSql(connectionString) {
  if (!connectionString) throw new Error('Database connection string is missing');
  return neon(connectionString);
}

export function createNeonClient(connectionString) {
  if (!connectionString) throw new Error('Database connection string is missing');
  return new Client(connectionString);
}
