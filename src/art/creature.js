import * as THREE from 'three';
import { stopMotionRig } from './clay.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import * as SkeletonUtils from 'three/addons/utils/SkeletonUtils.js';
import { soundNormals, loft, blobGeo, xform, Rig, autoSkin, bindRigid, V } from './meshkit.js';
import { bodyMaterial, limbMaterial, eyeMaterial } from './materials.js';
import { smooth } from './noise.js';
import { buildQuad } from './quad.js';
import { rgb, mix, shade, join, paint, animalEye } from './sculpt.js';
import { SPECS } from './creature-specs.js';

// Lofted, skinned, rigged animals. One generator per body plan (quadruped, bird, turtle); every species is data.
const lerpC=mix;
const dirOf=(up)=>V(0,up,1).normalize();
const cache=new Map();

// Barred owl: an upright egg of a body, a round head with a pale facial disc and big dark eyes, wings folded at the sides.
function buildOwl(spec){
 const k=spec.k*.34,P=(x,y,z)=>[x*k,y*k,z*k];
 const back=rgb(spec.coat.back),cream=rgb('#e9dcc2'),dark=rgb(spec.coat.dark),wingC=rgb(spec.wingColor),beakC=rgb(spec.beak.color);
 const rig=new Rig();rig.add('root',null,P(0,.42,0),P(0,.62,.02));rig.add('chest','root',P(0,.66,.02),P(0,.86,.03));rig.add('neck1','chest',P(0,.88,.03),P(0,.94,.03));rig.add('neck2','neck1',P(0,.94,.03),P(0,1.0,.03));rig.add('head','neck2',P(0,1.0,.03),P(0,1.3,.05));
 const parts=[];
 const body=loft([{p:P(0,.17,-.05),rx:.13*k,ry:.12*k},{p:P(0,.32,-.01),rx:.25*k,ry:.225*k},{p:P(0,.55,.02),rx:.285*k,ry:.25*k},{p:P(0,.78,.02),rx:.255*k,ry:.225*k},{p:P(0,.95,.02),rx:.2*k,ry:.19*k}],{radial:24,rings:34,cap0:3,cap1:2,planar:true});
 paint(body,(p,n)=>{const f=n.z/Math.hypot(n.x,n.z,.001),y=p.y/k,x=p.x/k;let c=mix(back,cream,smooth(-.05,.35,f));
  const streak=smooth(.55,.85,Math.sin(x*62+Math.sin(y*17)*.8))*smooth(-.1,.35,Math.sin(y*30+x*9));c=mix(c,back,streak*smooth(.1,.5,f)*smooth(.82,.7,y)*.85);
  c=mix(c,back,smooth(.15,.55,Math.sin(y*46))*smooth(.74,.82,y)*.8);c=mix(c,cream,smooth(.6,.9,Math.sin(y*34+Math.abs(x)*20))*smooth(.1,-.2,f)*.45);return c});
 autoSkin(body,[rig.seg('root'),rig.seg('chest'),rig.seg('neck1')],{pow:3,top:2});parts.push(body);
 // head: wide sphere, concentric disc rings, V between the eyes
 const hy=1.12,skull=blobGeo(.265*k,.225*k,.235*k,{seg:28}),dz=.05;
 paint(skull,(p,n)=>{const x=p.x/k,y=p.y/k,dx=Math.abs(x)-.1,d=Math.hypot(dx,y+.005);let c=mix(back,cream,smooth(.5,.85,Math.sin(y*60))*.35);if(n.z>.12){const disc=smooth(.185,.16,d)*smooth(.1,.3,n.z);let q=mix(cream,back,smooth(.35,.85,Math.sin(d*105))*.42);q=mix(q,cream,smooth(.045,.02,Math.abs(x)-Math.max(0,y)*.35)*.9);c=mix(c,dark,smooth(.215,.19,d)*smooth(.1,.25,n.z));c=mix(c,q,disc)}return c});
 const head=[skull.translate(0,hy*k,.03*k)];
 head.push(loft([{p:P(0,hy-.005,.255),rx:.03*k,ry:.03*k},{p:P(0,hy-.05,.305),rx:.024*k,ry:.026*k},{p:P(0,hy-.105,.29),rx:.006*k}],{radial:9,rings:9,cap0:2,cap1:1,planar:true,color:()=>beakC}));
 for(const g of head){bindRigid(g,rig.idx('head'));parts.push(g)}
 for(const s of [-1,1]){
  const id=s<0?'L':'R',w='wing'+id,sh=P(s*.235,.8,0),el=P(s*.3,.52,-.05),tp=P(s*.2,.14,-.17);
  rig.add(w,'root',sh,el);rig.add(w+'2',w,el,tp);
  const wg=loft([{p:sh,rx:.05*k,ry:.13*k},{p:el,rx:.055*k,ry:.17*k},{p:P(s*.27,.32,-.11),rx:.04*k,ry:.125*k},{p:tp,rx:.022*k,ry:.05*k}],{radial:14,rings:24,cap0:3,cap1:2,upRef:V(0,0,1)});
  paint(wg,p=>{const y=p.y/k,z=p.z/k;let c=wingC;c=mix(c,cream,smooth(.55,.85,Math.sin(y*36+z*10))*.6*smooth(.75,.6,y));return mix(c,dark,smooth(.3,.7,Math.sin(z*40-y*9))*smooth(.5,.3,y)*.55)});
  autoSkin(wg,[rig.seg(w),rig.seg(w+'2'),rig.seg('chest')],{pow:3,top:2});parts.push(wg);
  const hip=P(s*.09,.24,.02),kn=P(s*.095,.13,.04),an=P(s*.1,.045,.03),toe=P(s*.1,.01,.12);
  rig.add('up'+id,'root',hip,kn);rig.add('lo'+id,'up'+id,kn,an);rig.add('ft'+id,'lo'+id,an,toe);
  const lg=loft([{p:hip,rx:.085*k},{p:kn,rx:.06*k},{p:an,rx:.034*k}],{radial:10,rings:8,cap0:1,cap1:1,planar:true,color:()=>cream});autoSkin(lg,[rig.seg('up'+id),rig.seg('lo'+id),rig.seg('root')],{pow:3,top:2});parts.push(lg);
  for(const t of [-1,0,1,2]){const back2=t===2,x=s*.1+(back2?0:t*.045),g=loft([{p:P(s*.1,.04,.03),rx:.024*k},{p:P(x,.03,back2?-.02:.1),rx:.022*k},{p:P(x*1.04,.004,back2?-.055:.15),rx:.007*k}],{radial:7,rings:6,cap0:1,cap1:1,color:({t:q})=>q>.72?dark:rgb(spec.leg)});bindRigid(g,rig.idx('ft'+id));parts.push(g)}
 }
 rig.add('tail','root',P(0,.22,-.15),P(0,.02,-.26));
 const tg=loft([{p:P(0,.3,-.13),rx:.1*k,ry:.05*k},{p:P(0,.14,-.21),rx:.12*k,ry:.03*k},{p:P(0,.03,-.26),rx:.1*k,ry:.018*k}],{radial:10,rings:12,cap0:1,cap1:2,planar:true});
 paint(tg,p=>mix(wingC,cream,smooth(.4,.8,Math.sin(p.y/k*62))*.65));autoSkin(tg,[rig.seg('tail'),rig.seg('root')],{top:2});parts.push(tg);
 const eg=animalEye(.066*k,rgb('#4a2c14'),shade(back,.8),.75),eyeMat=eyeMaterial();eyeMat.userData.noClay=true;
 const eyes=[-1,1].map(s=>{const m=new THREE.Mesh(eg,eyeMat);m.name=s<0?'eyeL':'eyeR';m.position.set(s*.098*k,(hy+.012-1.0)*k,(.03+.2-.03)*k);m.rotation.y=s*.3;return m});
 const geo=join(parts);geo.setAttribute('uv',new THREE.Float32BufferAttribute(new Float32Array(geo.attributes.position.count*2),2));rig.finish();
 soundNormals(geo);const mesh=new THREE.SkinnedMesh(geo,limbMaterial());mesh.name='body';mesh.add(rig.root);mesh.bind(rig.skeleton());mesh.castShadow=mesh.receiveShadow=true;mesh.frustumCulled=false;rig.map.head.add(...eyes);
 const group=new THREE.Group();group.add(mesh);return {group,height:1.35*k,length:.5*k};
}

