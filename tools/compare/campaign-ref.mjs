#!/usr/bin/env node
// Whole runs on the React modules with the scripted player of
// godot/tests/bot.gd (the same policy, line for line), to compare the
// economy of the two builds: average stash, wall, squad and kills per
// day over several seeds.
//
//   node tools/compare/campaign-ref.mjs --styles careful --seeds 1,2,3 \
//       [--json react.json] [--saves dir]          run the React side
//   godot --headless --path godot -s res://tools/campaign.gd -- \
//       --styles careful --seeds 1,2,3 --json godot.json
//   node tools/compare/campaign-ref.mjs --diff react.json godot.json
//
// --fixture 1 writes godot/tests/fixtures/campaign_ref.json (test_play.gd).
// --replay 1 --siege N prints every step of wave N (to find where two
// replays part). --saves writes the React save object of every day (import tests).
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const args = process.argv.slice(2);
const opt = { styles: 'careful', seeds: '1', json: '', saves: '', until: '31', retries: '2', assist: '1', sorties: '', trace: '', wave: '2', replay: '', siege: '', fixture: '' }
;
for (let i = 0; i < args.length - 1; i++) if (args[i].startsWith('--') && args[i] !== '--diff') opt[args[i].slice(2)] = args[i + 1];

const KEYS = ['ammo', 'food', 'medicine', 'materials', 'sniperAmmo', 'turretAmmo', 'wall', 'alive', 'reserve', 'kills', 'lost'];
if (args.includes('--diff')) {
  const [a, b] = args.slice(args.indexOf('--diff') + 1).map(f => JSON.parse(readFileSync(f, 'utf8')));
  for (const style of new Set(a.map(r => r.style))) {
    const A = a.filter(r => r.style === style), B = b.filter(r => r.style === style);
    const ends = R => Object.entries(R.reduce((o, r) => ({ ...o, [r.end]: (o[r.end] || 0) + 1 }), {})).map(e => e.join('×')).join(' ');
    const mean = (R, f) => (R.length ? R.reduce((s, r) => s + f(r), 0) / R.length : 0);
    console.log(`\n${style}: React ${A.length} runs (${ends(A)}, wave ${mean(A, r => r.wave).toFixed(1)}) · Godot ${B.length} runs (${ends(B)}, wave ${mean(B, r => r.wave).toFixed(1)})`);
    console.log('wave  ' + KEYS.map(k => k.slice(0, 9).padStart(13)).join(''));
    for (const w of [2, 5, 8, 11, 14, 17, 20, 23, 26, 29]) {
      const at = R => R.map(r => r.days.find(d => d.wave === w)).filter(Boolean);
      const x = at(A), y = at(B);
      if (!x.length || !y.length) continue;
      console.log(String(w).padStart(4) + '  ' + KEYS.map(k => `${Math.round(mean(x, d => d[k]))}/${Math.round(mean(y, d => d[k]))}`.padStart(13)).join(''));
    }
  }
  process.exit(0);
}

