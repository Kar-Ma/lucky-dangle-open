import './photo-charms.css';
import { isPhotoCharm, photoCharmSvg, PhotoRitual, animatePhoto, photoHit, locketGeometry } from '@shared/photo-charms.mjs';
import { loadPhotos } from './photo-storage.js';
// The Windows overlay renderer.
//
// The feel and the catalog are imported, never copied: `rope.mjs` is the same
// simulation the website runs, `charms.mjs` the same charm data mirrored from
// Charm.swift. What lives here is only what Windows does differently from a
// web page — a full-screen transparent window, an anchor the user places
// instead of one the scroll position drives, and the click-through dance.

import {
  CHARMS, GARLAND, MANEKI, DRISHTI_PAINTS, SCARAB_WINGS, ROPE,
  HIMMELI_TURN_DURATION, charmBySlug, beadDefs, beadSvg, charmArtSvg,
  cordStrokesSvg, cordEndSvg, darumaPupilsSvg, himmeliTurnState,
} from '@shared/charms.mjs';
import { blowKiss } from '@shared/mistletoe.mjs';
  import { Snowfall, snowLayer, sceneSrc } from '@shared/snowfall.mjs';
  import { RopeSim, N, REST, DT } from '@shared/rope.mjs';

const svg = document.getElementById('dg-svg');
const ropeEl = document.getElementById('dg-rope');
const worldG = document.getElementById('dg-world');
const charmG = document.getElementById('dg-charm');
const beadsG = document.getElementById('dg-beads');
const garlandG = document.getElementById('dg-garland');

document.getElementById('dg-defs').innerHTML = beadDefs();
// The cord's material layers (rim / core / slubs / flecks) share one path
// geometry — the frame loop writes `d` into all four.
ropeEl.innerHTML = cordStrokesSvg('');
const cordLayers = Array.from(ropeEl.children);

// Tauri's JS API is injected on the window object; guard it so this file also
// runs in a plain browser tab during development.
const tauri = globalThis.__TAURI__ ?? null;
const invoke = (cmd, args) => tauri?.core?.invoke(cmd, args) ?? Promise.resolve(null);
const listen = (evt, fn) => tauri?.event?.listen(evt, fn) ?? Promise.resolve(() => {});

// ---- Settings -------------------------------------------------------
// The same names the Mac app keeps in UserDefaults, so the two products
// describe their state identically and a future sync has nothing to translate.
const defaults = {
  charm: 'nazar',
  anchorFraction: 0.82,   // right-hang, the app's default since Aug 14
  charmZoom: 1.0,
  cordScale: 1.0,
  dangled: true,
  customEmojiGlyph: '🍀',
  darumaEyes: 0,
  drishtiColor: 0,
  sentToBack: false,
  launchAtLogin: false,
  hangDisplay: '',        // '' = main display; else a monitor identity (hang.rs)
};
/// The overlay is the ONLY writer of the settings file. The settings window
/// sends commands and lets this side persist them — two windows each holding
/// their own copy and both saving would let a stale copy clobber a fresh one.
let settings = { ...defaults };

const persist = () => invoke('save_settings', { settings });

// ---- Charm state ----------------------------------------------------
let photos = {};
const photoState = new PhotoRitual();
const hitContext = document.createElement('canvas').getContext('2d');
let glyph = defaults.customEmojiGlyph;
let charm = charmBySlug(defaults.charm) ?? CHARMS[0];
let darumaState = 0;
let drishtiIdx = 0;
let manekiStart = null;
let scarabStart = null;
let ghantaStart = null;
let knotStart = null;
let himmeliStart = null;
const ghantaAudio = new Audio('/sounds/ghanta-ring.wav');
ghantaAudio.preload = 'auto';
ghantaAudio.volume = 0.36;

const snowfall = new Snowfall();
  const now = () => performance.now() / 1000;
const smoothstep = (a, b, x) => {
  const u = Math.min(Math.max((x - a) / (b - a), 0), 1);
  return u * u * (3 - 2 * u);
};

const sim = new RopeSim({ hangOffset: charm.hangOffset });
const pts = sim.pts;
const end = sim.end;

let scale = 1.0;
let W = 0, H = 0;   // window size, CSS px
let Wm = 0;         // …in model units

// ---- Building the charm ---------------------------------------------
// Ported from Dangle.astro's rebuildCharm/buildBeads: same markup, same
// ritual layers. Only the DOM ids differ, and they don't.
function buildBeads() {
  const b = charm.beads;
  if (!b) { beadsG.innerHTML = ''; return; }
  if (b.bottom) {
    beadsG.innerHTML = [beadSvg(b.small, 7), beadSvg(b.big, b.bigSize), beadSvg(b.bottom, 7)].map(bead => '<g class="dg-bead">' + bead + '</g>').join('');
    return;
  }
  const small = beadSvg(b.small, 8, glyph);
  const big = beadSvg(b.big, b.bigSize, glyph);
  beadsG.innerHTML = ROPE.stations
    .map((_, i) => `<g class="dg-bead">${i === 0 ? big : small}</g>`)
    .join('');
}

