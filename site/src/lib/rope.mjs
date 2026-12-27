// The rope simulation, extracted verbatim from Dangle.astro so the website
// and the Windows app run ONE copy of the feel instead of two hand-mirrored
// ones. The math here is the app's RopeModel.swift, ported to the 120 Hz
// constant set (the portfolio's 60 fps 0.96/0.5 rescaled) — do not tune it
// without being asked. `tests/rope.test.mjs` pins the numbers.
//
// What lives here: points, anchor, gravity, wind, drag, the fidget-brush,
// the dip-and-lift. What deliberately does NOT: rendering, scale, scroll
// morph, rituals, DOM — those are each host's own business. The sim never
// touches the document, which is what lets it run headlessly in node.

import { ROPE } from './charms.mjs';

export const N = ROPE.count;
export const SEG = ROPE.segment;
export const REST = ROPE.rest;
export const MAX_LEN = REST * 1.4;
export const HANG_Y = ROPE.hangY;
export const RETRACTED = -(REST + 90);
export const DT = 1 / 120;

/// The undangle pull-up, in seconds (RopeModel's fixed-duration lift).
const LIFT_DURATION = 0.3;

export class RopeSim {
  /// `hangOffset` is the hanging charm's body drop below the rope end, so
  /// every charm's body settles at the same height. `segmentScale` lengthens
  /// or shortens the cord itself — the app's `cordScale`, which it passes to
  /// the rope as `segmentScale`. `random` is injectable purely so tests can
  /// make `flick()` reproducible; the hosts leave it.
  constructor({ hangOffset = 0, segmentScale = 1, random = Math.random } = {}) {
    this.hangOffset = hangOffset;
    this.segmentScale = segmentScale;
    this.random = random;

    this.anchorX = 0;
    this.anchorY = RETRACTED;
    /// Where the anchor is being carried to, in model units. null = stay put.
    this.anchorXTarget = null;
    this.minAX = 90;
    this.maxAX = 1000;
    /// How hard the anchor eases toward the hang point while dangled —
    /// RopeModel.dropEase. 0.08 is the feel; the About pane's big zoomed
    /// curator lowers it (0.05) so his arrival doesn't slam the frame edges.
    this.dropEase = 0.08;

    this.pts = Array.from({ length: N }, (_, i) => ({
      x: 0, y: RETRACTED + i * SEG, px: 0, py: RETRACTED + i * SEG,
    }));

    this.dangled = false;
    this.dragging = false;
    this.dragTarget = null;
    this.mouse = null;
    this.lastMouse = null;
    this.mVX = 0;
    this.mVY = 0;
    this.elapsed = 0;

    // Undangle: the dip-then-lift (anticipation, then the pull-up).
    this.dipRemaining = 0;
    this.dipY = 0;
    this.liftT = -1;
    this.liftFromY = 0;

    /// Called with the new anchorX while the charm is held near the top edge
    /// and the anchor slides with it. Hosts use it to persist the placement.
    this.onAnchorSlide = null;
  }

  get end() { return this.pts[N - 1]; }

  /// The cord's own measurements, which move with `segmentScale`. Everything
  /// that used the module constants reads these instead, so a longer cord is
  /// a longer cord and not just a charm hung further down.
  get seg() { return SEG * this.segmentScale; }
  get rest() { return this.seg * (N - 1); }
  get maxLen() { return this.rest * 1.4; }

  hangTarget() { return HANG_Y - this.hangOffset; }

  /// Hang direction at the rope end, radians from straight down.
  endAngle() {
    const a = this.pts[N - 2], b = this.pts[N - 1];
    return Math.atan2(b.x - a.x, b.y - a.y);
  }

  /// A point along the rope, t in 0..1, with the local thread angle — used
  /// to ride beads and the garland's chilies on the curve.
  interpolated(t) {
    const s = Math.min(Math.max(t, 0), 1) * (N - 1);
    const i = Math.min(Math.floor(s), N - 2);
    const f = s - i;
    const a = this.pts[i], b = this.pts[i + 1];
    return {
      x: a.x + (b.x - a.x) * f,
      y: a.y + (b.y - a.y) * f,
      angle: Math.atan2(b.x - a.x, b.y - a.y),
    };
  }

