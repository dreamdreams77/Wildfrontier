import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { loft, blobGeo, Rig, autoSkin, bindRigid, V, soundNormals } from './meshkit.js';
import { bodyMaterial, limbMaterial, eyeMaterial } from './materials.js';
import { smooth } from './noise.js';
import { rgb, mix, shade, transform, join, paint, animalEye, earGeo, headGeo, facePainter, onHead, snapTo, HEAD_SHAPES } from './sculpt.js';

// Four-legged animals, sculpted the way a clay puppet is: a muscled body, a one-piece head with a proper skull and
// muzzle, cupped ears, legs with knees and hocks, and hooves, paws or pads. Bone names are what the gaits expect.
//
// Per species: head shape, face paint, tilt (nose down, radians), size (head scale), ear [length, width] in head units.
const HEADS = {
  deer: { shape: 'deer', face: 'deer', tilt: .16, size: 1.22, ear: [.58, .15] },
  rabbit: { shape: 'lagomorph', face: 'rabbit', tilt: .1, size: 1.32, ear: [.88, .15] },
  fox: { shape: 'canid', face: 'fox', tilt: .08, size: 1.26, ear: [.42, .17] },
  redWolf: { shape: 'canid', face: 'wolf', tilt: .1, size: 1.24, ear: [.38, .15] },
  bobcat: { shape: 'cat', face: 'cat', tilt: .06, size: 1.3, ear: [.36, .17] },
  raccoon: { shape: 'pointy', face: 'mask', tilt: .1, size: 1.32, ear: [.24, .13] },
  skunk: { shape: 'pointy', face: 'stripe', tilt: .14, size: 1.3, ear: [.15, .1] },
  opossum: { shape: 'pointy', face: 'light', tilt: .1, size: 1.24, ear: [.24, .13] },
  squirrel: { shape: 'rodent', face: 'rabbit', tilt: .06, size: 1.36, ear: [.32, .13] },
  beaver: { shape: 'rodent', face: 'plain', tilt: .1, size: 1.24, ear: [.13, .1] },
  riverOtter: { shape: 'cat', face: 'light', tilt: .06, size: 1.25, ear: [.13, .1] },
  africanLion: { shape: 'cat', face: 'cat', tilt: .1, size: 1.4, ear: [.2, .15] },
  bengalTiger: { shape: 'cat', face: 'tiger', tilt: .1, size: 1.42, ear: [.2, .15] },
  cheetah: { shape: 'cat', face: 'tears', tilt: .06, size: 1.45, ear: [.2, .15] },
  africanElephant: { shape: 'elephant', face: 'plain', tilt: .1, size: 1.3, ear: [.86, .5] },
  giraffe: { shape: 'giraffe', face: 'giraffe', tilt: .42, size: 1.62, ear: [.36, .1] },
  plainsZebra: { shape: 'horse', face: 'zebra', tilt: .52, size: 1.24, ear: [.32, .1] },
  indianRhino: { shape: 'rhino', face: 'plain', tilt: .22, size: 1.12, ear: [.26, .1] }
};

