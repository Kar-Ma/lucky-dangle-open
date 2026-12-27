import test from 'node:test';
import assert from 'node:assert/strict';
import { detectDownloadPlatform } from '../src/lib/platform.mjs';

test('prefers Windows for modern and legacy Windows platform signals', () => {
  assert.equal(detectDownloadPlatform({ userAgentDataPlatform: 'Windows' }), 'windows');
  assert.equal(detectDownloadPlatform({ platform: 'Win32' }), 'windows');
});

test('prefers Mac for modern and legacy Mac platform signals', () => {
  assert.equal(detectDownloadPlatform({ userAgentDataPlatform: 'macOS' }), 'mac');
  assert.equal(detectDownloadPlatform({ platform: 'MacIntel' }), 'mac');
});

test('does not mistake phones or iPads using desktop mode for a Mac', () => {
  assert.equal(detectDownloadPlatform({ userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)' }), 'mobile');
  assert.equal(detectDownloadPlatform({ platform: 'MacIntel', userAgent: 'Mozilla/5.0 (Macintosh)', maxTouchPoints: 5 }), 'mobile');
  assert.equal(detectDownloadPlatform({ userAgentDataPlatform: 'Android', userAgent: 'Mozilla/5.0 (Linux; Android 15)' }), 'mobile');
});

test('keeps an unknown platform unknown', () => {
  assert.equal(detectDownloadPlatform({ platform: 'Linux x86_64' }), 'unknown');
});