function rebuildCharm() {
  sim.hangOffset = charm.hangOffset;
  const kind = charm.ritual.kind;
    snowfall.layer = null;
    if (kind === 'snow') {
      garlandG.innerHTML = '';
      buildBeads();
      charmG.innerHTML = charmArtSvg({ ...charm, art: { ...charm.art, src: sceneSrc(settings.snowGlobeScene) } }) + snowLayer + cordEndSvg(charm);
      snowfall.mount(charmG);
      return;
    }
  if (isPhotoCharm(charm.slug)) {
    garlandG.innerHTML = ''; buildBeads();
    charmG.innerHTML = photoCharmSvg(charm.slug, photos[charm.slug], photoState.printPose(now()).index);
    return;
  }

  if (kind === 'daruma') {
    garlandG.innerHTML = '';
    buildBeads();
    charmG.innerHTML = charmArtSvg(charm) + darumaPupilsSvg(charm, darumaState);
    return;
  }
  if (kind === 'drishti') {
    garlandG.innerHTML = '';
    buildBeads();
    const [w, h] = charm.art.frame;
    charmG.innerHTML = `<image id="dg-drishti" href="${DRISHTI_PAINTS[drishtiIdx]}"
      x="${-w / 2}" y="${(-charm.attach * h).toFixed(1)}" width="${w}" height="${h}"/>`;
    return;
  }
  if (kind === 'maneki') {
    garlandG.innerHTML = '';
    buildBeads();
    const [w, h] = charm.art.frame;
    const top = (-charm.attach * h).toFixed(1);
    charmG.innerHTML = `
      <image href="${MANEKI.body}" x="${-w / 2}" y="${top}" width="${w}" height="${h}"/>
      <g id="dg-arm"><image href="${MANEKI.arm}" x="${-w / 2}" y="${top}" width="${w}" height="${h}"/></g>`;
    return;
  }
  if (kind === 'scarab') {
    garlandG.innerHTML = '';
    buildBeads();
    const [w, h] = charm.art.frame;
    const top = (-charm.attach * h).toFixed(1);
    charmG.innerHTML = `
      <g id="dg-wings" opacity="0"><image href="${SCARAB_WINGS}" x="${-w / 2}" y="${top}"
        width="${w}" height="${h}"/></g>
      ${charmArtSvg(charm)}${cordEndSvg(charm)}`;
    return;
  }
  if (kind === 'ghanta') {
    garlandG.innerHTML = '';
    buildBeads();
    // The cord tip rides OUTSIDE the ringing body — the cord hangs the
    // bell; the bell swings on it.
    charmG.innerHTML = `<g id="dg-ghanta-body">${charmArtSvg(charm)}</g>${cordEndSvg(charm)}`;
    return;
  }
  if (kind === 'knot') {
    garlandG.innerHTML = '';
    buildBeads();
    // The bound join stays glued to the rope end while the knot cinches
    // below it.
    charmG.innerHTML = `<g id="dg-knot">${charmArtSvg(charm)}</g>${cordEndSvg(charm)}`;
    return;
  }
  if (kind === 'himmeli') {
    garlandG.innerHTML = '';
    buildBeads();
    charmG.innerHTML = `<g id="dg-himmeli">${charmArtSvg(charm)}</g>`;
    return;
  }
  if (charm.art.type === 'garland') {
    beadsG.innerHTML = '';
    garlandG.innerHTML = GARLAND.slots.map((_, j) => {
      const idx = GARLAND.slotSprite[j];
      const [w, h] = GARLAND.chiliSizes[idx];
      const flip = j % 2 === 0 ? '' : ' transform="scale(-1,1)"';
      return `<g class="dg-slot"><image href="/charms/nimbu-chili-${idx + 1}.png"
        x="${-w / 2}" y="${-h / 2}" width="${w}" height="${h}"${flip}/></g>`;
    }).join('');
    const [lw, lh] = GARLAND.lemon;
    // Lemon on the rope end, and the coal continuing past it — the coal was
    // missing from the first Windows build, which left the garland stopping
    // short of where it should end.
    charmG.innerHTML = `
      <image href="/charms/nimbu-lemon.png" x="${-lw / 2}" y="${-lh / 2}"
        width="${lw}" height="${lh}"/>
      <image href="/charms/nimbu-coal.png" x="${-GARLAND.coal[0] / 2}"
        y="${(GARLAND.coalDrop - GARLAND.coal[1] / 2).toFixed(1)}"
        width="${GARLAND.coal[0]}" height="${GARLAND.coal[1]}"/>`;
    return;
  }

  garlandG.innerHTML = '';
  buildBeads();
  charmG.innerHTML = charmArtSvg(charm, charm.slug === 'custom' ? glyph : undefined)
    + cordEndSvg(charm);
}

// ---- Geometry -------------------------------------------------------
const computeBounds = () => {
  Wm = W / scale;
  sim.minAX = Math.min(90, Wm / 2);
  sim.maxAX = Wm - sim.minAX;
};

const applyAnchor = () => {
  sim.anchorX = Math.min(Math.max(Wm * settings.anchorFraction, sim.minAX), sim.maxAX);
};

const sizeWindow = () => {
  const w = window.innerWidth, h = window.innerHeight;
  if (w === 0 || (w === W && h === H)) return;
  W = w; H = h;
  // Deliberately no viewBox: 1 SVG unit is 1 CSS px and the magnification
  // lives entirely in the world group's transform, exactly as on the site.
  // Setting both would apply `scale` twice.
  computeBounds();
  applyAnchor();
};

