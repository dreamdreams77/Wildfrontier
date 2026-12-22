import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { loft, blobGeo, lathe, xform, paintColor } from './meshkit.js';
import { mats, addWind } from './materials.js';
import { rng } from './noise.js';

// Hand-built vegetation. Trees are bark-textured lofted trunks and branches plus displaced, painted leaf clumps,
// merged so each tree is two draw calls. Grass and flowers are wind-animated instances.
const C=h=>{const c=new THREE.Color(h);return [c.r,c.g,c.b]};
const mixc=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t];
function mergeAll(list){
 list=list.filter(Boolean).map(g=>{if(!g.attributes.uv)g.setAttribute('uv',new THREE.Float32BufferAttribute(new Float32Array(g.attributes.position.count*2),2));if(!g.attributes.color)paintColor(g,[1,1,1]);return g});
 return list.length?mergeGeometries(list,false):new THREE.BufferGeometry();
}
const mesh=(geo,mat,shadow=true)=>{const m=new THREE.Mesh(geo,mat);m.castShadow=shadow;m.receiveShadow=true;return m};
const barkColor=({t})=>{const k=.75+.25*Math.sin(t*9);return [k,k*.97,k*.94]};

// ---- clay kit: rolled balls of leaf clay, and trunks scored with a modelling tool ----
const LEAF={wood:['#5f7a3c','#74893f','#87994a','#456b46','#3a6350','#527a52'],pine:['#3d6b5c','#4b7a66'],dry:['#93994d','#aeb061','#7f8b48','#c0b96c']};
const LEAF_C=Object.fromEntries(Object.entries(LEAF).map(([k,l])=>[k,l.map(C)]));
const ballGeo=new Map();
function ball(out,[x,y,z],rad,col,{seg=9,centre=null,R=1,flat=.92,r=Math.random}={}){
 const v=(r()*4)|0,key=seg+':'+v;if(!ballGeo.has(key))ballGeo.set(key,blobGeo(1,1,1,{seg,noise:.13,freq:1.7,seed:v*9+2}));
 const g=ballGeo.get(key).clone(),p=g.attributes.position,c=g.attributes.color,a=r()*6.28,ca=Math.cos(a),sa=Math.sin(a),n=g.attributes.normal;
 for(let i=0;i<p.count;i++){
  const px=p.getX(i),py=p.getY(i)*flat,pz=p.getZ(i),nx=n.getX(i),nz=n.getZ(i);const wx=x+(px*ca-pz*sa)*rad,wy=y+py*rad,wz=z+(px*sa+pz*ca)*rad;
  p.setXYZ(i,wx,wy,wz);n.setXYZ(i,nx*ca-nz*sa,n.getY(i),nx*sa+nz*ca);
  // creases between neighbouring balls fall into shade, tops catch the light
  let k=.86+.2*py;if(centre){const d=Math.hypot(wx-centre[0],wy-centre[1],wz-centre[2])/R;k*=Math.min(1.08,Math.max(.3,.3+(d-.62)*1.9))}else k*=.62+.38*Math.min(1,(py+1)*.8);
  c.setXYZ(i,col[0]*k,col[1]*k,col[2]*k);
 }
 out.push(g);
}
// a crown: balls packed over an egg-shaped shell, with a dark core so no sky shows through
function crown(out,[x,y,z],R,n,{seg,palette,r,h=.82}){
 ball(out,[x,y,z],R*.8,mixc(palette[3%palette.length],[0,0,0],.55),{seg:7,flat:h,r});
 const tone=r();
 for(let i=0;i<n;i++){
  const t=(i+.5)/n,yy=1-t*1.72,q=Math.sqrt(Math.max(0,1-yy*yy)),a=i*2.39996+r()*.5,s=R*(.36+r()*.2)*(n<9?1.18:1);
  const pick=palette[((r()*.75+tone*.25)*palette.length)|0],cx=x+Math.cos(a)*q*R*.8,cy=y+yy*R*.8*h,cz=z+Math.sin(a)*q*R*.8;
  ball(out,[cx,cy,cz],s,mixc(pick,palette[2%palette.length],yy>.4?.25:0),{seg,centre:[x,y,z],R:R*1.08,r});
 }
}
// score a lofted trunk: long wandering grooves, buttressed foot, darker clay down in the cuts
const BARK_LO=C('#3f2a22'),BARK_HI=C('#876350');
function gnarl(g,{ridges=6,foot=0,seed=1,deep=.13,lo=BARK_LO,hi=BARK_HI}={}){
 const p=g.attributes.position,n=g.attributes.normal,c=g.attributes.color,u=g.attributes.uv;
 for(let i=0;i<p.count;i++){
  const x=p.getX(i),y=p.getY(i),z=p.getZ(i),a=u.getX(i)*Math.PI*2,rad=Math.max(.02,Math.hypot(n.getX(i),n.getZ(i)));
  const w=1-2*Math.abs(Math.sin((a*ridges+Math.sin(y*1.7+seed)*1.3+seed)/2)),w2=Math.sin(a*(ridges*2+1)-y*2.3+seed*3);
  const f=foot?Math.exp(-Math.max(0,y)*2.6)*foot*Math.max(0,.35+.65*Math.cos(a*5+seed)):0;
  const s=u.getY(i)>.97?0:deep*(w*.6+w2*.3)*.32+f;p.setXYZ(i,x+n.getX(i)/rad*s*rad,y,z+n.getZ(i)/rad*s*rad);
  const t=Math.min(1,Math.max(0,.5+w*.34+w2*.2)),ground=.62+.38*Math.min(1,y*1.6+.2),q=mixc(lo,hi,t);c.setXYZ(i,q[0]*ground,q[1]*ground,q[2]*ground);
 }
 g.computeVertexNormals();return g;
}

