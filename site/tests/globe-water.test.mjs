import test from 'node:test';
import assert from 'node:assert/strict';
import '../../Sources/LuckyDangle/Resources/globe-water.js';

function shake(amplitude) {
  const water = new globalThis.GlobeWater();
  let peak = 0, highest = 83;
  for (let i = 0; i < 1500; i++) {
    const t = i / 60;
    const x = t < 1.5 ? amplitude * Math.sin(15*t)*Math.sin(Math.PI*t/1.5) : 0;
    water.update(1/60, x, 0, x/250);
    peak = Math.max(peak, water.flakes.filter(f => f.airborne).length);
    for (const f of water.flakes) {
      highest = Math.min(highest, f.y);
      assert.ok(Math.hypot((f.x-32)/29,(f.y-45)/27) <= 1.00001);
    }
    if (i === 95 && amplitude === 28) assert.ok(water.flakes.some(f => f.airborne));
  }
  return {water, peak, highest};
}
test('snow starts on the bed, responds to shake strength, then deposits without losing grains',()=>{
  const quiet = shake(0), gentle = shake(2), hard = shake(28);
  assert.equal(quiet.peak,0);
  assert.ok(gentle.peak>0 && gentle.peak<hard.peak);
  assert.ok(hard.peak>=400 && hard.highest<34);
  for (const {water} of [gentle,hard]) {
    assert.equal(water.flakes.length,420);
    assert.ok(water.flakes.every(f=>!f.airborne && Math.abs(f.y-water.floor(f.x)+f.layer)<1e-5));
  }
});
