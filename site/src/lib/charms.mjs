import { photoCharmSvg } from './photo-charms.mjs';
// The charm catalog, mirrored from the app's Charm.swift + CharmView.swift +
// BeadsView.swift. Geometry is the app's, verbatim: attach fractions, hang
// offsets, frame sizes, bead stations and palettes. This module is shared by
// the live hero dangle (client) and the static gallery minis (build time).

export const ROPE = {
  count: 12,
  segment: 15.5,
  rest: 11 * 15.5, // 170.5
  hangY: -4,
  // CharmView.beadStations: distances (px) above the rope end — absolute,
  // not fractions, so the stack clears the charm even on short mini ropes.
  stations: [34, 24, 15],
};

// Glass bead palettes from GlassBeadView (light / mid / dark / rim).
export const GLASS = {
  white:      { light: '#ffffff', mid: '#ebebf0', dark: '#9ea1ad', rim: 'rgba(255,255,255,0.35)' },
  gold:       { light: '#ffe685', mid: '#edb52e', dark: '#9e6b0a', rim: 'rgba(255,217,102,0.45)' },
  deepBlue:   { light: '#6b8ce0', mid: '#294294', dark: '#0a1447', rim: 'rgba(128,166,255,0.45)' },
  evergreen: { light:'#8adbA6', mid:'#1a8047', dark:'#083821', rim:'rgba(100,220,150,.4)' },
  lacquerRed: { light: '#ff7a66', mid: '#d4211a', dark: '#6b050a', rim: 'rgba(255,115,89,0.45)' },
  faience:    { light: '#9ef0e3', mid: '#29a69e', dark: '#084f54', rim: 'rgba(140,242,230,0.45)' },
  stripedRed: { light: '#fa7354', mid: '#cc2417', dark: '#700808', rim: 'rgba(255,115,77,0.45)' },
  eyeBlue:    { light: '#477af2', mid: '#2140bf', dark: '#0a146b', rim: 'rgba(140,191,255,0.40)' },
  // Signature pink, matched to the curator's collar (GlassBeadView.rose).
  rose:       { light: '#ff9ed9', mid: '#ed409e', dark: '#8c0f54', rim: 'rgba(255,140,204,0.45)' },
};

// The nimbu-mirchi sprite garland (NimbuMirchiSpriteView.swift): seven
// chilies riding interpolated rope fractions in a squished pile, the lemon
// on the rope end, the coal continuing past it.
export const GARLAND = {
  chiliSizes: [
    [65.2, 16.2], [66.0, 8.2], [55.6, 11.3], [57.8, 12.1],
    [42.3, 11.3], [56.8, 10.1], [59.1, 9.0],
  ],
  lemon: [44, 48.6],
  coal: [21, 18.8],
  coalDrop: 28,
  slotSprite: [1, 4, 2, 6, 0, 3, 5],
  slotJitter: [0.08, -0.12, 0.05, -0.08, 0.13, -0.05, 0.10],
  // spriteChiliSlots: bottom 0.85, spacing 0.04
  slots: [0.61, 0.65, 0.69, 0.73, 0.77, 0.81, 0.85],
};