// ---------------------------------------------------------------------------------------------------------------------
function buildBird(kind,spec){
 if(kind==='owl')return buildOwl(spec);
 const k=spec.k,S=v=>v*k;
 const L=S(spec.body.L),rx=S(spec.body.rx),ry=S(spec.body.ry),legH=S(spec.legH);
 const phi=spec.upright*0.95;const yb=legH+ry*.85+Math.sin(phi)*L*.2;
 const tailB=V(0,yb-Math.sin(phi)*L*.5,-Math.cos(phi)*L*.5),chest=V(0,yb+Math.sin(phi)*L*.5,Math.cos(phi)*L*.5);
 const mid=tailB.clone().lerp(chest,.5);
 const nLen=S(spec.neck.len),nR=S(spec.neck.r),hR=S(spec.head.r),hLen=S(spec.head.len);
 const np=[];const n0=chest.clone().add(V(0,ry*.3,0));np.push(n0);
 if(spec.neck.s){np.push(n0.clone().add(V(0,nLen*.42,nLen*.28)),n0.clone().add(V(0,nLen*.72,nLen*.02)),n0.clone().add(V(0,nLen*.95,nLen*.14)))}
 else{const d=dirOf(spec.neck.up);np.push(n0.clone().addScaledVector(d,nLen*.5),n0.clone().addScaledVector(d,nLen))}
 const nt=np[np.length-1];const hp=[nt.clone().add(V(0,hR*.35,hR*.5)),nt.clone().add(V(0,hR*.25,hR*1.2+hLen*.5))];
 const stations=[
  {p:tailB.toArray(),rx:rx*.3,ry:ry*.38},{p:tailB.clone().lerp(chest,.28).toArray(),rx:rx*.88,ry:ry*.9},{p:mid.toArray(),rx:rx,ry:ry},{p:chest.toArray(),rx:rx*.85,ry:ry*.9},
  ...np.map((p,i)=>({p:p.toArray(),rx:nR*(1.5-i*.18),ry:nR*(1.5-i*.18)})),
  {p:hp[0].toArray(),rx:hR*.95,ry:hR},{p:hp[1].toArray(),rx:hR*.6,ry:hR*.62},
 ];
 const torso=loft(stations,{radial:16,rings:44,planar:true,cap0:2,cap1:2,color:({top})=>{const a=.78+.22*smooth(.05,.6,top);return [a,a,a]}});
 const rig=new Rig();
 rig.add('root',null,mid.toArray(),tailB.toArray());
 rig.add('chest','root',chest.toArray(),n0.toArray());
 for(let i=0;i<np.length;i++){const nm='neck'+(i+1);rig.add(nm,i===0?'chest':'neck'+i,np[i].toArray(),(np[i+1]||hp[0]).toArray())}
 rig.add('head','neck'+np.length,hp[0].toArray(),hp[1].toArray());
 const limbs=[];const cw=rgb(spec.wingColor||spec.coat.back),legC=rgb(spec.leg);
 // legs
 for(const s of [-1,1]){
  const id=s<0?'L':'R';const hip=[s*rx*.45,yb-ry*.4,0.02*L];const knee=[s*rx*.45,legH*.55,L*.02+(spec.neck.s?-.02*k:.01*k)];const toe=[s*rx*.45,S(.004),L*.06];
  rig.add('up'+id,'root',hip,knee);rig.add('lo'+id,'up'+id,knee,[s*rx*.45,legH*.1,L*.04]);rig.add('ft'+id,'lo'+id,[s*rx*.45,legH*.1,L*.04],toe);
  const lr=Math.max(S(.006),legH*.03);
  const g=loft([{p:hip,rx:lr*1.6},{p:knee,rx:lr},{p:[s*rx*.45,legH*.1,L*.04],rx:lr*.85}],{radial:8,rings:14,cap0:1,cap1:1,planar:true,color:()=>legC});autoSkin(g,[rig.seg('up'+id),rig.seg('lo'+id),rig.seg('ft'+id),rig.seg('root')],{pow:3,top:3});limbs.push(g);
  for(let i=-1;i<=1;i++){const tg=loft([{p:[s*rx*.45,legH*.1,L*.04],rx:lr*.6},{p:[s*rx*.45+i*lr*1.4,S(.006),L*.04+lr*4.5],rx:lr*.45}],{radial:5,rings:3,cap0:1,cap1:1,color:()=>legC});bindRigid(tg,rig.idx('ft'+id));limbs.push(tg)}
 }
 // wings: folded along the body, rotated outward by the shoulder bone when flapping
 const wl=S(spec.wing.len),ch=S(spec.wing.chord);
 for(const s of [-1,1]){
  const id=s<0?'wingL':'wingR';const sh=[s*rx*.98,yb+ry*.35,L*.2],el=[s*rx*1.04,yb+ry*.18,-L*.15],tipP=[s*rx*1.02,yb+ry*.05,-L*.15-wl*.55];
  rig.add(id,'root',sh,el);rig.add(id+'2',id,el,tipP);
  const wg=loft([{p:sh,rx:ch*.07,ry:ch*.55},{p:el,rx:ch*.06,ry:ch*.75},{p:tipP,rx:ch*.03,ry:ch*.25}],{radial:12,rings:18,cap0:2,cap1:3,upRef:V(0,1,0),color:({t})=>{const c=lerpC(rgb(spec.coat.back),cw,smooth(.1,.6,t));return spec.wing.tipDark?lerpC(c,[.08,.08,.08],smooth(.72,.95,t)):lerpC(c,c.map(x=>x*.78),smooth(.5,.95,t)*.7)}});
  autoSkin(wg,[rig.seg(id),rig.seg(id+'2'),rig.seg('root')],{pow:3,top:3});limbs.push(wg);
 }
 // tail fan
 const tl=S(spec.tail.len),tw=S(spec.tail.w);
 rig.add('tail','root',tailB.toArray(),tailB.clone().add(V(0,-tl*.15,-tl)).toArray());
 const tg=loft([{p:tailB.clone().add(V(0,ry*.1,0)).toArray(),rx:tw*.5,ry:ry*.1},{p:tailB.clone().add(V(0,-tl*.1,-tl*.5)).toArray(),rx:tw,ry:ry*.06},{p:tailB.clone().add(V(0,-tl*.22,-tl)).toArray(),rx:tw*.85,ry:ry*.04}],{radial:10,rings:10,planar:true,cap0:1,cap1:2,color:({t})=>lerpC(rgb(spec.coat.back),rgb(spec.coat.dark),t*.55)});
 autoSkin(tg,[rig.seg('tail'),rig.seg('root')],{top:2});limbs.push(tg);
 // beak
 const bk=spec.beak,bl=S(bk.len),br=S(bk.r);const bs=hp[1].clone().add(V(0,0,hR*.35));const bc=rgb(bk.color);
 let bpts;
 if(bk.type==='bent')bpts=[bs,bs.clone().add(V(0,-bl*.05,bl*.55)),bs.clone().add(V(0,-bl*.5,bl*.85)),bs.clone().add(V(0,-bl*.85,bl*.9))];
 else if(bk.type==='hook'||bk.type==='curve')bpts=[bs,bs.clone().add(V(0,-bl*.2,bl*.6)),bs.clone().add(V(0,-bl*.6,bl*.95))];
 else bpts=[bs,bs.clone().add(V(0,-bl*.05,bl*.6)),bs.clone().add(V(0,-bl*.1,bl))];
 const flat=bk.type==='flat';
 const bg=loft(bpts.map((p,i,a)=>({p:p.toArray(),rx:br*(flat?1.6:1)*(1-i/(a.length)*.75),ry:br*(flat?.38:1)*(1-i/(a.length)*.75)})),{radial:9,rings:10,cap0:1,cap1:2,planar:true,color:({t})=>bk.tipColor&&t>.7?rgb(bk.tipColor):bc});bindRigid(bg,rig.idx('head'));limbs.push(bg);
 if(spec.crest){const cc=rgb(spec.crest);const crest=loft([{p:hp[0].clone().add(V(0,hR*.5,-hR*.1)).toArray(),rx:hR*.45,ry:hR*.2},{p:hp[0].clone().add(V(0,hR*1.5,-hR*.7)).toArray(),rx:hR*.3,ry:hR*.12},{p:hp[0].clone().add(V(0,hR*1.9,-hR*1.6)).toArray(),rx:hR*.06,ry:hR*.05}],{radial:6,rings:8,cap0:1,cap1:2,planar:true,color:()=>cc});bindRigid(crest,rig.idx('head'));limbs.push(crest)}
 if(spec.cap){const cap=blobGeo(hR*.78,hR*.35,hR*.9,{seg:10,low:rgb(spec.cap).map(c=>c*.6),high:rgb(spec.cap)});const cg=xform(cap,{pos:[0,hp[0].y+hR*.55,hp[0].z+hR*.1]});bindRigid(cg,rig.idx('head'));limbs.push(cg)}
 const eg=animalEye(Math.max(hR*.26,.009*k),rgb(spec.eye),shade(rgb(spec.coat.back),.7),.7);const eyeMat=eyeMaterial();eyeMat.userData.noClay=true;
 const eyeMeshes=[-1,1].map(s=>{const m=new THREE.Mesh(eg,eyeMat);m.name=s<0?'eyeL':'eyeR';m.position.set(s*hR*.72,hp[0].y+hR*.2,hp[0].z+hR*.5).sub(hp[0]);m.rotation.y=s*.95;return m});
 const mat=bodyMaterial({back:spec.coat.back,belly:spec.coat.belly,dark:spec.coat.dark,marks:spec.coat.marks,face:spec.coat.face,muzzle:spec.coat.muzzle,accent:spec.coat.accent,seed:spec.coat.seed});
 autoSkin(torso,[{idx:rig.idx('root'),a:tailB,b:chest},...np.map((p,i)=>({...rig.seg('neck'+(i+1))})),rig.seg('head')],{pow:2.5,top:2});
 const limbG=mergeGeometries(limbs.map(g=>{g.deleteAttribute('uv');if(!g.attributes.skinIndex)bindRigid(g,0);return g}),false);
 for(const g of [torso,limbG])if(!g.attributes.uv)g.setAttribute('uv',new THREE.Float32BufferAttribute(new Float32Array(g.attributes.position.count*2),2));
 const geo=soundNormals(mergeGeometries([torso,limbG],true));rig.finish();
 const mesh=new THREE.SkinnedMesh(geo,[mat,limbMaterial()]);mesh.name='body';mesh.add(rig.root);mesh.bind(rig.skeleton());mesh.castShadow=true;mesh.receiveShadow=true;mesh.frustumCulled=false;
 rig.map.head.add(...eyeMeshes);
 const group=new THREE.Group();group.add(mesh);
 return {group,height:nt.y+hR*2,length:L};
}

