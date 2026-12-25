class_name Ent
## Entity makers and gear rules (port of src/entities/*: soldier,
## zombie, human, wave, barricade, turret, gear, gameState). Entities are
## Dictionaries with the React field names, so saves and the systems
## that read them stay 1:1 with the React build. Randomness goes through
## Rng (seedable).

const SWING_COST := 12.0
const JUMP_COST := 18.0
## Spawn gaps per type in a surge (entities/wave.js GAP).
const GAP := {walker = 620.0, runner = 360.0, tank = 1400.0, brute = 1900.0, spitter = 760.0, climber = 520.0, digger = 760.0, bomber = 900.0}


# ── Soldiers ───────────────────────────────────────────────────────

## Deterministic per-soldier voice pitch (Hz), as pickVoicePitch.
static func pick_voice_pitch(name: String, kind: String) -> int:
	var h := 0
	for i in name.length():
		h = _i32(h * 31 + name.unicode_at(i))
	h = (h ^ (kind.length() * 17)) & 0x7fffffff
	return [115, 140, 160, 185, 210, 235][h % 6]


static func _i32(v: int) -> int:
	v &= 0xFFFFFFFF
	return v - 0x100000000 if v >= 0x80000000 else v


## mkSoldier(name, weapon, destX, hp?, lane?, civilian?, onRoof?, opts?)
## opts = {veteran, volunteer, lookId, role}
static func mk_soldier(name: String, weapon: String, dest_x: float, hp: Variant = null, lane: int = 0, civilian: bool = false, on_roof: bool = false, opts: Dictionary = {}) -> Dictionary:
	var w: Dictionary = DWeapons.WPN[weapon]
	var veteran: bool = opts.get("veteran", false)
	var kind := "civilian" if civilian else "veteran" if veteran else "recruit"
	var max_hp: int = DExpeditions.KIND_HP[kind]
	# A vest left with the stores does not follow whoever comes off the bench.
	if hp != null:
		hp = minf(float(hp), max_hp)
	var s := {
		id = Rng.uid(), name = name, weapon = weapon, destX = dest_x, lane = lane, x = float(World.WX + 20),
		hp = float(hp) if hp != null else float(max_hp), maxHp = float(max_hp),
		kind = kind,
		ammo = 0, maxAmmo = int(w["ammo"]), state = "walk", facing = 1,
		civilian = civilian, veteran = veteran, onRoof = on_roof,
		voicePitch = pick_voice_pitch(name, kind),
		lastShot = 0.0, reloadStart = 0.0, shootAt = 0.0, knifeTimer = 0.0, recoil = 0.0,
		walkPhase = Rng.rand() * TAU, hurtTimer = 0.0, reloadTriggered = false,
		onExpedition = false, upgrades = {},
	}
	if civilian and opts.get("volunteer", false):
		s["volunteer"] = true
	if opts.get("lookId") != null:
		s["lookId"] = opts["lookId"]
	if opts.get("role", "") != "":
		s["role"] = opts["role"]
	if opts.get("morale") != null:
		s["morale"] = float(opts["morale"])
	return s


## Bench entry (gs.reserve) for a soldier.
static func bench_entry(s: Dictionary) -> Dictionary:
	var e := {name = s["name"], weapon = s["weapon"], civilian = bool(s.get("civilian", false)), veteran = bool(s.get("veteran", false)),
		lookId = s.get("lookId", s.get("id")), hp = s["hp"]}
	if s.get("volunteer", false):
		e["volunteer"] = true
	if s.has("role"):
		e["role"] = s["role"]
	if s.has("morale"):
		e["morale"] = s["morale"]
	return e


static func reserve_opts(r: Dictionary) -> Dictionary:
	return {veteran = bool(r.get("veteran", false)), volunteer = bool(r.get("volunteer", false)), lookId = r.get("lookId", 0) if r.get("lookId") != null else 0, role = r.get("role", ""), morale = r.get("morale")}


# ── Hostiles ───────────────────────────────────────────────────────