export const CHARMS = [
  {
    slug: 'nazar', name: 'Nazar boncuğu', origin: 'Turkey and the Mediterranean',
    description: 'A glass eye worn against the evil eye. Give it a flick when you want a little cover.',
    ritual: { kind: 'flick', label: 'Give it a flick' },
    art: { type: 'image', src: '/charms/nazar.png', frame: [64, 64] },
    attach: 0.15, hangOffset: 22.4,
    beads: { small: 'glass:white', big: 'eye', raise: 0, bigSize: 12 },
  },
  {
    slug: 'hamsa', name: 'Hamsa', origin: 'Middle East and North Africa',
    description: 'An open hand carried for protection and good fortune. Give it a flick to send bad luck on its way.',
    ritual: { kind: 'flick', label: 'Give it a flick' },
    art: { type: 'image', src: '/charms/hamsa.png', frame: [64, 84] },
    attach: 0.12, hangOffset: 32.0,
    beads: { small: 'glass:gold', big: 'glass:deepBlue', raise: 0, bigSize: 12 },
  },
  {
    slug: 'nimbu-mirchi', name: 'Nimbu-mirchi', origin: 'India',
    description: 'Seven chilies and a lemon hung at the threshold to turn away misfortune. Replace it with a fresh one when the week is up.',
    ritual: { kind: 'garland', label: 'Hang a fresh garland' },
    art: { type: 'garland' },
    attach: 0.5, hangOffset: 0,
    beads: null,
  },
  {
    slug: 'ghanta', name: 'Ghanta', origin: 'India',
    description: 'A bell rung to clear the air and mark a beginning. Ring it when you make a wish, or before something that matters.',
    ritual: { kind: 'ghanta', label: 'Ring the bell' },
    art: { type: 'image', src: '/charms/ghanta.png', frame: [64, 84] },
    attach: 0.073, hangOffset: 35.9,
    cordEnd: { kind: 'tip', from: [32.0, 5.6], to: [32.0, 12.6] },
    beads: { small: 'glass:gold', big: 'glass:lacquerRed', raise: 0, bigSize: 12 },
  },
  {
    slug: 'drishti-bommai', name: 'Drishti bommai', origin: 'South India',
    description: 'A fierce guardian painted to meet the first bad glance. Repaint it through seven colors whenever you want a fresh start.',
    ritual: { kind: 'drishti', label: 'Repaint the guardian' },
    art: { type: 'image', src: '/charms/drishti-bommai.png', frame: [64, 84] },
    attach: 0.13, hangOffset: 31.1,
    beads: { small: 'glass:gold', big: 'striped', raise: 4, bigSize: 12 },
  },
  {
    slug: 'chinese-knot', name: 'Páncháng jié', origin: 'China',
    description: 'One unbroken red cord tied for good fortune without end. Cinch it gently and let the tassel settle.',
    ritual: { kind: 'knot', label: 'Tie in good fortune' },
    art: { type: 'image', src: '/charms/chinese-knot.png', frame: [64, 84] },
    attach: 0.045, hangOffset: 38.2,
    cordEnd: { kind: 'binding', center: [32.0, 4.3] },
    beads: { small: 'glass:lacquerRed', big: 'glass:gold', raise: 0, bigSize: 12 },
  },
  {
    slug: 'daruma', name: 'Daruma', origin: 'Japan',
    description: 'A wishing doll for goals that take some grit. Paint one eye when you make a wish and the other when it comes true.',
    ritual: { kind: 'daruma', label: 'Make a wish' },
    art: { type: 'image', src: '/charms/daruma.png', frame: [64, 64] },
    attach: 0.14, hangOffset: 23.0,
    beads: { small: 'glass:gold', big: 'glass:white', raise: 0, bigSize: 12 },
  },
  {
    slug: 'maneki-neko', name: 'Maneki-neko', origin: 'Japan',
    description: 'A beckoning cat that invites good fortune in. Call on it and watch its raised paw wave.',
    ritual: { kind: 'maneki', label: 'Beckon good fortune' },
    art: { type: 'image', src: '/charms/maneki-neko.png', frame: [64, 84] },
    attach: 0.13, hangOffset: 31.1,
    beads: { small: 'glass:gold', big: 'glass:lacquerRed', raise: 4, bigSize: 12 },
  },
  {
    slug: 'horseshoe', name: 'Horseshoe', origin: 'Europe and the Americas',
    description: 'Hung points up so the luck stays put. A good flick is all this one needs.',
    ritual: { kind: 'flick', label: 'Give it a flick' },
    art: { type: 'image', src: '/charms/horseshoe.png', frame: [64, 84] },
    attach: 0.12, hangOffset: 31.9,
    cordEnd: { kind: 'tip', from: [32.2, 9.7], to: [32.2, 14.3] },
    beads: { small: 'hexnut', big: 'horsehead', raise: 0, bigSize: 20 },
  },
  {
    slug: 'scarab', name: 'Scarab', origin: 'Ancient Egypt',
    description: 'An ancient amulet for renewal and new beginnings. Spread its ceremonial wings for a moment, then let them rest.',
    ritual: { kind: 'scarab', label: 'Spread the wings' },
    art: { type: 'image', src: '/charms/scarab.png', frame: [140.5, 107] },
    attach: 0.184, hangOffset: 33.8,
    cordEnd: { kind: 'tip', from: [70.25, 19.2], to: [70.25, 25.0] },
    beads: { small: 'glass:gold', big: 'glass:faience', raise: 4, bigSize: 12 },
  },
  {
    slug: 'himmeli', name: 'Himmeli', origin: 'Finland',
    description: 'A rye-straw tradition for inviting abundance, prosperity, and a fruitful flow of work. Set its open geometry turning on an imagined current of air.',
    ritual: { kind: 'himmeli', label: 'Set it turning' },
    art: { type: 'image', src: '/charms/himmeli.png', frame: [64, 84] },
    attach: 0.05, hangOffset: 37.8,
    beads: null,
  },
  {
    slug: 'mistletoe', name: 'Mistletoe', origin: 'Winter keepsakes',
    description: 'A ribbon-tied sprig for someone you have in mind.',
    ritual: { kind: 'kiss', label: 'Blow a kiss' },
    art: { type: 'image', src: '/charms/mistletoe.png', frame: [64, 84] },
    attach: 11 / 84, hangOffset: 31, beads: null,
  },
  {
    slug: 'snow-globe', name: 'Snow Globe', origin: 'Winter keepsakes',
    description: 'Shake for snowfall, or summon a swirling blizzard inside the glass.',
    ritual: { kind: 'snow', label: 'Summon a blizzard' },
    art: { type: 'image', src: '/charms/snow-globe.png', frame: [64, 83] },
    attach: 5 / 83, hangOffset: 36.5,
    cordEnd: { kind: 'tip', from: [32, 0], to: [32, 5] },
    beads: { small: 'glass:lacquerRed', big: 'glass:white', bottom: 'glass:evergreen', raise: 0, bigSize: 9 },
  },
  {
    slug: 'photo-print', name: 'Photo print', origin: 'Yours',
    description: 'A little moment, clipped where you can see it.',
    ritual: { kind: 'photo-print', label: 'Hang the next photo' },
    art: { type: 'photo', src: '/charms/photo-clip.png', frame: [224, 120] },
    attach: 9 / 120, hangOffset: 49, beads: null,
  },
  {
    slug: 'locket', name: 'Photo locket', origin: 'Yours',
    description: 'Someone you carry close, even here.',
    ritual: { kind: 'locket', label: 'Open the locket' },
    art: { type: 'photo', src: '/charms/locket.png', frame: [224, 120] },
    attach: 9 / 120, hangOffset: 49, beads: null,
  },
  {
    slug: 'custom', name: 'Emoji', origin: 'Yours',
    description: 'Choose any emoji and make the ritual your own. Hang the one that feels lucky to you.',
    ritual: { kind: 'emoji', label: 'Pick an emoji' },
    art: { type: 'emoji', glyph: '🍀', frame: [64, 64], fontSize: 58 },
    attach: 0.15, hangOffset: 22.4,
    beads: { small: 'glass:white', big: 'emojiTwin', raise: 0, bigSize: 14 },
  },
];

