// Runs in headless Chromium (bundled by render.mjs): drives the React
// build's own sound code (src/audio/AudioEngine.js, music.js) on an
// OfflineAudioContext and hands back the rendered samples. Math.random
// is replaced by a seeded generator so a job always renders the same.
import { AudioEngine } from '../../src/audio/AudioEngine.js';
import { __Music as Music } from '../../src/audio/music.js';

const realRandom = Math.random;
function seed(s) {
  let a = s >>> 0;
  Math.random = () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// Timers the engine sets while a job runs (the explosion's crackle,
// the stop fades) run on the offline clock instead of the page's.
let timers = null;
const realSetTimeout = window.setTimeout, realSetInterval = window.setInterval;
function hookTimers(ctx) {
  timers = [];
  window.setTimeout = (fn, ms = 0) => { timers.push({ at: ctx.currentTime + ms / 1000, fn }); return timers.length; };
  window.setInterval = () => 0;
}
function unhookTimers() { window.setTimeout = realSetTimeout; window.setInterval = realSetInterval; timers = null; }

const QUANT = 128;
const q = (ctx, t) => Math.ceil(t * ctx.sampleRate / QUANT) * QUANT / ctx.sampleRate;

// Runs `at[i].fn` at `at[i].t` on the offline clock (plus timers the
// callbacks set), then renders. Returns the channels.
async function run(ctx, steps) {
  const queue = steps.map(s => ({ at: s.t, fn: s.fn }));
  const scheduled = new Set();
  const plan = () => {
    for (const tm of timers.splice(0)) queue.push(tm);
    const byT = new Map();
    for (const e of queue.splice(0)) {
      const t = Math.max(q(ctx, e.at), q(ctx, ctx.currentTime + 1e-6));
      if (!byT.has(t)) byT.set(t, []);
      byT.get(t).push(e.fn);
    }
    for (const [t, fns] of byT) {
      if (t >= ctx.length / ctx.sampleRate) continue;
      if (scheduled.has(t)) { pending.get(t).push(...fns); continue; }
      scheduled.add(t); pending.set(t, fns);
      ctx.suspend(t).then(() => {
        for (const fn of pending.get(t)) fn();
        plan();
        ctx.resume();
      });
    }
  };
  const pending = new Map();
  plan();
  const buf = await ctx.startRendering();
  const out = [];
  for (let c = 0; c < buf.numberOfChannels; c++) out.push(buf.getChannelData(c));
  return out;
}

function engine(sr, len) {
  const ctx = new OfflineAudioContext(2, Math.ceil(len * sr), sr);
  hookTimers(ctx);
  const am = new AudioEngine(ctx);
  // Rendered before the master limiter: the game applies its own on the
  // mix of everything that plays at once.
  am.master.disconnect(); am.master.connect(ctx.destination);
  am.lastGroan = -1e9; am.lastHit = -1e9;
  return { ctx, am };
}

const b64 = a => {
  const u = new Uint8Array(a.buffer, a.byteOffset, a.byteLength);
  let s = '';
  for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000));
  return btoa(s);
};

// A sound effect: `call` is the engine method and its arguments, called
// at `t0` (so the engine's clock-based throttles see a running clock).
// `gate`: forces the gunshot voice gate (1 = shot without the extras).
// `off`: engine methods made to do nothing (the drum bed's own beat).
window.renderSfx = async ({ seed: s, sr, len, t0, calls, gate, off = [] }) => {
  seed(s);
  const { ctx, am } = engine(sr, len);
  for (const k of off) am[k] = () => {};
  if (gate !== undefined) am._shotGate = () => gate;
  const steps = calls.map(c => ({ t: t0 + (c.at || 0), fn: () => {
    am.lastGroan = -1e9; am.lastHit = am._lastShout = am._lastHHurt = am._lastAtk = am._lastClink = am._lastRoar = -1e9;
    am._dieWin = am._hDieWin = am._melWin = -1e9;
    am[c.fn](...c.args.map(a => (typeof a === 'string' && a.startsWith('@now+') ? ctx.currentTime + Number(a.slice(5)) : a)));
  } }));
  const out = await run(ctx, steps);
  unhookTimers(); Math.random = realRandom;
  return out.map(b64);
};

// A music track rendered for `len` seconds at a fixed intensity: the
// game's Music / Track classes, with every note of the run scheduled up
// front (the live player schedules 0.25 s ahead; the notes are the same).
// `chordsAt`: steps whose chord is reported (to pick seeds whose loop
// ends on the chord it starts from); `dry`: report only, no audio.
window.renderMusic = async ({ seed: s, sr, len, state, I, boss, low, chordsAt = [], dry }) => {
  seed(s);
  const { ctx, am } = engine(sr, len);
  const mx = new Music(am);
  mx.I = I; mx.boss = !!boss; mx.low = !!low;
  mx.set(state);
  const tr = mx.cur, def = tr.def, chords = {};
  tr.def = Object.assign(Object.create(def), { step(t, at, st) { def.step(t, at, st); chords[st] = t.chord; } });
  tr.run(0, len);
  const want = chordsAt.map(k => chords[k] ?? null);
  if (dry) { unhookTimers(); Math.random = realRandom; return { chords: want }; }
  const out = await run(ctx, []);
  unhookTimers(); Math.random = realRandom;
  return { chords: want, data: [b64(out[0])] };
};

window.audioReady = true;
