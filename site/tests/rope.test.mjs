// Pins the rope simulation's numbers.
//
// The feel is sacred and now has three consumers (the macOS app's
// RopeModel.swift, this site, and the Windows app), so a silent drift in
// any shared constant is the failure mode worth automating against. These
// goldens were generated from rope.mjs at extraction time; they are a
// regression fence, not an independent derivation — parity with the app is
// still established by eye, side by side.
//
// `flick()` is the sim's only nondeterminism, so every scenario here either
// avoids it or injects a fixed sequence.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { RopeSim, N, SEG, REST, RETRACTED, DT } from '../src/lib/rope.mjs';

/// A fixed "random" so flick() is reproducible: first call feeds the
/// magnitude, second picks the sign.
const fixedRandom = (...values) => {
  let i = 0;
  return () => values[i++ % values.length];
};

const round = (v) => Number(v.toFixed(6));
const pose = (sim) => ({
  x: round(sim.end.x),
  y: round(sim.end.y),
  angleDeg: round(sim.endAngle() * 180 / Math.PI),
});

const advance = (sim, seconds) => {
  for (let i = 0; i < Math.round(seconds / DT); i++) sim.step();
  return sim;
};

test('constants match the charm catalog', () => {
  assert.equal(N, 12);
  assert.equal(SEG, 15.5);
  assert.equal(REST, 170.5);
  assert.equal(RETRACTED, -260.5);
  assert.equal(DT, 1 / 120);
});

test('a charm at rest hangs plumb under the anchor', () => {
  const sim = new RopeSim({ hangOffset: 22.4 });
  sim.anchorX = 300;
  sim.dangled = true;
  sim.staticRest();

  // No mouse, no drag, no flick: the only motion is the idle wind.
  advance(sim, 10);

  // The wind leans it off plumb, but only just — a lean, never a swing.
  assert.ok(Math.abs(sim.end.x - 300) < 6,
    `wind lean should stay small, got ${sim.end.x - 300}`);
  assert.ok(Math.abs(sim.endAngle() * 180 / Math.PI) < 4,
    `hang angle should stay near vertical, got ${sim.endAngle() * 180 / Math.PI}`);
});

test('idle wind is deterministic and non-repeating', () => {
  const make = () => {
    const sim = new RopeSim({ hangOffset: 22.4 });
    sim.anchorX = 300;
    sim.dangled = true;
    sim.staticRest();
    return sim;
  };
  const a = advance(make(), 4);
  const b = advance(make(), 4);
  assert.deepEqual(pose(a), pose(b), 'same input must give the same pose');

  // Two beat frequencies: the lean at 4s and at 4s+one slow period differ.
  const c = advance(make(), 4 + (2 * Math.PI) / 0.55);
  assert.notDeepEqual(pose(c), pose(a), 'the wind must not loop on its slow beat');
});

test('a flick swings the charm and it settles back', () => {
  const sim = new RopeSim({ hangOffset: 22.4, random: fixedRandom(0.5, 0.9) });
  sim.anchorX = 300;
  sim.dangled = true;
  sim.staticRest();

  sim.flick();
  advance(sim, 0.25);
  const swung = Math.abs(sim.end.x - 300);
  assert.ok(swung > 8, `flick should visibly swing, got ${swung}`);

  advance(sim, 12);
  assert.ok(Math.abs(sim.end.x - 300) < 6,
    `it should settle back near plumb, got ${sim.end.x - 300}`);
});

test('drag pins the rope end and clamps to max stretch', () => {
  const sim = new RopeSim({ hangOffset: 22.4 });
  sim.anchorX = 300;
  sim.dangled = true;
  sim.staticRest();

  sim.dragging = true;
  // Reach far past the cord's length: it must clamp, not stretch.
  sim.dragTo({ x: 1200, y: 900 });
  advance(sim, 0.5);

  const reach = Math.hypot(sim.end.x - sim.anchorX, sim.end.y - sim.anchorY);
  assert.ok(reach <= REST * 1.4 + 0.5,
    `cord must not exceed max stretch, got ${reach}`);
  assert.ok(reach > REST, 'a hard pull should still stretch it past rest');
});

test('releasing a drag carries the throw', () => {
  // Verlet stores positions, not velocities, so a release should carry the
  // hand's momentum for free. At full stretch the cord snaps back hard and
  // swamps it in absolute terms — so this compares a moving release against
  // a still one that ends at the identical point.
  const held = { x: 300 + 30 * 6, y: 200 };

  const thrown = new RopeSim({ hangOffset: 22.4 });
  thrown.anchorX = 300;
  thrown.dangled = true;
  thrown.staticRest();
  thrown.dragging = true;
  // Walk the hand sideways so the end accumulates real velocity.
  for (let i = 1; i <= 30; i++) {
    thrown.dragTo({ x: 300 + i * 6, y: 200 });
    thrown.step();
  }

  const parked = new RopeSim({ hangOffset: 22.4 });
  parked.anchorX = 300;
  parked.dangled = true;
  parked.staticRest();
  parked.dragging = true;
  // Same destination, but arrived at long ago — the hand is still.
  for (let i = 0; i < 30; i++) {
    parked.dragTo(held);
    parked.step();
  }

  assert.ok(Math.abs(thrown.end.x - parked.end.x) < 1e-9,
    'both should be released from the same point');

  for (const sim of [thrown, parked]) {
    sim.dragging = false;
    sim.dragTarget = null;
    advance(sim, 0.2);
  }

  assert.ok(thrown.end.x > parked.end.x,
    `a thrown charm must travel further than a parked one, got ` +
    `${thrown.end.x} vs ${parked.end.x}`);
});