export const HIMMELI_TURN_DURATION = 5.8;

/// One slow left-right yaw arc around the hanging axis. It never goes fully
/// edge-on: preserving most of the painted width, then shifting the light and
/// shadow across it, gives the tiny open structure a gentler sense of depth.
export function himmeliTurnState(elapsed) {
  const u = Math.min(Math.max(elapsed / HIMMELI_TURN_DURATION, 0), 1);
  const resting = {
    scaleX: 1, rotation: 0, depth: 0, brightness: 1, shadowX: 0,
  };
  if (u <= 0 || u >= 1) return resting;
  const eased = u * u * (3 - 2 * u);
  const orbit = Math.sin(2 * Math.PI * eased);
  const depth = Math.abs(orbit);
  return {
    scaleX: 1 - 0.18 * depth,
    rotation: 1.8 * orbit * Math.sin(Math.PI * u),
    depth,
    brightness: 1 - 0.03 * orbit,
    shadowX: -1.2 * orbit,
  };
}


// Ritual layer data, measured in the app and reused verbatim.
export const DARUMA = {
  // Flood-fill measured disc centers on the 1024px master (both true 81px
  // circles at equal height); pupil is 0.115 of canvas width.
  leftEye: [0.3433, 0.3584],
  rightEye: [0.6509, 0.3584],
  pupil: 0.115,
  ink: '#171416',
};
export const DRISHTI_PAINTS = [
  '/charms/drishti-bommai.png', '/charms/drishti-blue.png',
  '/charms/drishti-green.png', '/charms/drishti-orange.png',
  '/charms/drishti-purple.png', '/charms/drishti-yellow.png',
  '/charms/drishti-black.png',
];
export const MANEKI = {
  body: '/charms/maneki-body.png',
  arm: '/charms/maneki-arm.png',
  // Overlap-centroid pivot of the registered layers -> UnitPoint fractions.
  pivot: [0.2431, 0.5713],
  duration: 11,
};
export const SCARAB_WINGS = '/charms/scarab-wings.png';

