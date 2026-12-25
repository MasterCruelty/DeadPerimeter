class_name Mission
## The sortie engine (port of the simulation half of
## src/update/mission.js: mkMission, updateMission and their helpers;
## the drawing half is render/mission_view.gd and ui/mission_hud.gd).
##
## A mission is a Dictionary with the React field names (m.soldier,
## m.followers, m.zombies, m.pickups, ...). update_mission(m, now, dt)
## advances it by dt ms on its own clock (m.simNow, owned by the
## screen); sounds go to m.soundQ as the React event dicts, radio lines
## through Radio.push_radio(m, ...), floating texts and hit sparks to
## m.effects. All randomness goes through Rng, so a seeded mission
## replays exactly (and, with Rng.seed_mulberry, matches the React
## build call for call: tests/fixtures/sortie_ref.json).

const MGY := Depth.MGY
const JUMP_GRAV := 0.55
const JUMP_VEL := -8.6
const RESOURCE_TYPES := ["ammo", "medicine", "food", "materials", "sniperAmmo", "turretAmmo"]
const INDOOR_POOL := ["police_interior", "armory_interior", "office_interior"]
const RC_NAMES := ["Survivor", "Refugee", "Doctor", "Nurse", "Engineer", "Teacher"]

## Container loot by type (the searchable obstacles).
const LOOT_TABLE := {
	"desk": ["medicine", "food", "materials"],
	"filing-cabinet": ["materials", "food"],
	"locker": ["ammo", "materials"],
	"evidence-box": ["ammo", "materials"],
	"gun-rack": ["ammo", "ammo", "sniperAmmo"],
	"glass-case": ["ammo", "sniperAmmo"],
	"workbench": ["materials", "materials", "ammo"],
	"cubicle": ["food", "medicine"],
	"photocopier": ["materials"],
	"water-cooler": ["food", "food", "medicine"],
	"crate": ["materials", "ammo", "food"],
	"ammo-crate": ["ammo", "ammo", "turretAmmo"],
	"container": ["materials", "ammo"],
	"trash-bin": ["food"],
	"medkit": ["medicine", "medicine"],
}


static func _f(d: Dictionary, k: String, def: float = 0.0) -> float:
	return Sortie.f(d, k, def)


static func _sound(m: Dictionary, e: Dictionary) -> void:
	m["soundQ"].append(e)


static func _fx(m: Dictionary, e: Dictionary) -> void:
	m["effects"].append(e)


static func _txt(m: Dictionary, x: float, y: float, v: String, col: String, now: float, dur: float) -> void:
	m["effects"].append({type = "txt", x = x, y = y, v = v, col = col, at = now, dur = dur})


static func _drops(n: int, vx: float, vy: float, vy0: float, r0: float, r1: float) -> Array:
	var out: Array = []
	for i in n:
		out.append({x = 0.0, y = 0.0, vx = (Rng.rand() - 0.5) * vx, vy = -Rng.rand() * vy - vy0, r = r0 + Rng.rand() * r1})
	return out


# ── Radio helpers ──────────────────────────────────────────────────

## "I'm hit" once per low-HP descent; resets above 60%.
static func hurt_callout(m: Dictionary, p: Variant) -> void:
	if not (p is Dictionary) or p["state"] == "dead" or p.get("civilian", false) or float(p["hp"]) <= 0:
		return
	var pct := float(p["hp"]) / _f(p, "maxHp", 100.0)
	if pct < 0.35 and not p.get("_hurtCallout", false):
		p["_hurtCallout"] = true
		Radio.push_radio(m, "hurt", {urgent = true, speaker = p})
	elif pct > 0.60:
		p["_hurtCallout"] = false


static func _kill_chatter(m: Dictionary, sol: Dictionary) -> void:
	if sol.is_empty() or sol.get("civilian", false):
		return
	if Rng.rand() < 0.08:
		Radio.push_radio(m, "kill", {speaker = sol})


## Called whenever the lead's hp drops to 0. If a follower is still
## alive, promote them to the new lead so the player keeps an avatar
## and the mission continues. The mission only fails when EVERY party
## member is dead.
static func promote_lead_on_death(m: Dictionary, now: float) -> bool:
	var s: Dictionary = m["soldier"]
	if float(s["hp"]) > 0:
		return false
	if s["state"] != "dead":
		s["state"] = "dead"
	var heir: Variant = null
	for f: Dictionary in m.get("followers", []):
		if float(f["hp"]) > 0 and f["state"] != "dead":
			heir = f
			break
	if heir == null:
		return false
	var fs: Array = (m["followers"] as Array).filter(func(f: Dictionary) -> bool: return f["id"] != heir["id"])
	fs.push_front(s)
	m["followers"] = fs
	heir["facing"] = s["facing"]
	heir.erase("_aimDepth")
	m["soldier"] = heir
	_txt(m, heir["x"], MGY - 90 + Depth.dep(heir), I18n.t("LEAD DOWN — {name} TAKING POINT", {name = str(heir["name"]).to_upper()}), "#ff8844", now, 2600)
	Radio.push_radio(m, "advance", {line = "I've got point!", urgent = true, speaker = heir})
	return true


## Combat modifiers a soldier carries into a mission: their own weapon
## perks (workbench) and the base-wide research.
static func mission_modifiers(orig: Dictionary, research_completed: Array) -> Dictionary:
	var res := func(key: String, def: float) -> float:
		var v := def
		for id: Variant in research_completed:
			var r := DDifficulty.research(str(id))
			if r.is_empty() or not (r.get("effects") is Dictionary) or not (r["effects"] as Dictionary).has(key):
				continue
			v = v * float(r["effects"][key]) if key.ends_with("Mul") else v + float(r["effects"][key])
		return v
	var is_sniper := DWeapons.wbase(orig["weapon"]) == "sniper"
	var out := {
		dmgMul = DDifficulty.get_soldier_perk_effect(orig, "damageMul", 1.0) * float(res.call("soldierDamageMul", 1.0)),
		rlMul = DDifficulty.get_soldier_perk_effect(orig, "reloadMul", 1.0) * float(res.call("reloadMul", 1.0)),
		rangeBonus = DDifficulty.get_soldier_perk_effect(orig, "rangeBonus", 0.0) + (float(res.call("sniperRangeBonus", 0.0)) if is_sniper else 0.0),
		tankMul = float(res.call("rifleVsTankMul", 1.0)) if DWeapons.wbase(orig["weapon"]) == "rifle" else 1.0,
	}
	out["rlMul"] = float(out["rlMul"]) * Roles.reload_mul(orig)
	out["rangeBonus"] = float(out["rangeBonus"]) + Roles.range_bonus(orig)
	# Civilian volunteers: untrained aim, less wind.
	if orig.get("volunteer", false):
		out["aimJitter"] = DDifficulty.BALANCE["volunteerAimJitter"]
		out["stamMul"] = DDifficulty.BALANCE["volunteerStamMul"]
	return out


static func eff_rl(who: Dictionary, w: Dictionary) -> float:
	return float(w["rl"]) * _f(who, "rlMul", 1.0)


static func eff_range(who: Dictionary, w: Dictionary) -> float:
	return float(w["range"]) + _f(who, "rangeBonus")


static func _mk_z(type: String, x: float, extra: Dictionary = {}, d: Variant = null) -> Dictionary:
	var z: Dictionary = DZombies.ZTP[type]
	var id := Rng.uid()
	var depth: float = Depth.any_depth() if d == null else float(d)
	var e := {
		id = id, type = type, z = z, x = x, depth = depth, hp = float(z["hp"]), maxHp = float(z["hp"]),
		spd = float(z["spd"]) * (0.85 + Rng.rand() * 0.3),
		state = "idle", facing = -1, walkPhase = Rng.rand() * PI * 2,
		atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0, lane = 0, activated = false,
	}
	e.merge(extra, true)
	return e


# ── mkMission ──────────────────────────────────────────────────────

## The run's difficulty on the health of whoever is out there.
static func toughen(m: Dictionary, k: float) -> void:
	if k == 1.0:
		return
	for z: Dictionary in (m["zombies"] as Array) + (m.get("humans", []) as Array):
		z["hp"] = float(roundi(float(z["hp"]) * k))
		z["maxHp"] = z["hp"]


