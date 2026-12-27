import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { join } from 'node:path';

// Build-time release lookups. Resolved from the project root (astro build
// runs with cwd = site/), NOT from import.meta.url: compiled chunk locations
// broke URL-relative paths for deeper pages, which is why the enterprise
// pages silently lost their Windows card.
function publicDir() {
  for (const candidate of [join(process.cwd(), 'public'), join(process.cwd(), 'site', 'public')]) {
    if (existsSync(candidate)) return candidate;
  }
  return join(process.cwd(), 'public');
}

// The latest Mac release from the appcast — the source of truth release.sh
// maintains — so no page ever carries a stale hardcoded version.
export function latestMacRelease() {
  try {
    const appcast = readFileSync(join(publicDir(), 'appcast.xml'), 'utf8');
    const enclosure = appcast.match(/enclosure url="https:\/\/luckydangle\.app(\/releases\/[^"]+)"[\s\S]*?sparkle:version="([^"]+)"/);
    if (enclosure) return { href: enclosure[1], version: enclosure[2] };
  } catch {}
  return { href: '/releases/LuckyDangle-1.6.dmg', version: '1.6' };
}

// The latest Windows release from its manifest; null when none is published.
export function latestWindowsRelease() {
  try {
    const dir = join(publicDir(), 'windows');
    const version = JSON.parse(readFileSync(join(dir, 'latest.json'), 'utf8')).version;
    const named = `LuckyDangle-${version}-setup.exe`;
    if (readdirSync(dir).includes(named)) {
      return { href: `/windows/${named}`, version };
    }
  } catch {}
  return null;
}
