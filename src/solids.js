import { CREEK, BRIDGES } from './art/kenney-layout.js';
import { clearance } from './steer.js';

// Everything the ranger cannot walk through: trunks, boulders, walls, fences and water. The world art registers things
// as it places them, so what you see is what stops you. Shapes are the capsules from steer.js; the creek is a strip
// with openings where a bridge crosses it.
export const BOUNDS = { x0: -25, x1: 43, z0: -20, z1: 22 };

const solids = [], doors = [];
const add = (list, x, z, r, half = 0, h = 0, on = null, kind = '') => { list.push({ x, z, r, half, h, on, kind }); };
const inReach = (x, z, r) => x > BOUNDS.x0 - r - 1 && x < BOUNDS.x1 + r + 1 && z > BOUNDS.z0 - r - 1 && z < BOUNDS.z1 + r + 1;

export function clearSolids() { solids.length = doors.length = 0; }
// `on` is optional: a function that says whether the thing is there yet
export function addSolid(x, z, r, on) { if (inReach(x, z, r)) add(solids, x, z, r, 0, 0, on); }
export function addWall(x1, z1, x2, z2, r = .14, on, kind) {
  const len = Math.hypot(x2 - x1, z2 - z1);
  add(solids, (x1 + x2) / 2, (z1 + z2) / 2, r, len / 2, Math.atan2(x2 - x1, z2 - z1), on, kind);
}
// Water people stay out of; animals drink, wade and swim there.
export function addPool(x, z, r, on, half = 0) { addWall(x - half, z, x + half, z, r, on, 'pool'); }
// Four walls round (cx,cz); `door` leaves an opening of that width in the middle of the front (+z) side.
export function addRoom(cx, cz, w, d, door = 0, r = .16, kind) {
  const [x0, x1, z0, z1] = [cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2];
  addWall(x0, z0, x1, z0, r, null, kind); addWall(x0, z0, x0, z1, r, null, kind); addWall(x1, z0, x1, z1, r, null, kind);
  if (door) {
    add(doors, cx, z1, r, door / 2, Math.PI / 2); addWall(x0, z1, cx - door / 2, z1, r, null, kind); addWall(cx + door / 2, z1, x1, z1, r, null, kind);
  } else addWall(x0, z1, x1, z1, r, null, kind);
}

// What the player has built, by type: how much of it is in the way ([radius] or [radius, half length]).
const BUILT = { shadeTree: [.3], pond: [1.75], shelter: [1.1], rocks: [1.2], bamboo: [.5], feeder: [.45], platform: [1.45, .5] };
export function builtSolid(type, x, z, rot = 0) {
  const b = BUILT[type]; return b ? { x, z, r: b[0], half: b[1] || 0, h: Math.PI / 2 + rot } : null;
}
export const activeSolids = (extra = []) => solids.filter(s => !s.on || s.on()).concat(extra);
// What stops an animal: the same, but water is open to them and doorways are not.
export const animalSolids = (extra = []) => [...activeSolids(extra).filter(s => s.kind !== 'pool'), ...doors];

// ---- creek ----
const SHORE = 2.2;          // how near the middle of the creek someone can stand: ankles in the shallows
const DECK = .5;            // half the width of a bridge that can be walked
const SPAN = 4.6;           // half the length of a bridge
const cos = Math.cos(CREEK.angle), sin = Math.sin(CREEK.angle);
const bridgeV = BRIDGES.map(b => b.z / cos);
const toCreek = (x, z) => ({ u: (x - CREEK.cx) * cos - z * sin, v: (x - CREEK.cx) * sin + z * cos });
const fromCreek = (u, v) => ({ x: CREEK.cx + u * cos + v * sin, z: -u * sin + v * cos });

