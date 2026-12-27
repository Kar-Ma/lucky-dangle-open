import { createHash } from 'node:crypto';

export function hashIdentifier(value) {
  return createHash('sha256').update(String(value)).digest('base64url');
}
