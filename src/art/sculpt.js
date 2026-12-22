import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { loft, blobGeo, paintColor, V } from './meshkit.js';
import { smooth } from './noise.js';

// Shared sculpting helpers for animals: vertex painting, cupped ears, glossy eyes and one-piece heads.
export const rgb = h => { const c = new THREE.Color(h); return [c.r, c.g, c.b]; };   // vertex colours are linear
export const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
export const shade = (c, k) => c.map(x => x * k);
const clamp01 = t => Math.max(0, Math.min(1, t));

export function transform(g, { pos = V(0, 0, 0), quat = new THREE.Quaternion(), scale = V(1, 1, 1) } = {}) {
  g.applyMatrix4(new THREE.Matrix4().compose(pos, quat, scale)); return g;
}
// Merge pieces into one indexed geometry without uvs.
export function join(parts) { return mergeGeometries(parts.map(g => { g.deleteAttribute('uv'); return g; }), false); }

// fn(position, normal, colour) -> colour, for every vertex.
export function paint(g, fn) {
  const p = g.attributes.position, n = g.attributes.normal, c = g.attributes.color, a = V(0, 0, 0), b = V(0, 0, 0);
  for (let i = 0; i < p.count; i++) { a.fromBufferAttribute(p, i); b.fromBufferAttribute(n, i); const r = fn(a, b, [c.getX(i), c.getY(i), c.getZ(i)]); c.setXYZ(i, r[0], r[1], r[2]); }
  return g;
}

// Glossy animal eye, like a painted clay bead: white ball, a thin ring of the species' eye colour round a big dark pupil,
// one glint and an upper lid in the coat colour. Looks along +z.
export function animalEye(r, iris, lid, open = .55) {
  const parts = [];
  const rim = new THREE.SphereGeometry(r * 1.16, 11, 7); paintColor(rim, shade(lid, .35)); rim.scale(1, 1, .7); rim.translate(0, 0, -r * .3); parts.push(rim);
  const ball = new THREE.SphereGeometry(r, 16, 14); ball.rotateX(Math.PI / 2); paintColor(ball, iris);
  paint(ball, p => { const d = Math.hypot(p.x, p.y) / r; return p.z > 0 && d < .44 ? [.008, .006, .006] : p.z > 0 && d < .58 ? iris : [.9, .87, .8]; }); parts.push(ball);
  for (const [x, y, s] of [[.2, .26, .17]]) { const h = new THREE.SphereGeometry(r * s, 6, 4); paintColor(h, [1.6, 1.6, 1.5]); h.scale(1, 1, .5); h.translate(r * x, r * y, r * .86); parts.push(h); }
  const cap = new THREE.SphereGeometry(r * 1.13, 12, 4, 0, Math.PI * 2, 0, Math.PI * .5); paintColor(cap, lid); cap.rotateX(-open); parts.push(cap);
  return join(parts);
}

// Cupped leaf-shaped ear: grows along +y, the hollow faces +z. `shape` is the width profile from base to tip.
export function earGeo(len, width, { outer, inner, tip = null, cup = .5, thick = .12, shape = [.5, .95, .82, .16], radial = 10, rings = 7 } = {}) {
  const st = shape.map((w, i) => { const u = i / (shape.length - 1); return { p: [0, u * len, -len * .04 * Math.sin(u * Math.PI)], rx: width * w, ry: width * thick * (1.5 - u * .8) }; });
  const g = loft(st, { radial, rings, cap0: 1, cap1: 2, upRef: V(0, 0, 1) });
  const p = g.attributes.position;
  for (let i = 0; i < p.count; i++) { const u = clamp01(p.getY(i) / len), w = Math.max(-1, Math.min(1, p.getX(i) / width)); p.setZ(i, p.getZ(i) - cup * width * (1 - w * w) * Math.sin(Math.PI * Math.min(1, u * 1.1 + .06))); }
  g.computeVertexNormals();
  return paint(g, (q, n) => {
    const u = q.y / len, w = Math.abs(q.x) / width;
    let c = tip ? mix(outer, tip, smooth(.66, .8, u)) : outer;
    if (n.z > .15 && w < .74 - .3 * u && u > .02) c = mix(inner, c, smooth(.55 - .25 * u, .74 - .3 * u, w));
    return c;
  });
}

