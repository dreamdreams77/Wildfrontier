import * as THREE from 'three';
import { blobGeo, xform, merge } from './meshkit.js';
import { mats } from './materials.js';
import { rng } from './noise.js';

// Rock outcrops and escarpments: buttresses of chiselled clay standing shoulder to shoulder. Each one is a many-sided
// column cut into strata, with worn ledges between them, a pale sunlit band near the top and turf rolling over the edge.
const C=h=>{const c=new THREE.Color(h);return [c.r,c.g,c.b]};
const STRATA=['#b9a182','#d8c19c','#c4ab8a','#e2cfac','#cdb591','#b7a488'].map(h=>C(h).map((c,i)=>c*[1.75,1.85,2.05][i]))   // lifted: the rock texture multiplies these down;
const scaleC=(c,k)=>c.map(x=>x*k);

function buttress(rx,h,rz,{seed,moss,layers}){
 const r=rng(seed*97+5),sides=9,ang=[],rad=[];
 for(let i=0;i<sides;i++){ang.push((i+(r()-.5)*.55)/sides*Math.PI*2);rad.push(.86+r()*.24)}
 const lean=[(r()-.5)*.12,(r()-.5)*.1],rows=[];let y=-.25,shrink=1.04;const ledge=()=>.93+r()*.05,off=Math.floor(r()*6);
 for(let l=0;l<layers;l++){
  const dy=(h+.25)/layers*(.75+r()*.5),c=scaleC(STRATA[(l+off)%6],l===0?.72:.9+r()*.16),wob=()=>rad.map(v=>v*(.97+r()*.06));
  rows.push({y,s:shrink,w:wob(),c:scaleC(c,.86)},{y:y+dy*.82,s:shrink*.985,w:wob(),c},{y:y+dy*.96,s:shrink*.95,w:wob(),c:scaleC(c,1.1)});
  y+=dy;shrink*=ledge();
 }
 const pos=[],col=[],P=(q,i)=>[Math.cos(ang[i%sides])*rx*q.s*q.w[i%sides]+lean[0]*q.y,q.y,Math.sin(ang[i%sides])*rz*q.s*q.w[i%sides]+lean[1]*q.y];
 const tri=(a,b,c,k)=>{pos.push(...a,...b,...c);col.push(...k,...k,...k)};
 for(let q=0;q<rows.length-1;q++)for(let i=0;i<sides;i++){const A=rows[q],B=rows[q+1],k=scaleC(B.c,.94+((i*7+q*3)%5)*.03);tri(P(A,i),P(B,i),P(B,i+1),k);tri(P(A,i),P(B,i+1),P(A,i+1),k)}
 const t=rows[rows.length-1],mid=[lean[0]*t.y,t.y+.05,lean[1]*t.y];for(let i=0;i<sides;i++)tri(P(t,i),mid,P(t,i+1),t.c);
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));g.setAttribute('color',new THREE.Float32BufferAttribute(col,3));g.setIndex(pos.map((_,i)=>i).slice(0,pos.length/3));
 const uv=[];for(let i=0;i<pos.length;i+=3)uv.push((pos[i]+pos[i+2])*.22,pos[i+1]*.22);g.setAttribute('uv',new THREE.Float32BufferAttribute(uv,2));g.computeVertexNormals();
 const out=[g];
 if(moss){   // turf cap that sags over the rim in a few places
  const cap=blobGeo(rx*t.s*1.07,.2,rz*t.s*1.07,{seg:16,noise:.16,freq:2.4,seed,low:C('#7f8f4a'),high:C('#c4d27e'),squash:.2});out.push(xform(cap,{pos:[mid[0],t.y+.02,mid[2]]}));
  for(let i=0;i<3;i++){const a=r()*6.28;out.push(xform(blobGeo(.3+r()*.25,.24+r()*.16,.26,{seg:9,noise:.2,seed:seed+i,low:C('#74863f'),high:C('#b9c96f')}),{pos:[mid[0]+Math.cos(a)*rx*t.s*.92,t.y-.06,mid[2]+Math.sin(a)*rz*t.s*.92]}))}
 }
 return out;
}

