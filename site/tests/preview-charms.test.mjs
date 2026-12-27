// Charms that exist but haven't shipped.
//
// A charm can be finished, painted, wired and working on all three platforms
// long before it goes out to anyone. During that gap the Windows test build
// should carry it — that is what testers are for — while the website says
// nothing, because a gallery advertising a charm nobody can download is a
// promise the product can't keep.
//
// The failure here is silent: adding a charm to the catalog publishes it to
// the marketing site by default, and nobody notices until it's live.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { CHARMS, PUBLIC_CHARMS } from '../src/lib/charms.mjs';

test('preview charms are kept off the public list', () => {
  const preview = CHARMS.filter((c) => c.preview);
  for (const c of preview) {
    assert.ok(!PUBLIC_CHARMS.includes(c),
      `${c.slug} is marked preview but is still in PUBLIC_CHARMS`);
  }
  assert.equal(PUBLIC_CHARMS.length, CHARMS.length - preview.length);
});

test('every shipped charm is still public', () => {
  // The flag is opt-in; forgetting to remove it at release time would quietly
  // drop a charm from the site.
  for (const slug of ['nazar', 'hamsa', 'nimbu-mirchi', 'drishti-bommai',
                      'daruma', 'maneki-neko', 'horseshoe', 'scarab', 'custom']) {
    assert.ok(PUBLIC_CHARMS.some((c) => c.slug === slug),
      `${slug} shipped in 1.0 and must stay on the site`);
  }
});

test('the public pages read the public list, never the raw catalog', () => {
  // The whole guard is one import away from being undone.
  for (const page of ['index', 'press']) {
    const src = readFileSync(new URL(`../src/pages/${page}.astro`, import.meta.url), 'utf8');
    assert.ok(!/\bCHARMS\b(?!_)/.test(src.replace(/PUBLIC_CHARMS/g, '')),
      `${page}.astro references CHARMS directly; it must use PUBLIC_CHARMS`);
  }
});

test('a preview charm is still whole, so the test build can hang it', () => {
  // Hidden from the site is not the same as half-built.
  for (const c of CHARMS.filter((x) => x.preview)) {
    assert.ok(c.name && c.origin && c.description, `${c.slug} is missing its plaque text`);
    assert.ok(c.ritual?.kind && c.ritual?.label, `${c.slug} is missing its ritual`);
    assert.ok(Number.isFinite(c.attach) && Number.isFinite(c.hangOffset),
      `${c.slug} is missing its hang geometry`);
    assert.ok(c.art?.type, `${c.slug} is missing its art`);
  }
});
