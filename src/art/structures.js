import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { loft, blobGeo, lathe, xform, paintColor } from './meshkit.js';
import { mats } from './materials.js';
import { signTexture, mapTexture, canPaint } from './paint.js';
import { makeAcacia, makeBamboo, makeRock, makeReeds, makeOak, makeBush } from './vegetation.js';
import { rng } from './noise.js';
import { makeWaterDisc } from './terrain.js';

// Buildings and buildable habitat structures, pressed from clay like the rest of the reserve: soft-edged slabs, turned
// posts, log walls and chunky overlapping roof tiles. Colour is all in the vertices, so everything shares one material.
const C=h=>{const c=new THREE.Color(h);return [c.r,c.g,c.b]};
export const lamp={mat:new THREE.MeshStandardMaterial({color:'#ffe9b0',emissive:'#ffcf6a',emissiveIntensity:0,roughness:.4})};
export const setNight=n=>{lamp.mat.emissiveIntensity=n?2.4:0};

// Clay colours for mk(): a hue plus how strongly each piece's own shade shows through. Near-black pieces stay as they are.
const timber=(h='#8f654a')=>({hue:C(h)}),rock={hue:C('#a99b8e')};
const lum=c=>c[0]*.3+c[1]*.59+c[2]*.11;

// A slab with thumbed-over edges: 24 corners whose normals lean outward, so light rolls across it like a pressed tile.
const CORNERS=[];for(const x of [-1,1])for(const y of [-1,1])for(const z of [-1,1])CORNERS.push([x,y,z]);
const SLAB=(()=>{
 const at=(c,a)=>CORNERS.findIndex(q=>q.every((v,i)=>v===c[i]))*3+a,tri=[];
 const add=(...v)=>{   // wind every face outward
  const P=v.map(i=>{const c=CORNERS[Math.floor(i/3)],a=i%3;return c.map((s,k)=>s*(k===a?1:.8))}),e=(i,j)=>P[i].map((q,k)=>q-P[j][k]),u=e(1,0),w=e(2,0);
  const n=[u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0]],out=n.reduce((q,x,k)=>q+x*(P[0][k]+P[1][k]+P[2][k]),0)>0;
  tri.push(...(out?v:[v[0],v[2],v[1]]))};
 const quad=(p,q,r,t)=>{add(p,q,r);add(p,r,t)};
 for(let a=0;a<3;a++)for(const s of [-1,1]){
  const b=(a+1)%3,c=(a+2)%3,k=(u,v)=>{const q=[0,0,0];q[a]=s;q[b]=u;q[c]=v;return q};
  quad(at(k(-1,-1),a),at(k(1,-1),a),at(k(1,1),a),at(k(-1,1),a));
  for(const t of [-1,1])quad(at(k(t,-1),a),at(k(t,1),a),at(k(t,1),b),at(k(t,-1),b));
 }
 for(const c of CORNERS)add(at(c,0),at(c,1),at(c,2));
 return tri;
})();
function bx(w,h,d,{pos=[0,0,0],rot=[0,0,0],color=[1,1,1],edge=.07}={}){
 const half=[w/2,h/2,d/2],b=Math.min(edge,Math.min(w,h,d)*.32),P=[],N=[];
 for(const c of CORNERS)for(let a=0;a<3;a++){
  P.push(...c.map((s,k)=>s*(half[k]-(k===a?0:b))));
  const n=c.map((s,k)=>k===a?s:s*.22),l=Math.hypot(...n);N.push(...n.map(v=>v/l));
 }
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(N,3));g.setIndex(SLAB);
 paintColor(g,color);return xform(g,{pos,rot});
}
const merge=(list)=>mergeGeometries(list.map(g=>{if(!g.attributes.color)paintColor(g,[1,1,1]);g.deleteAttribute('uv');return g}),false);
function mk(group,list,tone=null,{shadow=true}={}){
 if(!list.length)return null;const mat=tone&&tone.isMaterial?tone:mats.plain();
 if(tone&&tone.hue)for(const g of list){const c=g.attributes.color;if(!c){paintColor(g,tone.hue);continue}
  for(let i=0;i<c.count;i++){const v=[c.getX(i),c.getY(i),c.getZ(i)],l=lum(v);if(l<.16)continue;const k=.5+.62*Math.min(1,l);c.setXYZ(i,tone.hue[0]*k,tone.hue[1]*k,tone.hue[2]*k)}}
 const m=new THREE.Mesh(merge(list),mat);m.castShadow=shadow;m.receiveShadow=true;group.add(m);return m;
}
// hand-rolled post: a fat foot, a slight lean and a rounded top
const post=(x,z,h,r=.1,color=[.6,.6,.6])=>xform(loft([{p:[0,0,0],rx:r*1.35},{p:[r*.1,h*.22,0],rx:r*1.05},{p:[-r*.12,h*.62,r*.1],rx:r*.96},{p:[0,h,0],rx:r*1.02}],{radial:8,rings:4,cap0:0,cap1:2,color:()=>color}),{pos:[x,0,z]});
const log=(a,b,r,color=[.8,.8,.8])=>loft([{p:a,rx:r*.97},{p:a.map((v,i)=>(v+b[i])/2),rx:r*1.05},{p:b,rx:r}],{radial:7,rings:2,cap0:1,cap1:1,color:()=>color});