// returns a list of world-space-ready geometries for one mass centred on x=z=0 with its base at y=0
export function cliffGeos({w,d,h,seed=1,moss=true}){
 const r=rng(seed*31+7),out=[],n=Math.max(2,Math.round(w/1.9));
 for(let i=0;i<n;i++){   // tallest in the middle, stepping down to the ends
  const f=n>1?i/(n-1)*2-1:0,hh=h*(1-.34*f*f)*(.86+r()*.26),rx=w/n*(.8+r()*.22),rz=d*.5*(.78+r()*.3);
  for(const g of buttress(rx,hh,rz,{seed:seed*13+i,moss,layers:Math.max(3,Math.round(hh/.85))}))out.push(xform(g,{pos:[f*w*.43+(r()-.5)*.3,0,(r()-.5)*d*.22]}));
  if(r()<.75){const s=.3+r()*.45;for(const g of buttress(s*1.2,s*1.1,s,{seed:seed*29+i,moss:false,layers:2}))out.push(xform(g,{pos:[f*w*.45+(r()-.5),0,d*.5+(r()-.2)*.5],rot:[0,r()*3,0]}))}
 }
 return out;
}
export function cliffMesh(list){
 const m=new THREE.Mesh(merge(list),mats.rock());m.castShadow=true;m.receiveShadow=true;return m;
}
// place a mass's geometries into a parent frame
export const placed=(geos,{x=0,y=0,z=0,rotY=0})=>geos.map(g=>xform(g,{pos:[x,y,z],rot:[0,rotY,0]}));

// Flowing water sheet: streaks fall down the ribbon, foam where it lands. `time` is shared with the other water.
export function fallMaterial(time){
 const m=new THREE.MeshStandardMaterial({color:'#c6e6ec',roughness:.12,metalness:.05,transparent:true,opacity:.92,emissive:'#6fa2ae',emissiveIntensity:.14,depthWrite:false,side:THREE.DoubleSide});
 m.onBeforeCompile=sh=>{
  sh.uniforms.uT=time;
  sh.vertexShader=sh.vertexShader.replace('#include <common>','#include <common>\nvarying vec3 vK;varying vec2 vR;').replace('#include <begin_vertex>','#include <begin_vertex>\nvK=(modelMatrix*vec4(transformed,1.)).xyz;vR=uv;');
  sh.fragmentShader=sh.fragmentShader.replace('#include <common>',`#include <common>
   varying vec3 vK;varying vec2 vR;uniform float uT;float wh(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
   float wn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(wh(i),wh(i+vec2(1,0)),f.x),mix(wh(i+vec2(0,1)),wh(i+vec2(1,1)),f.x),f.y);}`)
   .replace('#include <color_fragment>',`#include <color_fragment>
   float s1=wn(vec2(vR.x*9.,vK.y*1.3+uT*3.6)),s2=wn(vec2(vR.x*19.+3.,vK.y*2.1+uT*5.2));
   float streak=smoothstep(.42,.85,s1*.6+s2*.5);
   float edge=smoothstep(0.,.2,vR.x+(s2-.5)*.16)*smoothstep(1.,.8,vR.x+(s1-.5)*.16);
   float foam=smoothstep(.9,0.,vK.y);
   diffuseColor.rgb=mix(diffuseColor.rgb*.82,vec3(1.),clamp(streak*.8+foam*.6,0.,1.));
   diffuseColor.a*=(.7+.28*streak)*edge;`);
 };
 m.customProgramCacheKey=()=>'cliff-fall';
 return m;
}
// Water sheet following a polyline of [x,y,z] points: smoothed, bowed outward across its width, spreading as it falls.
export function ribbonGeo(path,width,cols=8,rows=22){
 const pos=[],uv=[],idx=[],curve=new THREE.CatmullRomCurve3(path.map(p=>new THREE.Vector3(...p)),false,'catmullrom',.3);
 for(let i=0;i<=rows;i++){const k=i/rows,p=curve.getPoint(k),w=width*(.82+.36*k);
  for(let j=0;j<=cols;j++){const u=j/cols,e=u*2-1;pos.push(p.x+e*w/2+Math.sin(k*9+j)*.03,p.y,p.z+(1-e*e)*.28+Math.sin(j*2.1)*.05);uv.push(u,k)}}
 for(let i=0;i<rows;i++)for(let j=0;j<cols;j++){const a=i*(cols+1)+j,b=a+cols+1;idx.push(a,b,a+1,a+1,b,b+1)}
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));g.setAttribute('uv',new THREE.Float32BufferAttribute(uv,2));g.setIndex(idx);g.computeVertexNormals();return g;
}
