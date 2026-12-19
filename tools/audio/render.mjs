#!/usr/bin/env node
// Renders the game's sounds and music into godot/audio/ by running the
// React build's own synthesis code (src/audio/AudioEngine.js, music.js)
// on an OfflineAudioContext in headless Chromium. Same code, same
// sounds: the Godot build plays the files, the React build plays the
// code live.
//
//   node tools/audio/render.mjs            # everything
//   node tools/audio/render.mjs --check    # render to a temp dir and compare with the committed files
//
// Writes godot/audio/sfx/*.ogg, godot/audio/music/*.ogg and the index
// godot/audio/sounds.json (gain, channels, length, loop data per file).
// Needs Playwright with Chromium (PLAYWRIGHT / CHROMIUM env vars as in
// tools/web-smoke.mjs) and ffmpeg with libvorbis. Deterministic: each
// job has a fixed seed, and the Ogg files carry no encoder tags and a
// fixed stream serial.
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync, rmSync, readdirSync, existsSync, mkdtempSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { cleanVorbis } from './ogg.mjs';
import { SR, T0, GUNS, GUN_GATE, RELOADS, RELOAD_D, RELOAD_N, sfxJobs, LOOPS, MUSIC, LOW, STINGS } from './jobs.mjs';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const require = createRequire(import.meta.url);
const argv = process.argv.slice(2);
const arg = k => { const i = argv.indexOf(k); return i >= 0 ? argv[i + 1] : null; };
const check = argv.includes('--check');
const OUT = check ? mkdtempSync(join(tmpdir(), 'dp-audio-')) : join(ROOT, 'godot', 'audio');
const only = arg('--only') ? arg('--only').split(',') : null;   // name prefixes, for trying things out
const want = name => !only || only.some(p => name.startsWith(p));

// Quality per kind (libvorbis -q): effects are short, music is long.
const Q_SFX = 2, Q_MUSIC = 0;

// ── Bundle the page code ─────────────────────────────────────────
async function bundle() {
  const esbuild = require(join(ROOT, 'node_modules', 'esbuild'));
  const music = join(ROOT, 'src', 'audio', 'music.js');
  const res = await esbuild.build({
    entryPoints: [join(ROOT, 'tools', 'audio', 'page.js')],
    bundle: true, write: false, format: 'iife', target: 'chrome110',
    define: { 'import.meta.env': '{}' },
    plugins: [{
      // The music classes are module-private: export them to the renderer.
      name: 'music-internals',
      setup(b) {
        b.onLoad({ filter: /music\.js$/ }, args => args.path === music
          ? { contents: readFileSync(music, 'utf8') + '\nexport { Music as __Music };\n', loader: 'js' }
          : undefined);
      },
    }],
  });
  return res.outputFiles[0].text;
}

// ── Helpers ──────────────────────────────────────────────────────
const f32 = s => { const b = Buffer.from(s, 'base64'); return new Float32Array(b.buffer, b.byteOffset, b.length / 4); };
const hash = s => { let h = 2166136261; for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619); return h >>> 0; };
const peakOf = chs => chs.reduce((m, c) => c.reduce((a, v) => Math.max(a, Math.abs(v)), m), 0);

function wav(chs, sr) {
  const n = chs[0].length, nc = chs.length, b = Buffer.alloc(44 + n * nc * 4);
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * nc * 4, 4); b.write('WAVE', 8); b.write('fmt ', 12);
  b.writeUInt32LE(16, 16); b.writeUInt16LE(3, 20); b.writeUInt16LE(nc, 22); b.writeUInt32LE(sr, 24);
  b.writeUInt32LE(sr * nc * 4, 28); b.writeUInt16LE(nc * 4, 32); b.writeUInt16LE(32, 34); b.write('data', 36); b.writeUInt32LE(n * nc * 4, 40);
  for (let i = 0; i < n; i++) for (let c = 0; c < nc; c++) b.writeFloatLE(chs[c][i], 44 + (i * nc + c) * 4);
  return b;
}

