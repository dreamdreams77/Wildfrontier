import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import * as SkeletonUtils from 'three/addons/utils/SkeletonUtils.js';
import { soundNormals, loft, blobGeo, lathe, xform, paintColor, Rig, autoSkin, bindRigid } from './meshkit.js';
import { animalEye, shade } from './sculpt.js';
import { mats, eyeMaterial } from './materials.js';

// People as clay figurines, a match for the animals: a big round head with bead eyes, a pear of a body, rolled arms
// with mitten hands and ball shoes. Clothes, hair, hats and gear are separate pressed pieces coloured per vertex and
// skinned to one small skeleton, so a whole person is a single mesh. Used by the ranger, staff and visitors.
const C=h=>{const c=new THREE.Color(h);return [c.r,c.g,c.b]};
const mixc=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t];
const cache=new Map();
const damp=(c,t,r,dt)=>c+(t-c)*(1-Math.exp(-r*dt));

export const LOOKS={
 ranger:{shirt:'#76934a',pants:'#c79f68',boots:'#7a4a34',skin:'#c99a74',hair:'#4a3626',hairStyle:'short',hat:'wide',hatColor:'#d9a95c',pack:true,belt:true,scarf:'#d9683a',radio:true},
 keeper:{shirt:'#6f8f4e',pants:'#6a5f45',boots:'#3d2e22',skin:'#8d5a3b',hair:'#1c1612',hairStyle:'short',hat:'wide',hatColor:'#c2ad78',belt:true,bucket:true},
 vet:{shirt:'#e9eee6',pants:'#3f5a6b',boots:'#2f2f33',skin:'#a8714d',hair:'#1c1612',hairStyle:'bun',hat:'none',glasses:true,coat:true,stetho:true},
 cleaner:{shirt:'#8a7a4a',pants:'#4a4a3a',boots:'#2f2a22',skin:'#6f4a32',hair:'#1c1612',hairStyle:'short',hat:'wide',hatColor:'#6a5a30',belt:true,bucket:true},
 researcher:{shirt:'#4a6a8a',pants:'#3a4252',boots:'#2f2f33',skin:'#c99a74',hair:'#2a2018',hairStyle:'long',hat:'none',coat:true,lanyard:true,clipboard:true},
 educator:{shirt:'#b5603f',pants:'#4e5566',boots:'#33291f',skin:'#d9aa84',hair:'#6a4a2c',hairStyle:'long',hat:'none',lanyard:true,clipboard:true},
};
const SKINS=['#e3b894','#c99a74','#a8714d','#8d5a3b','#6f4a32','#f0cba8'];
const SHIRTS=['#cf6a62','#6b98bd','#e2b957','#86a968','#a985c0','#e39258','#5fa8a0','#eadfc8','#5a6a99'];
const PANTS=['#5f7398','#7d5f4a','#80845c','#47587a','#a98d62'];
export function visitorLook(i){
 const a=i*2654435761>>>0;const pick=(arr,s)=>arr[(a>>>s)%arr.length];
 return {shirt:pick(SHIRTS,3),pants:pick(PANTS,7),skin:pick(SKINS,11),hair:pick(['#1c1612','#4a3626','#8a6a3a','#b8a070','#2a2a2a','#6a2f1c'],5),hairStyle:pick(['short','long','bun','curly','pigtails','bald','short'],13),
  hat:(a>>>9)%3===0?'cap':(a>>>9)%5===1?'wide':'none',hatColor:pick(['#dcc48a','#54679a','#cf6a62','#efe4cb'],17),pack:(a>>>15)%2===0,camera:(a>>>19)%3===0,shorts:(a>>>21)%3===0,glasses:(a>>>23)%4===0,bib:(a>>>18)%3===0,beard:(a>>>6)%7===0,boots:pick(['#7a4a34','#4f5a78','#b5583f','#5f4438'],21),height:(a>>>27)%6===0?.74:.92+((a>>>25)%7)*.025};
}