static func mk_zombie(type: String, opts: Dictionary = {}) -> Dictionary:
	var zt: Dictionary = DZombies.ZTP[type]
	var boss: bool = opts.get("boss", false)
	var wave: int = opts.get("wave", 1)
	var hp := float(DWaveMods.boss_hp(wave)) if boss else float(zt["hp"])
	var x := float(World.WORLD_W + 30 + Rng.rng(0, 40))
	var lane := 1 if boss else Rng.pick(3)
	var z := {
		id = Rng.uid(), type = type, x = x, lane = lane, hp = hp, maxHp = hp,
		spd = float(zt["spd"]) * (0.82 + Rng.rand() * 0.36),
		state = "walk", facing = -1, walkPhase = Rng.rand() * TAU,
		atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0, targetSolId = null, targetBarId = null,
	}
	if boss:
		z["boss"] = true
		z["bossName"] = DWaveMods.boss_name(opts.get("wave", 5))
	return z


## The type table of a zombie (z.z in the React code).
static func zt(z: Dictionary) -> Dictionary:
	return DZombies.ZTP[z["type"]]


static func mk_human(type: String) -> Dictionary:
	var h: Dictionary = DHumans.HTP[type]
	return {
		id = Rng.uid(), type = type, x = float(World.WORLD_W + 20 + Rng.rng(0, 30)), lane = Rng.pick(3),
		hp = float(h["hp"]), maxHp = float(h["hp"]), spd = float(h["spd"]) * (0.85 + Rng.rand() * 0.30),
		state = "walk", facing = -1, walkPhase = Rng.rand() * TAU,
		atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0, lastShot = 0.0,
		targetSolId = null, targetBarId = null, hostile = true,
	}


static func ht(h: Dictionary) -> Dictionary:
	return DHumans.HTP[h["type"]]


static func mk_barricade(x: float) -> Dictionary:
	return {id = Rng.uid(), x = x, hp = 140.0, maxHp = 140.0}


static func mk_turret(idx: int = 0, x: Variant = null) -> Dictionary:
	return {id = Rng.uid(), x = float(x) if x != null else float(World.WX + 10 + idx * 18), y = float(World.GY - 50), lane = 0, lastShot = 0.0, hp = 200, maxHp = 200}


# ── Waves ──────────────────────────────────────────────────────────

## Zombie spawn queue for wave n under an optional modifier, paced in
## surges (mkWave). `foes`: the difficulty's share of them.
static func mk_wave(n: int, mod: Variant = null, foes: float = 1.0) -> Array:
	var D := DDifficulty.DIFFICULTY
	var B := DDifficulty.BALANCE
	var mul: float = (B["megaWaveMultiplier"] if n == int(B["maxWaves"]) else DThreats.pace(n)) * foes
	var nw := int(floor((float(D["walkerBase"]) + n * float(D["walkerPerWave"])) * mul))
	var nr := int(floor(maxi(0, n - (int(D["runnerFromWave"]) - 1)) * float(D["runnerPerWave"]) * mul))
	var nt := int(floor(maxi(0, n - (int(D["tankFromWave"]) - 1)) * float(D["tankPerWave"]) * mul))
	var ns := int(floor((n - 5) * 0.3 * mul)) if n >= 7 else 0
	var nb := int(floor((n - 13) / 4.0 * mul)) if n >= 16 else 0
	if mod == "rush":
		var k := roundi(nw * 0.7)
		nw -= k
		nr += k
	if mod == "heavy":
		nw = ceili(nw * 0.5)
		nt += maxi(2, int(floor(n / 5.0)))
		nb += 1
	if mod == "acid":
		ns += 3 + int(floor(n / 6.0))
	# The ones with a trick of their own come in place of walkers.
	var tricks := []
	for k: String in DThreats.KINDS:
		for i in mini(roundi(DThreats.count(k, n) * minf(1.5, mul)), maxi(0, nw - 2)):
			tricks.append(k)
			nw -= 1
	var light := []
	light.append_array(tricks)
	for i in nw: light.append("walker")
	for i in nr: light.append("runner")
	for i in ns: light.append("spitter")
	Rng.shuffle(light)
	var heavy := []
	for i in nt: heavy.append("tank")
	for i in nb: heavy.append("brute")
	var units := light.duplicate()
	for i in heavy.size():
		var pos := int(floor(units.size() * (0.3 + 0.7 * (i + 0.5) / heavy.size())))
		units.insert(pos, heavy[i])
	var surge := mini(20, 6 + int(floor(n / 2.0))) * (1.4 if mod == "rush" else 1.0)
	var lull := maxf(3000.0, 5500.0 - n * 80.0)
	var haste := lerpf(DThreats.HASTE[0], DThreats.HASTE[1], minf(1.0, float(n) / DThreats.HASTE[2]))
	var lanes := _push(n)
	var boss_at := int(floor(units.size() * 0.55)) if DWaveMods.is_boss_wave(n, int(B["maxWaves"])) else -1
	var q := []
	var t := 0.0
	var in_surge := 0
	for i in units.size():
		var type: String = units[i]
		if i == boss_at:
			t += lull * 1.3
			q.append({type = "brute", boss = true, at = t})
			t += 2500.0
			in_surge = 0
		if in_surge >= surge:
			t += lull
			in_surge = 0
			lanes = _push(n)
		q.append({type = type, at = t, lane = lanes[Rng.pick(lanes.size())]})
		t += float(GAP[type]) * haste * (0.7 + Rng.rand() * 0.6) * (0.7 if mod == "rush" and type == "runner" else 1.0)
		in_surge += 1
	if boss_at >= units.size():
		q.append({type = "brute", boss = true, at = t + lull})
	q.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	return q


