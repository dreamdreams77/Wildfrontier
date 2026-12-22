import test from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { PATHS, pathEdge, onPath, creekDist, buildPebbles } from '../src/art/paths.js';
import { bridgeLayout } from '../src/art/kenney-layout.js';
import { buildLanterns } from '../src/art/claydressing.js';

test('paths stay dry and meet both ends of each bridge',()=>{
  for(const p of PATHS)for(const [x,z] of p.pts)assert.ok(creekDist(x,z)>3,'path runs into the creek at '+x.toFixed(1)+','+z.toFixed(1));
  for(const b of bridgeLayout())for(const s of [-1,1]){const x=b.x+s*Math.cos(b.rotY)*b.length/2,z=b.z-s*Math.sin(b.rotY)*b.length/2;assert.ok(pathEdge(x,z)<1,'no path at the bridge end '+x.toFixed(1)+','+z.toFixed(1)+': '+pathEdge(x,z).toFixed(2))}
});
test('pebbles line the paths without blocking them, and lanterns stand beside them',()=>{
  const im=buildPebbles(),m=new THREE.Matrix4(),p=new THREE.Vector3();assert.ok(im.count>150);
  for(let i=0;i<im.count;i++){im.getMatrixAt(i,m);p.setFromMatrixPosition(m);assert.ok(!onPath(p.x,p.z,.02),'stone on a path')}
  for(const [x,z] of buildLanterns(new THREE.Scene()).positions)assert.ok(!onPath(x,z,.2),'lantern on a path at '+x+','+z);
});
