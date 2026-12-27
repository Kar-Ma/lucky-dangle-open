import { createNeonSql } from './neon-client.mjs';
import { EnterpriseService } from './enterprise-service.mjs';
import { PostgresStore } from './postgres-store.mjs';
import { ResendMailer } from './resend.mjs';

function required(name) {
  const value = process.env[name];
  if (!value) throw new Error(`Missing ${name}`);
  return value;
}

// Preview deployments use their own Neon branch when PREVIEW_DATABASE_URL is
// set, so tests can never touch production rows. A separate variable name is
// used because the integration-managed DATABASE_URL spans both environments
// and cannot be safely overridden per environment.
export function resolveDatabaseUrl(environment = process.env) {
  if (environment.VERCEL_ENV === 'preview' && environment.PREVIEW_DATABASE_URL) {
    return environment.PREVIEW_DATABASE_URL;
  }
  return environment.DATABASE_URL;
}

export function resolvePublicOrigin(environment = process.env) {
  if (environment.PUBLIC_ORIGIN) return environment.PUBLIC_ORIGIN;
  if (environment.VERCEL_ENV === 'preview' && environment.VERCEL_URL) {
    return `https://${environment.VERCEL_URL}`;
  }
  return 'https://luckydangle.app';
}

export function createStore() {
  const url = resolveDatabaseUrl();
  if (!url) throw new Error('Missing DATABASE_URL');
  return new PostgresStore({
    sql: createNeonSql(url),
    encryptionKey: required('DATA_ENCRYPTION_KEY'),
  });
}

export function stampPrivateKey() {
  return required('LICENSE_PRIVATE_KEY_PEM').replaceAll('\\n', '\n');
}

export function createDeliveryRuntime() {
  const origin = resolvePublicOrigin();
  const store = createStore();
  const mailer = new ResendMailer({
    apiKey: required('RESEND_API_KEY'),
    origin,
    from: process.env.RESEND_FROM || 'Lucky Dangle <hello@mail.luckydangle.com>',
  });
  const enterprise = new EnterpriseService({
    store,
    mailer,
    claimSecret: required('ACTIVATION_CLAIM_SECRET'),
    licensePrivateKey: stampPrivateKey(),
  });
  return { store, mailer, enterprise, origin };
}