## The lanes of one push: all of them, one, or the two at the sides.
static func _push(n: int) -> Array:
	var r := Rng.rand()
	if n < 4 or r < 0.34:
		return [0, 1, 2]
	return [0, 2] if r < 0.68 else [Rng.pick(3)]


## Hostile survivor wave: groups of knifemen with their gunmen behind
## them, and a pause to reload and regroup before the next group.
static func mk_human_wave(n: int, foes: float = 1.0) -> Array:
	var D := DDifficulty.DIFFICULTY
	var total: int = int(D["humanBase"]) + int(floor((n - DHumans.HUMAN_WAVE_FIRST) / float(DHumans.HUMAN_WAVE_EVERY))) * int(D["humanPerHumanWave"]) + int(floor(n / 2.0))
	total = roundi(total * foes)
	var gunmen := maxi(2, int(floor(total * float(D["humanGunmanRatio"]))))
	var knifemen := total - gunmen
	var q := []
	var cad := float(D["humanCadence"])
	var groups := maxi(2, ceili(total / float(D["humanGroup"])))
	var t := 0.0
	for g in groups:
		var kn := knifemen * (g + 1) / groups - knifemen * g / groups
		var gn := gunmen * (g + 1) / groups - gunmen * g / groups
		for i in kn:
			q.append({type = "knifeman", at = t + i * cad * 0.7 + Rng.rand() * 500.0})
		for i in gn:
			q.append({type = "gunman", at = t + 2200.0 + i * cad + Rng.rand() * 500.0})
		t += maxf(kn * cad * 0.7, 2200.0 + gn * cad) + float(D["humanLull"])
	q.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	return q


# ── Gear (entities/gear.js) ────────────────────────────────────────

static func max_stam(sol: Dictionary) -> float:
	return 100.0 * DDifficulty.get_soldier_perk_effect(sol, "stamMul", 1.0) * float(sol.get("stamMul", 1.0))


static func tick_stam(sol: Dictionary, dt: float) -> void:
	var mx := max_stam(sol)
	var cur: float = sol["stam"] if sol.get("stam") != null else mx
	sol["stam"] = minf(mx, cur + 0.022 * dt * DDifficulty.get_soldier_perk_effect(sol, "stamMul", 1.0))


static func spend_stam(sol: Dictionary, n: float) -> bool:
	var mx := max_stam(sol)
	var cur: float = sol["stam"] if sol.get("stam") != null else mx
	if cur < n:
		return false
	sol["stam"] = cur - n
	return true


static func winded(sol: Dictionary) -> bool:
	var cur: float = sol["stam"] if sol.get("stam") != null else max_stam(sol)
	return cur < SWING_COST


## {type, rate, dmg} of the soldier's melee weapon (knife fallback).
static func melee_stats(sol: Dictionary) -> Dictionary:
	var type := DWeapons.melee_of(sol)
	var M: Dictionary = DWeapons.MELEE[type]
	return {type = type, rate = float(M["rate"]) * (1.8 if winded(sol) else 1.0),
		dmg = roundi(float(M["dmg"]) * DDifficulty.get_soldier_perk_effect(sol, "meleeMul", 1.0))}