## mkMission(party, dest, wave, magsPerSoldier, researchCompleted).
## magsPerSoldier: how many magazines each party member carries (1 =
## only the loaded one); playMission's loadout sets orig._sortieMags.
static func mk_mission(party_soldiers: Array, dest: Dictionary, wave: int = 1, mags_per_soldier: int = 2, research_completed: Array = []) -> Dictionary:
	var zombies: Array = []
	var pickups: Array = []
	var obstacles: Array = []
	# City-map locations are longer EXPLORE missions (city_mission.gd).
	var explore: bool = dest.get("locId") != null and str(dest["locId"]) != ""
	SortieWorld.set_mission_width(dest.get("W") if explore else 0)
	var W := SortieWorld.W
	var width_mul := W / 1900.0
	var risk: String = dest.get("risk", "LOW")

	var wave_above := maxi(0, wave - 5)
	var enable_spitter := wave >= 5
	var enable_high_tank := wave >= 4
	var spit_dmg_scaled := maxf(3.0, Js.rnd(float(DZombies.ZTP["spitter"]["dmg"]) * (0.7 + wave_above * 0.10)))
	var spit_rate_scaled := maxf(1500.0, 2800.0 - wave_above * 130)
	var spit_extra := {_spitDmg = spit_dmg_scaled, _spitRate = spit_rate_scaled}

	var total_z := int(floor((4 * _f(dest, "zSpawn") + Rng.rng(0, 3)) * (width_mul if explore else 1.0)))
	for i in total_z:
		var x := 400 + Rng.rand() * (W - 700)
		var types: Array
		if risk == "LOW":
			types = ["walker"]
		elif risk == "MED":
			types = ["walker", "walker", "walker", "runner", "spitter"] if enable_spitter else ["walker", "walker", "walker", "runner"]
		else:
			var base: Array = ["walker", "runner", "runner", "spitter"] if enable_spitter else ["walker", "walker", "runner", "runner"]
			types = base + ["tank"] if enable_high_tank else base
		var t: String = types[Rng.pick(types.size())]
		zombies.append(_mk_z(t, x, spit_extra if t == "spitter" else {}))

	# The destination's loot table drives the pickups.
	var pk_options: Array = []
	for t: Variant in dest.get("loot", []) if dest.get("loot") is Array else []:
		if RESOURCE_TYPES.has(t):
			pk_options.append(t)
	if pk_options.is_empty():
		pk_options = ["medicine", "food"] if risk == "LOW" else ["ammo", "materials"] if risk == "MED" else ["ammo", "medicine", "materials"]
	var loot_left: float = _f(dest, "lootLeft", 1.0) if dest.get("lootLeft") != null else 1.0
	var pk_count := int(Js.rnd((6.0 if risk == "LOW" else 7.0 if risk == "MED" else 9.0) * (width_mul * (0.25 + 0.75 * loot_left) if explore else 1.0)))
	var value_mul: float = _f(dest, "valueMul", 1.0) if dest.get("valueMul") else 1.0
	for i in pk_count:
		var x := maxf(260.0, minf(W - 160, Js.rnd(300 + (W - 520) * (i + 1) / (pk_count + 1)) + Rng.rng(-50, 50)))
		var type: String = pk_options[Rng.pick(pk_options.size())]
		var id := Rng.uid()
		var d := Depth.any_depth(10, Depth.BAND - 8)
		pickups.append({id = id, x = x, depth = d, type = type, value = DRewards.pickup_value(type, wave, x, W, value_mul), collected = false, lane = 0})
	var loot: Array = dest.get("loot", []) if dest.get("loot") is Array else []
	var civ_base := 1.0 if risk == "HIGH" else 0.6 if risk == "MED" else 0.0
	var lost_base := 0.55 if risk == "HIGH" else 0.22 if risk == "MED" else 0.0
	if loot.has("civilian") and Rng.rand() < civ_base:
		pickups.append({id = Rng.uid(), x = W - 200, depth = Depth.any_depth(), type = "civilian", value = 1, collected = false, lane = 0})
	if loot.has("lostSoldier") and Rng.rand() < lost_base:
		var lx := W - 320 + Rng.rng(-40, 40)
		pickups.append({id = Rng.uid(), x = lx, depth = Depth.any_depth(), type = "lostSoldier", value = 1, collected = false, lane = 0})

	# Vaccine campaign — the hospital act holds the sample deep in the map.
	if dest.get("_vaccineSegment") == "hospital":
		pickups.append({id = Rng.uid(), x = W - 180, depth = Js.rnd(Depth.BAND / 2.0), type = "vaccine", value = 1, collected = false, lane = 0, _vaccine = true})

	var vac_seg: Variant = dest.get("_vaccineSegment")
	var objective: String
	if vac_seg == "rooftop":
		objective = "defend"
	elif vac_seg != null:
		objective = "reach"
	elif explore:
		objective = "explore"
	else:
		objective = "defend" if risk != "LOW" and Rng.rand() < 0.30 else "reach"
	var defend_anchor := W * 0.45
	var defend_duration := 75000.0 if vac_seg == "rooftop" else 45000.0

	# Branching path (reach, MED/HIGH, not the finale).
	var fork: Variant = null
	if objective == "reach" and risk != "LOW" and vac_seg == null and Rng.rand() < 0.50:
		fork = {startX = W * 0.40, endX = W * 0.62}
	if fork != null:
		var inner_start := float(fork["startX"]) + 60
		var inner_end := float(fork["endX"]) - 60
		var lo := ["ammo", "turretAmmo", "materials"]
		var hi := ["medicine", "sniperAmmo", "food", "medicine"]
		for i in 3:
			var fx := inner_start + (inner_end - inner_start) * (i + 1) / 4.0 + Rng.rng(-20, 20)
			var tlo: String = lo[Rng.pick(lo.size())]
			var thi: String = hi[Rng.pick(hi.size())]
			var vlo := Rng.rng(10, 18) if tlo == "ammo" else Rng.rng(8, 14) if tlo == "turretAmmo" else Rng.rng(4, 8)
			var vhi := Rng.rng(4, 8) if thi == "medicine" else Rng.rng(2, 4) if thi == "sniperAmmo" else Rng.rng(5, 10)
			var id1 := Rng.uid()
			pickups.append({id = id1, x = fx, depth = Depth.fork_mid() + 12 + Rng.rng(0, 14), type = tlo, value = vlo, collected = false, lane = 0, fork = true})
			var id2 := Rng.uid()
			pickups.append({id = id2, x = fx, depth = Depth.fork_mid() - 12 - Rng.rng(0, 14), type = thi, value = vhi, collected = false, lane = 1, fork = true})

	# End-of-stage Brute boss on HIGH-risk runs.
	if risk == "HIGH":
		var bz: Dictionary = DZombies.ZTP["brute"]
		zombies.append({id = Rng.uid(), type = "brute", z = bz, x = W - 220, depth = Js.rnd(Depth.BAND / 2.0), hp = float(bz["hp"]), maxHp = float(bz["hp"]),
			spd = float(bz["spd"]), state = "idle", facing = -1, walkPhase = Rng.rand() * PI * 2,
			atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0, lane = 0, activated = false})

	# Rescuable civilians along the path.
	var rescuables: Array = []
	var rc_count := Rng.rng(0, 1) if risk == "LOW" else Rng.rng(1, 2)
	for i in rc_count:
		var id := Rng.uid()
		var nm: String = RC_NAMES[Rng.pick(RC_NAMES.size())]
		nm += "-%d" % (int(floor(Rng.rand() * 90)) + 10)
		var rx: float = 500 + floor(W / (rc_count + 2)) * (i + 1) + Rng.rng(-80, 80)
		var rd := Depth.any_depth()
		rescuables.append({id = id, name = nm, x = rx, depth = rd, hp = 30.0, maxHp = 30.0, facing = 1, state = "idle", hurtTimer = 0.0, walkPhase = Rng.rand() * PI * 2})

	var biome_key: String = dest.get("biome", DBiomes.DEFAULT_BIOME) if dest.get("biome") else DBiomes.DEFAULT_BIOME
	var biome: Dictionary = DBiomes.BIOMES.get(biome_key, DBiomes.BIOMES[DBiomes.DEFAULT_BIOME])
	var indoor_biome_key: Variant = null
	var entrance_x := 0.0
	if not explore and not biome.get("indoor", false) and risk != "LOW" and Rng.rand() < 0.55:
		indoor_biome_key = INDOOR_POOL[Rng.pick(INDOOR_POOL.size())]
		entrance_x = floor(W * (0.38 + Rng.rand() * 0.08))
	var indoor_biome: Variant = DBiomes.BIOMES[indoor_biome_key] if indoor_biome_key != null else null
	var obs_count := Rng.rng(4, 9)
	for i in obs_count:
		var ox := 200 + i * W / (obs_count + 1) + Rng.rng(-50, 50)
		var use_indoor: bool = indoor_biome != null and ox >= entrance_x
		var pool: Array = indoor_biome["obstacles"] if use_indoor else biome["obstacles"]
		var otype: String = pool[Rng.pick(pool.size())]
		var searchable: bool = DBiomes.SEARCHABLE_TYPES.has(otype) and Rng.rand() < (0.55 if use_indoor else 0.30)
		obstacles.append(Depth.place_obstacle({x = ox, type = otype, searchable = searchable, searched = false}))
	var props: Array = []
	var pstep := float(biome["propsPerStep"])
	var px := pstep
	while px < W - 50:
		var ptype: String = indoor_biome["propType"] if indoor_biome != null and px >= entrance_x else biome["propType"]
		props.append({x = px + Rng.rng(-30, 30), depth = 0.0, type = ptype})
		px += pstep

	# ── Vertical layout ──
	var platforms: Array = []
	var ladders: Array = []
	var FLOOR_Y := MGY - 80
	var buildings: Array = []
	if biome.get("indoor", false):
		var bx := 220.0
		var bw := W - 280
		buildings.append({x = bx, w = bw, floorY = FLOOR_Y, biomeKey = biome_key})
		platforms.append({x = bx + 40, y = FLOOR_Y, w = bw - 80, type = "floor"})
		ladders.append({x = bx + floor(bw * 0.30), yTop = FLOOR_Y, yBot = MGY, type = "stairs", slopeDir = 1})
		ladders.append({x = bx + floor(bw * 0.72), yTop = FLOOR_Y, yBot = MGY, type = "stairs", slopeDir = -1})
	elif indoor_biome != null:
		var bx := entrance_x + 30
		var bw := W - bx - 60
		buildings.append({x = bx, w = bw, floorY = FLOOR_Y, biomeKey = indoor_biome_key})
		platforms.append({x = bx + 40, y = FLOOR_Y, w = bw - 80, type = "floor"})
		ladders.append({x = bx + floor(bw * 0.18), yTop = FLOOR_Y, yBot = MGY, type = "stairs", slopeDir = 1})
		ladders.append({x = bx + floor(bw * 0.78), yTop = FLOOR_Y, yBot = MGY, type = "stairs", slopeDir = -1})
	else:
		var ledge_count := Rng.rng(2, 3)
		for i in ledge_count:
			var seg_w := (W - 400) / ledge_count
			var lx := 280 + i * seg_w + Rng.rng(-40, 80)
			var ly := MGY - Rng.rng(45, 65)
			var lw := float(Rng.rng(120, 180))
			platforms.append({x = lx, y = ly, w = lw, type = "ledge"})
			var on_left := i % 2 == 0
			ladders.append({x = lx + 10 if on_left else lx + lw - 14, yTop = ly, yBot = MGY, type = "ladder", slopeDir = 1 if on_left else -1})

	# Elevate ~35% of the pickups inside the building to the upper floor.
	if buildings.size() > 0:
		var upper: Variant = null
		for p: Dictionary in platforms:
			if p["type"] == "floor":
				upper = p
				break
		if upper != null:
			var ux := float(upper["x"])
			var uw := float(upper["w"])
			var cands: Array = pickups.filter(func(p: Dictionary) -> bool:
				return not p.get("standingY") and not p.get("fork", false) and float(p["x"]) > ux + 20 and float(p["x"]) < ux + uw - 20)
			var n := int(floor(cands.size() * 0.35))
			for i in n:
				var p: Dictionary = cands[i]
				p["standingY"] = float(upper["y"]) - MGY
				p["depth"] = 0.0
				p["value"] = int(Js.rnd(float(p["value"] if p.get("value") else 1) * 1.4))
	# A few dead on the platforms of indoor sections.
	if (biome.get("indoor", false) or indoor_biome != null) and platforms.size() > 0:
		var cands: Array = zombies.filter(func(z: Dictionary) -> bool: return z["type"] == "walker" or z["type"] == "runner" or z["type"] == "spitter")
		var n := int(floor(cands.size() * 0.18))
		for i in n:
			var z: Dictionary = cands[i]
			var p: Dictionary = platforms[Rng.pick(platforms.size())]
			if float(p["x"]) < 200:
				continue
			z["x"] = float(p["x"]) + 12 + Rng.rand() * maxf(8.0, float(p["w"]) - 24)
			z["standingY"] = float(p["y"]) - MGY
			z["depth"] = 0.0

	# Hazards: mines (one-shot AoE) + acid pools (slow + dot).
	var hazards: Array = []
	var mine_count := 0 if risk == "LOW" else Rng.rng(1, 2) if risk == "MED" else Rng.rng(2, 4)
	var acid_count := 0 if risk == "LOW" else Rng.rng(0, 1) if risk == "MED" else Rng.rng(1, 3)
	for i in mine_count:
		var id := Rng.uid()
		var mx := 350 + Rng.rand() * (W - 600)
		hazards.append({id = id, type = "mine", x = mx, depth = Depth.any_depth(), dmg = 30.0, triggered = false, triggeredAt = 0.0, hp = 1, radius = 40.0})
	for i in acid_count:
		var cx := 400 + Rng.rand() * (W - 700)
		var id := Rng.uid()
		var ad := Depth.any_depth(14, Depth.BAND - 14)
		hazards.append({id = id, type = "acid", x = cx, depth = ad, w = 50.0 + floor(Rng.rand() * 40), dmg = 2.0})

	# The first soldier is the player-controlled lead; the rest follow.
	var lead: Dictionary = party_soldiers[0]
	var build := func(orig: Dictionary, offset: int) -> Dictionary:
		var id := Rng.uid()
		var sm: Variant = orig.get("_sortieMags")
		var mags: int = int(sm) if sm != null else mags_per_soldier
		var s := {
			id = id, origId = orig["id"], name = orig["name"], weapon = orig["weapon"],
			x = 80.0 - offset * 30, depth = Depth.formation_depth(Js.rnd(Depth.BAND / 2.0), offset - 1, Depth.BAND), lane = 0, hp = float(orig["hp"]), maxHp = float(orig["maxHp"]),
			ammo = maxi(0, int(orig.get("ammo", 0))), maxAmmo = int(orig["maxAmmo"]),
			magsLeft = maxi(0, mags - 1), knifeReady = false,
			melee = (orig["melee"] as Dictionary).duplicate() if orig.get("melee") is Dictionary else null,
			skills = orig.get("skills"), upgrades = orig.get("upgrades"), _kills = 0,
			jumpY = 0.0, vy = 0.0,
			civilian = bool(orig.get("civilian", false)), veteran = bool(orig.get("veteran", false)), jacket = orig.get("jacket"),
			state = "idle", facing = 1,
			lastShot = 0.0, reloadStart = 0.0, shootAt = 0.0, knifeTimer = 0.0,
			walkPhase = Rng.rand() * PI * 2, hurtTimer = 0.0, reloadTriggered = false,
			onExpedition = true,
		}
		if orig.get("lookId") != null:
			s["lookId"] = orig["lookId"]
		if orig.has("role"):
			s["role"] = orig["role"]
			s["level"] = DProgression.level_of(orig)   # what they wear goes by it
		s.merge(mission_modifiers(orig, research_completed), true)
		return s
	var msol: Dictionary = build.call(lead, 0)
	var followers: Array = []
	for i in range(1, party_soldiers.size()):
		followers.append(build.call(party_soldiers[i], i))

	# ── Survivor encounter ──
	var humans: Array = []
	var encounter: Variant = null
	if objective != "defend":
		encounter = DExpeditions.roll_encounter(risk)
		if encounter != null:
			encounter = (encounter as Dictionary).duplicate()
			encounter["x"] = W * (0.32 + Rng.rand() * 0.10)
			encounter["resolved"] = false
			encounter["clearRadius"] = 220.0
			encounter["_proxCleared"] = false
			for i in range(zombies.size() - 1, -1, -1):
				if absf(float(zombies[i]["x"]) - float(encounter["x"])) <= 220.0:
					zombies.remove_at(i)
			var bandit: bool = encounter["type"] == "hostile"
			var count := Rng.rng(3, 4) if bandit else Rng.rng(2, 3)
			var weapons: Array = ["pistol", "pistol", "pistol", "shotgun", "shotgun"] if bandit else ["pistol", "pistol", "pistol", "shotgun"]
			var ids: Array = []
			for i in count:
				var w: String = weapons[Rng.pick(weapons.size())]
				var meta: Dictionary = DWeapons.WPN[w]
				var id := Rng.uid()
				var hd := Js.rnd(10 + (i + Rng.rand() * 0.6) * (Depth.BAND - 20) / count)
				humans.append({
					id = id, x = float(encounter["x"]) + 40 + i * 18, depth = hd,
					hp = 50.0, maxHp = 50.0, weapon = w, maxAmmo = int(meta["ammo"]), ammo = int(floor(float(meta["ammo"]) * 0.7)),
					state = "idle", facing = -1, civilian = false, bandit = bandit, hostile = bandit,
					walkPhase = Rng.rand() * PI * 2, lastShot = 0.0, reloadStart = 0.0, hurtTimer = 0.0, deadAt = 0.0,
					activated = false,
				})
				ids.append(id)
			encounter["humanIds"] = ids

	# Defend: a small ambush group just past the anchor, already awake.
	if objective == "defend":
		var ambush_count := Rng.rng(4, 6) if risk == "HIGH" else Rng.rng(3, 4)
		var ambush_types: Array
		if enable_spitter and risk == "HIGH":
			ambush_types = ["walker", "walker", "runner", "tank", "spitter"]
		elif enable_spitter:
			ambush_types = ["walker", "walker", "runner", "spitter"]
		elif risk == "HIGH":
			ambush_types = ["walker", "walker", "runner", "tank"]
		else:
			ambush_types = ["walker", "walker", "runner"]
		for i in ambush_count:
			var t: String = ambush_types[Rng.pick(ambush_types.size())]
			var ax := defend_anchor + 90 + Rng.rand() * 220
			var ex := spit_extra.duplicate() if t == "spitter" else {}
			ex["activated"] = true
			zombies.append(_mk_z(t, ax, ex))

	var mission := {
		W = W, wave = wave, valueMul = value_mul,
		soldier = msol, followers = followers,
		origSoldier = lead, origSoldiers = party_soldiers,
		dest = dest, biomeKey = biome_key, indoorBiomeKey = indoor_biome_key, entranceX = entrance_x, fork = fork,
		humans = humans, encounter = encounter, dialog = null,
		objective = objective, defendAnchor = defend_anchor, defendDuration = defend_duration,
		_spitDmgScaled = spit_dmg_scaled, _spitRateScaled = spit_rate_scaled,
		defendStartedAt = 0.0, defendNextSpawn = 0.0,
		zombies = zombies, pickups = pickups, obstacles = obstacles, props = props, hazards = hazards, rescuables = rescuables,
		platforms = platforms, ladders = ladders, buildings = buildings,
		bullets = [], effects = [], soundQ = [],
		inputUp = false, inputDown = false, cameraX = 0.0, inputLeft = false, inputRight = false, inputShoot = false,
		state = "active",
		activatedCount = 0, killedCount = 0, _lastGoalHint = 0.0,
		collected = {ammo = 0, medicine = 0, food = 0, materials = 0, sniperAmmo = 0, turretAmmo = 0, civilian = null, rescuedCivs = 0, lostSoldier = null, gear = [], quests = []},
		startedAt = 0.0, endedAt = 0.0,
	}
	if explore:
		CityMission.setup_city_mission(mission, dest)
	MissionExtras.setup_mission_extras(mission, dest, wave)
	mission["stats"] = SortieReport.start_sortie_stats(mission)
	return mission