export function buildQuad(kind, spec, opts, cute = opts.young ? 1.16 : 1) {
  const k = spec.k, S = v => v * k, H = HEADS[kind] || HEADS.fox, shape = HEAD_SHAPES[H.shape];
  const L = S(spec.L), bh = S(spec.bh) * 1.1, bw = S(spec.bw) * 1.12, legH = S(spec.legH), legR = S(spec.legR) * 1.15;
  const hind = spec.hind || 1, arch = spec.arch || 0, pillar = !!spec.pillar, slope = spec.slope || 0;
  const footH = Math.max(legR * .55, .012 * k);
  const yM = legH + bh * .5, yR = yM + (hind - 1) * legH * .7 - slope * bh, yC = yM - arch * bh * .45 + slope * bh;
  const nR = S(spec.neck.r) * 1.05, nLen = S(spec.neck.len), up = spec.neck.up, nd = V(0, up, 1).normalize();
  const base = V(0, yC + bh * .3, L * .42), n1 = base.clone().addScaledVector(nd, nLen * .52 + bh * .1), n2 = base.clone().addScaledVector(nd, nLen + bh * .15);
  if (spec.neck.curve) n1.z -= nLen * spec.neck.curve;
  const hl = S(spec.head.len) * H.size * 1.08 * cute;
  const coat = rgb(spec.coat.back), belly = rgb(spec.coat.belly || spec.coat.back), dark = rgb(spec.coat.dark || '#2a2118');
  const limb = rgb(spec.limbs), low = rgb(spec.lower || spec.limbs), nose = rgb(spec.nose);
  const taper = shape.st[1];

  // ---- body and neck: one painted, muscled loft from the rump to inside the skull ----
  const tuck = pillar ? 1 : spec.tuck ?? .94;
  const steep = up > 1;   // a neck that rises sharply needs a slimmer collar, or the skin creases over the withers
  const st = [
    { p: [0, yR + bh * .02, -L * .5], rx: bw * .66, ry: bh * .7 },
    { p: [0, yR + bh * .06, -L * .37], rx: bw * .95, ry: bh * .95 },
    { p: [0, yR * .6 + yM * .4 + bh * .03, -L * .16], rx: bw * .96, ry: bh * .92 },
    { p: [0, yM + bh * (1 - tuck) * .4, L * .02], rx: bw * .92 * (.5 + tuck * .5), ry: bh * (.5 + tuck * .5) * .96 },
    { p: [0, yC, L * .22], rx: bw * 1.0, ry: bh * 1.02 },
    { p: [0, yC + bh * (steep ? .02 : .12), L * (steep ? .33 : .37)], rx: bw * .84, ry: bh * (steep ? .8 : .92) }
  ];
  const nb = Math.min(bh * (steep ? .62 : .8), nR * 1.55), nTop = Math.min(nR * .95, hl * taper[3] * .98);
  const stub = nLen <= bh * 1.1;   // short necks run straight from shoulders to skull, or the skin folds over itself
  if (!stub) st.push({ p: base.clone().lerp(n1, .62).toArray(), rx: Math.min(bw * .72, nR * 1.18), ry: nb });
  if (nLen > bh * 1.1) st.push({ p: n1.clone().lerp(n2, .35).toArray(), rx: nR * .9, ry: nR * 1.08 });
  st.push({ p: n2.toArray(), rx: Math.min(nR * .78, hl * taper[2] * .85), ry: nTop * .95 });
  const torso = loft(st, { radial: 16, rings: 38, cap0: 3, cap1: 2, planar: true, color: ({ top }) => { const a = .8 + .2 * smooth(.02, .5, top); return [a, a, a]; } });

  const rig = new Rig();
  const hipsP = [0, yR, -L * .32], midP = [0, yM, 0], chestP = [0, yC, L * .28];
  rig.add('root', null, midP, hipsP); rig.add('hips', 'root', hipsP, [0, yR, -L * .5]); rig.add('chest', 'root', chestP, base.toArray());
  rig.add('neck1', 'chest', base.toArray(), n1.toArray()); rig.add('neck2', 'neck1', n1.toArray(), n2.toArray());
  // head space: +z nose, +y crown, units of head length; placed so the neck enters behind and under the skull
  const hq = new THREE.Quaternion().setFromAxisAngle(V(1, 0, 0), H.tilt);
  const hOff = V(0, .02 + Math.min(.12, up * .05), .08).multiplyScalar(hl), hp = n2.clone().add(hOff.applyQuaternion(hq));
  const toWorld = (x, y, z) => V(x, y, z).multiplyScalar(hl).applyQuaternion(hq).add(hp);
  rig.add('head', 'neck2', n2.toArray(), toWorld(0, -.05, .6).toArray());
  const head0 = rig.idx('head'), parts = [];
  const add = (g, segs, o) => { autoSkin(g, segs, o || { pow: 3, top: 3 }); parts.push(g); };
  const rigid = (g, bone) => { bindRigid(g, typeof bone === 'number' ? bone : rig.idx(bone)); parts.push(g); };
  const onHeadSpace = g => transform(g, { pos: hp, quat: hq, scale: V(hl, hl, hl) });

  // ---- legs ----
  const seed = spec.coat.seed || 3, marks = spec.coat.marks;
  // distance from a point to the nearest of a set of scattered dots, one per cell of size 1/f
  const dot = (x, y, z, f) => {
    let d1 = 9; const X = x * f, Y = y * f, Z = z * f, h = (a, b, c, q) => { const v = Math.sin(a * 127.1 + b * 311.7 + c * 74.7 + q * 19.3) * 43758.5453; return .15 + .7 * (v - Math.floor(v)); };
    for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let c = -1; c <= 1; c++) {
      const i = Math.floor(X) + a, j = Math.floor(Y) + b, k2 = Math.floor(Z) + c;
      d1 = Math.min(d1, Math.hypot(X - i - h(i, j, k2, 1), Y - j - h(i, j, k2, 2), Z - k2 - h(i, j, k2, 3)));
    }
    return d1;
  };
  const hides = [];
  const legTone = (t, p, out) => {   // coat colour on the thigh, the species' own lower-leg colour, markings carried down
    let c = mix(mix(coat, limb, smooth(0, .3, t)), low, smooth(.42, .8, t));
    if (out < 0) c = mix(c, belly, .55 * smooth(.7, .1, t));
    if (marks === 'zebra') c = mix(rgb(spec.coat.back), dark, smooth(-.05, .2, Math.sin(p.y / S(1) * 62 + p.z / S(1) * 8 + 1)) * smooth(1, .93, t));
    if (marks === 'patches') c = belly;
    if (marks === 'stripes') c = mix(c, dark, smooth(.5, .75, Math.sin(p.y / S(1) * 44 + p.z / S(1) * 14)) * smooth(.75, .4, t) * (out > 0 ? 1 : .3));
    if (marks === 'spots') c = mix(c, dark, smooth(.34, .26, dot(p.x / S(1), p.y / S(1), p.z / S(1), 13)) * smooth(.75, .55, t));
    return c;
  };
  const mkLeg = (id, front, side) => {
    const x = side * bw * (pillar ? .62 : front ? .56 : .6), z = front ? L * .29 : -L * .33;
    const top = front ? yC + bh * .05 : yR + bh * .1, R = top;
    const P = pillar ? [[x, top, z], [x, R * .5, z + (front ? L * .01 : L * .02)], [x, R * .2 + footH, z], [x, footH, z + legR * .1]]
      : front ? [[x, top, z - L * .01], [x, R * .47, z + R * .01], [x, R * .13 + footH, z], [x, footH, z + legR * .2]]
        : [[x, top, z], [x, R * .56, z + R * .06 * Math.min(1.5, hind)], [x, R * .28 + footH * .6, z - R * .06], [x, footH, z - R * .03 + legR * .1]];
    rig.add('up' + id, front ? 'chest' : 'hips', P[0], P[1]); rig.add('lo' + id, 'up' + id, P[1], P[2]); rig.add('ft' + id, 'lo' + id, P[2], P[3]);
    // rolled sausages of clay: full at the shoulder or haunch, slim at the knee, flaring again into the foot
    const m = spec.muscle || 1, lerpP = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t), thigh = front ? 1 : 1.18;
    const stn = pillar ? [{ p: P[0], rx: legR * 1.15, ry: legR * 1.5 }, { p: lerpP(P[0], P[1], .6), rx: legR * 1.1, ry: legR * 1.2 }, { p: P[1], rx: legR, ry: legR * 1.02 }, { p: P[2], rx: legR * 1.02, ry: legR * 1.04 }, { p: P[3], rx: legR * 1.16, ry: legR * 1.18 }]
      : [{ p: P[0], rx: bw * .43 * m, ry: bh * (front ? .5 : .68) }, { p: lerpP(P[0], P[1], .5), rx: legR * 1.5 * m * thigh, ry: Math.max(legR * 1.9, bh * (front ? .3 : .44)) * m }, { p: P[1], rx: legR * 1.08 * thigh, ry: legR * 1.2 * thigh },
        { p: lerpP(P[1], P[2], .6), rx: legR * .94, ry: legR }, { p: P[2], rx: legR * .96, ry: legR * 1.0 }, { p: P[3], rx: legR * 1.16, ry: legR * 1.18 }];
    const g = loft(stn, { radial: marks === 'spots' ? 14 : 10, rings: marks === 'zebra' ? 34 : marks === 'spots' ? 26 : marks === 'patches' ? 20 : 14, cap0: 2, cap1: 1, planar: true });
    paint(g, (p, n) => legTone((top - p.y) / R, p, n.x * side + .55));
    add(g, [rig.seg('up' + id), rig.seg('lo' + id), rig.seg('ft' + id), rig.seg(front ? 'chest' : 'hips')], { pow: 3.5, top: 3 });
    if (marks === 'patches') {   // the tiled part of the leg borrows the body's painted hide; below it the clay is plain cream
      const uv = g.attributes.uv, py = g.attributes.position, hide = g.clone(), upper = [], lower = [], ix = g.index, depth = i => (top - py.getY(i)) / R;
      for (let i = 0; i < ix.count; i += 3) { const v = [0, 1, 2].map(n => ix.getX(i + n)); (Math.max(...v.map(depth)) < .66 ? upper : lower).push(...v); }
      for (let i = 0; i < uv.count; i++) { hide.attributes.uv.setXY(i, uv.getX(i) * .37, .05 + Math.max(0, depth(i)) * .5); hide.attributes.color.setXYZ(i, 1, 1, 1); }
      hide.setIndex(upper); g.setIndex(lower); hides.push(hide);
    }
    const fx = x, fz = P[3][2], ft = 'ft' + id;
    if (spec.foot === 'hoof') {   // one squashed ball of dark clay
      const hoof = rgb(kind === 'plainsZebra' ? '#2b2624' : '#5e3f38'), hr = legR * 1.62;
      rigid(blobGeo(hr, hr * .78, hr * 1.14, { seg: 12, low: shade(hoof, .7), high: shade(hoof, 1.15), squash: .35 }).translate(fx, hr * .5, fz + legR * .22), ft);
    } else if (spec.foot === 'pad') {
      rigid(blobGeo(legR * 1.12, footH * 1.25, legR * 1.2, { seg: 14, low: shade(low, .8), high: low }).translate(fx, footH * .85, fz + legR * .08), ft);
      for (const n of [-1, 0, 1]) rigid(blobGeo(legR * .22, footH * .5, legR * .12, { seg: 8, low: rgb('#cfc6b2'), high: rgb('#efe8d8') }).translate(fx + n * legR * .5, footH * .6, fz + legR * (1.16 - Math.abs(n) * .2)), ft);
    } else {
      const web = spec.foot === 'webbed', fl = (spec.footLen || 1) * (front ? 1 : spec.footLen ? 1.7 : 1.08), pad = web ? shade(low, .8) : low;
      rigid(blobGeo(legR * 1.42, footH * 1.35, legR * 1.6 * fl, { seg: 12, low: shade(pad, .75), high: pad }).translate(fx, footH * .95, fz + legR * .4 * fl), ft);
      for (const n of [-1, 0, 1]) rigid(blobGeo(legR * .52, footH * .85, legR * (web ? .8 : .55), { seg: 6, low: shade(pad, .7), high: shade(pad, 1.04) }).translate(fx + n * legR * .8, footH * .68, fz + legR * (1.2 * fl + .5 - Math.abs(n) * .25)), ft);
    }
  };
  mkLeg('FL', true, -1); mkLeg('FR', true, 1); mkLeg('HL', false, -1); mkLeg('HR', false, 1);

  // ---- tail ----
  const tl = spec.tail, tLen = S(tl.len), tR = S(tl.r);
  if (tl.type !== 'none' && tLen > 0) {
    const y0 = yR + bh * .42, z0 = -L * .5 - bh * .05, P = {
      curl: [[.12, -.3], [.62, -.34], [.95, -.02]], short: [[.06, -.36], [.0, -.7], [-.14, -1]], puff: [[.1, -.36], [.14, -.7], [.1, -.95]],
      bushy: [[-.1, -.32], [-.34, -.66], [-.42, -1.02]], ringed: [[-.12, -.32], [-.36, -.62], [-.52, -.95]], paddle: [[-.22, -.32], [-.42, -.66], [-.5, -1]], bare: [[-.1, -.32], [-.28, -.66], [-.24, -1]]
    }[tl.type] || [[-.12, -.18], [-.46, -.3], [-.82, -.34]];
    const tp = [[0, y0, z0 + L * .03], ...P.map(([y, z]) => [0, Math.max(tR * .7, y0 + y * tLen), z0 + z * tLen])];
    rig.add('tail1', 'hips', tp[0], tp[1]); rig.add('tail2', 'tail1', tp[1], tp[2]); rig.add('tail3', 'tail2', tp[2], tp[3]);
    const tc = rgb(tl.color), tip = rgb(tl.tip || tl.color), W = { paddle: [.45, .85, 1.15, 1.0], bushy: [.4, 1.0, 1.22, .5], curl: [.5, 1.05, 1.15, .8], ringed: [.6, .95, .95, .65], taper: [.95, .85, .75, .65], short: [.75, 1.1, .95, .5], puff: [.8, 1.15, 1.1, .7] }[tl.type] || [1, .8, .62, .55];
    const g = loft(tp.map((p, i) => ({ p, rx: tR * W[i], ry: tR * (tl.type === 'paddle' ? .2 : W[i]) })), { radial: 10, rings: 16, cap0: 2, cap1: 3, planar: true, color: ({ t, top }) => {
      if (tl.type === 'ringed') return Math.floor(t * 8) % 2 ? rgb('#262420') : tc;
      if (tl.type === 'short' && kind === 'deer') return top > .55 ? shade(coat, .8) : tc;
      return mix(tc, tip, smooth(.68, .76, t));
    } });
    if (tl.type === 'bushy' || tl.type === 'curl') { const p = g.attributes.position; for (let i = 0; i < p.count; i++) p.setX(i, p.getX(i) * (1 + .07 * Math.sin(p.getZ(i) / tR * 5 + p.getY(i) / tR * 4))); g.computeVertexNormals(); }
    add(g, [rig.seg('tail1'), rig.seg('tail2'), rig.seg('tail3'), rig.seg('hips')]);
    if (tl.type === 'tufted') rigid(blobGeo(tR * 2.6, tLen * .15, tR * 2.6, { seg: 10, noise: .08, low: shade(tip, .6), high: tip }).translate(0, tp[3][1] - tLen * .04, tp[3][2]), 'tail3');
  }

  // ---- head ----
  const painter = facePainter(H.face, { coat, belly, dark, muzzle: rgb(spec.coat.muzzle || spec.coat.belly || spec.coat.back), nose, shape });
  const headMesh = headGeo(shape, { painter, nose, belly: H.face === 'plain' ? null : belly });
  const eyeAt = [-1, 1].map(s => snapTo(headMesh, onHead(shape, shape.eye[0], shape.eye[1], s).p));   // before the head leaves its own space
  rigid(onHeadSpace(headMesh), head0);
  const [eLen, eW] = H.ear, huge = spec.ears.type === 'huge';
  for (const s of [-1, 1]) {
    const seat = onHead(shape, shape.ear[0], shape.ear[1], s, .84).p, type = spec.ears.type, id = s < 0 ? 'earL' : 'earR';
    const outer = kind === 'giraffe' ? belly : spec.ears.color ? rgb(spec.ears.color) : H.face === 'fox' ? shade(coat, .9) : coat;
    const dkTip = H.face === 'fox' || type === 'tuft' && !spec.horn || H.face === 'tiger' || H.face === 'cat' && kind !== 'africanLion' ? dark : kind === 'rabbit' ? dark : null;
    const g = earGeo(eLen, eW, {
      outer, inner: huge ? shade(coat, .86) : spec.ears.color ? shade(outer, 1.05) : mix(rgb('#e6bfae'), belly, .35), tip: dkTip, cup: huge ? .16 : .55, thick: huge ? .1 : .13,
      shape: huge ? [.5, .95, 1, .8, .3] : type === 'round' ? [.75, 1, .95, .5] : type === 'long' ? [.55, .92, 1, .3] : type === 'point' || type === 'tuft' ? [.8, .98, .62, .08] : [.45, .95, .85, .14], radial: huge ? 16 : 10
    });
    // [lean forward, turn outward, splay sideways]
    const [rx, ry, rz] = { huge: [.1, .55, 2.3], oval: [-.15, .45, 1.0], long: [-.22, .3, .2], point: [-.06, .3, .28], tuft: [-.06, .3, .3], tall: [.0, .55, .3], round: [-.05, .3, .5] }[type] || [-.05, .3, .5];
    const q = new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, s * ry, -s * rz, 'ZYX'));
    transform(g, { pos: seat, quat: q });
    onHeadSpace(g);
    const tipV = V(0, eLen, 0).applyQuaternion(q).add(seat);
    rig.add(id, 'head', toWorld(seat.x, seat.y, seat.z).toArray(), toWorld(tipV.x, tipV.y, tipV.z).toArray());
    rigid(g, id);
  }
  // ---- manes, horns, trunk, tusks ----
  if (spec.maneStyle === 'short') {
    const mc = rgb(spec.mane), hgt = nR * (kind === 'giraffe' ? .34 : .62), a = base.clone().lerp(n1, .1), crown = toWorld(0, shape.st[1][1] + shape.st[1][3] * .8, -.02);
    const topOf = (p, r) => p.clone().add(V(0, nd.z, -nd.y).multiplyScalar(r));
    const line = [topOf(a, nb * .82), topOf(n1, nR * 1.06), topOf(n2, nTop * .95), crown];
    // a rolled rope of clay beads, pressed down the crest one after another
    const curve = new THREE.CatmullRomCurve3(line), n = kind === 'giraffe' ? 19 : 13, beads = [];
    for (let i = 0; i < n; i++) {
      const u = i / (n - 1), q = curve.getPoint(u), sz = hgt * (.72 + .28 * Math.sin(u * Math.PI)), c = marks === 'zebra' && i % 3 === 1 ? coat : shade(mc, .9 + .2 * (i % 2));
      beads.push(blobGeo(nR * .3, sz * .75, curve.getLength() / n * .78, { seg: 7, low: shade(c, .7), high: shade(c, 1.15) }).rotateX(Math.atan2(nd.y, nd.z) * -.8 + .5).translate(q.x, q.y, q.z));
    }
    add(join(beads), [rig.seg('neck1'), rig.seg('neck2'), rig.seg('head'), rig.seg('chest')], { pow: 3, top: 2 });
  } else if (spec.mane && opts.sex === 'male' && !opts.young) {
    // overlapping clay petals swept back from the face, light near the face and dark over the shoulders
    const mc = rgb(spec.mane), light = mix(coat, mc, .45), UP = V(0, 1, 0), petals = [];
    for (let r = 0; r < 4; r++) { const n = 11 + r, rad = .27 + r * .07, len = .3 + r * .05;
      for (let i = 0; i < n; i++) {
        const a = (i + r * .5) / n * Math.PI * 2, dir = V(Math.sin(a), Math.cos(a), -.55 - r * .28).normalize(), col = mix(light, shade(mc, .8), r / 3), v = .9 + ((i * 7) % 5) * .05;
        const g = blobGeo(.1 + r * .012, len * .6, .085, { seg: 7, low: shade(col, v), high: shade(col, v * .72) });
        petals.push(transform(g, { pos: V(Math.sin(a) * rad, Math.cos(a) * rad * .95 - .02 - r * .035, .02 - r * .13).addScaledVector(dir, len * .32), quat: new THREE.Quaternion().setFromUnitVectors(UP, dir) }));
      } }
    add(onHeadSpace(join(petals)), [rig.seg('neck2'), rig.seg('head'), rig.seg('neck1')], { pow: 3, top: 2 });
  }
  const tipS = shape.st[shape.st.length - 1];
  if (spec.trunk) {
    const root = toWorld(0, tipS[1], tipS[0] - .04), len = root.y * .8, pts = [];
    for (let i = 0; i <= 5; i++) { const t = i / 5; pts.push([0, root.y - len * Math.pow(t, 1.25), root.z + hl * (.42 * Math.sin(t * 1.9) + (t > .8 ? .1 : 0))]); }
    for (let i = 0; i < 5; i++) rig.add('trunk' + (i + 1), i ? 'trunk' + i : 'head', pts[i], pts[i + 1]);
    const g = loft(pts.map((p, i) => ({ p, rx: hl * [.21, .17, .135, .11, .09, .075][i] })), { radial: 12, rings: 28, cap0: 2, cap1: 3, planar: true, color: ({ i, t }) => shade(coat, (i % 2 ? .82 : 1) * (1 - t * .18)) });
    add(g, [1, 2, 3, 4, 5].map(i => rig.seg('trunk' + i)).concat(rig.seg('head')), { pow: 3, top: 2 });
  }
  if (spec.tusks && !opts.young) for (const s of [-1, 1]) rigid(onHeadSpace(loft([{ p: [s * .17, -.3, .3], rx: .05 }, { p: [s * .24, -.52, .5], rx: .042 }, { p: [s * .22, -.5, .78], rx: .012 }], { radial: 9, rings: 12, cap0: 1, cap1: 2, color: () => rgb('#f1e8d2') })), head0);
  if (spec.horn) rigid(onHeadSpace(loft([{ p: [0, 0, .5], rx: .12, ry: .14 }, { p: [0, .16, .53], rx: .075 }, { p: [0, .34, .47], rx: .012 }], { radial: 12, rings: 12, cap0: 1, cap1: 1, planar: true, color: ({ t }) => mix(rgb('#4b463e'), rgb('#9a917e'), t) })), head0);
  if (spec.horns === 'ossicones') for (const s of [-1, 1]) {
    rigid(onHeadSpace(loft([{ p: [s * .08, .18, -.06], rx: .058 }, { p: [s * .105, .4, -.11], rx: .042 }], { radial: 9, rings: 5, cap0: 1, cap1: 1, color: () => shade(coat, .95) })), head0);
    rigid(onHeadSpace(blobGeo(.075, .068, .075, { seg: 10, low: rgb('#3f2620'), high: rgb('#6b443b') }).translate(s * .107, .44, -.112)), head0);
  }
  if (shape.brow) for (const s of [-1, 1]) {   // a small brow over each eye carries most of the expression
    const r = shape.eye[2], e = eyeAt[s < 0 ? 0 : 1].p.clone().add(V(0, r * 1.12, -r * .05));
    rigid(onHeadSpace(blobGeo(r * .85, r * .24, r * .3, { seg: 8, low: shade(coat, .5), high: shade(coat, .62) }).rotateZ(-s * .12).rotateY(s * .7).translate(e.x, e.y, e.z)), head0);
  }

  // ---- eyes: separate meshes so they can blink ----
  const eMat = eyeMaterial(); eMat.userData.noClay = true;
  const lidC = H.face === 'mask' ? dark : H.face === 'zebra' ? shade(dark, 1.4) : shade(coat, .8), eg = animalEye(shape.eye[2] * hl * (opts.young ? 1.12 : 1), rgb(spec.eye), lidC, H.shape === 'cat' || H.shape === 'canid' ? .5 : .75);
  const eyes = [-1, 1].map(s => {
    const o = eyeAt[s < 0 ? 0 : 1], er = shape.eye[2], m = new THREE.Mesh(eg, eMat); m.name = s < 0 ? 'eyeL' : 'eyeR';
    const c = o.p.clone().addScaledVector(o.n, -er * .22);
    m.position.copy(toWorld(c.x, c.y, c.z)).sub(n2); m.quaternion.setFromUnitVectors(V(0, 0, 1), V(o.n.x, o.n.y * .35, Math.max(.15, o.n.z) + (H.shape === 'cat' || H.shape === 'canid' ? .75 : .5)).normalize().applyQuaternion(hq)); m.castShadow = false; return m;
  });

  // ---- assemble ----
  autoSkin(torso, [
    { idx: rig.idx('hips'), a: V(0, yR, -L * .5), b: V(0, yM, -L * .14) }, { idx: rig.idx('root'), a: V(0, yM, -L * .12), b: V(0, yM, L * .08) }, { idx: rig.idx('chest'), a: V(0, yM, L * .12), b: base },
    { idx: rig.idx('neck1'), a: base, b: n1 }, { idx: rig.idx('neck2'), a: n1, b: n2 }
  ], { pow: 2.5, top: 2 });
  const limbs = join(parts);
  for (const g of [torso, limbs]) if (!g.attributes.uv) g.setAttribute('uv', new THREE.Float32BufferAttribute(new Float32Array(g.attributes.position.count * 2), 2));
  const geo = mergeGeometries([hides.length ? mergeGeometries([torso, ...hides]) : torso, limbs], true); rig.finish();
  soundNormals(geo);
  const mesh = new THREE.SkinnedMesh(geo, [bodyMaterial({ back: spec.coat.back, belly: spec.coat.belly, dark: spec.coat.dark, marks, seed }), limbMaterial()]);
  mesh.name = 'body'; mesh.add(rig.root); mesh.bind(rig.skeleton()); mesh.castShadow = mesh.receiveShadow = true; geo.computeBoundingSphere(); geo.boundingSphere.radius *= 1.15;
  rig.map.head.add(...eyes);
  const group = new THREE.Group(); group.add(mesh); group.userData.kind = kind;
  return { group, height: toWorld(0, shape.st[1][1] + shape.st[1][3], 0).y, length: L, drop: yM - bh * .95 };
}