const mem = {};
globalThis.localStorage = { getItem: k => mem[k] ?? null, setItem: (k, v) => { mem[k] = String(v); }, removeItem: k => { delete mem[k]; } };
let draws = 0;   // Math.random calls since the last seeding (--trace)
function mulberry32(a) {
  draws = 0;
  return () => {
    draws++;
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// The replays (--sorties, --trace) keep radio.js off the seeded stream:
// the Godot radio picks its lines with a generator of its own.
const quiet = Math.random;
const replay = seed => { const r = mulberry32(seed); return () => (new Error().stack.includes('/radio.js') ? quiet() : r()); };

// ... and shuffle as Godot does where the React code sorts on a coin toss.
if (opt.replay || opt.fixture) {
  const sort = Array.prototype.sort;
  Array.prototype.sort = function (f) {
    // siege.js puts the targets of the other lanes first (its lane bonus
    // has the sign reversed); the Godot build shoots its own lane first.
    if (f && String(f).includes('lbonus')) {
      const L = lane => ({ lane, x: 0 }), X = x => ({ lane: 0, x });
      return sort.call(this, (a, b) => -f(L(a.lane), L(b.lane)) || f(X(a.x), X(b.x)));
    }
    if (!f || !String(f).includes('Math.random')) return sort.call(this, f);
    for (let i = this.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [this[i], this[j]] = [this[j], this[i]]; }
    return this;
  };
}

const { WX } = await import('../../src/constants.js');
const { WPN, ammoPool } = await import('../../src/data/weapons.js');
const { BALANCE, CRAFT_RECIPES, RESEARCHES, getResearchEffect } = await import('../../src/data/difficulty.js');
const { spendSkill } = await import('../../src/data/progression.js');
const { MGY, RECRUIT_NAMES, RECRUIT_WEAPONS } = await import('../../src/data/expeditions.js');
const { isHumanWaveNumber } = await import('../../src/data/humans.js');
const { rollWaveMod } = await import('../../src/data/waveMods.js');
const { TRANSMISSIONS } = await import('../../src/data/transmissions.js');
const { mkSoldier, benchEntry } = await import('../../src/entities/soldier.js');
const { mkWave, mkHumanWave } = await import('../../src/entities/wave.js');
const { mkGS } = await import('../../src/entities/gameState.js');
const { saveGame } = await import('../../src/entities/persistence.js');
const { update } = await import('../../src/update/siege.js');
const { rollSiegeEvent } = await import('../../src/update/siegeEvents.js');
const { raidDue, raidLaunched, assaultOutcome, ensureCompact, buy } = await import('../../src/update/faction.js');
const Q = await import('../../src/update/quests.js');
const V = await import('../../src/update/volunteers.js');
const City = await import('../../src/data/city.js');
const { mkMission, updateMission } = await import('../../src/update/mission.js');
const { juiceStep, juiceWatch, nadesOf } = await import('../../src/update/moves.js');
const { dep } = await import('../../src/update/depth.js');
const sy = e => e.standingY || 0;
const { ROOM_EXIT_X, leaveRoomIfInside } = await import('../../src/update/rooms.js');
const { ladderTop } = await import('../../src/update/levels.js');
const { barricadeBetween } = await import('../../src/update/cityMission.js');
const { finishMission } = await import('../../src/expedition/missionFinish.js');
const VC = await import('../../src/expedition/vaccineCampaign.js');

const src = readFileSync(new URL('../../godot/tests/bot.gd', import.meta.url), 'utf8');
const STYLES = {};
for (const m of src.matchAll(/^\t(\w+) = \{(party[^}]*)\},$/gm)) STYLES[m[1]] = Object.fromEntries(m[2].split(', ').map(p => { const [k, v] = p.split(' = '); return [k, JSON.parse(v)]; }));

const STEP = 1000 / 60;
const aliveN = gs => gs.soldiers.filter(s => s.state !== 'dead').length;

// ── The handlers of DeadPerimeter.jsx the policy presses ──
function newGame() {
  const gs = mkGS();
  gs.soldiers.forEach(s => { s.ammo = WPN[s.weapon].ammo; gs.resources.ammo -= WPN[s.weapon].ammoCost; });
  gs.phase = 'management';
  return gs;
}
const pays = (gs, c) => Object.entries(c).every(([k, v]) => (gs.resources[k] || 0) >= v);
const pay = (gs, c) => Object.entries(c).forEach(([k, v]) => { gs.resources[k] -= v; });
function heal(gs, s) { const c = Q.healCost(gs); if (gs.resources.medicine < c) return false; gs.resources.medicine -= c; s.hp = Math.min(s.maxHp, s.hp + Math.round(40 * getResearchEffect(gs, 'medicineMul', 1))); return true; }
function repair(gs) { if (gs.resources.materials < BALANCE.wallRepairCost || gs.baseHp >= gs.baseMaxHp) return false; gs.resources.materials -= BALANCE.wallRepairCost; gs.baseHp = Math.min(gs.baseMaxHp, gs.baseHp + BALANCE.wallRepairHp + getResearchEffect(gs, 'wallRepairBonus', 0)); return true; }
function craft(gs, id) { if (!gs.workbench?.built) return false; const r = CRAFT_RECIPES.find(x => x.id === id); if (!pays(gs, r.cost)) return false; pay(gs, r.cost); const mul = getResearchEffect(gs, 'craftMultiplier', 1); for (const [k, v] of Object.entries(r.output)) gs.resources[k] = Math.min(999, (gs.resources[k] || 0) + Math.max(1, Math.round(v * mul))); return true; }
function startResearch(gs, id) { if (!gs.researchLab?.built || gs.research?.activeId || (gs.research?.completed || []).includes(id)) return false; const r = RESEARCHES.find(x => x.id === id); if (!pays(gs, r.cost)) return false; pay(gs, r.cost); gs.research = { ...gs.research, activeId: id, progress: 0 }; return true; }
function recruit(gs) {
  if (gs.resources.food < 20 || gs.resources.materials < 15 || aliveN(gs) >= BALANCE.maxActiveSoldiers) return;
  const avail = RECRUIT_NAMES.filter(n => !gs.usedNames.has(n)); if (!avail.length) return;
  gs.resources.food -= 20; gs.resources.materials -= 15;
  const name = avail[Math.floor(Math.random() * avail.length)], weapon = RECRUIT_WEAPONS[Math.floor(Math.random() * RECRUIT_WEAPONS.length)];
  gs.usedNames.add(name); const ns = mkSoldier(name, weapon, 270, 100, Math.floor(Math.random() * 3)); ns.ammo = 0; gs.soldiers.push(ns);
}
function evac(gs) {
  const civs = (gs.reserve || []).filter(r => r.civilian).length;
  if (civs < BALANCE.evacMinReserve || gs.wave - (gs.lastEvacWave ?? -10) < BALANCE.evacWaveCooldown) return;
  gs.reserve = gs.reserve.filter(r => !r.civilian); const R = gs.resources;
  R.food = Math.min(999, R.food + civs * BALANCE.evacFoodPerCiv); R.medicine = Math.min(999, R.medicine + civs * BALANCE.evacMedicinePerCiv);
  R.sniperAmmo = Math.min(99, (R.sniperAmmo || 0) + civs * BALANCE.evacSniperAmmoPerCiv); R.materials = Math.min(999, R.materials + civs * BALANCE.evacMaterialsPerCiv);
  gs.lastEvacWave = gs.wave;
}
function startWave(gs) {
  gs.soldiers.forEach(s => {
    if (s.state === 'dead' || s.onExpedition) return;
    const need = s.maxAmmo - s.ammo, k = s.onRoof ? 'sniperAmmo' : 'ammo';
    if (need > 0 && (gs.resources[k] || 0) > 0) { const g = Math.min(need, gs.resources[k]); gs.resources[k] -= g; s.ammo += g; }
  });
  gs.isHumanWave = isHumanWaveNumber(gs.wave); gs.compactRaid = false;
  if (raidDue(gs) && gs.wave < BALANCE.maxWaves) { gs.isHumanWave = true; gs.compactRaid = true; raidLaunched(gs); }
  if (gs.nextWaveMod === undefined) gs.nextWaveMod = rollWaveMod(gs.wave, isHumanWaveNumber(gs.wave), gs.waveMod, BALANCE.maxWaves);
  gs.waveMod = gs.nextWaveMod; gs.nextWaveMod = undefined;
  gs.spawnQueue = gs.isHumanWave ? mkHumanWave(gs.wave) : mkWave(gs.wave, gs.waveMod);
  gs.boss = null; gs.waveEvent = rollSiegeEvent(gs); gs.waveTotal = gs.spawnQueue.length; gs.phase = 'siege'; gs.waveTime = 0;
  gs.waveClearAt = null; gs.waveComplete = false; gs.zombies = gs.zombies.filter(z => z.state === 'dead');
  gs.humans = []; gs.bullets = []; gs.effects = []; gs.soundQ = []; gs.zombiesSpawned = 0; gs._wallWarned = false; gs._deadSeen = null;
  gs.squadTarget = null; gs.squadLane = null; gs.selectedSoldierId = null;
  gs.soldiers.filter(s => s.state !== 'dead' && !s.onExpedition && !s.onRoof).forEach((s, i) => { s.x = WX + 20; s.state = 'walk'; s.facing = 1; s.destX = 224 + i * 24; s.reloadTriggered = false; });
  gs.soldiers.filter(s => s.onRoof && s.state !== 'dead').forEach(s => { s.x = WX - 40; s.state = 'idle'; s.facing = 1; s.reloadTriggered = false; });
}
function launch(gs, idxs, dest, mags) {
  const party = idxs.map(i => gs.soldiers[i]);
  gs.resources.food -= (dest.travel || 0) * party.length;
  party.forEach(s => {
    const k = ammoPool(s.weapon), a = Math.min(Math.max(0, s.maxAmmo - (s.ammo || 0)), gs.resources[k] || 0);
    gs.resources[k] = (gs.resources[k] || 0) - a; s.ammo = (s.ammo || 0) + a;
    const b = Math.min((mags - 1) * s.maxAmmo, gs.resources[k] || 0); gs.resources[k] -= b;
    s._sortieMags = 1 + Math.floor(b / s.maxAmmo); s.onExpedition = true;
  });
  gs.expeditionsToday = (gs.expeditionsToday || 0) + (dest.slots || 1);
  return mkMission(party, dest, gs.wave || 1, mags, gs.research?.completed);
}
function resolveTrade(m, gs) {
  const ids = m.encounter.humanIds || [], o = m.dialog.offer;
  m.encounter.resolved = true; m.dialog = null;
  if (Object.entries(o.give).every(([k, v]) => (gs.resources[k] || 0) >= v)) {
    Object.entries(o.give).forEach(([k, v]) => { gs.resources[k] -= v; });
    Object.entries(o.get).forEach(([k, v]) => { m.collected[k] = (m.collected[k] || 0) + v; });
    m.humans = m.humans.filter(h => !ids.includes(h.id));
  } else m.humans.forEach(h => { if (ids.includes(h.id)) { h.hostile = true; h.bandit = true; h.activated = true; } });
}

// ── bot.gd ──
class Bot {
  constructor(style) { this.style = STYLES[style]; }
  siege(gs) {
    if (!this.style.lanes) return;
    const foes = (gs.isHumanWave ? gs.humans : gs.zombies).filter(z => z.state !== 'dead').sort((a, b) => a.x - b.x);
    if (!foes.length) return;
    const lanes = [...new Set(foes.map(z => z.lane))];
    let i = 0;
    for (const s of gs.soldiers) {
      if (s.state === 'dead' || s.onRoof || s.onExpedition || s.state === 'reload') continue;
      const lane = lanes[i % lanes.length];
      if (s.lane !== lane) { s.lane = lane; s.destX = 224 + i * 22; s.state = 'walk'; }
      i++;
    }
  }
  manage(gs) {
    const r = gs.resources, st = this.style, sols = gs.soldiers;
    for (const s of sols) for (const sk of ['aim', 'tough', 'reload']) while (s.state !== 'dead' && s.skillPts > 0 && spendSkill(s, sk));
    for (const s of sols) while (s.state !== 'dead' && s.hp < 0.7 * s.maxHp && heal(gs, s));
    while (gs.baseHp < st.repair * gs.baseMaxHp - 10 && repair(gs));
    if (st.repair === 0) return;
    if (r.materials >= 45 && !gs.workbench?.built) { r.materials -= BALANCE.workbenchCost.materials; gs.workbench = { built: true }; }
    if (r.materials >= 70 && !gs.researchLab?.built && pays(gs, BALANCE.researchLabCost)) { pay(gs, BALANCE.researchLabCost); gs.researchLab = { built: true }; }
    for (const id of ['improvedMags', 'fieldMedicine', 'reinforcedWalls', 'apRounds', 'combatDrills', 'reloadDrills']) if (startResearch(gs, id)) break;
    while (r.ammo < 220 && r.materials >= 12 && craft(gs, 'rifleMag'));
    if (aliveN(gs) < 7) recruit(gs);
    if (st.keep_civs) for (let i = sols.length - 1; i >= 0; i--) {
      const s = sols[i];
      if (s.civilian && !s.volunteer && aliveN(gs) > 5 && s.state !== 'dead' && !s.onRoof && gs.reserve.length < BALANCE.maxReserveSoldiers) { gs.reserve.push(benchEntry(s)); sols.splice(i, 1); }
    }
    if (st.jobs && gs.wave >= 2) {
      Q.ensureQuests(gs); Q.refreshOffers(gs);
      for (const n of ['reyes', 'hale', 'jun']) Q.acceptJob(gs, n);
      for (const j of [...gs.quests.active]) if (j.kind === 'deliver' && Q.canDeliver(gs, j)) Q.deliverJob(gs, j.id);
    }
    if (st.trade && City.ensureCity(gs).locs.compound.discovered && ensureCompact(gs).status === 'neutral' && r.food > 90) buy(gs, 'ammo');
  }
  party(gs) {
    const st = this.style, S = gs.soldiers;
    if (!st.party || Q.sortiesLeftToday(gs) <= 0) return [];
    const able = S.map((s, i) => i).filter(i => S[i].state !== 'dead' && !S[i].onRoof && V.sortieReady(S[i]) && S[i].hp >= st.bail * S[i].maxHp).sort((a, b) => S[b].hp - S[a].hp || a - b);
    return able.length >= 2 ? able.slice(0, st.party) : [];
  }
  dest(gs, n) {
    const st = this.style, left = Q.sortiesLeftToday(gs); let best = null, score = -1e9;
    for (const d of City.cityDests(gs)) {
      if (d.slots > left || d.travel * n > gs.resources.food) continue;
      if (d.faction) { if (st.assault > 0 && gs.wave >= st.assault) return d; continue; }
      const sc = d.lootLeft * 3 - d.infest * (st.bail > 0 ? 2 : 0.5) - d.travel * 0.1 + 3 * (d.quests || []).length;
      if (sc > score) { score = sc; best = d; }
    }
    return best;
  }
  drive(m, now) {
    if (this.m !== m) { this.m = m; this.home = false; this.shun = []; this.key = ''; this.t = now; }
    m.inputLeft = m.inputRight = m.inputUp = m.inputDown = m.inputShoot = false;
    if (m.state !== 'active' || m.dialog) return;
    const s = m.soldier, y = sy(s), x = s.x;
    if (s.climbing) return;
    let foe = null, fd = Infinity;
    for (const z of [...m.zombies, ...(m.humans || [])]) {
      if (z.state === 'dead' || !z.activated || ('hostile' in z && !z.hostile)) continue;
      const d = Math.abs(z.x - x);
      if (d < fd && Math.abs(sy(z) - y) < 22 && !barricadeBetween(m, x, z.x)) { fd = d; foe = z; }
    }
    const gun = s.ammo > 0 && !s.knifeReady;
    if (foe && fd < (gun ? 330 : 90)) {
      const dir = foe.x > x ? 1 : -1, gap = dep(foe) - dep(s);
      if (gap > 5) m.inputDown = true; else if (gap < -5) m.inputUp = true;
      if (gun) {
        if (s.facing !== dir) m[dir > 0 ? 'inputRight' : 'inputLeft'] = true;
        else { m.inputShoot = Math.abs(gap) < 10; if (fd < 110) m[dir > 0 ? 'inputLeft' : 'inputRight'] = true; }
      }
      if (fd < 46 && s.hp < 0.5 * s.maxHp) m.inputRoll = true;
      if (fd < 260 && nadesOf(m) > 0 && foe.type === 'brute') m.inputGrenade = true;
      if (fd < 160 || gun) return;
    }
    this.walk(m, s, this.goal(m, s, now), now);
  }
  goal(m, s, now) {
    const W = m.W, x = s.x, st = this.style, done = e => this.shun.includes(e.id ?? e.x);
    if (m.objective === 'defend') return { x: m.defendAnchor + 10, d: 30, sy: 0 };
    const hurt = s.hp < st.bail * s.maxHp || (s.ammo <= 0 && s.magsLeft <= 0);
    if (m.objective === 'explore' && (hurt || now - (m.startedAt || now) > 240000)) this.home = true;
    let best = null, bd = Infinity;
    const near = (e, g) => { const d = Math.abs(e.x - x); if (d < bd) { bd = d; best = g; } };
    if (!this.home || m.objective === 'reach') {
      const lim = W * (m.objective === 'explore' && !m.room ? st.deep : 1);
      for (const o of m.obstacles) if (o.searchable && !o.searched && !done(o) && o.x < lim) near(o, { x: o.x, d: dep(o), sy: 0, id: o.x });
      for (const p of m.pickups) if (!p.collected && !done(p) && (p.x < lim || p.type === 'quest' || p.type === 'vaccine')) near(p, { x: p.x, d: dep(p), sy: sy(p), id: p.id });
      for (const r of m.rescuables || []) if (r.state === 'idle' && r.hp > 0 && !done(r)) near(r, { x: r.x, d: dep(r), sy: 0, id: r.id });
      if (st.rooms && !m.room) for (const d of m.rdoors || []) if (!d.visited && !done(d) && d.x < lim) near(d, { x: d.x, d: 4, sy: 0, id: d.id, act: true });
    }
    if (best) return best;
    if (m.room) return { x: ROOM_EXIT_X, d: 4, sy: 0, act: true, id: 'exit' };
    if (m.objective === 'reach') return { x: W - 20, d: 30, sy: 0, id: 'end' };
    this.home = true;
    return { x: x > 530 || m._ventured ? 150 : 560, d: 30, sy: 0, id: 'van' };
  }
  walk(m, s, g, now) {
    const key = String(g.id ?? g.x);
    if (key !== this.key) { this.key = key; this.t = now; } else if (now - this.t > 25000 && g.id !== undefined && !['end', 'van', 'exit'].includes(key)) this.shun.push(g.id);
    const x = s.x, y = sy(s); let tx = g.x, td = g.d;
    if (Math.abs(g.sy - y) > 6) {
      const want = g.sy < -6 ? g.sy : y; let best = null;
      for (const l of m.ladders || []) {
        const p = ladderTop(m, l);
        if (Math.abs(l.yTop - MGY - want) < 6 && (!best || Math.abs(l.x - tx) < Math.abs(best.x - tx))
          && (g.sy >= -6 || (p && tx > p.x - 4 && tx < p.x + p.w + 4)) && (y >= -6 || (p && x > p.x - 30 && x < p.x + p.w + 30))) best = l;
      }
      if (!best) { if (g.id !== undefined) this.shun.push(g.id); return; }
      tx = best.x; td = 4;
      if (Math.abs(tx - x) < 14 && (y < -6 || dep(s) < 30)) { m.inputInteract = true; return; }
    }
    if (tx - x > 6) m.inputRight = true; else if (tx - x < -6) m.inputLeft = true; else if (g.act && dep(s) < 30) m.inputInteract = true;
    if (y >= -6) { if (td - dep(s) > 4) m.inputDown = true; else if (td - dep(s) < -4) m.inputUp = true; }
  }
}

function playMission(m, gs, bot) {
  for (let n = 0; m.state === 'active'; n++) {
    m.simNow ??= 10000;
    if (m.dialog) resolveTrade(m, gs);
    bot.drive(m, m.simNow);
    const sdt = juiceStep(m, STEP);
    if (sdt > 0) { m.simNow += sdt; updateMission(m, m.simNow, sdt); juiceWatch(m); }
    m.soundQ.length = 0;
    if (opt.trace && n % 30 === 0) { const s = m.soldier, f = v => Math.round(v * 100) / 100; console.log(JSON.stringify([n, draws, f(s.x), f(s.depth), f(sy(s)), f(s.hp), s.ammo, s.state, m.killedCount, f(m.zombies.reduce((a, z) => a + z.x + z.hp, 0)), f(m.followers.reduce((a, z) => a + z.x + z.hp, 0)), m.bullets.length])); }
    if (+opt.assist < 1) [m.soldier, ...m.followers].filter(p => p.hp > 0 && p.state !== 'dead').forEach(p => { p.hp = Math.max(p.hp, (1 - opt.assist) * p.maxHp); });
    if (n > 43200) { m.state = 'lost'; m.endedAt = m.simNow; console.log('   sortie does not end', m.dest.name, m.soldier.x); }
  }
}

const rows = [];   // the line per day of --replay
function run(style, seed) {
  Math.random = opt.replay || opt.fixture ? replay(seed) : mulberry32(seed);
  const gs = newGame(), bot = new Bot(style), days = [];
  for (;;) {
    if (gs.phase === 'gameover') return { style, seed, end: 'gameover', wave: gs.wave, kills: gs.kills, score: gs.score, days };
    if (gs.phase === 'vaccine-briefing') {
      const c = VC.mkVaccineCampaign(gs, 3); let tries = 0, end = null;
      if (!c) return { style, seed, end: 'failure', wave: gs.wave, kills: gs.kills, days };
      while (!end) {
        playMission(c.current, gs, bot);
        if (VC.vaccineActFailure(c) && tries < +opt.retries) { tries++; VC.retryVaccineCheckpoint(c, gs); continue; }
        if (c.current.state === 'won' && VC.advanceVaccineScenario(c, gs)) continue;
        end = VC.finishVaccineCampaign(c, gs).tier;
      }
      return { style, seed, end, wave: gs.wave, kills: gs.kills, score: gs.score, days };
    }
    if (gs.wave >= +opt.until) return { style, seed, end: 'stopped', wave: gs.wave, kills: gs.kills, days };
    if (gs.pendingTransmission) {
      const d = TRANSMISSIONS[gs.pendingTransmission].supplyDrop || {};
      for (const [k, cap] of [['ammo', 999], ['food', 999], ['medicine', 999], ['materials', 999], ['sniperAmmo', 99], ['turretAmmo', 999]]) if (d[k]) gs.resources[k] = Math.min(cap, (gs.resources[k] || 0) + d[k]);
      gs.transmissionsDone.push(gs.pendingTransmission); gs.pendingTransmission = null;
    }
    if (gs.nextWaveMod === undefined) gs.nextWaveMod = rollWaveMod(gs.wave, isHumanWaveNumber(gs.wave), gs.waveMod, BALANCE.maxWaves);
    // What drawing the command center sets up.
    if (gs.wave >= 2) { Q.ensureQuests(gs); Q.refreshOffers(gs); }
    City.ensureCity(gs);
    bot.manage(gs);
    evac(gs);
    if (opt.saves) { saveGame(gs); mkdirSync(opt.saves, { recursive: true }); writeFileSync(join(opt.saves, `${style}-${seed}-w${gs.wave}.json`), mem['dead-perimeter-save-v3']); }
    for (let n = 0; n < 4; n++) {
      if (bot.style.sorties > 0 && V.shortOfMen(gs) && V.askableCivilians(gs).length && Q.sortiesLeftToday(gs) > 0) V.askVolunteers(gs);
      const p = bot.party(gs); if (!p.length) break;
      const d = bot.dest(gs, p.length); if (!d) break;
      const pre = draws, m = launch(gs, p, d, 3);
      if (opt.replay) console.log('T' + JSON.stringify([gs.wave, n, 'out', d.locId, pre, draws, p.length, m.zombies.length, m.pickups.length, (d.quests || []).map(q => q.id), d.cond, d.side, Math.round(d.infest * 1e4), Math.round(d.lootLeft * 1e4)]));
      playMission(m, gs, bot);
      if (opt.replay) console.log('T' + JSON.stringify([gs.wave, 'back', m.state, draws, m.killedCount, Math.round(m.endedAt - m.startedAt), m.collected.ammo, m.collected.materials, m.collected.quests, m.collected.rescuedCivs, m.collected.gear.length]));
      leaveRoomIfInside(m); finishMission(m, gs); City.applyCityVisit(gs, m); assaultOutcome(gs, m); Q.completeAfterSortie(gs, m);
      City.cityDests(gs);                      // the Godot result screen reads the map,
      if (gs.wave >= 2) Q.refreshOffers(gs);   // then the command center the job board
    }
    const R = gs.resources;
    rows.push([gs.wave, draws, R.ammo, R.food, R.medicine, R.materials, R.sniperAmmo, R.turretAmmo, gs.baseHp, aliveN(gs), gs.reserve.length, gs.kills, gs.score, Math.round(gs.soldiers.reduce((a, s) => a + s.hp, 0))]);
    if (opt.replay) console.log(JSON.stringify(rows.at(-1)));
    days.push({ wave: gs.wave, ammo: R.ammo, food: R.food, medicine: R.medicine, materials: R.materials, sniperAmmo: R.sniperAmmo, turretAmmo: R.turretAmmo, wall: gs.baseHp,
      alive: aliveN(gs), reserve: gs.reserve.length, kills: gs.kills, lost: (gs.soldiersLost || 0) + (gs.civiliansLost || 0) });
    if (!aliveN(gs)) { gs.phase = 'gameover'; continue; }
    startWave(gs);
    gs.simNow ??= 10000;
    for (let n = 0; gs.phase === 'siege'; n++) {
      if (n % 60 === 0) bot.siege(gs);
      gs.simNow += STEP; update(gs, gs.simNow, STEP);
      if (+opt.siege === gs.wave) { const f = v => Math.round(v * 100) / 100, Z = gs.isHumanWave ? gs.humans : gs.zombies; console.log('S' + JSON.stringify([n, draws, gs.spawnQueue.length, f(Z.reduce((a, z) => a + z.x + z.hp, 0)), f(gs.soldiers.reduce((a, s) => a + s.x + s.hp + s.ammo, 0)), gs.bullets.length, gs.kills, gs.baseHp, gs.soundQ.map(e => e.t).filter(t => t !== 'chatter').join(' ')])); }
      gs.soundQ.length = 0;
      if (n > 43200) { console.log(`   wave ${gs.wave} does not end`); gs.phase = 'gameover'; }
    }
  }
}


const out = [];
function oneSortie(style, seed) {
  // One city sortie from a new game (at --wave N, 2): what it brings home.
  Math.random = replay(seed);
  const gs = newGame(); gs.wave = gs.day = +opt.wave; gs.resources.food = 200; gs.resources.ammo = 400;
  const bot = new Bot(style), p = bot.party(gs), d = bot.dest(gs, p.length), m = launch(gs, p, d, 3);
  Math.random = replay(seed);
  playMission(m, gs, bot);
  return [style, seed, d.locId, m.state, Math.round((m.endedAt - m.startedAt) / 1000), m.killedCount, m.zombies.length, m.collected.ammo, m.collected.medicine, m.collected.food, m.collected.materials, m.obstacles.filter(o => o.searched && !o._preLooted).length, m.pickups.filter(p => p.collected).length, m.pickups.length];
}
if (opt.fixture) {
  opt.wave = '17';
  const fx = { wave: 17, sorties: [], runs: [] };
  for (const style of ['careful', 'reckless']) for (let s = 1; s <= 6; s++) fx.sorties.push(oneSortie(style, s));
  for (const [style, seed, until] of [['idle', 3, 31], ['careful', 1, 9]]) {
    opt.until = String(until); rows.length = 0; run(style, seed);
    fx.runs.push({ style, seed, until, days: [...rows] });
  }
  writeFileSync(new URL('../../godot/tests/fixtures/campaign_ref.json', import.meta.url), JSON.stringify(fx) + '\n');
  console.log('wrote godot/tests/fixtures/campaign_ref.json');
  process.exit(0);
}
if (opt.sorties || opt.trace) {
  for (const style of opt.styles.split(',')) for (let seed = +opt.trace || 1; seed <= (+opt.trace || +opt.sorties); seed++) console.log(JSON.stringify(oneSortie(style, seed)));
  process.exit(0);
}
for (const style of opt.styles.split(',')) for (const seed of opt.seeds.split(',').map(Number)) {
  const t0 = Date.now(), r = run(style, seed);
  out.push(r);
  console.log(`${style} #${seed}: ${r.end} at wave ${r.wave}, ${r.kills} kills (${((Date.now() - t0) / 1000).toFixed(0)} s)`);
}
if (opt.json) writeFileSync(opt.json, JSON.stringify(out));
