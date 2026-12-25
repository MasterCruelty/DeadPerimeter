#!/usr/bin/env node
// Browser check of the sound in the exported web build: serves
// dist (or --dir), opens it in headless Chromium with
// ?audiotest, and checks that
//   - no sound starts before the first click (the page's AudioContext
//     is not running, no buffer source started),
//   - after a click the context runs and the title music starts,
//   - a long burst of automatic fire stays under the voice limits
//     (16 gunshot voices in the gate, 32 players, as Web Audio sources),
//   - every event kind plays without a console error,
//   - with the music and the ambience off, every effect is heard: its level at the
//     speakers is measured one by one, and a burst does not clip.
//
//   node tools/audio/web-check.mjs [--dir dist]
import { spawn } from 'node:child_process';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/node-tools/node_modules/playwright');
const opt = { dir: join(ROOT, 'dist'), port: '8766' };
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
      if (this.loop) s.loops = (s.loops || 0) + 1;
      this.__live = true;
      this.addEventListener('ended', () => done(this));
      return start.apply(this, a);
    };
    P.stop = function (...a) { done(this); return stop.apply(this, a); };
    // Everything that reaches the speakers also feeds an analyser.
    const connect = AudioNode.prototype.connect;
    AudioNode.prototype.connect = function (dest, ...r) {
      if (dest instanceof AudioDestinationNode) {
        const c = dest.context;
        if (!c.__an) { c.__an = c.createAnalyser(); c.__an.fftSize = 8192; window.__an = c.__an; }
        connect.call(this, c.__an);
      }
      return connect.call(this, dest, ...r);
    };
    window.__level = () => {
      if (!window.__an) return 0;
      const d = new Float32Array(window.__an.fftSize);
      window.__an.getFloatTimeDomainData(d);
      return Math.sqrt(d.reduce((a, v) => a + v * v, 0) / d.length);
    };
  });
  await page.goto(`http://127.0.0.1:${opt.port}/index.html?audiotest`);
  const state = () => page.evaluate(() => window.dpState || null);
  for (let i = 0; i < 240 && !((await state()) || {}).screen; i++) await sleep(500);
  check(((await state()) || {}).screen === 'Title', 'title screen');
  await sleep(1500);
  const audio = async () => { await page.evaluate(() => window.dpAudio.state()); return page.evaluate(() => window.dpAudioState); };
  const before = await page.evaluate(() => ({ ctx: window.__ctxs.map(c => c.state), src: window.__src.started, level: window.__level() }));
  check(before.src === 0 && before.level === 0, `nothing plays before a click (contexts ${before.ctx.join(',') || 'none'}, sources ${before.src}, level ${before.level})`);
  check((await audio()).unlocked === false, 'player locked before a click');

  const box = await page.locator('#canvas').boundingBox();
  await page.mouse.click(box.x + 20, box.y + box.height - 20);
  await sleep(2500);
  const after = await page.evaluate(() => ({ ctx: window.__ctxs.map(c => c.state), src: window.__src.started }));
  let level = 0;
  for (let i = 0; i < 10; i++) { level = Math.max(level, await page.evaluate(() => window.__level())); await sleep(200); }
  check(level > 0.002, `sound reaches the output after the click (RMS ${level.toFixed(4)})`);
  const a = await audio();
  check(a.unlocked === true, 'player unlocked by the click');
  check(after.ctx.includes('running'), `AudioContext running after the click (${after.ctx.join(',')})`);
  check(a.key === 'title', `title music playing (key ${a.key})`);
  // The music is mixed by the engine (its audio worklet), not as Web
  // Audio buffer sources, which loop with a seam.
  check((await page.evaluate(() => window.__src.started)) === 0, 'the music plays through the engine mixer, no sample sources');

  // Automatic fire: six guns every frame for four seconds, while the
  // page records its frame intervals (against four quiet seconds).
  const frames = async () => {
    const fr = (await page.evaluate(() => window.__frames.splice(0))).slice(5).sort((x, y) => x - y);
    return `median ${fr[fr.length >> 1].toFixed(1)} ms, 95th ${fr[Math.floor(fr.length * 0.95)].toFixed(1)} ms, max ${fr[fr.length - 1].toFixed(1)} ms`;
  };
  await page.evaluate(() => {
    window.__frames = [];
    let last = performance.now();
    const f = t => { window.__frames.push(t - last); last = t; if (window.__frames.length < 100000) requestAnimationFrame(f); };
    requestAnimationFrame(f);
  });
  for (let f = 0; f < 240; f++) { await page.evaluate(() => 0); await sleep(16); }
  console.log(`     frames, quiet: ${await frames()}`);
  await page.evaluate(() => { window.__src.maxLive = window.__src.live; });
  const base = await page.evaluate(() => window.__src.live);
  let maxShots = 0;
  for (let f = 0; f < 240; f++) {
    await page.evaluate(() => window.dpAudio.play(JSON.stringify(['rifle', 'smg', 'mg', 'pistol', 'ak', 'shotgun'].map((w, i) => ({ t: 'shot', w, x: 100 + i * 150 })))));
    if (f % 10 === 0) maxShots = Math.max(maxShots, (await audio()).live_shots);
    await sleep(16);
  }
  const src = await page.evaluate(() => window.__src);
  console.log(`     frames, burst: ${await frames()}`);
  check(maxShots > 0 && maxShots <= 16, `gunshot gate at most 16 voices (max ${maxShots})`);
  check(src.maxLive - base <= 32 + 4, `Web Audio sources from effects within the 32-voice pool (max ${src.maxLive - base} over the music)`);

  const kinds = ['shell', 'hit', 'zatk', 'hhurt', 'pin', 'clink', 'roll', 'swap', 'roar', 'spit', 'pickup', 'thud', 'bhit', 'wclr', 'squelch',
    'siren', 'scream', 'crackle', 'titleSting', 'explosion', 'grenade',
    'bite', 'door', 'fall', 'ricochet', 'stone', 'step'].map(t => ({ t }));
  kinds.push({ t: 'reload', w: 'rifle', dur: 1900 }, { t: 'zdie', zt: 'runner' }, { t: 'groan', zt: 'walker' }, { t: 'hdie', deep: 0.3 },
    { t: 'melee', m: 'axe' }, { t: 'melee', m: 'knife' }, { t: 'melee', m: 'bat' }, { t: 'melee', m: 'machete' }, { t: 'melee', m: 'axe', zt: 'tank', kill: true },
    ...['runner', 'spitter', 'tank', 'brute'].flatMap(zt => ['groan', 'zatk', 'zdie', 'hit'].map(t => ({ t, zt }))),
    { t: 'roar', boss: true }, { t: 'clink', m: 'wood' }, { t: 'bhit', m: 'wood' }, { t: 'acid' }, { t: 'stone' }, { t: 'swish', m: 'knife' }, { t: 'mbreak', m: 'bat' }, { t: 'heliStart', intensity: 0.7 }, { t: 'heliStop' },
    { t: 'windStart' }, { t: 'windStop' }, { t: 'staticStart', level: 0.8 }, { t: 'staticStop' }, { t: 'chatter', pitch: 'high', syllables: 4 },
    { t: 'ui', n: 'click' }, { t: 'ui', n: 'confirm' }, { t: 'ui', n: 'build' });
  for (const k of kinds) { await page.evaluate(j => window.dpAudio.play(j), JSON.stringify(k)); await sleep(60); }
  await sleep(1500);
  // One line in every voice of the cast (measured below with the rest).
  const said = [['Fort Omega, do you copy. Over.', { npc: 'command' }], ["The wall is coming apart! I can patch it after, just keep them off it!", { npc: 'jun' }],
    ['Radio check. Get what you need and get back to the van.', { npc: 'hale' }], ['This is Colonel Voss. Turn back, Omega, or be buried with the dead.', { npc: 'voss' }],
    ...[['Alpha', 115], ['Bravo', 160], ['Delta', 235], ['Iris', 115], ['Nova', 160]].map(([name, pitch]) => ['Reloading!', { soldier: { name, id: 1 }, pitch }])]
    .map(([line, who]) => ({ t: 'say', line, who }));

  // Each effect alone, music off: started is not enough, it must reach
  // the speakers.
  await page.evaluate(() => {
    window.__peak = 0;
    const d = new Float32Array(8192);
    setInterval(() => { window.__an.getFloatTimeDomainData(d); for (const v of d) window.__peak = Math.max(window.__peak, Math.abs(v)); }, 60);
  });
  const peak = async (ms, evs) => {
    await page.evaluate(() => { window.__peak = 0; });
    if (evs) await page.evaluate(j => window.dpAudio.play(j), JSON.stringify(evs));
    await sleep(ms);
    return page.evaluate(() => window.__peak);
  };
  const m = (await state()).buttons.Music;
  await page.mouse.click(box.x + m[0], box.y + m[1]);
  await page.evaluate(() => window.dpAudio.quiet());
  await sleep(4000);
  const floor = await peak(500);
  check(floor < 0.001, `silence with the music and the ambience off (peak ${floor.toFixed(5)})`);
  const heard = [], silent = [];
  for (const k of [...['rifle', 'smg', 'mg', 'pistol', 'ak', 'shotgun', 'sniper', 'revolver', 'hunting', 'dbarrel'].map(w => ({ t: 'shot', w, x: 450 })), ...kinds.filter(k => !/Stop$/.test(k.t)), ...said]) {
    // The one before has to be over, or its tail would hide a mute one.
    for (let i = 0; i < 25 && await peak(200) > 0.002; i++);
    const v = await peak(/Start$/.test(k.t) ? 2000 : k.t === 'reload' ? 1100 : k.t === 'say' ? 900 : 420, k);
    if (/Start$/.test(k.t)) { await page.evaluate(j => window.dpAudio.play(j), JSON.stringify({ t: k.t.replace('Start', 'Stop') })); await sleep(2500); }
    (v > 0.004 ? heard : silent).push(`${k.w || (k.who ? k.who.npc || k.who.soldier.name : k.t)} ${v.toFixed(3)}`);
  }
  console.log(`     peaks: ${heard.join(', ')}`);
  check(silent.length === 0, `every effect is heard${silent.length ? ', silent: ' + silent.join(', ') : ` (${heard.length})`}`);
  let top = 0;
  for (let f = 0; f < 12; f++) top = Math.max(top, await peak(120, ['rifle', 'shotgun', 'mg', 'sniper'].map(w => ({ t: 'shot', w, x: 450 })).concat({ t: 'explosion' })));
  check(top > 0.1 && top <= 1.1, `shots and explosions together do not clip (peak ${top.toFixed(2)})`);
  const mute = (await audio()).unvoiced;
  check(mute.length === 0, `every line has its voice${mute.length ? ', not: ' + mute.join(', ') : ''}`);
  check(errors.length === 0, `no console errors${errors.length ? ': ' + errors.slice(0, 5).join(' | ') : ''}`);
} catch (e) {
  console.log(`FAIL ${e.message}`);
  failed = true;
} finally {
  await browser.close();
  server.kill();
}
process.exit(failed ? 1 : 0);
