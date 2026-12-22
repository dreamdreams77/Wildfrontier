import test from 'node:test';
import assert from 'node:assert/strict';
import * as THREE from 'three';
import { batchStatic } from '../src/art/batch.js';
import { createResolution, createGovernor, TIERS } from '../src/art/quality.js';

const box=(mat,x,o={})=>{const m=new THREE.Mesh(new THREE.BoxGeometry(1,1,1),mat);m.position.set(x,0,1);Object.assign(m,o);return m};
const bounds=s=>new THREE.Box3().setFromObject(s);

test('static batching merges look-alike scenery, keeps its shape and leaves moving, hidden and see-through things alone',()=>{
  const scene=new THREE.Scene(),std=o=>new THREE.MeshStandardMaterial(o);
  const a=box(std({color:'#ff0000'}),1),b=box(std({color:'#ff0000'}),3),mirrored=box(a.material,5);mirrored.scale.x=-1;
  const other=box(std({color:'#00ff00'}),7),hidden=box(a.material,9,{visible:false}),glass=box(std({transparent:true,opacity:.4}),11),moving=box(a.material,13);moving.userData.dynamic=true;
  const live=std({color:'#ff0000'});live.userData.live=true;const l1=box(live,2),l2=box(live,4);
  scene.add(a,b,mirrored,other,hidden,glass,moving,l1,l2);const before=bounds(scene);
  const r=batchStatic(scene,[...scene.children]);
  assert.equal(r.before,5);assert.equal(r.after,2);
  assert.ok(r.group.children.some(m=>m.material===live),'recoloured materials stay shared');
  for(const o of [other,hidden,glass,moving])assert.equal(o.parent,scene);
  const after=bounds(scene);assert.ok(before.min.distanceTo(after.min)<1e-5&&before.max.distanceTo(after.max)<1e-5);
  // a mirrored copy must still face outward
  const m=r.group.children.find(m=>m.material!==live),p=m.geometry.attributes.position,n=m.geometry.attributes.normal,i=m.geometry.index;
  const v=k=>new THREE.Vector3().fromBufferAttribute(p,i.getX(k));
  for(let k=0;k<i.count;k+=3){const f=v(k+1).sub(v(k)).cross(v(k+2).sub(v(k)));assert.ok(f.dot(new THREE.Vector3().fromBufferAttribute(n,i.getX(k)))>0,'winding agrees with the normals')}
});

const drive=(r,ms,secs,t0)=>{let t=t0;for(let k=0;k<secs*1000/ms;k++){t+=ms;r.tick(t)}return t};
test('resolution softens when slow, sharpens when fast, and settles instead of hunting',()=>{
  const seen=[];const r=createResolution(s=>seen.push(s),[.7,1.3]);let t=0;r.tick(t);
  t=drive(r,50,8,t);assert.equal(r.scale,.7);assert.ok(r.atMin());
  t=drive(r,16.6,40,t);assert.equal(r.scale,1.3);
  // a phone that can only hold 60 fps up to 1.0
  const h=createResolution(()=>changes++,[.7,1.3]);let changes=0,u=0;h.tick(u);
  for(let k=0;k<6000;k++){u+=h.scale>1.01?30:16.6;h.tick(u)}
  assert.ok(h.scale<=1.01&&changes<=4,'settled after '+changes+' changes at '+h.scale);
});

test('the quality tier only drops once resolution has nothing left to give',()=>{
  let min=false;const out=[];const g=createGovernor(t=>out.push(t),'medium',()=>min);let t=performance.now();g.tick(t);
  for(let i=0;i<200;i++){t+=50;g.tick(t)}assert.deepEqual(out,[]);min=true;for(let i=0;i<200;i++){t+=50;g.tick(t)}assert.deepEqual(out,['low']);
  assert.equal(TIERS.low.charShadows,false);
});
