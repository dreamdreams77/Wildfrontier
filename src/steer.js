// Getting around things on foot. Everything solid is a capsule lying on the ground: a centre (x,z), a heading h,
// the half length of its spine and a radius r. Long animals are long capsules; trunks and lanterns have no spine.
export const PERSON_R = .3;
const LOOK = 1.2;   // how far off a walker starts to curve away

// Vector from the nearest point of the capsule's spine to (x,z), and the free gap left for a person standing there.
export function clearance(o, x, z) {
  const fx = Math.sin(o.h), fz = Math.cos(o.h);
  const t = Math.max(-o.half, Math.min(o.half, (x - o.x) * fx + (z - o.z) * fz));
  const dx = x - o.x - fx * t, dz = z - o.z - fz * t, d = Math.hypot(dx, dz);
  return { nx: d > 1e-4 ? dx / d : fz, nz: d > 1e-4 ? dz / d : -fx, gap: d - o.r - PERSON_R };
}

// Bend a desired direction (ux,uz) so it slides round whatever is close ahead. `walker.side` remembers which way
// round it chose, so a walker never dithers in front of an animal.
export function steer(walker, x, z, ux, uz, obstacles) {
  let vx = ux, vz = uz, near = null, nearGap = LOOK;
  for (const o of obstacles) {
    if (Math.hypot(o.x - x, o.z - z) > o.half + o.r + PERSON_R + LOOK) continue;
    const c = clearance(o, x, z), into = -(ux * c.nx + uz * c.nz);
    if (into <= 0 || c.gap >= LOOK) continue;
    const k = 1 - Math.max(0, c.gap) / LOOK;
    vx += c.nx * into * k; vz += c.nz * into * k;
    if (c.gap < nearGap) { nearGap = c.gap; near = { o, c, k: k * into }; }
  }
  if (!near) { walker.side = 0; return { x: ux, z: uz }; }
  if (!walker.side) {
    // go round whichever end of it is closer to the way we were heading anyway
    const turn = -near.c.nz * ux + near.c.nx * uz;
    const past = -near.c.nz * (x - near.o.x) + near.c.nx * (z - near.o.z);
    walker.side = Math.abs(turn) > .05 ? Math.sign(turn) : past < 0 ? -1 : 1;
  }
  vx += -near.c.nz * walker.side * near.k; vz += near.c.nx * walker.side * near.k;
  const l = Math.hypot(vx, vz) || 1;
  return { x: vx / l, z: vz / l };
}

// Move a point out of anything it overlaps, by at most `most` metres. Later entries win, so list animals last.
export function pushOut(p, obstacles, most = Infinity) {
  const x0 = p.x, z0 = p.z;
  for (let pass = 0; pass < 4; pass++) {
    let clear = true;
    for (const o of obstacles) {
      if (Math.hypot(o.x - p.x, o.z - p.z) > o.half + o.r + PERSON_R) continue;
      const c = clearance(o, p.x, p.z); if (c.gap >= -1e-3) continue;
      p.x -= c.nx * c.gap; p.z -= c.nz * c.gap; clear = false;
    }
    if (clear) break;
  }
  const d = Math.hypot(p.x - x0, p.z - z0);
  if (d > most) { p.x = x0 + (p.x - x0) * most / d; p.z = z0 + (p.z - z0) * most / d; }
  return p;
}

// Which way to slip along an animal: off to the side when at its nose or tail, otherwise towards the nearer end.
function slipSide(o, c, q) {
  const ax = Math.sin(o.h), az = Math.cos(o.h), along = c.nx * ax + c.nz * az, turn = c.nx * az - c.nz * ax;
  return (Math.abs(along) > .5 ? -along * turn : ((q.x - o.x) * ax + (q.z - o.z) * az) * turn) < 0 ? -1 : 1;
}

// Someone still pressed closer than `gap` to an animal slides sideways along it; `walker.slip` keeps the side steady.
export function slipOut(walker, q, bodies, step, gap = -.02) {
  let tight = null;
  for (const o of bodies) { const c = clearance(o, q.x, q.z); if (c.gap < gap) { gap = c.gap; tight = { o, c }; } }
  if (!tight) { walker.slip = 0; return false; }
  walker.slip = walker.slip || slipSide(tight.o, tight.c, q);
  q.x -= tight.c.nz * walker.slip * step; q.z += tight.c.nx * walker.slip * step;
  return true;
}

// Would an animal's body bump somebody by stepping to (x,z) or turning to h? Moving away from them is always allowed.
export function bumps(body, x, z, people, h = body.h) {
  const next = { ...body, x, z, h };
  return people.some(q => Math.hypot(q.x - x, q.z - z) < body.half + body.r + PERSON_R + .3
    && clearance(next, q.x, q.z).gap < .1 && clearance(next, q.x, q.z).gap < clearance(body, q.x, q.z).gap - 1e-5);
}