// ---- Rendering ------------------------------------------------------
// Ported from Dangle.astro's render(), minus the scroll morph and the
// separate grab button (Windows hit-tests the cursor instead).
const render = () => {
    if (charm.slug === 'snow-globe') snowfall.draw(now(), end, sim.endAngle());
  let d = `M ${pts[0].x.toFixed(2)} ${pts[0].y.toFixed(2)}`;
  for (let i = 1; i < N - 1; i++) {
    const xc = (pts[i].x + pts[i + 1].x) / 2;
    const yc = (pts[i].y + pts[i + 1].y) / 2;
    d += ` Q ${pts[i].x.toFixed(2)} ${pts[i].y.toFixed(2)} ${xc.toFixed(2)} ${yc.toFixed(2)}`;
  }
  d += ` L ${end.x.toFixed(2)} ${end.y.toFixed(2)}`;
  for (const p of cordLayers) p.setAttribute('d', d);

  if (charm.beads) {
    const raise = charm.beads.raise;
    const beadNodes = beadsG.children;
    ROPE.stations.forEach((dist, i) => {
      const p = sim.interpolated(1 - (dist + raise) / sim.rest);
      beadNodes[i]?.setAttribute('transform',
        `translate(${p.x.toFixed(2)} ${p.y.toFixed(2)}) rotate(${(p.angle * 180 / Math.PI).toFixed(2)})`);
    });
  }
  if (charm.art.type === 'garland') {
    const slotNodes = garlandG.children;
    GARLAND.slots.forEach((t, j) => {
      const p = sim.interpolated(t);
      const deg = ((p.angle + GARLAND.slotJitter[j]) * 180 / Math.PI).toFixed(2);
      slotNodes[j]?.setAttribute('transform',
        `translate(${p.x.toFixed(2)} ${p.y.toFixed(2)}) rotate(${deg})`);
    });
  }

  const ea = sim.endAngle();
  charmG.setAttribute('transform',
    `translate(${end.x.toFixed(2)} ${end.y.toFixed(2)}) rotate(${(ea * 180 / Math.PI).toFixed(2)})`);

  animateRituals();
  worldG.setAttribute('transform', `scale(${scale.toFixed(4)})`);
};

// The two timed ritual animations, ported verbatim from Dangle.astro — which
// is itself the app's CharmView, where the arm reads the clock every tick
// rather than running a timer.
//
// The first Windows build had these invented rather than ported: the maneki
// was a plain rotate() about the pivot, so the arm visibly detached and swung
// sideways like a signpost. A beckoning cat does not rotate; it foreshortens.
function animateRituals() {
  if (isPhotoCharm(charm.slug)) animatePhoto(charmG, charm.slug, photoState, now(), photos[charm.slug]);
  if (manekiStart !== null) {
    const arm = document.getElementById('dg-arm');
    const t = now() - manekiStart;
    if (!arm || t >= MANEKI.duration) {
      manekiStart = null;
      arm?.removeAttribute('transform');
    } else {
      // The battery-cat wind-down: strokes slow 2.0 -> ~1.1/s (phase chirp)
      // under a (1-u^2)^2 envelope that lands at exactly zero. Three stacked
      // 2D cues that only read as shoulder rotation together: paw drops
      // (y-compression to ~cos40 at full stroke), widens 7% (coming toward
      // the viewer), curls 7 degrees inward — all anchored on the measured
      // shoulder pivot so the stump never moves.
      const u = t / MANEKI.duration;
      const env = (1 - u * u) ** 2;
      const phase = 2 * Math.PI * (2.0 * t - (0.45 * t * t) / MANEKI.duration);
      const a = env * (1 - Math.cos(phase)) / 2;
      const [w, h] = charm.art.frame;
      const px = -w / 2 + MANEKI.pivot[0] * w;
      const py = -charm.attach * h + MANEKI.pivot[1] * h;
      const sy = 1 - (1 - Math.cos(40 * Math.PI / 180)) * a;
      const sx = 1 + 0.07 * a;
      const rot = 7 * a;
      arm.setAttribute('transform',
        `translate(${px.toFixed(2)} ${py.toFixed(2)}) scale(${sx.toFixed(4)} ${sy.toFixed(4)}) ` +
        `rotate(${rot.toFixed(2)}) translate(${(-px).toFixed(2)} ${(-py).toFixed(2)})`);
    }
  }
  if (scarabStart !== null) {
    const wings = document.getElementById('dg-wings');
    const t = now() - scarabStart;
    if (!wings || t >= 3.4) {
      scarabStart = null;
      wings?.setAttribute('opacity', '0');
      wings?.removeAttribute('transform');
    } else {
      // Smooth unfurl (~0.6s), a held glide, a gentle tuck — opacity and 2D
      // scale only, unfurling outward from behind the body.
      const f = smoothstep(0, 0.6, t) * (1 - smoothstep(2.5, 3.4, t));
      const [, h] = charm.art.frame;
      const cy0 = -charm.attach * h + h / 2;
      wings.setAttribute('opacity', f.toFixed(3));
      wings.setAttribute('transform',
        `translate(0 ${cy0.toFixed(2)}) scale(${(0.3 + 0.7 * f).toFixed(4)} ${(0.85 + 0.15 * f).toFixed(4)}) ` +
        `translate(0 ${(-cy0).toFixed(2)})`);
    }
  }
  if (ghantaStart !== null) {
    const body = document.getElementById('dg-ghanta-body');
    const t = now() - ghantaStart;
    if (!body || t >= 2.2) {
      ghantaStart = null;
      body?.removeAttribute('transform');
    } else {
      const bodyAngle = 9 * Math.exp(-1.45 * t) * Math.sin(2 * Math.PI * 2.15 * t);
      body.setAttribute('transform', `rotate(${bodyAngle.toFixed(2)})`);
    }
  }
  if (knotStart !== null) {
    const knot = document.getElementById('dg-knot');
    const t = now() - knotStart;
    if (!knot || t >= 5.6) {
      knotStart = null;
      knot?.removeAttribute('transform');
    } else {
      const cinch = t < 0.45
        ? Math.sin((t / 0.45) * Math.PI / 2)
        : t < 0.85
          ? 1
          : Math.pow(1 - Math.min((t - 0.85) / 4.75, 1), 2);
      const sx = 1 - 0.18 * cinch;
      const sy = 1 + 0.10 * cinch;
      const y = 3.8 * cinch;
      const envelope = Math.pow(Math.max(1 - t / 5.6, 0), 1.35);
      const angle = 7.5 * envelope * Math.sin(2 * Math.PI * 1.35 * t);
      knot.setAttribute('transform',
        `rotate(${angle.toFixed(2)}) translate(0 ${y.toFixed(2)}) scale(${sx.toFixed(4)} ${sy.toFixed(4)})`);
    }
  }
  if (himmeliStart !== null) {
    const himmeli = document.getElementById('dg-himmeli');
    const t = now() - himmeliStart;
    if (!himmeli || t >= HIMMELI_TURN_DURATION) {
      himmeliStart = null;
      himmeli?.removeAttribute('transform');
      himmeli?.style.removeProperty('filter');
    } else {
      const { scaleX, rotation, depth, brightness, shadowX } = himmeliTurnState(t);
      himmeli.setAttribute('transform',
        `rotate(${rotation.toFixed(2)}) scale(${scaleX.toFixed(4)} 1)`);
      himmeli.style.filter = depth > 0.001
        ? `brightness(${brightness.toFixed(3)}) drop-shadow(${shadowX.toFixed(2)}px ${(0.7 * depth).toFixed(2)}px 0.8px rgba(30,20,12,${(0.12 * depth).toFixed(3)}))`
        : '';
    }
  }
}

