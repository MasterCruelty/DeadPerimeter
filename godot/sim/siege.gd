class_name Siege
## The siege simulation (port of src/update/siege.js, the wave start and
## the siege controls of DeadPerimeter.jsx, and src/update/zoom.js).
##
## It runs on its own clock, gs.simNow, in fixed steps of STEP ms
## (step()), separate from rendering: the React loop moved bullets once
## per frame at 60 fps, so a 1000/60 ms step keeps every number the
## same, and 2x speed is two steps per tick as in React. Sounds are
## queued on gs.soundQ as the React event dicts (the screen hands them to
## Audio.play); radio lines go through Radio.push_radio.

const STEP := 1000.0 / 60.0
## Siege clock at the first wave (React: ms since the page loaded).
const CLOCK0 := 10000.0


# ── Helpers ────────────────────────────────────────────────────────

static func _res(gs: Dictionary) -> Dictionary:
	return gs["resources"]


## Visibility conditions (fog / night) shrink every friendly range.
static func mod_range(gs: Dictionary) -> float:
	var m: Variant = gs.get("waveMod")
	if m is String and DWaveMods.WAVE_MODS.has(m):
		return float((DWaveMods.WAVE_MODS[m] as Dictionary).get("rangeMul", 1.0))
	return 1.0


static func research_mul(gs: Dictionary, key: String) -> float:
	var m := 1.0
	var r: Variant = gs.get("research")
	if not (r is Dictionary):
		return m
	for id: Variant in (r as Dictionary).get("completed", []):
		var node := DDifficulty.research(str(id))
		var fx: Dictionary = node.get("effects", {})
		if fx.has(key):
			m *= float(fx[key])
	return m


static func eff_rl(gs: Dictionary, sol: Dictionary, w: Dictionary) -> float:
	return float(w["rl"]) * research_mul(gs, "reloadMul") * DDifficulty.get_soldier_perk_effect(sol, "reloadMul", 1.0) * Roles.reload_mul(sol) * Bonds.reload_mul(sol)


static func eff_range(gs: Dictionary, sol: Dictionary, weapon_key: String, w: Dictionary) -> float:
	var bonus := 0.0
	if DWeapons.wbase(weapon_key) == "sniper" and gs.get("research") is Dictionary:
		for id: Variant in (gs["research"] as Dictionary).get("completed", []):
			var fx: Dictionary = DDifficulty.research(str(id)).get("effects", {})
			if fx.has("sniperRangeBonus"):
				bonus += float(fx["sniperRangeBonus"])
	bonus += DDifficulty.get_soldier_perk_effect(sol, "rangeBonus", 0.0) + Roles.range_bonus(sol)
	return (float(w["range"]) + bonus) * mod_range(gs)


static func _sound(gs: Dictionary, e: Dictionary) -> void:
	gs["soundQ"].append(e)


static func _fx(gs: Dictionary, e: Dictionary) -> void:
	gs["effects"].append(e)


static func _txt(gs: Dictionary, x: float, y: float, v: String, col: String, now: float, dur: float) -> void:
	_fx(gs, {type = "txt", x = x, y = y, v = v, col = col, at = now, dur = dur})


static func _alive(s: Dictionary) -> bool:
	return s["state"] != "dead" and not s.get("onExpedition", false)


static func _soldier(gs: Dictionary, id: Variant) -> Dictionary:
	if id == null:
		return {}
	for s: Dictionary in gs["soldiers"]:
		if s["id"] == id:
			return s
	return {}


static func _barricade(gs: Dictionary, id: Variant) -> Dictionary:
	for b: Dictionary in gs["barricades"]:
		if b["id"] == id:
			return b
	return {}


static func hurt_barricade(gs: Dictionary, b: Dictionary, dmg: float) -> void:
	b["hp"] = float(b["hp"]) - dmg
	_sound(gs, {t = "bhit", m = "wood", x = b["x"]})
	_txt(gs, float(b["x"]), World.lane_y(0) - 50.0, "-%d" % roundi(dmg), "#c8a020", gs["simNow"], 700.0)
	if float(b["hp"]) <= 0:
		_remove_barricade(gs, b["id"])


## What the wave's medals count (data/d_medals.gd).
static func tally(gs: Dictionary, k: String, n: int = 1) -> void:
	if not (gs.get("tally") is Dictionary):
		gs["tally"] = {}
	gs["tally"][k] = int(gs["tally"].get(k, 0)) + n


static func _remove_barricade(gs: Dictionary, id: Variant) -> void:
	gs["barricades"] = (gs["barricades"] as Array).filter(func(b: Dictionary) -> bool: return b["id"] != id)


## "I'm hit" once per low-HP descent; resets above 60%.
static func hurt_callout(gs: Dictionary, sol: Dictionary) -> void:
	if sol.is_empty() or sol["state"] == "dead" or sol.get("civilian", false) or float(sol["hp"]) <= 0:
		return
	var pct := float(sol["hp"]) / float(sol.get("maxHp", 100))
	if pct < 0.35 and not sol.get("_hurtCallout", false):
		sol["_hurtCallout"] = true
		Radio.push_radio(gs, "hurt", {urgent = true, speaker = sol})
	elif pct > 0.60:
		sol["_hurtCallout"] = false


static func _kill_chatter(gs: Dictionary, sol: Dictionary) -> void:
	if sol.is_empty() or sol.get("civilian", false):
		return
	if Rng.rand() < 0.08:
		Radio.push_radio(gs, "kill", {speaker = sol})


static func is_behind_barricade(gs: Dictionary, soldier: Dictionary, attacker_x: float) -> bool:
	for b: Dictionary in gs["barricades"]:
		if float(b["hp"]) > 0 and float(b["x"]) > float(soldier["x"]) and float(b["x"]) < attacker_x:
			return true
	return false


## The fort on the radio: Jun once a wave when the wall is failing,
## Reyes when someone on the wall goes down.
static func fort_radio(gs: Dictionary) -> void:
	if not gs.get("_wallWarned", false) and float(gs["waveTime"]) > 4000 and float(gs["baseHp"]) > 0 \
			and float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"])) < 0.3:
		gs["_wallWarned"] = true
		Radio.push_radio(gs, "baseHit", {line = "The wall is coming apart! I can patch it after, just keep them off it!", from = "jun", urgent = true, cooldown = 0.0})
	if not (gs.get("_deadSeen") is Dictionary):
		var seen := {}
		for s: Dictionary in gs["soldiers"]:
			if s["state"] == "dead":
				seen[s["id"]] = true
		gs["_deadSeen"] = seen
	var seen2: Dictionary = gs["_deadSeen"]
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead" and not seen2.has(s["id"]):
			seen2[s["id"]] = true
			Radio.push_radio(gs, "hurt", {line = "{name} is down. I can't reach them out there.", params = {name = s["name"]}, from = "reyes", cooldown = 0.0})
			break


# ── Clock ──────────────────────────────────────────────────────────

## One fixed step of the siege clock. Returns false once the siege phase
## is over (wave cleared and back to management, game over, finale).
static func step(gs: Dictionary, dt: float = STEP) -> bool:
	if gs.get("phase") != "siege":
		return false
	gs["simNow"] = float(gs.get("simNow", CLOCK0)) + dt
	update(gs, gs["simNow"], dt)
	return gs["phase"] == "siege"


static func update(gs: Dictionary, now: float, dt: float) -> void:
	if gs["phase"] != "siege":
		return
	if not gs.get("waveTime") or not (gs.get("waveStats") is Dictionary):
		gs["waveStats"] = Report.start_wave_stats(gs)
	if not gs.get("drillHold", false):
		gs["waveTime"] = float(gs["waveTime"]) + dt
	gs["shakeTimer"] = maxf(0.0, float(gs["shakeTimer"]) - dt)
	fort_radio(gs)
	_spawn(gs, now)
	SquadOrders.tick(gs)
	SiegeEvents.tick(gs, now, dt)
	# Ambient groan (zombies only)
	var living := (gs["zombies"] as Array).filter(func(z: Dictionary) -> bool: return z["state"] != "dead")
	if living.size() > 0 and Rng.rand() < 0.004:
		var rz: Dictionary = living[Rng.pick(living.size())]
		_sound(gs, {t = "groan", now = now, zt = rz["type"], x = rz["x"]})
	Traps.tick(gs, now, dt)
	Threats.wall(gs, now, dt)
	for z: Dictionary in gs["zombies"]:
		_zombie(gs, z, now, dt)
	for h: Dictionary in gs["humans"]:
		_human(gs, h, now, dt)
	for t: Dictionary in gs["turrets"]:
		_turret(gs, t, now)
	for s: Dictionary in gs["soldiers"]:
		_soldier_tick(gs, s, now, dt)
	_bullets(gs, now)
	_cap_bodies(gs)
	gs["effects"] = (gs["effects"] as Array).filter(func(e: Dictionary) -> bool: return now - float(e["at"]) < float(e["dur"]))
	_wave_clear(gs, now)
	if gs["phase"] == "siege":
		var all_dead := true
		for s: Dictionary in gs["soldiers"]:
			if not s.get("onExpedition", false) and s["state"] != "dead":
				all_dead = false
				break
		if float(gs["baseHp"]) <= 0 or all_dead:
			gs["phase"] = "gameover"