// The curator — Charm.creator: a sculpted-clay bust of Karthik with a brass
// bail, hanging ONLY in the About pane (CreatorCharmView.swift; the master is
// Artwork/creator/). Not in CHARMS on purpose: never in the gallery, never in
// the tray menu. "He hung everything else; it was only fair."
export const CREATOR = {
  slug: 'creator', name: 'The Curator', origin: 'Right here',
  description: 'He hung everything else; it was only fair.',
  ritual: { kind: 'flick', label: 'Give it a flick' },
  art: { type: 'image', src: '/charms/creator.png', frame: [64, 84] },
  attach: 0.09, hangOffset: 34.4,   // 84pt canvas, bail hole measured at y 0.09
  beads: { small: 'glass:gold', big: 'glass:rose', raise: 4, bigSize: 12 },
};

export const charmBySlug = (slug) => CHARMS.find((c) => c.slug === slug);

/// The charms the public may see. A charm marked `preview` is built and
/// working everywhere, but has not shipped to anyone yet — the Windows test
/// build carries it so testers can try it, while the website keeps quiet until
/// it goes out in a real release. The site must use THIS list, never CHARMS,
/// or the gallery starts advertising charms nobody can download.
export const PUBLIC_CHARMS = CHARMS.filter((c) => !c.preview);

/// Shared SVG <defs>: bead gradients, the rope's vertical sheen. Emitted
/// once per document (in the hero dangle's SVG); ids are document-global,
/// so the static minis reference the same defs.
export function beadDefs() {
  let out = `
    <linearGradient id="ldg-rope" gradientUnits="userSpaceOnUse" x1="0" y1="-30" x2="0" y2="170">
      <stop offset="0" stop-color="#ad874d"/><stop offset="1" stop-color="#8a6633"/>
    </linearGradient>
    <filter id="ldg-tipshadow" x="-80%" y="-80%" width="260%" height="260%">
      <feDropShadow dx="0" dy="1" stdDeviation="0.5" flood-color="#000000" flood-opacity="0.45"/>
    </filter>
    <linearGradient id="ldg-hex" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#d6d9e3"/><stop offset="0.55" stop-color="#8f929e"/>
      <stop offset="1" stop-color="#42424d"/>
    </linearGradient>`;
  for (const [name, p] of Object.entries(GLASS)) {
    out += `
    <radialGradient id="ldg-g-${name}" cx="0.37" cy="0.30" r="0.75">
      <stop offset="0" stop-color="${p.light}"/>
      <stop offset="0.55" stop-color="${p.mid}"/>
      <stop offset="1" stop-color="${p.dark}"/>
    </radialGradient>
    <linearGradient id="ldg-rim-${name}" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0.72" stop-color="${p.rim}" stop-opacity="0"/>
      <stop offset="0.97" stop-color="${p.rim}"/>
    </linearGradient>`;
  }
  return out;
}