// One pitch of a roof: rows of fat, round-ended tiles, each lapping the row below. The slope runs along x (ridge at 0),
// the roof's length along z; `tones` are mixed at random from tile to tile.
function tiles(len,depth,{size=.72,tones,seed=1,fat=.09,round=.34}={}){
 const r=rng(seed*13+3),P=[],K=[],I=[],rows=Math.max(2,Math.round(len/size)),R=len/rows,n=Math.max(2,Math.round(depth/size)),W=depth/n;
 for(let q=0;q<rows;q++)for(let i=0;i<n+(q%2);i++){
  const z0=-depth/2+(i-(q%2)*.5)*W,col=tones[Math.floor(r()*tones.length)],v=.92+r()*.16,o=P.length/3,lift=fat*(.85+r()*.4),e=R*(.08+r()*.05);
  for(let j=0;j<=4;j++){
   const u=j/2-1,z=Math.max(-depth/2,Math.min(depth/2,z0+(u*.505+.5)*W)),c=1-u*u,x1=(q+1)*R+e-round*R*(1-Math.sqrt(Math.max(0,1-u*u*.96))),h=lift*(.35+.65*Math.sqrt(c));
   P.push(q*R-.12*R,.012,z, x1-R*.16,h+.03,z, x1,h*.45+.02,z, x1-.02,-.03,z);
   for(const k of [.5,1.05,.95,.4]){const e=v*k*(1-.42*u*u*u*u);K.push(col[0]*e,col[1]*e,col[2]*e)}
   if(j)for(let k=0;k<3;k++){const a=o+(j-1)*4+k,b=o+j*4+k;I.push(a,b,a+1,b,b+1,a+1)}
  }
 }
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.setAttribute('color',new THREE.Float32BufferAttribute(K,3));g.setIndex(I);g.computeVertexNormals();return g;
}
const shades=h=>{const c=C(h);return [c,c.map(v=>v*.84),c.map(v=>Math.min(1,v*1.14)),[c[0]*.96,c[1]*1.05,c[2]*.98]]};
const STRAW='#d2a659';
// Gable roof: two tiled pitches, boarded underneath, a rolled ridge, barge boards, and both ends swept up a little.
function gable(w,d,rise,{over=.35,y=0,roof=STRAW,trim='#7a4d36',size=.72,straw=roof===STRAW}={}){
 const half=w/2+over,len=Math.hypot(half,rise),ang=Math.atan2(rise,half),D=d+over*2,out=[],T=C(trim);
 for(const s of [-1,1]){
  const pitch=[tiles(len,D,{size,tones:shades(roof),seed:Math.round(w*7+s),...(straw?{fat:.13,round:.2}:{})}),paintColor(new THREE.PlaneGeometry(len,D-.04,1,6).rotateX(Math.PI/2).translate(len/2,-.03,0),C(trim).map(v=>v*.8))];
  for(const e of [-1,1])pitch.push(bx(len+.08,.2,.13,{pos:[len/2,-.03,e*D/2],color:T}));
  for(const g of pitch)out.push(xform(s<0?xform(g,{rot:[0,Math.PI,0]}):g,{pos:[0,y+rise,0],rot:[0,0,-s*ang]}));
 }
 out.push(loft([-1,-.5,0,.5,1].map(t=>({p:[0,y+rise+.05,t*(D/2+.06)],rx:.13+.02*Math.sin(t*9)})),{radial:8,rings:8,cap0:2,cap1:2,color:()=>shades(roof)[1]}));
 for(const g of out){const p=g.attributes.position;for(let i=0;i<p.count;i++){const t=p.getZ(i)/(D/2);p.setY(i,p.getY(i)+.16*Math.min(1,rise)*t*t)}}
 return out;
}
// the piece of wall under a gable, cut to follow the roof (`over` as given to gable)
function peak(w,rise,over,z,color){
 const h=rise*over/(w/2+over),P=[],N=[],I=[];
 for(const s of [1,-1]){const o=P.length/3;for(const [x,y] of [[-w/2,-.1],[w/2,-.1],[w/2,h],[0,rise],[-w/2,h]]){P.push(x*s,y,z+s*.1);N.push(0,0,s)}for(const i of [1,2,3])I.push(o,o+i,o+i+1)}
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(N,3));g.setIndex(I);return paintColor(g,color);
}
const stoneFoot=(w,d,n=24)=>{const r=rng(5),out=[],cols=['#a79a8d','#8f8691','#b9a893','#9b8a80'].map(C);for(let i=0;i<n;i++){let x,z;const per=(w+d)*2,pp=i/n*per;if(pp<w){x=pp-w/2;z=-d/2}else if(pp<w+d){x=w/2;z=pp-w-d/2}else if(pp<2*w+d){x=w/2-(pp-w-d);z=d/2}else{x=-w/2;z=d/2-(pp-2*w-d)}
 const c=cols[Math.floor(r()*4)],b=blobGeo(.3+r()*.15,.2,.28+r()*.1,{seg:8,noise:.18,seed:i,low:c.map(v=>v*.6),high:c});out.push(xform(b,{pos:[x,.1,z],rot:[0,r()*3,0]}))}return out};
// framed window with a cross bar; the pane itself lights up at night
function windowAt(x,y,z,trim,glass,{w=.62,h=.62,color=C('#7a4d36')}={}){
 glass.push(bx(w,h,.05,{pos:[x,y,z+.02]}));
 for(const s of [-1,1])trim.push(bx(.11,h+.2,.13,{pos:[x+s*(w/2+.03),y,z+.03],color}),bx(w+.24,.11,.13,{pos:[x,y+s*(h/2+.03),z+.03],color}));
 trim.push(bx(.05,h,.08,{pos:[x,y,z+.04],color}),bx(w,.05,.08,{pos:[x,y,z+.04],color}));
}
function doorAt(x,z,w,h,trim,color='#8a4f3c'){
 for(let i=0;i<3;i++)trim.push(bx(w/3-.01,h-.04*(i%2),.12,{pos:[x+(i-1)*w/3,h/2+.1,z+.03],color:C(color).map(v=>v*(.92+.08*(i%2)))}));
 for(const s of [-1,1])trim.push(bx(.13,h+.12,.17,{pos:[x+s*(w/2+.06),h/2+.1,z+.02],color:C('#6d4433')}));
 trim.push(bx(w+.4,.15,.19,{pos:[x,h+.2,z+.02],color:C('#6d4433')}),xform(blobGeo(.055,.055,.055,{seg:8,low:C('#b98a3a'),high:C('#e8c670')}),{pos:[x+w*.32,h*.5+.1,z+.13]}));
}
// Sign board: a clay slab in a rolled frame. The lettering is painted on a face that keeps its texture crisp.
function signMesh(text,w,h,{bg='#ecd9ac',fg='#5a3524'}={}){
 const g=new THREE.Group(),T=C('#8a5840'),r=.045;
 mk(g,[bx(w,h,.08,{color:C(bg)}),...[-1,1].flatMap(s=>[log([-w/2-.03,s*h/2,0],[w/2+.03,s*h/2,0],r,T),log([s*w/2,-h/2,0],[s*w/2,h/2,0],r,T)])]);
 if(canPaint){
  const mat=new THREE.MeshStandardMaterial({map:signTexture(text,{bg,fg,w:Math.round(w*180),h:Math.round(h*180)}),roughness:.85});mat.userData.noClay=true;
  const a=new THREE.PlaneGeometry(w-.03,h-.03),b=a.clone();a.translate(0,0,.043);b.rotateY(Math.PI);b.translate(0,0,-.043);
  const m=new THREE.Mesh(mergeGeometries([a,b]),mat);m.receiveShadow=true;g.add(m);
 }
 return g;
}
const lampGlobe=(x,y,z,r=.1)=>{const g=new THREE.SphereGeometry(r,10,8);g.translate(x,y,z);return g};

