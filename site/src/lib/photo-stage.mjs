// A photo charm hanging live inside a page section: the same rope (rope.mjs)
// as the big dangle, on a short gallery thread, like the app's About
// curator. It runs only while it is on screen. A tap performs the charm's
// ritual; a drag swings it.
import { RopeSim, N, DT } from './rope.mjs';
import { cordStrokesSvg, charmBySlug } from './charms.mjs';
import { photoCharmSvg, PhotoRitual, animatePhoto } from './photo-charms.mjs';

const WORLD = 140;          // model units across the stage
const HEIGHT = 178;         // model units down
const THREAD = 0.62;        // the gallery's short cord
const GRAB = 52;            // grab radius around the charm's body

export function hangPhotoStage(host, slug, { onRitual } = {}) {
  const charm = charmBySlug(slug);
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const state = new PhotoRitual();
  let photo = null;

  const sim = new RopeSim({ hangOffset: charm.hangOffset, segmentScale: THREAD });
  sim.anchorX = WORLD / 2;
  sim.minAX = sim.maxAX = WORLD / 2;   // no unhooking inside a section
  // An open locket's lid swings out to the left; carry the hanging point
  // over so the open pair sits centred, as the editors' previews do.
  const OPEN_SHIFT = slug === 'locket' ? 15 : 0;
  sim.maxAX += OPEN_SHIFT;
  sim.dropEase = 0.05;                  // the curator's calm entrance…
  const kick = sim.flick.bind(sim);     // …and a softer kick
  sim.flick = () => {
    const before = sim.end.px;
    kick();
    sim.end.px = before + (sim.end.px - before) * 0.45;
  };

  host.innerHTML = `<svg viewBox="0 0 ${WORLD} ${HEIGHT}" aria-hidden="true">
    <g class="ps-rope">${cordStrokesSvg('')}</g>
    <g class="ps-charm"></g>
  </svg>`;
  const svg = host.firstElementChild;
  const cordLayers = Array.from(svg.querySelector('.ps-rope').children);
  const charmG = svg.querySelector('.ps-charm');
  const pts = sim.pts, end = sim.end;
  const now = () => performance.now() / 1000;

  const draw = () => {
    charmG.innerHTML = photoCharmSvg(slug, photo, state.printPose(now()).index);
  };

  const render = () => {
    // The cord enters from above the stage's top edge.
    let d = `M ${pts[0].x.toFixed(2)} ${(pts[0].y - 60).toFixed(2)} L ${pts[0].x.toFixed(2)} ${pts[0].y.toFixed(2)}`;
    for (let i = 1; i < N - 1; i++) {
      const xc = (pts[i].x + pts[i + 1].x) / 2, yc = (pts[i].y + pts[i + 1].y) / 2;
      d += ` Q ${pts[i].x.toFixed(2)} ${pts[i].y.toFixed(2)} ${xc.toFixed(2)} ${yc.toFixed(2)}`;
    }
    d += ` L ${end.x.toFixed(2)} ${end.y.toFixed(2)}`;
    for (const p of cordLayers) p.setAttribute('d', d);
    const ea = sim.endAngle();
    charmG.setAttribute('transform',
      `translate(${end.x.toFixed(2)} ${end.y.toFixed(2)}) rotate(${(ea * 180 / Math.PI).toFixed(2)})`);
    animatePhoto(charmG, slug, state, now(), photo);
  };

  // ---- The hand ------------------------------------------------------
  const toModel = (e) => {
    const r = svg.getBoundingClientRect();
    const k = WORLD / r.width;
    return { x: (e.clientX - r.left) * k, y: (e.clientY - r.top) * k };
  };
  const overCharm = (p) => {
    const ea = sim.endAngle();
    const cx = end.x + charm.hangOffset * Math.sin(ea);
    const cy = end.y + charm.hangOffset * Math.cos(ea);
    return Math.hypot(cx - p.x, cy - p.y) < GRAB;
  };

  let dragging = false, moved = 0, start = null;
  host.addEventListener('pointerdown', (e) => {
    const p = toModel(e);
    if (!overCharm(p)) return;
    e.preventDefault();
    host.setPointerCapture(e.pointerId);
    dragging = true; moved = 0; start = p;
    if (!reduce) { sim.dragging = true; sim.dragTo(p); }
    host.classList.add('dragging');
  });
  host.addEventListener('pointermove', (e) => {
    const p = toModel(e);
    if (e.pointerType === 'mouse') sim.mouse = p;
    host.classList.toggle('hot', !dragging && overCharm(p));
    if (!dragging) return;
    moved = Math.max(moved, Math.hypot(p.x - start.x, p.y - start.y));
    if (!reduce) sim.dragTo(p);
  });
  const release = () => {
    if (!dragging) return;
    dragging = false;
    sim.dragging = false;
    sim.dragTarget = null;
    host.classList.remove('dragging');
    if (moved < 6) api.ritual();   // a tap is the ritual
  };
  host.addEventListener('pointerup', release);
  host.addEventListener('pointercancel', release);
  host.addEventListener('pointerleave', () => { sim.mouse = null; host.classList.remove('hot'); });

  // ---- Running only while visible -------------------------------------
  let visible = false, entered = false, last = 0, acc = 0;
  const frame = (t) => {
    if (!visible) { last = 0; return; }
    requestAnimationFrame(frame);
    const dt = last === 0 ? DT : Math.min((t - last) / 1000, 0.1);
    last = t;
    acc += dt;
    while (acc >= DT) { sim.step(); acc -= DT; }
    render();
  };
  if (reduce) {
    sim.dangled = true;
    sim.staticRest();
  } else {
    // Waits above the stage until it scrolls into view, then drops in.
    for (const p of pts) { p.x = p.px = sim.anchorX; }
  }
  draw();
  render();
  new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    if (!visible || reduce) return;
    if (!entered) { entered = true; setTimeout(() => sim.setDangled(true), 180); }
    requestAnimationFrame(frame);
  }, { threshold: 0.2 }).observe(host);

  const api = {
    /// { items: [{ url, note }] } for the print; { url, design } for the locket.
    setPhoto(next) {
      photo = next;
      if (slug === 'photo-print') state.printIndex = 0;
      draw();
      render();
    },
    ritual() {
      state.perform(slug, now(), reduce, photo?.items?.length ?? 1);
      if (OPEN_SHIFT) {
        sim.anchorXTarget = WORLD / 2 + (state.opened ? OPEN_SHIFT : 0);
        if (reduce) { sim.anchorX = sim.anchorXTarget; sim.staticRest(); }
      }
      if (reduce) { draw(); render(); }
      onRitual?.(state);
    },
    get opened() { return state.opened; },
    get printIndex() { return state.printIndex; },
  };
  return api;
}
