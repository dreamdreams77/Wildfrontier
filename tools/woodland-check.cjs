// Woodland saving in the real game (desktop layout): do woodland work, reload, compare; then the file buttons and "new sanctuary".
// Usage: node tools/woodland-check.cjs <baseUrl> [screenshot.png]
const { chromium } = require('playwright'); const fs = require('fs');
const base = process.argv[2] || 'http://localhost:5198/Wildfrontier/'; let bad = 0;
const t = (n, ok, d = '') => { if (!ok) bad++; console.log((ok ? 'PASS ' : 'FAIL ') + n + ' ' + d); };
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await (await b.newContext({ viewport: { width: 1280, height: 720 }, acceptDownloads: true })).newPage(); const errors = []; p.on('pageerror', e => errors.push(e.message)); p.on('dialog', d => d.accept());
  const up = () => p.waitForFunction(() => window.__wild && window.__wild.world.animals.length >= 36 && document.getElementById('loading').classList.contains('done'), null, { timeout: 40000 });
  const look = () => p.evaluate(() => { const { sim, world, rescue } = window.__wild, f = world.animals.find(a => a.userData.id === 'fawn-01'); return { stage: sim.animals.find(a => a.id === 'fawn-01').stage, inPen: Math.hypot(f.position.x + 10.3, f.position.z - 6.1) < 3, ticked: document.querySelectorAll('.task.complete').length, willow: world.art.willow.visible, boxes: world.art.nestBoxes.visible, restoration: sim.restoration, open: rescue.state.cases.filter(c => c.phase !== 'closed').length, busy: !!world.ranger.userData.rescueTarget }; });
  const reload = async go => { await Promise.all([p.waitForNavigation({ waitUntil: 'domcontentloaded', timeout: 20000 }), go()]); await up(); await p.waitForTimeout(1500); };
  await p.goto(base + '?quality=low&nointro', { waitUntil: 'domcontentloaded' }); await up();
  await p.evaluate(() => { for (const id of ['taskWater', 'taskCover', 'taskForage', 'taskRiparian', 'taskNests']) document.getElementById(id).click(); const { sim, rescue } = window.__wild; sim.select('fawn-01'); for (const a of ['assess', 'stabilize', 'transport', 'examine', 'woundCare']) sim.act(a); rescue.report('songbird'); });
  const before = await look(); await reload(() => p.reload({ waitUntil: 'domcontentloaded' })); const after = await look();
  t('the fawn is still in recovery, inside the pen', after.stage === 'rehabilitating' && after.inPen && !after.busy);
  t('finished field work stays finished and visible', after.ticked === 5 && after.willow && after.boxes && after.restoration >= before.restoration, JSON.stringify(after));
  t('an open rescue call survives', after.open >= 1);
  if (process.argv[3]) { await p.evaluate(() => window.__wild.world.focus(-10, 6)); await p.waitForTimeout(1500); await p.screenshot({ path: process.argv[3] }); }
  const act = async a => { await p.evaluate(() => { document.querySelector('.sanctuary-panel') || document.getElementById('sanctBtn').click(); }); await p.evaluate(x => document.querySelector('[data-act=' + x + ']').click(), a); };
  const [dl] = await Promise.all([p.waitForEvent('download', { timeout: 10000 }), act('savefile')]); const file = fs.readFileSync(await dl.path());
  await reload(() => act('reset')); const fresh = await look();
  t('a new sanctuary really starts over', fresh.stage === 'sighted' && fresh.ticked === 0 && !fresh.willow, JSON.stringify(fresh));
  const [c] = await Promise.all([p.waitForEvent('filechooser', { timeout: 10000 }), act('loadfile')]);
  await reload(() => c.setFiles({ name: 's.json', mimeType: 'application/json', buffer: file })); const back = await look();
  t('loading the file on desktop brings the woodland back', back.stage === 'rehabilitating' && back.ticked === 5 && back.willow);
  t('no page errors', !errors.length, errors.join(' | ')); await b.close(); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('FAIL', e.message.slice(0, 400)); process.exit(1); });