// The bridge (0, 1 or none = -1) under a point.
export function bridgeAt(x, z) {
  const { u, v } = toCreek(x, z); return Math.abs(u) > SPAN ? -1 : bridgeV.findIndex(b => Math.abs(v - b) <= DECK + .02);
}
export const inCreek = (x, z) => { const { u, v } = toCreek(x, z); return Math.abs(v) < CREEK.half && Math.abs(u) < SHORE - 1e-3 && bridgeAt(x, z) < 0; };
// Put someone who stepped into the water back on the nearest bank, or back on the bridge they stepped off.
export function leaveCreek(p, was = p) {
  if (!inCreek(p.x, p.z)) return false;
  const c = toCreek(p.x, p.z), from = bridgeAt(was.x, was.z), o = toCreek(was.x, was.z);
  let q;
  if (from >= 0 && Math.abs(o.u) < SHORE) q = fromCreek(c.u, bridgeV[from] + Math.sign(c.v - bridgeV[from]) * DECK);
  else {
    // stay on the side they came from; if they are heading for a bridge, let the bank lead them to it
    const side = Math.sign(Math.abs(o.u) >= SHORE - .05 ? o.u : c.u) || 1;
    const near = bridgeV.find(b => Math.abs(c.v - b) < 2.6 && Math.abs(c.v - b) > DECK);
    const pull = was === p || near === undefined ? 0 : Math.sign(near - c.v) * Math.min(Math.abs(near - c.v), Math.abs(o.u - c.u) + .01);
    q = fromCreek(side * SHORE, c.v + pull);
  }
  p.x = q.x; p.z = q.z; return true;
}
// How high the planks lift someone crossing at (x,z).
export function deckHeight(x, z) {
  if (bridgeAt(x, z) < 0) return 0;
  return .3 * Math.min(1, Math.max(0, (SPAN - Math.abs(toCreek(x, z).u)) / .7));
}

// ---- finding the way ----
const free = (list, x, z) => x >= BOUNDS.x0 && x <= BOUNDS.x1 && z >= BOUNDS.z0 && z <= BOUNDS.z1 && !inCreek(x, z)
  && !list.some(o => Math.abs(o.x - x) < o.half + o.r + 1 && Math.abs(o.z - z) < o.half + o.r + 1 && clearance(o, x, z).gap < 0);
const CELL = .4, NX = Math.floor((BOUNDS.x1 - BOUNDS.x0) / CELL) + 1, NZ = Math.floor((BOUNDS.z1 - BOUNDS.z0) / CELL) + 1;
const STEPS = [[1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1], [1, 1, 1.41], [1, -1, 1.41], [-1, 1, 1.41], [-1, -1, 1.41]];