# ── Shared helpers ─────────────────────────────────────────────────

## Wake a hostile and the ones around it (a whole Compact squad hears it).
static func alert_humans(m: Dictionary, h: Dictionary) -> void:
	var r := 500.0 if h.get("compact", false) else 320.0
	for o: Dictionary in m.get("humans", []):
		if o.get("activated", false) or not o.get("hostile", false) or o["state"] == "dead" or absf(float(o["x"]) - float(h["x"])) > r:
			continue
		o["activated"] = true
		m["activatedCount"] = int(m["activatedCount"]) + 1
	if not h.get("activated", false):
		h["activated"] = true
		m["activatedCount"] = int(m["activatedCount"]) + 1


## Standing in an acid pool (an ellipse on the ground at its depth).
static func in_acid(h: Dictionary, p: Dictionary) -> bool:
	return not Depth.aloft(p) and pow((float(p["x"]) - float(h["x"])) / (float(h["w"]) / 2), 2) + pow((Depth.dep(p) - Depth.dep(h)) / 12.0, 2) <= 1


## Walk toward a waypoint {x, d} on the street (rounding the median).
static func _walk_to(e: Dictionary, way: Dictionary, step: float) -> void:
	var dx := float(way["x"]) - float(e["x"])
	if absf(dx) > 3:
		e["facing"] = 1 if dx > 0 else -1
		e["x"] = float(e["x"]) + signf(dx) * minf(absf(dx), step)
	Depth.step_depth(e, float(way["d"]), step * 0.75)
	e["state"] = "walk"


## The stair / ladder the lead can climb from where they stand: at its
## foot from the back of the band, or at its top on the matching floor.
static func ladder_at(m: Dictionary, s: Variant) -> Variant:
	if not (s is Dictionary) or s.get("climbing") != null:
		return null
	var sy := Depth.sy(s)
	for l: Dictionary in m.get("ladders", []) if m.get("ladders") is Array else []:
		if absf(float(s["x"]) - float(l["x"])) < 20 and ((sy == 0 and Depth.dep(s) <= Depth.BACK_REACH) or absf(sy - (float(l["yTop"]) - MGY)) < 6):
			return l
	return null


## Every living party member (lead + alive followers).
static func alive_party(m: Dictionary) -> Array:
	var out: Array = []
	var s: Dictionary = m["soldier"]
	if float(s["hp"]) > 0:
		out.append(s)
	for f: Dictionary in m.get("followers", []):
		if float(f["hp"]) > 0 and f["state"] != "dead":
			out.append(f)
	return out


## What the dead chase and hit: the party, rescuables and activated
## survivors (peaceful traders stay off it during the trade).
static func alive_targets(m: Dictionary) -> Array:
	var out := alive_party(m)
	for r: Dictionary in m.get("rescuables", []):
		if float(r["hp"]) > 0 and r["state"] != "dead":
			out.append(r)
	for h: Dictionary in m.get("humans", []):
		if float(h["hp"]) > 0 and h["state"] != "dead" and h.get("activated", false):
			out.append(h)
	return out


## Shots fired in a room or a building get the short indoor tail.
static func indoor_at(m: Dictionary, x: float) -> bool:
	return m.get("room") != null or CityMission.is_indoor_at(m, x)


## One melee swing (knife / bat / machete / axe) with wear and credit.
static func melee_hit(m: Dictionary, who: Dictionary, tgt: Dictionary, now: float) -> void:
	var ms := Ent.melee_stats(who)
	var dmg := Stealth.stab(m, tgt, float(ms["dmg"]))
	var asleep: bool = Stealth.on(m) and not tgt.get("activated", false)
	tgt["hp"] = float(tgt["hp"]) - dmg
	tgt["hurtTimer"] = 220.0
	_sound(m, {t = "melee", m = ms["type"], zt = tgt.get("type", ""), kill = float(tgt["hp"]) <= 0, x = who["x"]})
	_fx(m, {type = "slash", x = float(tgt["x"]) + float(who["facing"]) * 10, y = MGY - 28 + Depth.dep(tgt) + Depth.sy(tgt), at = now, dur = 230.0})
	_txt(m, tgt["x"], MGY - 58 + Depth.dep(tgt) + Depth.sy(tgt), "-%d" % int(dmg), "#ffcc44", now, 600)
	var broke := Ent.wear_melee(who)
	if broke != "":
		_sound(m, {t = "mbreak", m = broke, x = who["x"]})
		_txt(m, who["x"], MGY - 90 + Depth.dep(who), I18n.t("{w} BROKE", {w = I18n.t(DWeapons.MELEE[broke]["name"]).to_upper()}), "#cc3333", now, 1200)
	if float(tgt["hp"]) <= 0:
		tgt["hp"] = 0.0
		tgt["state"] = "dead"
		tgt["deadAt"] = now
		Wounds.fell(tgt, "knife", int(who["facing"]))
		m["killedCount"] = int(m["killedCount"]) + 1
		who["_kills"] = int(who.get("_kills", 0)) + 1
		if asleep:
			m["quiet"] = int(m.get("quiet", 0)) + 1
			_txt(m, tgt["x"], MGY - 74 + Depth.dep(tgt) + Depth.sy(tgt), I18n.t("SILENT KILL"), "#9ad0ff", now, 1200)
		if tgt.get("type"):
			_sound(m, {t = "zdie", zt = tgt["type"], x = tgt["x"]})
		else:
			_sound(m, {t = "hdie", deep = Sortie.voice_of(tgt), x = tgt["x"]})
		if not tgt.get("type") and tgt.get("colonel", false):
			_txt(m, tgt["x"], MGY - 110, I18n.t("★ COL. VOSS DOWN"), "#ffd54a", now, 2600)
			Radio.push_radio(m, "kill", {line = "The colonel is down! Their line is breaking!", speaker = m["soldier"], cooldown = 0.0})


## The first of the cheapest (a stable sort's [0]).
static func _min_by(list: Array, cost: Callable) -> Variant:
	var best: Variant = null
	var bc := INF
	for e: Variant in list:
		var c: float = cost.call(e)
		if best == null or c < bc:
			best = e
			bc = c
	return best


## Followers' shooting + knife melee (always automatic).
static func ai_shoot(m: Dictionary, who: Dictionary, now: float, dt: float) -> void:
	var w: Dictionary = DWeapons.WPN[who["weapon"]]
	if who["state"] == "reload" and now - float(who["reloadStart"]) >= eff_rl(who, w):
		who["state"] = "idle"
		who["reloadTriggered"] = false
	if who["state"] == "reload":
		return
	# The nearest awake zombie or armed hostile in range; the depth gap
	# counts double. Something up on a floor is out of reach.
	var range_ := eff_range(who, w)
	var lvl := Depth.sy(who)
	var wx := float(who["x"])
	var in_range := func(e: Dictionary) -> bool:
		return e["state"] != "dead" and e.get("activated", false) and absf(float(e["x"]) - wx) <= range_ \
			and not CityMission.barricade_between(m, wx, float(e["x"])) and absf(Depth.sy(e) - lvl) < 22
	var cands: Array = (m["zombies"] as Array).filter(in_range)
	cands.append_array((m.get("humans", []) as Array).filter(func(h: Dictionary) -> bool: return h.get("hostile", false) and in_range.call(h)))
	var tgt: Variant = _min_by(cands, func(e: Dictionary) -> float: return absf(float(e["x"]) - wx) + 2 * Depth.d_gap(e, who))
	if tgt != null and Stealth.on(m) and absf(float(tgt["x"]) - wx) > Stealth.HOLD_FIRE:
		tgt = null
	if tgt == null:
		who.erase("_aimDepth")
		if who["state"] == "shoot" and now - float(who["shootAt"]) > 200:
			who["state"] = "idle"
		return
	who["facing"] = 1 if float(tgt["x"]) > wx else -1
	who["_aimDepth"] = Depth.dep(tgt)
	if int(who["ammo"]) <= 0:
		var mt: Variant = null
		for z: Dictionary in m["zombies"]:
			if z["state"] != "dead" and z["activated"] and absf(float(z["x"]) - wx) < 52 and Depth.d_gap(z, who) < Depth.MELEE_DEPTH and absf(Depth.sy(z) - Depth.sy(who)) < 22:
				mt = z
				break
		if mt != null:
			who["facing"] = 1 if float(mt["x"]) > wx else -1
			who["knifeTimer"] = _f(who, "knifeTimer") + dt
			if float(who["knifeTimer"]) >= float(Ent.melee_stats(who)["rate"]):
				who["knifeTimer"] = 0.0
				who["state"] = "knife"
				who["shootAt"] = now
				melee_hit(m, who, mt, now)
		elif who["state"] == "knife" and now - float(who["shootAt"]) > 300:
			who["state"] = "idle"
			who["knifeTimer"] = 0.0
		return
	# Not lined up yet, or a wreck in the way: hold fire.
	if Depth.d_gap(tgt, who) > (14.0 if w.get("pel") else 9.0) or Depth.cover_between(m, wx, float(tgt["x"]), Depth.dep(who)):
		return
	if now - float(who["lastShot"]) >= float(w["rate"]) * Roles.rate_mul(who, now):
		who["state"] = "shoot"
		who["lastShot"] = now
		who["shootAt"] = now
		who["ammo"] = int(who["ammo"]) - 1
		_sound(m, {"t": "shot", "w": who["weapon"], "x": who["x"], "in": indoor_at(m, wx)})
		_sound(m, {t = "shell"})
		fire_gun(m, who, w, range_)
		_fx(m, {type = "shell", x = wx - float(who["facing"]) * 8, y = MGY - 26 + Depth.dep(who), vx = -float(who["facing"]) * (1.4 + Rng.rand()), at = now, dur = 780.0})
		if int(who["ammo"]) == 0:
			if int(who.get("magsLeft", 0)) > 0:
				who["state"] = "reload"
				who["reloadStart"] = now
				who["ammo"] = int(who["maxAmmo"])
				who["magsLeft"] = int(who["magsLeft"]) - 1
				_sound(m, {t = "reload", w = who["weapon"], dur = eff_rl(who, w)})
			else:
				who["knifeReady"] = true
	elif now - float(who["lastShot"]) > float(w["rate"]) * 0.5:
		who["state"] = "idle"