// ---------------------------------------------------------------------------------------------------------------------
function buildTurtle(kind,spec){
 const k=spec.k,S=v=>v*k;const L=S(spec.L),w=S(spec.w),h=S(spec.h),legR=S(spec.legR);
 const rig=new Rig();rig.add('root',null,[0,h*.6,0],[0,h*.6,L*.3]);
 rig.add('head1','root',[0,h*.55,L*.45],[0,h*.55,L*.62]);rig.add('head2','head1',[0,h*.55,L*.62],[0,h*.5,L*.8]);
 const legs=[['FL',-1,1],['FR',1,1],['HL',-1,-1],['HR',1,-1]];
 const parts=[];
 const shell=blobGeo(w,h,L*.52,{seg:20,noise:.06,seed:4,low:[.55,.55,.5],high:[1,1,1],squash:.85});parts.push(xform(shell,{pos:[0,h*.55,0]}));
 const plast=blobGeo(w*.92,h*.3,L*.48,{seg:14,low:[.8,.7,.5],high:[.9,.8,.6]});parts.push(xform(plast,{pos:[0,h*.18,0]}));
 const skin=rgb('#8a8a52'),skin2=rgb('#a39a62');
 const hg=loft([{p:[0,h*.55,L*.4],rx:legR*1.3},{p:[0,h*.55,L*.62],rx:legR*1.1},{p:[0,h*.5,L*.8],rx:legR*1.35}],{radial:10,rings:12,cap0:1,cap1:4,color:({t})=>lerpC(skin,skin2,t)});autoSkin(hg,[rig.seg('head1'),rig.seg('head2'),rig.seg('root')],{top:2});
 const limbs=[hg];
 for(const [id,sx,sz] of legs){const base=[sx*w*.85,h*.35,sz*L*.3],foot=[sx*w*1.25,legR*.6,sz*L*.38];rig.add('leg'+id,'root',base,foot);
  const lg=loft([{p:base,rx:legR*1.5},{p:foot,rx:legR*1.1}],{radial:8,rings:6,cap0:1,cap1:3,color:()=>skin});autoSkin(lg,[rig.seg('leg'+id),rig.seg('root')],{top:2});limbs.push(lg)}
 const tail=loft([{p:[0,h*.35,-L*.45],rx:legR*.8},{p:[0,h*.28,-L*.62],rx:legR*.3}],{radial:6,rings:4,cap0:1,cap1:2,color:()=>skin});autoSkin(tail,[rig.seg('root')],{top:1});limbs.push(tail);
 const eg=animalEye(Math.max(S(.012),.006),rgb('#3a2414'),rgb('#5e5e34'),.6);const eyeMat=eyeMaterial();eyeMat.userData.noClay=true;
 const eyes=[-1,1].map(s=>{const m=new THREE.Mesh(eg,eyeMat);m.name=s<0?'eyeL':'eyeR';m.position.set(s*legR*1.05,h*.6,L*.74).sub(new THREE.Vector3(0,h*.55,L*.62));return m});
 const shellG=mergeGeometries(parts.map(g=>{autoSkin(g,[rig.seg('root')],{top:1});return g}),false);
 const limbG=mergeGeometries(limbs.map(g=>{g.deleteAttribute('uv');return g}),false);
 for(const g of [shellG,limbG])if(!g.attributes.uv)g.setAttribute('uv',new THREE.Float32BufferAttribute(new Float32Array(g.attributes.position.count*2),2));
 const geo=soundNormals(mergeGeometries([shellG,limbG],true));rig.finish();
 const mesh=new THREE.SkinnedMesh(geo,[bodyMaterial({back:spec.coat.back,belly:spec.coat.belly,dark:spec.coat.dark,marks:'plates',accent:spec.coat.accent,accentArea:'tip',seed:spec.coat.seed}),limbMaterial()]);
 mesh.name='body';mesh.add(rig.root);mesh.bind(rig.skeleton());mesh.castShadow=true;mesh.receiveShadow=true;mesh.frustumCulled=false;
 rig.map.head2.add(...eyes);const group=new THREE.Group();group.add(mesh);
 return {group,height:h*1.6,length:L};
}