const TMP = mkdtempSync(join(tmpdir(), 'dp-audio-wav-'));
// Normalises to -1 dBFS (the gain goes in the index), encodes, strips tags.
function encode(chs, file, q) {
  const peak = peakOf(chs) || 1, k = 0.891 / peak;
  const norm = chs.map(c => c.map(v => v * k));
  const w = join(TMP, 'x.wav');
  writeFileSync(w, wav(norm, SR));
  const o = join(TMP, 'x.ogg');
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', w, '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact',
    '-c:a', 'libvorbis', '-q:a', String(q), o]);
  const clean = cleanVorbis(readFileSync(o), hash(file));
  mkdirSync(dirname(join(OUT, file)), { recursive: true });
  writeFileSync(join(OUT, file), clean);
  return { db: +(20 * Math.log10(peak / 0.891)).toFixed(2), ch: chs.length, len: +(chs[0].length / SR).toFixed(3), bytes: clean.length };
}

// Trims the leading T0 and the silent tail; stereo only when the
// channels differ.
function shape(chs, { lead = T0, floor = 1e-4 } = {}) {
  const a = Math.round(lead * SR);
  let out = chs.map(c => c.slice(a));
  const same = out.length < 2 || out[0].every((v, i) => Math.abs(v - out[1][i]) < 1e-5);
  if (same) out = [out[0]];
  let end = 0;
  for (const c of out) for (let i = c.length - 1; i > end; i--) if (Math.abs(c[i]) > floor) { end = i; break; }
  end = Math.min(out[0].length, end + Math.round(0.005 * SR));
  const fade = Math.round(0.004 * SR);
  return out.map(c => {
    const r = c.slice(0, end);
    for (let i = 0; i < fade && i < r.length; i++) r[r.length - 1 - i] *= i / fade;
    return r;
  });
}

// Seamless loop of `len` seconds from `a`: the last `x` seconds blend
// into what preceded `a`, so the end runs on into the start.
function loopOf(ch, a, len, x, law) {
  const A = Math.round(a * SR), L = Math.round(len * SR), X = Math.round(x * SR);
  const out = ch.slice(A, A + L);
  for (let i = 0; i < X; i++) {
    const u = (i + 0.5) / X;
    const [gOut, gIn] = law === 'power' ? [Math.cos(u * Math.PI / 2), Math.sin(u * Math.PI / 2)] : [1 - u, u];
    out[L - X + i] = ch[A + L - X + i] * gOut + ch[A - X + i] * gIn;
  }
  return out;
}

// A loop as written to disk: the loop's last LEAD samples go first and
// the player loops back to `loop_offset` (just past them). The encoder
// is least exact at the edges of a stream; this way only the end edge
// meets the seam, and the start of the loop is decoded mid-stream.
const LEAD = 4096;
function loopFile(loop, file, q) {
  const out = new Float32Array(LEAD + loop.length);
  out.set(loop.subarray(loop.length - LEAD), 0);
  out.set(loop, LEAD);
  return { ...encode([out], file, q), loop_offset: +(LEAD / SR).toFixed(6) };
}

// ── Main ─────────────────────────────────────────────────────────
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/node-tools/node_modules/playwright');
const launch = { args: ['--autoplay-policy=no-user-gesture-required'] };
if (process.env.CHROMIUM !== '') launch.executablePath = process.env.CHROMIUM || '/opt/pw-browsers/chromium';
const browser = await chromium.launch(launch);
const page = await browser.newPage();
await page.setContent('<!doctype html><title>render</title>');
await page.addScriptTag({ content: await bundle() });
await page.waitForFunction(() => window.audioReady === true);
const sfx = (job) => page.evaluate(j => window.renderSfx(j), job).then(a => a.map(f32));
const mus = (job) => page.evaluate(j => window.renderMusic(j), job);

