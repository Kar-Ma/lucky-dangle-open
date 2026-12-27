import { test } from 'node:test';
import assert from 'node:assert/strict';
import { cropRect, PhotoRitual, photoCharmSvg, noteFits, photoHit, locketGeometry, locketDesigns } from '../src/lib/photo-charms.mjs';
test('photo crop stays square and inside source at extremes',()=>{
  assert.deepEqual(cropRect(400,200,{x:1,y:0,zoom:2}),{x:300,y:0,width:100,height:100});
  for(const x of [-10,0,.5,1,NaN]) for(const zoom of [-1,1,6,Infinity]){
    const r=cropRect(300,500,{x,y:x,zoom});
    assert.equal(r.width,r.height);assert.ok(r.x>=0 && r.x+r.width<=300 && r.y>=0 && r.y+r.height<=500);
  }
});
test('rapid locket reversal is continuous and each instance stays independent',()=>{
  const a=new PhotoRitual(),b=new PhotoRitual();a.perform('locket',10);
  const angle=a.angle(10.2);a.perform('locket',10.2);
  assert.equal(a.angle(10.2),angle);assert.equal(a.angle(20),0);assert.equal(b.angle(20),0);
  a.perform('locket',20,true);assert.equal(a.angle(20),145);
  a.close();assert.equal(a.angle(21),0);
});
test('reduced motion skips flutter; notes and image URLs cannot inject markup',()=>{
  const state=new PhotoRitual();state.perform('photo-print',0,true);assert.equal(state.flutter,-Infinity);
  const svg=photoCharmSvg('photo-print',{url:'https://tracking.test/photo',note:'<script>"&'});
  assert.ok(!svg.includes('tracking.test'));assert.ok(!svg.includes('<script>'));assert.ok(svg.includes('&lt;script&gt;'));
  assert.equal(noteFits('hi\nthere'),false);assert.equal(noteFits('a'.repeat(25)),false);
  assert.equal(noteFits('hello',()=>71),false);
});
test('empty transparent margins are click through and the open lid has a hit path',()=>{
  const s=new PhotoRitual();const contains=(path,x,y)=>x>=-41&&x<=39&&y>=9&&y<=82;
  assert.equal(photoHit('photo-print',90,40,s,0,contains),false);
  s.perform('locket',0,true);assert.equal(photoHit('locket',-75,40,s,1,contains),true);
  assert.equal(photoHit('locket',-110,40,s,1,contains),false);
});

test('locket design defaults safely and each design uses a matching shell and photo aperture',()=>{
  assert.equal(locketGeometry(undefined).design,'heart');
  assert.equal(locketGeometry('../../bad').design,'heart');
  for(const design of locketDesigns){
    const geo=locketGeometry(design),svg=photoCharmSvg('locket',{design});
    assert.ok(svg.includes(geo.lid));assert.ok(svg.includes(geo.shell));
    assert.ok(geo.pivot<geo.body[0]+geo.body[2]/2);
    assert.ok(geo.aperture[0]>geo.body[0]);
    assert.ok(geo.aperture[0]+geo.aperture[2]<geo.body[0]+geo.body[2]);
    assert.ok(svg.includes(`data-locket-design="${design}"`));
  }
});

test('print swaps are ordered, bounded, isolated and immediate with reduced motion',()=>{
  const state=new PhotoRitual(),other=new PhotoRitual();
  state.perform('photo-print',0,false,7);state.perform('photo-print',.1,false,7);
  assert.equal(state.printIndex,1);assert.equal(other.printIndex,0);
  assert.equal(state.printPose(.1).index,0);assert.equal(state.printPose(.6).index,1);
  for(let t=0;t<1.1;t+=.01){const p=state.printPose(t);assert.ok(p.opacity>=0&&p.opacity<=1);assert.ok(Math.abs(p.x)<=29);}
  for(let i=0;i<6;i++)state.perform('photo-print',2+i,true,7);
  assert.equal(state.printIndex,0);assert.equal(state.printPose(9).opacity,1);assert.equal(state.printPose(9).lift,0);
  const svg=photoCharmSvg('photo-print',{items:[{note:'first'},{note:'second'}]},1);
  assert.ok(svg.includes('second'));assert.ok(!svg.includes('first'));
});