static func _spawn(gs: Dictionary, now: float) -> void:
	var q: Array = gs["spawnQueue"]
	if q.is_empty() or float(q[0]["at"]) > float(gs["waveTime"]):
		return
	var room := DThreats.MOST - (gs["zombies"] as Array).filter(func(z: Dictionary) -> bool: return z["state"] != "dead").size()
	while q.size() and float(q[0]["at"]) <= float(gs["waveTime"]) and room > 0:
		room -= 1
		var spawn: Dictionary = q.pop_front()
		if gs.get("isHumanWave", false):
			var h := Ent.mk_human(spawn["type"])
			if gs.get("compactRaid", false):
				h["compact"] = true
				h["hp"] = float(roundi(float(h["hp"]) * 1.5))
				h["maxHp"] = h["hp"]
			_toughen(gs, h)
			gs["humans"].append(h)
		else:
			var z := Ent.mk_zombie(spawn["type"], {boss = true, wave = gs["wave"]} if spawn.get("boss", false) else {})
			if z["type"] == "spitter":
				var above := maxi(0, int(gs["wave"]) - 5)
				z["_spitDmg"] = maxi(3, roundi(float(DZombies.ZTP["spitter"]["dmg"]) * (0.7 + above * 0.10)))
				z["_spitRate"] = maxf(1500.0, 2800.0 - above * 130.0)
			if spawn.has("lane") and not z.get("boss", false):
				z["lane"] = int(spawn["lane"])
			_toughen(gs, z)
			gs["zombies"].append(z)
			if z.get("boss", false):
				gs["boss"] = z
				Bosses.setup(gs, z)
				gs["shakeTimer"] = 500.0
				_sound(gs, {t = "roar", boss = true, x = z["x"]})
				Radio.push_radio(gs, "baseHit", {line = "{boss} incoming, middle lane! Focus fire!", params = {boss = I18n.t(z["bossName"])}, urgent = true, cooldown = 0.0, from = "hale"})
				_txt(gs, float(z["x"]) - 200, World.lane_y(1) - 110.0, "☠ %s ☠" % I18n.t(z["bossName"]), "#ff5533", now, 2600.0)
			elif z["type"] == "brute":
				_sound(gs, {t = "roar", x = z["x"]})
		gs["zombiesSpawned"] = int(gs["zombiesSpawned"]) + 1


## The run's difficulty on an enemy's health.
static func _toughen(gs: Dictionary, e: Dictionary) -> void:
	var k := DDifficulty.level_mul(gs, "foeHp") * DThreats.hp(int(gs["wave"]))
	if k != 1.0:
		e["hp"] = float(roundi(float(e["hp"]) * k))
		e["maxHp"] = e["hp"]


## How far an enemy at `from_x` can shoot at one of ours at `x`: smoke
## around the squad hides it from anyone who is not on top of it.
static func _sight(gs: Dictionary, from_x: float, x: float, rng: float) -> float:
	var sm: Variant = gs.get("smoke")
	if sm is Dictionary and float(gs["simNow"]) < float(sm["until"]) and absf(x - float(sm["x"])) <= float(DDifficulty.BALANCE["smokeRadius"]) and absf(from_x - x) > float(DDifficulty.BALANCE["smokeSight"]):
		return 0.0
	return rng


## Pops a smoke canister over the squad: gunmen and spitters lose sight
## of whoever stands in it until they are close.
static func throw_smoke(gs: Dictionary) -> bool:
	var r := _res(gs)
	var now := float(gs.get("simNow", 0.0))
	if gs["phase"] != "siege" or int(r.get("smoke", 0)) <= 0 or smoke_left(gs) > 0.0:
		return false
	var men := ground_soldiers(gs)
	if men.is_empty():
		return false
	var x := 0.0
	for s: Dictionary in men:
		x += float(s["x"])
	x = x / men.size() + 30.0
	r["smoke"] = int(r["smoke"]) - 1
	gs["smoke"] = {x = x, at = now, until = now + float(DDifficulty.BALANCE["smokeMs"])}
	_sound(gs, {t = "pin", x = x})
	_sound(gs, {t = "acid", x = x})
	return true


## Milliseconds of smoke left over the squad.
static func smoke_left(gs: Dictionary) -> float:
	var sm: Variant = gs.get("smoke")
	return maxf(0.0, float(sm["until"]) - float(gs["simNow"])) if sm is Dictionary else 0.0


# ── Zombies ────────────────────────────────────────────────────────

static func _zombie(gs: Dictionary, z: Dictionary, now: float, dt: float) -> void:
	if z["state"] == "dead":
		return
	z["hurtTimer"] = maxf(0.0, float(z["hurtTimer"]) - dt)
	if Bosses.tick(gs, z, now, dt):
		return
	if Roles.slowed(z, now):
		dt *= DRoles.SLOW
	if Threats.tick(gs, z, now, dt) or Threats.walk_in(gs, z, now):
		return
	var step := dt * Traps.slow(z) * Wounds.pace(z, now)
	var zt := Ent.zt(z)
	if zt.get("ranged", false):
		_spitter(gs, z, now, dt)
		return
	var dmg := float(zt["dmg"])
	if z["state"] == "walk":
		z["x"] = float(z["x"]) + float(z["spd"]) * float(z["facing"]) * (step / 16.0)
		var ns := {}
		for s: Dictionary in gs["soldiers"]:
			if _alive(s) and s["lane"] == z["lane"] and absf(float(s["x"]) - float(z["x"])) < 42:
				ns = s
				break
		if not ns.is_empty():
			z["state"] = "attack"
			z["targetSolId"] = ns["id"]
			z["targetBarId"] = null
		else:
			var nb := {}
			for b: Dictionary in gs["barricades"]:
				if absf(float(b["x"]) - float(z["x"])) < 24:
					nb = b
					break
			if not nb.is_empty():
				z["state"] = "attack"
				z["targetBarId"] = nb["id"]
				z["targetSolId"] = null
			elif float(z["x"]) < World.WX + 46:
				z["state"] = "attack"
				z["targetSolId"] = null
				z["targetBarId"] = null
	elif z["state"] == "attack":
		z["atkTimer"] = float(z["atkTimer"]) + dt
		if float(z["atkTimer"]) > float(zt.get("atkRate", 1100)):
			z["atkTimer"] = 0.0
			_melee_hit(gs, z, now, dmg, false)


## A melee attacker's blow (zombie or knifeman): barricade, soldier or
## the wall. Shared by both branches of the React code.
static func _melee_hit(gs: Dictionary, a: Dictionary, now: float, dmg: float, knife: bool) -> void:
	dmg *= DDifficulty.level_mul(gs, "foeDmg")
	if a["targetBarId"] != null:
		var bar := _barricade(gs, a["targetBarId"])
		if not bar.is_empty() and absf(float(bar["x"]) - float(a["x"])) < 30:
			bar["hp"] = float(bar["hp"]) - dmg
			_sound(gs, {t = "bhit", m = "wood", x = bar["x"]})
			_txt(gs, float(bar["x"]), World.lane_y(0) - 50.0, "-%d" % roundi(dmg), "#c8a020", now, 700.0)
			var refl := float(DDifficulty.BALANCE["barricadeReflectDmg"])
			a["hp"] = float(a["hp"]) - refl
			a["hurtTimer"] = 210.0
			_txt(gs, float(a["x"]), World.lane_y(a["lane"]) - 60.0, "-%d" % roundi(refl), "#ff7733", now, 600.0)
			if float(bar["hp"]) <= 0:
				_remove_barricade(gs, a["targetBarId"])
				a["state"] = "walk"
				a["targetBarId"] = null
			if float(a["hp"]) <= 0:
				kill_target(gs, a, now, {})
		else:
			a["state"] = "walk"
			a["targetBarId"] = null
		return
	var sol := _soldier(gs, a["targetSolId"])
	if not sol.is_empty() and sol["state"] != "dead" and sol["lane"] == a["lane"] and absf(float(sol["x"]) - float(a["x"])) < 55:
		var hit := maxf(1.0, roundf(dmg * float(DDifficulty.BALANCE["behindBarricadeDmgMul"]))) if is_behind_barricade(gs, sol, float(a["x"])) else dmg
		sol["hp"] = float(sol["hp"]) - hit
		sol["hurtTimer"] = 360.0
		if knife:
			_sound(gs, {t = "melee", m = "knife", x = a["x"]})
			if float(sol["hp"]) > 0:
				hurt_callout(gs, sol)
			_fx(gs, {type = "slash", x = float(sol["x"]) - float(a["facing"]) * 10, y = World.lane_y(sol["lane"]) - 28.0, at = now, dur = 230.0})
		else:
			_sound(gs, {t = "zatk", zt = a["type"], x = a["x"]})
		if float(sol["hp"]) <= 0:
			sol["hp"] = 0.0
			sol["state"] = "dead"
			a["targetSolId"] = null
			a["state"] = "walk"
			Ent.record_death(gs, sol)
		elif not knife:
			hurt_callout(gs, sol)
		return
	var ns2 := {}
	for s: Dictionary in gs["soldiers"]:
		if _alive(s) and s["lane"] == a["lane"] and absf(float(s["x"]) - float(a["x"])) < 55:
			ns2 = s
			break
	if not ns2.is_empty():
		a["targetSolId"] = ns2["id"]
	elif float(a["x"]) < World.WX + 62:
		gs["baseHp"] = float(gs["baseHp"]) - dmg
		gs["shakeTimer"] = 300.0
		_sound(gs, {t = "bhit"})
		_txt(gs, World.WX / 2.0, World.GY - 120.0, "-%d" % roundi(dmg), "#cc3333", now, 900.0)
	else:
		a["state"] = "walk"
		a["targetSolId"] = null


