import test from 'node:test';
import assert from 'node:assert/strict';
import { steer, clearance } from '../src/steer.js';
import { nearby, keepOut, stuck, hop } from '../src/roam.js';
import { clearSolids, addPool, addRoom, animalSolids, activeSolids, route } from '../src/solids.js';
import { createPacer } from '../src/art/quality.js';

test('water is open to animals and doorways are not, the other way round from people', () => {
  clearSolids(); addPool(0, 0, 2); addRoom(10, 10, 6, 6, 2);
  assert.ok(activeSolids().some(o => clearance(o, 0, 0).gap < 0) && !animalSolids().some(o => clearance(o, 0, 0).gap < 0));
  assert.ok(!activeSolids().some(o => clearance(o, 10, 13).gap < 0) && animalSolids().some(o => clearance(o, 10, 13).gap < 0)); clearSolids();
});

test('animals of every size go round a building and never through it', () => {
  clearSolids(); addRoom(0, 0, 6, 4, 2); const list = animalSolids(); clearSolids();
  for (const body of [{ r: .12, half: .1, off: 0 }, { r: .35, half: 1, off: .1 }, { r: .9, half: .95, off: .3 }]) {
    const p = { x: -.7, z: 8 }, w = {}, to = { x: -.7, z: -8 }; let h = Math.PI, worst = 1, way = null;
    for (let i = 0; i < 3000 && Math.hypot(to.x - p.x, to.z - p.z) > .5; i++) {
      const near = nearby(list, p.x, p.z, body.r + body.half); while (way && way.length > 1 && Math.hypot(way[0].x - p.x, way[0].z - p.z) < .4) way.shift();
      const go = way ? way[0] : to, l = Math.hypot(go.x - p.x, go.z - p.z), v = steer(w, p.x, p.z, (go.x - p.x) / l, (go.z - p.z) / l, near);
      if (stuck(w, go, l, .03)) way = route(p, to, nearby(list, p.x, p.z, body.r, Infinity));
      p.x += v.x * .03; p.z += v.z * .03; h = Math.atan2(v.x, v.z); keepOut(p, h, body, near, .06);
      for (const o of list) worst = Math.min(worst, clearance(o, p.x, p.z).gap + .3);
    }
    assert.ok(worst > 0, 'middle stayed outside: ' + worst); assert.ok(Math.hypot(to.x - p.x, to.z - p.z) <= .5, 'got round');
  }
});

test('being stuck is noticed, walking is not, and fences are hopped only close by', () => {
  const w = {}, goal = {}; let d = 5; for (let i = 0; i < 90; i++) { d -= .02; assert.ok(!stuck(w, goal, d, 1 / 30)); }
  let n = 0; while (!stuck(w, goal, d, 1 / 30)) n++; assert.ok(n > 30 && n < 50);
  const fence = [{ x: 0, z: 0, r: .1, half: 3, h: 0 }]; assert.equal(hop(fence, 2, 0), 0); assert.ok(hop(fence, .05, 0) > .95);
});

// A screen refreshing every `hz`th of a second and a phone that needs `cost(i)` ms for a frame.
const play = (pacer, hz, cost, secs, from = 0) => {
  const R = 1000 / hz, gaps = []; let k = 0, prev = null, t = from;
  while (t < from + secs * 1000) { if (pacer.due(t, true)) { if (prev !== null) gaps.push(t - prev); prev = t; t += Math.max(1, Math.ceil(cost(k++) / R)) * R; } else t += R; }
  return gaps.slice(-200);
};
const uneven = g => { const m = g.slice().sort((a, b) => a - b)[g.length >> 1]; return g.filter(x => Math.abs(x - m) > 2).length / g.length; };
test('frames keep an even beat on slow phones and quick screens', () => {
  const wobbly = k => k % 3 ? 14 : 21;
  let soft = 3; const a = createPacer(() => soft-- > 0); assert.ok(uneven(play(a, 60, wobbly, 40)) < .02); assert.equal(a.every, 2); assert.ok(soft < 0, 'softened first');
  const b = createPacer(); play(b, 60, () => 9, 20); assert.equal(b.every, 1);
  const c = createPacer(), g = play(c, 120, k => k % 2 ? 7 : 12, 20); assert.equal(c.every, 2); assert.equal(uneven(g), 0);
  const d = createPacer(); assert.ok(uneven(play(d, 90, k => k % 2 ? 9 : 14, 40)) < .02); assert.equal(d.every, 2);
});
