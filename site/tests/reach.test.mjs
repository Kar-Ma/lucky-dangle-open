import test from 'node:test';
import assert from 'node:assert/strict';
import { FEEDS, feedVersion, reachCountingEnabled, recordFeedHit } from '../server/reach.mjs';

test('both update feeds are counted, nothing else', () => {
  assert.equal(FEEDS['/appcast.xml'], 'mac-appcast');
  assert.equal(FEEDS['/windows/latest.json'], 'windows-manifest');
  assert.equal(Object.keys(FEEDS).length, 2);
});

test('counting is off unless explicitly switched on', () => {
  assert.equal(reachCountingEnabled({}), false);
  assert.equal(reachCountingEnabled(undefined), false);
  assert.equal(reachCountingEnabled({ REACH_COUNTING: '0' }), false);
  assert.equal(reachCountingEnabled({ REACH_COUNTING: 'true' }), false);
  assert.equal(reachCountingEnabled({ REACH_COUNTING: '1' }), true);
});

test('app versions parse from real user agents', () => {
  assert.equal(feedVersion('Lucky Dangle/1.5 Sparkle/2.6.4'), '1.5');
  assert.equal(feedVersion('LuckyDangle/1.1.3 (Windows)'), '1.1.3');
  assert.equal(feedVersion('LuckyDangle/1.5 Sparkle/2.6.4'), '1.5');
  assert.equal(feedVersion('Lucky Dangle/? Sparkle/2.6.4'), '');
  assert.equal(feedVersion('tauri-plugin-updater/2.10.1'), '');
  assert.equal(feedVersion('luckydangle 1.0.0'), '1.0.0');
  assert.equal(feedVersion('curl/8.6.0'), '');
  assert.equal(feedVersion(null), '');
});

test('hits upsert by day, feed, and version', async () => {
  const queries = [];
  const sql = { async query(text, params) { queries.push({ text, params }); } };
  await recordFeedHit(sql, 'mac-appcast', '1.5');
  assert.equal(queries.length, 1);
  assert.match(queries[0].text, /ON CONFLICT \(day, feed, app_version\)/);
  assert.deepEqual(queries[0].params, ['mac-appcast', '1.5']);
});