// Head profiles, in units of head length: [z, y, half width, half height] from the back of the skull to the nose.
export const HEAD_SHAPES = {
  deer: { st: [[-.3, -.02, .17, .18], [-.14, .05, .27, .26], [.06, .05, .28, .26], [.24, -.01, .21, .19], [.42, -.06, .175, .155], [.57, -.09, .16, .14]], eye: [.11, .92, .115], ear: [-.12, .82], brow: 1 },
  canid: { st: [[-.3, 0, .2, .2], [-.12, .04, .31, .28], [.05, .04, .315, .265], [.2, -.015, .2, .17], [.38, -.065, .135, .12], [.56, -.085, .1, .088]], eye: [.15, .82, .1], ear: [-.1, .56], cheek: .5, brow: 1 },
  cat: { st: [[-.32, 0, .25, .25], [-.12, .05, .38, .345], [.08, .04, .385, .33], [.24, -.045, .265, .215], [.36, -.085, .2, .155], [.44, -.095, .13, .11]], eye: [.18, .7, .1], ear: [-.08, .68], pads: true, brow: 1 },
  lagomorph: { st: [[-.34, -.02, .22, .24], [-.14, .05, .33, .345], [.08, .03, .32, .325], [.26, -.03, .235, .235], [.42, -.075, .15, .15]], eye: [.09, .98, .112], ear: [-.16, .32], pads: true },
  rodent: { st: [[-.32, 0, .24, .24], [-.12, .04, .33, .31], [.08, .02, .31, .285], [.26, -.04, .23, .2], [.44, -.075, .165, .14]], eye: [.1, .92, .108], ear: [-.12, .72], pads: true },
  pointy: { st: [[-.3, 0, .21, .21], [-.12, .03, .29, .265], [.06, .01, .27, .235], [.24, -.045, .175, .155], [.44, -.08, .115, .105], [.58, -.09, .085, .078]], eye: [.13, .88, .092], ear: [-.1, .72], cheek: .35 },
  horse: { st: [[-.24, 0, .13, .17], [-.1, .05, .18, .215], [.08, .02, .19, .21], [.28, -.03, .155, .165], [.46, -.075, .165, .15], [.61, -.1, .185, .155]], eye: [.1, .6, .1], ear: [-.13, .5], nostrils: true },
  giraffe: { st: [[-.26, 0, .13, .15], [-.1, .05, .2, .2], [.08, .035, .2, .19], [.26, -.03, .155, .15], [.46, -.095, .205, .175], [.62, -.125, .225, .18]], eye: [.08, .62, .115], ear: [-.12, .95], nostrils: true },
  elephant: { st: [[-.34, .04, .3, .36], [-.1, .12, .41, .47], [.12, .04, .38, .43], [.3, -.1, .28, .33], [.42, -.2, .19, .21]], eye: [.22, .88, .085], ear: [-.12, .95] },
  rhino: { st: [[-.3, .06, .24, .27], [-.08, .04, .275, .29], [.16, -.04, .215, .22], [.38, -.11, .17, .18], [.58, -.15, .165, .15]], eye: [.14, .85, .07], ear: [-.2, .62], nostrils: true }
};
const at = (st, z, k) => { for (let i = 0; i < st.length - 1; i++) if (z <= st[i + 1][0]) { const t = clamp01((z - st[i][0]) / (st[i + 1][0] - st[i][0])); return st[i][k] + (st[i + 1][k] - st[i][k]) * t; } return st[st.length - 1][k]; };
// Point and outward direction on the head surface at depth z and angle `a` from the crown (radians), for side s.
export function onHead(shape, z, a, s = 1, sink = 1) {
  const y = at(shape.st, z, 1), rx = at(shape.st, z, 2), ry = at(shape.st, z, 3);
  const dz = .03, slope = (at(shape.st, z - dz, 2) - at(shape.st, z + dz, 2)) / (2 * dz);
  return { p: V(s * Math.sin(a) * rx * sink, y + Math.cos(a) * ry * sink, z), n: V(s * Math.sin(a) / rx, Math.cos(a) / ry, 0).normalize().add(V(0, 0, Math.max(.12, Math.min(.9, slope)))).normalize() };
}

