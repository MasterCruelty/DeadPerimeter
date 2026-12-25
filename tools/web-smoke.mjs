#!/usr/bin/env node
// Browser smoke test of the Godot web build: serves dist (or the
// folder given with --dir) on localhost, opens it in headless Chromium
// with a software WebGL2 (SwiftShader), waits for the title screen,
// switches the language, begins an operation, deploys the first wave
// and plays it out to the command center, checks CONTINUE, then fails on
// any console error. --perf <wave> then measures the frame rate of a
// crowded wave (window.dpTest = {wave}) and writes it to <out>/perf.json.
//
//   node tools/web-smoke.mjs [--dir dist] [--out smoke-out]
//   --base sub/   the build is in a sub-folder of --dir
//   options: --locale it-IT (browser language), --dpr 2 (device pixel ratio),
//   --size 390x844 (the window),
//   --quality high|medium|low (graphics level of the perf run; default automatic)
//
// Screenshots: <out>/title-en.png, title-it.png, command.png, siege.png,
// command-it.png, command-en.png, expedition*.png, briefing / victory /
// gameover-<lang>.png,
// title-continue.png, manual.png, confirm.png, perf-wave<N>.png. Needs python3 (http.server) and
// Playwright with Chromium (PLAYWRIGHT / CHROMIUM env vars override
// where they are).
import { spawn } from 'node:child_process';
import { mkdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/node-tools/node_modules/playwright');

const opt = { dir: join(ROOT, 'dist'), out: 'smoke-out', port: '8765', base: '', locale: 'en-US', dpr: '1', perf: '', nofx: '', only: '', quality: '', size: '1280x754' };
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length - 1; i++) if (argv[i].startsWith('--')) opt[argv[i].slice(2)] = argv[i + 1];
const out = resolve(opt.out);
mkdirSync(out, { recursive: true });

