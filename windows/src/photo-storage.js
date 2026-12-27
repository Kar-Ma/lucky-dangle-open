import { cropRect, noteFits } from '@shared/photo-charms.mjs';
export const pngBlob = (png) => new Blob([Uint8Array.from(atob(png), c=>c.charCodeAt(0))], {type:'image/png'});
export async function loadPhotos(invoke) {
  const stored = await invoke('load_photos') ?? {};
  const result = {};
  await Promise.all(Object.entries(stored).map(async ([slug, value]) => {
    const items=[];
    for(const item of (Array.isArray(value)?value:[value]).slice(0,slug==='photo-print'?7:1)) {
      try {
        const source=await createImageBitmap(pngBlob(item.png));
        items.push({...item.record,png:item.png,url:croppedUrl(source,item.record.crop)});source.close();
      } catch { /* Skip a damaged photo without hiding the rest of the collection. */ }
    }
    if(items.length)result[slug]={...items[0],items};
  }));
  return result;
}
export function croppedUrl(source, crop) {
  const r = cropRect(source.width, source.height, crop);
  const canvas = document.createElement('canvas'); canvas.width = canvas.height = 512;
  canvas.getContext('2d').drawImage(source, r.x,r.y,r.width,r.height,0,0,512,512);
  return canvas.toDataURL('image/png');
}
// Read dimensions before decoding to bound memory even for small compressed files.
export function imageDimensions(bytes) {
  const v = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  if (bytes.length >= 24 && bytes[0] === 137 && bytes[1] === 80 && bytes[2] === 78 && bytes[3] === 71) {
    // Animated PNG is deliberately outside this still-photo editor.
    for (let i=8; i+12<=bytes.length;) {
      const len=v.getUint32(i); const tag=String.fromCharCode(...bytes.subarray(i+4,i+8));
      if (tag === 'acTL') throw new Error('Choose a still photo rather than an animation.');
      if (len > bytes.length-i-12) throw new Error('This PNG is damaged.');
      i += len+12;
    }
    return [v.getUint32(16),v.getUint32(20)];
  }
  if (bytes[0] === 255 && bytes[1] === 216) {
    let i=2;
    while (i+4<=bytes.length) {
      if (bytes[i++] !== 255) break;
      while (bytes[i] === 255) i++;
      const marker=bytes[i++];
      if (marker === 0xda || marker === 0xd9) break;
      const len=v.getUint16(i);
      if (len<2 || i+len>bytes.length) break;
      if ([0xc0,0xc1,0xc2,0xc3,0xc5,0xc6,0xc7,0xc9,0xca,0xcb,0xcd,0xce,0xcf].includes(marker) && len>=7) return [v.getUint16(i+5),v.getUint16(i+3)];
      i+=len;
    }
  }
  throw new Error('Choose a JPEG or PNG photo. For HEIC, export a JPEG copy first.');
}
export async function preparePhoto(file) {
  if (!file.size || file.size > 32*1024*1024) throw new Error('Choose a photo smaller than 32 MB.');
  const bytes=new Uint8Array(await file.arrayBuffer());
  const [w,h]=imageDimensions(bytes);
  if (!w || !h || w*h>100000000) throw new Error('Choose a photo up to 100 megapixels.');
  const source=await createImageBitmap(file, {imageOrientation:'from-image'});
  const scale=Math.min(1,2048/Math.max(source.width,source.height));
  const canvas=document.createElement('canvas');
  canvas.width=Math.max(1,Math.round(source.width*scale)); canvas.height=Math.max(1,Math.round(source.height*scale));
  const ctx=canvas.getContext('2d', {colorSpace:'srgb'});
  ctx.fillStyle='#f7f2e6'; ctx.fillRect(0,0,canvas.width,canvas.height);
  ctx.drawImage(source,0,0,canvas.width,canvas.height); source.close();
  const png=canvas.toDataURL('image/png').split(',')[1];
  return {png,source:await createImageBitmap(canvas)};
}
export function validNote(note) {
  const ctx=document.createElement('canvas').getContext('2d'); ctx.font='10px Caveat';
  return noteFits(note, text=>ctx.measureText(text).width);
}
