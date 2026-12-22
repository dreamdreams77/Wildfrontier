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
