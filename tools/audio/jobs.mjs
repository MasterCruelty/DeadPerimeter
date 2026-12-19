// What tools/audio/render.mjs renders: every sound event of the React
// engine (src/audio/AudioEngine.js, processSounds) with its variations,
// the looping ambiences and the music tracks (src/audio/music.js).
//
// A sound is a list of engine calls made at T0 on a fresh engine with
// its own seed; `n` variations differ only by seed, as successive calls
// in the game differ by Math.random. Names are what the Godot player
// (godot/audio/audio.gd) looks up.

export const SR = 32000;            // sample rate of every file
export const T0 = 0.256;            // engine clock when the sound is called (a whole number of render quanta)

// Gun families of AudioEngine.GUN. `x`: the gun has extras (receiver
// clatter, pump, bolt cycle) that heavy fire drops.
export const GUNS = {
  pistol: { n: 8, x: true }, revolver: { n: 6 }, smg: { n: 8, x: true }, rifle: { n: 8 }, ak: { n: 8 },
  mg: { n: 8, x: true, outOnly: true }, shotgun: { n: 6, x: true }, dbarrel: { n: 6 }, hunting: { n: 6, x: true }, sniper: { n: 6, x: true },
};
// Gunshot voice length for the voice gate (AudioEngine._shotGate):
// body decay × 2, as the engine counts it.
export const GUN_GATE = { pistol: 0.17, revolver: 0.3, smg: 0.11, rifle: 0.26, ak: 0.32, mg: 0.24, shotgun: 0.56, dbarrel: 0.68, hunting: 0.4, sniper: 0.44 };

// Reload families (AudioEngine.reload) and the moments its layers start:
// [seconds, fraction of the reload time]. Rendered once with a long
// reload, cut at those moments, and replayed by the game at the times
// the actual reload time gives.
export const RELOAD_D = 20;
export const RELOADS = {
  pistol:   { w: 'pistol',   at: [[0, 0], [0, 0.45], [0, 0.8]] },
  revolver: { w: 'revolver', at: [[0, 0], ...[0, 1, 2, 3, 4, 5].map(k => [0, 0.35 + k * 0.06]), [0, 0.86]] },
  shotgun:  { w: 'shotgun',  at: [...[0, 1, 2, 3].map(k => [0.08, k * 0.175]), [0, 0.78]] },
  break:    { w: 'dbarrel',  at: [[0, 0], [0, 0.4], [0, 0.55], [0, 0.85]] },
  bolt:     { w: 'sniper',   at: [[0, 0], [0, 0.5], [0, 0.78]] },
  rifle:    { w: 'rifle',    at: [[0, 0], [0, 0.42], [0, 0.74]] },
};
export const RELOAD_N = 3;

const one = (fn, ...args) => [{ fn, args }];

// name → { n, len, calls(k) }
export function sfxJobs() {
  const J = {};
  const add = (name, n, len, calls) => { J[name] = { n, len, calls: typeof calls === 'function' ? calls : () => calls }; };
  add('shell', 4, 0.3, one('shell'));
  add('hit', 6, 0.4, one('hit', 0, 0));
  for (const zt of ['walker', 'runner', 'brute', 'tank']) add(`zdie.${zt}`, 5, 1.2, one('zombieDie', zt, 0));
  add('zdie.thud', 3, 0.5, one('_thunk', '@now+0.1', 90, 0.18, 0.4, 0));
  add('groan.walker', 10, 1.6, one('groan', 0, 'walker', 0));
  add('groan.runner', 6, 1.0, one('groan', 0, 'runner', 0));
  add('groan.brute', 6, 1.9, one('groan', 0, 'brute', 0));
  add('groan.spitter', 6, 1.2, one('groan', 0, 'spitter', 0));
  add('zatk', 6, 0.6, one('zombieAtk', 0));
  // Human voices: `deep` (0..1) picks the pitch; four steps of it.
  for (const d of [0, 1, 2, 3]) {
    add(`hdie.${d}`, 3, 0.9, one('humanDie', 0, d / 3));
    add(`hshout.${d}`, 2, 0.7, one('humanShout', 0, d / 3));
  }
  add('hhurt', 6, 0.3, one('humanHurt', 0));
  for (const m of ['knife', 'bat', 'machete', 'axe']) {
    add(`melee.${m}`, 8, 0.6, one('melee', m, 0, false));
    add(`swish.${m}`, 5, 0.4, one('melee', m, 0, true));
  }
  for (const m of ['knife', 'bat', 'axe']) add(`mbreak.${m}`, 4, 1.0, one('meleeBreak', m, 0));
  add('explosion', 4, 1.9, one('explosion', 0));
  add('grenade', 4, 2.0, one('grenade', 0));
  add('pin', 3, 0.4, one('pin', 0));
  add('clink', 4, 0.3, one('clink', 0));
  add('roll', 3, 0.5, one('roll', 0));
  add('swap', 3, 0.4, one('swap', 0));
  add('roar', 4, 2.2, one('roar', 0));
  add('spit', 1, 0.4, one('spit', 0));
  add('pickup', 1, 0.4, one('pickup'));
  add('thud', 3, 0.5, one('thud'));
  add('bhit', 3, 0.8, one('baseHit'));
  add('wclr', 1, 1.0, one('waveCleared'));
  add('squelch', 4, 0.15, one('squelch'));
  add('siren', 1, 1.5, one('siren'));
  add('scream', 1, 0.65, one('scream'));
  add('crackle', 5, 0.3, one('crackle'));
  add('titleSting', 1, 2.0, one('titleSting'));
  // Procedural radio voice: pitch preset × syllables × urgency.
  for (const pitch of ['low', 'mid', 'high']) {
    for (let syl = 2; syl <= 6; syl++) {
      for (const urgent of [false, true]) add(`chatter.${pitch}.${syl}${urgent ? 'u' : ''}`, 1, 2.4, one('radioChatter', { syllables: syl, pitch, urgent }));
    }
  }
  return J;
}

