#!/usr/bin/env node
// Browser check of the sound in the exported web build: serves
// dist/godot (or --dir), opens it in headless Chromium with
// ?audiotest, and checks that
//   - no sound starts before the first click (the page's AudioContext
//     is not running, no buffer source started),
//   - after a click the context runs and the title music starts,
//   - a long burst of automatic fire stays under the voice limits
//     (16 gunshot voices in the gate, 32 players, as Web Audio sources),
//   - every event kind plays without a console error.
//
//   node tools/audio/web-check.mjs [--dir dist/godot]
import { spawn } from 'node:child_process';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/node-tools/node_modules/playwright');
const opt = { dir: join(ROOT, 'dist', 'godot'), port: '8766' };
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length - 1; i++) if (argv[i].startsWith('--')) opt[argv[i].slice(2)] = argv[i + 1];

const server = spawn('python3', ['-m', 'http.server', opt.port, '--bind', '127.0.0.1', '--directory', resolve(opt.dir)], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
await sleep(800);
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM || '/opt/pw-browsers/chromium',
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'],
});
let failed = false;
const check = (ok, what) => { console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}`); if (!ok) failed = true; };

try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 754 } });
  const errors = [];
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', e => errors.push(String(e)));
  // Count the page's audio contexts and its playing buffer sources.
  await page.addInitScript(() => {
    const A = window.AudioContext;
    window.__ctxs = [];
    window.AudioContext = class extends A { constructor(...a) { super(...a); window.__ctxs.push(this); } };
    window.__src = { started: 0, live: 0, maxLive: 0 };
    // A source is live from start() until it ends or is stopped (a
    // stopped, disconnected source may never send 'ended').
    const P = AudioBufferSourceNode.prototype, start = P.start, stop = P.stop;
    const done = n => { if (n.__live) { n.__live = false; window.__src.live--; } };
    P.start = function (...a) {
      const s = window.__src;
      s.started++; s.live++; s.maxLive = Math.max(s.maxLive, s.live);
      this.__live = true;
      this.addEventListener('ended', () => done(this));
      return start.apply(this, a);
    };
    P.stop = function (...a) { done(this); return stop.apply(this, a); };
  });
  await page.goto(`http://127.0.0.1:${opt.port}/index.html?audiotest`);
  const state = () => page.evaluate(() => window.dpState || null);
  for (let i = 0; i < 240 && !((await state()) || {}).screen; i++) await sleep(500);
  check(((await state()) || {}).screen === 'Title', 'title screen');
  await sleep(1500);
  const audio = async () => { await page.evaluate(() => window.dpAudio.state()); return page.evaluate(() => window.dpAudioState); };
  const before = await page.evaluate(() => ({ ctx: window.__ctxs.map(c => c.state), src: window.__src.started }));
  check(!before.ctx.includes('running') || before.src === 0, `nothing plays before a click (contexts ${before.ctx.join(',') || 'none'}, sources ${before.src})`);
  check((await audio()).unlocked === false, 'player locked before a click');

  const box = await page.locator('#canvas').boundingBox();
  await page.mouse.click(box.x + 20, box.y + box.height - 20);
  await sleep(2500);
  const after = await page.evaluate(() => ({ ctx: window.__ctxs.map(c => c.state), src: window.__src.started }));
  const a = await audio();
  check(a.unlocked === true, 'player unlocked by the click');
  check(after.ctx.includes('running'), `AudioContext running after the click (${after.ctx.join(',')})`);
  check(a.key === 'title' && after.src > before.src, `title music playing (key ${a.key}, sources started ${after.src})`);

  // Automatic fire: six guns every frame for four seconds.
  await page.evaluate(() => { window.__src.maxLive = window.__src.live; });
  const base = await page.evaluate(() => window.__src.live);
  let maxShots = 0;
  for (let f = 0; f < 240; f++) {
    await page.evaluate(() => window.dpAudio.play(JSON.stringify(['rifle', 'smg', 'mg', 'pistol', 'ak', 'shotgun'].map((w, i) => ({ t: 'shot', w, x: 100 + i * 150 })))));
    if (f % 10 === 0) maxShots = Math.max(maxShots, (await audio()).live_shots);
    await sleep(16);
  }
  const src = await page.evaluate(() => window.__src);
  check(maxShots > 0 && maxShots <= 16, `gunshot gate at most 16 voices (max ${maxShots})`);
  check(src.maxLive - base <= 32 + 4, `Web Audio sources from effects within the 32-voice pool (max ${src.maxLive - base} over the music)`);

  const kinds = ['shell', 'hit', 'zatk', 'hhurt', 'pin', 'clink', 'roll', 'swap', 'roar', 'spit', 'pickup', 'thud', 'bhit', 'wclr', 'squelch',
    'siren', 'scream', 'crackle', 'titleSting', 'explosion', 'grenade'].map(t => ({ t }));
  kinds.push({ t: 'reload', w: 'rifle', dur: 1900 }, { t: 'zdie', zt: 'runner' }, { t: 'groan', zt: 'walker' }, { t: 'hdie', deep: 0.3 },
    { t: 'melee', m: 'axe' }, { t: 'swish', m: 'knife' }, { t: 'mbreak', m: 'bat' }, { t: 'heliStart', intensity: 0.7 }, { t: 'heliStop' },
    { t: 'windStart' }, { t: 'windStop' }, { t: 'staticStart', level: 0.8 }, { t: 'staticStop' }, { t: 'chatter', pitch: 'high', syllables: 4 });
  for (const k of kinds) { await page.evaluate(j => window.dpAudio.play(j), JSON.stringify(k)); await sleep(60); }
  await sleep(1500);
  check(errors.length === 0, `no console errors${errors.length ? ': ' + errors.slice(0, 5).join(' | ') : ''}`);
} catch (e) {
  console.log(`FAIL ${e.message}`);
  failed = true;
} finally {
  await browser.close();
  server.kill();
}
process.exit(failed ? 1 : 0);