test('undangling dips before it lifts', () => {
  const sim = new RopeSim({ hangOffset: 22.4, random: fixedRandom(0.5, 0.9) });
  sim.anchorX = 300;
  sim.dangled = true;
  sim.staticRest();

  const restY = sim.anchorY;
  sim.setDangled(false);

  // Anticipation: the anchor sags before the pull-up.
  advance(sim, 0.12);
  assert.ok(sim.anchorY > restY,
    `anchor should dip below rest first, got ${sim.anchorY} vs ${restY}`);

  // Then the fixed-duration lift retracts it out of sight.
  advance(sim, 0.6);
  assert.ok(Math.abs(sim.anchorY - RETRACTED) < 1,
    `anchor should reach the retracted height, got ${sim.anchorY}`);
});

test('the anchor is carried, never yanked', () => {
  const sim = new RopeSim({ hangOffset: 22.4 });
  sim.anchorX = 300;
  sim.dangled = true;
  sim.staticRest();
  sim.anchorXTarget = 900;

  let maxJump = 0;
  let prev = sim.anchorX;
  for (let i = 0; i < 600; i++) {
    sim.step();
    maxJump = Math.max(maxJump, Math.abs(sim.anchorX - prev));
    prev = sim.anchorX;
  }
  assert.ok(maxJump <= 3.6 + 1e-9, `carry speed is capped, got ${maxJump}`);
  assert.equal(sim.anchorX, 900, 'and it arrives exactly');
});

test('the anchor slide reports placements while held at the top edge', () => {
  const sim = new RopeSim({ hangOffset: 22.4 });
  sim.anchorX = 300;
  sim.dangled = true;
  sim.staticRest();

  const seen = [];
  sim.onAnchorSlide = (x) => seen.push(x);

  sim.dragging = true;
  sim.dragTarget = { x: 500, y: 20 }; // held up near the top edge
  advance(sim, 0.5);

  assert.ok(seen.length > 0, 'held at the top edge, the anchor should slide');
  assert.ok(sim.anchorX > 300, 'and travel toward the hand');
  assert.ok(sim.anchorX <= sim.maxAX && sim.anchorX >= sim.minAX,
    'staying inside its bounds');
});

test('a held charm below the top edge leaves the anchor alone', () => {
  const sim = new RopeSim({ hangOffset: 22.4 });
  sim.anchorX = 300;
  sim.dangled = true;
  sim.staticRest();
  sim.onAnchorSlide = () => assert.fail('should not slide');

  sim.dragging = true;
  sim.dragTarget = { x: 500, y: 200 };
  advance(sim, 0.5);

  assert.equal(sim.anchorX, 300);
});

test('the cord length is the cord, not the charm hanging lower', () => {
  // The app's `cordScale`, which it hands the rope as `segmentScale`. Wiring
  // it to hangOffset instead looks similar at rest and is wrong: the cord has
  // to actually get longer, stretch further, and carry its beads further down.
  const make = (segmentScale) => {
    const sim = new RopeSim({ hangOffset: 22.4, segmentScale });
    sim.anchorX = 300;
    sim.dangled = true;
    sim.staticRest();
    return sim;
  };

  const short = make(0.6);
  const normal = make(1);
  const long = make(1.6);

  assert.ok(Math.abs(short.rest - REST * 0.6) < 1e-9);
  assert.ok(Math.abs(long.rest - REST * 1.6) < 1e-9);

  // A longer cord hangs the charm further below the same anchor.
  assert.ok(long.end.y > normal.end.y && normal.end.y > short.end.y,
    `hang depth should follow the cord: ${short.end.y} < ${normal.end.y} < ${long.end.y}`);

  // …and the constraint solver has to agree once it runs, or the cord would
  // spring back to its old length on the first tick.
  for (const sim of [short, normal, long]) advance(sim, 3);
  const span = (s) => Math.hypot(s.end.x - s.anchorX, s.end.y - s.anchorY);
  assert.ok(span(long) > span(normal) && span(normal) > span(short),
    'the settled cord length must follow segmentScale');

  // Max stretch scales with it too — a long cord is not clamped to a short
  // cord's reach.
  long.dragging = true;
  long.dragTo({ x: 4000, y: 4000 });
  advance(long, 0.5);
  const reach = Math.hypot(long.end.x - long.anchorX, long.end.y - long.anchorY);
  assert.ok(reach > REST * 1.4,
    `a long cord should stretch past the default cord's limit, got ${reach}`);
  assert.ok(reach <= REST * 1.6 * 1.4 + 0.5, 'but still be clamped to its own');
});

test('the sim never touches the DOM', () => {
  // The whole point of the extraction: it must run in plain node.
  assert.equal(typeof globalThis.document, 'undefined');
  const sim = new RopeSim({ hangOffset: 31.1 });
  sim.dangled = true;
  sim.staticRest();
  advance(sim, 1);
  assert.ok(Number.isFinite(sim.end.x) && Number.isFinite(sim.end.y));
});