  /// Drop the charm straight and still — the reduced-motion pose, and the
  /// deterministic starting state for tests.
  staticRest() {
    this.anchorY = this.hangTarget();
    const seg = this.seg;
    for (let i = 0; i < N; i++) {
      const p = this.pts[i];
      p.x = p.px = this.anchorX;
      p.y = p.py = this.anchorY + i * seg;
    }
  }

  /// A sideways kick at the rope end. The only nondeterminism in the sim.
  flick() {
    this.end.px += (18 + this.random() * 8) * (this.random() < 0.5 ? 1 : -1);
  }

  /// Summon or banish (RopeModel.setDangled): banishing dips first — the
  /// thread slipping off its hook — then lifts; summoning drops in with a
  /// sideways kick so it arrives with a swing.
  setDangled(on) {
    if (on === this.dangled) return;
    this.dangled = on;
    if (on) {
      this.dipRemaining = 0;
      this.liftT = -1;
      this.flick();
    } else {
      this.dipRemaining = 0.18;
      this.dipY = this.anchorY + 16;
    }
  }

  /// The hand holds the charm BODY, but the physics pin is the rope end at
  /// the charm's top attach point — place it hangOffset short of the cursor
  /// along the taut-rope line so the grip feels centered on the body.
  /// Clamped to max stretch so it feels like a cord, not a rubber band.
  dragTo(p) {
    const dx = p.x - this.anchorX, dy = p.y - this.anchorY;
    const d = Math.max(Math.hypot(dx, dy), 1);
    const c = Math.min(Math.max(d - this.hangOffset, 1), this.maxLen);
    this.dragTarget = { x: this.anchorX + (dx / d) * c, y: this.anchorY + (dy / d) * c };
  }