## Spitter: walks in until a soldier in its lane (or the wall) is within
## acid range, then holds and lobs acid.
static func _spitter(gs: Dictionary, z: Dictionary, now: float, dt: float) -> void:
	var meta := Ent.zt(z)
	var sol := {}
	for s: Dictionary in gs["soldiers"]:
		if _alive(s) and not s.get("onRoof", false) and s["lane"] == z["lane"] and float(s["x"]) < float(z["x"]) \
				and float(z["x"]) - float(s["x"]) <= _sight(gs, float(z["x"]), float(s["x"]), float(meta["spitRange"])):
			sol = s
			break
	var at_wall := sol.is_empty() and float(z["x"]) - World.WX <= float(meta["spitRange"]) * 0.85
	if sol.is_empty() and not at_wall:
		z["state"] = "walk"
		z["facing"] = -1
		z["x"] = float(z["x"]) + float(z["spd"]) * -1.0 * (dt * Traps.slow(z) / 16.0)
		return
	z["state"] = "attack"
	z["facing"] = -1
	z["atkTimer"] = float(z["atkTimer"]) + dt
	if float(z["atkTimer"]) < float(z.get("_spitRate", meta["spitRate"])):
		return
	z["atkTimer"] = 0.0
	var tx := float(sol["x"]) if not sol.is_empty() else float(World.WX + 20)
	var dist := maxf(40.0, float(z["x"]) - tx)
	var y0 := World.lane_y(z["lane"]) - roundf(30 * World.lane_sc(z["lane"]))
	var y1 := World.lane_y(sol["lane"]) - roundf(30 * World.lane_sc(sol["lane"])) if not sol.is_empty() else float(World.GY - 120)
	var spd := float(meta["spitSpd"])
	var steps := dist / spd
	gs["bullets"].append({
		id = Rng.uid(), x = float(z["x"]) - 14, y = y0, dx = -spd, dy = (y1 - y0) / steps,
		dmg = float(z.get("_spitDmg", meta["dmg"])), life = ceili(steps * 1.3),
		targetLane = z["lane"], hostile = true, spit = true, wallHit = sol.is_empty(),
	})
	_sound(gs, {t = "spit", x = z["x"]})


# ── Hostile humans ─────────────────────────────────────────────────

static func _human(gs: Dictionary, h: Dictionary, now: float, dt: float) -> void:
	if h["state"] == "dead":
		return
	h["hurtTimer"] = maxf(0.0, float(h["hurtTimer"]) - dt)
	if Roles.slowed(h, now):
		dt *= DRoles.SLOW
	var meta := Ent.ht(h)
	# Fog and darkness blind them as they blind us.
	var rng := float(meta["range"]) * mod_range(gs)
	if h["state"] == "walk":
		if not h.get("_cried", false) and float(h["x"]) < World.WX + 820:
			h["_cried"] = true
			if Rng.rand() < 0.6:
				_sound(gs, {t = "hshout", deep = voice_of(h), x = h["x"]})
		# A gunman takes the nearest of ours in his lane (not the sniper on
		# the roof, out of his line), or the wall when the lane is empty.
		var near := {}
		var held := false
		if rng > 0:
			for s: Dictionary in gs["soldiers"]:
				if _alive(s) and not s.get("onRoof", false) and s["lane"] == h["lane"]:
					held = true
					var d := absf(float(h["x"]) - float(s["x"]))
					if d <= _sight(gs, float(h["x"]), float(s["x"]), rng) and (near.is_empty() or d < absf(float(h["x"]) - float(near["x"]))):
						near = s
		if not near.is_empty():
			h["state"] = "attack"
			h["targetSolId"] = near["id"]
			h["targetBarId"] = null
		elif rng > 0 and float(h["x"]) - World.WX <= rng * 0.6 and (not held or float(h["x"]) - World.WX < 70):
			h["state"] = "attack"
			h["targetSolId"] = null
			h["targetBarId"] = null
		else:
			h["x"] = float(h["x"]) + float(h["spd"]) * float(h["facing"]) * (dt * Traps.slow(h) / 16.0)
			var ns := {}
			for s: Dictionary in gs["soldiers"]:
				if _alive(s) and s["lane"] == h["lane"] and absf(float(s["x"]) - float(h["x"])) < 42:
					ns = s
					break
			if not ns.is_empty() and rng == 0:
				h["state"] = "attack"
				h["targetSolId"] = ns["id"]
				h["targetBarId"] = null
			else:
				var nb := {}
				for b: Dictionary in gs["barricades"]:
					if absf(float(b["x"]) - float(h["x"])) < 24:
						nb = b
						break
				if not nb.is_empty() and rng == 0:
					h["state"] = "attack"
					h["targetBarId"] = nb["id"]
					h["targetSolId"] = null
				elif float(h["x"]) < World.WX + 46 and rng == 0:
					h["state"] = "attack"
					h["targetSolId"] = null
					h["targetBarId"] = null
	elif h["state"] == "attack":
		if rng > 0:
			var sol := _soldier(gs, h["targetSolId"]) if h["targetSolId"] != null else {}
			if sol.is_empty() and h["targetSolId"] == null:
				_shoot_wall(gs, h, now, meta)
			elif sol.is_empty() or sol["state"] == "dead" or sol["lane"] != h["lane"] or absf(float(sol["x"]) - float(h["x"])) > _sight(gs, float(h["x"]), float(sol["x"]), rng):
				h["state"] = "walk"
				h["targetSolId"] = null
			elif now - float(h.get("lastShot", 0.0)) >= float(meta["rate"]):
				h["lastShot"] = now
				_sound(gs, {t = "shot", w = "rifle" if h.get("compact", false) else "pistol", x = h["x"]})
				var by0 := World.lane_y(h["lane"]) - roundf(20 * World.lane_sc(h["lane"]))
				var by1 := World.lane_y(sol["lane"]) - roundf(28 * World.lane_sc(sol["lane"]))
				var bs := float(meta["bulletSpd"])
				gs["bullets"].append({
					id = Rng.uid(), x = float(h["x"]) - 18, y = by0, dx = -bs,
					dy = (by1 - by0) / maxf(1.0, rng / bs), dmg = float(meta["dmg"]),
					life = ceili(rng / bs * 1.2), targetLane = h["lane"], hostile = true, fromX = float(h["x"]),
				})
		else:
			h["atkTimer"] = float(h["atkTimer"]) + dt
			if float(h["atkTimer"]) > 1100:
				h["atkTimer"] = 0.0
				_melee_hit(gs, h, now, float(meta["dmg"]), true)


## A gunman with nobody in front of him fires at the wall, and turns on
## whoever steps into his lane.
static func _shoot_wall(gs: Dictionary, h: Dictionary, now: float, meta: Dictionary) -> void:
	for s: Dictionary in ground_soldiers(gs):
		if s["lane"] == h["lane"] and absf(float(s["x"]) - float(h["x"])) <= _sight(gs, float(h["x"]), float(s["x"]), float(meta["range"]) * mod_range(gs)):
			h["targetSolId"] = s["id"]
			return
	if now - float(h.get("lastShot", 0.0)) < float(meta["rate"]):
		return
	h["lastShot"] = now
	_sound(gs, {t = "shot", w = "rifle" if h.get("compact", false) else "pistol", x = h["x"]})
	var bs := float(meta["bulletSpd"])
	var steps := maxf(1.0, (float(h["x"]) - World.WX) / bs)
	var y0 := World.lane_y(h["lane"]) - roundf(20 * World.lane_sc(h["lane"]))
	gs["bullets"].append({
		id = Rng.uid(), x = float(h["x"]) - 18, y = y0, dx = -bs, dy = (World.GY - 90.0 - y0) / steps,
		dmg = float(meta["dmg"]) * 0.5, life = ceili(steps * 1.3), targetLane = h["lane"], hostile = true, wallHit = true, fromX = float(h["x"]),
	})


## Stable 0..1 voice depth per enemy (voiceOf).
static func voice_of(e: Dictionary) -> float:
	return fmod(float(e.get("id", 0)) * 0.618034, 1.0)


# ── Turrets ────────────────────────────────────────────────────────