// ---------------- Ranger cabin ----------------
export function makeCabin(){
 const g=new THREE.Group();const walls=[],roof=[],stone=stoneFoot(3.5,2.9),trim=[],glass=[];const W=3.4,D=2.8,H=2.0,L=C('#b07a54');
 // round logs notched past each other at the corners, pale where they are cut
 for(let i=0;i<8;i++){const y=.25+i*.245,c=L.map(v=>v*(.86+.09*((i*5)%3))),o=.2+.05*(i%2);for(const s of [-1,1]){walls.push(log([-W/2-o,y,s*D/2],[W/2+o,y,s*D/2],.135,c),log([s*W/2,y+.12,-D/2-o],[s*W/2,y+.12,D/2+o],.135,c.map(v=>v*.94)))}}
 for(const s of [-1,1])walls.push(xform(peak(W,1.25,.5,s*(D/2-.02),L.map(v=>v*.9)),{pos:[0,H+.14,0]}));
 roof.push(...gable(W,D,1.25,{over:.5,y:H+.12,roof:'#b5613f',size:.56}));
 for(let i=0;i<7;i++){const y=.5+i*.45,q=1-.02*i;stone.push(bx(.62*q,.43,.6*q,{pos:[W/2-.35+.02*Math.sin(i*4),y,-D/2-.02],rot:[0,.08*Math.sin(i*3),0],color:C(['#a79a8d','#8f8691','#b9a893'][i%3])}))}
 stone.push(bx(.78,.16,.76,{pos:[W/2-.35,3.47,-D/2-.02],color:C('#8b7f78')}));
 // porch
 for(let i=0;i<5;i++)trim.push(bx(W+.5,.13,.27,{pos:[0,.12,D/2+.2+i*.27],color:L.map(v=>v*(.72+.08*(i%2)))}));
 for(const s of [-1,1])trim.push(post(s*(W/2-.05),D/2+1.2,H,.09,C('#7a4d36')));
 roof.push(xform(tiles(1.5,W+.6,{size:.56,tones:shades('#b5613f'),seed:4}),{rot:[0,-Math.PI/2,0]})
  ,bx(W+.6,.07,1.5,{pos:[0,-.05,.75],color:C('#7a4433')}));
 for(const q of roof.splice(-2))roof.push(xform(q,{pos:[0,H+.38,D/2-.08],rot:[.2,0,0]}));
 doorAt(-.5,D/2+.12,.78,1.45,trim);windowAt(.8,1.2,D/2+.12,trim,glass);
 for(const s of [-1,1])trim.push(bx(.26,.8,.09,{pos:[.8+s*.56,1.2,D/2+.17],color:C('#6f9184')}));
 trim.push(bx(.9,.2,.24,{pos:[.8,.72,D/2+.26],color:C('#8a5840')}));   // window box
 for(let i=0;i<5;i++){const c=C(['#a98ac8','#e8a0b4','#f2e4c0'][i%3]);trim.push(xform(blobGeo(.09,.09,.09,{seg:7,low:C('#4f7a4a'),high:c}),{pos:[.46+i*.17,.87+.02*(i%2),D/2+.27]}))}
 mk(g,walls);mk(g,trim);mk(g,roof);mk(g,stone);mk(g,glass,lamp.mat,{shadow:false});
 g.add(new THREE.Mesh(lampGlobe(.1,1.75,D/2+.3,.09),lamp.mat));
 // firewood stack and barrel
 const logs=[];for(let i=0;i<9;i++){const y=.12+Math.floor(i/4)*.2;logs.push(log([-W/2-1.35,y,-.3+(i%4)*.21+(i>3?.1:0)],[-W/2-.45,y,-.3+(i%4)*.21+(i>3?.1:0)],.1,C(['#9a6648','#83553d','#ab7a58'][i%3])))}
 mk(g,logs);
 mk(g,[xform(lathe([[0,0],[.28,0],[.33,.2],[.345,.24],[.35,.5],[.345,.76],[.33,.8],[.28,1],[0,1]],{seg:12,color:()=>C('#8f654a')}),{pos:[W/2+.8,0,D/2-.2],scale:[1,.75,1]})]);
 const sign=signMesh('RANGER STATION',1.9,.46);sign.position.set(.1,H+.62,D/2+1.42);g.add(sign);
 return g;
}