// Nearest vertex of a finished mesh to a point: puts eyes on the real surface, not on the idealised profile.
export function snapTo(g, p) {
  const a = g.attributes.position, n = g.attributes.normal, q = V(0, 0, 0); let bi = 0, bd = 1e9;
  for (let i = 0; i < a.count; i++) { const d = q.fromBufferAttribute(a, i).distanceToSquared(p); if (d < bd) { bd = d; bi = i; } }
  return { p: V(0, 0, 0).fromBufferAttribute(a, bi), n: V(0, 0, 0).fromBufferAttribute(n, bi) };
}

// Colour of a head vertex. q is in head units (+z nose, +y crown).
export function facePainter(face, { coat, belly, dark, muzzle, nose, shape }) {
  const eyeZ = shape.eye[0], tip = shape.st[shape.st.length - 1][0], cy = z => at(shape.st, z, 1);
  const under = (q, n, k = .1) => smooth(k, k - .22, (q.y - cy(q.z)) / at(shape.st, q.z, 3) + n.y * .15);
  const eyeP = onHead(shape, eyeZ, shape.eye[1]).p, er = shape.eye[2];
  return (q, n) => {
    const ax = Math.abs(q.x), dEye = Math.hypot(ax - eyeP.x, q.y - eyeP.y, q.z - eyeP.z) / er;
    let c = coat;
    switch (face) {
      case 'deer': c = mix(c, shade(coat, .72), smooth(.1, .22, q.y) * smooth(.3, 0, ax)); c = mix(c, belly, under(q, n, -.15)); c = mix(c, belly, smooth(.36, .4, q.z) * smooth(tip - .02, tip - .08, q.z) * .8); c = mix(c, dark, smooth(tip + .05, tip + .08, q.z)); c = mix(c, belly, smooth(1.75, 1.45, dEye) * .8); break;
      case 'fox': c = mix(c, belly, under(q, n, .02) * smooth(-.25, 0, q.z)); c = mix(c, dark, smooth(.07, .02, Math.abs(ax - (.2 - (q.z - .1) * .28))) * smooth(.1, .2, q.z) * smooth(.5, .36, q.z) * smooth(-.08, .02, q.y) * .6); break;
      case 'wolf': c = mix(c, shade(coat, .6), smooth(.1, .24, q.y) * .7); c = mix(c, belly, under(q, n, .05)); c = mix(c, belly, smooth(1.9, 1.5, dEye) * smooth(0, .1, q.y) * .6); break;
      case 'cat': c = mix(c, belly, under(q, n, -.05) * smooth(-.1, .15, q.z)); c = mix(c, belly, smooth(1.8, 1.45, dEye) * .7); break;
      case 'tears': c = mix(c, belly, under(q, n, -.05) * smooth(-.1, .15, q.z)); c = mix(c, dark, smooth(.045, .02, Math.abs(ax - (.2 - (q.z - .16) * .34))) * smooth(.15, .2, q.z) * smooth(.12, .04, q.y)); break;
      case 'tiger': { c = mix(c, belly, under(q, n, .05) * smooth(-.1, .12, q.z)); c = mix(c, belly, smooth(2.1, 1.6, dEye) * smooth(0, .06, q.y - eyeP.y) * .9); const s = Math.sin(q.z * 42 + ax * 16); c = mix(c, dark, smooth(.35, .75, s) * smooth(.24, .1, q.z) * smooth(-.12, .02, q.y)); break; }
      case 'zebra': { const s = Math.sin(q.z * 40 + ax * 26 + q.y * 8); c = mix(c, dark, smooth(-.12, .22, s) * smooth(.46, .38, q.z)); c = mix(c, dark, smooth(.44, .53, q.z)); break; }
      case 'mask': c = mix(c, belly, smooth(.26, .34, q.z) * .9); c = mix(c, belly, smooth(2.6, 2.1, dEye) * smooth(0, .1, q.y - eyeP.y)); c = mix(c, dark, smooth(2.05, 1.7, dEye)); c = mix(c, dark, smooth(.05, .03, ax) * smooth(.05, .15, q.z) * .8); break;
      case 'stripe': c = mix(c, dark, smooth(.055, .035, ax) * smooth(0, .05, q.y - cy(q.z))); break;
      case 'light': c = mix(c, belly, under(q, n, .1)); c = mix(c, muzzle, smooth(.12, .3, q.z) * .8); break;
      case 'giraffe': { c = mix(c, belly, under(q, n, .05)); const s = Math.sin(q.z * 21 + 1) * Math.sin(ax * 30 + q.y * 17); c = mix(c, dark, smooth(.36, .42, s) * smooth(.26, .18, q.z)); c = mix(c, muzzle, smooth(.2, .32, q.z)); break; }
      case 'rabbit': c = mix(c, belly, under(q, n, -.1)); c = mix(c, belly, smooth(1.8, 1.4, dEye) * .85); c = mix(c, belly, smooth(.26, .4, q.z) * .5); break;
      default: c = mix(c, belly, under(q, n, -.1) * .7);
    }
    if (nose && q.z > tip - .01) c = mix(c, nose, .15);
    return c;
  };
}