static func _turret(gs: Dictionary, t: Dictionary, now: float) -> void:
	var r := _res(gs)
	if int(r.get("turretAmmo", 0)) <= 0:
		return
	if now - float(t.get("lastShot", 0.0)) < float(DDifficulty.BALANCE["turretRate"]) * DDifficulty.get_research_effect(gs, "turretRateMul", 1.0):
		return
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var t_range := (float(DDifficulty.BALANCE["turretRange"]) + DDifficulty.fort_bonus(gs, "turret", "turretRange")) * mod_range(gs)
	var tgt := {}
	var best := INF
	for e: Dictionary in pool:
		if e["state"] != "dead" and Threats.in_sight(e, INF):
			var d := absf(float(e["x"]) - float(t["x"]))
			if d <= Traps.reach(gs, t_range, float(e["x"])) and d < best:
				best = d
				tgt = e
	if tgt.is_empty():
		return
	t["lastShot"] = now
	r["turretAmmo"] = maxi(0, int(r["turretAmmo"]) - 1)
	_sound(gs, {t = "shot", w = "mg", x = t["x"]})
	_sound(gs, {t = "shell"})
	var by0 := float(t["y"]) - 8
	var by1 := World.lane_y(tgt["lane"]) - roundf(24 * World.lane_sc(tgt["lane"]))
	var range := maxf(40.0, absf(float(tgt["x"]) - float(t["x"])))
	gs["bullets"].append({
		id = Rng.uid(), x = float(t["x"]) + 36, y = by0, dx = 16.0,
		dy = (by1 - by0) / maxf(1.0, range / 16.0), dmg = float(DDifficulty.BALANCE["turretDmg"]) * (1.0 + DDifficulty.fort_bonus(gs, "turret", "turretDmgMul")) * DDifficulty.get_research_effect(gs, "turretDmgMul", 1.0),
		life = ceili(range / 16.0 * 1.2), targetLane = tgt["lane"],
	})
	_fx(gs, {type = "shell", x = float(t["x"]) - 6, y = by0, vx = -1.4, at = now, dur = 720.0})


# ── Soldiers ───────────────────────────────────────────────────────

static func _soldier_tick(gs: Dictionary, s: Dictionary, now: float, dt: float) -> void:
	if not _alive(s):
		return
	s["hurtTimer"] = maxf(0.0, float(s["hurtTimer"]) - dt)
	Ent.tick_stam(s, dt)
	var r := _res(gs)
	if s.get("onRoof", false):
		_roof(gs, s, now, dt)
		return
	if s.get("run", false) and s["state"] != "reload":
		s["state"] = "walk"
	if s.get("hooked", false):
		return
	if s["state"] == "walk":
		_walk(gs, s, dt)
		return
	if Threats.working(gs, s):
		s["state"] = "idle"
		s["facing"] = -1
		return
	var w: Dictionary = DWeapons.WPN[s["weapon"]]
	var w_range := SquadOrders.reach(s, eff_range(gs, s, s["weapon"], w))
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var tgt := {}
	var best_lane := 2
	var best_d := INF
	var sx := float(s["x"])
	var lane := int(s["lane"])
	var focus: Variant = gs.get("focusId")
	for z: Dictionary in pool:
		if z["state"] == "dead":
			continue
		var d := absf(float(z["x"]) - sx)
		# Whoever is on the wall comes before the rest of the road.
		var off := -1 if z.has("climb") and Threats.climbing(z) else 0 if int(z["lane"]) == lane else 1
		var chosen: bool = focus != null and z["id"] == focus
		# The dear questions only for who would be the target.
		if not chosen and (off > best_lane or (off == best_lane and d >= best_d)):
			continue
		if not Threats.in_sight(z, sx) or d > Traps.reach(gs, w_range, float(z["x"])) * (DRoles.MARK_RANGE if Roles.marked(z, now) else 1.0):
			continue
		tgt = z
		if chosen:
			break
		best_lane = off
		best_d = d
	if tgt.is_empty():
		if s["state"] == "shoot":
			s["state"] = "idle"
		s["reloadTriggered"] = false
		return
	s["facing"] = 1 if float(tgt["x"]) > float(s["x"]) else -1
	if s["state"] == "reload":
		if now - float(s["reloadStart"]) >= eff_rl(gs, s, w):
			s["ammo"] = s["maxAmmo"]
			s["state"] = "idle"
			s["reloadTriggered"] = false
		return
	if int(s["ammo"]) <= 0:
		_knife(gs, s, now, dt, pool)
		return
	var rate := float(w["rate"]) * Roles.rate_mul(s, now)
	w_range = maxf(w_range, absf(float(tgt["x"]) - float(s["x"])))
	if now - float(s["lastShot"]) >= rate:
		s["state"] = "shoot"
		s["lastShot"] = now
		s["shootAt"] = now
		s["ammo"] = int(s["ammo"]) - 1
		tally(gs, "rounds")
		_sound(gs, {t = "shot", w = s["weapon"], x = s["x"]})
		_sound(gs, {t = "shell"})
		var sc := World.lane_sc(s["lane"])
		var by0 := World.lane_y(s["lane"]) - roundf(42 * sc)
		var by1 := World.lane_y(tgt["lane"]) - roundf(24 * World.lane_sc(tgt["lane"])) - Threats.lift(tgt)
		# Point blank the muzzle is past the target: the round starts short.
		var gap := absf(float(tgt["x"]) - float(s["x"]))
		var bx := float(s["x"]) + float(s["facing"]) * minf(38 * sc, maxf(2.0, gap - 12.0))
		var pel := int(w.get("pel", 1))
		var spd := float(w["spd"])
		for p in pel:
			var sp2 := (Rng.rand() - 0.5) * float(w["sp"]) * 2
			gs["bullets"].append({
				id = Rng.uid(), x = bx, y = by0,
				dy = (by1 - by0) / maxf(1.0, (gap if Threats.climbing(tgt) else w_range) / spd),
				dx = float(s["facing"]) * spd * cos(sp2),
				dmg = float(w["dmg"]) / pel if w.has("pel") else float(w["dmg"]),
				life = ceili(w_range / spd * 1.15), targetLane = tgt["lane"], shooterId = s["id"], aim = SquadOrders.aim_of(gs, tgt),
			})
		_fx(gs, {type = "shell", x = float(s["x"]) - float(s["facing"]) * 8, y = by0, vx = -float(s["facing"]) * (1.4 + Rng.rand()), at = now, dur = 780.0})
		if int(s["ammo"]) == 0:
			var refill := mini(int(s["maxAmmo"]), int(r["ammo"]))
			if refill > 0:
				s["state"] = "reload"
				s["reloadStart"] = now
				r["ammo"] = int(r["ammo"]) - refill
				s["ammo"] = refill
				s["knifeReady"] = false
				if not s.get("reloadTriggered", false):
					s["reloadTriggered"] = true
					_sound(gs, {t = "reload", w = s["weapon"], dur = eff_rl(gs, s, w) / float(gs.get("speed", 1))})
					Radio.push_radio(gs, "reload", {speaker = s})
				_txt(gs, float(s["x"]), World.lane_y(s["lane"]) - 80.0, I18n.t("RELOAD!"), "#c8a020", now, 800.0)
			else:
				s["knifeReady"] = true
				_txt(gs, float(s["x"]), World.lane_y(s["lane"]) - 80.0, I18n.t("DRY!"), "#cc3333", now, 900.0)
	elif now - float(s["lastShot"]) > rate * 0.4:
		s["state"] = "idle"


static func _walk(gs: Dictionary, s: Dictionary, dt: float) -> void:
	var dx := float(s["destX"]) - float(s["x"])
	if absf(dx) > 3:
		var run: bool = s.get("run", false)
		var step := signf(dx) * 1.8 * (SquadOrders.RUN if run else 1.0) * (dt / 16.0)
		var nx := float(s["x"]) + step
		var final_x := nx
		for bar: Dictionary in [] if run else gs["barricades"]:
			var bx := float(bar["x"])
			var on_left := float(s["x"]) <= bx - 12
			var on_right := float(s["x"]) >= bx + 12
			if step > 0 and on_left and nx > bx - 12:
				final_x = bx - 13
				s["state"] = "idle"
				s["destX"] = minf(float(s["destX"]), bx - 13)
				break
			if step < 0 and on_right and nx < bx + 12:
				final_x = bx + 13
				s["state"] = "idle"
				s["destX"] = maxf(float(s["destX"]), bx + 13)
				break
		s["x"] = final_x
		if absf(float(s["destX"]) - float(s["x"])) <= 3:
			s["x"] = float(s["destX"])
			s["state"] = "idle"
			s.erase("run")
	else:
		s["x"] = float(s["destX"])
		s["state"] = "idle"
		s.erase("run")


