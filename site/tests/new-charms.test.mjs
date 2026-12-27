import test from "node:test";
import assert from "node:assert/strict";

import {
  CHARMS, HIMMELI_TURN_DURATION, himmeliTurnState,
} from "../src/lib/charms.mjs";

test("Nazar uses the shared painted asset without changing its hanging geometry", () => {
  const nazar = CHARMS.find((charm) => charm.slug === "nazar");

  assert.ok(nazar);
  assert.equal(nazar.art.type, "image");
  assert.equal(nazar.art.src, "/charms/nazar.png");
  assert.deepEqual(nazar.art.frame, [64, 64]);
  assert.equal(nazar.attach, 0.15);
  assert.equal(nazar.hangOffset, 22.4);
  assert.equal(nazar.ritual.kind, "flick");
});

test("Ghanta and Páncháng jié retain their rituals and measured hanging geometry", () => {
  const ghanta = CHARMS.find((charm) => charm.slug === "ghanta");
  const knot = CHARMS.find((charm) => charm.slug === "chinese-knot");

  assert.ok(ghanta);
  assert.equal(ghanta.ritual.kind, "ghanta");
  assert.equal(ghanta.ritual.label, "Ring the bell");
  assert.equal(ghanta.art.src, "/charms/ghanta.png");
  // The cord-dressing pass (Aug 20): the rope hands off at the crown
  // hitch's top, and the drawn tip loops the cord around the crown bar.
  assert.equal(ghanta.attach, 0.073);
  assert.equal(ghanta.hangOffset, 35.9);
  assert.equal(ghanta.cordEnd.kind, "tip");

  assert.ok(knot);
  assert.equal(knot.name, "Páncháng jié");
  assert.equal(knot.ritual.kind, "knot");
  assert.equal(knot.ritual.label, "Tie in good fortune");
  assert.equal(knot.art.src, "/charms/chinese-knot.png");
  // The silk loop takes a bound join, not metal: the rope tip hides
  // under dark-red seizing wraps at the loop's apex.
  assert.equal(knot.attach, 0.045);
  assert.equal(knot.hangOffset, 38.2);
  assert.equal(knot.cordEnd.kind, "binding");
});

test("Himmeli is a complete public charm with a turning ritual", () => {
  const himmeli = CHARMS.find((charm) => charm.slug === "himmeli");

  assert.ok(himmeli);
  assert.equal(himmeli.origin, "Finland");
  // Shipped in Mac 1.4 / Windows 0.4.0 (Aug 20) — no preview flag.
  assert.equal(himmeli.preview, undefined);
  assert.equal(himmeli.ritual.kind, "himmeli");
  assert.equal(himmeli.ritual.label, "Set it turning");
  assert.match(himmeli.description, /abundance, prosperity, and a fruitful flow of work/);
  assert.doesNotMatch(himmeli.description, /harvest/i);
  assert.equal(himmeli.art.src, "/charms/himmeli.png");
  assert.equal(himmeli.attach, 0.05);
  assert.equal(himmeli.beads, null);
});

test("Himmeli turns gently through depth and returns exactly to rest", () => {
  const rest = himmeliTurnState(0);
  const turned = himmeliTurnState(HIMMELI_TURN_DURATION / 4);
  const halfway = himmeliTurnState(HIMMELI_TURN_DURATION / 2);
  const turnedBack = himmeliTurnState(3 * HIMMELI_TURN_DURATION / 4);
  const settled = himmeliTurnState(HIMMELI_TURN_DURATION);

  assert.deepEqual(rest, {
    scaleX: 1, rotation: 0, depth: 0, brightness: 1, shadowX: 0,
  });
  assert.ok(turned.scaleX > 0.82 && turned.scaleX < 0.88);
  assert.ok(Math.abs(turned.rotation) > 1);
  assert.ok(turned.brightness < 1);
  assert.ok(turned.shadowX < 0);
  assert.ok(Math.abs(halfway.scaleX - 1) < 1e-12);
  assert.ok(turnedBack.scaleX > 0.82 && turnedBack.scaleX < 0.88);
  assert.ok(turnedBack.brightness > 1);
  assert.ok(turnedBack.shadowX > 0);
  assert.ok(Math.abs(settled.scaleX - 1) < 1e-12);
  assert.ok(Math.abs(settled.rotation) < 1e-12);
  assert.equal(settled.depth, 0);
});

test("Himmeli's gentle turn never collapses into a flat edge", () => {
  const widths = Array.from({ length: 101 }, (_, index) =>
    himmeliTurnState((index / 100) * HIMMELI_TURN_DURATION).scaleX);

  assert.ok(Math.min(...widths) >= 0.82 - 1e-12);
  assert.ok(Math.max(...widths) <= 1);
});

test("the first-party catalog has sixteen unique charms", () => {
  assert.equal(CHARMS.length, 16);
  assert.equal(new Set(CHARMS.map((charm) => charm.slug)).size, CHARMS.length);
});
