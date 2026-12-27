import { photoCharmSvg, PhotoRitual, animatePhoto, locketDesigns, locketGeometry, normalizeDesign } from '@shared/photo-charms.mjs';
import { preparePhoto, croppedUrl, validNote, pngBlob } from './photo-storage.js';

export async function editPhoto(slug, existing, invoke, onSaved, onRemoved) {
  const opener=document.activeElement;
  const dialog=document.createElement('dialog'); dialog.className='photo-editor';
  dialog.innerHTML=`<form method="dialog">
    <header><h2>${slug==='locket'?'Someone to keep close':'A moment to hang on to'}</h2><p>Your photo stays on this computer</p></header>
    ${slug==='photo-print'?'<section class="print-collection"><div class="print-heading"><strong>Your photos</strong><span data-count></span></div><div class="print-strip"></div><p>Hang the next photo to cycle through them in this order.</p></section>':''}
    ${slug==='locket'?`<fieldset class="locket-designs"><legend>Locket design</legend><div>${locketDesigns.map(design=>`<button type="button" data-design="${design}" aria-pressed="false"><img src="${locketGeometry(design).lid}" alt=""><span>${design[0].toUpperCase()+design.slice(1)}</span></button>`).join('')}</div></fieldset>`:''}
    <section class="photo-stage">
      <svg class="photo-preview" viewBox="${slug==='locket'?'-145':'-115'} -12 230 140" role="img" tabindex="0" aria-label="Photo position. Drag or use arrow keys to adjust." aria-describedby="photo-position-hint"></svg>
      <p id="photo-position-hint" class="photo-hint">Make it yours with a favourite photo</p>
      <div class="photo-tools"><button type="button" data-choose>Choose photo…</button><button type="button" data-reset>Reset</button></div>
    </section>
    <input type="file" accept="image/jpeg,image/png" hidden>
    <label class="photo-zoom">Zoom <input data-crop="zoom" type="range" min="1" max="6" step=".01"><output data-zoom-value>1.0×</output></label>
    ${slug==='photo-print'?'<label class="photo-caption"><span>A little note <small>Optional</small></span><input class="photo-note" placeholder="A few words to remember" type="text" autocomplete="off" aria-describedby="photo-error"></label>':''}
    <p id="photo-error" role="status"></p>
    <footer><button type="button" data-remove ${existing?'':'hidden'}>Remove photo</button><div><button type="button" value="cancel" aria-label="Cancel photo editing">Cancel</button><button type="button" data-save>Hang this photo</button></div></footer>
  </form>`;
  document.body.appendChild(dialog); dialog.showModal();
  const view=dialog.querySelector('svg'),error=dialog.querySelector('[role=status]'),save=dialog.querySelector('[data-save]');
  let items=[],selected=0,adding=false;
  let design=normalizeDesign(existing?.design);
  let crop={x:.5,y:.5,zoom:1,...existing?.crop},note=existing?.note??'',source=null,png=existing?.png,busy=false,closed=false;
  const state=new PhotoRitual(); if(slug==='locket') state.perform(slug,0,true);
  const controls=[...dialog.querySelectorAll('[data-crop]')];
  function redraw() {
    controls.forEach(c=>{c.value=crop[c.dataset.crop];c.disabled=!source||busy;});
    save.disabled=busy||!validNote(note)||(slug==='photo-print'?(!items.length&&!existing)||items.some((item,i)=>i!==selected&&!validNote(item.note)):!source);
    dialog.querySelector('[data-reset]').disabled=!source||busy;
    dialog.querySelector('[data-zoom-value]').textContent=`${crop.zoom.toFixed(1)}×`;
    dialog.querySelector('[data-choose]').textContent=source?'Change photo…':'Choose photo…';
    dialog.querySelector('.photo-hint').textContent=source?'Drag your photo to find the right spot':'Make it yours with a favourite photo';
    view.classList.toggle('has-photo',!!source);
    view.tabIndex=source?0:-1;
    dialog.querySelectorAll('[data-design]').forEach(button=>button.setAttribute('aria-pressed',String(button.dataset.design===design)));
    if(slug==='locket') {
      const geo=locketGeometry(design),left=geo.pivot+(geo.body[0]+geo.body[2]-geo.pivot)*Math.cos(145*Math.PI/180);
      view.setAttribute('viewBox',`${(left+geo.body[0]+geo.body[2])/2-115} -12 230 140`);
    }
    renderStrip();
    view.innerHTML=photoCharmSvg(slug,{url:source?croppedUrl(source,crop):null,note,design});
    animatePhoto(view,slug,state,1);
  }
  function lock(on) { busy=on; dialog.querySelectorAll('button').forEach(b=>b.disabled=on);redraw(); }
  dialog.querySelector('form').onsubmit=e=>e.preventDefault();
  dialog.querySelector('[value=cancel]').onclick=()=>dialog.close();
  const noteField=dialog.querySelector('.photo-note');
  if(noteField) noteField.value=note;
  lock(true);
  dialog.addEventListener('close',()=>{closed=true;new Set([source,...items.map(item=>item.source)]).forEach(bitmap=>bitmap?.close());dialog.remove();opener?.focus();},{once:true});
  dialog.addEventListener('cancel',e=>{if(busy)e.preventDefault();});
  await document.fonts.load('10px Caveat');
  if(existing) {try{
    if(slug==='photo-print') {
      for(const item of existing.items??[existing])items.push({...item,source:await createImageBitmap(pngBlob(item.png)),crop:{...item.crop}});
      loadItem(0);
    } else source=await createImageBitmap(pngBlob(png));
  }catch{error.textContent='Choose a new photo to replace this damaged copy.';}}
  if(closed){source?.close();return;}
  if(noteField){noteField.value=note;noteField.addEventListener('input',()=>{note=noteField.value;error.textContent=validNote(note)?'':'A shorter note will fit the paper better. Try a few words.';redraw();});}
  controls.forEach(c=>c.addEventListener('input',()=>{crop[c.dataset.crop]=Number(c.value);redraw();}));
  dialog.querySelector('[data-reset]').onclick=()=>{crop={x:.5,y:.5,zoom:1};redraw();};
  dialog.querySelectorAll('[data-design]').forEach(button=>button.addEventListener('click',()=>{design=button.dataset.design;redraw();}));
  function stash() { if(items[selected])Object.assign(items[selected],{source,png,crop:{...crop},note}); }
  function loadItem(index) {
    selected=index;const item=items[index];source=item?.source??null;png=item?.png;
    crop={x:.5,y:.5,zoom:1,...item?.crop};note=item?.note??'';if(noteField)noteField.value=note;
  }
  function renderStrip() {
    if(slug!=='photo-print')return;
    dialog.querySelector('[data-count]').textContent=`${items.length} of 7`;
    dialog.querySelector('[data-remove]').hidden=!items.length;
    save.textContent='Save photos';
    const strip=dialog.querySelector('.print-strip');
    strip.innerHTML=items.map((item,i)=>`<button type="button" data-print="${i}" aria-label="Photo ${i+1}" aria-pressed="${i===selected}"><img src="${croppedUrl(item.source,i===selected?crop:item.crop)}" alt=""><span>${i+1}</span></button>`).join('')+(items.length<7?'<button type="button" data-add aria-label="Add photos, up to seven"><span>+</span>Add</button>':'');
    strip.querySelectorAll('[data-print]').forEach(button=>{button.disabled=busy;button.onclick=()=>{stash();loadItem(Number(button.dataset.print));error.textContent='';redraw();};});
    const add=strip.querySelector('[data-add]');if(add){add.disabled=busy;add.onclick=()=>{adding=true;input.multiple=true;input.click();};}
  }
  const input=dialog.querySelector('[type=file]');
  dialog.querySelector('[data-choose]').onclick=()=>{adding=slug==='photo-print'&&!items.length;input.multiple=adding;input.click();};
  input.onchange=async()=>{
    const files=[...input.files];if(!files.length)return;
    adding=slug==='photo-print'&&(adding||!items.length);
    if(adding&&files.length>7-items.length){error.textContent=`You can add ${7-items.length} more photos.`;input.value='';return;}
    stash();error.textContent='Preparing photos…';lock(true);const prepared=[];
    try {
      for(const file of files)prepared.push(await preparePhoto(file));
      if(adding){const start=items.length;items.push(...prepared.map(item=>({...item,crop:{x:.5,y:.5,zoom:1},note:''})));loadItem(start);}
      else {source?.close();({source,png}=prepared[0]);crop={x:.5,y:.5,zoom:1};stash();}
      error.textContent='';
    } catch(e){prepared.forEach(item=>item.source.close());error.textContent=e.message;}
    finally{input.value='';lock(false);}
  };
  let drag=null;
  const point=e=>new DOMPoint(e.clientX,e.clientY).matrixTransform(view.getScreenCTM().inverse());
  view.onpointerdown=e=>{
    if(!source||busy||e.button!==0)return;
    e.preventDefault();view.focus();drag={point:point(e),crop:{...crop}};
    view.setPointerCapture(e.pointerId);view.classList.add('dragging');
  };
  view.onpointermove=e=>{
    if(!drag)return;
    const p=point(e),side=Math.min(source.width,source.height)/drag.crop.zoom,span=slug==='locket'?Math.max(...locketGeometry(design).aperture.slice(2)):68;
    crop.x=Math.min(1,Math.max(0,drag.crop.x-(p.x-drag.point.x)/span*side/source.width));
    crop.y=Math.min(1,Math.max(0,drag.crop.y-(p.y-drag.point.y)/span*side/source.height));redraw();
  };
  view.onpointerup=view.onpointercancel=view.onlostpointercapture=()=>{drag=null;view.classList.remove('dragging');};
  view.onkeydown=e=>{
    if(!source||busy||!['ArrowLeft','ArrowRight','ArrowUp','ArrowDown'].includes(e.key))return;
    e.preventDefault();const step=e.shiftKey ? .04 : .015;
    if(e.key==='ArrowLeft')crop.x+=step;if(e.key==='ArrowRight')crop.x-=step;
    if(e.key==='ArrowUp')crop.y+=step;if(e.key==='ArrowDown')crop.y-=step;
    crop.x=Math.min(1,Math.max(0,crop.x));crop.y=Math.min(1,Math.max(0,crop.y));redraw();
  };
  save.onclick=async()=>{
    if(save.disabled)return;lock(true);error.textContent='';
    try{
      if(slug==='photo-print'){
        stash();
        if(items.length){await invoke('save_prints',{photos:items.map(({png,crop,note})=>({png,crop,note}))});await onSaved();}
        else{await invoke('remove_photo',{slug});await onRemoved();}
      }else{await invoke('save_photo',{slug,png,crop,note,design});await onSaved();}
      dialog.close();
    }
    catch(e){error.textContent=`Could not save. ${String(e)}`;lock(false);}
  };
  dialog.querySelector('[data-remove]').onclick=async()=>{
    if(slug==='photo-print'){const [removed]=items.splice(selected,1);removed?.source.close();loadItem(Math.max(0,Math.min(selected,items.length-1)));redraw();return;}
    lock(true);try{await invoke('remove_photo',{slug});await onRemoved();dialog.close();}
    catch(e){error.textContent=`Could not remove. ${String(e)}`;lock(false);}
  };
  lock(false);
}