## Party gunfire: one bullet per pellet, travelling at the shooter's
## depth. Pellet spread fans out in depth as well as on screen.
static func fire_gun(m: Dictionary, who: Dictionary, w: Dictionary, range_: float) -> float:
	Stealth.loud(m, float(who["lastShot"]))
	var fc := float(who["facing"])
	var bx := float(who["x"]) + fc * 38
	var shooter_y := Depth.sy(who)
	var jit := _f(who, "aimJitter")
	var d := Depth.dep(who) + ((Rng.rand() - 0.5) * 2 * jit if jit != 0 else 0.0)
	var bullet_y := MGY + d - 42 * Depth.depth_sc(d) + shooter_y
	var pel := int(w.get("pel", 0))
	var spd := float(w["spd"])
	for p in maxi(1, pel):
		var sp2 := (Rng.rand() - 0.5) * float(w["sp"]) * 2
		m["bullets"].append({
			id = Rng.uid(), x = bx, y = bullet_y, depth = d, ox = who["x"], src = who,
			dx = fc * spd * cos(sp2), dy = 0.0,
			dd = spd * sin(sp2) * (0.55 if pel else 0.3),
			dmg = (float(w["dmg"]) / pel if pel else float(w["dmg"])) * _f(who, "dmgMul", 1.0),
			tankMul = _f(who, "tankMul", 1.0),
			shooterY = shooter_y,
			life = ceilf(range_ / spd * 1.15),
		})
	return bullet_y


## A mine goes off (stepped on, shot, or caught in a grenade blast).
static func detonate_mine(m: Dictionary, h: Dictionary, at: float) -> void:
	if h["triggered"]:
		return
	h["triggered"] = true
	h["triggeredAt"] = at
	_sound(m, {t = "explosion", x = h["x"]})
	Moves.add_shake(m, maxf(0.0, 6 - absf(float(m["soldier"]["x"]) - float(h["x"])) / 120))
	var radius := _f(h, "radius", 40.0)
	for p: Dictionary in alive_party(m):
		if Vector2(float(p["x"]) - float(h["x"]), (Depth.dep(p) - Depth.dep(h)) * 1.5).length() > radius or Depth.aloft(p) or Moves.dodging(p):
			continue
		p["hp"] = float(p["hp"]) - float(h["dmg"])
		p["hurtTimer"] = 320.0
		_txt(m, p["x"], MGY - 70 + Depth.dep(p), I18n.t("MINE -{n}", {n = int(h["dmg"])}), "#ff4400", at, 1200)
		if float(p["hp"]) <= 0:
			p["hp"] = 0.0
			p["state"] = "dead"
			if p["id"] == m["soldier"]["id"]:
				promote_lead_on_death(m, at)
		else:
			hurt_callout(m, p)
	_fx(m, {type = "hit", x = h["x"], y = MGY - 12 + Depth.dep(h), at = at, dur = 480.0})
	_fx(m, {type = "blood", x = h["x"], y = MGY - 12 + Depth.dep(h), drops = _drops(12, 5, 3, 0.5, 2, 4), at = at, dur = 700.0})


static func _hurt_party(m: Dictionary, p: Dictionary, dmg: float, hurt: float, now: float) -> void:
	p["hp"] = float(p["hp"]) - dmg
	p["hurtTimer"] = hurt
	if float(p["hp"]) <= 0:
		p["hp"] = 0.0
		p["state"] = "dead"
		if p["id"] == m["soldier"]["id"]:
			promote_lead_on_death(m, now)
	else:
		hurt_callout(m, p)


# ── updateMission ──────────────────────────────────────────────────