/// The cord as material (the app's TexturedCord in CordDressing.swift):
/// three strokes on one path — umber rim, ochre core (the ldg-rope fade),
/// and a few faint golden flecks on an uneven period. The rim-under-core
/// pair does the real work (a cylinder, not a flat line); the sparse dash
/// layer adds just enough fibre to not read as plastic. The dash phase
/// anchors at the path start (the screen-top leader), so stretch plays
/// out at the free end instead of shimmering the cord.
export function cordStrokesSvg(d, w = 2) {
  const dash = (ks, x) => ks.map((k) => (k * x).toFixed(2)).join(' ');
  const layers = [
    { s: '#61451f', lw: w, extra: '' },
    { s: 'url(#ldg-rope)', lw: w * 0.6, extra: '' },
    { s: '#e0bd7a', lw: w * 0.38,
      extra: ` stroke-opacity="0.45" stroke-dasharray="${dash([1.0, 3.2, 0.8, 4.6], w)}"` },
  ];
  return layers.map((l) => `<path class="dg-cord" d="${d}" fill="none"
    stroke="${l.s}" stroke-width="${l.lw.toFixed(2)}" stroke-linecap="round"
    stroke-linejoin="round"${l.extra}/>`).join('');
}

/// The cord's ENDING, drawn in the charm group (origin = rope end) but
/// OUTSIDE any ritual transform — the app draws these over the artwork,
/// pinned to the cord while the charm performs. Mirrors CordTipView /
/// CordBindingView: a `tip` runs the cord in front of a hard bail's bar
/// and dips into the opening with a rounded, shadowed end; a `binding`
/// seizes the cord onto a textile loop with the charm's own thread.
export function cordEndSvg(charm) {
  const e = charm.cordEnd;
  if (!e) return '';
  const [w, h] = charm.art.frame;
  const gx = (x) => (x - w / 2).toFixed(2);
  const gy = (y) => (y - charm.attach * h).toFixed(2);
  if (e.kind === 'tip') {
    const d = `M ${gx(e.from[0])} ${gy(e.from[1])} L ${gx(e.to[0])} ${gy(e.to[1])}`;
    return `<g filter="url(#ldg-tipshadow)">${cordStrokesSvg(d)}</g>`;
  }
  // binding: three seizing turns, darkest at the edges (the app's
  // ChineseKnotView.bindingTurns).
  const turns = ['#6b1412', '#ad2b21', '#6b1412'];
  const W = 4.6, H = 1.7, step = H + 0.3;
  return turns.map((c, i) => {
    const cy = e.center[1] + (i - (turns.length - 1) / 2) * step;
    return `<rect x="${(e.center[0] - w / 2 - W / 2).toFixed(2)}"
      y="${(cy - H / 2 - charm.attach * h).toFixed(2)}"
      width="${W}" height="${H}" rx="${(H / 2).toFixed(2)}" fill="${c}"/>`;
  }).join('');
}

const glassBead = (name, s) => {
  const r = s / 2;
  return `
    <circle r="${r}" fill="url(#ldg-g-${name})"/>
    <circle r="${r}" fill="url(#ldg-rim-${name})"/>
    <ellipse cx="${(-0.17 * s).toFixed(2)}" cy="${(-0.23 * s).toFixed(2)}"
      rx="${(0.135 * s).toFixed(2)}" ry="${(0.10 * s).toFixed(2)}" fill="rgba(255,255,255,0.85)"/>`;
};

