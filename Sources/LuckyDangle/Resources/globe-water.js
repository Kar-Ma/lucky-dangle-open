// Coordinates are charm points, with y increasing downward. The same model runs
// in JavaScriptCore on Mac and in the Windows/web rendering loop.
globalThis.GlobeWater = class GlobeWater {
  constructor() {
    let seed = 7119;
    const random = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296;
    this.flakes = Array.from({length: 420}, () => {
      const x = 11 + 42 * random(), size = .34 + .68 * random() ** 1.6;
      const layer = 3.5 * random();
      return { x, y: this.floor(x) - layer, layer, size, vx: 0, vy: 0,
        sink: 3.2 + size * size * 8, phase: 6.28 * random(),
        threshold: 1.8 + random() ** 1.4 * 52, airborne: false };
    });
    this.points = new Float32Array(this.flakes.length * 3);
    this.clock = this.spin = this.energy = this.surge = 0;
    this.ritualTime = Infinity;
    this.pose = null;
    this.savePoints();
  }

  floor(x) { return 46 + 23 * Math.sqrt(Math.max(0, 1 - ((x - 32) / 29) ** 2)); }

  savePoints() {
    let i = 0;
    for (const f of this.flakes) {
      this.points[i++] = f.x; this.points[i++] = f.y; this.points[i++] = f.size;
    }
  }

  ritual() { this.ritualTime = 0; }
  // Differentiate the actual hanging object's motion. A reversal imparts
  // fresh momentum to the same grains already suspended in the liquid.
  update(dt, x, y, angle) {
    if (!(dt > 0)) return false;
    const old = this.pose;
    if (!old || dt > .22) {
      this.pose = {x, y, angle, vx: 0, vy: 0};
      return false;
    }
    dt = Math.max(1/240, dt);
    const dx = x-old.x, dy = y-old.y, da = angle-old.angle;
    const mix = 1 - Math.exp(-dt * 15);
    const vx = old.vx + mix * (dx/dt - old.vx);
    const vy = old.vy + mix * (dy/dt - old.vy);
    const ax = Math.max(-100, Math.min(100, vx-old.vx));
    const ay = Math.max(-100, Math.min(100, vy-old.vy));
    this.pose = {x, y, angle, vx, vy};
    const localX = ax*Math.cos(angle) + ay*Math.sin(angle);
    const impulse = Math.max(0, Math.hypot(ax, ay) - 43*dt);
    this.energy = Math.min(94, this.energy + impulse*.18 + Math.abs(da)*4);
    this.spin = Math.max(-80, Math.min(80, this.spin + localX*.24 + da*20));
    this.surge = Math.max(-74, Math.min(74, this.surge - localX*.38));
    if (!this.active && this.energy < .55 && this.ritualTime > 6) return false;
    const steps = Math.ceil(dt * 100);
    for(let i=0;i<steps;i++) this.step(dt/steps,angle);
    this.savePoints();
    return true;
  }

  step(dt, angle) {
    this.clock += dt; this.ritualTime += dt;
    const ritual = this.ritualTime < 3.2 ? Math.sin(Math.PI*this.ritualTime/3.2) : 0;
    this.spin *= Math.exp(-1.18*dt); this.surge *= Math.exp(-1.9*dt);
    this.energy *= Math.exp(-1.32*dt);
    const stir = this.energy + 98*ritual, spin = this.spin + 75*ritual;
    let moving = false;
    for (const f of this.flakes) {
      const nx=(f.x-32)/29, ny=(f.y-45)/27;
      const shear=stir*(.72+.28*Math.sin(f.phase+nx*3+this.clock*2));
      if(!f.airborne) {
        if(shear < f.threshold) continue;
        f.airborne=true;
        f.vy=-Math.min(105,8+shear*(.55+.27*Math.cos(f.phase)));
        f.vx=this.surge-spin*ny*.55;
      }
      const curl = Math.sin(this.clock*2.4+f.phase+ny*3);
      const flowX=this.surge-spin*ny + stir*.29*curl;
      const flowY=spin*nx*.95 - stir*.53 + stir*.26*Math.cos(nx*4+f.phase+this.clock);
      const follow=1-Math.exp(-dt*(2.4+f.size));
      f.vx+=(flowX+Math.sin(angle)*f.sink-f.vx)*follow;
      f.vy+=(flowY+Math.cos(angle)*f.sink-f.vy)*follow;
      f.x+=f.vx*dt; f.y+=f.vy*dt;
      // Slide along the inner wall, shedding only outward velocity.
      const rx=(f.x-32)/29, ry=(f.y-45)/27, radius=Math.hypot(rx,ry);
      if(radius>1) {
        f.x=32+29*rx/radius; f.y=45+27*ry/radius;
        const normal=Math.hypot(rx/29,ry/27), a=rx/29/normal,b=ry/27/normal;
        const outward=Math.max(0,f.vx*a+f.vy*b);
        f.vx-=outward*a; f.vy-=outward*b;
      }
      const bed=this.floor(f.x)-f.layer;
      if(f.y>=bed && f.vy>=0 && shear<f.threshold) {
        f.y=bed; f.vx=f.vy=0; f.airborne=false;
      } else moving=true;
    }
    this.active=moving || stir>.55;
  }
};
