import {
  createCipheriv,
  createDecipheriv,
  createHmac,
  hkdfSync,
  randomBytes,
} from 'node:crypto';

const VERSION = 'ev1';
const ALGORITHM = 'aes-256-gcm';

function decodeKey(value) {
  if (Buffer.isBuffer(value)) return value;
  if (typeof value !== 'string' || value.length === 0) {
    throw new Error('Email encryption key is missing');
  }
  const key = Buffer.from(value, 'base64url');
  if (key.length !== 32) throw new Error('Email encryption key must contain 32 bytes');
  return key;
}

function decodePart(value) {
  if (!/^[A-Za-z0-9_-]+$/.test(value)) throw new Error('Invalid encrypted email');
  return Buffer.from(value, 'base64url');
}

export class EmailVault {
  constructor(key) {
    const masterKey = decodeKey(key);
    this.encryptionKey = Buffer.from(hkdfSync(
      'sha256',
      masterKey,
      Buffer.alloc(0),
      'lucky-dangle/email-encryption/v1',
      32,
    ));
    this.lookupKey = Buffer.from(hkdfSync(
      'sha256',
      masterKey,
      Buffer.alloc(0),
      'lucky-dangle/email-lookup/v1',
      32,
    ));
  }

  lookupHash(email) {
    if (typeof email !== 'string' || email.length === 0) throw new Error('Email is missing');
    return createHmac('sha256', this.lookupKey).update(email).digest('base64url');
  }

  encrypt(email) {
    if (typeof email !== 'string' || email.length === 0) throw new Error('Email is missing');
    const iv = randomBytes(12);
    const cipher = createCipheriv(ALGORITHM, this.encryptionKey, iv);
    cipher.setAAD(Buffer.from(VERSION));
    const ciphertext = Buffer.concat([cipher.update(email, 'utf8'), cipher.final()]);
    const tag = cipher.getAuthTag();
    return [VERSION, iv.toString('base64url'), ciphertext.toString('base64url'), tag.toString('base64url')].join('.');
  }

  decrypt(value) {
    if (typeof value !== 'string') throw new Error('Invalid encrypted email');
    const [version, ivPart, ciphertextPart, tagPart, extra] = value.split('.');
    if (version !== VERSION || !ivPart || !ciphertextPart || !tagPart || extra !== undefined) {
      throw new Error('Invalid encrypted email');
    }
    const decipher = createDecipheriv(ALGORITHM, this.encryptionKey, decodePart(ivPart));
    decipher.setAAD(Buffer.from(VERSION));
    decipher.setAuthTag(decodePart(tagPart));
    return Buffer.concat([
      decipher.update(decodePart(ciphertextPart)),
      decipher.final(),
    ]).toString('utf8');
  }
}
