// The photo charms' samples on the website. Swap a photo by dropping a file
// in site/public/photos and editing its line; crop is the centre of the
// square (0..1) and its zoom, the same crop the apps' editors save.
//
// Provenance: copied from Karthik's Wallet Photo project
// (public/examples/*-original.webp, 800 x 1000), generated with OpenAI image
// generation on 17 Sep 2026. The people and the dog are fictional; no real
// person's likeness or customer photo. Prompts: Wallet Photo
// Artwork/PROVENANCE.md.
export const PRINT_SAMPLES = [
  { src: '/photos/family.webp', crop: { x: 0.5, y: 0.42, zoom: 1.12 }, note: 'Sunday cherries' },
  { src: '/photos/dog.webp', crop: { x: 0.5, y: 0.4, zoom: 1.25 }, note: 'good boy' },
  { src: '/photos/place.webp', crop: { x: 0.5, y: 0.5, zoom: 1 }, note: 'next summer' },
];

export const LOCKET_SAMPLE = {
  src: '/photos/couple.webp', crop: { x: 0.52, y: 0.36, zoom: 1.55 }, design: 'heart',
};
