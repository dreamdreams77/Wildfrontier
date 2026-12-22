// Offline and save-file check in headless Chromium: loads the game, cuts the network, reloads, then round-trips a save file.
// Usage: node tools/offline-check.cjs <baseUrl>
const { chromium } = require('playwright'); const fs = require('fs');
const base = process.argv[2] || 'http://localhost:5198/Wildfrontier/'; let bad = 0;
const t = (n, ok, d = '') => { if (!ok) bad++; console.log((ok ? 'PASS ' : 'FAIL ') + n + ' ' + d); };
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const ctx = await b.newContext({ viewport: { width: 390, height: 800 }, hasTouch: true, isMobile: true, acceptDownloads: true });
  const p = await ctx.newPage(); const errors = []; p.on('pageerror', e => errors.push(e.message));
  const up = () => p.waitForFunction(() => window.__wild && window.__wild.world.animals.length >= 36 && document.getElementById('loading').classList.contains('done'), null, { timeout: 40000 });
  await p.goto(base + '?quality=low&nointro', { waitUntil: 'domcontentloaded' }); await up();
  await p.waitForFunction(() => navigator.serviceWorker.controller, null, { timeout: 20000 });
  t('the offline copy installs', await p.evaluate(async () => { const k = (await caches.keys()).find(x => x !== 'wildfrontier-fonts'); return (await (await caches.open(k)).keys()).length >= 8; }));
  t('the page has an app manifest with icons', await p.evaluate(async () => { const l = document.querySelector('link[rel=manifest]').href, m = await (await fetch(l)).json(); return (await Promise.all(m.icons.map(i => fetch(new URL(i.src, l))))).every(r => r.ok); }));
  const failed = global.failed = []; p.on('requestfailed', r => failed.push(r.url().slice(0, 100)));
  await ctx.setOffline(true);
  await p.reload({ waitUntil: 'domcontentloaded' }); await up();
  t('the game starts with no network', !failed.some(u => u.startsWith(base)), failed.join(' '));
  await p.evaluate(() => { const s = window.__wild.sanct.state; s.funds = 7777; });
  await p.evaluate(() => document.getElementById('moreBtn').click());
  const [dl] = await Promise.all([p.waitForEvent('download'), p.click('[data-file=save]')]);
  const path = await dl.path(), file = JSON.parse(fs.readFileSync(path, 'utf8'));
  t('saving writes a file', file.game === 'wild-frontier' && Math.round(file.sanctuary.state.funds) >= 7700, dl.suggestedFilename());
  await p.evaluate(() => { window.__wild.sanct.state.funds = 5; });
  let asked = ''; p.on('dialog', d => { asked = d.message(); d.accept(); });
  const load = async f => { await p.evaluate(() => { document.getElementById('moreSheet').hidden && document.getElementById('moreBtn').click(); }); const [c] = await Promise.all([p.waitForEvent('filechooser'), p.click('[data-file=load]')]); await c.setFiles(f); };
  await load({ name: 'bad.json', mimeType: 'application/json', buffer: Buffer.from('{"game":"x"}') }); await p.waitForTimeout(500);
  t('a wrong file is refused', /not a Wild Frontier/.test(await p.evaluate(() => document.getElementById('toast').textContent)) && !asked);
  await Promise.all([p.waitForNavigation({ waitUntil: 'domcontentloaded', timeout: 20000 }), load({ name: 'ok.json', mimeType: 'application/json', buffer: fs.readFileSync(path) })]); await up();
  t('loading a file brings the game back', await p.evaluate(() => window.__wild.sanct.state.funds) > 7000, asked);
  t('no page errors', !errors.length, errors.join(' | ')); await b.close(); process.exit(bad ? 1 : 0);
})().catch(e => { console.log('FAIL', e.message.slice(0, 400), global.failed || ''); process.exit(1); });
