import './photo-charms.css';
import { scenes, sceneSrc } from '@shared/snowfall.mjs';
import { isPhotoCharm, photoCharmSvg, PhotoRitual, animatePhoto } from '@shared/photo-charms.mjs';
import { loadPhotos } from './photo-storage.js';
import { editPhoto } from './photo-editor.js';
// The settings window: Gallery, General, About — the Mac app's three tabs, in
// its order and its words.
//
// The gallery cards are museum plaques: each hangs a still of its own charm
// above the name, origin and lore, with a quiet capsule that performs that
// charm's ritual. Everything is built from the shared catalog, so a card can
// never disagree with the charm actually hanging on screen.
//
// This window owns no state. It reads settings, and tells the overlay what
// changed through the same `command` event the tray speaks on — the overlay is
// the only writer of the settings file.

import {
  CHARMS, CREATOR, ROPE, GARLAND, beadDefs, beadSvg, charmArtSvg, cordStrokesSvg,
  cordEndSvg, darumaPupilsSvg,
} from '@shared/charms.mjs';
import { RopeSim, N, DT } from '@shared/rope.mjs';

const tauri = globalThis.__TAURI__ ?? null;
const invoke = (cmd, args) => tauri?.core?.invoke(cmd, args) ?? Promise.resolve(null);
const emit = (evt, payload) => tauri?.event?.emit(evt, payload) ?? Promise.resolve();
const listen = (evt, fn) => tauri?.event?.listen(evt, fn) ?? Promise.resolve(() => {});

const command = (kind, extra = {}) => emit('command', { kind, ...extra });

let settings = {};
let charms = [];
let photos = {};
const photoRituals = new Map();
// App-only presentation: shared website catalog order stays untouched.
const NEW_GALLERY_CHARMS = ['snow-globe','mistletoe'];
const SEEN_GALLERY_KEY = 'seenNewGalleryCharms';
let seenGalleryCharms = new Set();
try { const saved=JSON.parse(localStorage.getItem(SEEN_GALLERY_KEY)||'[]'); if(Array.isArray(saved))seenGalleryCharms=new Set(saved); } catch {}
const isNewCharm = slug => NEW_GALLERY_CHARMS.includes(slug)&&!seenGalleryCharms.has(slug);
function markGallerySeen(slug, card) {
  if(!isNewCharm(slug))return;
  seenGalleryCharms.add(slug);
  try { localStorage.setItem(SEEN_GALLERY_KEY,JSON.stringify([...seenGalleryCharms])); } catch {}
  card.querySelector('.new-charm')?.remove();
  card.setAttribute('aria-label',card.getAttribute('aria-label').replace(', new',''));
}
/// Bumped after a ritual so state-titled buttons (the daruma) re-read.
let darumaState = 0;

const DARUMA_LABELS = ['Make a wish', 'Wish granted', 'Begin anew'];
const ritualLabel = (c) =>
  c.ritual?.kind === 'daruma' ? DARUMA_LABELS[darumaState] : (c.ritual?.label ?? 'Give it a flick');