// ---- trees ----
export function makeOak(seed=1,{scale=1,detail=1}={}){
 const r=rng(seed*977+13),g=new THREE.Group(),hiD=detail>.7,seg=hiD?9:7,trunk=[],leaves=[],palette=LEAF_C.wood;
 const h=2.5+r()*.6,lean=(r()-.5)*.6,top=[lean,h,0];
 trunk.push(gnarl(loft([{p:[0,-.05,0],rx:.6},{p:[lean*.1,h*.22,0],rx:.42},{p:[lean*.45,h*.6,lean*.2],rx:.33},{p:top,rx:.3}],{radial:hiD?20:11,rings:hiD?16:8,cap0:0,cap1:2,color:barkColor}),{foot:.55,seed,deep:.38}));
 const nb=3+((r()*2)|0),spin=r()*6;
 for(let i=0;i<nb;i++){
  const a=spin+i/nb*Math.PI*2+(r()-.5)*.5,reach=1.15+r()*.45,ty=h+.75+r()*.55,cx=lean+Math.cos(a)*reach,cz=Math.sin(a)*reach;
  trunk.push(gnarl(loft([{p:[lean*.8,h*.72,0],rx:.24},{p:[lean+Math.cos(a)*reach*.42,h+.15,Math.sin(a)*reach*.42],rx:.17},{p:[cx,ty,cz],rx:.1}],{radial:hiD?9:6,rings:hiD?8:4,cap0:0,cap1:1,color:barkColor}),{ridges:4,seed:seed+i,deep:.12}));
  crown(leaves,[cx*1.08,ty+.45,cz*1.08],1+r()*.3,hiD?13:7,{seg,palette,r});
 }
 crown(leaves,[lean,h+2,0],1.3+r()*.25,hiD?16:8,{seg,palette,r});
 const T=mesh(mergeAll(trunk),mats.plain()),Lf=mesh(mergeAll(leaves),mats.leaf());g.add(T,Lf);g.scale.setScalar(scale);g.userData.leaves=Lf;
 return g;
}
export function makePine(seed=1,scale=1){
 const r=rng(seed*53+7);const g=new THREE.Group();const h=4+r()*1.8;
 const trunk=gnarl(loft([{p:[0,0,0],rx:.36},{p:[0,h*.4,0],rx:.22},{p:[0,h,0],rx:.06}],{radial:10,rings:8,cap0:0,cap1:1,color:barkColor}),{foot:.25,seed,deep:.15});
 const tiers=[],[lo,hi]=LEAF_C.pine.map(c=>mixc(c,C('#7d9a58'),r()*.25));
 for(let i=0;i<6;i++){   // plump drooping skirts with a scalloped hem, each tucked under the one above
  const y=h*(.2+i*.135),rad=(1.3-i*.18)*(.92+r()*.16),tall=.95-i*.05,ph=r()*6,lobes=7-(i>>1);
  const cone=lathe([[0,.1],[rad*.55,.02],[rad*.93,-.13],[rad,-.02],[rad*.8,.2],[rad*.46,tall*.62],[rad*.16,tall],[0,tall*1.12]],{seg:20,color:()=>[1,1,1]});
  const p=cone.attributes.position,col=[];for(let j=0;j<p.count;j++){const x=p.getX(j),yy=p.getY(j),z=p.getZ(j),q=Math.hypot(x,z)/rad,sc=Math.cos(Math.atan2(z,x)*lobes+ph);p.setXYZ(j,x*(1+sc*.09*q),yy-sc*.07*q*q,z*(1+sc*.09*q));const t=Math.min(1,Math.max(0,(yy+.13)/tall));const under=yy<=.1&&q<.95;col.push(...(under?mixc(lo,[0,0,0],.55):mixc(mixc(lo,[0,0,0],Math.min(1,t*1.1)*.42),hi,Math.max(0,.8-t*.7+sc*.15*q))))}
  cone.setAttribute('color',new THREE.Float32BufferAttribute(col,3));cone.computeVertexNormals();tiers.push(xform(cone,{pos:[0,y,0],rot:[(r()-.5)*.07,0,(r()-.5)*.07]}))}
 g.add(mesh(mergeAll([trunk]),mats.plain()),mesh(mergeAll(tiers),mats.leaf()));g.scale.setScalar(scale);return g;
}
// Umbrella thorn: a forked trunk whose limbs fan out and carry a wide crown of many small, puffy clay clumps in two
// loose storeys, so the top reads as a parasol of leaves with sky between the branches.
export function makeAcacia(seed=1,scale=1){
 const r=rng(seed*211+5);const g=new THREE.Group();const h=2.5+r()*.5,lean=(r()-.5)*.7,fork=h*.52,lv=[];
 const DRY=[C('#5a4030'),C('#a37d5c')],scored=(g,o)=>gnarl(g,{lo:DRY[0],hi:DRY[1],...o});
 const parts=[scored(loft([{p:[0,-.05,0],rx:.36},{p:[lean*.1,.25,0],rx:.25},{p:[lean*.3,fork,0],rx:.2}],{radial:12,rings:9,cap0:0,cap1:2,color:barkColor}),{foot:.3,seed,deep:.16})];
 const nb=5+((r()*2)|0);
 const clump=(x,y,z,s)=>{const pick=LEAF_C.dry[(r()*4)|0];ball(lv,[x,y,z],s,pick,{seg:9,flat:.5+r()*.1,r});for(let k=0;k<2;k++){const a=r()*6.28;ball(lv,[x+Math.cos(a)*s*.7,y+(r()-.2)*s*.3,z+Math.sin(a)*s*.7],s*(.45+r()*.2),LEAF_C.dry[(r()*4)|0],{seg:7,flat:.6,r})}};
 for(let b=0;b<nb;b++){
  const a=b/nb*Math.PI*2+r()*.5,reach=1.15+r()*.75,tx=lean*.4+Math.cos(a)*reach,tz=Math.sin(a)*reach,ty=h+.05+r()*.35;
  parts.push(scored(loft([{p:[lean*.28,fork-.12,0],rx:.12},{p:[lean*.3+Math.cos(a)*reach*.38,fork+(ty-fork)*.55,Math.sin(a)*reach*.38],rx:.085},{p:[tx*.82,ty-.12,tz*.82],rx:.055},{p:[tx,ty,tz],rx:.03}],{radial:7,rings:7,cap0:0,cap1:1,color:barkColor}),{ridges:3,seed:seed+b,deep:.06}));
  clump(tx,ty+.12,tz,.62+r()*.16);
  for(const q of [-.55,.5])clump(tx*.86+Math.cos(a+1.57)*q,ty+.16+r()*.14,tz*.86+Math.sin(a+1.57)*q,.46+r()*.16);
  if(b%2===0)clump(tx*.45,ty+.38+r()*.12,tz*.45,.6+r()*.14);
 }
 clump(lean*.4,h+.66,0,.72);
 g.add(mesh(mergeAll(parts),mats.plain()),mesh(mergeAll(lv),mats.leafDry()));g.scale.setScalar(scale);return g;
}
export function makeBaobab(scale=1){
 const g=new THREE.Group(),rb=rng(17);
 const pale={lo:C('#7a5c48'),hi:C('#b99a7c')};const trunk=gnarl(loft([{p:[0,0,0],rx:1.5},{p:[0,.8,0],rx:1.1},{p:[0,2.6,0],rx:1.0},{p:[0,3.8,0],rx:1.3}],{radial:26,rings:22,cap0:0,cap1:2,color:barkColor}),{ridges:8,foot:.7,seed:3,deep:.4,...pale});
 const br=[],lv=[];for(let i=0;i<7;i++){const a=i/7*Math.PI*2;br.push(gnarl(loft([{p:[Math.cos(a)*.7,3.7,Math.sin(a)*.7],rx:.28},{p:[Math.cos(a)*1.5,4.5,Math.sin(a)*1.5],rx:.17},{p:[Math.cos(a)*2.4,5.3,Math.sin(a)*2.4],rx:.08}],{radial:8,rings:8,cap0:0,cap1:2,color:barkColor}),{ridges:3,seed:i,deep:.1,...pale}));
  for(let k=0;k<4;k++)ball(lv,[Math.cos(a)*2.6+(k?Math.cos(k*2.1+a)*.6:0),5.5+(k?0:.12),Math.sin(a)*2.6+(k?Math.sin(k*2.1+a)*.6:0)],k?.5:.75,LEAF_C.dry[(i+k)%4],{seg:8,flat:.55,r:rb})}
 g.add(mesh(mergeAll([trunk,...br]),mats.plain()),mesh(mergeAll(lv),mats.leafDry()));g.scale.setScalar(scale);return g;
}
export function makeBush(seed=1,{berries=false,scale=1}={}){
 const r=rng(seed*131+3);const g=new THREE.Group();const lv=[];
 // one pressed dome with smaller balls tucked round its foot, in its own mix of greens
 const pal=LEAF_C.wood,own=(r()*6)|0;ball(lv,[0,.28,0],.62+r()*.12,pal[own],{seg:12,flat:.85,r});
 for(let i=0;i<5;i++){const a=i*1.26+r()*.5,s=.24+r()*.2;ball(lv,[Math.cos(a)*.58,s*.55+(i%2)*.16,Math.sin(a)*.58],s,pal[(own+1+(i%3))%6],{seg:8,r})}
 g.add(mesh(mergeAll(lv),mats.leaf()));
 if(berries){const b=[];for(let i=0;i<14;i++){const s=blobGeo(.05,.05,.05,{seg:6,low:C('#5a1f2a'),high:C('#a8384a')});b.push(xform(s,{pos:[(r()-.5)*.9,.35+r()*.5,(r()-.5)*.9]}))}g.add(mesh(mergeAll(b),mats.plain(),false))}
 g.scale.setScalar(scale);return g;
}
// Moss mound: a wide thumb-pressed hummock for banks and tree feet.
export function makeMound(seed=1,size=1){
 const r=rng(seed*71+5),lv=[],pal=LEAF_C.wood,own=(r()*6)|0,g=new THREE.Group();
 ball(lv,[0,0,0],size,pal[own],{seg:14,flat:.5+r()*.16,r});
 for(let i=0;i<3;i++){const a=r()*6.28,s=size*(.3+r()*.25);ball(lv,[Math.cos(a)*size*.85,0,Math.sin(a)*size*.85],s,pal[(own+1+i)%6],{seg:9,flat:.7,r})}
 g.add(mesh(mergeAll(lv),mats.leaf()));return g;
}
export function makeBamboo(seed=1,scale=1){
 const r=rng(seed*41+9);const stalks=[],leaves=[];
 for(let i=0;i<9;i++){const a=i*2.4+r(),rad=.1+(i%3)*.2,h=3+r()*1.6,bx=Math.cos(a)*rad,bz=Math.sin(a)*rad,lean=(r()-.5)*.3;
  stalks.push(loft([{p:[bx,0,bz],rx:.055},{p:[bx+lean*.5,h*.5,bz],rx:.05},{p:[bx+lean,h,bz+lean*.3],rx:.035}],{radial:7,rings:11,cap0:1,cap1:1,color:({t})=>{const n=Math.abs(Math.sin(t*h*1.3*Math.PI));return mixc(C('#7f944e'),C('#bfc587'),n>.92?1:.0)}}));
  for(let k=0;k<5;k++){const lf=blobGeo(.3,.025,.07,{seg:6,low:C('#56753a'),high:C('#8a9f52')});leaves.push(xform(lf,{pos:[bx+lean+Math.cos(k*1.3)*.2,h*(.65+k*.07),bz+Math.sin(k*1.3)*.2],rot:[0,k*1.3,-.5]}))}}
 const g=new THREE.Group();g.add(mesh(mergeAll(stalks),mats.plain()),mesh(mergeAll(leaves),mats.leaf()));g.scale.setScalar(scale);return g;
}
export function makeRock(seed=1,{size=1,mossy=true}={}){
 const r=rng(seed*17+1);const g=blobGeo(size*(.9+r()*.4),size*(.6+r()*.3),size*(.9+r()*.4),{seg:16,noise:.32,freq:1.6,seed,low:C('#6b625f'),high:C(['#b3a596','#a79fa6','#bda48e'][Math.abs(seed)%3]),squash:.5});
 // flatten the base so the rock sits in the ground
 const p=g.attributes.position;for(let i=0;i<p.count;i++)if(p.getY(i)<-size*.25)p.setY(i,-size*.25);g.computeVertexNormals();
 if(mossy){const c=g.attributes.color,m=C('#83904a');for(let i=0;i<p.count;i++){const k=Math.max(0,Math.min(1,(p.getY(i)/size-.42+.12*Math.sin(p.getX(i)/size*5+seed))*7));c.setXYZ(i,c.getX(i)+(m[0]-c.getX(i))*k,c.getY(i)+(m[1]-c.getY(i))*k,c.getZ(i)+(m[2]-c.getZ(i))*k)}}
 const m=mesh(g,mats.plain());m.rotation.y=r()*6;return m;
}
export function makeLog(seed=1,len=2.2){
 const r=rng(seed*7+2);const g=new THREE.Group();const rr=.2+r()*.1;
 const body=gnarl(loft([{p:[-len/2,rr,0],rx:rr},{p:[0,rr*1.03,(r()-.5)*.1],rx:rr*.95},{p:[len/2,rr,0],rx:rr*.9}],{radial:14,rings:8,cap0:1,cap1:1,color:barkColor}),{ridges:5,seed,deep:.08});
 const rings=[];for(const s of [-1,1]){const d=lathe([[0,0],[rr*.88,0],[rr*.9,.02]],{seg:12,color:()=>C('#c9a878')});rings.push(xform(d,{pos:[s*(len/2+.01),rr,0],rot:[0,0,s*Math.PI/2]}))}
 const m=[];for(let i=0;i<3;i++){const cap=lathe([[0,0],[.05,.01],[.04,.05],[.01,.07],[0,.07]],{seg:8,color:()=>C(i%2?'#b66f54':'#d9b88a')});m.push(xform(cap,{pos:[(r()-.5)*len*.6,rr*1.55,(r()-.5)*.1]}))}
 g.add(mesh(mergeAll([body,...rings]),mats.plain()),mesh(mergeAll(m),mats.plain(),false));g.rotation.y=r()*6;return g;
}

