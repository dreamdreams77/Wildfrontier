import * as THREE from 'three';

// Static batching: scenery that never moves is merged, per material and per patch of ground, into a handful of meshes.
// Patches (CELL metres square) keep off-screen culling useful. Materials are shared by reference, so anything that
// recolours them at runtime (season tints, lit windows) carries on working.
const CELL = 24;
const plain = m => m && !Array.isArray(m) && (m.isMeshStandardMaterial || m.isMeshPhysicalMaterial) && !m.transparent && m.depthWrite !== false;
const hexes = m => [m.color, m.emissive].map(c => c ? c.getHexString() : '').join();
const signature = m => [m.type, hexes(m), m.emissiveIntensity, m.roughness, m.metalness, m.vertexColors, m.side, m.flatShading, m.alphaTest, m.bumpScale, m.envMapIntensity,
  ...['map', 'normalMap', 'roughnessMap', 'bumpMap', 'alphaMap', 'emissiveMap'].map(k => m[k] ? m[k].uuid : ''), m.sheen || 0, m.clearcoat || 0,
  Object.hasOwn(m, 'onBeforeCompile') ? m.uuid : ''].join('|');

export function mergeMeshes(meshes) {
  let nv = 0, ni = 0, uv = false, color = false;
  for (const m of meshes) { const g = m.geometry; nv += g.attributes.position.count; ni += g.index ? g.index.count : g.attributes.position.count; uv ||= !!g.attributes.uv; color ||= !!g.attributes.color; }
  const P = new Float32Array(nv * 3), N = new Float32Array(nv * 3), U = uv ? new Float32Array(nv * 2) : null, C = color ? new Float32Array(nv * 3).fill(1) : null;
  const I = nv > 65535 ? new Uint32Array(ni) : new Uint16Array(ni);
  const v = new THREE.Vector3(), nm = new THREE.Matrix3(); let o = 0, k = 0;
  for (const m of meshes) {
    const g = m.geometry, a = g.attributes, n = a.position.count, flip = m.matrixWorld.determinant() < 0; nm.getNormalMatrix(m.matrixWorld);
    if (!a.normal) g.computeVertexNormals();
    for (let i = 0; i < n; i++) {
      v.fromBufferAttribute(a.position, i).applyMatrix4(m.matrixWorld).toArray(P, (o + i) * 3);
      v.fromBufferAttribute(g.attributes.normal, i).applyMatrix3(nm).normalize(); if (!(v.lengthSq() > .5)) v.set(0, 1, 0); v.toArray(N, (o + i) * 3);
      if (U && a.uv) { U[(o + i) * 2] = a.uv.getX(i); U[(o + i) * 2 + 1] = a.uv.getY(i); }
      if (C && a.color) { C[(o + i) * 3] = a.color.getX(i); C[(o + i) * 3 + 1] = a.color.getY(i); C[(o + i) * 3 + 2] = a.color.getZ(i); }
    }
    const c = g.index ? g.index.count : n, at = i => o + (g.index ? g.index.getX(i) : i);
    for (let i = 0; i < c; i += 3) { I[k++] = at(i); I[k++] = at(flip ? i + 2 : i + 1); I[k++] = at(flip ? i + 1 : i + 2); }
    o += n;
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute('position', new THREE.BufferAttribute(P, 3)); out.setAttribute('normal', new THREE.BufferAttribute(N, 3));
  if (U) out.setAttribute('uv', new THREE.BufferAttribute(U, 2));
  if (C) out.setAttribute('color', new THREE.BufferAttribute(C, 3));
  out.setIndex(new THREE.BufferAttribute(I, 1));
  return out;
}

// roots: static objects already in the scene. Hidden branches (projects not built yet) and special meshes are left alone.
export function batchStatic(scene, roots) {
  scene.updateMatrixWorld(true);
  const buckets = new Map(), box = new THREE.Box3(), c = new THREE.Vector3();
  const visit = o => {
    if (!o.visible || o.userData.dynamic) return;
    if (o.isMesh && !o.isSkinnedMesh && !o.isInstancedMesh && o.renderOrder === 0 && !o.userData.noClay && plain(o.material) && !o.geometry.morphAttributes.position) {
      box.setFromObject(o, false).getCenter(c);
      const key = [signature(o.material), !!o.material.userData.noClay, o.castShadow, o.receiveShadow, Math.floor(c.x / CELL), Math.floor(c.z / CELL)].join('#');
      (buckets.get(key) || buckets.set(key, []).get(key)).push(o);
    }
    o.children.forEach(visit);
  };
  roots.forEach(visit);
  const group = new THREE.Group(); group.name = 'static-batch'; let before = 0;
  for (const list of buckets.values()) {
    if (list.length < 2) continue;
    // a shared material that something else recolours must win over a look-alike, so only merge identical references with it
    const byMat = new Map(); for (const m of list) (byMat.get(m.material) || byMat.set(m.material, []).get(m.material)).push(m);
    const shared = [...byMat].filter(([m]) => m.userData.live), rest = [...byMat].filter(([m]) => !m.userData.live).flatMap(([, l]) => l);
    for (const l of [...shared.map(([, l]) => l), rest]) {
      if (l.length < 2) continue;
      const mesh = new THREE.Mesh(mergeMeshes(l), l[0].material); mesh.castShadow = l[0].castShadow; mesh.receiveShadow = l[0].receiveShadow; mesh.matrixAutoUpdate = false; group.add(mesh);
      for (const m of l) { before++; if (m.children.length) m.layers.disableAll(); else m.removeFromParent(); }
    }
  }
  scene.add(group);
  return { group, before, after: group.children.length };
}
