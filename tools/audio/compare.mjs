#!/usr/bin/env node
// Checks that the rendered files are the React engine's sounds: plays a
// few events live through the React AudioEngine on a running
// AudioContext in headless Chromium (unseeded, as in the game), records
// its output, and compares duration and spectral centroid with the
// variations in godot/audio/ (decoded with ffmpeg).
//
//   node tools/audio/compare.mjs
//
// Prints one line per sound (shots without the extras, which the
// files keep apart) and fails when a live take falls outside
// the spread of the rendered ones by more than the tolerance.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/node-tools/node_modules/playwright');
const esbuild = require(join(ROOT, 'node_modules', 'esbuild'));
const index = JSON.parse(readFileSync(join(ROOT, 'godot', 'audio', 'sounds.json'), 'utf8'));

// event in sounds.json → the engine call that makes it live.
const CASES = [
  ['shot.rifle.out', 'shot', ['rifle', 0, false]],
  ['shot.shotgun.in', 'shot', ['shotgun', 0, true]],
  ['shot.pistol.out', 'shot', ['pistol', 0, false]],
  ['melee.axe', 'melee', ['axe', 0, false]],
  ['groan.walker', 'groan', [0, 'walker', 0]],
  ['zdie.runner', 'zombieDie', ['runner', 0]],
  ['explosion', 'explosion', [0]],
  ['hdie.1', 'humanDie', [0, 1 / 3]],
];
const TAKES = 4;

const entry = `
import { AudioEngine } from ${JSON.stringify(join(ROOT, 'src/audio/AudioEngine.js'))};
window.live = async (fn, args, secs) => {
  const ctx = new AudioContext({ sampleRate: 32000 });
  await ctx.resume();
  const am = new AudioEngine(ctx);
  am.lastGroan = -1e9; am.lastHit = -1e9;
  am._shotGate = () => 1;   // the report alone: the files hold the extras apart
  // Tap the mix before the limiter, as the files are rendered.
  const rec = ctx.createScriptProcessor(4096, 2, 2), chunks = [];
  rec.onaudioprocess = e => chunks.push(Float32Array.from(e.inputBuffer.getChannelData(0)));
  am.master.connect(rec); rec.connect(ctx.destination);
  await new Promise(r => setTimeout(r, 300));
  const skip = chunks.length;
  am[fn](...args);
  await new Promise(r => setTimeout(r, secs * 1000));
  await ctx.close();
  const all = chunks.slice(skip), n = all.reduce((a, c) => a + c.length, 0), out = new Float32Array(n);
  let o = 0; for (const c of all) { out.set(c, o); o += c.length; }
  return Array.from(out);
};`;

function stats(x, sr) {
  // Duration: first to last 10 ms window whose RMS is within 30 dB of
  // the loudest. Centroid: magnitude-weighted mean frequency of a DFT
  // over the first 64 ms from the onset.
  const W = Math.round(sr * 0.01), rms = [];
  for (let i = 0; i + W <= x.length; i += W) { let e = 0; for (let j = 0; j < W; j++) e += x[i + j] * x[i + j]; rms.push(Math.sqrt(e / W)); }
  const top = Math.max(...rms), th = top * 0.0316;
  let wa = rms.findIndex(r => r > th), wb = rms.length - 1;
  while (wb > wa && rms[wb] < th) wb--;
  let a = wa * W;
  const b = (wb + 1) * W;
  while (a < b && Math.abs(x[a]) < top * 0.05) a++;
  const N = 2048, seg = x.slice(a, a + N), w = new Float64Array(N);
  for (let i = 0; i < N; i++) w[i] = (seg[i] || 0) * (0.5 - 0.5 * Math.cos(2 * Math.PI * i / N));
  let num = 0, den = 0;
  for (let k = 1; k < N / 2; k++) {
    let re = 0, im = 0;
    for (let i = 0; i < N; i++) { const p = 2 * Math.PI * k * i / N; re += w[i] * Math.cos(p); im -= w[i] * Math.sin(p); }
    const m = Math.hypot(re, im); num += m * k * sr / N; den += m;
  }
  return { dur: (b - a) / sr, centroid: num / den };
}

function decode(file, start, len) {
  const raw = execFileSync('ffmpeg', ['-v', 'error', '-i', join(ROOT, 'godot', 'audio', file), '-ss', String(start), '-t', String(len), '-ac', '1', '-f', 'f32le', '-']);
  return new Float32Array(raw.buffer, raw.byteOffset, raw.length / 4);
}

const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM || '/opt/pw-browsers/chromium',
  args: ['--autoplay-policy=no-user-gesture-required'],
});
const page = await browser.newPage();
await page.setContent('<!doctype html><title>compare</title>');
const code = (await esbuild.build({ stdin: { contents: entry, resolveDir: ROOT }, bundle: true, write: false, format: 'iife' })).outputFiles[0].text;
await page.addScriptTag({ content: code });

let bad = 0;
const f = v => v.toFixed(2);
for (const [ev, fn, args] of CASES) {
  const ref = index.events[ev].v.map(([b, i]) => { const bank = index.banks[b]; return stats(decode(bank.file, bank.at[i][0], bank.at[i][1]), index.sr); });
  const live = [];
  for (let k = 0; k < TAKES; k++) live.push(stats(Float32Array.from(await page.evaluate(([a, b, c]) => window.live(a, b, c), [fn, args, 2.6])), 32000));
  const range = key => [Math.min(...ref.map(r => r[key])), Math.max(...ref.map(r => r[key]))];
  const [d0, d1] = range('dur'), [c0, c1] = range('centroid');
  const ok = live.every(l => l.dur > d0 * 0.75 - 0.03 && l.dur < d1 * 1.25 + 0.03 && l.centroid > c0 * 0.8 && l.centroid < c1 * 1.25);
  if (!ok) bad++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${ev.padEnd(18)} files: ${f(d0)}–${f(d1)} s, ${c0.toFixed(0)}–${c1.toFixed(0)} Hz   live: ${live.map(l => `${f(l.dur)} s ${l.centroid.toFixed(0)} Hz`).join(', ')}`);
}
await browser.close();
process.exit(bad ? 1 : 0);
