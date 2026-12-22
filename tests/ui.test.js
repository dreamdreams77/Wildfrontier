import test from 'node:test';
import assert from 'node:assert/strict';
import { GROUPS, groupOf } from '../src/sanctuary-ui.js';

test('the safari panel files each of its 13 pages in exactly one of four sections',()=>{
  const all=GROUPS.flatMap(g=>g.tabs.map(([k])=>k));
  assert.equal(GROUPS.length,4);assert.equal(all.length,13);assert.equal(new Set(all).size,13);
  assert.ok(GROUPS.every(g=>g.tabs.length<=5));assert.equal(groupOf('budget').id,'growth');assert.equal(groupOf('nope').id,'today');
});
