import '../../../Sources/LuckyDangle/Resources/globe-water.js';
export const scenes = { Cabin: 'snow-globe', 'Bottlebrush pine': 'snow-pine', 'Canal town': 'snow-town' };
export function sceneSrc(name) { return '/charms/' + (Object.hasOwn(scenes, name) ? scenes[name] : scenes.Cabin) + '.png'; }
export class Snowfall {
  mount(host) {
    this.layer = host.querySelector('[data-snow-layer]');
    this.grains = this.layer.firstElementChild;
    this.star = this.layer.lastElementChild;
    this.water = new globalThis.GlobeWater();
    this.previous = null;
    this.reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
    this.start = -Infinity;
    this.paint();
  }

  paint() {
    let d = '';
    for (const f of this.water.flakes) {
      const x = (f.x-f.size).toFixed(2), y = f.y.toFixed(2), r = f.size.toFixed(2);
      d += 'M'+x+' '+y+'a'+r+' '+r+' 0 1 0 '+(2*f.size).toFixed(2)+' 0a'+r+' '+r+' 0 1 0 -'+(2*f.size).toFixed(2)+' 0';
    }
    this.grains.setAttribute('d', d);
  }

  blizzard(now, reduced = false) {
    this.start = now;
    this.reduced = reduced;
    if (!reduced) { this.water.ritual(); return; }
    const star = this.star;
    star.setAttribute('transform','translate(32 46)');
    star.style.display = '';
    setTimeout(() => { if (this.start === now) star.style.display = 'none'; }, 600);
  }

  draw(now, end, angle) {
    const dt = this.previous === null ? 1/60 : now-this.previous;
    this.previous = now;
    if (this.reduced) return;
    if (this.water.update(dt,end.x,end.y,angle)) this.paint();
    const u = (now-this.start-3.5)/2.4;
    if (u>0 && u<1) {
      this.star.style.display = '';
      this.star.setAttribute('transform','translate('+(32+7*Math.sin(5*u))+' '+(28+37*u)+')');
    } else if (this.star.style.display !== 'none') this.star.style.display = 'none';
  }
}
export const snowLayer = '<g data-snow-layer="" transform="translate(-32 -5)" pointer-events="none"><path fill="white" opacity=".93"/><path d="M0 -3.4 L.85 -.85 3.4 0 .85 .85 0 3.4 -.85 .85 -3.4 0 -.85 -.85Z" fill="#ffdc85" style="display:none"/></g>';