static func update_mission(m: Dictionary, now: float, dt: float) -> void:
	SortieWorld.set_mission_width(m["W"])
	var W := SortieWorld.W
	if m["state"] != "active":
		return
	if m.get("dialog") != null:
		return   # a survivor dialog pauses the world
	if not m.get("startedAt"):
		m["startedAt"] = now
		if m.get("_vaccineScenarioName"):
			_txt(m, m["soldier"]["x"], MGY - 140 + Depth.dep(m["soldier"]), I18n.t(m["_vaccineScenarioName"]).to_upper(), "#ffcc44", now, 3200)
	# Vaccine carrier death: the vial drops where they fell.
	if m.get("_vaccineCollected", false) and m.get("_vaccineCarrierId") != null and not m.get("_vaccineDropped", false):
		var carrier: Variant = null
		for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
			if p is Dictionary and p["id"] == m["_vaccineCarrierId"]:
				carrier = p
				break
		if carrier == null or float(carrier["hp"]) <= 0 or carrier["state"] == "dead":
			var drop_x: float = float(carrier["x"]) if carrier != null else float(m["soldier"]["x"])
			var drop_d: float = (0.0 if Depth.aloft(carrier) else Depth.dep(carrier)) if carrier != null else Depth.dep(m["soldier"])
			var drop_y: Variant = carrier["standingY"] if carrier != null and Depth.sy(carrier) < 0 and carrier.get("climbing") == null else null
			var pk := {id = Rng.uid(), x = drop_x, depth = drop_d, type = "vaccine", value = 1, collected = false, lane = 0, _vaccine = true, _droppedAt = now}
			if drop_y != null:
				pk["standingY"] = drop_y
			m["pickups"].append(pk)
			m["_vaccineDropped"] = true
			m["_vaccineCarrierId"] = null
			_txt(m, drop_x, MGY - 60 + drop_d + (float(drop_y) if drop_y != null else 0.0), I18n.t("💉 VACCINE DROPPED — RECOVER IT"), "#ff8844", now, 2600)

	# The lead died (any cause): a follower takes point; nobody left fails.
	if float(m["soldier"]["hp"]) <= 0 or m["soldier"]["state"] == "dead":
		if not promote_lead_on_death(m, now):
			m["state"] = "lost"
			m["endedAt"] = now
			return
	var s: Dictionary = m["soldier"]
	s["hurtTimer"] = maxf(0.0, float(s["hurtTimer"]) - dt)
	for p: Dictionary in alive_party(m):
		Ent.tick_stam(p, dt)
	for f: Dictionary in m.get("followers", []):
		f["hurtTimer"] = maxf(0.0, float(f["hurtTimer"]) - dt)
	for h: Dictionary in m.get("humans", []):
		h["hurtTimer"] = maxf(0.0, float(h["hurtTimer"]) - dt)

	# Encounter buffer zone: survivors win the camp.
	var enc: Variant = m.get("encounter")
	if enc is Dictionary and not enc["_proxCleared"] and absf(float(s["x"]) - float(enc["x"])) < 280:
		var r := _f(enc, "clearRadius", 170.0) if enc.get("clearRadius") else 170.0
		var zs: Array = m["zombies"]
		for i in range(zs.size() - 1, -1, -1):
			if zs[i]["state"] == "dead":
				continue
			if absf(float(zs[i]["x"]) - float(enc["x"])) <= r:
				zs.remove_at(i)
		enc["_proxCleared"] = true
	# Trader proximity: open the trade dialog.
	if enc is Dictionary and not enc["resolved"] and enc["type"] == "trader":
		if absf(float(s["x"]) - float(enc["x"])) < 90:
			m["dialog"] = {type = "trade", offer = enc["offer"]}
			return

	# Lead movement: A/D along the street, W/S across the band.
	var band := Depth.band_of(m)
	var on_acid := false
	for h: Dictionary in m.get("hazards", []):
		if h["type"] == "acid" and in_acid(h, s):
			on_acid = true
			break
	var move_spd := 2.4 * (dt / 16.0) * (0.5 if on_acid else 1.0) * (Stealth.SPEED if Stealth.on(m) else 1.0)
	var prev_depth := Depth.dep(s)
	if Moves.roll_step(m, s, dt):
		pass   # dodge roll in progress: no steering
	elif s["state"] != "reload" and s["state"] != "knife":
		# Holding fire locks the facing (backpedal while shooting).
		var lock_facing: bool = m.get("inputShoot", false) and int(s["ammo"]) > 0
		var go_d := 0.0 if Depth.aloft(s) else (1.0 if m.get("inputDown", false) else 0.0) - (1.0 if m.get("inputUp", false) else 0.0)
		if m.get("inputRight", false):
			s["x"] = float(s["x"]) + move_spd * (0.7 if lock_facing and int(s["facing"]) < 0 else 1.0)
			if not lock_facing:
				s["facing"] = 1
		elif m.get("inputLeft", false):
			s["x"] = float(s["x"]) - move_spd * (0.7 if lock_facing and int(s["facing"]) > 0 else 1.0)
			if not lock_facing:
				s["facing"] = -1
		if go_d != 0:
			s["depth"] = Depth.dep(s) + go_d * move_spd * Depth.DEPTH_SPD
		if m.get("inputRight", false) or m.get("inputLeft", false) or go_d != 0:
			if s["state"] == "idle":
				s["state"] = "walk"
		elif s["state"] == "walk":
			s["state"] = "idle"
	s["x"] = maxf(40.0, minf(W - 40, float(s["x"])))
	Depth.clamp_depth(m, s)
	Depth.hold_fork(m, s, prev_depth)
	Depth.note_road(m, s)
	# Defend: once the hold started, no retreat past the anchor.
	if m["objective"] == "defend" and m.get("defendStartedAt") and m.get("extraction") == null:
		var min_x := float(m["defendAnchor"]) - 30
		if float(s["x"]) < min_x:
			s["x"] = min_x

	# ── Jump + platform + ladder physics ──
	if s.get("standingY") == null:
		s["standingY"] = 0.0
	if not s.has("climbing"):
		s["climbing"] = null
	var on_surface := Depth.jy(s) == 0.0 and _f(s, "vy") == 0.0
	var near_ladder: Variant = ladder_at(m, s)
	if s["climbing"] == null and near_ladder != null and on_surface and not Moves.dodging(s):
		var at_top := Depth.sy(s) < 0
		if (m.get("inputInteract", false) and Rooms.door_at(m) == null) or (at_top and m.get("inputDown", false)):
			m["inputInteract"] = false
			s["climbing"] = {ladder = near_ladder, dir = 1 if at_top else -1}
			s["state"] = "walk"
	if s["climbing"] != null:
		var c: Dictionary = s["climbing"]
		var l: Dictionary = c["ladder"]
		var top_rel := float(l["yTop"]) - MGY
		s["x"] = float(l["x"])
		Depth.step_depth(s, 0.0, 4 * (dt / 16.0))
		if m.get("inputUp", false):
			c["dir"] = -1
		if m.get("inputDown", false):
			c["dir"] = 1
		s["standingY"] = Depth.sy(s) + float(c["dir"]) * Levels.CLIMB_SPD * (dt / 16.0)
		s["jumpY"] = 0.0
		s["vy"] = 0.0
		if float(s["standingY"]) <= top_rel:
			s["standingY"] = top_rel
			s["depth"] = 0.0
			s["climbing"] = null
		elif float(s["standingY"]) >= 0:
			s["standingY"] = 0.0
			s["climbing"] = null
	elif m.get("inputJump", false) and on_surface and s["state"] != "knife" and s["state"] != "reload" and not Moves.dodging(s) and Ent.spend_stam(s, Ent.JUMP_COST):
		s["vy"] = JUMP_VEL
		s["state"] = "walk"
	m["inputJump"] = false
	var was_on_platform := Depth.sy(s) < 0 and on_surface
	if s["climbing"] == null and m.get("inputDown", false) and was_on_platform and near_ladder == null:
		s["standingY"] = 0.0
		s["vy"] = 1.2
	if not on_surface or _f(s, "vy") != 0.0:
		s["vy"] = _f(s, "vy") + JUMP_GRAV * (dt / 16.0)
		s["jumpY"] = Depth.jy(s) + float(s["vy"]) * (dt / 16.0)
		if float(s["vy"]) > 0 and Depth.dep(s) <= Depth.LEDGE_REACH:
			var foot_now := Depth.sy(s) + Depth.jy(s)
			var foot_prev := foot_now - float(s["vy"]) * (dt / 16.0)
			for p: Dictionary in m.get("platforms", []):
				var top := float(p["y"]) - MGY
				if float(s["x"]) < float(p["x"]) or float(s["x"]) > float(p["x"]) + float(p["w"]):
					continue
				if foot_prev <= top and foot_now >= top:
					s["standingY"] = top
					s["jumpY"] = 0.0
					s["vy"] = 0.0
					s["depth"] = 0.0
					break
		var foot := Depth.sy(s) + Depth.jy(s)
		if float(s["vy"]) >= 0 and foot >= 0:
			s["standingY"] = 0.0
			s["jumpY"] = 0.0
			s["vy"] = 0.0
	# Walked off a platform edge.
	if s["climbing"] == null and Depth.sy(s) < 0 and Depth.jy(s) == 0.0 and _f(s, "vy") == 0.0:
		var on := false
		for p: Dictionary in m.get("platforms", []):
			if float(s["x"]) >= float(p["x"]) and float(s["x"]) <= float(p["x"]) + float(p["w"]) and float(p["y"]) - MGY == float(s["standingY"]):
				on = true
				break
		if not on:
			s["vy"] = 0.6
	m["cameraX"] = maxf(0.0, minf(W - SortieWorld.MISSION_VIEW, float(s["x"]) - SortieWorld.MISSION_VIEW / 2))

	# Followers: chase the lead in formation; up and down with levels.gd.
	var lead_d := Depth.dep(s)
	var fl: Array = m.get("followers", [])
	for i in fl.size():
		var f: Dictionary = fl[i]
		if float(f["hp"]) <= 0 or f["state"] == "dead":
			continue
		var follow_spd := 2.0 * (dt / 16.0)
		var busy: bool = f["state"] == "reload" or f["state"] == "knife"
		if Levels.follow_level(m, f, s, now, dt, {spd = follow_spd, slot = (i + 1) * 36.0, busy = busy}):
			continue
		if busy:
			continue
		var desired := float(s["x"]) - (i + 1) * 36 * float(s["facing"])
		var dx := desired - float(f["x"])
		var prev := Depth.dep(f)
		var want: float = float(f["_aimDepth"]) if f.get("_aimDepth") != null else Depth.formation_depth(lead_d, i, band)
		want = Depth.road_clamp(m, float(f["x"]), want)
		Depth.step_depth(f, want, follow_spd * Depth.DEPTH_SPD * 1.2)
		Depth.clamp_depth(m, f)
		Depth.hold_fork(m, f, prev)
		var moved_d := absf(Depth.dep(f) - prev) > 0.05
		var nx := float(f["x"]) + signf(dx) * minf(absf(dx), follow_spd)
		if absf(dx) > 4 and not Depth.wrong_road(m, f, nx):
			f["x"] = nx
			f["facing"] = s["facing"]
			if f["state"] == "idle":
				f["state"] = "walk"
		elif moved_d:
			if f["state"] == "idle":
				f["state"] = "walk"
		elif f["state"] == "walk":
			f["state"] = "idle"
		f["x"] = maxf(20.0, minf(W - 20, float(f["x"])))

	# Rescuable civilians: follow the lead once touched.
	var n_follow := 0
	for r: Dictionary in m.get("rescuables", []):
		if r["state"] == "dead" or float(r["hp"]) <= 0:
			continue
		r["hurtTimer"] = maxf(0.0, float(r["hurtTimer"]) - dt)
		if r["state"] == "idle":
			for p: Dictionary in alive_party(m):
				if absf(float(p["x"]) - float(r["x"])) < 32 and Depth.d_gap(p, r) < 26 and not Depth.aloft(p):
					r["state"] = "following"
					_txt(m, r["x"], MGY - 70 + Depth.dep(r), I18n.t("{name} JOINED", {name = r["name"]}), "#88ddff", now, 1100)
					break
		elif r["state"] == "following":
			var follow_spd := 1.8 * (dt / 16.0)
			var k := n_follow
			n_follow += 1
			if Levels.follow_level(m, r, s, now, dt, {spd = follow_spd, slot = 36.0 * (fl.size() + 1) + 30 * k, climbSpd = 1.7}):
				continue
			var desired := float(s["x"]) - 70 * float(s["facing"])
			var dx := desired - float(r["x"])
			var nx := float(r["x"]) + signf(dx) * minf(absf(dx), follow_spd)
			if absf(dx) > 6 and not Depth.wrong_road(m, r, nx):
				r["x"] = nx
				r["facing"] = s["facing"]
			var prev := Depth.dep(r)
			Depth.step_depth(r, Depth.road_clamp(m, float(r["x"]), Depth.formation_depth(lead_d, 2 + (k % 2), band)), follow_spd * Depth.DEPTH_SPD)
			Depth.clamp_depth(m, r)
			Depth.hold_fork(m, r, prev)

	MissionExtras.tick_mission_extras(m, now, dt, alive_party(m))
	CityMission.tick_city(m, now, dt, alive_party(m))
	m["inputInteract"] = false
	Objectives.tick_objectives(m, now)
	if m["state"] != "active":
		return

	# Activation: any party member or rescuable wakes the dead.
	var triggers := alive_targets(m)
	var act_range := float(DDifficulty.BALANCE["missionActivationRange"]) * _f(m, "activationMul", 1.0)
	var sneak := Stealth.on(m)
	for z: Dictionary in m["zombies"]:
		if z["activated"]:
			continue
		var closest := INF
		for p: Dictionary in triggers:
			closest = minf(closest, absf(float(z["x"]) - float(p["x"])))
		if Stealth.seen(m, z, now) if sneak else closest < act_range:
			z["activated"] = true
			m["activatedCount"] = int(m["activatedCount"]) + 1
			_sound(m, {t = "roar" if z["type"] == "brute" else "groan", now = now, zt = z["type"], x = z["x"]})
	if Rng.rand() < 0.012 * (dt / 16.0):
		var near: Array = (m["zombies"] as Array).filter(func(z: Dictionary) -> bool:
			return z["activated"] and z["state"] != "dead" and absf(float(z["x"]) - float(m["soldier"]["x"])) < 650)
		if near.size() > 0:
			var z: Dictionary = near[Rng.pick(near.size())]
			_sound(m, {t = "groan", now = now, zt = z["type"], x = z["x"]})

	_zombies_ai(m, s, now, dt)
	if m["state"] != "active":
		return

	# ── Lead: player-driven shoot / knife ──
	var w: Dictionary = DWeapons.WPN[s["weapon"]]
	if m.get("inputShoot", false) and s["state"] != "reload" and int(s["ammo"]) > 0 and not s.get("knifeReady", false) and not Moves.dodging(s):
		if now - float(s["lastShot"]) >= float(w["rate"]) * Roles.rate_mul(s, now):
			s["state"] = "shoot"
			s["lastShot"] = now
			s["shootAt"] = now
			s["ammo"] = int(s["ammo"]) - 1
			_sound(m, {"t": "shot", "w": s["weapon"], "x": s["x"], "in": indoor_at(m, float(s["x"]))})
			_sound(m, {t = "shell"})
			Moves.kick(m, s["weapon"])
			var bullet_y := fire_gun(m, s, w, eff_range(s, w))
			_fx(m, {type = "shell", x = float(s["x"]) - float(s["facing"]) * 8, y = bullet_y, vx = -float(s["facing"]) * (1.4 + Rng.rand()), at = now, dur = 780.0})
			if int(s["ammo"]) == 0:
				if int(s.get("magsLeft", 0)) > 0:
					s["state"] = "reload"
					s["reloadStart"] = now
					s["ammo"] = int(s["maxAmmo"])
					s["magsLeft"] = int(s["magsLeft"]) - 1
					_sound(m, {t = "reload", w = s["weapon"], dur = eff_rl(s, w)})
					Radio.push_radio(m, "reload", {speaker = s})
				else:
					s["knifeReady"] = true
					Radio.push_radio(m, "lowAmmo", {line = "Dry! Knife out!", urgent = true, speaker = s})
		elif now - float(s["lastShot"]) > float(w["rate"]) * 0.5:
			s["state"] = "walk"
	if s["state"] == "shoot" and now - float(s["shootAt"]) > 200:
		s["state"] = "walk" if m.get("inputLeft", false) or m.get("inputRight", false) else "idle"
	if s["state"] == "reload" and now - float(s["reloadStart"]) >= eff_rl(s, w):
		s["state"] = "idle"
	# Dry, or the gun is slung (Q): the melee weapon takes over.
	if (int(s["ammo"]) <= 0 or s.get("knifeReady", false)) and s["state"] != "reload" and not Moves.dodging(s):
		var lead_y := Depth.sy(s) + Depth.jy(s)
		var mt: Variant = null
		for z: Dictionary in m["zombies"]:
			if z["state"] != "dead" and z["activated"] and absf(float(z["x"]) - float(s["x"])) < 52 and Depth.d_gap(z, s) < Depth.MELEE_DEPTH and absf(Depth.sy(z) - lead_y) < 22:
				mt = z
				break
		if mt != null:
			s["facing"] = 1 if float(mt["x"]) > float(s["x"]) else -1
			s["knifeTimer"] = _f(s, "knifeTimer") + dt
			if float(s["knifeTimer"]) >= float(Ent.melee_stats(s)["rate"]) * 0.92 and not (_f(s, "meleeCd") > 0):
				s["knifeTimer"] = 0.0
				s["state"] = "knife"
				s["shootAt"] = now
				s["meleeCd"] = float(Ent.melee_stats(s)["rate"]) * 0.8
				melee_hit(m, s, mt, now)
				Moves.hitstop(m, 50)
				Moves.add_shake(m, 1.6)
		else:
			s["knifeTimer"] = 0.0
			if s["state"] == "knife" and now - float(s["shootAt"]) > 300:
				s["state"] = "idle"

	# Roll, grenades, reload, swap, melee on demand.
	Moves.tick_moves(m, now, dt)

	for f: Dictionary in m.get("followers", []):
		if float(f["hp"]) <= 0 or f["state"] == "dead":
			continue
		ai_shoot(m, f, now, dt)

	_defend(m, s, now, dt)
	_humans_ai(m, now, dt)
	_hazards(m, s, now)
	_bullets(m, s, now)
	CityMission.clamp_city(m)
	Depth.hold_median(m, m["zombies"])
	Depth.hold_median(m, m.get("humans"))
	_search(m, now)
	_pickups(m, now)
	m["effects"] = (m["effects"] as Array).filter(func(e: Dictionary) -> bool: return now - float(e["at"]) < float(e["dur"]))
	_goal(m, s, now)