// ---------------------------------------------------------------------------------------------------------------------
// Animation controllers: procedural gaits layered with breathing, head/ear/tail life and pose blends.
const damp=(cur,target,rate,dt)=>cur+(target-cur)*(1-Math.exp(-rate*dt));
const _twist=new THREE.Quaternion(),_alongZ=new THREE.Vector3(0,0,1),_acrossX=new THREE.Vector3();
function makeController(root,spec,info){
 const B=n=>root.getObjectByName(n);
 const eyes=[B('eyeL'),B('eyeR')].filter(Boolean);
 const st={phase:Math.random()*6,move:0,graze:0,sleep:0,alert:0,fly:0,swim:0,blink:0,nextBlink:1+Math.random()*3,t:Math.random()*10,tw:0};
 const type=spec.type;
 const rootBone=B('root');const baseY=rootBone.position.y;
 const g=spec.gait||{};
 if(type==='quad'){
  const legs=['FL','FR','HL','HR'].map(id=>({id,front:id[0]==='F',up:B('up'+id),lo:B('lo'+id),ft:B('ft'+id)}));
  const tails=['tail1','tail2','tail3'].map(B).filter(Boolean),ears=[B('earL'),B('earR')].filter(Boolean),trunk=[1,2,3,4,5].map(i=>B('trunk'+i)).filter(Boolean);
  const hips=B('hips'),chest=B('chest'),n1=B('neck1'),n2=B('neck2'),head=B('head');
  const drop=info.drop;
  const off={walk:[0,.5,.25,.75],trot:[0,.5,.5,0],amble:[0,.5,.25,.75],waddle:[0,.5,.5,0],bound:[0,0,.18,.18]}[g.type]||[0,.5,.25,.75];
  return {
   state:st,height:info.height,
   update(dt,ctx={}){
    st.t+=dt;const moving=ctx.moving?1:0;
    st.move=damp(st.move,moving,6,dt);st.graze=damp(st.graze,ctx.anim==='forage'||ctx.anim==='feed'||ctx.anim==='drink'?1:0,4,dt);st.groom=damp(st.groom||0,ctx.anim==='groom'?1:0,4,dt);st.scratch=damp(st.scratch||0,ctx.anim==='scratch'?1:0,5,dt);st.play=damp(st.play||0,ctx.anim==='play'?1:0,4,dt);st.nuzzle=damp(st.nuzzle||0,ctx.anim==='nuzzle'?1:0,3,dt);st.show=damp(st.show||0,ctx.anim==='display'?1:0,4,dt);st.sleep=damp(st.sleep,ctx.sleeping?1:0,2.2,dt);st.doze=damp(st.doze||0,ctx.sleeping&&!ctx.dozing?1:0,2.2,dt);st.alert=damp(st.alert,ctx.alert||ctx.fear>.45?1:0,5,dt);st.swim=damp(st.swim,ctx.swim?1:0,5,dt);
    const m=st.move,sl=st.sleep,aw=1-sl;
    st.phase+=dt*(g.freq||4)*(ctx.speedScale??1)*(.35+m*.65)*(m>.05?1:0);
    const ph=st.phase,T=st.t;
    const stride=(g.stride||.4)*m*aw*(1-st.swim*.3);
    const isBound=g.type==='bound';
    for(let i=0;i<4;i++){
     const L=legs[i];const p=ph+off[i];const s=Math.sin(p),c=Math.cos(p);const amp=stride*(L.front?1:(isBound?1.1:.95));
     const lift=Math.max(0,c);
     let ur=-s*amp,lr=lift*(L.front?1.15:1.0)*(g.stride||.4)*1.7*m*aw;
     // idle shifting weight so standing animals never freeze
     ur+=Math.sin(T*.5+i*1.7)*.012*(1-m);
     if(sl>0.01){const fold=L.front?[-1.15,2.1]:[-.8,1.75];ur=ur*(1-sl)+fold[0]*sl;lr=lr*(1-sl)+fold[1]*sl}
     if(st.scratch>.02&&L.id==='HL'){const sc=st.scratch;ur=ur*(1-sc)+(-.9)*sc;lr=lr*(1-sc)+(1.6+Math.sin(T*22)*.35)*sc}
     if(st.play>.02&&!L.front){ur+=Math.sin(T*7)*.12*st.play}
     if(st.show>.02&&L.id==='FR'){const paw=Math.max(0,Math.sin(T*5))*st.show;ur-=paw*.5;lr+=paw*1.1}   // pawing the ground at a rival
     L.up.rotation.x=ur;L.lo.rotation.x=lr;L.ft.rotation.x=-(ur+lr)*.65;
    }
    // body motion
    const bob=(g.bob||.015)*info.length*Math.abs(Math.sin(ph*(isBound?1:2)))*m*aw;
    rootBone.position.y=baseY+bob-drop*sl-st.swim*spec.bh*spec.k*.5;
    hips.rotation.y=Math.sin(ph)*.06*m*aw;chest.rotation.y=-Math.sin(ph)*.05*m*aw;
    chest.rotation.z=Math.sin(ph)*.02*m+st.scratch*.1;rootBone.rotation.z=Math.sin(T*.4)*.004+sl*.1+st.groom*.08;
    rootBone.position.y+=Math.abs(Math.sin(T*6))*.1*info.length*st.play*aw;chest.rotation.x=.25*st.play+(isBound?0:0);hips.rotation.x=-.18*st.play;
    if(isBound){rootBone.rotation.x=Math.sin(ph)*.18*m;hips.rotation.x=-Math.sin(ph)*.1*m}
    const breath=Math.sin(T*(1.7+sl*-.7))*.014*(1+sl*.8);chest.scale.set(1+breath*.6,1+breath,1+breath*.3);
    // neck + head: look around, graze, sleep, alert
    const g1=st.graze,al=st.alert;const look=Math.sin(T*.37)*.25*(1-m)*aw,tilt=Math.sin(T*.6+1)*.05;
    const chew=ctx.anim==='feed'?Math.sin(T*11)*.05*g1:0;
    n1.rotation.x=.55*g1*(spec.neck.up>1.5?.45:1)+.5*sl-.2*al+Math.sin(ph*2)*.03*m*aw;
    n2.rotation.x=.38*g1*(spec.neck.up>1.5?.45:1)+.35*sl-.12*al-Math.sin(ph*2)*.04*m*aw;
    head.rotation.x=.3*g1+.18*sl+chew+tilt*.5;
    n1.rotation.y=look*.55+sl*.7+st.groom*.9;n2.rotation.y=look*.45+sl*.2+st.groom*.5;head.rotation.y=look*.3+st.groom*.2;head.rotation.x+=st.groom*.35+st.scratch*.15;
    // friends lean in and rub heads; rivals drop the head, sway and pin their ears back; a resting animal that is only dozing keeps its head up
    const nz=st.nuzzle,sh=st.show,awake=sl*(1-st.doze);n1.rotation.y+=Math.sin(T*1.6)*.22*nz;head.rotation.z=Math.sin(T*2.1)*.28*nz+Math.sin(T*1.3)*.08*sh;head.rotation.x+=.18*nz+.3*sh;n1.rotation.x+=.3*sh+.1*nz-.45*awake;n2.rotation.x-=.3*awake;n1.rotation.y*=1-.75*awake;chest.rotation.x+=.05*sh;
    // tail: lag chain
    for(let i=0;i<tails.length;i++){const lag=i*.6;const sw=Math.sin(T*(1.6+i*.3)-lag)*(.22+i*.1)*(spec.tail.type==='short'?.3:1);tails[i].rotation.y=sw*(1-sl*.6)+Math.sin(ph-lag)*.1*m;tails[i].rotation.x=-.12*al*(i+1)+Math.sin(T*.9+i)*.04+sl*.15}
    for(let i=0;i<ears.length;i++){const side=i?1:-1;const tw=Math.max(0,Math.sin(T*.7+i*2.1+Math.sin(T*.13)*3)-.93)*14;ears[i].rotation.x=-.28*al-sl*.25*st.doze+tw*.35-.75*(st.show||0);ears[i].rotation.z=side*(.05+tw*.2+sl*.3)}
    if(trunk.length){const curl=ctx.anim==='feed'?1:0;trunk.forEach((b,i)=>{b.rotation.x=Math.sin(T*.9+i*.55)*.1+g1*.22+curl*.18*(i+1)*.5;b.rotation.y=Math.sin(T*.6+i*.4)*.1})}
    // blinking
    st.nextBlink-=dt;if(st.nextBlink<=0){st.blink=.14;st.nextBlink=2+Math.random()*4}
    st.blink=Math.max(0,st.blink-dt);const bs=(st.blink>0||st.doze>.5)?.1:sl>.5?.6:1;for(const e of eyes)e.scale.y=damp(e.scale.y,bs,40,dt);
   },
  };
 }
 if(type==='bird'){
  const legs=[{up:B('upL'),lo:B('loL'),ft:B('ftL')},{up:B('upR'),lo:B('loR'),ft:B('ftR')}];
  const wings=[{s:B('wingL'),w:B('wingL2'),side:-1},{s:B('wingR'),w:B('wingR2'),side:1}];
  const necks=[1,2,3,4].map(i=>B('neck'+i)).filter(Boolean),head=B('head'),tail=B('tail'),chest=B('chest');
  const wader=g.type==='wade';
  return {
   state:st,height:info.height,
   update(dt,ctx={}){
    st.t+=dt;const T=st.t;st.move=damp(st.move,ctx.moving?1:0,6,dt);st.sleep=damp(st.sleep,ctx.sleeping?1:0,2,dt);st.fly=damp(st.fly,ctx.flying?1:0,6,dt);st.graze=damp(st.graze,ctx.anim==='forage'||ctx.anim==='feed'||ctx.anim==='drink'?1:0,4,dt);st.groom=damp(st.groom||0,ctx.anim==='groom'||ctx.anim==='scratch'?1:0,4,dt);st.alert=damp(st.alert,ctx.alert||ctx.fear>.45?1:0,5,dt);st.swim=damp(st.swim,ctx.swim?1:0,5,dt);
    const m=st.move,sl=st.sleep,fl=st.fly;
    st.phase+=dt*(g.freq||4)*(.35+m*.65)*(m>.05?1:0);const ph=st.phase;
    for(let i=0;i<2;i++){const L=legs[i];const p=ph+i*Math.PI,s=Math.sin(p),c=Math.max(0,Math.cos(p));
     let ur=-s*(g.stride||.35)*m*(wader?.9:1),lr=c*(wader?1.5:1.0)*(g.stride||.35)*1.4*m;
     if(g.type==='hop'){ur=-Math.sin(ph)*.6*m;lr=Math.max(0,Math.cos(ph))*.9*m}
     ur=ur*(1-fl)+(wader?1.3:-.2)*fl;lr=lr*(1-fl)+(wader?.18:.9)*fl;   // long legs trail behind in the air
     // sleeping flamingo/heron: stand on one leg
     if(sl>.1&&wader&&i===1){ur=ur*(1-sl)+1.2*sl;lr=lr*(1-sl)+2.2*sl}
     L.up.rotation.x=ur;L.lo.rotation.x=lr;L.ft.rotation.x=-(ur+lr)*.5*(wader?1-fl:1)}
    root.getObjectByName('root').position.y=baseY+(Math.abs(Math.sin(g.type==='hop'?ph:ph*2))*(g.bob||.01)*info.length*m)*(1-fl)-st.swim*spec.body.ry*spec.k*.5+fl*.0;
    const beat=Math.sin(T*(wader?7.5:13)),flap=Math.sin(T*(11+fl*2))*.06;
    // folded wings lie back along the body, upright; in the air they turn flat, swing out to the sides and beat up and down
    for(const w of wings){const fold=1-fl;w.s.rotation.set(0,-w.side*1.45*fl,w.side*((flap*1.1+Math.sin(T*1.1)*.012+(ctx.alert?.12:0))*fold+(beat*.55+.15)*fl),'ZYX');
     w.s.quaternion.multiply(_twist.setFromAxisAngle(_alongZ,-w.side*1.5*fl));w.w.quaternion.setFromAxisAngle(_acrossX.set(w.side,0,0),Math.sin(T*(wader?7.5:13)-.8)*.4*fl);
     w.s.scale.set(1,1+.5*fl,1+.55*fl)}
    const lead=wader?Math.sin(ph*2)*.12*m:Math.sin(ph*2)*.2*m;
    for(let i=0;i<necks.length;i++){const f=(i+1)/necks.length;necks[i].rotation.x=lead*(i%2?1:-1)*.5+st.graze*.5*f*(wader?.9:.6)+sl*.9*f-st.alert*.08*f*(1-fl)+(wader?.3*fl:0);necks[i].rotation.y=Math.sin(T*.5+i*.4)*.12*(1-m)*(1-sl)+sl*.5*f}
    head.rotation.x=(wader?-.85*fl:0)+st.graze*.4+sl*.3+Math.sin(T*1.3)*.03+st.groom*(.5+Math.sin(T*9)*.08);head.rotation.y=Math.sin(T*.7)*.25*(1-m)*(1-sl)+st.groom*1.1;
    if(tail)tail.rotation.x=Math.sin(T*1.8)*.05+(g.cock?-.6:0)+fl*-.2;
    chest.scale.setScalar(1+Math.sin(T*2.4)*.012);
    st.nextBlink-=dt;if(st.nextBlink<=0){st.blink=.12;st.nextBlink=2+Math.random()*4}st.blink=Math.max(0,st.blink-dt);const bs=(st.blink>0||sl>.5)?.1:1;for(const e of eyes)e.scale.y=damp(e.scale.y,bs,40,dt);
   },
  };
 }
 // turtle
 const legs=['FL','FR','HL','HR'].map(id=>B('leg'+id));const h1=B('head1'),h2=B('head2');
 return {state:st,height:info.height,update(dt,ctx={}){st.t+=dt;const T=st.t;st.move=damp(st.move,ctx.moving?1:0,5,dt);st.sleep=damp(st.sleep,ctx.sleeping?1:0,2,dt);st.phase+=dt*(g.freq||1.8)*st.move;const ph=st.phase,m=st.move,sl=st.sleep;
  legs.forEach((l,i)=>{l.rotation.x=Math.sin(ph+(i%2?Math.PI:0)+(i>1?Math.PI/2:0))*.35*m;l.rotation.z=((i%2)?1:-1)*(.2*sl+Math.sin(ph+i)*.05*m)});
  h1.rotation.x=-.1*(1-sl)+sl*.3+Math.sin(T*.7)*.05;h2.rotation.x=sl*.35+(ctx.anim==='forage'?.35:0);h1.position.z=h1.userData.baseZ??(h1.userData.baseZ=h1.position.z);h1.position.z=h1.userData.baseZ-sl*.03;
  rootBone.position.y=baseY+Math.sin(ph*2)*.004*m;
  st.nextBlink-=dt;if(st.nextBlink<=0){st.blink=.12;st.nextBlink=3+Math.random()*4}st.blink=Math.max(0,st.blink-dt);for(const e of eyes)e.scale.y=damp(e.scale.y,(st.blink>0||sl>.5)?.1:1,40,dt)}};
}

