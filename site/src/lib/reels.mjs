// Reels people have posted about Lucky Dangle, shown on the homepage and
// the discount page. Each id is the Instagram shortcode; the poster is the
// reel's cover frame, saved to /public/reels/<id>.jpg so the page makes no
// request to Instagram until a visitor chooses to play one.
//
// To add a reel: save its cover frame (from the /p/<id>/embed/ page) to
// site/public/reels/<id>.jpg at 480px wide, then append it here. Community
// reels lead; the maker's own sits last.
//
// CHECK THE AUDIO before adding: a reel whose embed header names a song
// instead of "Original audio" refuses to play in the embed and only offers
// a Watch-on-Instagram link (ad_natkal's DclzxZQorrq was dropped for this
// on Sep 1). Since Sep 14 such reels may still join the shelf with
// `embed: false`: their card links out to the reel on Instagram in a new
// tab (an arrow chip instead of a play glyph) and the lightbox skips them.
export const REELS = [
  {
    id: 'Dcn1DbYSSad',
    handle: 'technikindia',
    alt: 'A lemon-and-chilies charm dangling over a Mac desktop',
  },
  {
    id: 'DcSwGDGAKcw',
    handle: 'katekara_unfiltered',
    alt: 'A creator talking about hanging a lucky charm on her screen',
  },
  {
    id: 'DcQ7W97N4GZ',
    handle: 'panda_pandare',
    alt: 'The lemon charm swaying over a video editing timeline',
  },
  {
    id: 'DcB-lx_xTMm',
    handle: 'decodewithvikrant',
    alt: 'A teaser about a mystery app hidden on a phone home screen',
  },
  {
    id: 'DdCEfTfyUZ2',
    handle: 'dusktillus',
    // Licensed audio (the song Rasagulla): Instagram refuses embedded
    // playback, so this card links out instead of opening the lightbox.
    embed: false,
    alt: 'A delighted couple with the lemon charm hanging on their MacBook, captioned Thirusti Elumichai in MacBook',
  },
  {
    id: 'Db8M3GVM3gJ',
    handle: 'karthik.mahadeva',
    maker: true,
    alt: 'Karthik smiling, captioned “I built something silly”',
  },
];

export const reelURL = (reel) => `https://www.instagram.com/p/${reel.id}/`;
export const reelEmbedURL = (reel) => `https://www.instagram.com/p/${reel.id}/embed/`;
export const reelPoster = (reel) => `/reels/${reel.id}.jpg`;