static func _knife(gs: Dictionary, s: Dictionary, now: float, dt: float, pool: Array) -> void:
	if s["state"] == "knife" and now - float(s["shootAt"]) > 300:
		s["state"] = "idle"
	if s["state"] == "shoot":
		s["state"] = "idle"
	var mt := {}
	for z: Dictionary in pool:
		if z["state"] != "dead" and z["lane"] == s["lane"] and absf(float(z["x"]) - float(s["x"])) < 52 and Threats.in_sight(z, float(s["x"])) and Threats.lift(z) < 40.0:
			mt = z
			break
	if mt.is_empty():
		s["knifeTimer"] = 0.0
		return
	s["facing"] = 1 if float(mt["x"]) > float(s["x"]) else -1
	s["knifeTimer"] = float(s.get("knifeTimer", 0.0)) + dt
	var ms := Ent.melee_stats(s)
	if float(s["knifeTimer"]) >= float(ms["rate"]):
		s["knifeTimer"] = 0.0
		s["state"] = "knife"
		s["shootAt"] = now
		mt["hp"] = float(mt["hp"]) - float(ms["dmg"])
		mt["hurtTimer"] = 220.0
		_sound(gs, {t = "melee", m = ms["type"], zt = mt["type"], kill = float(mt["hp"]) <= 0, x = s["x"]})
		_fx(gs, {type = "slash", x = float(mt["x"]) + float(s["facing"]) * 10, y = World.lane_y(mt["lane"]) - 28.0, at = now, dur = 230.0})
		_txt(gs, float(mt["x"]), World.lane_y(mt["lane"]) - 58.0, "-%d" % int(ms["dmg"]), "#ffcc44", now, 600.0)
		var broke := Ent.wear_melee(s)
		if broke != "":
			_sound(gs, {t = "mbreak", m = broke, x = s["x"]})
			_txt(gs, float(s["x"]), World.lane_y(s["lane"]) - 84.0, I18n.t("{w} BROKE", {w = I18n.t(DWeapons.MELEE[broke]["name"]).to_upper()}), "#cc3333", now, 1200.0)
		if float(mt["hp"]) <= 0:
			tally(gs, "blade")
			kill_target(gs, mt, now, s, "knife", int(s["facing"]))


## Who is worth a sniper round: bosses, then the big ones and whoever
## hits from a distance, then the rest.
static func _worth(z: Dictionary) -> int:
	return 3 if z.get("boss", false) else 2 if z["type"] in ["brute", "tank", "spitter", "gunman", "bomber"] else 1


## Rooftop sniper: the worthiest target within range, the furthest among
## equals. With few rounds left they are kept for the worthy ones, as
## long as somebody holds the ground.
static func _roof(gs: Dictionary, s: Dictionary, now: float, dt: float) -> void:
	var w: Dictionary = DWeapons.WPN[s["weapon"]]
	var r := _res(gs)
	s["recoil"] = maxf(0.0, float(s.get("recoil", 0.0)) - dt)
	if s["state"] == "reload":
		if now - float(s["reloadStart"]) >= eff_rl(gs, s, w):
			s["ammo"] = s["maxAmmo"]
			s["state"] = "idle"
			s["reloadTriggered"] = false
		return
	if int(s["ammo"]) <= 0:
		var refill := mini(int(s["maxAmmo"]), int(r.get("sniperAmmo", 0)))
		if refill > 0:
			r["sniperAmmo"] = int(r["sniperAmmo"]) - refill
			s["state"] = "reload"
			s["reloadStart"] = now
			s["ammo"] = refill
			if not s.get("reloadTriggered", false):
				s["reloadTriggered"] = true
				_sound(gs, {t = "reload", w = s["weapon"], dur = eff_rl(gs, s, w) / float(gs.get("speed", 1))})
				Radio.push_radio(gs, "reload", {speaker = s})
			_txt(gs, float(s["x"]) + 30, World.GY - 160.0, I18n.t("RELOAD!"), "#c8a020", now, 800.0)
		else:
			# Out of sniper ammo: descend with a pistol.
			s["onRoof"] = false
			s["lane"] = 1
			s["x"] = float(World.WX + 30)
			s["destX"] = float(World.WX + 90)
			s["state"] = "walk"
			s["facing"] = 1
			s["weapon"] = "pistol"
			s["maxAmmo"] = int(DWeapons.WPN["pistol"]["ammo"])
			s["ammo"] = mini(int(DWeapons.WPN["pistol"]["ammo"]), int(r["ammo"]))
			r["ammo"] = maxi(0, int(r["ammo"]) - int(s["ammo"]))
			_txt(gs, World.WX / 2.0, World.GY - 150.0, I18n.t("DESCENDING!"), "#cc3333", now, 1400.0)
		return
	var w_range := eff_range(gs, s, s["weapon"], w)
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var tgt := {}
	var least := 2 if int(s["ammo"]) + int(r.get("sniperAmmo", 0)) <= int(DDifficulty.BALANCE["sniperHoldAt"]) and not ground_soldiers(gs).is_empty() else 1
	for z: Dictionary in pool:
		if z["state"] != "dead" and float(z["x"]) > World.WX and not Threats.buried(z) and not Threats.climbing(z) and absf(float(z["x"]) - float(s["x"])) <= Traps.reach(gs, w_range, float(z["x"])):
			if z["id"] == gs.get("focusId"):
				tgt = z
				break
			var k := _worth(z)
			if k >= least and (tgt.is_empty() or k > _worth(tgt) or (k == _worth(tgt) and float(z["x"]) > float(tgt["x"]))):
				tgt = z
	if tgt.is_empty():
		return
	s["facing"] = 1
	if now - float(s["lastShot"]) >= float(w["rate"]) * Roles.rate_mul(s, now):
		s["state"] = "shoot"
		s["lastShot"] = now
		s["shootAt"] = now
		s["recoil"] = 200.0
		s["ammo"] = int(s["ammo"]) - 1
		_sound(gs, {t = "shot", w = s["weapon"], x = s["x"]})
		var sx := float(s["x"]) + 20
		var sy := float(World.GY - 184)
		var by1 := World.lane_y(tgt["lane"]) - roundf(24 * World.lane_sc(tgt["lane"]))
		var dist := maxf(40.0, absf(float(tgt["x"]) - sx))
		var travel := dist
		var spd := float(w["spd"])
		gs["bullets"].append({
			id = Rng.uid(), x = sx + 24, y = sy - 2, dx = spd, dy = (by1 - (sy - 2)) / (dist / spd),
			dmg = float(w["dmg"]), life = ceili(travel / spd * 1.2), targetLane = tgt["lane"], shooterId = s["id"], aim = SquadOrders.aim_of(gs, tgt),
		})
		_fx(gs, {type = "shell", x = sx - 4, y = sy - 2, vx = -1.6, at = now, dur = 780.0})
	elif now - float(s["lastShot"]) > float(w["rate"]) * 0.4:
		s["state"] = "idle"


# ── Bullets ────────────────────────────────────────────────────────

static func _bullets(gs: Dictionary, now: float) -> void:
	var keep := []
	for b: Dictionary in gs["bullets"]:
		b["x"] = float(b["x"]) + float(b["dx"])
		b["y"] = float(b["y"]) + float(b["dy"])
		b["life"] = int(b["life"]) - 1
		if int(b["life"]) <= 0 or float(b["x"]) < 0 or float(b["x"]) > World.WORLD_W:
			continue
		if _bullet_hits(gs, b, now):
			continue
		keep.append(b)
	gs["bullets"] = keep


