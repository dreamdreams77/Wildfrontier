import * as THREE from 'three';
import { buildGround, buildSky, buildHorizon, makeWaterPlane, makeWaterDisc, updateWater } from './terrain.js';
import { makeOak, makePine, makeAcacia, makeBaobab, makeBush, makeBamboo, makeRock, makeLog, makeGrass, makeFlowers, makeFern, makeMushroom, makeReeds, makeWillow, makeMound, makeCushions, scatterMerged } from './vegetation.js';
import { makeCabin, makeRecoveryYard, makeClinic, makeResearchLodge, makeSafariGate, makeDeck, makeTrough, makeSignpost, makeBoardwalk, makeNestBox, makeCameraTrap, makeHighlandReserve, makeWetland, makeMeadowPatch } from './structures.js';
import { blobGeo } from './meshkit.js';
import { wind } from './materials.js';
import { onPath, creekDist, buildPebbles } from './paths.js';
import { CREEK, creekX, fallsLayout } from './kenney-layout.js';
import { rng } from './noise.js';
import { buildSavannaDetail } from './detail.js';
import { createAtmosphere } from './atmosphere.js';
import { buildKenneyLandmarks } from './kenney.js';
import { buildClayDiorama } from './claydiorama.js';
import { batchStatic } from './batch.js';
import { mats } from './materials.js';
import { lamp } from './structures.js';
import { clearSolids, addSolid, addWall, addRoom, addPool } from '../solids.js';