// ---- wind-animated instanced grass / flowers / reeds ----
let _grassGeo=null;
function grassTuftGeo(){
 // clay grass: three fat, rounded leaves pinched from one lump, with normals bent outward so they look puffy
 if(_grassGeo)return _grassGeo;
 const r=rng(5),pos=[],nrm=[],col=[],idx=[];
 for(let b=0;b<3;b++){
  const a=b/3*Math.PI*2+r()*.6,h=.2+r()*.14,w=.085+r()*.03,bend=.08+r()*.1;
  const dx=Math.cos(a),dz=Math.sin(a),sx=Math.cos(a+Math.PI/2),sz=Math.sin(a+Math.PI/2);const base=pos.length/3;const segs=3;
  for(let i=0;i<=segs;i++){
   const t=i/segs,wd=w*Math.sin(Math.PI*(.18+t*.82))*(1-t*.35),yy=h*t,off=bend*t*t*h*3;
   for(const s of [-1,1]){
    pos.push(dx*off+sx*wd*s,yy,dz*off+sz*wd*s);
    const nx=dx*.55+sx*s*.6,ny=.55,nz=dz*.55+sz*s*.6,l=Math.hypot(nx,ny,nz);nrm.push(nx/l,ny/l,nz/l);
    const k=.62+.38*t;col.push(k,k,k);
   }
  }
  for(let i=0;i<segs;i++){const q=base+i*2;idx.push(q,q+1,q+2,q+1,q+3,q+2)}
 }
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(nrm,3));g.setAttribute('color',new THREE.Float32BufferAttribute(col,3));g.setIndex(idx);
 _grassGeo=g;return g;
}
export function makeGrass(positions,{palette=['#4d7a35','#86b04c'],height=1,quality=1}={}){
 const n=Math.max(1,Math.round(positions.length*quality));
 const geo=grassTuftGeo();
 const mat=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.9,side:THREE.DoubleSide});
 addWind(mat,{amp:.35,freq:1.9,heightRef:.7});
 const im=new THREE.InstancedMesh(geo,mat,n);im.castShadow=false;im.receiveShadow=true;
 const m=new THREE.Matrix4(),q=new THREE.Quaternion(),s=new THREE.Vector3(),pcol=[new THREE.Color(palette[0]),new THREE.Color(palette[1])];const r=rng(99);const c=new THREE.Color();
 for(let i=0;i<n;i++){const p=positions[i];q.setFromEuler(new THREE.Euler(0,r()*6.28,0));const sc=(.7+r()*.7)*height;s.set(sc,sc*(.8+r()*.5),sc);m.compose(new THREE.Vector3(p[0],p[1]||0,p[2]),q,s);im.setMatrixAt(i,m);c.copy(pcol[0]).lerp(pcol[1],r());im.setColorAt(i,c)}
 im.instanceMatrix.needsUpdate=true;if(im.instanceColor)im.instanceColor.needsUpdate=true;im.frustumCulled=false;return im;
}
export function makeFlowers(positions,{colors=['#8f6fb8','#a98ac8','#d9a0a8','#ece0c4'],quality=1}={}){
 const n=Math.max(1,Math.round(positions.length*quality));
 const stem=new THREE.CylinderGeometry(.014,.018,.26,5);stem.translate(0,.13,0);paintColor(stem,C('#5f7a42'));
 // five fat petals pressed round a yellow button
 const petals=[];for(let i=0;i<5;i++){const p=new THREE.SphereGeometry(1,6,4);p.scale(.075,.02,.052);p.translate(.082,.012,0);p.rotateY(i*1.2566);p.rotateX(.35);p.translate(0,.28,0);petals.push(paintColor(p,[1,1,1]))}
 const core=new THREE.SphereGeometry(.036,7,5);core.translate(0,.3,.012);paintColor(core,C('#e0b040'));
 const geo=mergeGeometries([stem,...petals,core].map(g=>{g.deleteAttribute('uv');return g}),false);
 const mat=new THREE.MeshStandardMaterial({vertexColors:true,roughness:.8,side:THREE.DoubleSide});addWind(mat,{amp:.25,freq:1.7,heightRef:.4});
 const im=new THREE.InstancedMesh(geo,mat,n);const m=new THREE.Matrix4(),q=new THREE.Quaternion(),s=new THREE.Vector3();const r=rng(77);const c=new THREE.Color();
 for(let i=0;i<n;i++){const p=positions[i];q.setFromEuler(new THREE.Euler(0,r()*6.28,0));const sc=.8+r()*.7;s.set(sc,sc*(.8+r()*.5),sc);m.compose(new THREE.Vector3(p[0],0,p[2]),q,s);im.setMatrixAt(i,m);c.set(colors[(r()*colors.length)|0]);im.setColorAt(i,c)}
 im.frustumCulled=false;return im;
}
export function makeFern(seed=1,scale=1){   // a rosette of thick tongue-shaped leaves
 const r=rng(seed*23+4),parts=[],teal=r()<.5,lo=C(teal?'#2f5f50':'#4f6638'),hi=C(teal?'#5c8f74':'#93a35c'),n=6+((r()*3)|0);
 for(let i=0;i<n;i++){const a=i/n*Math.PI*2+r()*.4,len=.42+r()*.3,ca=Math.cos(a),sa=Math.sin(a);
  parts.push(loft([{p:[ca*.03,.02,sa*.03],rx:.03,ry:.02},{p:[ca*len*.4,len*.62,sa*len*.4],rx:.1,ry:.022},{p:[ca*len*.85,len*.95,sa*len*.85],rx:.085,ry:.018},{p:[ca*len*1.2,len*.88,sa*len*1.2],rx:.015,ry:.01}],{radial:6,rings:6,cap0:1,cap1:1,color:({t,side})=>mixc(lo,hi,t*.7+side*.3)}))}
 const g=new THREE.Group();g.add(mesh(mergeAll(parts),mats.leaf(),false));g.scale.setScalar(scale);return g;
}
export function makeMushroom(seed=1){
 const r=rng(seed);const cap=lathe([[0,.08],[.04,.075],[.075,.045],[.08,.02],[.06,.012],[0,.015]],{seg:10,color:()=>C(r()>.5?'#b66f54':'#d9a070')});const stem=lathe([[.015,0],[.02,.05],[.014,.09]],{seg:8,color:()=>C('#e8dcc0')});
 return mesh(mergeAll([stem,xform(cap,{pos:[0,.05,0]})]),mats.plain(),false);
}
let reedMat=null;   // one material for every clump, so whole beds merge into a single mesh
export function makeReeds(seed=1,count=8){
 const r=rng(seed);const parts=[];
 for(let i=0;i<count;i++){const a=r()*6.28,rad=r()*.25,h=.9+r()*.8,x=Math.cos(a)*rad,z=Math.sin(a)*rad,lean=(r()-.5)*.3;
  parts.push(loft([{p:[x,0,z],rx:.012},{p:[x+lean*.4,h*.6,z],rx:.01},{p:[x+lean,h,z+lean*.3],rx:.004}],{radial:4,rings:8,cap0:1,cap1:1,color:({t})=>mixc(C('#5a7a3a'),C('#a8b86a'),t)}));
  if(i%3===0)parts.push(xform(blobGeo(.025,.12,.025,{seg:6,low:C('#6a4a2a'),high:C('#9a7040')}),{pos:[x+lean,h+.05,z+lean*.3]}))}
 const m=mesh(mergeAll(parts),reedMat||(reedMat=addWind(new THREE.MeshStandardMaterial({vertexColors:true,roughness:.85}),{amp:.12,freq:1.4,heightRef:1.6})),false);return m;
}
export function makeWillow(_seed=1,scale=1){   // every willow is the same shape; the seed is accepted for symmetry with the other plant makers
 const g=new THREE.Group();
 const trunk=loft([{p:[0,0,0],rx:.07},{p:[.05,.5,0],rx:.05},{p:[.12,1.1,0],rx:.03}],{radial:6,rings:8,cap0:1,cap1:1,color:barkColor});
 const lv=[];for(let i=0;i<5;i++){const a=i*1.3;lv.push(xform(blobGeo(.28,.45,.28,{seg:8,noise:.2,seed:i,low:C('#4a6a48'),high:C('#8a9f5c')}),{pos:[Math.cos(a)*.22+.1,.95-i*.04,Math.sin(a)*.22]}))}
 g.add(mesh(mergeAll([gnarl(trunk,{ridges:3,deep:.03})]),mats.plain(),false),mesh(mergeAll(lv),mats.leaf(),false));g.scale.setScalar(scale);return g;
}
// Merge many copies of a built group's meshes into one mesh per material (huge draw-call saving for dressing).
export function scatterMerged(buildFn,transforms){
 const byMat=new Map();
 transforms.forEach((t,i)=>{const obj=buildFn(i);obj.position.set(t[0],t[1]||0,t[2]);obj.rotation.y=t[3]||0;obj.scale.multiplyScalar(t[4]||1);obj.updateMatrixWorld(true);
  obj.traverse(o=>{if(!o.isMesh)return;const g=o.geometry.clone();g.applyMatrix4(o.matrixWorld);if(!byMat.has(o.material))byMat.set(o.material,[]);byMat.get(o.material).push(g)})});
 const grp=new THREE.Group();
 for(const [m,list] of byMat){const geo=mergeAll(list);const me=mesh(geo,m);grp.add(me)}
 return grp;
}
// Little moss cushions pressed into the forest floor: one instanced draw call.
export function makeCushions(positions){
 const r=rng(58),geo=new THREE.SphereGeometry(1,9,6),im=new THREE.InstancedMesh(geo,new THREE.MeshStandardMaterial({roughness:.95}),Math.max(1,positions.length));
 const m=new THREE.Matrix4(),q=new THREE.Quaternion(),c=new THREE.Color(),up=new THREE.Vector3(0,1,0);
 positions.forEach(([x,z],i)=>{const s=.12+r()*r()*.42;q.setFromAxisAngle(up,r()*6);m.compose(new THREE.Vector3(x,0,z),q,new THREE.Vector3(s*(1+r()*.4),s*(.34+r()*.2),s));im.setMatrixAt(i,m);im.setColorAt(i,c.set(LEAF.wood[(r()*6)|0]).multiplyScalar(.85+r()*.25))});
 im.receiveShadow=true;im.frustumCulled=false;im.name='cushions';return im;
}
