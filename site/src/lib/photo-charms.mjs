// Bounded, first-party photo surfaces. Origin is the rope's attachment point.
export const isPhotoCharm = (slug) => slug === 'photo-print' || slug === 'locket';
export const escapeXml = (s = '') => String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&apos;'}[c]));
const clamp = (n, min, max, fallback) => Math.min(max, Math.max(min, Number.isFinite(n) ? n : fallback));
export function cropRect(width, height, crop = {}) {
  const side = Math.min(width, height) / clamp(crop.zoom, 1, 6, 1);
  return { x: clamp(clamp(crop.x, 0, 1, .5) * width - side / 2, 0, width - side, 0),
    y: clamp(clamp(crop.y, 0, 1, .5) * height - side / 2, 0, height - side, 0), width: side, height: side };
}
export function noteFits(note, measure = () => 0) {
  return [...new Intl.Segmenter().segment(note)].length <= 24 && !/[\r\n\u2028\u2029]/u.test(note) && measure(note) <= 70;
}
export class PhotoRitual {
  constructor() { this.close(); }
  close() { this.opened = false; this.from = 0; this.started = 0; this.duration = 0; this.flutter = -Infinity; this.swap = -Infinity; this.printIndex ??= 0; }
  angle(t) {
    const u = this.duration ? clamp((t - this.started) / this.duration, 0, 1, 1) : 1;
    return this.from + ((this.opened ? 145 : 0) - this.from) * u * u * (3 - 2 * u);
  }
  printPose(t) {
    const u=(t-this.swap)/1.05;
    if(u<0||u>=1)return {index:this.printIndex,x:0,y:0,angle:0,scale:1,opacity:1,lift:0};
    const outgoing=u<.5,raw=clamp(outgoing?(u-.1)/.34:(.9-u)/.38,0,1,0),amount=raw*raw*(3-2*raw),sign=outgoing?-1:1;
    return {index:outgoing?this.previousPrint:this.printIndex,x:sign*29*amount,y:-12*amount,angle:sign*.16*amount*180/Math.PI,scale:1-.15*amount,opacity:1-amount,lift:Math.min(1,u/.1,(1-u)/.1)};
  }
  perform(slug, t, reduced = false, count = 1) {
    if (slug === 'photo-print') {
      if(t-this.swap<1.05)return;
      this.previousPrint=this.printIndex;this.printIndex=(this.printIndex+1)%Math.max(1,count);
      this.swap=reduced?-Infinity:t;return;
    }
    this.from = this.angle(t);
    this.opened = !this.opened; this.started = t;
    this.duration = reduced ? 0 : (this.opened ? .65 : .45) * Math.abs((this.opened ? 145 : 0) - this.from) / 145;
  }
}
export const heartPath = (x, y, w, h) => {
  const p = (a,b) => `${x+a*w} ${y+b*h}`;
  return `M${p(.5,.14)} C${p(.23,-.16)} ${p(0,.02)} ${p(0,.35)} C${p(0,.64)} ${p(.30,.88)} ${p(.5,1)} C${p(.70,.88)} ${p(1,.64)} ${p(1,.35)} C${p(1,.02)} ${p(.77,-.16)} ${p(.5,.14)}Z`;
};
export const locketDesigns = ['heart', 'oval', 'rectangle'];
export const normalizeDesign = value => locketDesigns.includes(value) ? value : 'heart';
export function locketGeometry(value) {
  const design = normalizeDesign(value);
  const body = design === 'oval' ? [-25,12.5,50,67.5] : design === 'rectangle' ? [-25.5,15,51,64.5] : [-38,12,74,67];
  const aperture = design === 'heart' ? [-33,17,64,56] : [body[0]+4,body[1]+4,body[2]-8,body[3]-8];
  const pivot = design === 'heart' ? -35.5 : body[0]+.5;
  const hingeY = design === 'heart' ? 31.5 : body[1]+body[3]/2-6;
  return {design,body,aperture,pivot,hingeY,lid:design==='heart'?'/charms/locket.png':`/charms/locket-${design}-lid.png`,shell:design==='heart'?'/charms/locket-shell.png':`/charms/locket-${design}-shell.png`};
}
export function locketPath(design, x,y,w,h) {
  if(design==='heart')return heartPath(x,y,w,h);
  if(design==='oval')return `M${x+w/2} ${y}a${w/2} ${h/2} 0 1 1 0 ${h}a${w/2} ${h/2} 0 1 1 0 ${-h}Z`;
  const c=w*.18;
  return `M${x+c} ${y}H${x+w-c}L${x+w} ${y+c}V${y+h-c}L${x+w-c} ${y+h}H${x+c}L${x} ${y+h-c}V${y+c}Z`;
}
const insetRect=(r,n)=>[r[0]+n,r[1]+n,r[2]-n*2,r[3]-n*2];
let sequence = 0;
export function photoCharmSvg(slug, photo = null, index = 0) {
  if(slug==='photo-print'&&photo?.items?.length)photo=photo.items[index%photo.items.length];
  const id = `photo-${++sequence}`;
  const geo=locketGeometry(photo?.design),hingePivot=geo.pivot;
  const heart = locketPath(geo.design,...geo.aperture), body = locketPath(geo.design,...geo.body);
  const mask = slug === 'locket' ? `<path d="${heart}"/>` : '<rect x="-34" y="20" width="68" height="68"/>';
  // Only normalized, app-owned PNG data can be interpolated as an image URL.
  const src = /^data:image\/png;base64,[A-Za-z0-9+/=]+$/.test(photo?.url ?? '') ? photo.url : null;
  const picSide = slug === 'locket' ? Math.max(geo.aperture[2],geo.aperture[3]) : 68;
  const picX = slug === 'locket' ? geo.aperture[0]+geo.aperture[2]/2-picSide/2 : -34;
  const picY = slug === 'locket' ? geo.aperture[1]+geo.aperture[3]/2-picSide/2 : 20;
  const pic = `<image href="${src ?? '/charms/photo-sample.png'}" x="${picX}" y="${picY}" width="${picSide}" height="${picSide}" preserveAspectRatio="xMidYMid slice"/>`;
  const metal = `<image href="${geo.shell}" x="-48" y="-9" width="96" height="96"/>`;
  const outer = `<image data-photo-outside href="${geo.lid}" x="-48" y="-9" width="96" height="96"/>`;
  const inset = slug === 'locket' ? `<path d="${heart}" transform="translate(.3 .6)" fill="none" stroke="#000" stroke-opacity=".2" stroke-width="1.5"/>` : '';
  const glint = slug === 'locket' ? `<path d="${heart}" fill="none" stroke="#fff" stroke-opacity=".24" stroke-width=".45"/>` : '';
  const photoLayer = `<g clip-path="url(#${id}-photo)">${pic}${inset}<rect x="-35" y="10" width="70" height="78" fill="url(#${id}-${slug === 'locket' ? 'sheen' : 'print-sheen'})"/>${glint}</g>`;
  const defs = `<defs><clipPath id="${id}-photo">${mask}</clipPath><clipPath id="${id}-lid"><path d="${body}"/></clipPath><linearGradient id="${id}-sheen" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#fff" stop-opacity=".16"/><stop offset=".4" stop-color="#fff" stop-opacity=".035"/><stop offset=".43" stop-color="#fff" stop-opacity="0"/><stop offset=".85" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".035"/></linearGradient><linearGradient id="${id}-print-sheen" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#fff" stop-opacity=".04"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient><linearGradient id="${id}-hinge"><stop stop-color="#915c1f"/><stop offset=".5" stop-color="#fad47d"/><stop offset="1" stop-color="#ad732b"/></linearGradient><linearGradient id="${id}-paper" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#fffbee"/><stop offset="1" stop-color="#ede6d4"/></linearGradient></defs>`;
  if (slug === 'photo-print') return `<g data-print-index="${index}">${defs}<g data-photo-paper><rect x="-39.5" y="13" width="80" height="98" rx=".8" fill="#ada186"/><rect x="-40" y="12" width="80" height="98" rx=".8" fill="url(#${id}-paper)"/><path d="M-39 12.5H39" stroke="#fff" stroke-opacity=".8" stroke-width=".7"/><rect x="-9" y="17.5" width="18" height="2" rx="1" fill="#000" fill-opacity=".14"/>${photoLayer}<text x="0" y="101" text-anchor="middle" font-family="Caveat, cursive" font-size="10" fill="#302e29">${escapeXml(photo?.note)}</text></g><image data-photo-clip href="/charms/photo-clip.png" x="-15" y="-8" width="30" height="30"/><path d="M0 0 C-4 3 -4 -4 2 -2" fill="none" stroke="#7d613b" stroke-width=".9"/></g>`;
  return `${defs}<g data-locket-design="${geo.design}">${metal}${photoLayer}<path d="${heart}" fill="none" stroke="#523312" stroke-width="1.7"/><path d="${locketPath(geo.design,...insetRect(geo.aperture,-1.3))}" fill="none" stroke="#ebba59" stroke-width="1"/><g data-photo-lid clip-path="url(#${id}-lid)">${outer}<g data-photo-inside opacity="0">${metal}<path d="${body}" fill="#5e3b14" fill-opacity=".3"/><path d="${locketPath(geo.design,...insetRect(geo.body,4))}" fill="none" stroke="#f7cf73" stroke-width=".8"/></g></g><rect data-photo-hinge x="${hingePivot-1.8}" y="${geo.hingeY}" width="2.4" height="12" rx=".7" fill="url(#${id}-hinge)"/><path d="M${hingePivot-1.65} ${geo.hingeY+4}h2.1 M${hingePivot-1.65} ${geo.hingeY+8}h2.1" stroke="#633d14" stroke-opacity=".7" stroke-width=".45"/></g>`;
}
export function animatePhoto(root, slug, state, t, photo = null) {
  if (slug === 'locket') {
    const geo=locketGeometry(root.querySelector('[data-locket-design]')?.getAttribute('data-locket-design'));
    const angle = state.angle(t), c = Math.cos(angle * Math.PI / 180), pivot = geo.pivot;
    root.querySelector('[data-photo-lid]')?.setAttribute('transform', `matrix(${c} 0 0 1 ${pivot * (1-c)} 0)`);
    root.querySelector('[data-photo-outside]')?.setAttribute('opacity', angle > 90 ? '0' : '1');
    root.querySelector('[data-photo-inside]')?.setAttribute('opacity', angle > 90 ? '1' : '0');
    root.querySelector('[data-photo-hinge]')?.setAttribute('x', pivot-1.8);
  } else {
    const pose=state.printPose(t),frame=root.querySelector('[data-print-index]');
    if(photo?.items?.length&&frame&&Number(frame.dataset.printIndex)!==pose.index){frame.outerHTML=photoCharmSvg(slug,photo,pose.index);}
    const paper=root.querySelector('[data-photo-paper]');
    paper?.setAttribute('transform',`translate(${pose.x} ${pose.y}) translate(0 55) rotate(${pose.angle}) scale(${pose.scale}) translate(0 -55)`);
    paper?.setAttribute('opacity',pose.opacity);
    root.querySelector('[data-photo-clip]')?.setAttribute('transform',`translate(0 -1) scale(1 ${1-pose.lift*.1}) translate(0 1)`);
  }
}
// Pose-aware path hit testing; callers inverse-rotate around the rope end first.
export function photoHit(slug, x, y, state, t, contains, design = 'heart') {
  if (slug === 'photo-print') return (x >= -43 && x <= 43 && y >= 8 && y <= 113) || (Math.abs(x) <= 7 && y >= -9 && y <= 20);
  const geo=locketGeometry(design);
  if (contains(locketPath(geo.design,...insetRect(geo.body,-4)), x,y) || (Math.abs(x) <= 8 && y >= -5 && y <= 17)) return true;
  const c = Math.cos(state.angle(t)*Math.PI/180), pivot = geo.pivot;
  if (Math.abs(c) < .04) return Math.abs(x-pivot) < 5 && y >= geo.hingeY-3 && y <= geo.hingeY+15;
  return contains(locketPath(geo.design,...insetRect(geo.body,-3)), pivot+(x-pivot)/c, y);
}