// ---- Rituals --------------------------------------------------------
const performRitual = () => {
  switch (charm.ritual.kind) {
    case 'photo-print': case 'locket':
      photoState.perform(charm.slug, now(), matchMedia('(prefers-reduced-motion: reduce)').matches, photos[charm.slug]?.items?.length ?? 1);
      syncTray(); break;
    case 'garland':
      if (sim.dangled) {
        sim.setDangled(false);
        setTimeout(() => sim.setDangled(true), 950);
      } else {
        sim.setDangled(true);
      }
      break;
    case 'daruma':
      darumaState = (darumaState + 1) % 3;
      settings.darumaEyes = darumaState;
      persist();
      rebuildCharm();
      syncTray();   // "Make a wish" -> "Wish granted" -> "Begin anew"
      break;
    case 'drishti':
      drishtiIdx = (drishtiIdx + 1) % DRISHTI_PAINTS.length;
      settings.drishtiColor = drishtiIdx;
      persist();
      document.getElementById('dg-drishti')?.setAttribute('href', DRISHTI_PAINTS[drishtiIdx]);
      break;
    case 'maneki': manekiStart = now(); break;
    case 'scarab': scarabStart = now(); break;
    case 'ghanta':
      ghantaStart = now();
      // Always audible: the ring answers a deliberate act, and the system
      // volume is the only mute anyone needs for two seconds of bell.
      ghantaAudio.currentTime = 0;
      ghantaAudio.play().catch(() => {});
      break;
    case 'knot': knotStart = now(); break;
    case 'kiss':
        blowKiss(charmG, matchMedia('(prefers-reduced-motion: reduce)').matches);
        break;
      case 'snow':
        snowfall.blizzard(now(), matchMedia('(prefers-reduced-motion: reduce)').matches);
        break;
      case 'himmeli': himmeliStart = now(); break;
    default: sim.flick();
  }
};

// ---- Click-through --------------------------------------------------
// Windows hit-tests layered windows on per-pixel alpha, but a WebView2
// surface doesn't expose that, so this is the Mac app's pattern: the window
// ignores the cursor by default, Rust polls the pointer, and we flip
// interactivity on only while the cursor is actually touching the charm.
// Same trick, but driven at the Rust end so the webview isn't woken 60 times
// a second to ask where the mouse is.
const GRAB_RADIUS = 34;    // model units, ~the charm body's reach

/// Everything the click-through path believes about itself. Shown on screen
/// by tray → Diagnostics, so a machine that can't be reached can still be
/// debugged from a photograph.
const diag = {
  on: false,
  reports: 0,        // cursor reports received from Rust
  ok: 0,             // set_interactive calls that succeeded
  failed: 0,         // …and that didn't
  lastError: '',
  wanted: false,     // what we last asked the window to be
  cursor: null,
};

let interactive = false;
let dragging = false;
let moved = 0;
let startP = null;
let photoGrabOffset = {x:0,y:0};

/// The charm body's center in model units (the rope end plus its hang drop).
const charmCenter = () => {
  const ea = sim.endAngle();
  return {
    x: end.x + sim.hangOffset * Math.sin(ea),
    y: end.y + sim.hangOffset * Math.cos(ea),
  };
};

const overCharm = (mx, my) => {
  if (!sim.dangled) return false;
  if (isPhotoCharm(charm.slug)) {
    const a=sim.endAngle(),dx=mx-end.x,dy=my-end.y;
    return photoHit(charm.slug,dx*Math.cos(a)+dy*Math.sin(a),-dx*Math.sin(a)+dy*Math.cos(a),photoState,now(),(path,x,y)=>hitContext.isPointInPath(new Path2D(path),x,y),photos[charm.slug]?.design);
  }
  const c = charmCenter();
  return Math.hypot(c.x - mx, c.y - my) < GRAB_RADIUS;
};

