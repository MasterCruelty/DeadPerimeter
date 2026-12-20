#!/usr/bin/env node
// Reference numbers from the React siege modules, for the Godot tests
// (godot/tests/test_siege.gd): spawn counts per wave and condition,
// hostile-survivor waves, wave-clear ammo, perk / skill effects, XP and
// levels, a wave report, and a React save object for the import test.
//
//   node tools/compare/siege-ref.mjs   → godot/tests/fixtures/siege_ref.json
import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const mem = {};
globalThis.localStorage = { getItem: k => mem[k] ?? null, setItem: (k, v) => { mem[k] = String(v); }, removeItem: k => { delete mem[k]; } };

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const { mkWave, mkHumanWave } = await import('../../src/entities/wave.js');
const { waveClearAmmoFor, getSoldierPerkEffect } = await import('../../src/data/difficulty.js');
const { addXp } = await import('../../src/data/progression.js');
const { waveReport } = await import('../../src/expedition/report.js');
const { mkGS } = await import('../../src/entities/gameState.js');
const { saveGame } = await import('../../src/entities/persistence.js');

const cnt = q => { const c = {}; q.forEach(x => { const k = x.boss ? 'boss' : x.type; c[k] = (c[k] || 0) + 1; }); return c; };
const out = { waves: {}, human: {} };
for (const n of [1, 5, 7, 10, 15, 16, 20, 25, 29, 30]) for (const m of [null, 'rush', 'heavy', 'acid']) out.waves[`${n}|${m}`] = cnt(mkWave(n, m));
for (const n of [4, 9, 14, 19, 24, 29]) out.human[n] = cnt(mkHumanWave(n));
out.ammo = [1, 5, 10, 20, 30].map(n => [n, waveClearAmmoFor(n)]);
const s = { name: 'A', state: 'idle', hp: 50, maxHp: 100, xp: 0, level: 1, upgrades: { heavyBarrel: true, quickReload: true, vest: true }, skills: { aim: 2, reload: 1 } };
out.perk = ['damageMul', 'reloadMul', 'rangeBonus', 'maxHpBonus'].map(k => [k, getSoldierPerkEffect(s, k, k.endsWith('Mul') ? 1 : 0)]);
const x = { state: 'idle', hp: 50, maxHp: 100, xp: 0 };
out.xp = [addXp(x, 70), x.level, x.hp, x.maxHp, x.skillPts, addXp(x, 500), x.level, x.hp, x.maxHp, x.xp];
out.reportIn = { waveStats: { wave: 3, wall: 300, kills: 10, lost: 0, par: 60000 }, wave: 3, baseHp: 250, baseMaxHp: 300, soldiersLost: 1, civiliansLost: 0, kills: 40, waveTime: 50000 };
out.report = waveReport(out.reportIn);
const gs = mkGS();
gs.wave = 7; gs.day = 7; gs.kills = 123; gs.score = 2048; gs.resources.ammo = 95;
gs.soldiers[1].xp = 75; gs.soldiers[1].level = 2; gs.soldiers[1].skills = { aim: 1 }; gs.soldiers[2].state = 'dead';
gs.soldiers[0].melee = { type: 'axe', dur: 12 };
gs.barricades.push({ id: 999, x: 400, hp: 90, maxHp: 140 });
gs.turrets.push({ id: 1000, x: 180, y: 350, lane: 0, lastShot: 0 });
gs.reserve.push({ name: 'Lena', weapon: 'pistol', civilian: true, hp: 60, lookId: 7004 });
gs.nextWaveMod = 'fog';
gs.research = { activeId: 'combatDrills', progress: 2, completed: ['improvedMags'] };
saveGame(gs);
out.reactSave = JSON.parse(mem['dead-perimeter-save-v3']);
out.reactSave.savedAt = 1700000000000; out.reactSave.playMs = 3600000;
writeFileSync(join(ROOT, 'godot', 'tests', 'fixtures', 'siege_ref.json'), JSON.stringify(out, null, 1) + '\n');
console.log('wrote godot/tests/fixtures/siege_ref.json');