// Lays out the whole reserve: woodland, creek, savanna and every building, using the coordinates the game logic expects.
export function buildWorldArt(scene,{tier}={}){
 clearSolids();const art={};const F=tier.foliage,G=tier.grass;
 for(const m of [mats.leaf(),mats.leafDry(),lamp.mat])m.userData.live=true;   // recoloured at runtime
 art.ground=buildGround(scene,{tier});
 art.sky=buildSky(scene);
 const fog=scene.fog?scene.fog.color:new THREE.Color('#a9b7a0');
 art.horizon=buildHorizon(scene,fog);

 // ----- creek -----
 const creek=makeWaterPlane(5,40);creek.rotation.z=.28;creek.position.set(7,.06,0);scene.add(creek);art.creek=creek;
 const bridges=z=>Math.abs(z+8)<1.6||Math.abs(z-3.2)<1.6;
 const bankRocks=[];const rr=rng(8);for(let i=0;i<44;i++){const z=-18.5+i*.86,side=i%2?1:-1;if(bridges(z))continue;bankRocks.push([creekX(z)+side*(2.75+rr()*.7),0,z,rr()*6,.35+rr()*.5])}
 scene.add(scatterMerged(i=>makeRock(i+100,{size:.5+(i%3)*.12}),bankRocks));
 for(let i=0;i<9;i++){const ring=new THREE.Mesh(new THREE.RingGeometry(.16,.2,28),new THREE.MeshBasicMaterial({color:'#e8f4ea',transparent:true,opacity:.18,side:THREE.DoubleSide,depthWrite:false}));ring.rotation.x=-Math.PI/2;{const rz=-13+Math.floor(i/3)*8.5+(i%3);ring.position.set(creekX(rz)-1+(i%3)*.9,.09,rz)}ring.userData.phase=i*.71;ring.userData.base=.65+(i%3)*.12;scene.add(ring);(art.ripples||(art.ripples=[])).push(ring)}

 const off=(x,z,room=.25)=>onPath(x,z,room)||creekDist(x,z)<3;   // not a place to plant
 const bad=(x,z)=>(x>-24&&x<-16&&z>3&&z<13)||(x>-16&&x<-8&&z>3&&z<11)||(x>-26&&x<-16&&z>1.5&&z<8.5)||(x>-26&&x<-16&&z>-11&&z<-3);   // buildings
 // ----- woodland trees -----
 const treeAt=[];
 for(let i=0;i<22;i++){const x=-19+(i%6)*7.3,z=-18+Math.floor(i/6)*11.5;if(Math.abs(x)<7&&Math.abs(z)<9||off(x,z,1)||bad(x,z))continue;treeAt.push({x,z,s:.8+(i%4)*.17,seed:i,pine:z<-9&&i%2===0})}
 for(const t of treeAt){if(Math.hypot(t.x-1.1,t.z+20.4)<7)continue;   // keep the waterfall clear
  const tr=t.pine?makePine(t.seed,t.s*1.15):makeOak(t.seed,{scale:t.s,detail:F>.7?1:.6});tr.position.set(t.x,0,t.z);tr.rotation.y=t.seed;scene.add(tr);addSolid(t.x,t.z,t.s*(t.pine?.38:.5))}
 for(const [x,z,s,seed] of [[-10,1,1.5,4],[12,-8,1.35,2],[-15,-13,1.25,8]]){const t=makeOak(seed,{scale:s});t.position.set(x,0,z);scene.add(t);addSolid(x,z,.5*s)}
 const oak=makeOak(11,{scale:2.0});oak.position.set(-3,0,-5);scene.add(oak);art.oak=oak;addSolid(-3,-5,1);
 // framing forest around the reserve, merged into a few meshes
 const frame=[];const fr=rng(21);
 for(let i=0;i<Math.round(46*F);i++){const a=fr()*Math.PI*2;const ex=Math.cos(a),ez=Math.sin(a);const x=9+ex*(38+fr()*7)*(Math.abs(ex)>.7?1.2:1),z=ez*(25+fr()*6);if(x>14&&x<44&&Math.abs(z)<24)continue;frame.push([x,0,z,fr()*6,.9+fr()*.9]);const [fx,,fz,,fs]=frame.at(-1);addSolid(fx,fz,.45*fs)}
 scene.add(scatterMerged(i=>i%3?makePine(i,1.2+(i%5)*.12):makeOak(i+50,{scale:1,detail:.4}),frame));
 // ----- rocks, logs, mushrooms, ferns -----
 const rocks=[];for(let i=0;i<24;i++){const x=Math.sin(i*7.2)*17,z=Math.cos(i*4.8)*16;if(x>14||off(x,z,.6))continue;rocks.push([x,0,z,i,.35+(i%3)*.25]);if(i%3)addSolid(x,z,.35+(i%3)*.25)}
 scene.add(scatterMerged(i=>makeRock(i+3,{size:1}),rocks));
 const logs=[];for(let i=0;i<9;i++){const x=-17+(i*7.3)%31,z=-14+(i*11.7)%27;if(Math.abs(x+3)<4&&Math.abs(z+5)<4||off(x,z,1.2))continue;logs.push([x,0,z,(i*.83)%Math.PI,1])}
 scene.add(scatterMerged(i=>makeLog(i+1,1.8+(i%3)*.4),logs));
 const mush=[];for(let i=0;i<26;i++){const x=Math.sin(i*8.7)*19,z=Math.cos(i*6.1)*18;if(x>14||off(x,z))continue;mush.push([x,0,z,i,1.2])}
 scene.add(scatterMerged(i=>makeMushroom(i),mush));
 const ferns=[];for(let i=0;i<Math.round(60*F);i++){const x=Math.sin(i*13.1)*20,z=Math.cos(i*5.7)*18;if(x>14||off(x,z,.4))continue;ferns.push([x,0,z,i,.8+(i%3)*.3])}
 scene.add(scatterMerged(i=>makeFern(i),ferns));
 const reeds=[];for(let i=0;i<34;i++){const z=-17+i*1.02;if(bridges(z)||i%4===3)continue;for(const side of [-1,1])reeds.push([creekX(z)+side*(2.45+(i%3)*.3),0,z,i,.85])}
 scene.add(scatterMerged(i=>makeReeds(i,5),reeds));
 // moss mounds bank up against the trees and the reserve's edge
 const mounds=[],mr=rng(33);for(const [x,z,s] of treeAt.map(t=>[t.x,t.z,t.s]).concat([[-10,1,1.5],[-15,-13,1.25],[-3,-5,2]]))for(let k=0;k<2;k++){const a=mr()*6.28,d=s*(1.1+mr()*.7),mx=x+Math.cos(a)*d,mz=z+Math.sin(a)*d;if(!off(mx,mz,.9)&&!bad(mx,mz))mounds.push([mx,-.05,mz,mr()*6,.6+mr()*.7])}
 for(let i=0;i<Math.round(26*F);i++){const a=i/26/F*6.28,mx=-4+Math.cos(a)*(19+mr()*4),mz=Math.sin(a)*(19+mr()*4);if(mx<13&&!off(mx,mz,1.4)&&!bad(mx,mz))mounds.push([mx,-.1,mz,mr()*6,1.2+mr()*1.3])}
 scene.add(scatterMerged(i=>makeMound(i+1),mounds));
 // berry thicket, boardwalk, sedge
 const bushes=[];for(let i=0;i<7;i++)bushes.push([13+(i%3)*1.15,0,-9+Math.floor(i/3)*1.25,i,1.1]);scene.add(scatterMerged(i=>makeBush(i,{berries:true}),bushes));
 const bw=makeBoardwalk(9,1.65);bw.position.set(8,.12,10);bw.rotation.y=-.12;scene.add(bw);
 // trough, signpost
 const tr=makeTrough();tr.position.set(9,0,4);scene.add(tr);addWall(8.4,4,9.6,4,.33);const sp=makeSignpost();sp.position.set(-5,0,4);scene.add(sp);addSolid(-5,4,.12);
 // ----- buildings -----
 const cabin=makeCabin();cabin.position.set(-19,0,10);scene.add(cabin);
 const yard=makeRecoveryYard();yard.position.set(-12,0,7);scene.add(yard);
 const clinic=makeClinic();clinic.position.set(-21,0,5);scene.add(clinic);
 const lodge=makeResearchLodge();lodge.position.set(-21,0,-7);scene.add(lodge);
 addRoom(-19,10,3.4,2.8);addRoom(-21,5,9,7,3.9);addRoom(-21,-7,9,7.4,3.9);addRoom(-12,7,6.8,5.4,0,.1,'yard');
 const falls=fallsLayout(),fc=Math.cos(CREEK.angle),fs=Math.sin(CREEK.angle);addPool(falls.origin.x+falls.pool.z*fs,falls.origin.z+falls.pool.z*fc,falls.pool.r);   // plunge pool
 art.buildings={cabin,yard,clinic,lodge};

 // ----- grass and flowers (instanced, wind-animated) -----
 const gp=[];const gr=rng(4);
 for(let i=0;i<Math.round(3400*G);i++){const x=-30+gr()*46,z=-22+gr()*46;if(bad(x,z)||off(x,z))continue;gp.push([x,0,z])}
 art.grass=makeGrass(gp,{palette:['#56713f','#93a058']});scene.add(art.grass);
 const wet=(x,z)=>[[31,7,4.7,3.4],[25.5,8.2,2.6,1.9],[38,-10,5.8,4.2],[37,10,3.4,2.7]].some(([cx,cz,rx,rz])=>((x-cx)/rx)**2+((z-cz)/rz)**2<1);
 const sp2=[];for(let i=0;i<Math.round(3600*G);i++){const x=16+gr()*28,z=-20+gr()*40;if(wet(x,z)||onPath(x,z,.1))continue;sp2.push([x,0,z])}
 art.savannaGrass=makeGrass(sp2,{palette:['#a88f4e','#d6c07c'],height:.85});scene.add(art.savannaGrass);
 const fp=[];for(let i=0;i<Math.round(300*G);i++){const x=-16+gr()*30,z=-14+gr()*28;if(!bad(x,z)&&!off(x,z,.1))fp.push([x,0,z])}
 const cp=[];for(let i=0;i<Math.round(1000*G);i++){const x=-24+gr()*38,z=-20+gr()*40;if(!bad(x,z)&&!off(x,z,.3))cp.push([x,z])}
 art.cushions=makeCushions(cp);scene.add(art.cushions);art.pebbles=buildPebbles();scene.add(art.pebbles);
 art.flowers=makeFlowers(fp);scene.add(art.flowers);

 // ----- conservation projects (hidden until commissioned) -----
 art.nestBoxes=new THREE.Group();for(const x of [-8,-2,5]){const n=makeNestBox();n.position.set(x,0,-9+(x%3));art.nestBoxes.add(n)}art.nestBoxes.visible=false;scene.add(art.nestBoxes);
 art.cameraTraps=new THREE.Group();for(const [x,z] of [[-16,-7],[-13,-10],[-19,-3]]){const c=makeCameraTrap();c.position.set(x,0,z);art.cameraTraps.add(c)}art.cameraTraps.visible=false;scene.add(art.cameraTraps);
 art.willow=new THREE.Group();for(let i=0;i<9;i++){const w=makeWillow(i);w.position.set(4.4+(i%3)*.48,.05,7+Math.floor(i/3)*1.25);art.willow.add(w)}art.willow.visible=false;scene.add(art.willow);
 art.highland=makeHighlandReserve();art.highland.position.set(15,0,-13);art.highland.visible=false;scene.add(art.highland);{const on=()=>art.highland.visible;addPool(17.4,-10.7,1.9,on);for(let i=0;i<8;i++)addSolid(12+(i%4)*1.8+(i>3?1:0),-14.8-Math.floor(i/4)*1.5,1.2+(i%3)*.25,on)}
 art.wetland=makeWetland();art.wetland.position.set(-14,0,-11);art.wetland.visible=false;scene.add(art.wetland);addPool(-14,-11,2.3,()=>art.wetland.visible);
 art.meadow=makeMeadowPatch();art.meadow.position.set(-12,0,-2);art.meadow.visible=false;scene.add(art.meadow);

 // ----- savanna -----
 buildSavannaArt(scene);
 buildSavannaDetail(scene,art,{F,G});
 const movers=new Set([art.ground,art.creek,art.grass,art.savannaGrass,art.flowers,art.cushions,art.pebbles,art.sky.dome,art.nestBoxes,art.cameraTraps,art.willow,art.highland,art.wetland,art.meadow,...(art.ripples||[])]);
 art.batch=batchStatic(scene,scene.children.filter(o=>!movers.has(o)&&!o.isLight));

 // ----- ambient life: butterflies, fireflies, rain -----
 art.butterflies=[];
 const wingMats=['#e0b87a','#e8d8a0','#b8c8a0','#d890a8'].map(c=>new THREE.MeshStandardMaterial({color:c,roughness:.7,side:THREE.DoubleSide}));
 const wingGeo=blobGeo(.1,.012,.07,{seg:8,low:[.7,.7,.7],high:[1,1,1]});
 for(let i=0;i<13;i++){const grp=new THREE.Group();const home=new THREE.Vector3(Math.sin(i*8.1)*13,0,Math.cos(i*4.7)*12);grp.userData.home=home;grp.userData.phase=i*1.7;scene.add(grp);
  const wings=[];for(const side of [-1,1]){const pivot=new THREE.Group();grp.add(pivot);const m=new THREE.Mesh(wingGeo,wingMats[i%4]);m.position.x=side*.09;pivot.add(m);wings.push({mesh:pivot,side})}
  const body=new THREE.Mesh(new THREE.CapsuleGeometry(.012,.07,3,5),new THREE.MeshStandardMaterial({color:'#3a2a1c'}));body.rotation.x=Math.PI/2;grp.add(body);art.butterflies.push({group:grp,wings})}
 const nF=Math.round(26*Math.max(.5,F));const fpos=new Float32Array(nF*3);art.fireflyPhase=[];for(let i=0;i<nF;i++){fpos[i*3]=Math.sin(i*5.7)*16;fpos[i*3+1]=.5+(i%5)*.25;fpos[i*3+2]=Math.cos(i*7.3)*15;art.fireflyPhase.push(i*.61)}
 const fg=new THREE.BufferGeometry();fg.setAttribute('position',new THREE.BufferAttribute(fpos,3));
 art.fireflies=new THREE.Points(fg,new THREE.PointsMaterial({color:'#e0f0a0',size:.14,transparent:true,opacity:.9,blending:THREE.AdditiveBlending,depthWrite:false,sizeAttenuation:true}));art.fireflies.visible=false;scene.add(art.fireflies);
 const nR=Math.round(520*Math.max(.5,F));const rp=new Float32Array(nR*6);for(let i=0;i<nR;i++){const x=(Math.random()-.5)*60+8,y=Math.random()*18,z=(Math.random()-.5)*50;rp.set([x,y,z,x-.04,y+.7,z-.02],i*6)}
 const rg=new THREE.BufferGeometry();rg.setAttribute('position',new THREE.BufferAttribute(rp,3));
 art.rain=new THREE.LineSegments(rg,new THREE.LineBasicMaterial({color:'#cfe0ea',transparent:true,opacity:.35}));art.rain.visible=false;art.rain.frustumCulled=false;scene.add(art.rain);

 art.atmosphere=createAtmosphere(scene,{tier});
 art.diorama=buildClayDiorama(scene,art);
 art.ready=buildKenneyLandmarks(scene,art).then(()=>{batchStatic(scene,[art.kenney.group])}).catch(e=>console.warn('landmarks',e&&e.message));
 art.update=(t,dt,env,focus={x:24,z:0})=>{art.atmosphere.update(t,dt,env,focus);art.diorama.update(dt);if(art.kenney)art.kenney.update(t);
  wind.uTime.value=t;wind.uStrength.value=env.wind;updateWater(t);art.sky.update(dt);
  art.butterflies.forEach(({group,wings},i)=>{group.visible=(env.season==='Spring'||env.season==='Summer')&&!env.rain&&!env.night;const ph=t*.72+group.userData.phase;group.position.set(group.userData.home.x+Math.sin(ph)*.72,.65+Math.sin(ph*1.7)*.2+(i%4)*.22,group.userData.home.z+Math.cos(ph*.83)*.58);group.rotation.y=Math.sin(ph)*.65+Math.PI/2*0;wings.forEach(({mesh,side})=>{mesh.rotation.z=side*(.2+Math.abs(Math.sin(t*13+i))*1.05)})});
  art.fireflies.visible=env.glow;if(env.glow){art.fireflies.material.opacity=.5+Math.sin(t*2)*.3;const p=art.fireflies.geometry.attributes.position;for(let i=0;i<p.count;i++)p.setY(i,.45+((t*.12+i*.17)%1)*.9);p.needsUpdate=true}
  art.rain.visible=env.rain;if(env.rain){const p=art.rain.geometry.attributes.position;for(let i=0;i<p.count;i+=2){let y=p.getY(i)-dt*14;if(y<0)y+=18;p.setY(i,y);p.setY(i+1,y+.7)}p.needsUpdate=true}
  if(art.ripples)art.ripples.forEach((ring)=>{const ph=(t*.42+ring.userData.phase)%(Math.PI*2);ring.scale.setScalar(ring.userData.base*(.72+Math.sin(ph)*.28));ring.material.opacity=.06+Math.max(0,Math.sin(ph))*.14});
 };
 return art;
}