// ---------------- Wildlife recovery yard ----------------
export function makeRecoveryYard(){
 const g=new THREE.Group();const rails=[],posts=[],roof=[],straw=[];const W=6.8,D=5.4;
 for(const x of [-W/2+.15,W/2-.15])for(const z of [-D/2+.15,D/2-.15])posts.push(post(x,z,3.05,.17));
 for(const x of [-2.2,-.75,.75,2.2]){posts.push(post(x,D/2,1.25,.1),post(x,-D/2,1.25,.1))}
 for(const y of [.5,.95]){for(const s of [-1,1])rails.push(log([-W/2,y,s*D/2],[W/2,y+.03*s,s*D/2],.065),log([s*W/2,y,-D/2],[s*W/2,y,D/2],.065))}
 for(let i=0;i<4;i++)rails.push(bx(.13,1.15+.05*(i%2),1.27,{pos:[0,.72,-1.95+i*1.3],color:[.9,.9,.9].map(v=>v-.1*(i%2))}));
 roof.push(...gable(W+.4,D+.4,.95,{over:.35,y:3,size:.85}));
 for(const x of [-2,2])straw.push(xform(blobGeo(.95,.28,.7,{seg:12,noise:.12,seed:x+5,low:C('#a8823c'),high:C('#e6c574'),squash:.3}),{pos:[x,.3,-.7]}));
 mk(g,[bx(W,.16,D,{pos:[0,.07,0],color:C('#b9a287')}),bx(1.6,.34,.6,{pos:[-2.2,.3,1.7],color:C('#8f654a')}),bx(1.35,.05,.38,{pos:[-2.2,.47,1.7],color:C('#5f9aa0')})]);
 mk(g,rails,timber());mk(g,posts,timber('#765242'));mk(g,roof);mk(g,straw);
 const sign=signMesh('RECOVERY YARD',2.4,.55);sign.position.set(0,2.45,D/2+.2);g.add(sign);
 return g;
}

// ---------------- Treatment wing and research lodge (open-fronted timber halls) ----------------
function hall({W,D,H,wall,trimC,roofC,sign,badge,interior}){
 const g=new THREE.Group();const walls=[],trim=[],glass=[],stone=stoneFoot(W+.1,D+.1,40),wc=C(wall),T=C(trimC);
 const floor=[];for(let i=0;i<8;i++)floor.push(bx(W,.16,D/8-.02,{pos:[0,.08,-D/2+(i+.5)*D/8],color:C('#b98a62').map(v=>v*(.88+.1*(i%2)))}));
 walls.push(bx(W,H,.24,{pos:[0,H/2+.1,-D/2],color:wc}));
 for(const s of [-1,1])walls.push(bx(.24,H,D,{pos:[s*W/2,H/2+.1,0],color:wc}),bx(W*.28,H,.24,{pos:[s*W*.36,H/2+.1,D/2],color:wc}),xform(peak(W,1.6,.6,s*D/2,wc),{pos:[0,H+.24,0]}));
 walls.push(bx(W*.46,H*.3,.24,{pos:[0,H*.85+.1,D/2],color:wc}));
 // chunky frame: corner posts, sill and top beams, braces on the front panels
 for(const x of [-1,1])for(const z of [-1,1])trim.push(post(x*W/2,z*D/2,H+.15,.19,T));
 for(const z of [-1,1])trim.push(log([-W/2-.2,H+.12,z*(D/2+.05)],[W/2+.2,H+.12,z*(D/2+.05)],.14,T));
 for(const s of [-1,1]){trim.push(log([s*W/2,H+.12,-D/2],[s*W/2,H+.12,D/2],.13,T),log([s*W/2,.55,-D/2],[s*W/2,.55,D/2],.09,T),log([s*W*.22,.1,D/2+.03],[s*W*.22,H,D/2+.03],.13,T));
  windowAt(s*W*.36,H*.56,D/2+.12,trim,glass,{w:.95,h:.85,color:T});trim.push(log([0,H+.2,s*(D/2+.08)],[0,H+1.4,s*(D/2+.08)],.1,T))}
 trim.push(log([-W*.22,H*.71,D/2+.03],[W*.22,H*.71,D/2+.03],.12,T));
 for(const s of [-1,1])for(const z of [-.27,.27]){   // side windows
  const T2=[],G2=[];windowAt(z*D,H*.56,W/2+.12,T2,G2,{w:.95,h:.85,color:T});for(const [from,to] of [[T2,trim],[G2,glass]])for(const q of from)to.push(xform(q,{rot:[0,s*Math.PI/2,0]}))}
 const roof=gable(W,D,1.6,{over:.6,y:H+.2,roof:roofC,trim:trimC,size:.86});
 for(const s of [-1,1])glass.push(bx(1.05,1.1,.05,{pos:[s*W*.3,H*.55+.1,-D/2+.14]}));
 mk(g,floor);mk(g,walls);mk(g,trim);mk(g,roof);mk(g,stone);mk(g,glass,lamp.mat,{shadow:false});
 if(badge)mk(g,[xform(blobGeo(.42,.42,.12,{seg:14,low:C('#e4d6bc'),high:C('#fbf3e2')}),{pos:[0,H+.98,D/2+.2]}),bx(.46,.16,.1,{pos:[0,H+.98,D/2+.32],color:C(badge)}),bx(.16,.46,.1,{pos:[0,H+.98,D/2+.32],color:C(badge)})]);
 const sg=signMesh(sign,3.2,.6);sg.position.set(0,H+.24,D/2+.27);g.add(sg);
 interior(g);return g;
}
export function makeClinic(){
 return hall({W:9,D:7,H:2.8,wall:'#ecdcbc',trimC:'#84543c',roofC:'#6d9389',sign:'TREATMENT WING',badge:'#c0503f',interior:(g)=>{
  const tbl=[],cab=[],jar=[],cloth=[],hay=[];
  for(const x of [-1.8,1.8]){tbl.push(bx(1.9,.12,1.3,{pos:[x,.95,-.6],color:[.85,.8,.7]}));for(const lx of [-.8,.8])for(const lz of [-.5,.5])tbl.push(bx(.08,.9,.08,{pos:[x+lx,.5,-.6+lz],color:[.5,.4,.3]}));cloth.push(bx(1.8,.05,1.2,{pos:[x,1.03,-.6],color:[.92,.94,.9]}))}
  cab.push(bx(1.6,1.8,.5,{pos:[-3.5,1,-3.0],color:[.55,.42,.3]}),bx(1.6,1.8,.5,{pos:[3.5,1,-3.0],color:[.55,.42,.3]}));
  for(let i=0;i<8;i++)jar.push(xform(lathe([[.06,0],[.07,.05],[.07,.16],[.045,.2],[.0,.2]],{seg:8,color:()=>C(['#9ac7b0','#e8c870','#c0a0d0','#f0f0f0'][i%4])}),{pos:[-3.9+(i%4)*.35,1.9,-3.0+(i>3?.1:-.05)]}));
  hay.push(xform(blobGeo(.8,.25,.6,{seg:10,noise:.1,low:C('#b0924a'),high:C('#e8d08a')}),{pos:[3.3,.3,1.6]}),xform(blobGeo(.8,.25,.6,{seg:10,noise:.1,low:C('#b0924a'),high:C('#e8d08a')}),{pos:[-3.3,.3,1.6]}));
  mk(g,tbl,timber('#8a6a45'));mk(g,cloth);mk(g,cab,timber('#6a4a2e'));mk(g,jar);mk(g,hay);
  const sink=bx(1,.9,.6,{pos:[0,.5,-3.1],color:[.8,.8,.78]});mk(g,[sink]);
  const lg=new THREE.Mesh(lampGlobe(0,2.4,-.5,.13),lamp.mat);g.add(lg);
 }});
}
export function makeResearchLodge(){
 return hall({W:9,D:7.4,H:2.8,wall:'#d9a27a',trimC:'#6f4636',roofC:'#8c9451',sign:'RESEARCH LODGE',interior:(g)=>{
  const bench=[],shelf=[],screen=[];
  for(const x of [-2.8,0,2.8]){bench.push(bx(2.25,.14,1.0,{pos:[x,.9,.4],color:[.7,.55,.4]}));for(const lx of [-1,1])bench.push(bx(.1,.85,.8,{pos:[x+lx,.5,.4],color:[.5,.4,.3]}));screen.push(bx(.7,.45,.05,{pos:[x,1.35,.1],color:[.15,.3,.3]}))}
  mk(g,[bx(5.9,1.85,.1,{pos:[0,1.95,-3.42],color:C('#7a4d36')})]);
  const mb=new THREE.Mesh(new THREE.PlaneGeometry(5.7,1.65),new THREE.MeshStandardMaterial({map:canPaint?mapTexture():null,roughness:.9}));mb.position.set(0,1.95,-3.36);g.add(mb);
  shelf.push(bx(1.2,1.7,.55,{pos:[-3.7,.95,-2.5],color:[.55,.42,.3]}));for(let i=0;i<6;i++)shelf.push(xform(lathe([[.05,0],[.06,.04],[.06,.14],[.0,.16]],{seg:8,color:()=>C(['#c2b58c','#9ac7b0','#e0b0a0'][i%3])}),{pos:[-3.9+(i%3)*.3,1.2+Math.floor(i/3)*.45,-2.5]}));
  mk(g,bench,timber('#7a5a3a'));mk(g,shelf,timber('#6a4a2e'));mk(g,screen);
  const lg=new THREE.Mesh(lampGlobe(0,2.5,0,.14),lamp.mat);g.add(lg);
 }});
}

