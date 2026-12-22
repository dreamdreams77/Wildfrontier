import * as THREE from 'three';

// The patch of ground an animal's body covers, as a capsule along its heading: `off` is how far the middle sits in
// front of the animal's origin. Measured once from the model itself, so a giraffe and a rabbit each get their own.
export function footprint(animal) {
  const mesh = animal.getObjectByProperty('isSkinnedMesh', true) || animal.getObjectByProperty('isMesh', true);
  if (!mesh) return null;
  if (!mesh.geometry.boundingBox) mesh.geometry.computeBoundingBox();
  const b = mesh.geometry.boundingBox, s = animal.scale.x, long = (b.max.z - b.min.z) * s / 2;
  // ears and tails are wider and longer than the body, so take a little off
  const r = Math.min(long, Math.max(.12, Math.min((b.max.x - b.min.x) * s / 2 * .9, long * .55)));
  return { x: 0, z: 0, h: 0, size: s, r, half: Math.max(0, long * .96 - r), off: (b.max.z + b.min.z) * s / 2 };
}