static func _bullet_hits(gs: Dictionary, b: Dictionary, now: float) -> bool:
	var dmg := float(b["dmg"])
	if b.get("hostile", false):
		dmg *= DDifficulty.level_mul(gs, "foeDmg")
		if b.get("wallHit", false) and float(b["x"]) <= World.WX + 40:
			gs["baseHp"] = float(gs["baseHp"]) - dmg
			gs["shakeTimer"] = maxf(float(gs["shakeTimer"]), 160.0)
			_sound(gs, {t = "acid"} if b.get("spit", false) else {t = "clink", m = "metal"})
			_txt(gs, World.WX / 2.0, World.GY - 120.0, "-%d" % roundi(dmg), "#8ad858" if b.get("spit", false) else "#cc3333", now, 800.0)
			return true
		for s: Dictionary in gs["soldiers"]:
			if _alive(s) and not s.get("onRoof", false) and s["lane"] == b["targetLane"] and absf(float(s["x"]) - float(b["x"])) < 18:
				if b.has("fromX") and is_behind_barricade(gs, s, float(b["fromX"])):
					_cover(gs, float(s["x"]), float(b["fromX"]), dmg)
					dmg = maxf(1.0, roundf(dmg * float(DDifficulty.BALANCE["barricadeCoverMul"])))
				s["hp"] = float(s["hp"]) - dmg
				s["hurtTimer"] = 320.0
				_sound(gs, {t = "acid", x = b["x"]} if b.get("spit", false) else {t = "hit", now = now, dmg = dmg, x = b["x"]})
				_fx(gs, {type = "hit", x = b["x"], y = b["y"], at = now, dur = 200.0})
				_txt(gs, float(s["x"]), World.lane_y(s["lane"]) - 60.0, "-%d" % roundi(dmg), "#cc3333", now, 720.0)
				if float(s["hp"]) <= 0:
					s["hp"] = 0.0
					s["state"] = "dead"
					Ent.record_death(gs, s)
				return true
		return false
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var aim: Variant = SquadOrders.aimed(gs, b)
	for z: Dictionary in pool:
		if z["state"] != "dead" and not Threats.buried(z) and absf(float(z["x"]) - float(b["x"])) < 20 and z["lane"] == b["targetLane"] and (aim == null or aim == z["id"]):
			var shooter := _soldier(gs, b.get("shooterId"))
			dmg *= research_mul(gs, "soldierDamageMul") * DDifficulty.get_soldier_perk_effect(shooter, "damageMul", 1.0)
			if Traps.lit(gs, float(z["x"])):
				dmg *= float(DTraps.TRAPS["light"]["dmgMul"])
			var gun := DWeapons.wbase(shooter["weapon"]) if not shooter.is_empty() else "mg"
			if not shooter.is_empty():
				dmg *= Bonds.dmg_mul(gs, shooter, gs["soldiers"])
				dmg *= (1.0 + DDifficulty.fort_bonus(gs, "guns", "gunDmgMul")) * SquadOrders.dmg_mul(shooter)
			dmg *= Roles.on_hit(shooter, z, now)
			if not shooter.is_empty() and DWeapons.wbase(shooter["weapon"]) == "rifle" and not gs.get("isHumanWave", false) and z["type"] == "tank":
				dmg *= research_mul(gs, "rifleVsTankMul")
			if z.get("dig") is Dictionary and z["dig"]["s"] in ["down", "up"]:
				dmg *= DThreats.OPEN_MUL
			dmg = Bosses.on_hit(gs, z, dmg, gun == "sniper", aim != null)
			z["hp"] = float(z["hp"]) - dmg
			z["hurtTimer"] = 210.0
			_sound(gs, {t = "hit", now = now, zt = z["type"], dmg = dmg, live = float(z["hp"]) > 0, x = b["x"]})
			if gs.get("isHumanWave", false) and float(z["hp"]) > 0:
				_sound(gs, {t = "hhurt", x = b["x"]})
			var drops := []
			for i in 7:
				drops.append({x = 0.0, y = 0.0, vx = (Rng.rand() - 0.5) * 3.5, vy = -Rng.rand() * 2.5 - 0.5, r = 1.5 + Rng.rand() * 3})
			_fx(gs, {type = "blood", x = b["x"], y = b["y"], drops = drops, at = now, dur = 680.0})
			_fx(gs, {type = "hit", x = b["x"], y = b["y"], at = now, dur = 200.0})
			_txt(gs, float(z["x"]), World.lane_y(z["lane"]) - 60.0, "-%d" % roundi(dmg), "#bc1010", now, 720.0)
			if float(z["hp"]) <= 0:
				kill_target(gs, z, now, shooter, gun, 1 if float(b["dx"]) > 0.0 else -1)
			elif not gs.get("isHumanWave", false):
				Wounds.on_hit(z, dmg, now)
			return true
	return false


## A barricade between a gunman and his target takes part of the round.
static func _cover(gs: Dictionary, x: float, from_x: float, dmg: float) -> void:
	for bar: Dictionary in gs["barricades"]:
		if float(bar["hp"]) > 0 and float(bar["x"]) > x and float(bar["x"]) < from_x:
			bar["hp"] = float(bar["hp"]) - dmg * float(DDifficulty.BALANCE["barricadeCoverWear"])
			_sound(gs, {t = "clink", m = "wood", x = bar["x"]})
			if float(bar["hp"]) <= 0:
				_remove_barricade(gs, bar["id"])
			return


static func _cap_bodies(gs: Dictionary) -> void:
	for pair: Array in [["zombies", 60], ["humans", 30]]:
		var list: Array = gs[pair[0]]
		var dead := list.filter(func(e: Dictionary) -> bool: return e["state"] == "dead")
		if dead.size() > int(pair[1]):
			var rm := {}
			for e: Dictionary in dead.slice(0, dead.size() - int(pair[1])):
				rm[e["id"]] = true
			gs[pair[0]] = list.filter(func(e: Dictionary) -> bool: return not rm.has(e["id"]))


## Target died: credit the shooter, score, boss bounty, ammo drop.
static func kill_target(gs: Dictionary, target: Dictionary, now: float, shooter: Dictionary, by: String = "", push: int = 0) -> void:
	target["hp"] = 0.0
	target["state"] = "dead"
	target["deadAt"] = now
	Wounds.fell(target, by, push)
	if target.get("trick") is Dictionary:
		Bosses._drop(gs, target)
	if target["type"] == "bomber" and target.has("hp") and gs.has("simNow"):
		Threats.burst(gs, target, now)
	if not shooter.is_empty():
		var xp: float = DProgression.BOSS_XP if target.get("boss", false) else float(DProgression.KILL_XP.get(target["type"], 4))
		var ups := DProgression.add_xp(shooter, xp)
		if ups:
			_txt(gs, float(shooter["x"]), float(World.GY - 200) if shooter.get("onRoof", false) else World.lane_y(shooter["lane"]) - 92.0,
				I18n.t("★ {name} LV {lv}", {name = str(shooter["name"]).to_upper(), lv = shooter["level"]}), "#ffd54a", now, 1800.0)
			_sound(gs, {t = "pickup"})
		_kill_chatter(gs, shooter)
	var r := _res(gs)
	if DZombies.ZTP.has(target["type"]):
		_sound(gs, {t = "zdie", zt = target["type"], x = target["x"]})
		gs["kills"] = int(gs["kills"]) + 1
		gs["score"] = int(gs["score"]) + (400 if target.get("boss", false) else int({tank = 50, brute = 120, spitter = 30, runner = 20, climber = 25, digger = 35, bomber = 30}.get(target["type"], 10)))
		if target.get("boss", false):
			gs["boss"] = null
			gs["shakeTimer"] = 600.0
			DStores.add(gs, "materials", 15)
			DStores.add(gs, "ammo", 30)
			_txt(gs, float(target["x"]), World.lane_y(target["lane"]) - 90.0, I18n.t("+15 🔧  +30 AMMO"), "#ffd54a", now, 1800.0)
			var o := {line = "{boss} is down!", params = {boss = I18n.t(target["bossName"])}, cooldown = 0.0}
			if not shooter.is_empty():
				o["speaker"] = shooter
			Radio.push_radio(gs, "kill", o)
	else:
		_sound(gs, {t = "hdie", deep = voice_of(target), x = target["x"]})
		gs["kills"] = int(gs["kills"]) + 1
		gs["score"] = int(gs["score"]) + (25 if target["type"] == "gunman" else 15)
		if target["type"] == "gunman":
			var drop := Rng.rng(DHumans.HUMAN_AMMO_DROP[0], DHumans.HUMAN_AMMO_DROP[1])
			DStores.add(gs, "ammo", drop)
			_txt(gs, float(target["x"]), World.lane_y(target["lane"]) - 70.0, I18n.t("+{n} AMMO", {n = drop}), "#ffd54a", now, 1200.0)
	if not shooter.is_empty():
		shooter["kills"] = int(shooter.get("kills", 0)) + 1


# ── Wave clear ─────────────────────────────────────────────────────

static func _wave_clear(gs: Dictionary, now: float) -> void:
	if not gs.get("waveComplete", false):
		var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
		var live := 0
		for e: Dictionary in pool:
			if e["state"] != "dead":
				live += 1
		var ev: Variant = gs.get("waveEvent")
		var runner: bool = ev is Dictionary and ev["type"] == "survivor" and ev["state"] == "active"
		if int(gs["zombiesSpawned"]) > 0 and (gs["spawnQueue"] as Array).is_empty() and live == 0 and not runner:
			SiegeEvents.settle(gs, now)
			gs["waveComplete"] = true
			gs["waveClearAt"] = now
			_sound(gs, {t = "wclr"})
			gs["lastWaveReport"] = Report.wave_report(gs)
			Bonds.wave_over(gs)
			Medals.wave(gs)
	if gs.get("waveComplete", false) and now - float(gs["waveClearAt"]) > 3000:
		end_of_day(gs)


## The day after a cleared wave: XP, city and Compact ticks, research,
## rations, resupply, repairs, roster (the second half of the React wave
## clear). Leaves gs.phase at "management", or at "vaccine-briefing" / "daily-over".
static func end_of_day(gs: Dictionary) -> void:
	var B := DDifficulty.BALANCE
	var r := _res(gs)
	gs["waveComplete"] = false
	gs["waveClearAt"] = null
	gs["breaches"] = []
	gs["wave"] = int(gs["wave"]) + 1
	gs["day"] = int(gs["day"]) + 1
	for s: Dictionary in gs["soldiers"]:
		if _alive(s):
			DProgression.add_xp(s, DProgression.WAVE_XP)
	DCity.city_day_tick(gs)
	DFaction.compact_day_tick(gs)
	var res: Variant = gs.get("research")
	if res is Dictionary and res.get("activeId") != null:
		res["progress"] = int(res.get("progress", 0)) + (2 if DQuests.has_unlock(gs, "lab") else 1)
		var node := DDifficulty.research(res["activeId"])
		if not node.is_empty() and int(res["progress"]) >= int(node["waves"]):
			var completed: Array = res["completed"] if res.get("completed") is Array else []
			if not completed.has(node["id"]):
				completed.append(node["id"])
			gs["research"] = {activeId = null, progress = 0, completed = completed}
			var fx: Dictionary = node.get("effects", {})
			if fx.has("baseHpBonus"):
				gs["baseMaxHp"] = float(gs["baseMaxHp"]) + float(fx["baseHpBonus"])
				gs["baseHp"] = minf(float(gs["baseMaxHp"]), float(gs["baseHp"]) + float(fx["baseHpBonus"]))
	if int(gs["wave"]) > RunModes.last_wave(gs):
		gs["phase"] = "daily-over" if RunModes.mode(gs) == "daily" else "vaccine-briefing"
		return
	next_day(gs)


