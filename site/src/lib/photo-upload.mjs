// The website's "try your own photo": everything happens in this tab. The
// file is decoded here, cropped on a canvas, and handed to the renderer as a
// PNG data URL. Nothing is uploaded, stored, or sent to analytics.
import { cropRect } from './photo-charms.mjs';

const MAX_BYTES = 32 * 1024 * 1024;
const LONG_EDGE = 2048;
export const CROP_SIDE = 512;

/// Decode a chosen file into an ImageBitmap, upright (EXIF orientation
/// applied) and no larger than 2048 px on its long edge. Throws an Error
/// whose message is fit to show the visitor.
export async function loadPhoto(file) {
  if (!file || !file.size) throw new Error('That file looks empty. Try another photo.');
  if (file.size > MAX_BYTES) throw new Error('Choose a photo smaller than 32 MB.');
  let source;
  try {
    source = await createImageBitmap(file, { imageOrientation: 'from-image' });
  } catch {
    throw new Error('This browser can’t open that photo. Try a JPEG or PNG.');
  }
  const scale = Math.min(1, LONG_EDGE / Math.max(source.width, source.height));
  if (scale === 1) return source;
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(source.width * scale));
  canvas.height = Math.max(1, Math.round(source.height * scale));
  canvas.getContext('2d').drawImage(source, 0, 0, canvas.width, canvas.height);
  source.close();
  return createImageBitmap(canvas);
}

/// Fetch a same-origin sample image into an ImageBitmap.
export async function loadSample(src) {
  const res = await fetch(src);
  return createImageBitmap(await res.blob());
}

/// The square the charms show, as a PNG data URL (the only image URL the
/// photo renderer accepts). crop = { x, y, zoom }, centre in 0..1.
export function cropToPng(source, crop) {
  const r = cropRect(source.width, source.height, crop);
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = CROP_SIDE;
  const ctx = canvas.getContext('2d');
  // Transparent pixels would read as holes in the paper; back them in ivory.
  ctx.fillStyle = '#f7f2e6';
  ctx.fillRect(0, 0, CROP_SIDE, CROP_SIDE);
  ctx.drawImage(source, r.x, r.y, r.width, r.height, 0, 0, CROP_SIDE, CROP_SIDE);
  return canvas.toDataURL('image/png');
}