// First emoji-presentation grapheme wins; letters and digits are not charms
// (the Mac app's Charm.firstEmoji rule, same as the site's editor).
const firstEmoji = (text) => {
  try {
    for (const { segment } of new Intl.Segmenter().segment(text)) {
      if (/\p{Extended_Pictographic}/u.test(segment) && !/^[\w#*]$/.test(segment)) return segment;
    }
  } catch {}
  return null;
};

// ---- The hanging still on each card ---------------------------------
// The app's gallery minis: a short rope (segmentScale 0.6), a full-size charm,
// bead stations in absolute px above the rope end. Static by design — the
// interactive one is the charm on your screen; these are the plaques.
const SEGMENT_SCALE = 0.6;

function miniSvg(charm, lean = 0) {
  const rest = ROPE.rest * SEGMENT_SCALE;
  const off = charm.hangOffset;
  const anchorY = ROPE.hangY - off;
  const endY = anchorY + rest;
  // The thread overshoots the top of the box by a wide margin and lets the
  // card's clipping cut it at the frame edge, so the rope visibly enters from
  // the card's border — the same trick the app's cards use.
  let inner = cordStrokesSvg(`M 0 -80 L 0 ${endY.toFixed(1)}`);

  if (charm.art.type === 'garland') {
    GARLAND.slots.forEach((t, j) => {
      const y = anchorY + t * rest;
      const idx = GARLAND.slotSprite[j];
      const [w, h] = GARLAND.chiliSizes[idx];
      const jit = ((GARLAND.slotJitter[j] * 180) / Math.PI).toFixed(1);
      const flip = j % 2 === 0 ? '' : ' transform="scale(-1,1)"';
      inner += `<g class="sh" transform="translate(0 ${y.toFixed(1)}) rotate(${jit})">
        <image href="/charms/nimbu-chili-${idx + 1}.png" x="${-w / 2}" y="${-h / 2}"
          width="${w}" height="${h}"${flip}/></g>`;
    });
    const [lw, lh] = GARLAND.lemon;
    inner += `<g class="sh" transform="translate(0 ${endY.toFixed(1)})">
      <image href="/charms/nimbu-lemon.png" x="${-lw / 2}" y="${-lh / 2}"
        width="${lw}" height="${lh}"/>
      <image href="/charms/nimbu-coal.png" x="${-GARLAND.coal[0] / 2}"
        y="${(GARLAND.coalDrop - GARLAND.coal[1] / 2).toFixed(1)}"
        width="${GARLAND.coal[0]}" height="${GARLAND.coal[1]}"/></g>`;
  } else {
    if (charm.beads) {
      const b = charm.beads;
      const sizes = [7, b.bigSize, 7];
      const kinds = [b.small, b.big, b.bottom ?? b.small];
      ROPE.stations.slice(0, b.count ?? 3).forEach((d, i) => {
        const y = endY - d - b.raise;
        inner += `<g class="bd" transform="translate(0 ${y.toFixed(1)})">${beadSvg(kinds[i], sizes[i], settings.customEmojiGlyph)}</g>`;
      });
    }
    // The gallery daruma hangs with both eyes painted — the wish already
    // granted, the best advertisement a wishing doll can make.
    const pupils = charm.slug === 'daruma' ? darumaPupilsSvg(charm, 2) : '';
    const glyph = charm.slug === 'custom' ? settings.customEmojiGlyph : undefined;
    inner += `<g class="sh" transform="translate(0 ${endY.toFixed(1)})">${isPhotoCharm(charm.slug)?photoCharmSvg(charm.slug,photos[charm.slug]):charmArtSvg(charm.slug === 'snow-globe' ? {...charm, art:{...charm.art, src:sceneSrc(settings.snowGlobeScene)}} : charm,glyph)}${pupils}${cordEndSvg(charm)}</g>`;
  }

  // xMidYMin: top-aligned. Centred, the rope lands above the card and every
  // charm's thread appears to start somewhere different.
  return `<svg viewBox="-126 -8 253 200" preserveAspectRatio="xMidYMin meet"
    role="img" aria-label="${charm.name}, hanging">
    <g transform="rotate(${lean} 0 ${anchorY})">${inner}</g></svg>`;
}

// ---- Gallery ---------------------------------------------------------
function renderGallery() {
  photoRituals.clear();
  const host = document.getElementById('gallery');
  host.innerHTML = charms.map((c, i) => {
    // A little lean, alternating, so the wall isn't rigid.
    const lean = [-2.5, 1.5, -1, 2][i % 4];
    // A div, not a button: a <button> does not grow to its content inside a
    // grid (the tall cards lost their ritual capsule off the bottom), and a
    // button nested inside another button is invalid besides.
    return `<div class="card" role="button" tabindex="0" data-slug="${c.slug}"
      aria-pressed="${c.slug === settings.charm}"
      aria-label="Hang the ${c.name}${isNewCharm(c.slug)?', new':''}">
      ${isNewCharm(c.slug)?'<span class="new-charm">New</span>':''}
      <div class="hang">${miniSvg(c, lean)}</div>
      <div class="plaque">
        <span class="name">${c.name}</span>
        ${c.slug === 'snow-globe' ? `<label>Scene <select class="snow-scene">${Object.keys(scenes).map(name => `<option${name === settings.snowGlobeScene ? ' selected' : ''}>${name}</option>`).join('')}</select></label>` : isPhotoCharm(c.slug) ? `<button class="origin photo-edit"><span aria-hidden="true">${photos[c.slug] ? '▧' : '+'}</span> ${photos[c.slug] ? 'Edit photo' : 'Add your photo'}</button>` : `<span class="origin">${c.origin ?? ''}</span>`}
        <span class="lore">${c.description ?? ''}</span>
        <button class="ritual" data-ritual="${c.slug}"${c.ritual?.kind === 'emoji' ? ' aria-expanded="false"' : ''}>${ritualLabel(c)}</button>${c.ritual?.kind === 'emoji' ? `
        <div class="emoji-editor" hidden>
          <span class="mark" aria-hidden="true">✦</span>
          <input type="text" autocomplete="off" maxlength="32"
            placeholder="Win + . or paste one"
            aria-label="Type or paste any emoji to hang it" />
          <button class="done" type="button" aria-label="Use this emoji">
            <svg viewBox="0 0 20 20" aria-hidden="true"><path d="m5 10.4 3.1 3.1L15.5 6"/></svg>
          </button>
        </div>` : ''}
      </div>
    </div>`;
  }).join('');

  host.querySelectorAll('.card').forEach((el) => {
    // Space and Enter select, the way the button it replaces would have.
    el.addEventListener('keydown', (e) => {
      if (e.target === el && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); el.click(); }
    });
    el.querySelector('.snow-scene')?.addEventListener('change', e => {
      settings.snowGlobeScene = e.target.value;
      settings.charm = 'snow-globe';
      command('snow-scene', { scene: e.target.value });
      markGallerySeen('snow-globe', el);
      renderGallery();
    });
    el.addEventListener('click', (e) => {
      if (e.target.closest('.snow-scene, label')) return;
      const slug = el.dataset.slug;
      markGallerySeen(slug,el);
      if(isPhotoCharm(slug)){
        if(e.target.closest('.photo-edit') || (!e.target.closest('.ritual') && !photos[slug])) {
          editPhoto(slug,photos[slug],invoke,async()=>{photos=await loadPhotos(invoke);settings.charm=slug;command('charm',{slug});renderGallery();},async()=>{photos=await loadPhotos(invoke);if(settings.charm===slug){settings.charm='nazar';command('charm',{slug:'nazar'});}renderGallery();});return;
        }
        if(e.target.closest('.ritual')){
          let state=photoRituals.get(slug);if(!state){state=new PhotoRitual();photoRituals.set(slug,state);}
          state.perform(slug,performance.now()/1000,matchMedia('(prefers-reduced-motion: reduce)').matches,photos[slug]?.items?.length??1);
          e.target.textContent=slug==='locket'?(state.opened?'Close the locket':'Open the locket'):'Hang the next photo';
          return;
        }
      }
      // The ritual capsule performs the ritual instead of only selecting.
      if (e.target.closest('.ritual')) {
        // The emoji card is the exception: its "ritual" is choosing a glyph,
        // and the overlay has nothing to perform until one is chosen. The
        // capsule flips into a type-or-paste field instead.
        if (charms.find((c) => c.slug === slug)?.ritual?.kind === 'emoji') {
          openEmojiEditor(el);
          return;
        }
        command('ritual-charm', { slug });
        if (charms.find((c) => c.slug === slug)?.ritual?.kind === 'daruma') {
          darumaState = (darumaState + 1) % 3;
          e.target.textContent = DARUMA_LABELS[darumaState];
        }
        return;
      }
      settings.charm = slug;
      command('charm', { slug });
      host.querySelectorAll('.card').forEach((o) =>
        o.setAttribute('aria-pressed', String(o === el)));
    });
  });

  // The emoji card's editor. Windows has no palette an app may open for the
  // user, but Win+. summons the system emoji panel into any focused field,
  // so the field IS the picker (the placeholder teaches the shortcut). The
  // overlay stays the only writer: every valid glyph goes out as a command,
  // and this window only refreshes its own plaque.
  function openEmojiEditor(card) {
    const slug = card.dataset.slug;
    settings.charm = slug;
    command('charm', { slug });
    host.querySelectorAll('.card').forEach((o) =>
      o.setAttribute('aria-pressed', String(o === card)));
    const btn = card.querySelector('.ritual');
    const ed = card.querySelector('.emoji-editor');
    const input = ed.querySelector('input');
    btn.hidden = true;
    btn.setAttribute('aria-expanded', 'true');
    ed.hidden = false;
    input.value = settings.customEmojiGlyph ?? '';
    input.focus();
    input.select();
  }

  const ed = host.querySelector('.emoji-editor');
  if (ed) {
    const card = ed.closest('.card');
    const btn = card.querySelector('.ritual');
    const input = ed.querySelector('input');
    const i = charms.findIndex((c) => c.slug === card.dataset.slug);
    const close = (refocus) => {
      ed.hidden = true;
      btn.hidden = false;
      btn.setAttribute('aria-expanded', 'false');
      if (refocus) btn.focus();
    };
    // Clicks and keys inside the editor are the editor's own; without this
    // the card's select handler fires underneath, and Enter/Space in the
    // field re-trigger the card's keyboard activation.
    ed.addEventListener('click', (e) => e.stopPropagation());
    ed.addEventListener('keydown', (e) => {
      e.stopPropagation();
      if (e.key === 'Enter' || e.key === 'Escape') close(true);
    });
    ed.addEventListener('focusout', (e) => {
      if (!ed.contains(e.relatedTarget)) close(false);
    });
    ed.querySelector('.done').addEventListener('click', (e) => {
      e.stopPropagation();
      close(true);
    });
    input.addEventListener('input', () => {
      const g = firstEmoji(input.value);
      if (!g || g === settings.customEmojiGlyph) return;
      settings.customEmojiGlyph = g;
      command('emoji', { glyph: g });
      // The plaque's hanging still follows the pick live.
      card.querySelector('.hang').innerHTML =
        miniSvg(charms[i], [-2.5, 1.5, -1, 2][i % 4]);
    });
  }
}

// ---- Tabs ------------------------------------------------------------
function showTab(name) {
  document.querySelectorAll('.tabs button').forEach((b) =>
    b.setAttribute('aria-selected', String(b.dataset.tab === name)));
  document.querySelectorAll('.panel').forEach((p) => {
    p.hidden = p.id !== `tab-${name}`;
  });
}
document.querySelectorAll('.tabs button').forEach((btn) => {
  btn.addEventListener('click', () => showTab(btn.dataset.tab));
});
// The tray opens this window on a particular tab — "Open the gallery" and
// "Open settings" are two doors into the same room, as on the Mac.
listen('settings-tab', ({ payload }) => showTab(payload));

// ---- General ---------------------------------------------------------
/// Wire a slider: live preview as it moves. Saving is the overlay's job.
function slider(id, key, cmd) {
  const input = document.getElementById(id);
  input.addEventListener('input', () => {
    settings[key] = +input.value;
    command(cmd, { value: +input.value });
    syncReset();
  });
  return input;
}
const cord = slider('cord', 'cordScale', 'cord');
const zoom = slider('zoom', 'charmZoom', 'zoom');

const resetBtn = document.getElementById('reset');
const syncReset = () => {
  resetBtn.disabled = +cord.value === 1 && +zoom.value === 1;
};
resetBtn.addEventListener('click', () => {
  cord.value = 1; zoom.value = 1;
  settings.cordScale = 1; settings.charmZoom = 1;
  command('cord', { value: 1 });
  command('zoom', { value: 1 });
  syncReset();
});

const positionEl = document.getElementById('position');
const syncPosition = () => {
  const frac = settings.anchorFraction ?? 0.82;
  positionEl.querySelectorAll('button').forEach((b) => {
    // The nearest of the three presets wins; a hand-placed charm lights none
    // of them exactly, which is honest — it isn't at a preset.
    b.setAttribute('aria-pressed', String(Math.abs(+b.dataset.frac - frac) < 0.02));
  });
};
positionEl.querySelectorAll('button').forEach((b) => {
  b.addEventListener('click', () => {
    settings.anchorFraction = +b.dataset.frac;
    command('anchor', { value: +b.dataset.frac });
    syncPosition();
  });
});

// "Hang from": the monitors are Rust's to list (hang.rs); the overlay owns
// the stored choice, so this window only sends the command and redraws.
const hangRow = document.getElementById('hang-row');
const hangSelect = document.getElementById('hang-display');
const syncDisplays = async () => {
  const list = await invoke('list_displays', { stored: settings.hangDisplay ?? '' });
  const many = (list?.options?.length ?? 0) > 1;
  hangRow.hidden = !many;
  document.getElementById('hang-note').hidden = !many;
  if (!many) return;
  hangSelect.replaceChildren(...list.options.map((o) => new Option(o.name, o.id)));
  hangSelect.value = list.selected;
};
hangSelect.addEventListener('change', () => {
  settings.hangDisplay = hangSelect.value;
  command('hang-display', { slug: hangSelect.value });
});
// Commands reach every window: a move made from the tray, or a monitor
// coming or going, shows up here too.
listen('command', ({ payload }) => {
  if (payload.kind === 'hang-display') settings.hangDisplay = payload.slug ?? '';
  if (payload.kind === 'hang-display' || payload.kind === 'displays-changed') syncDisplays();
});

document.getElementById('autostart').addEventListener('change', async (e) => {
  settings.launchAtLogin = e.target.checked;
  // The registry key is Rust's to write; remembering the choice is the
  // overlay's, like every other setting.
  await invoke('set_autostart', { enabled: e.target.checked });
  await command('autostart', { value: e.target.checked });
});

document.getElementById('suggest').addEventListener('click', (e) => {
  e.preventDefault();
  invoke('open_url', {
    url: 'mailto:hello@luckydangle.com?subject=Suggest%20a%20dangle',
  });
});

// ---- About: the curator ---------------------------------------------
// The Mac About pane's easter egg, to the number (SettingsView.MiniDangle):
// the curator hangs live on the same physics as the real charm — zoom 2.9,
// a 130-unit world, a 0.7 cord, a 0.6 thread, a calm entrance, and no
// unhooking. Grab him, flick him; he took the job knowing.
function hangCurator(host) {
  const ZOOM = 2.9, WORLD = 130, CORD = 0.7, THREAD = 0.6, GRAB = 34;
  const FRAME = { w: 377, h: 470 };
  const c = CREATOR;

  const sim = new RopeSim({ hangOffset: c.hangOffset, segmentScale: THREAD });
  sim.anchorX = WORLD / 2;
  sim.minAX = sim.maxAX = WORLD / 2;   // allowsUnhook = false
  sim.dropEase = 0.05;                  // calmEntrance: a softer anchor ease…
  const kick = sim.flick.bind(sim);     // …and the entrance kick at 0.35
  sim.flick = () => {
    const before = sim.end.px;
    kick();
    sim.end.px = before + (sim.end.px - before) * 0.35;
  };

  const b = c.beads;
  const sizes = [7, b.bigSize, 7];
  const kinds = [b.small, b.big, b.bottom ?? b.small];
  host.innerHTML = `<svg viewBox="0 0 ${WORLD} ${(FRAME.h / ZOOM).toFixed(2)}"
      width="${FRAME.w}" height="${FRAME.h}" aria-hidden="true">
    <g class="cu-rope">${cordStrokesSvg('', CORD)}</g>
    <g class="cu-beads">${ROPE.stations.map((_, i) =>
      `<g class="bd">${beadSvg(kinds[i], sizes[i])}</g>`).join('')}</g>
    <g class="cu-charm sh">${charmArtSvg(c)}${cordEndSvg(c)}</g>
  </svg>`;
  const svg = host.firstElementChild;
  const cordLayers = Array.from(svg.querySelector('.cu-rope').children);
  const beadNodes = svg.querySelector('.cu-beads').children;
  const charmG = svg.querySelector('.cu-charm');
  const pts = sim.pts, end = sim.end;

  const render = () => {
    // The cord's off-frame leader, as on the Mac: it continues above the
    // anchor so the frame's clipped top edge reads as where it hangs from.
    let d = `M ${pts[0].x.toFixed(2)} ${(pts[0].y - 40).toFixed(2)} L ${pts[0].x.toFixed(2)} ${pts[0].y.toFixed(2)}`;
    for (let i = 1; i < N - 1; i++) {
      const xc = (pts[i].x + pts[i + 1].x) / 2, yc = (pts[i].y + pts[i + 1].y) / 2;
      d += ` Q ${pts[i].x.toFixed(2)} ${pts[i].y.toFixed(2)} ${xc.toFixed(2)} ${yc.toFixed(2)}`;
    }
    d += ` L ${end.x.toFixed(2)} ${end.y.toFixed(2)}`;
    for (const p of cordLayers) p.setAttribute('d', d);
    ROPE.stations.forEach((dist, i) => {
      const p = sim.interpolated(1 - (dist + b.raise) / sim.rest);
      beadNodes[i]?.setAttribute('transform',
        `translate(${p.x.toFixed(2)} ${p.y.toFixed(2)}) rotate(${(p.angle * 180 / Math.PI).toFixed(2)})`);
    });
    const ea = sim.endAngle();
    charmG.setAttribute('transform',
      `translate(${end.x.toFixed(2)} ${end.y.toFixed(2)}) rotate(${(ea * 180 / Math.PI).toFixed(2)})`);
  };

  // The hand, in model units.
  const toModel = (e) => {
    const r = svg.getBoundingClientRect();
    return { x: (e.clientX - r.left) / ZOOM, y: (e.clientY - r.top) / ZOOM };
  };
  const charmCenter = () => {
    const ea = sim.endAngle();
    return { x: end.x + c.hangOffset * Math.sin(ea), y: end.y + c.hangOffset * Math.cos(ea) };
  };
  const overCharm = (p) => { const q = charmCenter(); return Math.hypot(q.x - p.x, q.y - p.y) < GRAB; };

  let dragging = false, moved = 0, start = null;
  host.addEventListener('pointerdown', (e) => {
    const p = toModel(e);
    if (!overCharm(p)) return;
    e.preventDefault();
    host.setPointerCapture(e.pointerId);
    dragging = true; moved = 0; start = p;
    sim.dragging = true;
    sim.dragTo(p);
    host.classList.add('dragging');
  });
  host.addEventListener('pointermove', (e) => {
    const p = toModel(e);
    sim.mouse = p;   // the fidget-brush: a passing hand nudges him
    host.classList.toggle('hot', !dragging && overCharm(p));
    if (dragging) { moved = Math.max(moved, Math.hypot(p.x - start.x, p.y - start.y)); sim.dragTo(p); }
  });
  const release = () => {
    if (!dragging) return;
    dragging = false;
    sim.dragging = false;
    sim.dragTarget = null;
    host.classList.remove('dragging');
    if (moved < 6) sim.flick();   // a grab that never moved is a flick
  };
  host.addEventListener('pointerup', release);
  host.addEventListener('pointercancel', release);
  host.addEventListener('pointerleave', () => { sim.mouse = null; host.classList.remove('hot'); });

  sim.setDangled(true);
  let last = 0, acc = 0;
  const frame = (t) => {
    requestAnimationFrame(frame);
    // Only while the About tab is showing; a hidden curator needs no physics.
    if (host.offsetParent === null) { last = 0; return; }
    const dt = last === 0 ? DT : Math.min((t - last) / 1000, 0.1);
    last = t;
    acc += dt;
    let stepped = false;
    while (acc >= DT) { sim.step(); acc -= DT; stepped = true; }
    if (stepped) render();
  };
  requestAnimationFrame(frame);

  // The headless hook the overlay and the site expose too, so the curator
  // can be checked from a console (or a hidden tab) without a mouse.
  globalThis.__curator = {
    advance(seconds) {
      for (let i = 0; i < Math.round(seconds * 120); i++) sim.step();
      render();
      return { end: { x: end.x, y: end.y }, anchorY: sim.anchorY, angleDeg: sim.endAngle() * 180 / Math.PI };
    },
    flick: () => sim.flick(),
  };
}

// The links under the note open in the browser, through Rust.
document.querySelectorAll('.about .links a').forEach((a) => {
  a.addEventListener('click', (e) => {
    e.preventDefault();
    invoke('open_url', { url: a.dataset.url });
  });
});

// ---- About -----------------------------------------------------------
const updateState = document.getElementById('update-state');
document.getElementById('check-updates').addEventListener('click', async () => {
  updateState.textContent = 'Checking…';
  try {
    const found = await invoke('check_for_updates');
    updateState.textContent = found
      ? `Version ${found} is ready — it will install when you quit.`
      : 'You have the newest charm.';
  } catch (err) {
    updateState.textContent = `Could not check: ${err}`;
  }
});

// ---- Boot ------------------------------------------------------------
function loadCharms() {
  // Nine designed charms, and nothing a user can add. The charm-pack loader
  // that briefly lived here came out on purpose — see overlay.js.
  charms = [...NEW_GALLERY_CHARMS.map(slug=>CHARMS.find(c=>c.slug===slug)).filter(Boolean),...CHARMS.filter(c=>!NEW_GALLERY_CHARMS.includes(c.slug))];
  renderGallery();
}

async function boot() {
  // The bead gradients the minis reference live in one hidden defs block.
  const defs = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  defs.setAttribute('width', '0');
  defs.setAttribute('height', '0');
  defs.style.position = 'absolute';
  defs.innerHTML = `<defs>${beadDefs()}</defs>`;
  document.body.appendChild(defs);

  settings = (await invoke('load_settings')) ?? {};
  darumaState = Math.min(Math.max(settings.darumaEyes | 0, 0), 2);
  photos=await loadPhotos(invoke);
  loadCharms();

  cord.value = settings.cordScale ?? 1;
  zoom.value = settings.charmZoom ?? 1;
  document.getElementById('autostart').checked = !!settings.launchAtLogin;
  syncReset();
  syncPosition();
  syncDisplays();

  const version = await (tauri?.app?.getVersion?.() ?? Promise.resolve(null));
  // The packaged app reads its real version; a plain browser tab says so.
  document.getElementById('version').textContent = version ? `Version ${version}` : 'Development build';
  updateState.textContent = '';

  // The optional ownership stamp. Names only ever arrive through the signed
  // "Make it yours" link; nothing is typed here.
  const ownership = document.getElementById('ownership');
  if (ownership) {
    const owner = await (invoke?.('ownership_summary').catch(() => null) ?? Promise.resolve(null));
    if (owner?.name) {
      ownership.textContent = owner.kind === 'organization'
        ? `These charms, and all their luck, are brought to you by ${owner.name}.`
        : `These charms, and all the luck they bring, belong to ${owner.name}.`;
    } else {
      ownership.textContent = 'All this luck belongs to no one yet. '
        + 'The Make it yours link in your welcome email writes your name here.';
    }
  }

  hangCurator(document.getElementById('curator'));

  // The tray can ask for a particular tab at open time.
  const wanted = new URLSearchParams(location.search).get('tab');
  if (wanted) showTab(wanted);
}

function animateGalleryPhotos(){
  for(const [slug,state] of photoRituals){const card=document.querySelector(`[data-slug="${slug}"]`);if(card)animatePhoto(card,slug,state,performance.now()/1000,photos[slug]);}
  requestAnimationFrame(animateGalleryPhotos);
}
requestAnimationFrame(animateGalleryPhotos);
boot();
