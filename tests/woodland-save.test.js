import test from 'node:test';
import assert from 'node:assert/strict';
import { createSimulation } from '../src/simulation.js';
import { createSanctuary } from '../src/sanctuary.js';
import { createRescue } from '../src/rescue.js';
import { readSaveFile } from '../src/savefile.js';

const game=()=>{const sim=createSimulation(),s=createSanctuary(sim),r=createRescue(sim,s);return {sim,s,r}};
const copy=g=>JSON.parse(JSON.stringify(g.s.serialize()));
const play=(g,min)=>{for(let m=0;m<min;m+=30){g.sim.tick(30);g.s.tick(30)}};

test('woodland work, the fawn in recovery and research come back',()=>{
  const g=game();const {sim}=g;
  for(const f of ['serviceWater','restoreCover','enrichHabitat','restoreRiparian','installNestBoxes','installCameraTraps','conductPollinatorSurvey','startBreedingProgram'])assert.ok(sim[f]().ok,f);
  sim.select('fawn-01');for(const a of ['assess','stabilize','transport','examine','woundCare','rehab'])assert.ok(sim.act(a).ok,a);
  assert.ok(sim.scheduleFeed('fawn-01','09:15').ok);sim.startMission('fox');play(g,1440*4);
  const b=game();assert.ok(b.s.restore(copy(g)));
  assert.deepEqual(JSON.parse(JSON.stringify(b.sim.serialize())),JSON.parse(JSON.stringify(sim.serialize())));
  const fawn=b.sim.animals.find(a=>a.id==='fawn-01');assert.equal(fawn.stage,'rehabilitating');assert.equal(fawn.rehabSessions,1);
  assert.equal(b.sim.time,sim.time);assert.equal(b.sim.day,sim.day);assert.equal(b.sim.serviceWater().ok,false,'finished work is not offered twice');
  play(g,600);play(b,600);assert.equal(b.sim.restoration,sim.restoration);assert.equal(b.sim.habitat.water,sim.habitat.water,'the game continues the same way');
});

test('kits, migrants and herons are kept, and their missions still work',()=>{
  const g=game();g.sim.restore({n:{researchScore:100},f:{researchCentreUnlocked:true}});
  for(const id of ['habitat','wetland','highland','migration'])assert.ok(g.sim.runResearchProject(id).ok,id);play(g,1440*4);
  assert.ok(g.sim.familyTree.length>0);const b=game();assert.ok(b.s.restore(copy(g)));
  assert.deepEqual(b.sim.animals.map(a=>a.id).sort(),g.sim.animals.map(a=>a.id).sort());assert.equal(b.sim.getResearchCentre().records.highland,true);assert.ok(b.sim.startMission('heron-survey').ok);
});

test('an open rescue keeps its animal instead of being lost on reload',()=>{
  const g=game();const c=g.r.report('songbird');const b=game();assert.ok(b.s.restore(copy(g)));b.r.tick();
  assert.equal(b.r.caseOf(c.id).phase,'reported');const a=b.sim.animals.find(x=>x.id===c.animalIds[0]);assert.ok(a.hidden);assert.equal(a.rescueCase,c.id);
});

test('a save from before this still loads, with the right day',()=>{
  const g=game();play(g,1440*6);const old=copy(g);delete old.woodland;const b=game();assert.ok(b.s.restore(old));
  assert.equal(b.sim.day,g.sim.day);assert.equal(b.sim.animals.find(a=>a.id==='fawn-01').stage,'sighted');
});

test('damaged woodland data is repaired, never fatal',()=>{
  const g=game();
  for(const w of ['x',[],{animals:'x',n:[],f:3},{animals:[null,{id:'fawn-01',health:'x',stage:'eaten',name:7,scale:-4,habitatPosition:[1,null]},{id:'z',kind:'dragon'},{id:'k',kind:'fox',history:5,traits:{}},{id:'k',kind:'fox'}],n:{minutes:-5,weatherIndex:99,seasonIndex:1e8,restoration:NaN},habitat:{water:'wet'},missions:[null,{id:'q',status:'active'}],log:[1],familyTree:[{}],feedingSchedule:{'fawn-01':'99:99'},selectedId:'nobody'}]){
    const save=copy(g);save.woodland=w;const b=game();assert.ok(b.s.restore(save));play(b,1440);
    for(const a of b.sim.animals)for(const k of ['health','stress','nutrition'])assert.ok(a[k]>=0&&a[k]<=100,a.id+' '+k);
    assert.equal(b.sim.animals.filter(a=>a.id==='fawn-01').length,1);assert.ok(!b.sim.animals.some(a=>a.id==='z'));assert.equal(typeof b.sim.weather.name,'string');assert.equal(b.sim.selected().name,'Awi');
  }
});

test('markup in a save file is made harmless',()=>{
  const g=game();const s=copy(g);s.woodland.animals[0].name='<img src=x onerror="alert(1)">';
  const r=readSaveFile(JSON.stringify({game:'wild-frontier',format:1,savedAt:'',sanctuary:s}));assert.ok(r.ok);assert.ok(!/[<>"]/.test(r.sanctuary.woodland.animals[0].name));
});
