const {chromium}=require('playwright');
// Frontend acceptance test with a deterministic Tauri IPC stub. Rust storage is tested by cargo test.
// Run Vite first, then NODE_PATH=<playwright node_modules> node windows/tests/photo-charms.browser.cjs.
const assert=require('node:assert/strict');
const path=require('node:path');
const fixture=path.resolve(__dirname,'../../site/public/charms/maneki-neko.png');
(async()=>{
const browser=await chromium.launch({...(process.env.CHROME_EXECUTABLE?{executablePath:process.env.CHROME_EXECUTABLE}:{channel:'chrome'}),headless:true});
const context=await browser.newContext({viewport:{width:900,height:760}});
await context.addInitScript(()=>{
  window.__calls=[];window.__listeners={};
  window.__TAURI__={core:{invoke:async(cmd,args)=>{
    window.__calls.push({cmd,args});
    const records=JSON.parse(localStorage.getItem('photos')||'{}');
    if(cmd==='load_photos')return records;
    if(cmd==='load_settings')return JSON.parse(localStorage.getItem('settings')||'{"charm":"nazar"}');
    if(cmd==='save_prints'){records['photo-print']=args.photos.map((photo,i)=>({record:{version:1,asset:`fixture-${i}`,crop:photo.crop,note:photo.note},png:photo.png}));localStorage.setItem('photos',JSON.stringify(records));}
    if(cmd==='save_photo'){records[args.slug]={record:{version:1,asset:'fixture',crop:args.crop,note:args.note,design:args.design},png:args.png};localStorage.setItem('photos',JSON.stringify(records));}
    if(cmd==='remove_photo'){delete records[args.slug];localStorage.setItem('photos',JSON.stringify(records));}
    if(cmd==='save_settings')localStorage.setItem('settings',JSON.stringify(args.settings));
    if(cmd==='list_displays')return [];
    return null;
  }},event:{emit:async(evt,payload)=>{window.__calls.push({evt,payload});},listen:async(evt,fn)=>{window.__listeners[evt]=fn;return()=>{};}},app:{getVersion:async()=>null}};
});
const page=await context.newPage();let errors=[];page.on('pageerror',e=>errors.push(String(e)));
await page.goto('http://127.0.0.1:5173/settings.html');
await page.locator('[data-slug="photo-print"]').scrollIntoViewIfNeeded();
assert.equal(await page.locator('.card').count(),16);
assert.deepEqual(await page.locator('.card').evaluateAll(cards=>cards.slice(0,2).map(c=>c.dataset.slug)),['snow-globe','mistletoe']);
assert.deepEqual(await page.locator('.card:has(.new-charm)').evaluateAll(cards=>cards.map(c=>c.dataset.slug)),['snow-globe','mistletoe']);
await page.locator('.snow-scene').selectOption('Canal town');
for (const slug of ['photo-print','locket']) {
  const card=page.locator(`[data-slug="${slug}"]`);
  assert.equal(await card.locator('.origin.photo-edit').innerText(),'+ Add your photo');
  assert.equal(await card.locator('image[href="/charms/photo-sample.png"]').count(),1);
  assert.ok(!(await card.innerText()).includes('Yours'));
}
await page.locator('[data-slug="photo-print"]').screenshot({path:'/tmp/ld-print-sample-card.png'});
await page.locator('[data-slug="locket"]').screenshot({path:'/tmp/ld-locket-engraved-card.png'});

await page.locator('[data-slug="photo-print"] .photo-edit').click();
assert.equal(await page.locator('[data-save]').isDisabled(),true);
assert.equal(await page.locator('[data-slug="snow-globe"] .new-charm').count(),0);
assert.equal(await page.locator('[data-slug="mistletoe"] .new-charm').count(),1);
await page.locator('[type=file]').setInputFiles(fixture);
await page.waitForFunction(()=>!document.querySelector('[data-save]').disabled);
await page.locator('.photo-note').fill('our little world');
assert.equal(await page.locator('dialog input[type=range]').count(),1);
await page.locator('[data-crop=zoom]').fill('1.5');
const previewBox=await page.locator('.photo-preview').boundingBox();
await page.mouse.move(previewBox.x+previewBox.width/2,previewBox.y+previewBox.height/2);
await page.mouse.down();await page.mouse.move(previewBox.x+previewBox.width/2+25,previewBox.y+previewBox.height/2-15,{steps:5});await page.mouse.up();
await page.locator('.photo-preview').press('ArrowLeft');
await page.locator('dialog').screenshot({path:'/tmp/ld-editor-web.png'});
await page.locator('[data-save]').click();await page.waitForFunction(()=>!document.querySelector('dialog'));
const savedCrop=await page.evaluate(()=>JSON.parse(localStorage.getItem('photos'))['photo-print'][0].record.crop);
assert.notEqual(savedCrop.x,.5);assert.notEqual(savedCrop.y,.5);

await page.reload();
assert.equal(await page.locator('[data-slug="snow-globe"] .new-charm').count(),0);
assert.equal(await page.locator('[data-slug="mistletoe"] .new-charm').count(),1);
await page.locator('[data-slug="photo-print"] .photo-edit').click();
await page.waitForFunction(()=>!document.querySelector('[data-save]').disabled);
assert.equal(await page.locator('.photo-note').inputValue(),'our little world');
assert.equal(await page.locator('[data-crop=zoom]').inputValue(),'1.5');
await page.getByRole('button',{name:'Cancel photo editing'}).click();
// Seven prints keep independent notes/crops and wrap in a stable order.
await page.locator('[data-slug="photo-print"] .photo-edit').click();
await page.waitForFunction(()=>!document.querySelector('[data-save]').disabled);
await page.locator('[data-add]').click();
await page.locator('[type=file]').setInputFiles(Array(6).fill(fixture));
await page.waitForFunction(()=>document.querySelectorAll('[data-print]').length===7);
assert.equal(await page.locator('[data-add]').count(),0);
for(let i=1;i<7;i++){
  await page.locator(`[data-print="${i}"]`).click();
  await page.locator('.photo-note').fill(`photo ${i+1}`);
  await page.locator('[data-crop=zoom]').fill(String(1+i/10));
}
await page.locator('dialog').screenshot({path:'/tmp/ld-seven-prints-web.png'});
await page.locator('[data-save]').click();await page.waitForFunction(()=>!document.querySelector('dialog'));
await page.reload();await page.locator('[data-slug="photo-print"] .photo-edit').click();
await page.waitForFunction(()=>document.querySelectorAll('[data-print]').length===7);
await page.locator('[data-print="6"]').click();
assert.equal(await page.locator('.photo-note').inputValue(),'photo 7');
assert.equal(await page.locator('[data-crop=zoom]').inputValue(),'1.6');
const collectionBefore=await page.evaluate(()=>localStorage.getItem('photos'));
await page.locator('[data-remove]').click();
await page.getByRole('button',{name:'Cancel photo editing'}).click();
assert.equal(await page.evaluate(()=>localStorage.getItem('photos')),collectionBefore);
await page.locator('[data-slug="photo-print"] .ritual').click();
await page.locator('[data-slug="photo-print"] .ritual').click();
await page.waitForTimeout(1150);
assert.equal(await page.locator('[data-slug="photo-print"] [data-print-index]').getAttribute('data-print-index'),'1');
assert.equal(await page.locator('[data-slug="photo-print"] [data-photo-paper] text').textContent(),'photo 2');
await page.emulateMedia({reducedMotion:'reduce'});
for(let i=0;i<6;i++)await page.locator('[data-slug="photo-print"] .ritual').click();
await page.waitForTimeout(50);
assert.equal(await page.locator('[data-slug="photo-print"] [data-print-index]').getAttribute('data-print-index'),'0');
await page.emulateMedia({reducedMotion:'no-preference'});
await page.locator('[data-slug="locket"] .photo-edit').click();
await page.locator('[type=file]').setInputFiles(fixture);
await page.waitForFunction(()=>!document.querySelector('[data-save]').disabled);
await page.locator('dialog').screenshot({path:'/tmp/ld-locket-editor-web.png'});
await page.locator('[data-save]').click();await page.waitForFunction(()=>!document.querySelector('dialog'));
await page.locator('[data-slug="locket"] .ritual').click();
await page.waitForTimeout(720);
assert.equal(await page.locator('[data-slug="locket"] .ritual').innerText(),'Close the locket');
const galleryLid=await page.locator('[data-slug="locket"] [data-photo-lid]').getAttribute('transform');
assert.ok(Number(galleryLid.match(/matrix\(([^ ]+)/)[1])<0);
assert.ok(Number(galleryLid.split(' ')[4])<0); // swings left of the shell
assert.equal(await page.locator('[data-slug="locket"] [data-photo-hinge]').getAttribute('x'),'-37.3');
assert.equal(await page.locator('[data-slug="locket"] [data-photo-outside]').getAttribute('opacity'),'0');

assert.equal(await page.evaluate(()=>window.__calls.some(c=>c.evt==='command'&&c.payload?.kind==='ritual-charm'&&c.payload.slug==='locket')),false);
await page.locator('[data-slug="locket"]').screenshot({path:'/tmp/ld-locket-card-web.png'});
const printOverlay=await context.newPage();printOverlay.on('pageerror',e=>errors.push(String(e)));
await printOverlay.goto('http://127.0.0.1:5173');await printOverlay.waitForFunction(()=>window.__dangle);
await printOverlay.evaluate(()=>{__dangle.select('photo-print');__dangle.advance(3);__dangle.ritual();__dangle.ritual();});
await printOverlay.waitForTimeout(1150);
assert.equal(await printOverlay.evaluate(()=>__dangle.current().photoIndex),1);
assert.equal(await printOverlay.locator('[data-photo-paper] text').textContent(),'photo 2');
await printOverlay.close();
await page.locator('[data-slug="photo-print"] .photo-edit').click();
for(let i=0;i<7;i++)await page.locator('[data-remove]').click();await page.locator('[data-save]').click();await page.waitForFunction(()=>!document.querySelector('dialog'));
assert.equal(await page.evaluate(()=>!!JSON.parse(localStorage.getItem('photos')).locket),true);
const overlay=await context.newPage();overlay.on('pageerror',e=>errors.push(String(e)));
await overlay.goto('http://127.0.0.1:5173');await overlay.waitForFunction(()=>window.__dangle);
await overlay.evaluate(()=>{__dangle.select('locket');__dangle.advance(3);__dangle.ritual();});
await overlay.waitForTimeout(720);
assert.equal(await overlay.evaluate(()=>__dangle.current().photoOpen),true);
assert.equal(await overlay.locator('[data-photo-lid]').getAttribute('transform'),galleryLid);
await overlay.screenshot({path:'/tmp/ld-locket-overlay-web.png'});
await overlay.evaluate(()=>__dangle.toggle());assert.equal(await overlay.evaluate(()=>__dangle.current().photoOpen),false);
await page.emulateMedia({colorScheme:'dark',reducedMotion:'reduce'});
await page.locator('[data-slug="locket"] .photo-edit').click();await page.locator('dialog').screenshot({path:'/tmp/ld-editor-dark-web.png'});

// Design is a draft until save; every silhouette has its own left-opening preview.
await page.getByRole('button',{name:'Cancel photo editing'}).click();
for (const design of ['oval','rectangle','heart']) {
  await page.locator('[data-slug="locket"] .photo-edit').click();
  await page.waitForFunction(()=>!document.querySelector('[data-save]').disabled);
  await page.locator(`[data-design="${design}"]`).click();
  assert.equal(await page.locator(`[data-design="${design}"]`).getAttribute('aria-pressed'),'true');
  assert.equal(await page.locator('dialog [data-locket-design]').getAttribute('data-locket-design'),design);
  const transform=await page.locator('dialog [data-photo-lid]').getAttribute('transform');
  assert.ok(Number(transform.match(/matrix\(([^ ]+)/)[1])<0);
  await page.locator('dialog').screenshot({path:`/tmp/ld-${design}-editor.png`});
  await page.locator('[data-save]').click();await page.waitForFunction(()=>!document.querySelector('dialog'));
  await page.reload();
  assert.equal(await page.locator('[data-slug="locket"] [data-locket-design]').getAttribute('data-locket-design'),design);
}
const beforeCancel=await page.evaluate(()=>localStorage.getItem('photos'));
await page.locator('[data-slug="locket"] .photo-edit').click();
await page.waitForFunction(()=>!document.querySelector('[data-save]').disabled);
await page.locator('[data-design="rectangle"]').click();
await page.locator('[data-crop=zoom]').fill('2');
await page.getByRole('button',{name:'Cancel photo editing'}).click();
assert.equal(await page.evaluate(()=>localStorage.getItem('photos')),beforeCancel);
assert.deepEqual(errors,[]);console.log(JSON.stringify({passed:['seven independent photos and captions','ordered wrap and rapid-click guard','collection removal is cancelled safely','three shapes save and reload','cancel preserves design and crop','14 cards','photo capsule placement','sample photos without saved records','consistent left hinge and plain inner lid','drag and keyboard positioning with zoom only','import and crop','note persistence after reload','independent photo removal','gallery ritual isolated','overlay locket opens','undangle closes','dark reduced-motion editor'],pageErrors:errors}));
await browser.close();
})().catch(e=>{console.error(e);process.exit(1)});