function build(look){
 const H=look.height||1,S=v=>v*H,V3=(x,y,z)=>[S(x),S(y),S(z)];
 const skin=C(look.skin),shirt=C(look.shirt),pants=C(look.pants),boots=C(look.boots||'#5f4438'),hair=C(look.hair||'#2a2018');
 const rig=new Rig(),parts=[];
 rig.add('hips',null,V3(0,.68,0),V3(0,.82,0));rig.add('spine','hips',V3(0,.82,0),V3(0,1,0));rig.add('chest','spine',V3(0,1,0),V3(0,1.15,0));rig.add('neck','chest',V3(0,1.15,0),V3(0,1.2,0));rig.add('head','neck',V3(0,1.2,0),V3(0,1.68,0));
 const arm={},leg={};
 for(const s of [-1,1]){const n=s<0?'L':'R';
  arm[n]=[V3(s*.155,1.075,0),V3(s*.255,.915,.005),V3(s*.305,.75,.03),V3(s*.32,.66,.04)];
  rig.add('uarm'+n,'chest',arm[n][0],arm[n][1]);rig.add('farm'+n,'uarm'+n,arm[n][1],arm[n][2]);rig.add('hand'+n,'farm'+n,arm[n][2],arm[n][3]);
  leg[n]=[V3(s*.095,.66,0),V3(s*.102,.38,.012),V3(s*.105,.11,0),V3(s*.105,.04,.13)];
  rig.add('thigh'+n,'hips',leg[n][0],leg[n][1]);rig.add('shin'+n,'thigh'+n,leg[n][1],leg[n][2]);rig.add('foot'+n,'shin'+n,leg[n][2],leg[n][3]);
 }
 const add=(g,segs,pow=3)=>{autoSkin(g,segs.map(n=>rig.seg(n)),{pow,top:3});parts.push(g)};
 const rigid=(g,bone)=>{bindRigid(g,rig.idx(bone));parts.push(g)};
 // a pressed ball of clay stuck onto a bone; every other shape is a rolled sausage or a turned disc
 const ball=(bone,at,size,col,{rot=[0,0,0],seg=8,dark=.72,noise=0}={})=>rigid(xform(blobGeo(S(size[0]),S(size[1]),S(size[2]),{seg,noise,seed:3,low:shade(col,dark),high:shade(col,1.06)}),{pos:V3(...at),rot}),bone);
 const roll=(pts,col,o={})=>loft(pts.map(([x,y,z,rx,ry=rx])=>({p:V3(x,y,z),rx:S(rx),ry:S(ry)})),{radial:8,rings:4,cap0:1,cap1:1,color:()=>col,...o});
 const ring=(r,t,col,o)=>{const g=new THREE.TorusGeometry(S(r),S(t),5,12);paintColor(g,col);return xform(g,o)};

 // ---- body: trousers up to the waist, the shirt pulled down over them ----
 const top=look.coat?C('#f3efe2'):shirt,trim=shade(top,.66),BODY=['hips','spine','chest'];
 add(roll([[0,.6,0,.165,.14],[0,.7,0,.2,.17],[0,.82,0,.2,.17]],pants,{radial:12,rings:3,cap0:2}),['hips','spine'],2.5);
 add(roll([[0,.75,0,.218,.188],[0,.83,.004,.217,.19],[0,.96,0,.198,.166],[0,1.07,0,.168,.135],[0,1.145,0,.105,.092],[0,1.19,0,.07,.07]],top,{radial:14,rings:10,cap0:1}),BODY,2.5);
 add(ring(.21,.016,trim,{pos:V3(0,.752,0),rot:[Math.PI/2,0,0],scale:[1,.87,1]}),['hips','spine'],2.5);   // rolled hem
 for(const s of [-1,1])ball('chest',[s*.052,1.135,.098],[.056,.026,.02],trim,{rot:[.6,0,s*-.6]});
 if(look.coat){
  add(roll([[0,.8,0,.215,.187],[0,.66,0,.228,.2],[0,.5,0,.246,.215]],top,{radial:16,rings:6}),['hips','thighL','thighR'],2);
  for(const s of [-1,1])ball('hips',[s*.12,.68,.185],[.05,.045,.014],shade(top,.86),{rot:[0,s*.5,0]});
 }
 if(look.bib){
  ball('chest',[0,.95,.135],[.125,.13,.05],pants);ball('chest',[0,.94,.18],[.052,.042,.014],shade(pants,.8));
  for(const s of [-1,1]){rigid(roll([[s*.09,1.0,.158,.021,.012],[s*.115,1.13,.06,.021,.012],[s*.1,1.1,-.1,.021,.012],[s*.06,.88,-.178,.021,.012]],pants,{radial:6,rings:10}),'chest');ball('chest',[s*.088,1.02,.168],[.019,.019,.012],C('#e8c670'),{seg:7})}
 }else for(let i=0;i<3;i++)ball(i<2?'chest':'spine',[0,1.055-i*.105,[.137,.172,.19][i]],[.017,.017,.011],look.coat?C('#8f9aa6'):shade(trim,.75),{seg:7});

 // ---- arms, hands, legs, shoes ----
 for(const s of [-1,1]){
  const n=s<0?'L':'R',a=arm[n].map(q=>q.map(v=>v/H)),l=leg[n].map(q=>q.map(v=>v/H)),dn=[s*.012,-.05,.008];
  const bare=look.shorts&&!look.coat;   // summer clothes: short sleeves as well
  add(roll([[a[0][0]-s*.03,a[0][1]-.005,0,.07,.076],[...a[0].map((v,i)=>(v+a[1][i])/2),.069],[...a[1],.063]],top,{radial:10,cap0:3}),['uarm'+n,'farm'+n,'chest']);
  add(roll([[...a[1],.063],[...a[1].map((v,i)=>(v+a[2][i])/2),.058],[...a[2],.056]],bare?skin:top,{radial:10}),['farm'+n,'uarm'+n]);
  const at=bare?a[1]:a[2],cuff=ring(bare?.06:.054,.016,trim,{});cuff.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0,0,1),new THREE.Vector3(...a[2]).sub(new THREE.Vector3(...a[1])).normalize()));rigid(cuff.translate(...V3(...at)),'farm'+n);
  ball('hand'+n,a[2].map((v,i)=>v+dn[i]),[.054,.064,.05],skin,{seg:10,dark:.82});ball('hand'+n,[a[2][0]-s*.035,a[2][1]-.035,a[2][2]+.045],[.02,.036,.021],skin,{rot:[-.6,0,s*.4],seg:7,dark:.85});
  const sh=look.shorts,k=l[1];
  add(roll([[l[0][0],.68,0,.1,.112],[l[0][0]*1.03,.52,.004,.1,.106],[...k,sh?.1:.088]],pants,{radial:10,cap0:2}),['thigh'+n,'shin'+n,'hips']);
  add(roll([[...k,sh?.07:.088],[l[1][0],.25,-.004,sh?.064:.084],[...l[2],sh?.058:.086]],sh?skin:pants,{radial:10}),['shin'+n,'thigh'+n]);
  rigid(ring(sh?.062:.08,.02,sh?C('#f1e8d6'):shade(boots,1.3),{pos:V3(l[2][0],.145,0),rot:[Math.PI/2,0,0]}),'shin'+n);
  ball('foot'+n,[l[2][0]*1.05,.075,.045],[.092,.078,.142],boots,{seg:12,dark:.6});ball('foot'+n,[l[2][0]*1.05,.02,.047],[.096,.022,.148],shade(boots,.5),{seg:10});
 }

 // ---- head ----
 const Y=1.425,R=[.25,.238,.232],face=(x,y,out=0)=>[x,y,R[2]*Math.sqrt(Math.max(0,1-(x/R[0])**2-((y-Y)/R[1])**2))+out];
 const blush=[Math.min(1,skin[0]*1.08),skin[1]*.6,skin[2]*.55],skull=xform(blobGeo(S(R[0]),S(R[1]),S(R[2]),{seg:18,low:shade(skin,.86),high:skin}),{pos:V3(0,Y,0)});
 {const p=skull.attributes.position,c=skull.attributes.color;for(let i=0;i<p.count;i++){const d=Math.hypot(Math.abs(p.getX(i)/H)-.145,p.getY(i)/H-1.37)/.062,k=p.getZ(i)>0?.6*Math.max(0,1-d*d):0;if(k)c.setXYZ(i,...mixc([c.getX(i),c.getY(i),c.getZ(i)],blush,k))}}
 rigid(skull,'head');
 rigid(roll([[0,1.14,0,.062],[0,1.24,0,.066]],shade(skin,.84),{rings:2}),'neck');
 ball('head',face(0,1.395,.014),[.036,.033,.034],mixc(skin,blush,.3),{seg:10,dark:.85});
 for(const s of [-1,1]){ball('head',[s*.247,1.415,-.005],[.03,.05,.042],skin,{dark:.8});
  ball('head',face(s*.09,1.527,.006),[.042,.012,.014],shade(hair,.9),{rot:[-.35,s*.38,s*.03],seg:8})}
 rigid(roll([-1,-.5,0,.5,1].map(t=>[...face(t*.062,1.322+t*t*.024,.001),.0075]),[.16,.045,.04],{radial:5,rings:8}),'head');
 if(look.beard){for(const s of [-1,1])ball('head',face(s*.036,1.352,.012),[.044,.021,.018],hair,{rot:[0,s*.2,s*.3],seg:8});for(let i=-2;i<=2;i++)ball('head',[i*.062,1.235+i*i*.02,.158-i*i*.02],[.05,.052,.048],hair,{seg:8})}

 // ---- hair: a pressed cap plus rolls and balls ----
 const hs=look.hairStyle||'short',hatOn=look.hat&&look.hat!=='none',lock=(at,r,rot)=>ball('head',at,Array.isArray(r)?r:[r,r,r],hair,{seg:8,dark:.6,rot});
 if(hs!=='bald'){
  ball('head',[0,1.452,-.036],[.262,.234,.242],hair,{seg:14,dark:.6,noise:.03});
  if(!hatOn&&hs!=='curly')for(let i=0;i<4;i++)lock([-.12+i*.078,1.622-Math.abs(i-1.2)*.017,.125],[.062,.036,.05],[.5,0,.5-i*.2]);   // swept fringe
 }else if(!hatOn)for(const s of [-1,1])for(let i=0;i<3;i++)lock([s*(.236-i*.03),1.42+i*.01,-.05-i*.07],.05);
 if(hs==='long')for(let i=-3;i<=3;i++){const a=i*.42,x=Math.sin(a)*.215,z=-Math.cos(a)*.2-.02;rigid(roll([[x,1.5,z,.056],[x*1.1,1.32,z*1.08,.058],[x*1.02,1.14+Math.abs(i)*.012,z*1.12,.032]],shade(hair,i%2?.95:.78),{radial:7,cap1:2}),'head')}
 if(hs==='bun'){lock([0,hatOn?1.36:1.7,hatOn?-.29:-.075],.088);if(!hatOn)rigid(ring(.06,.018,C('#cf6a62'),{pos:V3(0,1.642,-.06),rot:[Math.PI/2-.3,0,0]}),'head')}
 if(hs==='pigtails')for(const s of [-1,1]){rigid(ring(.03,.016,C('#e2b957'),{pos:V3(s*.268,1.4,-.06),rot:[0,Math.PI/2,0]}),'head');lock([s*.315,1.37,-.06],.066);lock([s*.33,1.285,-.055],.052);lock([s*.328,1.22,-.05],.035)}
 if(hs==='curly'){const n=hatOn?9:22;for(let i=0;i<n;i++){const a=i*2.4,k=hatOn?0:i/n,y=1.4+k*.27,q=Math.sqrt(Math.max(.02,1-((y-1.44)/.26)**2));const z=Math.cos(a)*.215*q-.05;if(z>.1&&y<1.58)continue;lock([Math.sin(a)*.245*q,y,z],.064+.012*(i%3))}}

 // ---- hats and glasses ----
 if(look.hat==='wide'){
  const hc=C(look.hatColor||'#b8a06a'),at={pos:V3(0,1.545,-.012),rot:[-.13,0,0]};
  const brim=lathe([[S(.2),S(-.012)],[S(.3),S(-.014)],[S(.385),S(-.004)],[S(.408),S(.014)],[S(.392),S(.032)],[S(.3),S(.022)],[S(.2),S(.03)]],{seg:22,color:()=>hc}),p=brim.attributes.position;
  for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),q=(x*x+z*z)/S(.4)**2,sx=x*x/(x*x+z*z);p.setY(i,p.getY(i)+q*S(.085*sx-.03*(1-sx)))}brim.computeVertexNormals();
  const crown=roll([[0,-.02,0,.272,.262],[0,.06,0,.262,.25],[0,.14,0,.232,.22],[0,.185,0,.17,.165]],hc,{radial:16,rings:6,cap1:2,cap0:0});
  const cp=crown.attributes.position;for(let i=0;i<cp.count;i++){const y=cp.getY(i)/H;if(y>.1)cp.setY(i,cp.getY(i)-S(.075)*Math.exp(-((cp.getX(i)/S(.07))**2))*Math.min(1,(y-.1)/.1))}crown.computeVertexNormals();   // pinched crease along the top
  for(const g of [brim,crown,lathe([[S(.268),S(.02)],[S(.284),S(.03)],[S(.282),S(.066)],[S(.262),S(.074)]],{seg:16,color:()=>C('#7a4634')})])rigid(xform(g,at),'head');
 }
 if(look.hat==='cap'){const hc=C(look.hatColor||'#3c4a6a');ball('head',[0,1.53,-.018],[.268,.18,.255],hc,{seg:16});ball('head',[0,1.535,.245],[.17,.02,.125],shade(hc,.85),{seg:12,rot:[.16,0,0]});ball('head',[0,1.71,-.018],[.028,.018,.028],shade(hc,.75),{seg:7})}
 const EY=1.452,EX=.088;
 if(look.glasses){const gc=[.09,.06,.06];for(const s of [-1,1]){const q=face(s*EX,EY,.036);rigid(ring(.062,.0085,gc,{pos:V3(...q),rot:[0,s*.3,0]}),'head');rigid(roll([[s*.147,EY+.01,.2,.007],[s*.25,EY+.005,.04,.007]],gc,{radial:5,rings:2}),'head')}rigid(roll([[-.03,EY+.008,.272,.007],[.03,EY+.008,.272,.007]],gc,{radial:5,rings:1}),'head')}

 // ---- gear ----
 if(look.belt){const lc=C('#6d4433');add(ring(.205,.024,lc,{pos:V3(0,.765,0),rot:[Math.PI/2,0,0],scale:[1.03,.9,1]}),['hips','spine'],2.5);ball('hips',[0,.765,.202],[.034,.028,.014],C('#e8c670'));for(const s of [-1,1])ball('hips',[s*.175,.72,.115],[.046,.052,.036],lc,{rot:[0,s*.9,0]})}
 if(look.scarf){const sc=C(look.scarf);rigid(ring(.088,.032,sc,{pos:V3(0,1.158,.004),rot:[Math.PI/2-.12,0,0]}),'chest');const knot=blobGeo(S(.095),S(.1),S(.022),{seg:10,low:shade(sc,.8),high:sc}),p=knot.attributes.position;for(let i=0;i<p.count;i++)p.setX(i,p.getX(i)*Math.max(.12,Math.min(1,.62+p.getY(i)/S(.13))));knot.computeVertexNormals();rigid(xform(knot,{pos:V3(0,1.075,.148),rot:[-.3,0,0]}),'chest')}
 if(look.pack){const big=look.radio,pc=C(big?'#4f8f86':['#b5583f','#5f7398','#8a6a45'][Math.round(H*40)%3]),str=C('#7a4d36');
  ball('chest',[0,.96,-.235],[.185,big?.215:.17,.12],pc,{seg:14});ball('chest',[0,big?1.09:1.06,-.25],[.178,.075,.125],shade(pc,1.2),{seg:12});ball('chest',[0,.89,-.345],[.105,.08,.05],shade(pc,.85),{seg:10});ball('chest',[0,1.035,-.37],[.022,.032,.016],C('#e8c670'),{seg:7});
  if(big){rigid(roll([[-.2,1.2,-.27,.066],[.2,1.2,-.27,.066]],C('#ecdcb8'),{radial:10,rings:3,cap0:2,cap1:2}),'chest');for(const s of [-1,1])rigid(ring(.066,.013,str,{pos:V3(s*.11,1.2,-.27),rot:[0,Math.PI/2,0]}),'chest')}
  for(const s of [-1,1])rigid(roll([[s*.115,1.08,-.14,.024,.014],[s*.122,1.145,-.02,.024,.014],[s*.122,1.05,.13,.024,.014],[s*.15,.88,.14,.024,.014],[s*.185,.82,.02,.02,.014]],str,{radial:5,rings:9}),'chest')}
 if(look.radio){ball('chest',[.125,1.0,.165],[.034,.05,.022],[.05,.05,.055],{rot:[0,.4,0]});rigid(roll([[.145,1.03,.155,.007],[.145,1.12,.15,.005]],[.05,.05,.055],{radial:5,rings:1}),'chest');ball('chest',[-.1,1.045,.142],[.024,.024,.012],C('#e8c670'),{seg:8})}
 if(look.lanyard){rigid(roll([[-.07,1.14,.085,.008],[-.045,1.04,.16,.008],[0,.95,.19,.008],[.045,1.04,.16,.008],[.07,1.14,.085,.008]],C('#4f8fae'),{radial:5,rings:12}),'chest');ball('chest',[0,.925,.198],[.036,.044,.01],[.92,.9,.82])}
 if(look.stetho){rigid(roll([[-.075,1.17,-.01,.012],[-.08,1.09,.13,.012],[-.02,.97,.195,.012],[.04,.95,.195,.012]],[.1,.11,.14],{radial:6,rings:12}),'chest');rigid(roll([[.075,1.17,-.01,.012],[.085,1.09,.125,.012],[.04,.97,.19,.012]],[.1,.11,.14],{radial:6,rings:8}),'chest');ball('chest',[.04,.925,.2],[.028,.028,.014],[.6,.62,.66])}
 if(look.clipboard){const x=arm.L[2][0]/H+.03;ball('handL',[x,.72,.115],[.1,.13,.013],C('#a5704c'),{rot:[.2,0,.1]});ball('handL',[x,.715,.127],[.08,.105,.01],[.92,.9,.82],{rot:[.2,0,.1],dark:.95});ball('handL',[x-.012,.83,.155],[.03,.014,.014],[.45,.45,.48])}
 if(look.bucket){const x=arm.R[2][0]/H+.012;rigid(xform(lathe([[0,0],[S(.07),0],[S(.095),S(.13)],[S(.108),S(.137)],[S(.1),S(.148)],[S(.085),S(.14)],[S(.06),S(.03)]],{seg:14,color:()=>C('#7f9bb0')}),{pos:V3(x,.48,.045)}),'handR');const hd=new THREE.TorusGeometry(S(.09),S(.008),5,12,Math.PI);paintColor(hd,[.35,.3,.28]);rigid(xform(hd,{pos:V3(x,.61,.045)}),'handR')}
 if(look.camera){for(const s of [-1,1])rigid(roll([[s*.075,1.145,.08,.01],[s*.09,1.04,.165,.01],[s*.05,.93,.205,.01]],[.12,.08,.07],{radial:5,rings:6}),'chest');ball('chest',[0,.905,.215],[.066,.048,.036],[.1,.1,.12]);ball('chest',[0,.9,.252],[.032,.032,.022],[.3,.32,.38]);ball('chest',[.035,.957,.215],[.014,.012,.012],C('#cf6a62'),{seg:6})}

 rig.finish();
 const body=soundNormals(mergeGeometries(parts.map(g=>{g.deleteAttribute('uv');return g}),false));
 const mesh=new THREE.SkinnedMesh(body,mats.people());mesh.name='body';mesh.add(rig.root);mesh.bind(rig.skeleton());mesh.castShadow=true;mesh.receiveShadow=true;body.computeBoundingSphere();body.boundingSphere.radius*=1.15;
 // eyes are separate so they can blink
 const eg=animalEye(S(.043),C('#6b4226'),shade(skin,.8),.95),eyeMat=eyeMaterial();eyeMat.userData.noClay=true;
 for(const s of [-1,1]){const m=new THREE.Mesh(eg,eyeMat);m.name=s<0?'eyeL':'eyeR';m.rotation.y=s*.2;m.position.set(...V3(...face(s*EX,EY,-.006))).sub(new THREE.Vector3(0,S(1.2),0));rig.map.head.add(m)}
 const group=new THREE.Group();group.add(mesh);group.userData.height=S(look.hat==='wide'?1.8:1.7);
 return {group,H};
}