// Walk outward from `from` over open ground. Returns the distance to every cell reached.
export function flood(from, list = activeSolids()) {
  const dist = new Float32Array(NX * NZ).fill(Infinity), open = new Int8Array(NX * NZ);
  const at = i => ({ x: BOUNDS.x0 + (i % NX) * CELL, z: BOUNDS.z0 + Math.floor(i / NX) * CELL });
  const ok = i => { if (!open[i]) { const p = at(i); open[i] = free(list, p.x, p.z) ? 1 : -1; } return open[i] > 0; };
  // start from the nearest open cell: people stand right up against things
  let start = -1, best = Infinity; const ci = Math.round((from.x - BOUNDS.x0) / CELL), cj = Math.round((from.z - BOUNDS.z0) / CELL);
  for (let j = cj - 4; j <= cj + 4; j++) for (let i = ci - 4; i <= ci + 4; i++) {
    if (i < 0 || j < 0 || i >= NX || j >= NZ || !ok(j * NX + i)) continue;
    const p = at(j * NX + i), d = Math.hypot(p.x - from.x, p.z - from.z); if (d < best) { best = d; start = j * NX + i; }
  }
  let ring = []; if (start >= 0) { dist[start] = 0; ring.push(start); }
  while (ring.length) {
    const next = [];
    for (const i of ring) {
      const x = i % NX, z = (i - x) / NX;
      for (const [dx, dz, w] of STEPS) {
        const a = x + dx, b = z + dz; if (a < 0 || b < 0 || a >= NX || b >= NZ) continue;
        const j = b * NX + a; if (dist[i] + w * CELL >= dist[j] - 1e-6 || !ok(j)) continue;
        if (dx && dz && !(ok(z * NX + a) && ok(b * NX + x))) continue;   // no squeezing diagonally past corners
        dist[j] = dist[i] + w * CELL; next.push(j);
      }
    }
    ring = next;
  }
  return { dist, at, nearest(x, z) { let d = Infinity; for (let i = 0; i < dist.length; i++) if (dist[i] < Infinity) { const p = at(i); d = Math.min(d, Math.hypot(p.x - x, p.z - z)); } return d; } };
}
// Head straight for a goal, looking only at the ground that matters (A*). Gives the cells walked, whether they end within
// `reach` of the goal, and otherwise lead to the closest place there is.
function search(from, to, reach, list) {
  const g = new Map(), back = new Map(), open = new Map(), heap = [];
  const at = i => ({ x: BOUNDS.x0 + (i % NX) * CELL, z: BOUNDS.z0 + Math.floor(i / NX) * CELL });
  const left = i => { const p = at(i); return Math.hypot(p.x - to.x, p.z - to.z); };
  const ok = i => { let o = open.get(i); if (o === undefined) { const p = at(i); open.set(i, o = free(list, p.x, p.z)); } return o; };
  const push = (f, i) => { let n = heap.push([f, i]) - 1; while (n) { const u = (n - 1) >> 1; if (heap[u][0] <= heap[n][0]) break; [heap[u], heap[n]] = [heap[n], heap[u]]; n = u; } };
  const pop = () => {
    const top = heap[0], last = heap.pop(); if (heap.length) {
      heap[0] = last; let n = 0;
      for (;;) { let c = n * 2 + 1; if (c >= heap.length) break; if (c + 1 < heap.length && heap[c + 1][0] < heap[c][0]) c++; if (heap[n][0] <= heap[c][0]) break; [heap[n], heap[c]] = [heap[c], heap[n]]; n = c; }
    } return top;
  };
  // start from the nearest open cell: people stand right up against things
  let start = -1, best = Infinity; const ci = Math.round((from.x - BOUNDS.x0) / CELL), cj = Math.round((from.z - BOUNDS.z0) / CELL);
  for (let j = Math.max(0, cj - 4); j <= Math.min(NZ - 1, cj + 4); j++) for (let i = Math.max(0, ci - 4); i <= Math.min(NX - 1, ci + 4); i++) {
    const k = j * NX + i; if (!ok(k)) continue; const p = at(k), d = Math.hypot(p.x - from.x, p.z - from.z); if (d < best) { best = d; start = k; }
  }
  if (start < 0) return { cells: [], there: false };
  g.set(start, 0); push(left(start), start); let close = start, closeD = left(start); const done = new Set();
  while (heap.length) {
    const [, i] = pop(); if (done.has(i)) continue; done.add(i);
    const l = left(i); if (l < closeD) { closeD = l; close = i; } if (l <= reach) break;
    const x = i % NX, z = (i - x) / NX;
    for (const [dx, dz, w] of STEPS) {
      const a = x + dx, b = z + dz; if (a < 0 || b < 0 || a >= NX || b >= NZ) continue;
      const j = b * NX + a, d = g.get(i) + w * CELL; if (done.has(j) || d >= (g.get(j) ?? Infinity) || !ok(j)) continue;
      if (dx && dz && !(ok(z * NX + a) && ok(b * NX + x))) continue;   // no squeezing diagonally past corners
      g.set(j, d); back.set(j, i); push(d + left(j), j);
    }
  }
  const cells = []; for (let i = close; i !== undefined; i = back.get(i)) cells.unshift(at(i));
  return { cells, there: closeD <= reach };
}
// Can one walk straight from a to b?
function clearLine(list, a, b) {
  const n = Math.ceil(Math.hypot(b.x - a.x, b.z - a.z) / .2);
  for (let k = 1; k < n; k++) if (!free(list, a.x + (b.x - a.x) * k / n, a.z + (b.z - a.z) * k / n)) return false;
  return true;
}
// Keep only the points where the way really turns.
function straighten(list, all) {
  const out = []; let i = 0; while (i < all.length - 1) { let j = all.length - 1; while (j > i + 1 && !clearLine(list, all[i], all[j])) j--; out.push(all[j]); i = j; } return out;
}
// Waypoints from one place to within `reach` of another, or null when there is no way.
export function findPath(from, to, reach = .8, list = activeSolids()) {
  const s = search(from, to, reach, list); return s.there ? straighten(list, s.cells) : null;
}
// Waypoints for somebody with a job to do: right to the spot if one can stand there, otherwise as near as one can get.
export function route(from, to, list = activeSolids()) {
  const end = { x: to.x, z: to.z }, open = free(list, to.x, to.z);
  if (open && clearLine(list, from, end)) return [end];
  const s = search(from, to, CELL * .71, list); if (!s.cells.length) return [end];
  return straighten(list, [{ x: from.x, z: from.z }, ...s.cells, ...(open && s.there ? [end] : [])]);
}

// The open spot nearest to (x,z) that can be walked to from the ranger station, outdoors: where fast travel sets people down.
export function landing(x, z, list = activeSolids()) {
  const f = flood({ x: -5, z: 11 }, [...list, ...doors]); let best = Infinity, at = { x: -5, z: 11 };
  for (let i = 0; i < f.dist.length; i++) if (f.dist[i] < Infinity) { const p = f.at(i), d = Math.hypot(p.x - x, p.z - z); if (d < best) { best = d; at = p; } }
  return best < .5 && !inCreek(x, z) && free([...list, ...doors], x, z) ? { x, z } : at;
}
