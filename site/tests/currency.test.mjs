import assert from 'node:assert/strict';
import test from 'node:test';

import { detectCurrency } from '../src/lib/currency.mjs';

test('Indian timezone overrides an en-GB language preference', () => {
  assert.equal(detectCurrency({
    languages: ['en-GB'],
    timeZone: 'Asia/Kolkata',
  }), 'INR');
});

test('legacy Indian timezone alias also returns rupees', () => {
  assert.equal(detectCurrency({
    languages: ['en-GB'],
    timeZone: 'Asia/Calcutta',
  }), 'INR');
});

test('regional language falls back to rupees without a useful timezone', () => {
  assert.equal(detectCurrency({
    languages: ['en-IN', 'en-GB'],
    timeZone: 'UTC',
  }), 'INR');
});

test('timezone wins for a visitor currently outside their language region', () => {
  assert.equal(detectCurrency({
    languages: ['en-IN'],
    timeZone: 'Europe/London',
  }), 'GBP');
});

test('supported storefront regions retain their existing currencies', () => {
  assert.equal(detectCurrency({ languages: ['ja-JP'], timeZone: 'Asia/Tokyo' }), 'JPY');
  assert.equal(detectCurrency({ languages: ['en-GB'], timeZone: 'Europe/London' }), 'GBP');
  assert.equal(detectCurrency({ languages: ['en-GB'], timeZone: 'Europe/Amsterdam' }), 'EUR');
  assert.equal(detectCurrency({ languages: ['fr-FR'], timeZone: 'UTC' }), 'EUR');
});

test('unsupported and malformed signals safely fall back to dollars', () => {
  assert.equal(detectCurrency({ languages: ['not_a_locale'], timeZone: 'UTC' }), 'USD');
  assert.equal(detectCurrency(), 'USD');
});