// One-piece sculpted head in head units, plus cheeks/muzzle pads, jaw line, nostrils and nose.
export function headGeo(shape, { painter, nose, belly, mouth = [.05, .03, .03] }) {
  const st = shape.st, last = st[st.length - 1], parts = [];
  const skull = loft(st.map(([z, y, rx, ry]) => ({ p: [0, y, z], rx, ry })), { radial: 20, rings: 20, cap0: 2, cap1: 3, planar: true }); parts.push(skull);
  if (shape.cheek) for (const s of [-1, 1]) { const c = blobGeo(.12, .1, .13, { seg: 10, noise: .15, seed: 5 }); c.rotateZ(-s * .5); c.translate(s * .235, -.075, .035); parts.push(c); }
  if (shape.pads) for (const s of [-1, 1]) { const c = blobGeo(last[2] * .72, last[3] * .66, .1, { seg: 12 }); c.translate(s * last[2] * .55, last[1] - last[3] * .25, last[0] - .01); parts.push(c); }
  const g = paint(join(parts), painter);
  const extra = [];
  const nw = last[2] * (shape.pads ? .46 : .62), tipZ = last[0] + last[3] * .62;
  if (!shape.nostrils && nose) { const n = blobGeo(nw, nw * .72, nw * .62, { seg: 12, low: shade(nose, .7), high: nose }); n.translate(0, last[1] + last[3] * (shape.pads ? .5 : .28), tipZ); extra.push(n); }
  if (shape.nostrils) for (const s of [-1, 1]) { const r = last[2] * .24, c = painter(V(s * last[2] * .5, last[1], last[0]), V(0, 0, 1)), n = blobGeo(r * .8, r * .8, .02, { seg: 8, low: mouth, high: mouth }), o = new THREE.TorusGeometry(r, r * .42, 6, 12); o.deleteAttribute('uv'); paintColor(o, shade(c, 1.08)); for (const g2 of [n, o]) { g2.rotateY(s * .5); g2.rotateX(-.25); g2.translate(s * last[2] * .55, last[1] + last[3] * .34, last[0] + last[3] * .52); extra.push(g2); } }
  // a pressed-in smile line on each side of the muzzle
  for (const s of [-1, 1]) { const m = [0, .5, 1].map(t => { const z = last[0] + .02 - t * (shape.pads ? .12 : .24); const w = at(st, z, 2), h = at(st, z, 3); return { p: [s * w * (.62 + .36 * Math.min(1, t * 2)), at(st, z, 1) - h * (.62 - .16 * t), z], rx: .009 }; }); if (!shape.pads) extra.push(loft(m, { radial: 5, rings: 6, cap0: 1, cap1: 1, color: () => mouth })); }
  if (belly && shape.pads) { const c = blobGeo(last[2] * .62, last[3] * .4, .08, { seg: 10, low: shade(belly, .85), high: belly }); c.translate(0, last[1] - last[3] * .86, last[0] - .05); extra.push(c); }
  return join([g, ...extra]);
}