// ---------------- Safari gate, deck, trough, signposts ----------------
export function makeSafariGate(){
 const g=new THREE.Group();const posts=[],rails=[];
 for(const z of [-2.6,2.6]){posts.push(post(0,z,3.5,.3));for(const [y,r] of [[.12,.44],[2.72,.36],[3.42,.38]])posts.push(xform(blobGeo(r,.13,r,{seg:12,low:[.45,.45,.45],high:[.9,.9,.9]}),{pos:[0,y,z]}));posts.push(xform(blobGeo(.24,.24,.24,{seg:10,low:[.5,.5,.5],high:[1,1,1]}),{pos:[0,3.68,z]}))}
 posts.push(loft([{p:[0,3.0,-3.3],rx:.17},{p:[0,3.14,-1.4],rx:.2},{p:[0,3.2,0],rx:.21},{p:[0,3.14,1.4],rx:.2},{p:[0,3.0,3.3],rx:.17}],{radial:9,rings:10,cap0:2,cap1:2,color:()=>[.8,.8,.8]}));
 for(const s of [-1,1])for(let i=0;i<9;i++){const z=s*(3.4+i*2.1);rails.push(post(0,z,1.2,.115,[.62,.62,.62]));if(i<8)for(const y of [.5,.93])rails.push(log([0,y,z],[0,y+.05*Math.sin(i*5+y*9),z+s*2.1],.06))}
 for(const s of [-1,1])rails.push(log([0,2.85,s*1.5],[0,3.15,s*1.5],.03));
 mk(g,posts,timber('#8a5e45'));mk(g,rails,timber('#966a4e'));
 const sg=signMesh('SAFARI SANCTUARY',3.6,.72);sg.rotation.y=Math.PI/2;sg.position.set(.02,2.5,0);g.add(sg);
 return g;
}
export function makeDeck(){
 const g=new THREE.Group();const deck=[],posts=[];
 for(let i=0;i<6;i++)deck.push(bx(3.4,.16,.38,{pos:[0,1,-1+i*.4],color:[.75+.12*(i%2),.75,.7]}));
 for(const x of [-1.6,1.6])for(const z of [-1.1,1.1])posts.push(post(x,z,2.75,.1));
 for(const y of [1.45,1.85]){deck.push(log([-1.6,y,1.1],[1.6,y,1.1],.05));for(const s of [-1,1])deck.push(log([s*1.6,y,-1.1],[s*1.6,y,1.1],.05))}
 for(let i=0;i<4;i++)deck.push(bx(.9,.1,.34,{pos:[0,.86-i*.23,-1.4-i*.32]}));
 mk(g,deck,timber('#966a4e'));mk(g,posts,timber('#765242'));mk(g,gable(3.3,2.3,.75,{over:.3,y:2.7,size:.62}));return g;
}
export function makeTrough(){const g=new THREE.Group();mk(g,[bx(1.8,.3,.65,{pos:[0,.4,0],color:[.7,.55,.4]}),bx(1.65,.04,.5,{pos:[0,.55,0],color:[.4,.55,.6]}),bx(.1,.4,.5,{pos:[-.7,.2,0]}),bx(.1,.4,.5,{pos:[.7,.2,0]})],timber('#7a5a3a'));return g}
export function makeSignpost(text='NORTH WOODLAND'){const g=new THREE.Group();mk(g,[post(0,0,1.9,.07)],timber('#765242'));const s=signMesh(text,1.3,.34);s.position.set(0,1.7,.08);g.add(s);const s2=signMesh('CREEK TRAIL',1.1,.3);s2.position.set(0,1.3,.08);s2.rotation.y=.2;g.add(s2);return g}
export function makeBoardwalk(planks=9,len=1.65){const g=new THREE.Group();const list=[];for(let i=0;i<planks;i++)list.push(bx(len,.12,.58,{pos:[0,0,i*.68],color:[.9+.05*(i%2),.8,.7]}));mk(g,list,timber('#9b7951'));g.traverse(o=>{if(o.isMesh&&o.geometry?.attributes?.position?.count<220)o.castShadow=false});return g}