// Looping beds: started at full intensity, left to settle for `settle`
// seconds, then `len` seconds (whole periods of their LFOs and tones)
// made into a seamless loop. `xf`: crossfade law at the seam.
export const LOOPS = {
  heli:    { fn: 'heliStart', args: [1], settle: 4, len: 3, xf: 'linear' },
  wind:    { fn: 'windStart', args: [1], settle: 6, len: 1 / 0.18, xf: 'power' },
  static:  { fn: 'staticStart', args: [1], settle: 3, len: 2 / 0.35, xf: 'power' },
  cityHum: { fn: 'cityHumStart', args: [], settle: 8, len: 2, xf: 'linear' },
  // The siege drum bed that stands in for the music when MUSIC is off
  // (its kicks are played by the game, `bedKick`).
  bed:     { fn: 'startBg', args: [], settle: 8, len: 5, xf: 'linear', off: ['_beat'] },
};

// Music: one loop per state and intensity step, `bars` long, starting
// on a 4-bar chord boundary after the drone has come up.
export const MUSIC = {
  title:        { state: 'title', I: 0, bpm: () => 64, bars: 16 },
  command:      { state: 'command', I: 0, bpm: () => 56, bars: 12 },
  'siege.0':    { state: 'siege', I: 0.1, bpm: I => 84 + 32 * I, bars: 12 },
  'siege.1':    { state: 'siege', I: 0.5, bpm: I => 84 + 32 * I, bars: 12 },
  'siege.2':    { state: 'siege', I: 0.9, bpm: I => 84 + 32 * I, bars: 12 },
  'siege.0b':   { state: 'siege', I: 0.1, boss: true, bpm: I => 84 + 32 * I, bars: 12 },
  'siege.1b':   { state: 'siege', I: 0.5, boss: true, bpm: I => 84 + 32 * I, bars: 12 },
  'siege.2b':   { state: 'siege', I: 0.9, boss: true, bpm: I => 84 + 32 * I, bars: 12 },
  'sortie.0':   { state: 'sortie', I: 0, bpm: I => 58 + 34 * I, bars: 12 },
  'sortie.1':   { state: 'sortie', I: 0.45, bpm: I => 58 + 34 * I, bars: 12 },
  'sortie.2':   { state: 'sortie', I: 0.85, bpm: I => 58 + 34 * I, bars: 12 },
  'finale.0':   { state: 'finale', I: 0.25, bpm: I => 96 + 18 * I, bars: 16 },
  'finale.1':   { state: 'finale', I: 0.8, bpm: I => 96 + 18 * I, bars: 16 },
};
// The siege's low-wall voice (the drone's tension saw), per intensity
// step: the difference of the track with and without it.
export const LOW = { 'siege.low.0': 'siege.0', 'siege.low.1': 'siege.1', 'siege.low.2': 'siege.2' };
// Stings: rendered from the start, `len` seconds.
export const STINGS = { victory: { state: 'victory', len: 8, fade: 1.5 }, defeat: { state: 'defeat', len: 10 } };