static func _zombies_ai(m: Dictionary, s: Dictionary, now: float, dt: float) -> void:
	for z: Dictionary in m["zombies"]:
		if z["state"] == "dead" or not z["activated"]:
			continue
		z["hurtTimer"] = maxf(0.0, float(z["hurtTimer"]) - dt)
		var targets := alive_targets(m)
		if alive_party(m).is_empty():
			m["state"] = "lost"
			m["endedAt"] = now
			return
		if targets.is_empty():
			continue
		var zx := float(z["x"])
		var zsy := Depth.sy(z)
		var cost := func(p: Dictionary) -> float: return absf(float(p["x"]) - zx) + 1.5 * Depth.d_gap(p, z) + absf(Depth.sy(p) - zsy)
		var tgt: Dictionary = targets[0]
		for i in range(1, targets.size()):   # reduce: a tie goes to the later one
			if not (float(cost.call(tgt)) < float(cost.call(targets[i]))):
				tgt = targets[i]
		var dx := float(tgt["x"]) - zx
		var meta: Dictionary = z["z"]
		var tsy := Depth.sy(tgt)
		var step := float(z["spd"]) * (dt / 16.0) * Roles.pace(z, now) * (Wounds.pace(z, now) if m.get("legs", false) else 1.0)

		# Vertical pursuit: walkers and runners climb.
		if not meta.get("ranged", false) and z["type"] != "tank":
			if z.get("climbing") != null:
				var c: Dictionary = z["climbing"]
				var l: Dictionary = c["ladder"]
				var top_rel := float(l["yTop"]) - MGY
				if tsy < zsy - 2:
					c["dir"] = -1
				elif tsy > zsy + 2:
					c["dir"] = 1
				z["x"] = float(l["x"])
				z["depth"] = 0.0
				var cs := 1.6 if z["type"] == "runner" else 1.1
				z["standingY"] = zsy + float(c["dir"]) * cs * (dt / 16.0)
				z["state"] = "walk"
				if float(z["standingY"]) <= top_rel:
					z["standingY"] = top_rel
					z["climbing"] = null
				elif float(z["standingY"]) >= 0:
					z["standingY"] = 0.0
					z["climbing"] = null
				continue
			var want_up := tsy < zsy - 5
			var want_down := tsy > zsy + 5
			if want_up or want_down:
				var best: Variant = null
				var bd := INF
				for l: Dictionary in m.get("ladders", []):
					var tops := float(l["yTop"]) - MGY
					if want_up and absf(tops - tsy) > 6:
						continue
					if want_down and absf(tops - zsy) > 6:
						continue
					var d := absf(float(l["x"]) - zx)
					if best == null or d < bd:
						best = l
						bd = d
				var way: Dictionary = Depth.fork_way(m, z, float(best["x"]), 0.0) if best != null else {}
				if not way.is_empty():
					_walk_to(z, way, step)
					continue
				if best != null:
					var ldx := float(best["x"]) - zx
					z["facing"] = 1 if ldx > 0 else -1
					Depth.step_depth(z, 0.0, step * 0.8)
					if absf(ldx) > 6 or Depth.dep(z) > 6:
						if absf(ldx) > 6:
							z["x"] = zx + step * float(z["facing"])
						z["state"] = "walk"
						continue
					z["climbing"] = {ladder = best, dir = -1 if want_up else 1}
					continue

		# Ranged zombies (spitters) keep their distance and lob acid.
		if meta.get("ranged", false):
			z["facing"] = 1 if dx > 0 else -1
			var adx := absf(dx)
			var ideal_min := float(meta["spitRange"]) * 0.5
			var ideal_max := float(meta["spitRange"]) * 0.95
			if not Depth.aloft(z):
				Depth.step_depth(z, Depth.dep(tgt), step * 0.6)
			if adx > ideal_max:
				z["x"] = zx + step * float(z["facing"])
				z["state"] = "walk"
			elif adx < ideal_min:
				z["x"] = zx - step * 0.6 * float(z["facing"])
				z["state"] = "walk"
			else:
				z["state"] = "attack" if Depth.d_gap(tgt, z) < 22 else "walk"
			Depth.clamp_depth(m, z)
			if z["state"] == "attack":
				z["atkTimer"] = float(z["atkTimer"]) + dt
				var rate: float = float(z["_spitRate"]) if z.get("_spitRate") != null else float(meta["spitRate"])
				if float(z["atkTimer"]) >= rate:
					z["atkTimer"] = 0.0
					var dxr := float(tgt["x"]) - float(z["x"])
					var ddr := Depth.dep(tgt) - Depth.dep(z)
					var dyr := -10.0
					var ln := Vector2(dxr, dyr).length()
					var vx := (dxr / ln) * float(meta["spitSpd"])
					m["bullets"].append({
						id = Rng.uid(),
						x = float(z["x"]) + float(z["facing"]) * 14, y = MGY + Depth.dep(z) - 24, depth = Depth.dep(z), ox = z["x"],
						dx = vx, dy = (dyr / ln) * float(meta["spitSpd"]) + 0.06,
						dd = ddr * absf(vx) / maxf(40.0, absf(dxr)),
						dmg = float(z["_spitDmg"]) if z.get("_spitDmg") != null else float(meta["dmg"]),
						life = ceilf(float(meta["spitRange"]) / float(meta["spitSpd"]) * 1.4),
						spit = true,
					})
					_sound(m, {t = "spit", x = z["x"]})
			continue

		var same_level := absf(tsy - zsy) < 18
		# A pack far off keeps a personal depth offset.
		var off := 0.0
		if absf(dx) > 140:
			if z.get("_dOff") == null:
				z["_dOff"] = Js.rnd((Rng.rand() - 0.5) * 36)
			off = float(z["_dOff"])
		var gap := Depth.d_gap(tgt, z)
		var way: Dictionary = Depth.fork_way(m, z, float(tgt["x"]), Depth.dep(tgt)) if same_level else {}
		if not way.is_empty():
			_walk_to(z, way, step)
			z["atkTimer"] = 0.0
			continue
		if z["state"] == "idle" or z["state"] == "walk":
			z["facing"] = 1 if dx > 0 else -1
			if absf(dx) > 40 or not same_level or gap >= Depth.BITE_DEPTH:
				if absf(dx) > 34 or not same_level:
					z["x"] = zx + step * float(z["facing"])
				if not Depth.aloft(z):
					Depth.step_depth(z, Depth.dep(tgt) + off, step * 0.75)
				if z["state"] == "idle":
					z["state"] = "walk"
			else:
				z["state"] = "attack"
		elif z["state"] == "attack":
			z["atkTimer"] = float(z["atkTimer"]) + dt
			z["facing"] = 1 if dx > 0 else -1
			if absf(dx) > 50 or not same_level or gap > Depth.BITE_DEPTH + 6:
				z["state"] = "walk"
				z["atkTimer"] = 0.0
				continue
			if not Depth.aloft(z):
				Depth.step_depth(z, Depth.dep(tgt), step * 0.5)
			if float(z["atkTimer"]) > _f(meta, "atkRate", 1000.0):
				z["atkTimer"] = 0.0
				# A dodge roll slips under the swing.
				if Moves.dodging(tgt):
					continue
				tgt["hp"] = float(tgt["hp"]) - float(meta["dmg"])
				tgt["hurtTimer"] = 320.0
				_sound(m, {t = "zatk", zt = z["type"], x = z["x"]})
				if float(tgt["hp"]) <= 0:
					tgt["hp"] = 0.0
					tgt["state"] = "dead"
					if tgt["id"] == s["id"]:
						promote_lead_on_death(m, now)
		Depth.clamp_depth(m, z)


static func _defend(m: Dictionary, s: Dictionary, now: float, dt: float) -> void:
	if m["objective"] == "defend":
		var anchor := float(m["defendAnchor"])
		if not m.get("defendStartedAt") and absf(float(s["x"]) - anchor) < 32:
			m["defendStartedAt"] = now
			m["defendNextSpawn"] = now + 800
			_txt(m, s["x"], MGY - 80 + Depth.dep(s), I18n.t("HOLD POSITION!"), "#ff8800", now, 1800)
		if m.get("defendStartedAt"):
			var elapsed := now - float(m["defendStartedAt"])
			var cadence := maxf(700.0, 1800 - elapsed / 30)
			if now >= _f(m, "defendNextSpawn"):
				m["defendNextSpawn"] = now + cadence
				var t := "walker"
				if elapsed > 25000 and Rng.rand() < 0.25:
					t = "tank"
				elif elapsed > 10000 and Rng.rand() < 0.35:
					t = "runner"
				elif elapsed > 15000 and Rng.rand() < 0.18:
					t = "spitter"
				var ex := {state = "walk", activated = true}
				if t == "spitter":
					ex.merge({_spitDmg = m["_spitDmgScaled"], _spitRate = m["_spitRateScaled"]})
				m["zombies"].append(_mk_z(t, anchor + 260 + Rng.rand() * 60, ex))
				m["activatedCount"] = int(m["activatedCount"]) + 1
			# Rooftop boss: a brute up the stairs at ~32 s.
			if int(m.get("_vaccineIndex", -1)) == 2 and elapsed >= 32000 and not m.get("_vaccineBruteSpawned"):
				m["_vaccineBruteSpawned"] = now
				_sound(m, {t = "roar", x = anchor + 360})
				var bz: Dictionary = DZombies.ZTP["brute"]
				m["zombies"].append({id = Rng.uid(), type = "brute", z = bz, x = anchor + 360, depth = Js.rnd(Depth.BAND / 2.0), hp = float(bz["hp"]), maxHp = float(bz["hp"]),
					spd = float(bz["spd"]), state = "walk", facing = -1, walkPhase = Rng.rand() * PI * 2,
					atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0, lane = 0, activated = true})
				m["activatedCount"] = int(m["activatedCount"]) + 1
				_txt(m, anchor, MGY - 120, I18n.t("⚠ BRUTE INBOUND — FOCUS FIRE"), "#ff3322", now, 3600)
				_txt(m, anchor, MGY - 96, I18n.t("HEAVY ON THE STAIRS"), "#ff8844", now + 800, 2400)
			# Hold's done: call in the armored extraction.
			if elapsed >= float(m["defendDuration"]) and m.get("extraction") == null:
				var emb := {}
				emb[m["soldier"]["id"]] = false
				for f: Dictionary in m.get("followers", []):
					emb[f["id"]] = false
				m["extraction"] = {startedAt = now, phase = "incoming", x = -180.0, stopX = anchor - 80,
					depth = Js.rnd(Depth.BAND * 0.55), boardStart = 0.0, boardDur = 2600.0, soldierEmbarked = emb}
				_txt(m, s["x"], MGY - 100 + Depth.dep(s), I18n.t("EXTRACTION INBOUND"), "#88ddff", now, 2400)
				Radio.push_radio(m, "evacIn", {line = "Convoy rolling in!", speaker = m["soldier"]})
	if m.get("extraction") != null and m["objective"] == "defend":
		m["defendNextSpawn"] = INF
		var e: Dictionary = m["extraction"]
		if e["phase"] == "incoming":
			e["x"] = float(e["x"]) + 1.4 * (dt / 16.0)
			if float(e["x"]) >= float(e["stopX"]):
				e["x"] = e["stopX"]
				e["phase"] = "boarding"
				e["boardStart"] = now
				_txt(m, s["x"], MGY - 90 + Depth.dep(s), I18n.t("BOARD UP!"), "#88ee99", now, 1800)
				Radio.push_radio(m, "evacBoard", {line = "Mount up! Move move move!", urgent = true, speaker = m["soldier"]})
		elif e["phase"] == "boarding":
			var members: Array = []
			for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
				if p is Dictionary and float(p["hp"]) > 0 and p["state"] != "dead":
					members.append(p)
			var emb: Dictionary = e["soldierEmbarked"]
			for p: Dictionary in members:
				if emb.get(p["id"], false):
					continue
				var dx := (float(e["x"]) + 30) - float(p["x"])
				var step := 2.4 * (dt / 16.0) * signf(dx)
				Depth.step_depth(p, float(e["depth"]), 2.4 * Depth.DEPTH_SPD * (dt / 16.0))
				if absf(dx) <= 4 and Depth.d_gap(p, e) <= 4:
					emb[p["id"]] = true
				elif absf(dx) > 4:
					p["x"] = float(p["x"]) + step
					p["facing"] = 1 if step > 0 else -1
					if p["state"] == "idle":
						p["state"] = "walk"
				p["standingY"] = 0.0
				p["jumpY"] = 0.0
				p["vy"] = 0.0
				p["climbing"] = null
			var all_in := members.all(func(p: Dictionary) -> bool: return emb.get(p["id"], false))
			if all_in or now - float(e["boardStart"]) > float(e["boardDur"]) + 1000:
				e["phase"] = "leaving"
				Radio.push_radio(m, "evacOut", {line = "Wheels up! Going home!", speaker = m["soldier"]})
		elif e["phase"] == "leaving":
			e["x"] = float(e["x"]) - 1.9 * (dt / 16.0)
			m["cameraX"] = maxf(0.0, minf(SortieWorld.W - SortieWorld.MISSION_VIEW, float(e["x"]) - SortieWorld.MISSION_VIEW / 2))
			if float(e["x"]) < -200:
				m["state"] = "won"
				m["endedAt"] = now