const index = { sr: SR, banks: {}, events: {}, shot: {}, reload: {}, loop: {}, music: {}, sting: {} };
let total = 0;
const t0 = Date.now();
const log = (name, files) => { const b = files.reduce((a, f) => a + f.bytes, 0); total += b; console.log(`${name.padEnd(24)} ${String(files.length).padStart(3)} × ${(b / files.length / 1024).toFixed(1)} KB`); };
const strip = f => { const { bytes, ...r } = f; void bytes; return r; };

// Effects go into banks: one file holding the variations of a sound
// back to back (a Vorbis file spends ~3.5 KB on its headers, more than
// most of these sounds). The game plays a variation from its offset.
// Banks stay small: the web build's sample playback copies the whole
// decoded file each time a sound starts, so each gunshot variation
// (the most frequent and longest sound) has a file of its own.
const GAP = 0.06;
const banks = {};
function put(bank, event, chs) {
  const b = banks[bank] || (banks[bank] = { parts: [] });
  b.parts.push(chs);
  (index.events[event] || (index.events[event] = { v: [] })).v.push([bank, b.parts.length - 1]);
}
function writeBank(name) {
  const { parts } = banks[name];
  const nc = Math.max(...parts.map(p => p.length));
  const g = Math.round(GAP * SR);
  const n = parts.reduce((a, p) => a + p[0].length + g, 0);
  const chs = Array.from({ length: nc }, () => new Float32Array(n));
  const at = [];
  let o = 0;
  for (const p of parts) {
    for (let c = 0; c < nc; c++) chs[c].set(p[Math.min(c, p.length - 1)], o);
    at.push([+(o / SR).toFixed(5), +(p[0].length / SR).toFixed(5)]);
    o += p[0].length + g;
  }
  const f = `sfx/${name.replace(/\./g, '_')}.ogg`;
  const e = encode(chs, f, Q_SFX);
  index.banks[name] = { ...strip({ file: f, ...e }), at };
  log(`bank ${name}`, [e]);
}

// Gunshots: the report with its tail, outdoors and in rooms; the
// extras (clatter, pump, bolt) as the difference with the full shot.
for (const [w, g] of Object.entries(GUNS)) {
  if (!want(`shot.${w}`)) continue;
  for (let k = 0; k < g.n; k++) {
    const seed = hash(`shot.${w}.${k}`);
    for (const sp of g.outOnly ? ['out'] : ['out', 'in']) {
      const core = await sfx({ seed, sr: SR, len: T0 + 2.6, t0: T0, gate: 1, calls: [{ fn: 'shot', args: [w, 0, sp === 'in'] }] });
      put(`shot.${w}.${sp}.${k}`, `shot.${w}.${sp}`, shape(core));
      if (g.x && sp === 'out') {
        const full = await sfx({ seed, sr: SR, len: T0 + 2.6, t0: T0, gate: 2, calls: [{ fn: 'shot', args: [w, 0, false] }] });
        // Keeps the delay before the extras: they start with the shot.
        put(`shotx.${w}.${k}`, `shotx.${w}`, shape(full.map((c, i) => c.map((v, j) => v - core[i][j]))));
      }
    }
  }
  index.shot[w] = { gate: GUN_GATE[w] };
  for (const b of Object.keys(banks)) if (/^shotx?\./.test(b) && b.split('.')[1] === w) writeBank(b);
}

// Reloads: one long reload, cut where each layer starts.
for (const [cls, r] of Object.entries(RELOADS)) {
  if (!want(`reload.${cls}`)) continue;
  for (let k = 0; k < RELOAD_N; k++) {
    const [ch] = shape(await sfx({ seed: hash(`reload.${cls}.${k}`), sr: SR, len: T0 + RELOAD_D + 1, t0: T0, calls: [{ fn: 'reload', args: [r.w, RELOAD_D * 1000] }] }), { floor: 0 });
    const starts = r.at.map(([s, f]) => Math.round((s + f * RELOAD_D) * SR));
    for (let i = 0; i < starts.length; i++) {
      put(`reload.${cls}`, `reload.${cls}.${i}`, shape([ch.slice(starts[i], i + 1 < starts.length ? starts[i + 1] : ch.length)], { lead: 0 }));
    }
  }
  index.reload[cls] = { at: r.at };
  writeBank(`reload.${cls}`);
}

