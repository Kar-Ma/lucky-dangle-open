// The reel catalog as JSON, generated at build time from the same
// src/lib/reels.mjs that feeds every ReelStrip on this site. Other sites
// (karthikmahadevan.com's Lucky Dangle impact section) render their reel
// walls from this file, so adding a reel to reels.mjs updates them all on
// the next deploy of THIS site, with no changes anywhere else.
//
// Served with Access-Control-Allow-Origin: * (see vercel.json) so other
// origins can fetch it; poster URLs are absolute for the same reason.
import { REELS, reelURL, reelPoster } from '../lib/reels.mjs';

const SITE = 'https://luckydangle.app';

export function GET() {
  const reels = REELS.map((reel) => ({
    id: reel.id,
    handle: reel.handle,
    maker: Boolean(reel.maker),
    // false = licensed audio; consumers link the card out to Instagram
    // instead of opening their embed player.
    embeddable: reel.embed !== false,
    alt: reel.alt,
    url: reelURL(reel),
    poster: SITE + reelPoster(reel),
  }));
  return new Response(JSON.stringify({ reels }, null, 2), {
    headers: {
      'Content-Type': 'application/json',
      // The static production file gets this from vercel.json; setting it
      // here too makes dev and preview servers behave the same.
      'Access-Control-Allow-Origin': '*',
    },
  });
}