function controller(root){
 const B=n=>root.getObjectByName(n);
 const b={hips:B('hips'),spine:B('spine'),chest:B('chest'),neck:B('neck'),head:B('head'),uL:B('uarmL'),uR:B('uarmR'),fL:B('farmL'),fR:B('farmR'),tL:B('thighL'),tR:B('thighR'),sL:B('shinL'),sR:B('shinR'),ftL:B('footL'),ftR:B('footR')};
 const eyes=[B('eyeL'),B('eyeR')];const baseY=b.hips.position.y,TH=baseY*.412,SH=baseY*.397;   // thigh and shin lengths
 const st={t:Math.random()*20,phase:0,move:0,work:0,carry:0,photo:0,talk:0,blink:0,nb:2};
 return {state:st,update(dt,ctx={}){
  st.t+=dt;const T=st.t;st.move=damp(st.move,ctx.moving?1:0,7,dt);st.work=damp(st.work,ctx.pose==='work'?1:0,6,dt);st.carry=damp(st.carry,ctx.carrying?1:0,6,dt);st.photo=damp(st.photo,ctx.pose==='photo'?1:0,6,dt);st.talk=damp(st.talk,ctx.pose==='talk'?1:0,6,dt);
  const m=st.move,w=st.work,pose=Math.max(st.carry,st.photo);
  st.phase+=dt*(7.6+(ctx.run?2.4:0))*(m>.05?1:0)*(ctx.speedScale??1);const p=st.phase,s=Math.sin(p),c=Math.cos(p);
  const amp=.62*m*(1-w*.8);
  b.tL.rotation.x=-s*amp;b.tR.rotation.x=s*amp;
  b.sL.rotation.x=Math.max(0,-c)*.95*m+w*.05;b.sR.rotation.x=Math.max(0,c)*.95*m+w*.05;
  // The hips glide along nearly level, highest when one leg passes under the body, and the knee of the leg that stands
  // gives way as much as that takes. (Hips that ride on a straight leg drop by a hand's breadth every step: a hop.)
  const reach=(t,k)=>TH*Math.cos(t.rotation.x)+SH*Math.cos(t.rotation.x+k.rotation.x),walk=m*(1-w*.8),high=(TH+SH)*(1-walk*(.105-.02*Math.cos(2*p)));
  for(const [t,k] of [[b.tL,b.sL],[b.tR,b.sR]])for(let i=0;i<3;i++){const far=reach(t,k);if(far<=high)break;const e=Math.acos(high/far)*(i?.35:.8);t.rotation.x-=e;k.rotation.x+=2*e}
  b.hips.position.y=baseY-(TH+SH-high)-w*.05;b.hips.rotation.y=s*.12*m;b.hips.rotation.z=s*.03*m;
  b.ftL.rotation.x=-(b.tL.rotation.x+b.sL.rotation.x)*.5;b.ftR.rotation.x=-(b.tR.rotation.x+b.sR.rotation.x)*.5;
  b.spine.rotation.y=-s*.14*m;b.spine.rotation.x=.04*m+w*.5;b.chest.rotation.x=w*.2;
  const swing=s*.55*m*(1-pose);
  const poseL=-1.05*st.carry-1.35*st.photo-1.0*w+Math.sin(T*3.4)*.18*w+Math.sin(T*2.1)*.35*st.talk-.5*st.talk;
  const poseR=-1.05*st.carry-1.35*st.photo-1.0*w-Math.sin(T*3.4)*.18*w+Math.sin(T*2.6+1)*.3*st.talk-.5*st.talk;
  b.uL.rotation.x=swing+poseL;b.uR.rotation.x=-swing+poseR;
  b.fL.rotation.x=-.12*m-1.0*st.carry-1.1*st.photo-.5*w-.7*st.talk;b.fR.rotation.x=-.12*m-1.0*st.carry-1.2*st.photo-.5*w-.4*st.talk;
  b.uL.rotation.z=.08+.12*st.talk;b.uR.rotation.z=-.08-.12*st.talk;
  // breathing and idle life
  const br=Math.sin(T*1.9)*.008;b.chest.scale.set(1+br,1+br*1.4,1+br);
  const look2=Math.sin(T*.35)*.35*(1-m);b.head.rotation.y=look2+Math.sin(p*.5)*-.05*m;b.head.rotation.x=Math.sin(T*.5)*.04-.12*w+(-.25*st.photo);b.neck.rotation.y=look2*.4;
  b.hips.rotation.x=Math.sin(T*.4)*.01*(1-m);
  st.nb-=dt;if(st.nb<=0){st.blink=.13;st.nb=2+Math.random()*4}st.blink=Math.max(0,st.blink-dt);const bs=st.blink>0?.1:1;for(const e of eyes)if(e)e.scale.y=damp(e.scale.y,bs,40,dt);
 }};
}
export function makeHuman(look){
 const key=JSON.stringify(look);
 if(!cache.has(key))cache.set(key,build(look));
 const proto=cache.get(key);
 const group=SkeletonUtils.clone(proto.group);
 group.traverse(o=>{if(!o.isMesh)return;const p=o.geometry?.attributes?.position?.count||0;if(p<180)o.castShadow=false});
 group.userData.rig=controller(group,look);group.userData.height=proto.group.userData.height;group.userData.isHuman=true;
 return group;
}
export const makeRole=role=>makeHuman(LOOKS[role]||LOOKS.keeper);
export const makeVisitor=i=>makeHuman(visitorLook(i));
