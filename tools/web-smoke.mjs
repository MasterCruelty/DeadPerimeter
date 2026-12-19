#!/usr/bin/env node
// Browser smoke test of the Godot web build: serves dist/godot (or the
// folder given with --dir) on localhost, opens it in headless Chromium
// with a software WebGL2 (SwiftShader), waits for the title screen,
// switches the language, begins an operation, comes back and checks
// CONTINUE, then fails on any console error.
//
//   node tools/web-smoke.mjs [--dir dist/godot] [--out smoke-out]
//   node tools/web-smoke.mjs --dir dist --base godot/   (as on Pages)
//   options: --locale it-IT (browser language), --dpr 2 (device pixel ratio)
//
// Screenshots: <out>/title-en.png, title-it.png, stage.png,
// title-continue.png, manual.png, confirm.png. Needs python3 (http.server) and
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

const opt = { dir: join(ROOT, 'dist', 'godot'), out: 'smoke-out', port: '8765', base: '', locale: 'en-US', dpr: '1' };
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length - 1; i++) if (argv[i].startsWith('--')) opt[argv[i].slice(2)] = argv[i + 1];
const out = resolve(opt.out);
mkdirSync(out, { recursive: true });

const server = spawn('python3', ['-m', 'http.server', opt.port, '--bind', '127.0.0.1', '--directory', resolve(opt.dir)], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
await sleep(800);

const errors = [];
const logs = [];
const launch = { args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] };
if (process.env.CHROMIUM !== '') launch.executablePath = process.env.CHROMIUM || '/opt/pw-browsers/chromium';
const browser = await chromium.launch(launch);
let failed = false;
const check = (ok, what) => { console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}`); if (!ok) failed = true; };

try {
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 754 }, deviceScaleFactor: Number(opt.dpr), locale: opt.locale });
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
  const click = async name => {
    await sleep(600);   // the layout and window.dpState settle
    const s = await state();
    const p = s.buttons[name];
    if (!p) throw new Error(`no button ${name} on ${s.screen}: ${Object.keys(s.buttons)}`);
    const dpr = await page.evaluate(() => window.devicePixelRatio);
    const box = await page.locator('#canvas').boundingBox();
    await page.mouse.click(box.x + p[0] / dpr, box.y + p[1] / dpr);
  };

  let s = await waitFor(x => x.screen === 'Title', 'the title screen', 120000);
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

  const popup = ctx.waitForEvent('page', { timeout: 5000 }).catch(() => null);
  await click('Donate');
  const p = await popup;
  check(!!p, `donate opens a new tab${p ? ' (' + p.url() + ')' : ''}`);
  if (p) await p.close();

  await click('Begin');
  s = await waitFor(x => x.screen === 'Stage', 'the stage screen');
  await sleep(2500);
  await page.screenshot({ path: join(out, 'stage.png') });
  check(true, 'BEGIN OPERATION leads to the placeholder');

  await click('Back');
  s = await waitFor(x => x.screen === 'Title' && x.buttons.Continue, 'CONTINUE after saving');
  await sleep(800);
  await page.screenshot({ path: join(out, 'title-continue.png') });
  check(true, 'CONTINUE shows after a save');

  // Persistence across a reload (IndexedDB): language and save survive.
  await page.reload();
  s = await waitFor(x => x.screen === 'Title', 'the title screen after reload', 120000);
  check(s.lang === 'it', 'language remembered after reload');
  check(!!s.buttons.Continue, 'save remembered after reload');
  await click('Continue');
  s = await waitFor(x => x.screen === 'Stage', 'CONTINUE -> stage');
  check(true, 'CONTINUE loads the operation');

  // Over a save, NEW OPERATION asks first; CANCEL keeps the save.
  await click('Back');
  await waitFor(x => x.screen === 'Title' && x.buttons.Continue, 'the title screen');
  await click('Begin');
  s = await waitFor(x => x.buttons.Yes && x.buttons.No, 'the confirmation');
  await page.screenshot({ path: join(out, 'confirm.png') });
  await click('No');
  s = await waitFor(x => !x.buttons.Yes, 'the confirmation to close');
  check(s.screen === 'Title' && !!s.buttons.Continue, 'CANCEL keeps the saved operation');

  check(errors.length === 0, `no console errors${errors.length ? ':\n  ' + errors.join('\n  ') : ''}`);
} catch (e) {
  check(false, e.message);
} finally {
  console.log('--- console ---\n' + logs.join('\n'));
  await browser.close();
  server.kill();
}
process.exit(failed ? 1 : 0);
