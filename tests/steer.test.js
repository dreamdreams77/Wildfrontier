import test from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { createCrowd, PATH, SCENERY } from '../src/npcs.js';
import { clearance, bumps, PERSON_R } from '../src/steer.js';
import { footprint } from '../src/art/footprint.js';
import { makeCreature } from '../src/art/creature.js';

const at = (kind, x, z, h) => { const b = footprint(makeCreature(kind, { sex: 'female' })); return { ...b, x, z, h }; };

test('the visitor loop keeps clear of water, trunks and the deck', () => {
  for (const [x, z] of PATH) for (const o of SCENERY) assert.ok(clearance(o, x, z).gap > 0, `${x},${z} is inside ${o.x},${o.z}`);
});

test('footprints follow the size and length of each animal', () => {
  const e = at('africanElephant', 0, 0, 0), t = at('bengalTiger', 0, 0, 0), r = at('rabbit', 0, 0, 0);
  for (const b of [e, t, r]) assert.ok([b.r, b.half, b.off].every(Number.isFinite));
  assert.ok(e.r > t.r && t.r > r.r); assert.ok(t.half > t.r * .5, 'a tiger is longer than it is wide');
});

test('visitors walk round animals standing on their route, and keep making progress', () => {
  const crowd = createCrowd(new THREE.Scene()); crowd.setCount(13);
  const bodies = [at('bengalTiger', 21.6, 3.3, .8), at('africanElephant', 22.4, 9, 1.57), at('giraffe', 19, 5.2, 0), at('africanLion', 27, 11, 2), at('plainsZebra', 21.5, -4.9, 1.2)];
  const seen = crowd.people.map(() => new Set()); let worst = 1;
  for (let i = 0; i < 30 * 150; i++) {
    crowd.update(1 / 30, bodies);
    crowd.people.forEach((p, n) => {
      seen[n].add(p.target); const q = p.f.position;
      for (const o of [...bodies, ...SCENERY]) worst = Math.min(worst, clearance(o, q.x, q.z).gap);
    });
  }
  assert.ok(worst > -.08, 'deepest overlap ' + worst.toFixed(3));
  assert.ok(seen.every(s => s.size === PATH.length), 'laps ' + seen.map(s => s.size));
});

test('visitors step aside when an animal walks into them, and animals wait rather than barge', () => {
  const crowd = createCrowd(new THREE.Scene()); crowd.setCount(1);
  const p = crowd.people[0], tiger = at('bengalTiger', p.f.position.x + 3, p.f.position.z, -Math.PI / 2); p.wait = 99;
  let worst = 1;
  for (let i = 0; i < 300; i++) { tiger.x -= .5 / 30; crowd.update(1 / 30, [tiger]); worst = Math.min(worst, clearance(tiger, p.f.position.x, p.f.position.z).gap); }
  assert.ok(worst > -.08, 'overlap ' + worst);
  const b = { x: 0, z: 0, h: 0, half: .5, r: .3 }, nose = b.half + b.r + PERSON_R;
  assert.ok(bumps(b, 0, .05, [{ x: 0, z: nose + .1 }]), 'waits for a person in front');
  assert.ok(!bumps(b, 0, -.05, [{ x: 0, z: nose + .02 }]), 'may back away');
  assert.ok(bumps({ ...b, half: 1 }, 0, 0, [{ x: .9, z: .9 }], .5), 'will not swing its head into someone');
  assert.ok(!bumps(b, 0, .05, [{ x: 3, z: 0 }]), 'ignores people off to the side');
});