const setInteractive = (on) => {
  if (on === interactive) return;
  interactive = on;
  document.body.classList.toggle('dg-hot', on);
  diag.wanted = on;
  // If the window refuses to change hands, put the flag back so the next
  // cursor report tries again. Assuming success here is what let one bad
  // call strand the charm: it believed it was grabbable, the window was
  // still click-through, and nothing ever asked a second time.
  Promise.resolve(invoke('set_interactive', { interactive: on })).then(
    () => { diag.ok += 1; },
    (err) => {
      diag.failed += 1;
      diag.lastError = String(err?.message ?? err);
      interactive = !on;
      document.body.classList.toggle('dg-hot', !on);
    },
  );
};

/// Rust reports the cursor in window-relative CSS px whenever it is over the
/// charm's strip. It never stops reporting, so this is also the way back out
/// of any stuck state.
listen('cursor', ({ payload }) => {
  diag.reports += 1;
  diag.cursor = payload;
  // A drag owns the cursor; real pointer events are driving it.
  if (dragging) return;
  // Rust reports PHYSICAL pixels because the two halves disagree about logical
  // ones — on a 150%-scaled display Tauri said 1.25x while the page said 1.5x,
  // which put every reported position 1.2x out and made the charm untouchable.
  // devicePixelRatio is the ratio that actually governs this drawing.
  const dpr = window.devicePixelRatio || 1;
  const mx = payload.x / dpr / scale, my = payload.y / dpr / scale;
  // The fidget-brush wants the cursor even when we're click-through: a
  // passing cursor should nudge the charm without being able to grab it.
  sim.mouse = payload.inside ? { x: mx, y: my } : null;
  setInteractive(payload.inside && overCharm(mx, my));
});

// Right-clicking the charm raises the tray menu. On Windows the right button
// is where people look for a thing's options — the first person to try this
// build right-clicked the charm and, at that point, nothing was listening.
window.addEventListener('contextmenu', (e) => {
  e.preventDefault();
  invoke('popup_menu');
});

// Real pointer events only arrive while interactive, which is exactly when
// the cursor is on the charm — so a pointerdown here is always a grab.
window.addEventListener('pointerdown', (e) => {
  if(e.button !== 0 || !overCharm(e.clientX/scale,e.clientY/scale)) return;
  e.preventDefault();
  e.target.setPointerCapture?.(e.pointerId);
  dragging = true;
  moved = 0;
  startP = { x: e.clientX / scale, y: e.clientY / scale };
  const center=charmCenter();
  photoGrabOffset={x:startP.x-center.x,y:startP.y-center.y};
  if(!isPhotoCharm(charm.slug)){sim.dragging = true;sim.dragTo(startP);}
  document.body.classList.add('dg-dragging');
});

  window.addEventListener('pointermove', (e) => {
  const p = { x: e.clientX / scale, y: e.clientY / scale };
  sim.mouse = p;
  if (dragging) {
      moved = Math.max(moved, Math.hypot(p.x - startP.x, p.y - startP.y));
    if(!isPhotoCharm(charm.slug)) sim.dragTo(p);
    else if(moved>=6){sim.dragging=true;sim.dragTo({x:p.x-photoGrabOffset.x,y:p.y-photoGrabOffset.y});}
    return;
  }
  // While we're interactive the Rust poll stands down, so this is the only
  // thing watching the cursor leave the charm. Without it the window would
  // stay click-through-disabled forever after the first hover.
  if (!overCharm(p.x, p.y)) setInteractive(false);
});

// Cursor left the window entirely while it was catching events.
window.addEventListener('pointerout', (e) => {
  if (e.relatedTarget || dragging) return;
  sim.mouse = null;
  setInteractive(false);
});

const endDrag = (event) => {
  if (!dragging) return;
  dragging = false;
  sim.dragging = false;
  sim.dragTarget = null;
  document.body.classList.remove('dg-dragging');
  // A grab that never moved is a click: the app's "give it a flick".
  if (moved < 6 && event?.type === 'pointerup') performRitual();
  // The charm has swung out from under the hand as often as not; hand the
  // cursor straight back to the desktop rather than waiting for a move.
  if (sim.mouse && !overCharm(sim.mouse.x, sim.mouse.y)) setInteractive(false);
};
window.addEventListener('pointerup', endDrag);
window.addEventListener('pointercancel', endDrag);
window.addEventListener('lostpointercapture', endDrag);

// A hand on the charm re-hangs it: persist wherever it was let go.
sim.onAnchorSlide = (x) => {
  settings.anchorFraction = Math.min(Math.max(x / Wm, 0), 1);
};
window.addEventListener('pointerup', () => persist());

// ---- The catalog ----------------------------------------------------
// Nine designed charms and no more. There was briefly a charm-pack loader
// here — a user folder whose images became charms — borrowed from the
// Electron clone. It came out again on purpose: the gallery is a curated
// museum, and a product whose charms are whatever anyone drops in a folder
// stops being that. People can ask for a charm; it gets designed properly.
const allCharms = () => CHARMS;
const findCharm = (slug) => charmBySlug(slug);

/// The daruma's ritual renames itself as the wish moves along, like the app's.
const DARUMA_LABELS = ['Make a wish', 'Wish granted', 'Begin anew'];
const ritualLabel = () =>
  charm.slug === 'locket' ? (photoState.opened ? 'Close the locket' : 'Open the locket') :
  charm.ritual.kind === 'daruma' ? DARUMA_LABELS[darumaState] : charm.ritual.label;

