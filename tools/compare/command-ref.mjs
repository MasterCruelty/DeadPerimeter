#!/usr/bin/env node
// Reference numbers for the Godot command-center tests
// (godot/tests/test_command.gd): the management handlers of
// DeadPerimeter.jsx (copied here as they are, since they live inside the
// component), the Compact trade, volunteers, the job board and the city
// map, run on one fixed state with no random draws.
//
//   node tools/compare/command-ref.mjs   → godot/tests/fixtures/command_ref.json
import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const mem = {};
globalThis.localStorage = { getItem: k => mem[k] ?? null, setItem: (k, v) => { mem[k] = String(v); }, removeItem: k => { delete mem[k]; } };
const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');

const { BALANCE, CRAFT_RECIPES, RESEARCHES, PERKS, getResearchEffect } = await import('../../src/data/difficulty.js');
const { wbase, ammoPool } = await import('../../src/data/weapons.js');
const { stashGear, ensureArmory, magSize } = await import('../../src/entities/gear.js');
const { benchEntry } = await import('../../src/entities/soldier.js');
const { spendSkill } = await import('../../src/data/progression.js');
const F = await import('../../src/update/faction.js');
const V = await import('../../src/update/volunteers.js');
const Q = await import('../../src/update/quests.js');
const City = await import('../../src/data/city.js');

const clone = o => JSON.parse(JSON.stringify(o));
const sol = (id, name, weapon, hp, extra = {}) => ({ id, name, weapon, hp, maxHp: 100, ammo: 10, maxAmmo: 30, state: 'idle', lane: 0, upgrades: {}, xp: 0, level: 1, skillPts: 1, skills: {}, melee: null, ...extra });
// The input state (also written to the fixture for the Godot side).
const input = {
  phase: 'management', day: 9, wave: 9, baseHp: 200, baseMaxHp: 350,
  resources: { food: 120, ammo: 200, medicine: 30, materials: 150, sniperAmmo: 20, turretAmmo: 40 },
  soldiers: [
    sol(301, 'Alpha', 'rifle', 50), sol(302, 'Bravo', 'pistol', 80, { maxAmmo: 12, ammo: 5 }),
    sol(303, 'Mara', 'pistol', 60, { civilian: true, maxHp: 70, maxAmmo: 12 }), sol(304, 'Nico', 'shotgun', 70, { civilian: true, maxHp: 70, maxAmmo: 6 }),
    sol(305, 'Sasha', 'pistol', 65, { civilian: true, maxHp: 70, maxAmmo: 12 }),
  ],
  reserve: [{ name: 'Lena', weapon: 'pistol', civilian: true, hp: 60 }, { name: 'Tom', weapon: 'rifle', civilian: true, hp: 70 }, { name: 'Ivo', weapon: 'shotgun', civilian: true, hp: 70 }],
  lastEvacWave: 2, expeditionsToday: 0, usedNames: ['Alpha'],
  workbench: { built: true }, researchLab: { built: true },
  research: { activeId: null, progress: 0, completed: ['improvedMags', 'reinforcedWalls', 'fieldMedicine'] },
  armory: { guns: { smg: 1 }, melee: [{ type: 'machete', dur: 30 }] },
  compact: { status: 'neutral', standing: 20, guns: 3, treasury: { materials: 30, food: 40, medicine: 8, ammo: 120 }, envoyDay: -1, nextRaidDay: 0 },
  quests: { done: ['s1'], active: [], offers: {}, unlocks: { infirmary: true }, nextSide: { reyes: 99, jun: 99 }, seq: 4, log: [] },
  city: City.mkCity(),
};
// Fixed city numbers (mkCity rolls them).
const ids = Object.keys(input.city.locs);
ids.forEach((id, i) => Object.assign(input.city.locs[id], { infest: 0.3 + (i % 7) * 0.12, loot: 1 - (i % 4) * 0.2, seed: 1000 + i, discovered: i < 9, today: { day: 9, cond: null, side: null } }));
const gs = clone(input);
gs.usedNames = new Set(gs.usedNames);
const out = { input };