/// A bead's SVG markup, centered on the origin. `kind` is a beads.small /
/// beads.big value; `glyph` feeds the custom emoji's twin bead.
export function beadSvg(kind, s, glyph = '🍀') {
  if (kind.startsWith('glass:')) return glassBead(kind.slice(6), s);
  switch (kind) {
    case 'eye': {
      // EyeBeadView, designed at 12pt: a tiny echo of the big nazar below.
      const k = s / 12;
      return `<g transform="scale(${k})">
        <circle r="6" fill="url(#ldg-g-eyeBlue)"/>
        <circle r="3.3" fill="#ffffff"/>
        <circle r="2.1" fill="#73ccfa"/>
        <circle r="0.95" fill="#0d0d1a"/>
        <circle r="6" fill="url(#ldg-rim-eyeBlue)"/>
        <ellipse cx="-3.1" cy="-3.6" rx="1.3" ry="0.9" transform="rotate(-30 -3.1 -3.6)"
          fill="rgba(255,255,255,0.75)"/>
      </g>`;
    }
    case 'striped': {
      // StripedBeadView: red glass wound with turmeric stripes that follow
      // the sphere's curve like thread.
      const h = s / 2;
      const st = (x) => (x * s - h).toFixed(2);
      return `${glassBead('stripedRed', s)}
        <path d="M ${st(0.10)} ${st(0.40)} Q ${st(0.5)} ${st(0.52)} ${st(0.90)} ${st(0.40)}"
          stroke="rgba(245,194,41,0.85)" stroke-width="${(0.11 * s).toFixed(2)}"
          stroke-linecap="round" fill="none"/>
        <path d="M ${st(0.14)} ${st(0.62)} Q ${st(0.5)} ${st(0.76)} ${st(0.86)} ${st(0.62)}"
          stroke="rgba(245,194,41,0.75)" stroke-width="${(0.10 * s).toFixed(2)}"
          stroke-linecap="round" fill="none"/>`;
    }
    case 'hexnut': {
      // HexNutView: flat-top steel hexagon with the threading hole.
      const r = s / 2;
      const pts = [];
      for (let k = 0; k < 6; k++) {
        const a = (Math.PI / 6) + k * (Math.PI / 3);
        pts.push(`${(r * Math.cos(a)).toFixed(2)},${(-r * Math.sin(a)).toFixed(2)}`);
      }
      return `<polygon points="${pts.join(' ')}" fill="url(#ldg-hex)"/>
        <circle r="${(0.19 * s).toFixed(2)}" fill="#1a1a1f"/>`;
    }
    case 'horsehead':
      return `<image href="/charms/horse-head-bead.png" x="${-s / 2}" y="${-s / 2}"
        width="${s}" height="${s}"/>`;
    case 'emojiTwin':
      return `<text text-anchor="middle" dominant-baseline="central"
        font-size="${(s * 0.9).toFixed(1)}">${glyph}</text>`;
    default:
      return '';
  }
}

/// Sumi-ink pupils over the daruma's blank master, at the flood-fill
/// measured centers — one asset, three ritual states (0/1/2 eyes).
export function darumaPupilsSvg(charm, state) {
  const [w, h] = charm.art.frame;
  const top = -charm.attach * h;
  const d = DARUMA.pupil * w;
  const eye = ([fx, fy]) => `
    <circle cx="${(-w / 2 + fx * w).toFixed(2)}" cy="${(top + fy * h).toFixed(2)}"
      r="${(d / 2).toFixed(2)}" fill="${DARUMA.ink}"/>
    <circle cx="${(-w / 2 + fx * w - 0.18 * d).toFixed(2)}"
      cy="${(top + fy * h - 0.2 * d).toFixed(2)}"
      r="${(0.12 * d).toFixed(2)}" fill="rgba(255,255,255,0.85)"/>`;
  return (state >= 1 ? eye(DARUMA.leftEye) : '')
       + (state >= 2 ? eye(DARUMA.rightEye) : '');
}

/// The charm body's SVG markup, origin at the rope end (the attach point),
/// body hanging below it — rotate the containing group by the thread angle.
export function charmArtSvg(charm, glyph) {
  const a = charm.art;
  if (a.type === 'photo') return photoCharmSvg(charm.slug);
  if (a.type === 'emoji') {
    // The cord continues BEHIND the glyph down past its center (the app's
    // EmojiOnCord): many glyphs (ducks) don't reach the attach point, and a
    // charm below a stopped cord reads as floating. Threaded through, it
    // reads as hung — the cord vanishes into the glyph's body.
    return `${cordStrokesSvg(`M 0 0 L 0 ${(charm.hangOffset + 6).toFixed(1)}`)}
      <text x="0" y="${charm.hangOffset}" text-anchor="middle"
      dominant-baseline="central" font-size="${a.fontSize}">${glyph ?? a.glyph}</text>`;
  }
  if (a.type === 'image') {
    const [w, h] = a.frame;
    return `<image href="${a.src}" x="${-w / 2}" y="${(-charm.attach * h).toFixed(1)}"
      width="${w}" height="${h}"/>`;
  }
  return '';
}