// Every other effect, one bank per sound; the radio chatter, one per
// voice pitch.
const jobs = Object.entries(sfxJobs()).filter(([name]) => want(name));
const bankOf = name => (name.startsWith('chatter.') ? name.split('.').slice(0, 2).join('.') : name);
for (const [name, j] of jobs) {
  for (let k = 0; k < j.n; k++) {
    put(bankOf(name), name, shape(await sfx({ seed: hash(`${name}.${k}`), sr: SR, len: T0 + j.len + 0.6, t0: T0, calls: j.calls(k) })));
  }
}
for (const b of new Set(jobs.map(([n]) => bankOf(n)))) writeBank(b);

// Ambient loops.
for (const [name, l] of Object.entries(LOOPS)) {
  if (!want(`loop.${name}`)) continue;
  const chs = await sfx({ seed: hash(`loop.${name}`), sr: SR, len: T0 + l.settle + l.len + 0.1, t0: T0, off: l.off, calls: [{ fn: l.fn, args: l.args }] });
  const ch = chs[0].map((v, i) => (v + chs[1][i]) / 2);
  const f = `sfx/loop_${name}.ogg`;
  const e = loopFile(loopOf(ch, T0 + l.settle, l.len, 0.3, l.xf), f, Q_SFX);
  index.loop[name] = strip({ file: f, ...e });
  log(`loop.${name}`, [e]);
}

// A drum-bed kick at full level: the bed with a kick less the bed alone.
if (want('loop.bed')) {
  const job = { seed: hash('bedKick'), sr: SR, len: T0 + 9, t0: T0, off: ['_beat'] };
  const a = await sfx({ ...job, calls: [{ fn: 'startBg', args: [] }, { fn: '_kick', args: [1], at: 8 }] });
  const b = await sfx({ ...job, calls: [{ fn: 'startBg', args: [] }] });
  put('bedKick', 'bedKick', shape([a[0].map((v, i) => v - b[0][i])], { lead: T0 + 8 }));
  writeBank('bedKick');
}

// Music loops. The loop starts on a 4-bar chord boundary; seeds are
// tried until the chord before the loop's end is the one before its
// start, so the seam joins like any other bar.
async function musicLoop(name, m, extra = {}) {
  const bpm = m.bpm(m.I), step = 15 / bpm;
  const sA = 64 * Math.ceil((8 - 0.08) / (64 * step)), sL = m.bars * 16;
  const a = 0.08 + sA * step, len = sL * step;
  let seed = hash(`music.${name}`);
  for (let tries = 0; tries < 40; tries++) {
    const r = await mus({ seed, sr: SR, len: a + len + 0.2, state: m.state, I: m.I, boss: m.boss, low: m.low, chordsAt: [sA - 1, sA + sL - 1], dry: true });
    if (r.chords[0] === r.chords[1]) break;
    seed = (seed + 1) >>> 0;
  }
  const r = await mus({ seed, sr: SR, len: a + len + 0.2, state: m.state, I: m.I, boss: m.boss, ...extra });
  return { ch: f32(r.data[0]), a, len, bpm, seed };
}
for (const [name, m] of Object.entries(MUSIC)) {
  if (!want(`music.${name}`)) continue;
  const { ch, a, len, bpm } = await musicLoop(name, m);
  const f = `music/${name.replace(/\./g, '_')}.ogg`;
  const e = loopFile(loopOf(ch, a, len, Math.min(0.4, 7.5 / bpm), 'power'), f, Q_MUSIC);
  index.music[name] = { ...strip({ file: f, ...e }), I: m.I, boss: !!m.boss, bpm: +bpm.toFixed(2) };
  log(`music.${name}`, [e]);
}
for (const [name, base] of Object.entries(LOW)) {
  if (!want(`music.${name}`)) continue;
  const m = MUSIC[base];
  const hi = await musicLoop(base, m, { low: true }), lo = await musicLoop(base, m);
  const diff = hi.ch.map((v, i) => v - lo.ch[i]);
  // A sustained tone: loop on a whole number of its periods.
  const f0 = 440 * Math.pow(2, (38 + 13 - 69) / 12), len = Math.round(4 * f0) / f0;
  const f = `music/${name.replace(/\./g, '_')}.ogg`;
  const e = loopFile(loopOf(diff, hi.a, len, 0.2, 'linear'), f, Q_MUSIC);
  index.music[name] = strip({ file: f, ...e });
  log(`music.${name}`, [e]);
}
for (const [name, s] of Object.entries(STINGS)) {
  if (!want(`music.${name}`)) continue;
  const r = await mus({ seed: hash(`sting.${name}`), sr: SR, len: s.len, state: s.state, I: 0 });
  const ch = f32(r.data[0]).slice();
  if (s.fade) { const n = Math.round(s.fade * SR); for (let i = 0; i < n; i++) ch[ch.length - 1 - i] *= i / n; }
  const f = `music/${name}.ogg`;
  const e = encode(shape([ch], { lead: 0 }), f, Q_MUSIC);
  index.sting[name] = strip({ file: f, ...e });
  log(`music.${name}`, [e]);
}

