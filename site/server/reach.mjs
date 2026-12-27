// Privacy-preserving reach counters. Both apps already poll their update
// feeds (Sparkle roughly daily while running; Windows once per launch), so
// counting those requests gives a directional installed-base measure with
// zero new data collection: no identifiers, no IPs, only day + feed +
// app-version totals. Never present these as exact installs or as a piracy
// count. Edge-safe: no node: imports.

export const FEEDS = Object.freeze({
  '/appcast.xml': 'mac-appcast',
  '/windows/latest.json': 'windows-manifest',
});

// Counting is OFF unless REACH_COUNTING=1. Every counted hit wakes Neon,
// and feed polls arrive around the clock, so leaving it on keeps the
// database from ever scaling to zero (it burned 80 of the free plan's 100
// monthly CU-hours by Sep 17, 2026). Turn it on for a sampling week, read
// the counters, turn it off again.
export function reachCountingEnabled(env) {
  return env?.REACH_COUNTING === '1';
}

// What the apps really send: Sparkle builds "<CFBundleDisplayName>/<version>
// Sparkle/<x>", and the display name has a space — "Lucky Dangle/1.5
// Sparkle/2.6" (the first weeks of counters lost every version to that
// space). Windows sends "LuckyDangle/1.1.3 (Windows)" from the release after
// 1.1.2; older builds send the plugin default "tauri-plugin-updater/x",
// which carries no app version. Unknown agents count with an empty version
// rather than being dropped.
export function feedVersion(userAgent) {
  const match = /Lucky ?Dangle[/ ](\d+[\w.-]*)/i.exec(String(userAgent || ''));
  return match ? match[1].slice(0, 20) : '';
}

export async function recordFeedHit(sql, feed, version) {
  await sql.query(`
    INSERT INTO reach_counters (day, feed, app_version, hits)
    VALUES (CURRENT_DATE, $1, $2, 1)
    ON CONFLICT (day, feed, app_version)
    DO UPDATE SET hits = reach_counters.hits + 1
  `, [feed, version]);
}