## The morning after: supplies, food, the infirmary, the choices.
static func next_day(gs: Dictionary) -> void:
	var B := DDifficulty.BALANCE
	var r := _res(gs)
	gs["phase"] = "management"
	gs["boss"] = null
	gs["nextWaveMod"] = RunModes.roll_weather(gs)
	if not (gs.get("transmissionsDone") is Array):
		gs["transmissionsDone"] = []
	if DTransmissions.TRANSMISSION_WAVES.has(gs["wave"]) and not (gs["transmissionsDone"] as Array).has(gs["wave"]):
		gs["pendingTransmission"] = gs["wave"]
	var supply := DDifficulty.level_mul(gs, "supply")
	var clear_ammo := roundi(DDifficulty.wave_clear_ammo_for(int(gs["wave"]) - 1) * supply)
	DStores.add(gs, "ammo", clear_ammo)
	DStores.add(gs, "sniperAmmo", int(B["waveClearSniperAmmo"]))
	DStores.add(gs, "food", int(B["waveClearFood"]))
	if not DDifficulty.is_sortie_wave(gs["wave"]):
		var conv := {ammo = roundi(clear_ammo * float(B["quietDayAmmoMul"])), food = roundi(float(B["quietDayFood"]) * supply), materials = roundi(float(B["quietDayMaterials"]) * supply)}
		for k: String in conv:
			conv[k] = DStores.add(gs, k, int(conv[k]))
		gs["lastConvoy"] = {wave = gs["wave"], breakdown = conv}
	for b: Dictionary in gs["barricades"]:
		if float(b["hp"]) > 0:
			b["hp"] = b["maxHp"]
	_rations(gs)
	Bonds.night(gs)
	_night_care(gs)
	if Roles.has(gs, "medic"):
		for s: Dictionary in gs["soldiers"]:
			if _alive(s):
				s["hp"] = minf(float(s["maxHp"]), float(s["hp"]) + DRoles.NIGHT_HEAL)
	if (gs["turrets"] as Array).size() > 0:
		DStores.add(gs, "turretAmmo", 5)
	gs["expeditionsToday"] = 0
	# Delta climbs back to the roof if alive and there is sniper ammo.
	for s: Dictionary in gs["soldiers"]:
		if s["name"] == "Delta" and s["state"] != "dead" and not s.get("onRoof", false) and int(r.get("sniperAmmo", 0)) > 0:
			s["onRoof"] = true
			s["weapon"] = "sniper"
			s["maxAmmo"] = int(DWeapons.WPN["sniper"]["ammo"])
			var give := mini(int(DWeapons.WPN["sniper"]["ammo"]), int(r["sniperAmmo"]))
			r["sniperAmmo"] = int(r["sniperAmmo"]) - give
			s["ammo"] = give
			s["x"] = float(World.WX - 40)
			s["lane"] = 0
			s["state"] = "idle"
			s["facing"] = 1
	# Auto-promote from the reserve up to the active cap.
	var reserve: Array = gs["reserve"]
	while reserve.size() > 0 and _active_count(gs) < int(B["maxActiveSoldiers"]):
		var rr: Dictionary = reserve.pop_front()
		var ns := Ent.mk_soldier(rr["name"], rr["weapon"], 270, rr.get("hp"), Rng.pick(3), bool(rr.get("civilian", false)), false, Ent.reserve_opts(rr))
		ns["ammo"] = 0
		gs["soldiers"].append(ns)
	DRoles.assign(gs)
	DayEvents.morning(gs)


## The infirmary: the wounded get some health back overnight.
static func _night_care(gs: Dictionary) -> void:
	var heal := DDifficulty.fort_bonus(gs, "infirmary", "nightHeal")
	if heal <= 0.0:
		return
	for s: Dictionary in gs["soldiers"]:
		if _alive(s):
			s["hp"] = minf(float(s["maxHp"]), float(s["hp"]) + heal)
	for e: Dictionary in gs["reserve"]:
		var full := float(DExpeditions.KIND_HP["civilian" if e.get("civilian", false) else "veteran" if e.get("veteran", false) else "recruit"])
		var hp := float(e["hp"]) if e.get("hp") != null else full
		if hp < full:
			e["hp"] = minf(full, hp + heal)


static func _active_count(gs: Dictionary) -> int:
	var n := 0
	for s: Dictionary in gs["soldiers"]:
		if _alive(s):
			n += 1
	return n


## Daily food: everyone eats foodPerPersonPerDay; the hungry lose HP
## (weakest active soldiers first, then the reserve). Not after wave 1.
static func _rations(gs: Dictionary) -> void:
	var B := DDifficulty.BALANCE
	var r := _res(gs)
	if int(gs["wave"]) < 2:
		gs["lastFoodReport"] = null
		return
	var per := int(B["foodPerPersonPerDay"])
	var actives := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")
	var reserves: Array = gs["reserve"]
	var eaters := actives.size() + reserves.size()
	var need := eaters * per
	var have := int(r["food"])
	if have >= need:
		r["food"] = have - need
		gs["lastFoodReport"] = {ate = eaters, hungry = 0, dmg = 0, day = gs["day"]}
		return
	var fed := have / per
	r["food"] = have - fed * per
	var hungry := eaters - fed
	# Stable by hp, as Array.sort in the browser.
	var order := range(actives.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var ha := float(actives[a]["hp"])
		var hb := float(actives[b]["hp"])
		return ha < hb or (ha == hb and a < b))
	var to_starve := hungry
	var dmg := float(B["starveDmg"])
	for i: int in order:
		if to_starve <= 0:
			break
		actives[i]["hp"] = maxf(1.0, float(actives[i]["hp"]) - dmg)
		to_starve -= 1
	for rr: Dictionary in reserves:
		if to_starve <= 0:
			break
		rr["hp"] = maxf(1.0, float(rr.get("hp", 100)) - dmg)
		to_starve -= 1
	gs["lastFoodReport"] = {ate = fed, hungry = hungry, dmg = int(B["starveDmg"]), day = gs["day"]}


# ── Wave start and controls (DeadPerimeter.jsx) ────────────────────

## The upcoming wave's condition, rolled once and kept until it starts.
static func ensure_next_wave_mod(gs: Dictionary) -> Variant:
	if not gs.has("nextWaveMod"):
		gs["nextWaveMod"] = RunModes.roll_weather(gs)
	return gs["nextWaveMod"]


## DEPLOY: tops up magazines from the stash, builds the spawn queue
## (zombies, hostile survivors or a Compact raid), rolls the mid-wave
## event and walks the squad to the wall. gs.phase becomes "siege".
static func start_wave(gs: Dictionary) -> void:
	var r := _res(gs)
	for s: Dictionary in gs["soldiers"]:
		if not _alive(s):
			continue
		var need := int(s["maxAmmo"]) - int(s["ammo"])
		if s.get("onRoof", false):
			if need > 0 and int(r.get("sniperAmmo", 0)) > 0:
				var give := mini(need, int(r["sniperAmmo"]))
				r["sniperAmmo"] = int(r["sniperAmmo"]) - give
				s["ammo"] = int(s["ammo"]) + give
			continue
		if need > 0:
			var give2 := mini(need, int(r["ammo"]))
			r["ammo"] = int(r["ammo"]) - give2
			s["ammo"] = int(s["ammo"]) + give2
	gs["isHumanWave"] = DHumans.is_human_wave_number(gs["wave"])
	gs["compactRaid"] = false
	if DFaction.raid_due(gs) and int(gs["wave"]) < RunModes.last_wave(gs):
		gs["isHumanWave"] = true
		gs["compactRaid"] = true
		DFaction.raid_launched(gs)
	gs["waveMod"] = ensure_next_wave_mod(gs)
	gs.erase("nextWaveMod")
	gs["spawnQueue"] = Ent.mk_human_wave(gs["wave"], DDifficulty.level_mul(gs, "foes")) if gs["isHumanWave"] else Ent.mk_wave(gs["wave"], gs["waveMod"], DDifficulty.level_mul(gs, "foes"))
	gs["boss"] = null
	gs["waveEvent"] = SiegeEvents.roll_siege_event(gs)
	gs["waveTotal"] = (gs["spawnQueue"] as Array).size()
	gs["phase"] = "siege"
	gs["waveTime"] = 0.0
	gs["waveStats"] = null
	gs["waveClearAt"] = null
	gs["waveComplete"] = false
	gs["zombies"] = (gs.get("zombies", []) as Array).filter(func(z: Dictionary) -> bool: return z["state"] == "dead")
	gs["humans"] = []
	gs["bullets"] = []
	gs["effects"] = []
	gs["soundQ"] = []
	gs["zombiesSpawned"] = 0
	gs["smoke"] = null
	gs["tally"] = {}
	RunModes.of(gs).erase("medalNews")
	gs["drillHold"] = false
	gs["_wallWarned"] = false
	gs["_deadSeen"] = null
	if not gs.has("simNow"):
		gs["simNow"] = CLOCK0
	if gs["compactRaid"]:
		Radio.push_radio(gs, "baseHit", {line = "Omega, this is Colonel Voss. You had your chance. Northgate is at your wall.", urgent = true, cooldown = 0.0, from = "voss"})
	elif gs["waveMod"] != null:
		Radio.push_radio(gs, "deploy", {line = DWaveMods.WAVE_MODS[gs["waveMod"]]["radio"], cooldown = 0.0, from = "hale"})
	gs["squadTarget"] = null
	gs["squadLane"] = null
	gs["selectedSoldierId"] = null
	Roles.reset(gs)
	SquadOrders.reset(gs)
	Threats.reset(gs)
	var i := 0
	for s: Dictionary in gs["soldiers"]:
		if not _alive(s):
			continue
		s["reloadTriggered"] = false
		s.erase("hooked")
		s["facing"] = 1
		if s.get("onRoof", false):
			s["x"] = float(World.WX - 40)
			s["state"] = "idle"
		else:
			s["x"] = float(World.WX + 20)
			s["state"] = "walk"
			s["destX"] = 224.0 + i * 24
			i += 1


