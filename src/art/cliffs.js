import * as THREE from 'three';
import { blobGeo, xform, merge } from './meshkit.js';
import { mats } from './materials.js';
import { rng } from './noise.js';

// Rock outcrops and escarpments: buttresses of clay standing shoulder to shoulder. Each is a stack of soft, thumbed bands
// with a dark crease between them, pressed in where it bulged too far, and turf rolled over the top edge.
const C=h=>{const c=new THREE.Color(h);return [c.r,c.g,c.b]};
const BANDS=['#b28a6c','#c9a583','#a87f69','#d3b592','#bb9478','#9d8078'].map(C);
const scaleC=(c,k)=>c.map(x=>x*k);
const MOSS_LO=C('#6d7a3a'),MOSS_HI=C('#a5ae58');

function buttress(rx,h,rz,{seed,moss,layers}){
 const r=rng(seed*97+5),sides=12,rad=[],P=[],K=[],I=[];
 for(let i=0;i<sides;i++)rad.push(.9+r()*.2-(r()<.22?.13:0));   // a pinched-in groove here and there
 const lean=[(r()-.5)*.12,(r()-.5)*.1],off=Math.floor(r()*6);let y=-.25,shrink=1.04;
 const ring=(yy,s,c,w)=>{for(let i=0;i<=sides;i++){const a=i/sides*Math.PI*2,q=s*rad[i%sides]*w[i%sides];P.push(Math.cos(a)*rx*q+lean[0]*yy,yy+(w[(i+3)%sides]-1)*.7,Math.sin(a)*rz*q+lean[1]*yy);K.push(...c)}};
 for(let l=0;l<layers;l++){
  const dy=(h+.25)/layers*(.75+r()*.5),c=scaleC(BANDS[(l+off)%6],(l===0?.8:1)*(.94+r()*.12)),w=rad.map(()=>.97+r()*.06);
  ring(y,shrink*.9,scaleC(c,.5),w);ring(y+dy*.16,shrink*.995,scaleC(c,.9),w);ring(y+dy*.74,shrink*.985,c,w);ring(y+dy*.97,shrink*.9,scaleC(c,1.08),w);
  y+=dy;shrink*=.93+r()*.05;
 }
 const rows=layers*4,n=sides+1;for(let q=0;q<rows-1;q++)for(let i=0;i<sides;i++){const a=q*n+i,b=a+n;I.push(a,b,b+1,a,b+1,a+1)}
 const top=(rows-1)*n,mid=[lean[0]*y,y+.03,lean[1]*y],o=P.length/3;P.push(...mid);K.push(...K.slice(top*3,top*3+3));for(let i=0;i<sides;i++)I.push(top+i,o,top+i+1);
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.setAttribute('color',new THREE.Float32BufferAttribute(K,3));g.setIndex(I);g.computeVertexNormals();
 const N=g.attributes.normal;for(let q=0;q<rows;q++){const a=q*n,b=a+sides;for(const k of ['X','Y','Z']){const v=(N['get'+k](a)+N['get'+k](b))/2;N['set'+k](a,v);N['set'+k](b,v)}}
 const out=[g],s=shrink;
 if(moss){   // turf cap that sags over the rim in a few places
  out.push(xform(blobGeo(rx*s*1.1,.42,rz*s*1.12,{seg:14,noise:.14,freq:2.4,seed,low:MOSS_LO,high:MOSS_HI,squash:.2}),{pos:[mid[0],y,mid[2]]}));
  for(let i=0;i<3;i++){const a=r()*6.28;out.push(xform(blobGeo(.32+r()*.25,.26+r()*.18,.3,{seg:9,noise:.14,seed:seed+i,low:MOSS_LO,high:C(['#8f9c4a','#5f8a68','#b1b562'][i])}),{pos:[mid[0]+Math.cos(a)*rx*s*.95,y-.08,mid[2]+Math.sin(a)*rz*s*.95]}))}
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
 const m=new THREE.Mesh(merge(list),mats.plain());m.castShadow=true;m.receiveShadow=true;return m;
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
