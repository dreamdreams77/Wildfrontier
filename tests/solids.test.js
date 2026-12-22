import test from 'node:test';
import assert from 'node:assert/strict';
import { clearSolids, addSolid, addRoom, activeSolids, inCreek, leaveCreek, bridgeAt, findPath, landing, deckHeight, builtSolid } from '../src/solids.js';
import { creekX, BRIDGES } from '../src/art/kenney-layout.js';
import { clearance } from '../src/steer.js';

test('the creek is solid and both bridges can be crossed', () => {
  assert.ok(inCreek(creekX(0), 0)); assert.ok(inCreek(creekX(12), 12)); assert.ok(!inCreek(-5, 11)); assert.ok(!inCreek(20, 0));
  for (const b of BRIDGES) { assert.ok(bridgeAt(creekX(b.z), b.z) >= 0); assert.ok(!inCreek(creekX(b.z), b.z)); assert.ok(deckHeight(creekX(b.z), b.z) > .2); }
  assert.equal(deckHeight(-5, 11), 0);
});

test('walking at the water keeps you on your own bank, and leads you to a bridge that is close', () => {
  const walk = (x, z, vx, vz, n = 200) => { const p = { x, z }; for (let i = 0; i < n; i++) { const was = { ...p }; p.x += vx * 4.2 / 30; p.z += vz * 4.2 / 30; leaveCreek(p, was); assert.ok(!inCreek(p.x, p.z)); } return p; };
  assert.ok(walk(0, 12, 1, 0, 90).x < creekX(12), 'far from a bridge the bank stops you');
  assert.ok(walk(0, 1.5, 1, 0).x > creekX(3.2) + 2, 'near a bridge you are led across from the west');
  assert.ok(walk(14, 4.6, -1, 0).x < creekX(3.2) - 2, 'and from the east');
});

test('paths go over a bridge and round obstacles; no path into a sealed room', () => {
  clearSolids(); addSolid(-2, 8, 1); addRoom(-12, 7, 6, 5);
  const way = findPath({ x: -5, z: 11 }, { x: 15, z: 12 }); assert.ok(way && way.length > 1);
  let p = { x: -5, z: 11 };
  for (const q of way) { for (let t = 0; t <= 1; t += .02) { const x = p.x + (q.x - p.x) * t, z = p.z + (q.z - p.z) * t; assert.ok(!inCreek(x, z)); for (const o of activeSolids()) assert.ok(clearance(o, x, z).gap > -.12); } p = q; }
  assert.equal(findPath({ x: -5, z: 11 }, { x: -12, z: 7 }), null);
  const l = landing(-12, 7); assert.ok(Math.abs(l.x + 12) > 3 || Math.abs(l.z - 7) > 2.5, 'fast travel lands outside the fence');
  assert.deepEqual(landing(10, -16), { x: 10, z: -16 });
  clearSolids(); assert.ok(builtSolid('pond', 1, 2).r > 1); assert.equal(builtSolid('flowers', 1, 2), null);
});