## Soldiers that can be moved (ground, alive, not reloading).
static func _movable(s: Dictionary) -> bool:
	return not s.get("hooked", false) and _alive(s) and not s.get("onRoof", false) and s["state"] != "reload"


## ◀ RETREAT / ADVANCE ▶ (moveSquad).
static func move_squad(gs: Dictionary, dir: String) -> void:
	if gs.get("phase") != "siege":
		return
	var cur: float = gs["squadTarget"] if gs.get("squadTarget") != null else 270.0
	var advance_max := float(World.WORLD_W - 700)
	gs["squadTarget"] = maxf(World.WX + 40, cur - 80) if dir == "retreat" else minf(advance_max, cur + 80)
	var sel: Variant = gs.get("selectedSoldierId")
	var movables := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return _movable(s) and (sel == null or s["id"] == sel))
	for i in movables.size():
		var s: Dictionary = movables[i]
		SquadOrders.release(s)
		s["destX"] = clampf(float(gs["squadTarget"]) + (i - 1) * 22, World.WX + 35, advance_max)
		s["state"] = "walk"
	if movables.size() > 0:
		Radio.push_radio(gs, "retreat" if dir == "retreat" else "advance", {urgent = dir == "retreat", speaker = movables[0]})


static func click_to_lane(my: float) -> int:
	return 2 if my < World.GY - 50 else 1 if my < World.GY - 20 else 0


## A click on the battlefield in world coordinates: select a soldier, or
## send the selection (or the whole squad) to that spot and lane.
static func click_world(gs: Dictionary, wx: float, wy: float) -> void:
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead" or s.get("onExpedition", false) or s.get("onRoof", false):
			continue
		var sly := World.lane_y(s["lane"])
		if absf(float(s["x"]) - wx) < 22 and wy > sly - 58 and wy < sly + 10:
			gs["selectedSoldierId"] = null if gs.get("selectedSoldierId") == s["id"] else s["id"]
			return
	# A hole in the wall: somebody goes and closes it.
	if wx <= World.WX + 70 and not Threats.breach(gs, click_to_lane(wy)).is_empty():
		Threats.send(gs, click_to_lane(wy))
		return
	if wx <= World.WX + 40:
		return
	var foe := SquadOrders.enemy_at(gs, wx, wy)
	if not foe.is_empty():
		SquadOrders.set_focus(gs, foe)
		return
	var lane := click_to_lane(wy)
	var target := clampf(wx, World.WX + 40, World.WORLD_W - 700)
	gs["squadTarget"] = target
	gs["squadLane"] = lane
	if gs.get("selectedSoldierId") != null:
		var s := _soldier(gs, gs["selectedSoldierId"])
		if not s.is_empty() and _movable(s):
			SquadOrders.release(s)
			s["lane"] = lane
			s["destX"] = target
			s["state"] = "walk"
		return
	var all: Array = gs["soldiers"]
	for i in all.size():
		var s2: Dictionary = all[i]
		if not _movable(s2):
			continue
		SquadOrders.release(s2)
		s2["lane"] = lane
		s2["destX"] = clampf(target + (i - 1) * 22, World.WX + 35, World.WORLD_W - 700)
		s2["state"] = "walk"


## Ground soldiers in hotkey order (1-9 and the chips).
static func ground_soldiers(gs: Dictionary) -> Array:
	return (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return _alive(s) and not s.get("onRoof", false))


## Key 1-9: (de)select a ground soldier and bring them into view.
static func select_index(gs: Dictionary, idx: int) -> void:
	var g := ground_soldiers(gs)
	if idx < 0 or idx >= g.size():
		return
	select_id(gs, g[idx]["id"])
	if gs.get("selectedSoldierId") != null:
		gs["cameraX"] = clamp_cam(gs, float(g[idx]["x"]) - World.CW / zoom_of(gs) / 3.0)


static func select_id(gs: Dictionary, id: Variant) -> void:
	gs["selectedSoldierId"] = null if gs.get("selectedSoldierId") == id else id


static func toggle_speed(gs: Dictionary) -> void:
	gs["speed"] = 1 if int(gs.get("speed", 1)) > 1 else 2


# ── Camera and zoom (constants.js, update/zoom.js) ─────────────────

static func zoom_of(gs: Dictionary) -> float:
	var z: Variant = gs.get("zoom")
	return float(z) if z else 1.0


static func cam_max_for(gs: Dictionary) -> float:
	return World.WORLD_W - World.CW / zoom_of(gs)


static func clamp_cam(gs: Dictionary, x: float) -> float:
	return clampf(x, 0.0, cam_max_for(gs))


## Zoom keeping the battlefield spot under anchor_x (screen) in place.
static func set_zoom(gs: Dictionary, z: float, anchor_x: float = World.CW / 2.0) -> void:
	var z0 := zoom_of(gs)
	var z1 := clampf(z, World.ZOOM_MIN, World.ZOOM_MAX)
	if absf(z1 - z0) < 1e-3:
		return
	var world_x := float(gs.get("cameraX", 0.0)) + anchor_x / z0
	gs["zoom"] = z1
	gs["cameraX"] = clamp_cam(gs, world_x - anchor_x / z1)


## Screen point -> world point under the current camera and zoom.
static func screen_to_world(gs: Dictionary, p: Vector2) -> Vector2:
	var z := zoom_of(gs)
	return Vector2(p.x / z + float(gs.get("cameraX", 0.0)), World.ZOOM_FY + (p.y - World.ZOOM_FY) / z)


## World -> screen transform of the siege view.
static func view_xform(gs: Dictionary) -> Transform2D:
	var z := zoom_of(gs)
	return Transform2D(Vector2(z, 0), Vector2(0, z), Vector2(-float(gs.get("cameraX", 0.0)) * z, World.ZOOM_FY * (1.0 - z)))


## Composition of the upcoming wave for the command-center intel line
## (waveIntel): {human, boss (name or ""), parts: [[count, label], ...]}.
static func wave_intel(n: int, mod: Variant = null, foes: float = 1.0) -> Dictionary:
	return Rng.aside(_wave_intel.bind(n, mod, foes))


static func _wave_intel(n: int, mod: Variant, foes: float) -> Dictionary:
	if DHumans.is_human_wave_number(n):
		var q := Ent.mk_human_wave(n, foes)
		var g := q.filter(func(x: Dictionary) -> bool: return x["type"] == "gunman").size()
		return {human = true, boss = "", parts = [[q.size() - g, "knifemen"], [g, "gunmen"]]}
	var q2 := Ent.mk_wave(n, mod, foes).filter(func(x: Dictionary) -> bool: return not x.get("boss", false))
	var c := func(t: String) -> int: return q2.filter(func(x: Dictionary) -> bool: return x["type"] == t).size()
	return {human = false, boss = DWaveMods.boss_name(n) if DWaveMods.is_boss_wave(n, int(DDifficulty.BALANCE["maxWaves"])) else "",
		parts = [[c.call("walker"), "walkers"], [c.call("runner"), "runners"], [c.call("climber"), "climbers"], [c.call("digger"), "diggers"], [c.call("bomber"), "bombers"], [c.call("spitter"), "spitters"], [c.call("tank"), "tanks"], [c.call("brute"), "brutes"]]}