## One hit's worth of wear. Returns the weapon type if it just broke.
static func wear_melee(sol: Dictionary) -> String:
	spend_stam(sol, SWING_COST)
	var m: Variant = sol.get("melee")
	if not (m is Dictionary):
		return ""
	m["dur"] = float(m["dur"]) - DDifficulty.get_soldier_perk_effect(sol, "wearMul", 1.0)
	if float(m["dur"]) > 0:
		return ""
	sol["melee"] = null
	return m["type"]


static func mag_size(sol: Dictionary, w: String) -> int:
	var ext: bool = sol.get("upgrades") is Dictionary and bool((sol["upgrades"] as Dictionary).get("extMag", false))
	return int(DWeapons.WPN[w]["ammo"]) + (10 if ext and ["rifle", "pistol"].has(DWeapons.wbase(w)) else 0)


static func mk_armory() -> Dictionary:
	return {guns = {}, melee = []}


static func ensure_armory(gs: Dictionary) -> Dictionary:
	if not (gs.get("armory") is Dictionary):
		gs["armory"] = mk_armory()
	var a: Dictionary = gs["armory"]
	if not (a.get("guns") is Dictionary):
		a["guns"] = {}
	if not (a.get("melee") is Array):
		a["melee"] = []
	return a


static func stash_gear(gs: Dictionary, item: Dictionary) -> void:
	var a := ensure_armory(gs)
	if item["kind"] == "gun":
		a["guns"][item["w"]] = int(a["guns"].get(item["w"], 0)) + 1
	else:
		a["melee"].append({type = item["type"], dur = item.get("dur", DWeapons.MELEE[item["type"]]["dur"])})


# ── Game state (entities/gameState.js) ────────────────────────────

static func record_death(gs: Dictionary, victim: Dictionary) -> void:
	if victim.get("civilian", false):
		gs["civiliansLost"] = int(gs.get("civiliansLost", 0)) + 1
	else:
		gs["soldiersLost"] = int(gs.get("soldiersLost", 0)) + 1
	Bonds.on_death(gs, victim)


## A new run (mkGS): the durable fields and the siege's transient ones.
static func mk_gs() -> Dictionary:
	var delta := mk_soldier("Delta", "sniper", 0, 100, 0, false, true)
	delta["x"] = float(World.WX - 40)
	delta["state"] = "idle"
	var gs := {
		phase = "menu", day = 1, wave = 1, baseHp = 300.0, baseMaxHp = 300.0,
		resources = {food = 80, ammo = 150, medicine = 12, materials = 35, sniperAmmo = 15, turretAmmo = 30, smoke = 1},
		soldiers = [
			mk_soldier("Alpha", "rifle", 224, 100, 0),
			mk_soldier("Bravo", "rifle", 248, 100, 1),
			mk_soldier("Charlie", "pistol", 272, 100, 2),
			delta,
		],
		zombies = [], humans = [], bullets = [], effects = [], barricades = [], turrets = [], soundQ = [],
		spawnQueue = [], waveTime = 0.0, waveClearAt = null, waveComplete = false,
		score = 0, kills = 0, zombiesSpawned = 0, shakeTimer = 0.0, cameraX = 0.0,
		squadTarget = null, squadLane = null, selectedSoldierId = null,
		isHumanWave = false, reserve = [],
		expeditionsToday = 0, lastEvacWave = -10, transmissionsDone = [], pendingTransmission = null,
		lastFoodReport = null, lastSupplyDrop = null, lastConvoy = null,
		usedNames = ["Alpha", "Bravo", "Charlie", "Delta"],
		workbench = {built = false}, researchLab = {built = false},
		research = {activeId = null, progress = 0, completed = []},
		fort = {}, difficulty = "normal",
		dayEvent = null, eventLater = [], eventsPast = [], dayNews = [], run = null,
		traps = [], bonds = {}, bondNews = [], tally = {},
		city = DCity.mk_city(), armory = mk_armory(), compact = DFaction.mk_compact(),
		quests = DQuests.mk_quests(),
		startedAt = int(Time.get_unix_time_from_system() * 1000.0), playMs = 0,
		soldiersLost = 0, civiliansLost = 0,
	}
	return gs