// ---------------------------------------------------------------------------------------------------------------------
export function protoFor(kind,opts={}){
 const spec=SPECS[kind];if(!spec)return null;
 const key=kind+(opts.sex||'')+(opts.young?'y':'');
 if(!cache.has(key)){
  const info=spec.type==='quad'?buildQuad(kind,spec,opts):spec.type==='bird'?buildBird(kind,spec,opts):buildTurtle(kind,spec);
  cache.set(key,{info,spec});
 }
 return cache.get(key);
}
// Create one animal instance (shares geometry/materials with its prototype; owns its own skeleton and pose).
export function makeCreature(kind,opts={}){
 const proto=protoFor(kind,opts);if(!proto)return null;
 const group=SkeletonUtils.clone(proto.info.group);
 const controller=makeController(group,proto.spec,proto.info);
 group.userData.kind=kind;group.userData.rig=stopMotionRig(controller);group.userData.spec=proto.spec;group.userData.speed=proto.spec.speed||.45;
 group.traverse(o=>{if(o.isSkinnedMesh){o.castShadow=true;o.receiveShadow=true}});
 // claymation proportions: a slightly oversized head reads as a hand-made puppet
 const hb=group.getObjectByName('head');if(hb)hb.scale.setScalar(proto.spec.type==='bird'?1.1:1.12);
 return group;
}
export const creatureKinds=()=>Object.keys(SPECS);