// ── Handlers (DeadPerimeter.jsx) ──
const healSoldier = idx => { const cost = Q.healCost(gs); if (gs.resources.medicine < cost) return; const s = gs.soldiers[idx]; if (!s || s.state === 'dead') return; gs.resources.medicine -= cost; const heal = Math.round(40 * getResearchEffect(gs, 'medicineMul', 1)); s.hp = Math.min(s.maxHp, s.hp + heal); };
const repairWall = () => { if (!gs || gs.phase !== 'management') return; if (gs.resources.materials < BALANCE.wallRepairCost) return; if (gs.baseHp >= gs.baseMaxHp) return; gs.resources.materials -= BALANCE.wallRepairCost; const hpPerTick = BALANCE.wallRepairHp + getResearchEffect(gs, 'wallRepairBonus', 0); gs.baseHp = Math.min(gs.baseMaxHp, gs.baseHp + hpPerTick); };
const craft = recipeId => { if (!gs || !gs.workbench?.built) return; const r = CRAFT_RECIPES.find(x => x.id === recipeId); if (!r) return; for (const [k, v] of Object.entries(r.cost)) { if ((gs.resources[k] || 0) < v) return; } for (const [k, v] of Object.entries(r.cost)) gs.resources[k] -= v; const mul = getResearchEffect(gs, 'craftMultiplier', 1); const caps = { food: 999, ammo: 999, medicine: 999, materials: 999, sniperAmmo: 99, turretAmmo: 999 }; if (r.melee) stashGear(gs, { kind: 'melee', type: r.melee }); for (const [k, v] of Object.entries(r.output || {})) { const add = Math.max(1, Math.round(v * mul)); gs.resources[k] = Math.min(caps[k] ?? 999, (gs.resources[k] || 0) + add); } };
const upgradeSoldier = (idx, perkId) => { if (!gs?.workbench?.built) return; const s = gs.soldiers[idx]; if (!s || s.state === 'dead') return; const p = PERKS.find(x => x.id === perkId); if (!p) return; if (s.upgrades && s.upgrades[perkId]) return; if (p.weapons !== 'all' && !p.weapons.includes(wbase(s.weapon))) return; for (const [k, v] of Object.entries(p.cost)) { if ((gs.resources[k] || 0) < v) return; } for (const [k, v] of Object.entries(p.cost)) gs.resources[k] -= v; s.upgrades = { ...(s.upgrades || {}), [perkId]: true }; if (p.maxHpBonus) { s.maxHp += p.maxHpBonus; s.hp = Math.min(s.maxHp, s.hp + p.maxHpBonus); } if (p.maxAmmoBonus) { s.maxAmmo += p.maxAmmoBonus; } };
const equipGun = (idx, w) => { const s = gs.soldiers[idx]; const a = ensureArmory(gs); if (!s || s.state === 'dead' || s.onRoof || !(a.guns[w] > 0)) return; a.guns[w]--; if (a.guns[w] <= 0) delete a.guns[w]; a.guns[s.weapon] = (a.guns[s.weapon] || 0) + 1; const oldPool = ammoPool(s.weapon); gs.resources[oldPool] = (gs.resources[oldPool] || 0) + (s.ammo || 0); s.weapon = w; s.maxAmmo = magSize(s, w); const pool = ammoPool(w), give = Math.min(s.maxAmmo, gs.resources[pool] || 0); gs.resources[pool] -= give; s.ammo = give; };
const equipMelee = (idx, k) => { const s = gs.soldiers[idx]; const a = ensureArmory(gs); if (!s || s.state === 'dead') return; if (k === null) { if (s.melee) { a.melee.push(s.melee); s.melee = null; } } else { const item = a.melee[k]; if (!item) return; a.melee.splice(k, 1); if (s.melee) a.melee.push(s.melee); s.melee = item; } };
const startResearch = id => { if (!gs || !gs.researchLab?.built) return; if (gs.research?.activeId) return; if ((gs.research?.completed || []).includes(id)) return; const r = RESEARCHES.find(x => x.id === id); if (!r) return; for (const [k, v] of Object.entries(r.cost)) { if ((gs.resources[k] || 0) < v) return; } for (const [k, v] of Object.entries(r.cost)) gs.resources[k] -= v; gs.research = { ...gs.research, activeId: id, progress: 0 }; };
const benchSoldier = idx => { const s = gs.soldiers[idx]; if (!s || s.state === 'dead') return; if (s.onRoof) return; if ((gs.reserve?.length || 0) >= BALANCE.maxReserveSoldiers) return; gs.reserve.push(benchEntry(s)); gs.soldiers.splice(idx, 1); };
const evacReward = () => { const civs = gs.reserve.filter(r => r.civilian).length; if (civs < BALANCE.evacMinReserve) return null; if ((gs.wave - (gs.lastEvacWave ?? -10)) < BALANCE.evacWaveCooldown) return null; return { civs, food: civs * BALANCE.evacFoodPerCiv, medicine: civs * BALANCE.evacMedicinePerCiv, sniperAmmo: civs * BALANCE.evacSniperAmmoPerCiv, materials: civs * BALANCE.evacMaterialsPerCiv }; };
const snap = () => clone({ resources: gs.resources, baseHp: gs.baseHp, baseMaxHp: gs.baseMaxHp, soldiers: gs.soldiers.map(s => ({ name: s.name, hp: s.hp, maxHp: s.maxHp, ammo: s.ammo, maxAmmo: s.maxAmmo, weapon: s.weapon, melee: s.melee, upgrades: s.upgrades, skills: s.skills, skillPts: s.skillPts, volunteer: !!s.volunteer })), armory: gs.armory, research: gs.research, reserve: gs.reserve });