static func _humans_ai(m: Dictionary, now: float, dt: float) -> void:
	# Bandits / refused traders / Compact troopers fight the party.
	for h: Dictionary in m.get("humans", []):
		if h["state"] == "dead" or not h.get("hostile", false) or not h.get("activated", false):
			continue
		var hx := float(h["x"])
		var cost := func(p: Dictionary) -> float: return absf(float(p["x"]) - hx) + 1.5 * Depth.d_gap(p, h) + 4 * absf(Depth.sy(p))
		var tgt: Variant = _min_by(alive_party(m), cost)
		if tgt == null:
			continue
		var dx := float(tgt["x"]) - hx
		var dist := absf(dx)
		h["facing"] = 1 if dx >= 0 else -1
		var wm: Dictionary = DWeapons.WPN[h["weapon"]]
		var ideal := _f(wm, "range", 220.0) * 0.7
		var gap := Depth.d_gap(tgt, h)
		var compact: bool = h.get("compact", false)
		var way: Dictionary = Depth.fork_way(m, h, float(tgt["x"]), Depth.dep(tgt)) if h["state"] != "reload" and not Depth.aloft(tgt) else {}
		if not way.is_empty():
			_walk_to(h, way, 0.9 * (1.15 if compact else 1.0) * (dt / 16.0))
			continue
		if h["state"] != "reload":
			Depth.step_depth(h, Depth.dep(tgt), (1.0 if compact else 0.8) * (dt / 16.0))
			Depth.clamp_depth(m, h)
		if h["state"] == "reload":
			if now - float(h["reloadStart"]) >= float(wm["rl"]):
				h["state"] = "idle"
				h["ammo"] = int(h["maxAmmo"])
		elif dist > ideal + 30 or (dist > 60 and Depth.cover_between(m, hx, float(tgt["x"]), Depth.dep(h))):
			var pressed := now - _f(h, "_hitAt", -1e9) < 3000
			h["x"] = hx + (1.5 if pressed else 0.9) * Roles.pace(h, now) * (1.15 if compact else 1.0) * float(h["facing"]) * (dt / 16.0)
			h["state"] = "walk"
		elif dist < ideal - 60:
			h["x"] = hx - 0.6 * float(h["facing"]) * (dt / 16.0)
			h["state"] = "walk"
		else:
			h["state"] = "walk" if gap > 3 else "idle"
			if int(h["ammo"]) <= 0:
				h["state"] = "reload"
				h["reloadStart"] = now
			elif gap < (9.0 if compact else 11.0) and now - float(h["lastShot"]) > float(wm["rate"]) * (1.25 if compact else 1.6):
				h["lastShot"] = now
				h["state"] = "shoot"
				h["ammo"] = int(h["ammo"]) - 1
				var pel := int(wm.get("pel", 0))
				var base := (float(wm["dmg"]) / pel if pel else float(wm["dmg"])) * (0.7 if compact else 0.55)
				for p in maxi(1, pel):
					var spread := (Rng.rand() - 0.5) * (_f(wm, "spread", 0.04) * 2.2)
					var d := Depth.dep(h) + (Rng.rand() - 0.5) * (6.0 if compact else 10.0)
					m["bullets"].append({id = Rng.uid(), x = float(h["x"]) + float(h["facing"]) * 10, y = MGY + d - 26, depth = d, ox = h["x"],
						dx = float(h["facing"]) * float(wm["spd"]) * cos(spread), dy = 0.0, dd = float(wm["spd"]) * sin(spread) * 0.4,
						dmg = base, life = ceilf(float(wm["range"]) / float(wm["spd"]) * 1.15), hostile = true})
				_sound(m, {"t": "fire", "w": h["weapon"], "x": h["x"], "in": indoor_at(m, float(h["x"]))})
	# Hostiles wake when the party comes within their weapon's reach.
	var sneak := Stealth.on(m)
	var party := alive_party(m)
	for h: Dictionary in m.get("humans", []):
		if h.get("activated", false) or not h.get("hostile", false) or h["state"] == "dead":
			continue
		var reach := maxf(360.0, (float(DWeapons.WPN[h["weapon"]]["range"]) if DWeapons.WPN.has(h["weapon"]) else 220.0) + 80) * (Stealth.PEOPLE if sneak else 1.0)
		for p: Dictionary in party:
			if absf(float(p["x"]) - float(h["x"])) < reach:
				alert_humans(m, h)
				break
	# Friendly survivors shoot at the dead that come near.
	for h: Dictionary in m.get("humans", []):
		if h["state"] == "dead" or h.get("hostile", false):
			continue
		var hx := float(h["x"])
		if not h.get("activated", false):
			var near_z := false
			for z: Dictionary in m["zombies"]:
				if z["state"] != "dead" and z["activated"] and absf(float(z["x"]) - hx) < 240:
					near_z = true
					break
			if near_z:
				h["activated"] = true
				m["activatedCount"] = int(m["activatedCount"]) + 1
			else:
				continue
		var wm: Dictionary = DWeapons.WPN[h["weapon"]]
		var rng_ := _f(wm, "range", 220.0)
		var cands: Array = (m["zombies"] as Array).filter(func(z: Dictionary) -> bool:
			return z["state"] != "dead" and z["activated"] and not Depth.aloft(z) and absf(float(z["x"]) - hx) <= rng_)
		var tgt: Variant = _min_by(cands, func(z: Dictionary) -> float: return absf(float(z["x"]) - hx) + 1.5 * Depth.d_gap(z, h))
		if tgt == null:
			if h["state"] == "shoot" and now - float(h["lastShot"]) > 200:
				h["state"] = "idle"
			continue
		h["facing"] = 1 if float(tgt["x"]) > hx else -1
		if h["state"] == "reload":
			if now - float(h["reloadStart"]) >= float(wm["rl"]):
				h["state"] = "idle"
				h["ammo"] = int(h["maxAmmo"])
			continue
		Depth.step_depth(h, Depth.dep(tgt), 0.8 * (dt / 16.0))
		Depth.clamp_depth(m, h)
		if int(h["ammo"]) <= 0:
			h["state"] = "reload"
			h["reloadStart"] = now
			continue
		if Depth.d_gap(tgt, h) < 11 and now - float(h["lastShot"]) > float(wm["rate"]) * 1.6:
			h["lastShot"] = now
			h["state"] = "shoot"
			h["ammo"] = int(h["ammo"]) - 1
			var pel := int(wm.get("pel", 0))
			var base := (float(wm["dmg"]) / pel if pel else float(wm["dmg"])) * 0.55
			for p in maxi(1, pel):
				var spread := (Rng.rand() - 0.5) * (_f(wm, "spread", 0.04) * 2.2)
				m["bullets"].append({id = Rng.uid(), x = hx + float(h["facing"]) * 10, y = MGY + Depth.dep(h) - 26, depth = Depth.dep(h), ox = h["x"],
					dx = float(h["facing"]) * float(wm["spd"]) * cos(spread), dy = 0.0, dd = float(wm["spd"]) * sin(spread) * 0.4,
					dmg = base, life = ceilf(float(wm["range"]) / float(wm["spd"]) * 1.15), friendlyHuman = true})
			_sound(m, {"t": "fire", "w": h["weapon"], "x": h["x"], "in": indoor_at(m, hx)})


static func _hazards(m: Dictionary, s: Dictionary, now: float) -> void:
	for h: Dictionary in m.get("hazards", []):
		if h["type"] == "mine" and not h["triggered"]:
			for p: Dictionary in alive_party(m):
				if absf(float(p["x"]) - float(h["x"])) < 18 and Depth.d_gap(p, h) < 14 and not Depth.aloft(p):
					detonate_mine(m, h, now)
					break
		elif h["type"] == "acid":
			if now - _f(h, "_lastTick") > 500:
				h["_lastTick"] = now
				for p: Dictionary in alive_party(m):
					if not in_acid(h, p) or Moves.dodging(p):
						continue
					_txt(m, p["x"], MGY - 60 + Depth.dep(p), "-%d" % int(h["dmg"]), "#88cc44", now, 600)
					_hurt_party(m, p, float(h["dmg"]), 200, now)


static func _bullets(m: Dictionary, s: Dictionary, now: float) -> void:
	var bts: float = _f(m, "_ts", 1.0) if m.get("_ts") != null else 1.0
	var band := Depth.band_of(m)
	var W := SortieWorld.W
	var keep: Array = []
	for b: Dictionary in m["bullets"]:
		if _bullet(m, s, b, now, bts, band, W):
			keep.append(b)
	m["bullets"] = keep