await browser.close();
rmSync(TMP, { recursive: true, force: true });
writeFileSync(join(OUT, 'sounds.json'), JSON.stringify(index, null, 1) + '\n');
console.log(`rendered ${(total / 1048576).toFixed(2)} MB in ${((Date.now() - t0) / 1000).toFixed(0)} s`);

if (check) {
  // Chromium sums a node's inputs in no fixed order, so two renders of
  // a job differ by float rounding (~1e-8) and the encoder's bytes with
  // them: compare the decoded sound, not the bytes.
  const ref = join(ROOT, 'godot', 'audio');
  const pcm = f => { const r = execFileSync('ffmpeg', ['-v', 'error', '-i', f, '-f', 'f32le', '-'], { maxBuffer: 1 << 30 }); return new Float32Array(r.buffer, r.byteOffset, r.length / 4); };
  let bad = 0;
  for (const dir of ['sfx', 'music']) {
    if (!existsSync(join(OUT, dir))) continue;
    for (const f of readdirSync(join(OUT, dir))) {
      const p = join(ref, dir, f);
      if (!existsSync(p)) { console.log(`missing: ${dir}/${f}`); bad++; continue; }
      const a = pcm(join(OUT, dir, f)), b = pcm(p);
      // Signal to difference ratio: the encoder's own noise between two
      // takes is ~40 dB down; a changed sound is near 0 dB.
      let e = 0, n = 0;
      for (let i = 0; i < Math.min(a.length, b.length); i++) { e += b[i] * b[i]; n += (a[i] - b[i]) ** 2; }
      const snr = a.length === b.length ? 10 * Math.log10(e / Math.max(n, 1e-20)) : -Infinity;
      if (snr < 25) { console.log(`differs: ${dir}/${f} (${snr.toFixed(1)} dB)`); bad++; }
    }
  }
  const a = JSON.parse(readFileSync(join(OUT, 'sounds.json'), 'utf8')), b = JSON.parse(readFileSync(join(ref, 'sounds.json'), 'utf8'));
  const shape = o => JSON.stringify(o, (k, v) => (k === 'db' ? Math.round(v * 2) / 2 : v));
  if (!only && shape(a) !== shape(b)) { console.log('differs: sounds.json'); bad++; }
  rmSync(OUT, { recursive: true, force: true });
  if (bad) { console.log(`${bad} files differ: run node tools/audio/render.mjs`); process.exit(1); }
  console.log('audio files up to date');
}