out.steps = [];
const step = (name, fn) => { fn(); out.steps.push([name, snap()]); };
step('heal', () => healSoldier(0));
step('repair', () => repairWall());
step('craftMag', () => craft('rifleMag'));
step('craftAxe', () => craft('axe'));
step('vest', () => upgradeSoldier(0, 'vest'));
step('extMag', () => upgradeSoldier(1, 'extMag'));
step('bipodRefused', () => upgradeSoldier(0, 'bipod'));
step('equipSmg', () => equipGun(1, 'smg'));
step('meleeOn', () => equipMelee(0, 0));
step('meleeOff', () => equipMelee(0, null));
step('skill', () => spendSkill(gs.soldiers[0], 'aim'));
step('research', () => startResearch('apRounds'));
step('researchTwice', () => startResearch('reloadDrills'));
out.evac = evacReward();
// Sortie ammo cost (the loadout line) and launch (playMission's stash side).
const cost = (idxs, mags) => { const totals = { ammo: 0, sniperAmmo: 0 }; idxs.forEach(i => { const s = gs.soldiers[i]; const key = ammoPool(s.weapon); totals[key] += Math.max(0, s.maxAmmo - (s.ammo || 0)) + (mags - 1) * s.maxAmmo; }); return totals; };
out.ammoCost = cost([0, 1], 3);
// Volunteers
out.hash = ['will|Mara', 'ask|Mara|9', 'ask|Nico|9', 'ask|Sasha|9', 'Zoë|ünï'].map(s => [s, V.willingness({ name: s.split('|')[1] || s }), s]);
out.hash01 = ['will|Mara', 'ask|Mara|9', 'x', ''].map(s => { let h = 0; for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) | 0; h ^= h >>> 16; h = Math.imul(h, 0x45d9f3b); h ^= h >>> 16; return [s, (h >>> 0) / 4294967296]; });
out.short = V.shortOfMen(gs);
out.vols = V.askVolunteers(gs);
step('vols', () => {});
step('bench', () => benchSoldier(3));
// Compact
out.prices = [0, 30, 70].map(st => { const g = clone(gs); g.compact.standing = st; return [st, F.stockFor(g).map(i => [i.id, F.priceOf(g, i)])]; });
out.buys = ['ammo', 'ammo', 'revolver', 'ak'].map(id => [id, F.buy(gs, id)]);
out.compact = clone(gs.compact);
step('afterBuy', () => {});
// Quests
Q.refreshOffers(gs);
out.offers = clone(gs.quests.offers);
out.acceptHale = Q.acceptJob(gs, 'hale');
out.goal = Q.jobGoal(gs.quests.active[0]);
out.text = Q.jobText(gs.quests.active[0]);
gs.quests.active.push({ id: 'side9', npc: 'jun', kind: 'deliver', need: { materials: 25 }, title: 'Supplies', offer: 'x', reward: { turretAmmo: 70 }, xp: 20 });
gs.quests.active.push({ id: 'side10', npc: 'reyes', kind: 'clear', loc: 'diner', below: 0.35, title: 'Thin the herd', reward: { medicine: 14 }, xp: 40 });
out.sideTexts = gs.quests.active.slice(1).map(j => [Q.jobGoal(j), Q.jobText(j), Q.offerReward(j)]);
out.canDeliver = Q.canDeliver(gs, gs.quests.active[1]);
const d = Q.deliverJob(gs, 'side9');
out.deliver = { title: d.title, reward: d.reward, unlock: d.unlock };
gs.city.locs.diner.infest = 0.2;
out.cleared = Q.completeAfterSortie(gs, { state: 'lost', collected: {} }).map(r => [r.id, r.reward]);
out.quests = clone({ done: gs.quests.done, active: gs.quests.active.map(j => j.id), nextSide: gs.quests.nextSide, log: gs.quests.log.map(e => [e.day, e.npc, e.title, e.reward]) });
step('afterQuests', () => {});
// City
out.dests = City.cityDests(gs).map(x => ({ locId: x.locId, name: x.name, travel: x.travel, slots: x.slots, risk: x.risk, valueMul: x.valueMul, zSpawn: x.zSpawn, rewards: x.rewards, faction: x.faction }));
const m = { dest: { locId: 'school' }, killedCount: 12, zombies: new Array(20).fill({}), pickups: [{ type: 'food', collected: true }, { type: 'grenade', collected: true }, { type: 'ammo' }], obstacles: [{ searchable: true, searched: true }, { searchable: true }], rdoors: [{ world: { zombies: new Array(4).fill({}), pickups: [{ type: 'medicine', collected: true }], obstacles: [] } }] };
out.found = City.applyCityVisit(gs, m);
out.school = clone(gs.city.locs.school);
out.discovered = Object.keys(gs.city.locs).filter(k => gs.city.locs[k].discovered);
writeFileSync(join(ROOT, 'godot', 'tests', 'fixtures', 'command_ref.json'), JSON.stringify(out, null, 1) + '\n');
console.log('wrote godot/tests/fixtures/command_ref.json');