const selectCharm = (slug, { flick = true } = {}) => {
  const next = findCharm(slug);
  if (!next || next === charm) return;
  if (isPhotoCharm(slug) && !photos[slug]) { invoke('show_settings', {tab:'gallery'}); return; }
  photoState.close();
  charm = next;
  settings.charm = next.slug;
  rebuildCharm();
  if (flick) sim.flick();
  persist();
  syncTray();
};

// ---- Tray icons -----------------------------------------------------
// The Mac menu draws each charm at 16pt beside its name. Windows reserves
// that column too, and the first builds left it empty — which the first
// person to open the menu read, reasonably, as "the icons are missing".
// Rasterised here by the renderer that owns the art, and handed to Rust as
// PNG bytes: Rust still knows nothing about what a charm looks like.
const iconCache = new Map();
const loadImage = (src) => new Promise((resolve, reject) => {
  const img = new Image();
  img.onload = () => resolve(img);
  img.onerror = () => reject(new Error(`icon failed to load: ${src}`));
  img.src = src;
});

async function charmIconPng(c) {
  // 16 logical px like the Mac, rendered at this screen's pixel ratio so it
  // is crisp on the 150% laptops every tester so far has had.
  const size = Math.round(16 * (window.devicePixelRatio || 1));
  const key = `${c.slug}:${size}:${c.slug === 'custom' ? glyph : c.slug === 'snow-globe' ? sceneSrc(settings.snowGlobeScene) : c.slug === 'locket' ? locketGeometry(photos.locket?.design).design : ''}`;
  if (iconCache.has(key)) return iconCache.get(key);

  const canvas = document.createElement('canvas');
  canvas.width = size;
  canvas.height = size;
  const ctx = canvas.getContext('2d');
  if (c.slug === 'photo-print') {
    // A tiny version of the authored print, never the user's personal photo.
    const [sample,clip]=await Promise.all([loadImage('/charms/photo-sample.png'),loadImage('/charms/photo-clip.png')]);
    ctx.save();ctx.scale(size/120,size/120);
    ctx.fillStyle='#ada186';ctx.fillRect(20.5,22,80,98);
    ctx.fillStyle='#fffbee';ctx.fillRect(20,21,80,98);
    ctx.drawImage(sample,26,29,68,68);
    ctx.drawImage(clip,45,1,30,30);ctx.restore();
  } else if (c.art.type === 'emoji') {
    ctx.font = `${Math.round(size * 0.8)}px "Segoe UI Emoji", "Apple Color Emoji", sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(c.slug === 'custom' ? glyph : c.art.glyph, size / 2, size / 2 + size * 0.04);
  } else {
    // The garland is a pile of sprites; its lemon is the one that reads at
    // 16px. Every other charm has a single master.
    const src = c.slug === 'snow-globe' ? sceneSrc(settings.snowGlobeScene) : c.slug === 'locket' ? locketGeometry(photos.locket?.design).lid : c.art.type === 'garland' ? '/charms/nimbu-lemon.png' : c.art.src;
    const img = await loadImage(src);
    const s = Math.min(size / img.width, size / img.height);
    const w = img.width * s, h = img.height * s;
    ctx.drawImage(img, (size - w) / 2, (size - h) / 2, w, h);
  }
  const bytes = Array.from(atob(canvas.toDataURL('image/png').split(',')[1]), (ch) => ch.charCodeAt(0));
  iconCache.set(key, bytes);
  return bytes;
}

/// The tray retitles itself from here: Rust does not know which charm hangs,
/// whether it is dangled, or what its ritual is called. A charm whose icon
/// fails to draw still gets its menu entry — just a plain one.
const syncTray = async () => {
  const charms = await Promise.all(allCharms().map(async (c) => ({
    slug: c.slug,
    name: c.name,
    icon: await charmIconPng(c).catch((err) => { console.warn('[dangle] tray icon', err); return null; }),
  })));
  return invoke('refresh_tray', {
    charms,
    state: { dangled: sim.dangled, ritual: ritualLabel(), hangDisplay: settings.hangDisplay },
  });
};

// ---- Which monitor ----------------------------------------------------
/// Fit the strip to the chosen monitor. Rust resolves the stored identity
/// (the primary monitor when it is empty or unplugged); the resize listener
/// picks up whatever size arrives and the anchor keeps its fraction.
const fitOverlay = () =>
  Promise.resolve(invoke('sync_overlay', {
    dpr: window.devicePixelRatio || 1,
    display: settings.hangDisplay,
  })).catch((err) => console.error('[dangle] sync_overlay', err));

/// A monitor with different scaling changes devicePixelRatio only once the
/// window has landed on it, and the strip's height was computed from the old
/// ratio — so every change of ratio fits the strip again. A `resolution`
/// media query fires once for the ratio it was built with; re-arm it each time.
const watchPixelRatio = () => {
  const mq = window.matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
  mq.addEventListener('change', () => { fitOverlay(); watchPixelRatio(); }, { once: true });
};

/// The tray and the settings window both land here. A hanging charm travels
/// the way it arrives, exactly as on the Mac: pulled up off the old screen,
/// dropped in on the new one. The window never moves with a charm in it.
let hangJourney = 0;
const hangFrom = (display) => {
  if (display === settings.hangDisplay) return;
  photoState.close();
  settings.hangDisplay = display;
  persist();
  syncTray();
  if (!sim.dangled) { fitOverlay(); return; }
  const journey = ++hangJourney;
  sim.setDangled(false);
  // the pull-up clears the top edge in about half a second
  setTimeout(async () => {
    await fitOverlay();
    // Undangled by hand mid-journey: it stays away, on the new screen.
    if (journey === hangJourney && settings.dangled && !sim.dangled) {
      setTimeout(() => sim.setDangled(true), 250);
    }
  }, 800);
};

// ---- Commands from the tray, hotkeys and deep links ------------------
const setDangled = (on) => {
  if(!on) photoState.close();
  if (on === sim.dangled) return;
  sim.setDangled(on);
  settings.dangled = on;
  persist();
  syncTray();
};

/// `luckydangle://bless` — the whole blessing, ported from AppDelegate.bless:
/// summon it if it's hidden, then perform its ritual once the drop-in has
/// landed, so the entrance and the ritual read as two gestures.
const bless = () => {
  if (sim.dangled) {
    performRitual();
  } else if (charm.art.type === 'garland') {
    // The garland ritual summons on its own — and arrives fresh. A pre-dangle
    // here would read as a comic double drop.
    settings.dangled = true;
    persist();
    performRitual();
  } else {
    setDangled(true);
    setTimeout(() => { if (sim.dangled) performRitual(); }, 1400);
  }
};

listen('command', ({ payload }) => {
  switch (payload.kind) {
    case 'toggle-dangle': setDangled(!sim.dangled); break;
    case 'dangle-on': setDangled(true); break;
    case 'dangle-off': setDangled(false); break;
    case 'ritual': if (sim.dangled) performRitual(); break;
    case 'flick': if (sim.dangled) sim.flick(); break;
    case 'bless': bless(); break;
    case 'charm': selectCharm(payload.slug); break;
    case 'snow-scene':
      settings.snowGlobeScene = payload.scene;
      if (charm.slug === 'snow-globe') { rebuildCharm(); persist(); syncTray(); }
      else selectCharm('snow-globe', { flick: false });
      break;
    case 'emoji':
      glyph = payload.glyph;
      settings.customEmojiGlyph = glyph;
      if (charm.slug === 'custom') rebuildCharm();
      persist();
      syncTray();   // the Emoji entry's icon is the glyph itself
      break;
    case 'zoom':
      settings.charmZoom = payload.value;
      scale = payload.value;
      W = 0; // force a re-measure at the new scale
      sizeWindow();
      persist();
      break;
    case 'cord':
      // The cord's own length, the app's `cordScale` -> the rope's
      // `segmentScale`. This used to move hangOffset instead, which is why the
      // slider appeared to do nothing: it shifted the charm a hair without
      // ever lengthening the thread it hangs from.
      settings.cordScale = payload.value;
      sim.segmentScale = payload.value;
      persist();
      break;
    case 'anchor':
      settings.anchorFraction = payload.value;
      applyAnchor();
      persist();
      break;
    case 'hang-display': hangFrom(payload.slug ?? ''); break;
    case 'displays-changed':
      photoState.close();
      // A monitor came or went: the chosen one may have left (come home to
      // the main display) or returned (go back), and the tray lists anew.
      fitOverlay();
      syncTray();
      break;
    case 'autostart':
      settings.launchAtLogin = !!payload.value;
      persist();
      break;
    case 'ritual-charm':
      // A gallery card's ritual capsule: switch to that charm, then perform
      // its ritual once the drop-in has landed, so the entrance and the ritual
      // read as two gestures rather than a collision.
      if (payload.slug && payload.slug !== charm.slug) {
        selectCharm(payload.slug, { flick: false });
        setTimeout(performRitual, 600);
      } else {
        performRitual();
      }
      break;
    case 'check-for-updates':
      invoke('check_for_updates').catch((err) => console.error('[dangle] update', err));
      break;
    case 'diagnostics':
      diag.on = !diag.on;
      document.getElementById('dg-diag').hidden = !diag.on;
      break;
  }
});

// ---- Diagnostics readout ---------------------------------------------
const diagEl = document.getElementById('dg-diag');
const n = (v) => (typeof v === 'number' ? v.toFixed(1) : '—');

async function paintDiagnostics() {
  if (!diag.on) return;
  let rust = null;
  try { rust = await invoke('diagnostics'); } catch (err) { rust = { error: String(err) }; }

  const c = charmCenter();
  const cur = diag.cursor;
  const dpr = window.devicePixelRatio || 1;
  const dist = cur
    ? Math.hypot(c.x - cur.x / dpr / scale, c.y - cur.y / dpr / scale)
    : null;

  const p = rust?.poll;
  // The two halves each report what THEY saw. Where they disagree is the bug:
  // a poll that is ticking while the page has received nothing means the event
  // stream is the broken link, not the poll.
  diagEl.textContent = [
    `Lucky Dangle ${rust?.version ?? '?'}  —  diagnostics`,
    ``,
    `RUST SIDE`,
    `  poll ticks      ${p?.ticks ?? '?'}${p && p.ticks === 0 ? '   <-- POLL THREAD IS DEAD' : ''}`,
    `  events sent     ${p?.emits ?? '?'}`,
    `  cursor          ${p ? `${n(p.cursor[0])}, ${n(p.cursor[1])}  inside=${p.inside}` : '?'}`,
    `  window          ${p ? `${n(p.window_size[0])} x ${n(p.window_size[1])} at ${n(p.window_at[0])}, ${n(p.window_at[1])}` : '?'}`,
    `  ignoring cursor ${rust?.ignoring_cursor ?? '?'}`,
    p?.last_error ? `  ERROR           ${p.last_error}` : ``,
    ``,
    `PAGE SIDE`,
    `  reports got     ${diag.reports}${diag.reports === 0 ? '   <-- NOTHING IS ARRIVING' : ''}`,
    `  last report     ${cur ? `${n(cur.x / dpr / scale)}, ${n(cur.y / dpr / scale)}  inside=${cur.inside}` : 'none'}`,
    `  charm centre    ${n(c.x)}, ${n(c.y)}   (model units)`,
    `  distance        ${dist === null ? '—' : n(dist)}  /  grabbable under ${GRAB_RADIUS}`,
    `  interactive     js=${interactive}  asked=${diag.wanted}`,
    `  set_interactive ok=${diag.ok}  failed=${diag.failed}`,
    diag.lastError ? `  ERROR           ${diag.lastError}` : ``,
    ``,
    `page  ${window.innerWidth} x ${window.innerHeight}  dpr=${window.devicePixelRatio}   scale=${rust?.scale ?? '?'}`,
    `charm ${charm.slug}  zoom=${scale}  dangled=${sim.dangled}`,
    rust?.error ? `RUST ERROR  ${rust.error}` : ``,
  ].filter((l) => l !== ``).join('\n');
}
setInterval(paintDiagnostics, 500);

// Rust heartbeats every two seconds even when the cursor is far away. If ten
// seconds pass with nothing at all, the two halves of the app aren't talking
// and the charm is about to sit there ungrabbable — so say so on screen
// rather than making someone find a menu that may itself be dead.
setTimeout(() => {
  if (diag.reports === 0 && tauri) {
    diag.on = true;
    diagEl.hidden = false;
    paintDiagnostics();
  }
}, 10000);

// ---- Boot -----------------------------------------------------------
async function boot() {
  const saved = await invoke('load_settings');
  if (saved) settings = { ...defaults, ...saved };

  photos = await loadPhotos(invoke);
  charm = findCharm(settings.charm) ?? CHARMS[0];
  if(isPhotoCharm(charm.slug) && !photos[charm.slug]) {charm=CHARMS[0];settings.charm=charm.slug;}
  syncTray();
  glyph = settings.customEmojiGlyph;
  darumaState = Math.min(Math.max(settings.darumaEyes | 0, 0), 2);
  drishtiIdx = Math.min(Math.max(settings.drishtiColor | 0, 0), DRISHTI_PAINTS.length - 1);
  scale = settings.charmZoom;
  sim.segmentScale = settings.cordScale;

  // Fit the strip using the page's own pixel ratio: sized from Tauri's scale
  // factor it came out 350 CSS px tall on a 150% display instead of 420, which
  // is less room than a hard swing needs.
  //
  // Deliberately NOT awaited. Awaiting it held up the whole boot — and on the
  // first run after this landed the charm simply never appeared, because a
  // window call that doesn't return takes the render loop down with it. The
  // charm is the product; nothing the shell does may stand in front of it.
  // The resize listener below picks up the new size whenever it arrives.
  fitOverlay();
  watchPixelRatio();

  sizeWindow();
  window.addEventListener('resize', sizeWindow);
  rebuildCharm();
  render();

  // The drop-in entrance, exactly as the app and the site do it.
  if (settings.dangled) setTimeout(() => sim.setDangled(true), 400);

  // One quiet look for a newer charm a little after launch — the twin of the
  // Mac's Sparkle check. It downloads and stages; nothing interrupts the user,
  // and the new version is there next time the app starts.
  setTimeout(() => {
    invoke('check_for_updates').catch(() => {});
  }, 8000);

  let last = 0, acc = 0;
  const frame = (t) => {
    requestAnimationFrame(frame);
    try {
      const dt = last === 0 ? DT : Math.min((t - last) / 1000, 0.1);
      if(last && t-last>4000) photoState.close();
      last = t;
      acc += dt;
      let stepped = false;
      while (acc >= DT) { sim.step(); acc -= DT; stepped = true; }
      if (stepped) render();
    } catch (err) {
      console.error('[dangle]', err);
    }
  };
  requestAnimationFrame(frame);
}

listen('photos-changed', async () => {
  photos=await loadPhotos(invoke);photoState.close();
  if(isPhotoCharm(charm.slug) && !photos[charm.slug]) selectCharm('nazar');
  else rebuildCharm();syncTray();
});
document.addEventListener('visibilitychange',()=>{if(document.hidden){photoState.close();syncTray();}});
boot();

// The headless hooks, same names the site exposes, so one console recipe
// debugs both.
globalThis.__dangle = {
  advance(seconds) {
    for (let i = 0; i < Math.round(seconds * 120); i++) sim.step();
    render();
    return { end: { x: end.x, y: end.y }, anchorX: sim.anchorX, anchorY: sim.anchorY,
             scale, angleDeg: sim.endAngle() * 180 / Math.PI };
  },
  current: () => ({ slug: charm.slug, glyph, dangled: sim.dangled, darumaState, interactive, photoOpen:photoState.opened, photoIndex:photoState.printIndex }),
  select: (slug) => selectCharm(slug),
  ritual: () => performRitual(),
  toggle: () => setDangled(!sim.dangled),
  charms: () => allCharms().map((c) => ({ slug: c.slug, name: c.name })),
  // The hit test, exposed so the click-through can be checked without a mouse.
  hitTest: (x, y) => overCharm(x / scale, y / scale),
  diagnostics(on = !diag.on) {
    diag.on = on;
    document.getElementById('dg-diag').hidden = !on;
    return paintDiagnostics().then(() => on);
  },
};