const server = spawn('python3', ['-m', 'http.server', opt.port, '--bind', '127.0.0.1', '--directory', resolve(opt.dir)], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
await sleep(800);
// A port already in use would silently test whatever is served there.
if (server.exitCode !== null) { console.error(`FAIL port ${opt.port} is taken (use --port)`); process.exit(1); }

const errors = [];
const logs = [];
const launch = { args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] };
if (process.env.CHROMIUM !== '') launch.executablePath = process.env.CHROMIUM || '/opt/pw-browsers/chromium';
const browser = await chromium.launch(launch);
let failed = false;
const check = (ok, what) => { console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}`); if (!ok) failed = true; };

try {
  const ctx = await browser.newContext({ viewport: { width: Number(opt.size.split('x')[0]), height: Number(opt.size.split('x')[1]) }, deviceScaleFactor: Number(opt.dpr), locale: opt.locale });
  const page = await ctx.newPage();
  page.on('console', m => { logs.push(`[${m.type()}] ${m.text()}`); if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', e => errors.push(String(e)));

  const gl = await page.evaluate(() => {
    const c = document.createElement('canvas').getContext('webgl2');
    return c ? c.getParameter(c.RENDERER) : null;
  }).catch(() => null);
  console.log(`WebGL2 renderer before load: ${gl}`);

  const t0 = Date.now();
  await page.goto(`http://127.0.0.1:${opt.port}/${opt.base}index.html`);
  const state = () => page.evaluate(() => window.dpState || null);
  const waitFor = async (pred, what, ms = 60000) => {
    const end = Date.now() + ms;
    for (;;) {
      const s = await state();
      if (s && pred(s)) return s;
      if (Date.now() > end) throw new Error(`timed out waiting for ${what}; last state ${JSON.stringify(s)}`);
      await sleep(250);
    }
  };
  const click = async (name, page_ = page) => {
    await sleep(600);   // the layout and window.dpState settle
    const page = page_;
    const state = () => page.evaluate(() => window.dpState || null);
    const dpr = await page.evaluate(() => window.devicePixelRatio);
    const box = await page.locator('#canvas').boundingBox();
    // Scroll the page (wheel over the canvas) until the target is in view.
    for (let i = 0; ; i++) {
      const s = await state();
      const p = s.buttons[name];
      if (!p) throw new Error(`no button ${name} on ${s.screen}: ${Object.keys(s.buttons)}`);
      const y = p[1] / dpr;
      if ((y > 8 && y < box.height - 8) || i > 40) {
        await page.mouse.click(box.x + p[0] / dpr, box.y + y);
        return;
      }
      await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
      await page.mouse.wheel(0, y < 8 ? -240 : 240);
      await sleep(350);
    }
  };
  // Runs `act` and reloads the page in the very call that sets the
  // document's language to `lang`.
  const leaveOn = async (lang, act) => {
    await page.evaluate(l => {
      new MutationObserver(() => { if (document.documentElement.lang === l) location.reload(); })
        .observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });
      window.dpLeaving = true;
    }, lang);
    await act();
    const end = Date.now() + 30000;
    while (await page.evaluate(() => window.dpLeaving === true).catch(() => true)) {
      if (Date.now() > end) throw new Error('the page did not reload');
      await sleep(100);
    }
  };
  const shot = async name => { await sleep(900); await page.screenshot({ path: join(out, name) }); };

  let s;
  if (opt.only !== 'perf') {
    s = await waitFor(x => x.screen === 'Title', 'the title screen', 120000);
    console.log(`title screen after ${((Date.now() - t0) / 1000).toFixed(1)} s`);
    const want = opt.locale.slice(0, 2) === 'it' ? 'it' : 'en';
    check(s.lang === want, `language follows the browser (${opt.locale} -> ${s.lang})`);
    check(!s.buttons.Continue, 'no CONTINUE without a save');
    await sleep(1500);
    await page.screenshot({ path: join(out, 'title-en.png') });

    if (want === 'it') { await click('Lang_en'); await waitFor(x => x.lang === 'en', 'English'); }
    await click('Lang_it');
    s = await waitFor(x => x.lang === 'it' && x.buttons.Lang_it, 'Italian');
    await sleep(800);
    await page.screenshot({ path: join(out, 'title-it.png') });
    check(true, 'language switched to Italian');

    await click('Manual');
    await sleep(800);
    await page.screenshot({ path: join(out, 'manual.png') });
    await click('Manual');

    const before = (await state()).music;
    await click('Music');
    s = await waitFor(x => x.music !== before, 'music toggle');
    check(s.music === !before, 'music toggles');

    const popup = ctx.waitForEvent('page', { timeout: 20000 }).catch(() => null);
    await click('Donate');
    const p = await popup;
    check(!!p, `donate opens a new tab${p ? ' (' + p.url() + ')' : ''}`);
    if (p) await p.close();

    await click('Begin');
    s = await waitFor(x => x.screen === 'Command', 'the command center');
    await sleep(1500);
    await page.screenshot({ path: join(out, 'command.png') });
    check(true, 'BEGIN OPERATION leads to the command center');

    await click('Deploy');
    s = await waitFor(x => x.screen === 'Siege', 'the siege');
    await sleep(9000);
    await page.screenshot({ path: join(out, 'siege.png') });
    s = await state();
    check(!!s.perf, `the siege runs (${JSON.stringify(s.perf)})`);
    // A first run opens with the training, which holds the wave back.
    check(!!s.buttons.SkipDrill, 'the first wave opens with the training');
    await click('SkipDrill');
    // Wave 1 plays out (six walkers) and returns to the command center.
    s = await waitFor(x => x.screen === 'Command', 'wave 1 cleared', 240000);
    check(true, 'wave 1 cleared, back at the command center');

    // The management screens in both languages (wave 2 is a sortie day).
    await shot('command-it.png');
    await click('Lang_en');
    await waitFor(x => x.lang === 'en', 'English');
    await shot('command-en.png');
    s = await state();
    console.log(`command center page build (language switch): ${s.buildMs} ms`);
    await click('Expedition');
    s = await waitFor(x => x.screen === 'Expedition', 'the expedition screen');
    await shot('expedition.png');
    await click('Pick_0');
    await click('Place_conv');
    await shot('expedition-picked.png');
    await click('Launch');
    // The sortie: out past the first buildings and back to the van.
    s = await waitFor(x => x.screen === 'Sortie', 'the sortie');
    await sleep(2500);
    await shot('sortie.png');
    const sortie = () => page.evaluate(() => window.dpSortie || null);
    const holdKey = async (k, ms) => { await page.keyboard.down(k); await sleep(ms); await page.keyboard.up(k); };
    console.log(`sortie start: ${JSON.stringify(await sortie())}`);
    for (let i = 0; i < 20 && ((await sortie()) || {}).x < 560; i++) await holdKey('d', 800);
    for (let i = 0; i < 30 && ((await sortie()) || {}).state === 'active'; i++) await holdKey('a', 800);
    const so = await sortie();
    check(so && so.state !== 'active', `the sortie ends (${JSON.stringify(so && { state: so.state, x: so.x, fps: so.fps, scriptMs: so.scriptMs })})`);
    await waitFor(x => x.buttons && x.buttons.ReturnBtn, 'RETURN TO BASE');
    await shot('sortie-end.png');
    await click('ReturnBtn');
    s = await waitFor(x => x.screen === 'Expedition' && !x.buttons.Launch, 'the sortie result');
    await shot('expedition-result.png');
    check(true, 'a sortie goes out and comes back with its result');
    await click('Back');
    s = await waitFor(x => x.screen === 'Command', 'back to the command center');
    await click('Lang_it');
    await waitFor(x => x.lang === 'it', 'Italian again');
    await shot('command-after-sortie-it.png');
    s = await state();
    console.log(`command center page build after a sortie: ${s.buildMs} ms`);

    // The page goes away the moment the language has changed: nothing the
    // player did may be lost (core/web_store.gd).
    await leaveOn('en', () => click('Lang_en'));
    s = await waitFor(x => x.screen === 'Title' && x.buttons.Continue, 'CONTINUE after saving', 120000);
    check(s.lang === 'en', 'a language changed as the page closes is kept');
    await sleep(800);
    await page.screenshot({ path: join(out, 'title-continue.png') });
    check(true, 'CONTINUE shows after a save');
    const level = s.graphics;
    await click('Graphics');
    s = await waitFor(x => x.graphics !== level, 'the graphics level');
    const chosen = s.graphics;

    // Persistence across a reload (IndexedDB): language and save survive.
    await page.reload();
    s = await waitFor(x => x.screen === 'Title', 'the title screen after reload', 120000);
    check(s.lang === 'en', 'language remembered after reload');
    check(!!s.buttons.Continue, 'save remembered after reload');
    check(s.graphics === chosen, `graphics level remembered after reload (${chosen})`);
    await click('Continue');
    s = await waitFor(x => x.screen === 'Command', 'CONTINUE -> command center');
    check(true, 'CONTINUE loads the operation');

    // Over a save, NEW OPERATION asks first; CANCEL keeps the save.
    await page.reload();
    await waitFor(x => x.screen === 'Title' && x.buttons.Continue, 'the title screen', 120000);
    await click('Begin');
    s = await waitFor(x => x.buttons.Yes && x.buttons.No, 'the confirmation');
    await page.screenshot({ path: join(out, 'confirm.png') });
    await click('No');
    s = await waitFor(x => !x.buttons.Yes, 'the confirmation to close');
    check(s.screen === 'Title' && !!s.buttons.Continue, 'CANCEL keeps the saved operation');
  }

  if (opt.only !== 'perf') {
    // The end screens, each in a fresh page (window.dpTest.screen).
    // In the browser's language (run with --locale it-IT for Italian).
    for (const [scr, name] of [['briefing', 'Briefing'], ['victory', 'Victory'], ['gameover', 'GameOver']]) {
      const pe = await ctx.newPage();
      pe.on('pageerror', e => errors.push(String(e)));
      pe.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
      await pe.addInitScript(([sc]) => { window.dpTest = { screen: sc }; }, [scr]);
      await pe.goto(`http://127.0.0.1:${opt.port}/${opt.base}index.html`);
      const end = Date.now() + 120000;
      let x = null;
      while (Date.now() < end) { x = await pe.evaluate(() => window.dpState || null); if (x && x.screen === name) break; await sleep(250); }
      check(!!x && x.screen === name, `${scr} screen shows`);
      await sleep(1500);
      await pe.screenshot({ path: join(out, `${scr}-${x ? x.lang : 'x'}.png`) });
      await pe.close();
    }
  }

  if (opt.perf) {
    // A crowded wave in a fresh page: frame rate while it fills up.
    const pp = await ctx.newPage();
    await pp.addInitScript(([w, nofx, quality]) => { window.dpTest = { wave: w, nofx, quality }; }, [Number(opt.perf), !!opt.nofx, opt.quality]);
    pp.on('pageerror', e => errors.push(String(e)));
    await pp.goto(`http://127.0.0.1:${opt.port}/${opt.base}index.html`);
    const st = () => pp.evaluate(() => window.dpState || null);
    const until = async (pred, ms) => { const end = Date.now() + ms; for (;;) { const x = await st(); if (x && pred(x)) return x; if (Date.now() > end) throw new Error('perf: timed out, last ' + JSON.stringify(x)); await sleep(250); } };
    const tap = name => click(name, pp);
    await until(x => x.screen === 'Title', 120000);
    await tap('Begin');
    await sleep(1500);
    const y = await st();
    if (y.buttons.Yes) await tap('Yes');
    // Skip the opening cinematic.
    for (let i = 0; i < 6; i++) { await sleep(1500); await pp.keyboard.press('Space'); }
    await until(x => x.screen === 'Command', 120000);
    await sleep(4000);   // the command center prewarms the wave's frames
    await tap('Deploy');
    await until(x => x.screen === 'Siege', 30000);
    const samples = [];
    for (let i = 0; i < 24; i++) { await sleep(2500); const x = await st(); if (x.perf) samples.push(x.perf); }
    await pp.screenshot({ path: join(out, `perf-wave${opt.perf}.png`) });
    const fps = samples.map(x => x.fps);
    const rep = { wave: Number(opt.perf), samples, minFps: Math.min(...fps), meanFps: Math.round(fps.reduce((a, b) => a + b, 0) / fps.length), maxZombies: Math.max(...samples.map(x => x.zombies)) };
    (await import('node:fs')).writeFileSync(join(out, 'perf.json'), JSON.stringify(rep, null, 1));
    console.log(`perf wave ${rep.wave}: mean ${rep.meanFps} fps, min ${rep.minFps}, up to ${rep.maxZombies} zombies alive`);
  }

  check(errors.length === 0, `no console errors${errors.length ? ':\n  ' + errors.join('\n  ') : ''}`);
} catch (e) {
  check(false, e.message);
} finally {
  console.log('--- console ---\n' + logs.join('\n'));
  await browser.close();
  server.kill();
}
process.exit(failed ? 1 : 0);