// ---------------- Conservation installations ----------------
export function makeNestBox(){const g=new THREE.Group();mk(g,[post(0,0,2.1,.05),bx(.42,.5,.38,{pos:[0,2.2,0],color:[.85,.7,.55]}),bx(.55,.06,.5,{pos:[0,2.5,0],rot:[.12,0,0],color:[.6,.45,.3]}),bx(.1,.1,.02,{pos:[0,2.25,.19],color:[.1,.07,.05]})],timber('#8b6947'));g.traverse(o=>{if(o.isMesh)o.castShadow=false});return g}
export function makeCameraTrap(){const g=new THREE.Group();mk(g,[post(0,0,1.4,.06),bx(.34,.26,.2,{pos:[0,1.3,.08],color:[.25,.28,.22]})],timber('#5a6a4a'));mk(g,[xform(lathe([[.04,0],[.05,.04],[.03,.05]],{seg:8,color:()=>[.02,.02,.05]}),{pos:[0,1.32,.19],rot:[Math.PI/2,0,0]})]);g.traverse(o=>{if(o.isMesh)o.castShadow=false});return g}
export function makeHighlandReserve(){
 const g=new THREE.Group();const r=rng(3);
 for(let i=0;i<8;i++){const m=makeRock(i+40,{size:1.3+(i%3)*.28});m.position.set(-3+(i%4)*1.8+(i>3?1:0),0,-2+Math.floor(i/4)*-1.5+r()*.4);m.scale.y=1.2;g.add(m)}
 const pool=new THREE.Mesh(new THREE.CircleGeometry(2.15,24),new THREE.MeshStandardMaterial({color:'#5f8b94',roughness:.15}));pool.rotation.x=-Math.PI/2;pool.position.set(2.4,.12,2.3);g.add(pool);
 const reeds=makeReeds(3,10);for(let i=0;i<7;i++){const rd=reeds.clone();rd.position.set(2+Math.cos(i*.9)*2.3,0,2.3+Math.sin(i*.9)*2.1);g.add(rd)}
 const walk=makeBoardwalk(8,1.8);walk.position.set(-2,.34,2.1);walk.rotation.y=-.22;g.add(walk);
 for(let i=0;i<5;i++){const t=makeOak(i+20,{scale:.55+(i%3)*.1});t.position.set(-3.1+i*1.25,0,-2.8-(i%2)*.65);g.add(t)}
 const sg=signMesh('HIGHLAND MARSH',2.2,.5);sg.position.set(-2.2,1.5,3);g.add(sg);return g;
}
export function makeWetland(){const g=new THREE.Group();const pool=new THREE.Mesh(new THREE.CircleGeometry(2.6,20),new THREE.MeshStandardMaterial({color:'#5f8b94',roughness:.15}));pool.rotation.x=-Math.PI/2;pool.position.y=.1;g.add(pool);for(let i=0;i<18;i++){const a=i*Math.PI*2/18;const rd=makeReeds(i,6);rd.position.set(Math.cos(a)*2.7,0,Math.sin(a)*2.7);g.add(rd)}return g}
export function makeMeadowPatch(){const g=new THREE.Group();for(let i=0;i<22;i++){const b=makeBush(i,{scale:.35});b.position.set((i%6)*.52-1.3,0,Math.floor(i/6)*.72-1.2);g.add(b)}return g}

