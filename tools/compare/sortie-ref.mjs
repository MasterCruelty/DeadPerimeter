#!/usr/bin/env node
// Reference sorties from the React modules, for the Godot tests
// (godot/tests/test_sortie.gd). Math.random is replaced by mulberry32
// (Rng.seed_mulberry on the Godot side), so the same seed lays out the
// same street call for call: buildings, rooms, containers, the dead,
// pickups, hazards, survivors. Each case also plays a scripted outcome
// and runs the finalize chain (finishMission, applyCityVisit,
// assaultOutcome, completeAfterSortie, sortieReport) on a copy of gs.
//
//   node tools/compare/sortie-ref.mjs   → godot/tests/fixtures/sortie_ref.json
import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const mem = {};
globalThis.localStorage = { getItem: k => mem[k] ?? null, setItem: (k, v) => { mem[k] = String(v); }, removeItem: k => { delete mem[k]; } };

function mulberry32(a) {
  return () => {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const { uid } = await import('../../src/constants.js');
const { mkMission } = await import('../../src/update/mission.js');
const { finishMission } = await import('../../src/expedition/missionFinish.js');
const { applyCityVisit } = await import('../../src/data/city.js');
const { assaultOutcome } = await import('../../src/update/faction.js');
const { completeAfterSortie } = await import('../../src/update/quests.js');
const { sortieReport } = await import('../../src/expedition/report.js');
const { mkGS } = await import('../../src/entities/gameState.js');
const { VACCINE_SCENARIOS } = await import('../../src/data/vaccineMission.js');

const r3 = v => (typeof v === 'number' ? Math.round(v * 1000) / 1000 : v ?? null);
const pick = (o, keys) => Object.fromEntries(keys.map(k => [k, r3(o[k])]));

// Ids are compared relative to a probe uid() taken right after seeding.
function dump(m, base) {
  const id = v => (typeof v === 'number' ? v - base : null);
  const z = m.zombies.map(e => ({ ...pick(e, ['type', 'x', 'depth', 'standingY', 'hp', 'spd', 'walkPhase', 'activated']), id: id(e.id) }));
  return {
    W: m.W, objective: m.objective, biomeKey: m.biomeKey, indoorBiomeKey: m.indoorBiomeKey ?? null, entranceX: r3(m.entranceX),
    fork: m.fork ? pick(m.fork, ['startX', 'endX']) : null, cond: m.cond ?? null,
    side: m.side ? pick(m.side, ['type', 'x', 'depth', 'hp', 'timeLimit']) : null,
    alarm: m.alarm ? pick(m.alarm, ['x', 'depth']) : null,
    encounter: m.encounter ? pick(m.encounter, ['type', 'x']) : null,
    zombies: z,
    pickups: m.pickups.map(p => ({ ...pick(p, ['type', 'x', 'depth', 'value', 'standingY', 'questId']), id: id(p.id), item: p.item ? JSON.stringify(p.item) : null })),
    obstacles: m.obstacles.map(o => pick(o, ['type', 'x', 'depth', 'searchable', 'searched', 'hasKey', 'rich'])),
    props: m.props.map(p => pick(p, ['type', 'x'])),
    buildings: (m.buildings || []).map(b => pick(b, ['x', 'w', 'biomeKey'])),
    platforms: (m.platforms || []).map(p => pick(p, ['x', 'y', 'w', 'type'])),
    ladders: (m.ladders || []).map(l => pick(l, ['x', 'yTop', 'type'])),
    segs: (m.segs || []).map(s => pick(s, ['x0', 'x1', 'biomeKey', 'locked'])),
    rdoors: (m.rdoors || []).map(d => pick(d, ['x', 'kind', 'num', 'seed'])),
    hazards: m.hazards.map(h => pick(h, ['type', 'x', 'depth', 'w'])),
    humans: (m.humans || []).map(h => pick(h, ['x', 'depth', 'weapon', 'hp', 'compact', 'colonel', 'hostile'])),
    rescuables: (m.rescuables || []).map(r => pick(r, ['name', 'x', 'depth', 'questId'])),
    party: [m.soldier, ...m.followers].map(p => pick(p, ['name', 'x', 'depth', 'magsLeft', 'walkPhase', 'dmgMul', 'rlMul'])),
  };
}

// A scripted end: every other pickup collected, every third zombie dead,
// the second party member down, some shots fired.
function script(m, won) {
  m.pickups.forEach((p, i) => { if (i % 2 === 0) p.collected = true; });
  m.obstacles.forEach((o, i) => { if (o.searchable && i % 3 === 0) o.searched = true; });
  let k = 0;
  m.zombies.forEach((z, i) => { if (i % 3 === 0) { z.hp = 0; z.state = 'dead'; k++; } });
  (m.humans || []).forEach((h, i) => { if (i % 2 === 0) { h.hp = 0; h.state = 'dead'; k++; } });
  m.killedCount = k; m.activatedCount = k + 4;
  m.soldier._kills = 5; m.soldier.hp = 61;
  if (m.followers[0]) { m.followers[0].hp = 0; m.followers[0].state = 'dead'; }
  if (m.followers[1]) m.followers[1].magsLeft = 1;
  m.collected.ammo += 12; m.collected.food += 3; m.collected.rescuedCivs = 1; m.collected.civilian = true;
  m.collected.gear.push({ kind: 'gun', w: 'smg' });
  m.stats.shots = 40; m.stats.hits = 17;
  m.state = won ? 'won' : 'lost'; m.startedAt = 1000; m.endedAt = 181000;
}

const pool = { LOW: { name: 'Diner', icon: '🍔', biome: 'downtown', loot: ['food', 'food', 'medicine', 'ammo'] } };
const city = {
  locId: 'pharm', name: 'Pharmacy', biome: 'downtown', interiors: ['office_interior', 'police_interior'], W: 3200, size: 'M',
  risk: 'MED', zSpawn: 1.2, valueMul: 1.1, infest: 0.55, lootLeft: 0.8, seed: 123456789, loot: ['medicine', 'medicine', 'food', 'ammo'],
  cond: 'night', side: 'cache', quests: [{ id: 'q1', kind: 'fetch', item: 'Surgical kit' }, { id: 'q2', kind: 'rescue', person: 'Marta' }],
};
const CASES = [
  { name: 'city-med', seed: 11, dest: city, wave: 8 },
  { name: 'city-high-nest', seed: 22, dest: { ...city, locId: 'hospital', biome: 'hospital', interiors: ['clinic_interior', 'office_interior'], W: 3800, size: 'L', risk: 'HIGH', zSpawn: 1.6, seed: 987654321, cond: 'horde', side: 'nest', quests: [] }, wave: 14 },
  { name: 'city-low-sos', seed: 33, dest: { ...city, locId: 'diner', W: 2600, size: 'S', risk: 'LOW', zSpawn: 0.6, seed: 4242, cond: null, side: 'sos', quests: [] }, wave: 3 },
  { name: 'compact', seed: 44, dest: { ...city, locId: 'compound', biome: 'armory', interiors: ['armory_interior', 'police_interior'], W: 3200, size: 'M', risk: 'HIGH', zSpawn: 1.0, seed: 777, cond: null, side: null, quests: [], faction: true, compactInfo: { guns: 3, treasury: { materials: 30, food: 40, medicine: 8, ammo: 120 } } }, wave: 12 },
  { name: 'pool-low', seed: 55, dest: { ...pool.LOW, risk: 'LOW', zSpawn: 0.8 }, wave: 2 },
  { name: 'pool-high', seed: 66, dest: { name: 'Army Depot', icon: '🎖', biome: 'armory', loot: ['ammo', 'ammo', 'turretAmmo', 'lostSoldier'], risk: 'HIGH', zSpawn: 1.5, cond: 'scavenged', side: null }, wave: 9 },
  { name: 'pool-med', seed: 77, dest: { name: 'Residential Block', icon: '🏢', biome: 'downtown', loot: ['civilian', 'medicine', 'materials', 'food', 'civilian'], risk: 'MED', zSpawn: 1.1 }, wave: 6 },
  { name: 'vaccine-hospital', seed: 88, dest: VACCINE_SCENARIOS[1], wave: 30 },
  { name: 'vaccine-rooftop', seed: 99, dest: VACCINE_SCENARIOS[2], wave: 30 },
];

const out = { cases: [] };
for (const c of CASES) {
  // The fort, built from its own seed so the party has stable ids.
  Math.random = mulberry32(c.seed * 7 + 1);
  const gs = mkGS();
  gs.wave = c.wave; gs.day = c.wave;
  gs.soldiers[0].upgrades = { heavyBarrel: true }; gs.soldiers[1].skills = { aim: 2 };
  gs.soldiers[0].melee = { type: 'axe', dur: 12 };
  gs.quests.active = [
    { id: 'q1', npc: 'reyes', kind: 'fetch', loc: c.dest.locId, item: 'Surgical kit', title: 'Fetch', reward: { medicine: 6, xp: 20 } },
    { id: 'q3', npc: 'jun', kind: 'clear', loc: 'pharm', below: 0.9, title: 'Clear', reward: { materials: 10 } },
  ];
  const party = gs.soldiers.slice(0, 3);
  party.forEach((s, i) => { s.ammo = s.maxAmmo; s._sortieMags = 2 + i; s.onExpedition = true; });
  const gsJson = JSON.parse(JSON.stringify({ ...gs, usedNames: [...gs.usedNames] }));
  Math.random = mulberry32(c.seed);
  const base = uid();
  const m = mkMission(party, c.dest, c.wave, 2, ['improvedMags']);
  const mission = dump(m, base);
  script(m, c.seed % 2 === 1);
  const report = sortieReport(m);
  const result = finishMission(m, gs);
  if (result) {
    result.discovered = applyCityVisit(gs, m);
    result.compact = assaultOutcome(gs, m);
    result.quests = completeAfterSortie(gs, m).map(q => pick(q, ['id', 'title', 'reward', 'unlock']));
  }
  out.cases.push({
    name: c.name, seed: c.seed, dest: c.dest, wave: c.wave, gs: gsJson, mission,
    report: pick(report, ['won', 'pts', 'grade', 'score', 'time', 'par', 'kills', 'dmg', 'lost', 'party', 'side', 'jobs', 'loot']),
    result: result ? { outcome: result.outcome, reward: result.reward, recruit: result.recruit, dmgTaken: result.dmgTaken, discovered: result.discovered, compact: result.compact, quests: result.quests } : null,
    after: {
      resources: gs.resources, kills: gs.kills, score: gs.score, soldiersLost: gs.soldiersLost || 0,
      soldiers: gs.soldiers.map(s => pick(s, ['name', 'hp', 'state', 'xp', 'level', 'onExpedition'])),
      reserve: (gs.reserve || []).map(r => pick(r, ['name', 'weapon', 'hp'])),
      city: c.dest.locId ? pick(gs.city.locs[c.dest.locId], ['infest', 'loot', 'visits']) : null,
      armory: gs.armory, compact: pick(gs.compact, ['status', 'guns']),
      questsActive: gs.quests.active.map(j => j.id),
    },
  });
}
writeFileSync(join(ROOT, 'godot', 'tests', 'fixtures', 'sortie_ref.json'), JSON.stringify(out, null, 1) + '\n');
console.log('wrote godot/tests/fixtures/sortie_ref.json', out.cases.length, 'cases');