  /// One 120 Hz tick.
  step() {
    const pts = this.pts;
    const end = this.end;
    this.elapsed += DT;

    // Horizontal glide toward where the host wants the anchor: constant
    // carry speed with a soft ease-out arrival, straight from RopeModel —
    // proportional easing reads as a yank; a charm is carried gently.
    if (this.anchorXTarget !== null && !this.dragging) {
      const dx = this.anchorXTarget - this.anchorX;
      this.anchorX += Math.max(-3.6, Math.min(3.6, dx * 0.02));
      if (Math.abs(this.anchorXTarget - this.anchorX) < 0.5) this.anchorX = this.anchorXTarget;
    }

    // Anchor height. Dangled: exponential ease toward the hang point (lifted
    // by the charm's hang offset, so every charm's body hangs at the same
    // height) — the rope trailing behind makes the drop catch with a bounce.
    // Undangling: dip first ("lifting it off the hook" anticipation), then
    // a fixed-duration smoothstep pull-up.
    if (this.dangled) {
      this.liftT = -1;
      const target = this.hangTarget();
      this.anchorY += (target - this.anchorY) * this.dropEase;
      if (Math.abs(this.anchorY - target) < 0.5) this.anchorY = target;
    } else if (this.dipRemaining > 0) {
      this.dipRemaining -= DT;
      this.anchorY += (this.dipY - this.anchorY) * 0.15;
      if (this.dipRemaining <= 0) {
        this.liftT = 0;
        this.liftFromY = this.anchorY;
      }
    } else if (this.liftT >= 0) {
      this.liftT += DT;
      const p = Math.min(this.liftT / LIFT_DURATION, 1);
      const eased = p * p * (3 - 2 * p);
      this.anchorY = this.liftFromY + (RETRACTED - this.liftFromY) * eased;
      if (p >= 1) this.liftT = -1;
    }

    // Idle wind: one slow coherent lean (two beat frequencies so it never
    // loops obviously), strongest at the free end. Per-point phase offsets
    // fight the constraint solver and read as jitter.
    const wind = 0.0035 * Math.sin(this.elapsed * 0.55) + 0.002 * Math.sin(this.elapsed * 1.3 + 0.8);

    for (let i = 1; i < N; i++) {
      const p = pts[i];
      const vx = (p.x - p.px) * 0.98;
      const vy = (p.y - p.py) * 0.98;
      p.px = p.x; p.py = p.y;
      p.x += vx + wind * (i / (N - 1));
      p.y += vy + 0.125; // gravity
    }

    if (this.mouse && !this.dragging) {
      if (this.lastMouse) {
        this.mVX = this.mVX * 0.75 + (this.mouse.x - this.lastMouse.x) * 0.25;
        this.mVY = this.mVY * 0.75 + (this.mouse.y - this.lastMouse.y) * 0.25;
      }
      this.lastMouse = this.mouse;

      // Fidget-brush: the cursor is a soft fingertip against the charm body
      // (hanging OFF below the rope end). Touch eases the charm AWAY — never
      // toward it; sticking to the hand is what a real grab is for. Squared
      // falloff keeps an edge graze a whisper; the carry term rides the
      // cursor's own smoothed velocity so a swipe swats, capped so it never
      // launches. Vertical response muted: a hanging thing swings aside.
      const ea = this.endAngle();
      const cx = end.x + this.hangOffset * Math.sin(ea);
      const cy = end.y + this.hangOffset * Math.cos(ea);
      const dxm = cx - this.mouse.x, dym = cy - this.mouse.y;
      const dm = Math.hypot(dxm, dym);
      const reach = 40;
      if (dm < reach && dm > 0.5) {
        const pen = (reach - dm) / reach;
        const push = pen * pen * 0.4;
        const carry = pen * 0.1;
        const sx = (dxm / dm) * push + Math.max(-14, Math.min(14, this.mVX)) * carry;
        const sy = (dym / dm) * push + Math.max(-14, Math.min(14, this.mVY)) * carry;
        end.x += sx;
        end.y += sy * 0.35;
      }
      // Brush-sway: rope points dodge a passing cursor (never the charm's own).
      for (let i = 1; i < N - 2; i++) {
        const p = pts[i];
        const dx = p.x - this.mouse.x, dy = p.y - this.mouse.y;
        const d2 = dx * dx + dy * dy;
        if (d2 < 1600 && d2 > 1) {
          const d = Math.sqrt(d2);
          const f = ((40 - d) / 40) * 0.8;
          p.x += (dx / d) * f;
          p.y += (dy / d) * f;
        }
      }
    } else {
      // Cursor gone or grabbed: forget the velocity so a returning cursor
      // doesn't arrive with a phantom swipe.
      this.lastMouse = null;
      this.mVX = 0;
      this.mVY = 0;
    }

    // Unhook-and-slide: while the charm is held near the top edge, the
    // anchor follows it horizontally — drag it up and re-hang it anywhere.
    // A hand on the charm outranks whatever the host was carrying it toward.
    if (this.dragging && this.dragTarget && this.dragTarget.y < 60) {
      this.anchorX += (this.dragTarget.x - this.anchorX) * 0.12;
      this.anchorX = Math.min(Math.max(this.anchorX, this.minAX), this.maxAX);
      this.onAnchorSlide?.(this.anchorX);
    }

    const seg = this.seg;
    for (let k = 0; k < 5; k++) {
      pts[0].x = this.anchorX;
      pts[0].y = this.anchorY;
      if (this.dragging && this.dragTarget) {
        end.x = this.dragTarget.x;
        end.y = this.dragTarget.y;
      }
      for (let i = 0; i < N - 1; i++) {
        const a = pts[i], b = pts[i + 1];
        const dx = b.x - a.x, dy = b.y - a.y;
        const d = Math.max(Math.hypot(dx, dy), 0.0001);
        const diff = (d - seg) / d / 2;
        const ox = dx * diff, oy = dy * diff;
        if (i === 0) {
          b.x -= ox * 2; b.y -= oy * 2;
        } else if (this.dragging && i === N - 2) {
          a.x += ox * 2; a.y += oy * 2;
        } else {
          a.x += ox; a.y += oy;
          b.x -= ox; b.y -= oy;
        }
      }
    }
  }
}