## One bullet's step; false when it is spent.
static func _bullet(m: Dictionary, s: Dictionary, b: Dictionary, now: float, bts: float, band: float, W: float) -> bool:
	SortieReport.track_shot(m, b)
	if b.get("depth") == null:
		b["depth"] = 0.0
	var dd := _f(b, "dd") * bts
	b["x"] = float(b["x"]) + float(b["dx"]) * bts
	b["y"] = float(b["y"]) + float(b["dy"]) * bts + dd
	b["depth"] = float(b["depth"]) + dd
	b["life"] = float(b["life"]) - bts
	var bx := float(b["x"])
	var bd := float(b["depth"])
	if float(b["life"]) <= 0 or bx < 0 or bx > W or bd < -6 or bd > band + 6:
		return false
	if CityMission.barricade_stops(m, b):
		if now - _f(m, "_ricAt", -1e9) > 90:
			m["_ricAt"] = now
			_sound(m, {t = "clink", m = "wood", x = bx})
		_fx(m, {type = "hit", x = bx, y = b["y"], at = now, dur = 160.0})
		return false
	if Depth.cover_stops(m, b) != null:
		_fx(m, {type = "hit", x = bx, y = b["y"], at = now, dur = 160.0})
		if now - _f(m, "_ricAt", -1e9) > 90:
			m["_ricAt"] = now
			_sound(m, {t = "clink", m = "metal", x = bx})
		return false
	if b.get("spit", false):
		for p: Dictionary in alive_targets(m):
			if not Moves.dodging(p) and absf(float(p["x"]) - bx) < 18 and absf(Depth.dep(p) - bd) < Depth.HIT_TOL and float(b["y"]) > MGY + bd - 38 + Depth.sy(p):
				_txt(m, p["x"], MGY - 60 + Depth.dep(p), "-%d" % int(b["dmg"]), "#88cc44", now, 700)
				_fx(m, {type = "hit", x = bx, y = b["y"], at = now, dur = 220.0})
				_sound(m, {t = "acid", x = bx})
				_hurt_party(m, p, float(b["dmg"]), 240, now)
				return false
		if float(b["y"]) >= MGY + bd - 2:
			_fx(m, {type = "hit", x = bx, y = MGY + bd - 2, at = now, dur = 260.0})
			return false
		return true
	if b.get("hostile", false):
		for p: Dictionary in alive_targets(m):
			if not Moves.dodging(p) and absf(float(p["x"]) - bx) < 18 and absf(Depth.dep(p) - bd) < Depth.HOSTILE_TOL and absf(Depth.sy(p)) < 22:
				_txt(m, p["x"], MGY - 60 + Depth.dep(p), "-%d" % int(Js.rnd(float(b["dmg"]))), "#ff6644", now, 700)
				_fx(m, {type = "hit", x = bx, y = b["y"], at = now, dur = 200.0})
				_sound(m, {t = "hit", now = now, dmg = b["dmg"], x = bx})
				_hurt_party(m, p, float(b["dmg"]), 220, now)
				return false
		return true
	# Shootable mines.
	if _f(b, "shooterY") == 0.0:
		for h: Dictionary in m.get("hazards", []):
			if h["type"] == "mine" and not h["triggered"] and absf(float(h["x"]) - bx) < 14 and absf(Depth.dep(h) - bd) < 12:
				detonate_mine(m, h, now)
				return false
	# Friendly bullets hit hostile humans before zombies.
	for hh: Dictionary in m.get("humans", []):
		if hh["state"] != "dead" and hh.get("hostile", false) and absf(float(hh["x"]) - bx) < 16 and absf(Depth.dep(hh) - bd) < Depth.HIT_TOL:
			b["dmg"] = float(b["dmg"]) * Roles.on_hit(b.get("src"), hh, now)
			hh["hp"] = float(hh["hp"]) - float(b["dmg"])
			hh["hurtTimer"] = 210.0
			SortieReport.track_hit(m, b)
			alert_humans(m, hh)
			hh["_hitAt"] = now
			_sound(m, {t = "hit", now = now, dmg = b["dmg"], x = bx})
			_sound(m, {t = "hhurt", x = bx} if float(hh["hp"]) > 0 else {t = "hdie", deep = Sortie.voice_of(hh), x = hh["x"]})
			_fx(m, {type = "blood", x = bx, y = b["y"], drops = _drops(5, 3, 2, 0.5, 1.4, 2.4), at = now, dur = 580.0})
			_fx(m, {type = "hit", x = bx, y = b["y"], at = now, dur = 200.0})
			_txt(m, hh["x"], MGY - 60 + Depth.dep(hh), "-%d" % int(Js.rnd(float(b["dmg"]))), "#bc1010", now, 680)
			if float(hh["hp"]) <= 0:
				hh["hp"] = 0.0
				hh["state"] = "dead"
				hh["deadAt"] = now
				m["killedCount"] = int(m["killedCount"]) + 1
				if b.get("src") is Dictionary:
					b["src"]["_kills"] = int(b["src"].get("_kills", 0)) + 1
				if hh.get("colonel", false):
					_txt(m, hh["x"], MGY - 110 + Depth.dep(hh), I18n.t("★ COL. VOSS DOWN"), "#ffd54a", now, 2600)
					Radio.push_radio(m, "kill", {line = "The colonel is down! Their line is breaking!", speaker = m["soldier"], cooldown = 0.0})
				_kill_chatter(m, m["soldier"])
			return false
	if MissionExtras.bullet_hits_side(m, b, now):
		SortieReport.track_hit(m, b)
		return false
	# Zombies on the shooter's level, lined up in depth.
	var hit: Variant = null
	var shooter_y := _f(b, "shooterY")
	for z: Dictionary in m["zombies"]:
		if z["state"] == "dead" or absf(float(z["x"]) - bx) >= 20:
			continue
		var tol := Depth.HIT_TOL + (6.0 if z["type"] == "brute" else 3.0 if z["type"] == "tank" else 0.0)
		if absf(Depth.dep(z) - bd) >= tol:
			continue
		if absf(Depth.sy(z) - shooter_y) < 22:
			hit = z
			break
	if hit == null:
		return true
	var dmg := float(b["dmg"]) * (_f(b, "tankMul", 1.0) if hit["type"] == "tank" else 1.0) * Roles.on_hit(b.get("src"), hit, now)
	if not hit["activated"]:
		for z: Dictionary in m["zombies"]:
			if not z["activated"] and z["state"] != "dead" and absf(float(z["x"]) - float(hit["x"])) < 260 and absf(Depth.sy(z) - Depth.sy(hit)) < 22:
				z["activated"] = true
				m["activatedCount"] = int(m["activatedCount"]) + 1
	hit["hp"] = float(hit["hp"]) - dmg
	hit["hurtTimer"] = 210.0
	_sound(m, {t = "hit", now = now, zt = hit["type"], dmg = dmg, live = float(hit["hp"]) > 0, x = bx})
	SortieReport.track_hit(m, b)
	_fx(m, {type = "blood", x = bx, y = b["y"], drops = _drops(6, 3.5, 2.5, 0.5, 1.5, 3), at = now, dur = 600.0})
	_fx(m, {type = "hit", x = bx, y = b["y"], at = now, dur = 200.0})
	_txt(m, hit["x"], MGY - 60 + Depth.dep(hit) + Depth.sy(hit), "-%d" % int(Js.rnd(dmg)), "#bc1010", now, 680)
	if float(hit["hp"]) > 0 and m.get("legs", false):
		Wounds.on_hit(hit, dmg, now)
	if float(hit["hp"]) <= 0:
		hit["hp"] = 0.0
		hit["state"] = "dead"
		hit["deadAt"] = now
		Wounds.fell(hit, DWeapons.wbase(b["src"]["weapon"]) if b.get("src") is Dictionary else "", 1 if float(b["dx"]) > 0.0 else -1)
		if b.get("src") is Dictionary:
			b["src"]["_kills"] = int(b["src"].get("_kills", 0)) + 1
		_sound(m, {t = "zdie", zt = hit["type"], x = hit["x"]})
		if hit["type"] == "brute":
			_txt(m, hit["x"], MGY - 110 + Depth.dep(hit), I18n.t("☠ BRUTE DOWN"), "#ffcc44", now, 2400)
			Radio.push_radio(m, "kill", {line = "Big one is down!", speaker = m["soldier"], cooldown = 0.0})
		m["killedCount"] = int(m["killedCount"]) + 1
		_kill_chatter(m, m["soldier"])
	return false


static func _search(m: Dictionary, now: float) -> void:
	for o: Dictionary in m["obstacles"]:
		if not o.get("searchable", false) or o.get("searched", false):
			continue
		var member: Variant = null
		for p: Dictionary in alive_party(m):
			if absf(float(p["x"]) - float(o["x"])) < 30 and Depth.d_gap(p, o) < Depth.SEARCH_DEPTH and absf(Depth.sy(p)) < 18:
				member = p
				break
		if member == null:
			o["_searchAt"] = 0.0
			continue
		if not o.get("_searchAt"):
			o["_searchAt"] = now
		if now - float(o["_searchAt"]) >= 700:
			o["searched"] = true
			CityMission.on_container_searched(m, o, now)
			o["_searchAt"] = 0.0
			var pool: Array = LOOT_TABLE.get(o["type"], ["materials"])
			var type: String = pool[Rng.pick(pool.size())]
			var value := DRewards.box_value(type, int(m.get("wave", 1)), _f(m, "valueMul", 1.0) * (DRewards.LOCKED_MUL if o.get("rich", false) else 1.0))
			m["collected"][type] = int(m["collected"].get(type, 0)) + value
			_txt(m, o["x"], MGY - 70 + Depth.dep(o), I18n.t("+{n} {res}", {n = value, res = I18n.t(type)}),
				"#88ddff" if type == "ammo" or type == "sniperAmmo" or type == "turretAmmo" else "#72bc40", now, 1200)
			_sound(m, {t = "pickup"})
			Moves.nade_find(m, o, now)


static func _pickups(m: Dictionary, now: float) -> void:
	for p: Dictionary in m["pickups"]:
		if p["collected"]:
			continue
		var grabber: Variant = null
		for mem: Dictionary in alive_party(m):
			if absf(float(p["x"]) - float(mem["x"])) >= 28 or Depth.d_gap(p, mem) >= Depth.GRAB_DEPTH:
				continue
			if absf(Depth.sy(p) - Depth.sy(mem)) < 12:
				grabber = mem
				break
		if grabber == null:
			continue
		var px := float(p["x"])
		var c: Dictionary = m["collected"]
		if p["type"] == "grenade":
			if Moves.give_nade(m, px, now, Depth.dep(p)):
				p["collected"] = true
			continue
		p["collected"] = true
		match p["type"]:
			"civilian":
				c["civilian"] = true
				_txt(m, px, MGY - 70 + Depth.dep(p), I18n.t("CIVILIAN!"), "#88ddff", now, 1000)
			"lostSoldier":
				c["lostSoldier"] = true
				_txt(m, px, MGY - 70 + Depth.dep(p), I18n.t("LOST SOLDIER!"), "#ffd54a", now, 1200)
			"quest":
				if not (c.get("quests") is Array):
					c["quests"] = []
				c["quests"].append(p["questId"])
				_sound(m, {t = "pickup", x = px})
				_txt(m, px, MGY - 96 + Depth.dep(p) + Depth.sy(p), I18n.t("📋 {item} — BRING IT HOME", {item = I18n.t(p["label"]).to_upper()}), "#ffd54a", now, 2400)
				Radio.push_radio(m, "kill", {line = "Got the {item}. Back to the van!", params = {item = I18n.t(p["label"]).to_lower()}, speaker = grabber, cooldown = 0.0})
			"gear":
				if not (c.get("gear") is Array):
					c["gear"] = []
				c["gear"].append(p["item"])
				_sound(m, {t = "pickup", x = px})
				_txt(m, px, MGY - 80 + Depth.dep(p) + Depth.sy(p), "%s %s!" % [Sortie.gear_icon(p["item"]), I18n.t(Sortie.gear_name(p["item"])).to_upper()], "#ffd54a", now, 1800)
			"vaccine":
				m["_vaccineCollected"] = true
				m["_vaccineCarrierId"] = grabber["id"]
				m["_vaccineDropped"] = false
				_txt(m, px, MGY - 70 + Depth.dep(p), I18n.t("💉 VACCINE SECURED"), "#88ff88", now, 1800)
			_:
				var worth := roundi(int(p["value"]) * Heat.mul(m))
				c[p["type"]] = int(c.get(p["type"], 0)) + worth
				_txt(m, px, MGY - 70 + Depth.dep(p), I18n.t("+{n} {res}", {n = worth, res = I18n.t(p["type"])}), "#72bc40", now, 900)


## How many of the woken must fall before the exit opens: a share of them,
## never more than were killed or can still be. Traders who leave after a
## deal, and enemies felled by others, were counted when they woke up.
static func goal_need(m: Dictionary) -> int:
	var need := ceili(float(m.get("activatedCount", 0)) * float(DDifficulty.BALANCE["missionGoalKillRatio"]))
	var can := int(m.get("killedCount", 0))
	for e: Dictionary in (m["zombies"] as Array) + (m.get("humans", []) as Array):
		if e["state"] != "dead" and e.get("activated", false) and (e.has("type") or e.get("hostile", false)):
			can += 1
	return mini(need, can)


## Reach missions: the exit opens once enough of the woken dead are down
## (and the Brute, on HIGH).
static func _goal(m: Dictionary, s: Dictionary, now: float) -> void:
	var W := SortieWorld.W
	if m["objective"] != "reach" or float(s["x"]) < W - 50:
		return
	var need := goal_need(m)
	var boss_alive := false
	for z: Dictionary in m["zombies"]:
		if z["type"] == "brute" and z["state"] != "dead":
			boss_alive = true
			break
	if int(m["killedCount"]) >= need and not boss_alive:
		var n := 0
		for r: Dictionary in m.get("rescuables", []):
			if r["state"] == "following" and float(r["hp"]) > 0 and float(r["x"]) > W - 250:
				n += 1
		m["collected"]["rescuedCivs"] = n
		m["state"] = "won"
		m["endedAt"] = now
	else:
		s["x"] = W - 50
		if not m.get("_lastGoalHint") or now - float(m["_lastGoalHint"]) > 1500:
			m["_lastGoalHint"] = now
			var left := need - int(m["killedCount"])
			var v := (I18n.t("{n} HOSTILE LEFT", {n = left}) if left == 1 else I18n.t("{n} HOSTILES LEFT", {n = left})) if left > 0 else I18n.t("BRUTE BLOCKS THE EXIT")
			_txt(m, s["x"], MGY - 70 + Depth.dep(s), v, "#cc3333", now, 1400)


## The survivor trade dialog's answer (resolveTrade of DeadPerimeter.jsx):
## ACCEPT swaps resources and the camp moves on; REFUSE turns it hostile.
static func resolve_trade(m: Dictionary, gs: Dictionary, action: String) -> void:
	var dl: Variant = m.get("dialog")
	if not (dl is Dictionary) or not (m.get("encounter") is Dictionary):
		return
	var ids: Array = m["encounter"].get("humanIds", [])
	if action == "accept":
		var offer: Dictionary = dl["offer"]
		var res: Dictionary = gs["resources"]
		for k: String in offer["give"]:
			if float(res.get(k, 0)) < float(offer["give"][k]):
				dl["_error"] = "Not enough supplies at Fort Omega."
				return
		for k: String in offer["give"]:
			res[k] = int(res.get(k, 0)) - int(offer["give"][k])
		for k: String in offer["get"]:
			m["collected"][k] = int(m["collected"].get(k, 0)) + int(offer["get"][k])
		m["humans"] = (m.get("humans", []) as Array).filter(func(h: Dictionary) -> bool: return not ids.has(h["id"]))
		m["encounter"]["resolved"] = true
		m["dialog"] = null
	elif action == "refuse":
		for h: Dictionary in m.get("humans", []):
			if ids.has(h["id"]):
				h["hostile"] = true
				h["bandit"] = true
				h["activated"] = true
		m["encounter"]["resolved"] = true
		m["dialog"] = null
