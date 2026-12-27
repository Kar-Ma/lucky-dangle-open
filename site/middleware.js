// Vercel Edge Middleware: counts update-feed requests without touching how
// the static files are served. Strictly fail-open — the appcast and Windows
// manifest are load-bearing for every installed app, so any counting error
// must be invisible. The count runs via waitUntil after the response is
// already on its way. Off unless REACH_COUNTING=1 (see server/reach.mjs).
import { neon } from '@neondatabase/serverless';
import { FEEDS, feedVersion, reachCountingEnabled, recordFeedHit } from './server/reach.mjs';

export const config = {
  matcher: ['/appcast.xml', '/windows/latest.json'],
};

export default function middleware(request, context) {
  try {
    if (!reachCountingEnabled(process.env)) return undefined;
    const feed = FEEDS[new URL(request.url).pathname];
    const databaseUrl = process.env.VERCEL_ENV === 'preview' && process.env.PREVIEW_DATABASE_URL
      ? process.env.PREVIEW_DATABASE_URL
      : process.env.DATABASE_URL;
    if (feed && databaseUrl) {
      const version = feedVersion(request.headers.get('user-agent'));
      context.waitUntil(
        recordFeedHit(neon(databaseUrl), feed, version).catch(() => {}),
      );
    }
  } catch {
    // Counting must never affect the response.
  }
  return undefined;
}