function buildSavannaArt(scene){
 // kopje
 const kop=[[0,0,0,1.5],[1.8,0,.8,1.1],[-1.6,0,.6,1.15],[.4,1.1,-.2,1.0],[-.3,0,-1.7,.9],[1.4,0,-1.2,.85]];
 for(const [x,y,z,s] of kop){const r=makeRock(Math.round(x*10+z),{size:s*1.2,mossy:false});r.position.set(24+x,y,-9.5+z);r.scale.y=1.25;scene.add(r);if(!y)addSolid(24+x,-9.5+z,s*1.2)}
 // acacias + baobab
 const acs=[[28,3,1.0],[33.5,-3.5,1.15],[27,-3,.9],[35.5,3,1.0],[30,-12,.85],[40,2,1.05],[34,-6.5,.8],[22,-1,.95],[39,13,.9],[29,13,.85]];
 for(const [x,z,s] of acs){const a=makeAcacia(Math.round(x*3+z),s);a.position.set(x,0,z);a.rotation.y=x;scene.add(a);addSolid(x,z,.33*s)}
 const bao=makeBaobab(1);bao.position.set(40,0,-3);scene.add(bao);addSolid(40,-3,1.4);
 // bamboo thicket for the tigers
 for(let i=0;i<6;i++){const b=makeBamboo(i+3,1);const a=i*2.399;b.position.set(21+Math.cos(a)*(1+((i*37)%10)*.2),0,12.5+Math.sin(a)*(.8+((i*13)%10)*.14));scene.add(b);addSolid(b.position.x,b.position.z,.42)}
 // water: waterhole, bamboo pool, soda lake, wallow
 const wh=makeWaterDisc(3.3,{sx:1.25,sz:.9});wh.position.set(31,.085,7);scene.add(wh);
 const whm=new THREE.Mesh(new THREE.CircleGeometry(3.9,36),new THREE.MeshStandardMaterial({color:'#8a6e48',roughness:1}));whm.rotation.x=-Math.PI/2;whm.scale.set(1.25,.9,1);whm.position.set(31,.07,7);whm.receiveShadow=true;scene.add(whm);
 const bp=makeWaterDisc(1.7,{sx:1.2,sz:.8});bp.position.set(25.5,.085,8.2);scene.add(bp);
 const lakeRim=new THREE.Mesh(new THREE.CircleGeometry(4.8,36),new THREE.MeshStandardMaterial({color:'#c4a6a4',roughness:1}));lakeRim.rotation.x=-Math.PI/2;lakeRim.scale.set(1.2,.85,1);lakeRim.position.set(38,.065,-10);lakeRim.receiveShadow=true;scene.add(lakeRim);
 const lake=makeWaterDisc(4.1,{color:'#d4a0b4',sx:1.2,sz:.85});lake.position.set(38,.085,-10);scene.add(lake);
 const wm=new THREE.Mesh(new THREE.CircleGeometry(2.6,28),new THREE.MeshStandardMaterial({color:'#5a4634',roughness:.5}));wm.rotation.x=-Math.PI/2;wm.scale.set(1.2,.9,1);wm.position.set(37,.07,10);scene.add(wm);
 // pools lie east-west, the lake and the wallow too
 addPool(31,7,2.7,null,1.1);addPool(25.5,8.2,1.2,null,.6);addPool(38,-10,3.2,null,1.6);
 // gate, deck, boardwalk
 const gate=makeSafariGate();gate.position.set(17,0,0);scene.add(gate);for(const s of [-1,1]){addSolid(17,s*2.6,.4);addWall(17,s*2.6,17,s*20.2,.12)}
 const deck=makeDeck();deck.position.set(26,0,5);scene.add(deck);addWall(24.9,4.8,27.1,4.8,1.15);
 const bw=makeBoardwalk(10,1.8);bw.position.set(18,.08,.2);bw.rotation.y=-.12+Math.PI/2*0+0;bw.scale.set(1,1,1.0);scene.add(bw);
 // termite mounds and boulders
 const bold=[];for(let i=0;i<14;i++){bold.push([17+((i*23.7)%26),0,-15+((i*17.3)%32),i,.4+(i%3)*.2]);if(i%3)addSolid(bold.at(-1)[0],bold.at(-1)[2],.4+(i%3)*.2)}scene.add(scatterMerged(i=>makeRock(i+60,{size:1,mossy:false}),bold));
}
