import { PERSON_R, clearance, pushOut } from './steer.js';

// How animals get about without walking through things. steer.js thinks in people, so an animal looks at a copy of the
// scenery that is swollen by however much broader it is than a person.

// The body of an animal at its present size: radius, half length, and how far the middle sits in front of its origin.
export function bodyOf(foot, scale) {
  const k = foot ? scale / foot.size : 1; return foot ? { r: foot.r * k, half: foot.half * k, off: foot.off * k } : { r: PERSON_R, half: 0, off: 0 };
}
// The things within `reach` of an animal, as that animal has to see them.
export function nearby(list, x, z, r, reach = 4) {
  const out = []; for (const o of list) if (Math.hypot(o.x - x, o.z - z) < reach + o.half + o.r + r) out.push({ ...o, r: Math.max(.02, o.r + r - PERSON_R) });
  return out;
}
// Nudge an animal whose nose, middle or rump is inside something back out, by at most `most` metres.
const spot = { x: 0, z: 0 };
export function keepOut(p, h, body, near, most) {
  if (!near.length) return;
  const fx = Math.sin(h), fz = Math.cos(h);
  for (const s of body.half > .1 ? [body.off + body.half, body.off - body.half, body.off] : [body.off]) {
    spot.x = p.x + fx * s; spot.z = p.z + fz * s; const x = spot.x, z = spot.z;
    pushOut(spot, near, most); p.x += spot.x - x; p.z += spot.z - z;
  }
}
// Notices when somebody is getting no closer to where they want to be. True once that has lasted `wait` seconds.
export function stuck(w, target, d, dt, wait = 1.4) {
  if (w.goal !== target) { w.goal = target; w.best = Infinity; w.lost = 0; }
  if (d < w.best - .15) { w.best = d; w.lost = 0; } else w.lost += dt;
  if (w.lost < wait) return false; w.best = d; w.lost = 0; return true;
}
// How high to jump at (x,z) to clear the fences in `list`.
export function hop(list, x, z) {
  let up = 0; for (const o of list) { const d = Math.max(0, clearance(o, x, z).gap + PERSON_R); if (d < .9) up = Math.max(up, 1 - (d / .9) ** 2); } return up;
}

// ---- short flights ----
export const FLIGHT = { near: 2.2, far: 6.5, high: 1.5, speed: 2.4 };
// Somewhere near `home` a bird can fly to in a straight line, with room for its wings all the way; null if there is none.
// `away` is something to get away from, `taken` are bodies it must not come down on.
export function planFlight(from, home, list, { wing = 1.3, away = null, taken = [], ok = () => true, rng = Math.random, tries = 14 } = {}) {
  const near = nearby(list, from.x, from.z, wing, FLIGHT.far + 1), open = (l, x, z) => l.every(o => clearance(o, x, z).gap >= 0);
  const crowd = taken.map(o => ({ ...o, r: o.r + .5 })); let best = null, score = -Infinity;
  for (let i = 0; i < tries; i++) {
    const a = rng() * Math.PI * 2, d = FLIGHT.near + rng() * (FLIGHT.far - FLIGHT.near), x = from.x + Math.cos(a) * d, z = from.z + Math.sin(a) * d;
    if (!ok(x, z) || !open(near, x, z) || !open(crowd, x, z)) continue;
    let free = true; for (let s = .4; s < d && free; s += .3) free = open(near, from.x + Math.cos(a) * s, from.z + Math.sin(a) * s);
    if (!free) continue;
    const v = (away ? Math.hypot(x - away.x, z - away.z) : 0) - Math.max(0, Math.hypot(x - home.x, z - home.z) - 4) + rng() * 2;
    if (v > score) { score = v; best = { x0: from.x, z0: from.z, x, z, len: d, t: 0, time: d / FLIGHT.speed + .8 }; }
  }
  return best;
}
// Where the bird is `dt` later: off gently, a smooth arc, down gently. True once it has landed.
export function fly(f, p, dt) {
  f.t = Math.min(f.time, f.t + dt); const k = f.t / f.time, e = k * k * (3 - 2 * k);
  p.x = f.x0 + (f.x - f.x0) * e; p.z = f.z0 + (f.z - f.z0) * e; p.y = Math.sin(Math.PI * k) ** 1.3 * FLIGHT.high * Math.min(1, .5 + f.len / 8);
  return f.t >= f.time;
}
