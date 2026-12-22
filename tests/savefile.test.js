import test from 'node:test';
import assert from 'node:assert/strict';
import { makeSaveFile, readSaveFile, applySaveFile, SAVE_KEYS } from '../src/savefile.js';
import { createSimulation } from '../src/simulation.js';
import { createSanctuary } from '../src/sanctuary.js';
import { workerSource } from '../tools/offline-plugin.js';

const memory=(init={},limit=Infinity)=>{const m=new Map(Object.entries(init));return {getItem:k=>m.has(k)?m.get(k):null,removeItem:k=>{m.delete(k)},setItem:(k,v)=>{let n=v.length;for(const [a,b] of m)if(a!==k)n+=b.length;if(n>limit)throw new Error('quota');m.set(k,v)},m}};
const game=()=>{const s=createSanctuary(createSimulation());s.state.funds=4321;s.state.day=9;return s};
const canLoad=d=>createSanctuary(createSimulation()).restore(d);

test('a save file carries the whole game to another device',()=>{
  const from=memory({[SAVE_KEYS.sanctuary]:JSON.stringify(game().serialize()),[SAVE_KEYS.journal]:'{"v":1,"entries":{}}'});
  const f=makeSaveFile(from,new Date(2026,11,22));assert.equal(f.name,'wild-frontier-day-9-2026-12-22.json');
  const r=readSaveFile(f.text,canLoad);assert.ok(r.ok);assert.equal(r.day,9);assert.ok(r.animals>5);
  const to=memory({[SAVE_KEYS.sanctuary]:'"old"'});assert.ok(applySaveFile(to,r));
  const s=createSanctuary(createSimulation());assert.ok(s.restore(JSON.parse(to.getItem(SAVE_KEYS.sanctuary))));assert.equal(s.state.funds,4321);
  assert.equal(to.getItem(SAVE_KEYS.sanctuary+'.backup'),'"old"','the replaced game is kept');assert.ok(to.getItem(SAVE_KEYS.journal));
  assert.equal(makeSaveFile(memory()),null);
});

test('wrong, damaged and future files are refused with a reason',()=>{
  const wrap=o=>JSON.stringify({game:'wild-frontier',format:1,savedAt:'x',...o});
  for(const t of ['','nope','[]','{"a":1}',wrap({}),wrap({sanctuary:{v:1}}),wrap({sanctuary:{v:1,state:{},animals:[]}}),wrap({format:2,sanctuary:game().serialize()})]){const r=readSaveFile(t,canLoad);assert.equal(r.ok,false,t.slice(0,40));assert.ok(r.message.length>10)}
});

test('running out of storage leaves the current game as it was',()=>{
  const a='"'+'a'.repeat(200)+'"',j='"journal"',store=memory({[SAVE_KEYS.sanctuary]:a,[SAVE_KEYS.journal]:j},500);
  assert.equal(applySaveFile(store,{sanctuary:{big:'x'.repeat(900)},journal:null}),false);
  assert.equal(store.getItem(SAVE_KEYS.sanctuary),a);assert.equal(store.getItem(SAVE_KEYS.journal),j);
});

test('the offline worker is valid script and lists every file under the site path',()=>{
  const src=workerSource('abc',['','assets/a.js'],'/Wildfrontier/');assert.doesNotThrow(()=>new Function('self','caches','location',src));
  assert.ok(src.includes('"assets/a.js"')&&src.includes("BASE='/Wildfrontier/'"));
});
