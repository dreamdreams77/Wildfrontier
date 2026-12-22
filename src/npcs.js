import * as THREE from 'three';
import { makeRole, makeVisitor } from './art/human.js';
import { clearance, steer, pushOut } from './steer.js';

// Staff and visitor figures. These are fully rigged people (see art/human.js): positions and tasks are simulated in
// operations.js, and the figures here only render and animate them.
export function createStaffLayer(scene){
 const figures=new Map();
 function sync(list,dt){
  const live=new Set();
  for(const m of list){
   live.add(m.id);let f=figures.get(m.id);
   if(!f){f=makeRole(m.role);f.position.set(m.x,0,m.z);scene.add(f);figures.set(m.id,f)}
   f.position.x+=(m.x-f.position.x)*Math.min(1,dt*10);f.position.z+=(m.z-f.position.z)*Math.min(1,dt*10);
   const dh=Math.atan2(Math.sin(m.heading-f.rotation.y),Math.cos(m.heading-f.rotation.y));f.rotation.y+=dh*Math.min(1,dt*8);
   const walking=m.state==='walk'||m.state==='return';
   const pose=m.state==='work'?(m.task&&m.task.kind==='talk'?'talk':'work'):null;
   if(f.userData.inView!==false)f.userData.rig.update(dt,{moving:walking,pose,speedScale:1+(m.skill-1)*.08});
  }
  for(const [id,f] of figures)if(!live.has(id)){scene.remove(f);figures.delete(id)}
 }
 return {sync,figures};
}

// The visitors' loop through the savanna: in at the gate, past the deck, round to the waterhole and back by the rocks.
export const PATH=[[17.7,.6],[20.5,2.2],[22.6,4.4],[22.4,7.4],[23.4,10.4],[27,11],[24,11.6],[21.4,9.2],[18.9,6.9],[19,3.4],[17.9,-2],[20.2,-4.2],[23,-5.6]];
const STOPS=new Set([5,12]),FENCE=17.6;
const spot=(x,z,r,half=0,h=0)=>({x,z,r,half,h});
// what stands along the loop: trunks, lanterns, the deck, and both pools (long ones lie east-west)
export const SCENERY=[...[[28,3],[27,-3],[22,-1],[29,13]].map(([x,z])=>spot(x,z,.35)),...[[17.6,2.4],[20.8,3.6],[23.6,4.9],[28.4,10.2],[28.8,4.2],[24.6,-3.6],[21.6,-1.4],[22.6,10.6],[19.4,6.2]].map(([x,z])=>spot(x,z,.22)),
 spot(26,4.8,1.45,.5,Math.PI/2),spot(25.5,8.2,1.5,.6,Math.PI/2),spot(31,7,3.1,1.1,Math.PI/2)];
// Which way to slip along an animal: off to the side when at its nose or tail, otherwise towards the nearer end.
function slipSide(o,c,q){
 const ax=Math.sin(o.h),az=Math.cos(o.h),along=c.nx*ax+c.nz*az,turn=c.nx*az-c.nz*ax;
 return (Math.abs(along)>.5?-along*turn:((q.x-o.x)*ax+(q.z-o.z)*az)*turn)<0?-1:1;
}
export function createCrowd(scene){
 const people=[];const root=new THREE.Group();scene.add(root);
 function spawn(i){
  const f=makeVisitor(i);const start=i%PATH.length;f.position.set(PATH[start][0],0,PATH[start][1]);root.add(f);
  return {f,target:(start+1)%PATH.length,speed:.85+(i%4)*.12,wait:0,pose:null,i,side:0,best:Infinity,stuck:0,fresh:true};
 }
 function setCount(n){
  n=Math.max(0,Math.min(14,Math.round(n)));
  while(people.length<n)people.push(spawn(people.length));
  while(people.length>n){const p=people.pop();root.remove(p.f)}
 }
 const next=p=>{p.target=(p.target+1)%PATH.length;p.best=Infinity;p.stuck=0;p.side=0};
 // bodies: the animals, as capsules (see steer.js)
 function update(dt,bodies=[]){
  const solid=bodies.length?[...SCENERY,...bodies]:SCENERY;
  for(const p of people){
   const q=p.f.position,x0=q.x,z0=q.z;let face=null;
   if(p.wait>0){p.wait-=dt;p.pose=p.i%2?'photo':'talk'}
   else{p.pose=null;const [tx,tz]=PATH[p.target],dx=tx-q.x,dz=tz-q.z,d=Math.hypot(dx,dz);
    // close enough also counts when an animal is standing on the spot itself
    if(d<.3||d<2.6&&bodies.some(o=>clearance(o,tx,tz).gap<0&&clearance(o,q.x,q.z).gap<.5)){if(STOPS.has(p.target)&&Math.random()<.5)p.wait=3+Math.random()*5;next(p)}
    else{
     if(d<p.best-.05){p.best=d;p.stuck=0}else if((p.stuck+=dt)>6)next(p);   // boxed in: head for the next stop instead
     else if(p.stuck>2.5&&!p.tried){p.side=-p.side;p.tried=true}
     if(p.stuck===0)p.tried=false;
     const v=steer(p,q.x,q.z,dx/d,dz/d,solid),s=Math.min(d,p.speed*dt);q.x+=v.x*s;q.z+=v.z*s;face=Math.atan2(v.x,v.z)}}
   pushOut(q,solid,p.fresh?Infinity:2.4*dt);p.fresh=false;   // step aside for a passing animal, but stay inside the fence
q.x=Math.max(FENCE,q.x);
   // squeezed between two animals, or against the fence: slip out sideways
   let tight=null,gap=-.02;for(const o of bodies){const c=clearance(o,q.x,q.z);if(c.gap<gap){gap=c.gap;tight={o,c}}}
   if(tight){p.slip=p.slip||slipSide(tight.o,tight.c,q);q.x=Math.max(FENCE,q.x-tight.c.nz*p.slip*2.4*dt);q.z+=tight.c.nx*p.slip*2.4*dt}else p.slip=0;
   const went=Math.hypot(q.x-x0,q.z-z0),moving=went>.25*dt;
   if(face!==null)p.f.rotation.y+=Math.atan2(Math.sin(face-p.f.rotation.y),Math.cos(face-p.f.rotation.y))*Math.min(1,dt*6);
   if(p.f.userData.inView!==false)p.f.userData.rig.update(dt,{moving,pose:moving?null:p.pose,speedScale:.8});
  }
 }
 return {setCount,update,people};
}