// ---------------- Buildable items ----------------
export function makeBuildModel(type){
 const g=new THREE.Group();
 switch(type){
  case 'shadeTree':{const t=makeAcacia(Math.floor(Math.random()*50),.75);g.add(t);break}
  case 'pond':{const rim=[];const r=rng(2);for(let i=0;i<14;i++){const a=i/14*6.28;rim.push(xform(blobGeo(.3+r()*.15,.16,.28,{seg:8,noise:.25,seed:i,low:[.4,.4,.38],high:[.78,.76,.7]}),{pos:[Math.cos(a)*2.05,.1,Math.sin(a)*2.05]}))}mk(g,rim,rock);
   const mud=new THREE.Mesh(new THREE.CircleGeometry(2.1,28),new THREE.MeshStandardMaterial({color:'#6e5a40',roughness:1}));mud.rotation.x=-Math.PI/2;mud.position.y=.04;mud.receiveShadow=true;g.add(mud);
   const w=makeWaterDisc(1.8,{color:'#6b97a1'});w.position.y=.08;w.userData.water=true;g.add(w);const rd=makeReeds(4,7);rd.position.set(1.4,0,.8);g.add(rd);break}
  case 'wallow':{const mud=new THREE.Mesh(new THREE.CircleGeometry(2.0,28),new THREE.MeshStandardMaterial({color:'#5a4634',roughness:.4}));mud.rotation.x=-Math.PI/2;mud.position.y=.05;g.add(mud);const mid=new THREE.Mesh(new THREE.CircleGeometry(1.4,24),new THREE.MeshStandardMaterial({color:'#6e5a45',roughness:.12}));mid.rotation.x=-Math.PI/2;mid.position.y=.07;g.add(mid);break}
  case 'shelter':{const wood=[bx(1.9,1.0,1.6,{pos:[0,.5,0],color:[.9,.75,.6]}),bx(.12,1.0,.12,{pos:[-.97,.5,.82],color:[.6,.45,.3]}),bx(.12,1.0,.12,{pos:[.97,.5,.82],color:[.6,.45,.3]}),bx(.9,.1,.1,{pos:[0,.9,.84],color:[.6,.45,.3]})],roof=[...gable(1.9,1.6,.7,{over:.3,y:1,size:.5})],dark=[bx(.7,.8,.05,{pos:[0,.4,.82],color:[.08,.06,.05]})];
   const eave=[];for(let i=0;i<9;i++){for(const s of [-1,1])eave.push(xform(blobGeo(.2,.07,.16,{seg:6,low:[.55,.45,.25],high:[.9,.78,.45]}),{pos:[-.8+i*.2,.98+(1-Math.abs(i-4)/4)*.02,s*.95],rot:[0,0,0]}))}
   mk(g,wood,timber('#8b6947'));mk(g,roof);mk(g,dark);mk(g,stoneFoot(1.9,1.6,14),rock);mk(g,eave);break}
  case 'rocks':{for(let i=0;i<4;i++){const rk=makeRock(i+7,{size:.8+(i===0?.5:0)});rk.position.set([0,.9,-.8,.2][i],0,[0,.5,.6,-.7][i]);rk.scale.y=1.2;g.add(rk)}break}
  case 'bamboo':g.add(makeBamboo(Math.floor(Math.random()*20)));break;
  case 'feeder':mk(g,[post(-.4,0,.6,.05),post(.4,0,.6,.05),bx(1.1,.2,.5,{pos:[0,.65,0],color:[.7,.55,.4]})],timber('#7a5a3a'));mk(g,Array.from({length:7},(_,i)=>xform(blobGeo(.1,.07,.12,{seg:6,low:C('#b0924a'),high:C('#e8d08a')}),{pos:[-.42+i*.14,.8,0]})));break;
  case 'platform':{const d=makeDeck();d.scale.setScalar(.9);g.add(d);break}
  case 'path':mk(g,[0,1,2].map(i=>bx(1.6,.08,.42,{pos:[0,.05,(i-1)*.5],color:[.9+.04*i,.8,.7]})),timber('#9b7951'));break;
  case 'flowers':{const list=[];list.push(xform(new THREE.CircleGeometry(1.1,14),{rot:[-Math.PI/2,0,0],pos:[0,.04,0]}));paintColor(list[0],C('#5f8a3e'));const cols=['#d9a0b4','#e5c879','#c98fd0','#f0e0b0'];for(let i=0;i<20;i++){const a=i*2.4,rad=.2+(i%5)*.17;const s=new THREE.CylinderGeometry(.012,.016,.32,4);paintColor(s,C('#5a7a3a'));list.push(xform(s,{pos:[Math.cos(a)*rad,.16,Math.sin(a)*rad]}));const h=blobGeo(.075,.05,.075,{seg:7,low:C(cols[i%4]).map(c=>c*.7),high:C(cols[i%4])});list.push(xform(h,{pos:[Math.cos(a)*rad,.34,Math.sin(a)*rad]}))}mk(g,list,null,{shadow:false});break}
  case 'climbing':{const logs=[post(-.8,0,2.4,.13,[.5,.38,.27]),post(.8,0,2.4,.13,[.5,.38,.27]),xform(loft([{p:[-.8,1.1,0],rx:.1},{p:[.8,1.1,0],rx:.1}],{radial:8,rings:6,cap0:1,cap1:1,color:()=>[.55,.42,.3]}),{}),xform(loft([{p:[-.8,2.1,0],rx:.09},{p:[.8,2.1,0],rx:.09}],{radial:8,rings:6,cap0:1,cap1:1,color:()=>[.55,.42,.3]}),{}),xform(loft([{p:[.8,.1,.1],rx:.12},{p:[1.7,1.15,.1],rx:.1}],{radial:8,rings:8,cap0:1,cap1:1,color:()=>[.5,.38,.27]}),{})];logs.push(bx(1.9,.12,.9,{pos:[0,2.45,0],color:[.9,.78,.65]}));mk(g,logs,timber('#765242'));break}
  case 'digging':{const mound=xform(blobGeo(1.5,.28,1.5,{seg:12,noise:.12,low:C('#6a5238'),high:C('#9a7a54'),squash:.7}),{pos:[0,.12,0]});const rim=[];for(let i=0;i<10;i++){const a=i/10*6.28;rim.push(xform(blobGeo(.22,.14,.2,{seg:6,low:[.4,.4,.38],high:[.75,.72,.66]}),{pos:[Math.cos(a)*1.55,.08,Math.sin(a)*1.55]}))}mk(g,[mound]);mk(g,rim,rock);break}
  case 'puzzle':{const b=[post(0,0,1.2,.07),bx(.7,.55,.55,{pos:[0,1.4,0],color:[.85,.7,.55]}),bx(.12,.12,.04,{pos:[-.2,1.45,.29],color:[.1,.07,.05]}),bx(.12,.12,.04,{pos:[.2,1.45,.29],color:[.1,.07,.05]})];const balls=[];for(let i=0;i<3;i++){balls.push(xform(blobGeo(.12,.12,.12,{seg:8,low:C(['#b0413a','#3a6ab0','#d9b040'][i]).map(c=>c*.6),high:C(['#d9605a','#5a8ad0','#f0d060'][i])}),{pos:[-.3+i*.3,.95-i%2*.1,.35]}))}mk(g,b,timber('#8b6947'));mk(g,balls);break}
  case 'scratch':{const pst=loft([{p:[0,0,0],rx:.2},{p:[0,1.2,0],rx:.17},{p:[0,2.2,0],rx:.14}],{radial:10,rings:12,cap0:1,cap1:1,color:()=>[.55,.4,.27]});const rope=[];for(let i=0;i<7;i++){const t=new THREE.TorusGeometry(.18,.03,5,12);paintColor(t,C('#b8a070'));rope.push(xform(t,{pos:[0,.5+i*.2,0],rot:[Math.PI/2,0,0]}))}mk(g,[pst],timber('#765242'));mk(g,rope);break}
  case 'scent':{const bowl=lathe([[0,0],[.3,.02],[.36,.16],[.32,.18],[.28,.06],[0,.05]],{seg:12,color:()=>[.45,.4,.35]});const herbs=[];for(let i=0;i<9;i++){const a=i/9*6.28;herbs.push(xform(blobGeo(.07,.22,.07,{seg:6,low:C('#4a7a3a').map(c=>c*.7),high:C('#9ac05a')}),{pos:[Math.cos(a)*.15,.3,Math.sin(a)*.15],rot:[Math.cos(a)*.5,0,Math.sin(a)*.5]}))}mk(g,[bowl],rock);mk(g,herbs);break}
  case 'releasePen':{const posts=[],rails=[];const n=14,R=2.1;for(let i=0;i<n;i++){const a=i/n*Math.PI*2;if(i===0)continue;posts.push(post(Math.cos(a)*R,Math.sin(a)*R,1.1,.07,[.45,.33,.22]));const a2=(i+1)/n*Math.PI*2;if(i<n-1)for(const h of [.45,.85]){const x1=Math.cos(a)*R,z1=Math.sin(a)*R,x2=Math.cos(a2)*R,z2=Math.sin(a2)*R;rails.push(bx(Math.hypot(x2-x1,z2-z1),.07,.06,{pos:[(x1+x2)/2,h,(z1+z2)/2],rot:[0,-Math.atan2(z2-z1,x2-x1),0],color:[.62,.48,.33]}))}}mk(g,posts,timber('#765242'));mk(g,rails,timber('#8b6947'));const sh=makeBush(3,{scale:.6});sh.position.set(.6,0,-.4);g.add(sh);const rk=makeRock(5,{size:.5});rk.position.set(-.7,0,.3);g.add(rk);const sg=signMesh('RELEASE',.9,.26);sg.position.set(R+.15,.95,.2);sg.rotation.y=Math.PI/2;g.add(sg);break}
  case 'cafe':{const b=bx(2.6,1.5,2.0,{pos:[0,.75,0],color:[1,1,1]}),roof=gable(2.6,2.0,.8,{over:.35,y:1.5,size:.5,roof:'#c2573f'}),counter=[bx(2.2,.55,.5,{pos:[0,.28,1.25],color:[.7,.5,.32]}),bx(.1,1.2,.1,{pos:[-1.2,.6,1.3],color:[.5,.38,.27]}),bx(.1,1.2,.1,{pos:[1.2,.6,1.3],color:[.5,.38,.27]}),bx(2.7,.05,.9,{pos:[0,1.2,1.2],color:[.85,.35,.3],rot:[.25,0,0]})],tables=[];for(const x of [-1.5,1.5])tables.push(xform(new THREE.CylinderGeometry(.34,.34,.05,12),{pos:[x,.7,1.9]}),xform(new THREE.CylinderGeometry(.04,.04,.7,6),{pos:[x,.35,1.9]}));tables.forEach(t=>paintColor(t,[.6,.45,.3]));mk(g,[b,...[-1,1].map(s=>xform(peak(2.6,.8,.35,s*1.0,[1,1,1]),{pos:[0,1.5,0]}))].map(q=>paintColor(q,C('#ecdcbc'))));mk(g,roof);mk(g,counter,timber('#8b6947'));mk(g,tables,timber('#8b6947'));const tr=[],gl=[];for(const x of [-.65,.65])windowAt(x,.95,1.02,tr,gl,{w:.5,h:.45});mk(g,tr);mk(g,gl,lamp.mat,{shadow:false});const sg=signMesh('CAFÉ',1.0,.32);sg.position.set(0,1.95,1.05);g.add(sg);break}
  case 'giftShop':{const b=bx(2.2,1.4,1.8,{pos:[0,.7,0],color:[1,1,1]}),roof=gable(2.2,1.8,.7,{over:.3,y:1.4,size:.5}),door=[],shelf=[bx(.9,.5,.05,{pos:[.55,.9,.92],color:[.5,.4,.3]}),bx(1.0,.06,.35,{pos:[.55,.55,1.1],color:[.65,.5,.35]})];const toys=[];for(let i=0;i<4;i++)toys.push(xform(blobGeo(.1,.1,.1,{seg:6,low:C(['#d9605a','#5a8ad0','#e8c050','#7ab060'][i]).map(c=>c*.7),high:C(['#d9605a','#5a8ad0','#e8c050','#7ab060'][i])}),{pos:[.2+i*.22,.65,1.1]}));mk(g,[b,...[-1,1].map(s=>xform(peak(2.2,.7,.3,s*.9,[1,1,1]),{pos:[0,1.4,0]}))].map(q=>paintColor(q,C('#b9cfae'))));mk(g,roof);doorAt(-.5,.92,.62,1.0,door,'#a8694f');mk(g,door);mk(g,shelf,timber('#8b6947'));mk(g,toys);const sg=signMesh('GIFTS',1.0,.3);sg.position.set(0,1.75,.95);g.add(sg);break}
  case 'education':{const b=bx(3.4,1.8,2.6,{pos:[0,.9,0],color:[1,1,1]}),roof=gable(3.4,2.6,1.0,{over:.4,y:1.8,size:.5,roof:'#8d6f92'}),trim=[],gl=[];doorAt(0,1.32,.85,1.15,trim,'#6f8f92');for(const x of [-1.1,1.1])windowAt(x,1.05,1.32,trim,gl);mk(g,[b,...[-1,1].map(s=>xform(peak(3.4,1.0,.4,s*1.3,[1,1,1]),{pos:[0,1.8,0]}))].map(q=>paintColor(q,C('#e8c79c'))));mk(g,roof);mk(g,trim);mk(g,gl,lamp.mat,{shadow:false});const sg=signMesh('EDUCATION',1.8,.4);sg.position.set(0,2.15,1.38);g.add(sg);break}
  default:g.add(makeRock(1));
 }
 g.traverse(o=>{
 if(!o.isMesh)return;
 const p=o.geometry?.attributes?.position?.count||0;
 const tiny=p<180;
 const transparent=!!o.material?.transparent;
 o.castShadow=!!o.castShadow&&!o.userData.water&&!tiny&&!transparent;
 o.receiveShadow=!transparent;
});
 return g;
}
