class_name MissionExtras
## Extra mission layers rolled on top of the base sortie (port of
## src/update/missionExtras.js):
##
##   Conditions (dest.cond, shown on the destination card)
##     night     — dark streets: the dead wake at ~65% of the usual range,
##                 so a careful squad can slip past, but you see less.
##     horde     — +60% dead on the map, loot worth +50%.
##     scavenged — picked over: 30% fewer dead, loot worth 40% less.
##
##   Side objectives (dest.side, optional bonus)
##     cache — a locked military cache. Stand next to it to crack it
##             (5 s, progress kept); the noise draws a pack.
##     nest  — a pulsing nest that keeps birthing walkers while the
##             party is near. Shoot it down for salvage.
##     sos   — a survivor radios for help; reach them before the clock
##             runs out or they're lost.
##
##   Dynamic event (reach missions, MED/HIGH): a car alarm goes off when
##   the lead walks past it, pulling dead in from both sides.

const MGY := Depth.MGY
## Leaving at night by choice: more dead, and more to bring home.
const NIGHT_DEAD := 0.25
const NIGHT_LOOT := 1.25
## A bombing run: the time to be out, on top of the walk there and back.
const STRIKE_MS := 75000.0
const SHELL_MS := 1300.0
## Things that wait while the party is in a room (Rooms).
const CLOCKED := ["sos", "drop"]


static func mz(type: String, x: float, activated: bool, extra: Dictionary = {}) -> Dictionary:
	var z: Dictionary = DZombies.ZTP[type]
	var id := Rng.uid()
	var d := Depth.any_depth()
	var e := {
		id = id, type = type, z = z, x = x, depth = d, hp = float(z["hp"]), maxHp = float(z["hp"]),
		spd = float(z["spd"]) * (0.85 + Rng.rand() * 0.3),
		state = "walk" if activated else "idle", facing = -1,
		walkPhase = Rng.rand() * PI * 2,
		atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0, lane = 0,
		activated = activated,
	}
	e.merge(extra, true)
	return e


## Spawn an already-awake pack (counts toward the goal kill-ratio).
static func pack(m: Dictionary, xs: Array, types: Array) -> void:
	for i in xs.size():
		var t: String = types[i % types.size()]
		var extra := {_spitDmg = m["_spitDmgScaled"], _spitRate = m["_spitRateScaled"]} if t == "spitter" else {}
		m["zombies"].append(mz(t, maxf(30.0, minf(SortieWorld.W - 30, float(xs[i]))), true, extra))
		m["activatedCount"] = int(m["activatedCount"]) + 1


## Called at the end of mk_mission.
static func setup_mission_extras(m: Dictionary, dest: Dictionary, wave: int) -> void:
	if dest.get("_vaccineSegment") != null:
		return
	var W := SortieWorld.W
	var cond: Variant = dest.get("cond")
	var side: Variant = dest.get("side")
	m["cond"] = cond
	# Left after dark by choice (the loadout), or the place is dark today.
	var by_choice: bool = dest.get("night", false) and cond != "night"
	m["dark"] = cond == "night" or by_choice
	if by_choice:
		m["sneak"] = true
	# Conditions are fair trades, not free bonuses (value per unit of risk
	# stays put): night = stealthier but the dead that do wake are runners;
	# horde = more dead, proportionally more loot; picked over = the reverse.
	if m["dark"]:
		m["activationMul"] = 0.65
		var rz: Dictionary = DZombies.ZTP["runner"]
		for z: Dictionary in m["zombies"]:
			if z["type"] == "walker" and Rng.rand() < 0.3:
				z["type"] = "runner"
				z["z"] = rz
				z["hp"] = float(rz["hp"])
				z["maxHp"] = float(rz["hp"])
				z["spd"] = float(rz["spd"]) * (0.85 + Rng.rand() * 0.3)
	if cond == "horde" or by_choice:
		var n := 0
		for z: Dictionary in m["zombies"]:
			if z["type"] != "brute":
				n += 1
		var extra := ceili(n * ((0.6 if cond == "horde" else 0.0) + (NIGHT_DEAD if by_choice else 0.0)))
		for i in extra:
			var t := "walker" if Rng.rand() < 0.7 else "runner"
			m["zombies"].append(mz(t, 400 + Rng.rand() * (W - 700), false))
	if cond == "scavenged":
		var n := 0
		for z: Dictionary in m["zombies"]:
			if z["type"] != "brute":
				n += 1
		var drop := int(floor(n * 0.4))
		for i in drop:
			var zs: Array = m["zombies"]
			for k in zs.size():
				if zs[k]["type"] != "brute" and not zs[k]["activated"]:
					zs.remove_at(k)
					break
	var loot_mul := 1.6 if cond == "horde" else 0.6 if cond == "scavenged" else 1.4 if cond == "strike" else 1.0
	if by_choice:
		loot_mul *= NIGHT_LOOT
	if cond == "strike":
		m["strike"] = {ms = STRIKE_MS + W / 150.0 * 1500.0, left = 0.0, next = 0.0, shells = []}
		m["strike"]["left"] = m["strike"]["ms"]
	if loot_mul != 1.0:
		for p: Dictionary in m["pickups"]:
			if (p["value"] is int or p["value"] is float) and p["type"] != "civilian" and p["type"] != "lostSoldier" and p["type"] != "vaccine":
				p["value"] = maxi(1, int(Js.rnd(float(p["value"]) * loot_mul)))

	if side == "cache":
		m["side"] = {type = "cache", x = Js.rnd(W * (0.5 + Rng.rand() * 0.22)), depth = 8.0, progress = 0.0, state = "active"}
	elif side == "nest":
		var hp := 300.0 + wave * 12
		var nx := Js.rnd(W * (0.55 + Rng.rand() * 0.25))
		m["side"] = {type = "nest", x = nx, depth = Depth.any_depth(14, Depth.BAND - 24), hp = hp, maxHp = hp, nextSpawn = 0.0, spawned = 0, state = "active"}
	elif side == "sos":
		var x := Js.rnd(W * (0.55 + Rng.rand() * 0.2))
		var r := {id = Rng.uid(), name = "SOS-%d" % Rng.rng(10, 99), x = x, depth = Depth.any_depth(), hp = 30.0, maxHp = 30.0, facing = -1, state = "idle", hurtTimer = 0.0, walkPhase = 0.0, sos = true}
		m["rescuables"].append(r)
		m["side"] = {type = "sos", x = x, rid = r["id"], timeLimit = 80000.0 if dest.get("risk") == "HIGH" else 70000.0, state = "active"}

	elif side == "drop":
		var r := Rng.Mulberry.new(int(W) * 31 + wave * 977 + int(dest.get("visits", 0)))
		var x := Js.rnd(W * (0.5 + r.next() * 0.25))
		m["side"] = {type = "drop", x = x, depth = 10.0 + r.next() * (Depth.BAND - 24), timeLimit = 45000.0 + x / 150.0 * 2200.0, state = "active"}

	# Explore streets: no objective behind a barricade (the SOS timer
	# or the nest would be unreachable until the door is forced).
	var sd: Variant = m.get("side")
	if sd is Dictionary and m.get("segs") is Array:
		var sg: Variant = CityMission.seg_at(m, float(sd["x"]))
		if sg != null and sg["locked"]:
			var nx: Variant = CityMission.street_spot(m, float(sd["x"]))
			if nx != null:
				sd["x"] = float(nx)
				if sd["type"] == "sos":
					for q: Dictionary in m["rescuables"]:
						if q["id"] == sd["rid"]:
							q["x"] = float(nx)
							break

	if m.get("objective") != "defend" and dest.get("risk") != "LOW" and Rng.rand() < 0.38:
		var x: Variant = Js.rnd(W * (0.36 + Rng.rand() * 0.22))
		var enc: Variant = m.get("encounter")
		if enc is Dictionary and absf(float(enc["x"]) - float(x)) < 260:
			x = minf(W - 400, float(enc["x"]) + 320)
		# Explore streets: the car stays outside, in a gap between buildings.
		if m.get("segs") is Array:
			x = CityMission.street_spot(m, float(x))
		# Parked at a depth: it's cover too (depth.gd cover_stops).
		if x != null:
			m["alarm"] = {x = float(x), depth = Depth.any_depth(18, Depth.BAND - 12), triggered = false}


## Bullet vs nest. Returns true when the bullet was consumed.
static func bullet_hits_side(m: Dictionary, b: Dictionary, now: float) -> bool:
	var sd: Variant = m.get("side")
	if not (sd is Dictionary) or sd["type"] != "nest" or sd["state"] != "active" or float(b.get("shooterY", 0.0)) != 0.0:
		return false
	if absf(float(b["x"]) - float(sd["x"])) > 22 or absf(Sortie.f(b, "depth") - Depth.dep(sd)) > 22:
		return false
	sd["hp"] = float(sd["hp"]) - float(b["dmg"])
	sd["hurtAt"] = now
	var drops: Array = []
	for i in 4:
		drops.append({x = 0.0, y = 0.0, vx = (Rng.rand() - 0.5) * 3, vy = -Rng.rand() * 2, r = 1.5 + Rng.rand() * 2})
	m["effects"].append({type = "blood", x = b["x"], y = b["y"], drops = drops, at = now, dur = 500.0})
	m["soundQ"].append({t = "hit", now = now, zt = "spitter", dmg = b["dmg"], x = b["x"]})
	if float(sd["hp"]) <= 0:
		sd["state"] = "done"
		sd["endedAt"] = now
		var k := DRewards.wave_mul(int(m.get("wave", 1))) * float(m.get("valueMul", 1.0))
		var mats := int(Js.rnd(12 * k))
		var meds := int(Js.rnd(5 * k))
		var c: Dictionary = m["collected"]
		c["materials"] = int(c["materials"]) + mats
		c["medicine"] = int(c["medicine"]) + meds
		m["soundQ"].append({t = "explosion", x = sd["x"]})
		Moves.add_shake(m, 4)
		m["effects"].append({type = "txt", x = sd["x"], y = MGY - 110 + Depth.dep(sd), v = I18n.t("NEST DESTROYED  +{m} 🔧 +{d} 💊", {m = mats, d = meds}), col = "#ffcc44", at = now, dur = 2400.0})
		Radio.push_radio(m, "kill", {line = "Nest is burning!", speaker = m["soldier"], cooldown = 0.0})
	return true


static func _near(party: Array, sd: Dictionary, x: float, r: float, rd: float = INF) -> Variant:
	for p: Dictionary in party:
		if absf(float(p["x"]) - x) < r and absf(Depth.sy(p)) < 18 and Depth.d_gap(p, sd) < rd:
			return p
	return null


static func tick_mission_extras(m: Dictionary, now: float, dt: float, party: Array) -> void:
	var lead: Dictionary = m["soldier"]
	var elapsed := now - float(m["startedAt"] if m.get("startedAt") else now)
	var al: Variant = m.get("alarm")
	if al is Dictionary and not al["triggered"] and float(lead["x"]) >= float(al["x"]) - 10:
		al["triggered"] = true
		al["at"] = now
		m["soundQ"].append({t = "siren"})
		Radio.push_radio(m, "baseHit", {line = "Car alarm! Here they come!", urgent = true, speaker = lead, cooldown = 0.0})
		m["effects"].append({type = "txt", x = al["x"], y = MGY - 120 + Depth.dep(al), v = I18n.t("🚨 CAR ALARM"), col = "#ff9944", at = now, dur = 2200.0})
		var n := 3 + int(floor(Rng.rand() * 3)) + (1 if m["dest"].get("risk") == "HIGH" else 0)
		var xs: Array = []
		for i in ceili(n / 2.0):
			xs.append(float(al["x"]) + 420 + i * 40)
		for i in int(floor(n / 2.0)):
			xs.append(float(al["x"]) - 420 - i * 40)
		pack(m, xs, ["runner", "walker", "runner"])

	_tick_strike(m, now, dt)
	var sd: Variant = m.get("side")
	if not (sd is Dictionary) or sd["state"] != "active":
		return
	if sd["type"] == "drop":
		_tick_drop(m, sd, now, elapsed, party)
	elif sd["type"] == "cache":
		var p: Variant = _near(party, sd, float(sd["x"]), 34, Depth.SEARCH_DEPTH)
		if p != null:
			if float(sd["progress"]) == 0.0:
				Radio.push_radio(m, "deploy", {line = "Cracking the cache. Cover me!", speaker = p, cooldown = 0.0})
				var sx := float(sd["x"])
				pack(m, [sx + 380, sx + 430, sx - 400], ["walker", "runner", "walker"])
			sd["progress"] = minf(1.0, float(sd["progress"]) + dt / 5000.0)
			if floor(now / 380.0) != floor((now - dt) / 380.0):
				m["soundQ"].append({t = "reload", w = "pistol", dur = 300})
			if float(sd["progress"]) >= 1:
				sd["state"] = "done"
				sd["endedAt"] = now
				var c: Dictionary = m["collected"]
				var k := DRewards.wave_mul(int(m.get("wave", 1))) * float(m.get("valueMul", 1.0))
				var got := {ammo = int(Js.rnd(36 * k)), sniperAmmo = int(Js.rnd(4 * k)), turretAmmo = int(Js.rnd(24 * k)), medicine = int(Js.rnd(5 * k))}
				for t: String in got:
					c[t] = int(c[t]) + int(got[t])
				# A military cache sometimes holds a rifle.
				if Rng.rand() < 0.35:
					var item := {kind = "gun", w = "ak" if Rng.rand() < 0.5 else "hunting"}
					if not (c.get("gear") is Array):
						c["gear"] = []
					c["gear"].append(item)
					m["effects"].append({type = "txt", x = sd["x"], y = MGY - 124 + Depth.dep(sd), v = "🔫 %s!" % I18n.t(Sortie.gear_name(item)).to_upper(), col = "#ffd54a", at = now, dur = 2600.0})
				m["soundQ"].append({t = "pickup", x = sd["x"]})
				m["effects"].append({type = "txt", x = sd["x"], y = MGY - 100 + Depth.dep(sd), v = I18n.t("CACHE OPEN  +{a} 🔫 +{s} 🎯 +{tu} 🟠 +{m} 💊", {a = got["ammo"], s = got["sniperAmmo"], tu = got["turretAmmo"], m = got["medicine"]}), col = "#ffd54a", at = now, dur = 2600.0})
	elif sd["type"] == "nest":
		if _near(party, sd, float(sd["x"]), 650) != null and now >= float(sd["nextSpawn"]):
			var alive := 0
			for z: Dictionary in m["zombies"]:
				if z.get("_fromNest", false) and z["state"] != "dead":
					alive += 1
			if alive < 4:
				m["zombies"].append(mz("walker", float(sd["x"]) + 10, true, {_fromNest = true, depth = Depth.dep(sd)}))
				m["activatedCount"] = int(m["activatedCount"]) + 1
				sd["spawned"] = int(sd["spawned"]) + 1
				m["soundQ"].append({t = "groan", now = now, zt = "walker", x = sd["x"]})
			sd["nextSpawn"] = now + 6500
	elif sd["type"] == "sos":
		var r: Variant = null
		for q: Dictionary in m["rescuables"]:
			if q["id"] == sd["rid"]:
				r = q
				break
		if r == null or float(r["hp"]) <= 0 or r["state"] == "dead":
			sd["state"] = "failed"
			sd["endedAt"] = now
			return
		if r["state"] == "following":
			sd["state"] = "done"
			sd["endedAt"] = now
			Radio.push_radio(m, "kill", {line = "Got the survivor! Get them to the exit!", speaker = lead, cooldown = 0.0})
		elif elapsed > float(sd["timeLimit"]):
			r["hp"] = 0.0
			r["state"] = "dead"
			sd["state"] = "failed"
			sd["endedAt"] = now
			m["effects"].append({type = "txt", x = r["x"], y = MGY - 90 + Depth.dep(r), v = I18n.t("SOS SIGNAL LOST"), col = "#ee5544", at = now, dur = 2400.0})
			Radio.push_radio(m, "hurt", {line = "SOS went quiet... we were too late.", speaker = lead, cooldown = 0.0})


## The crate under its parachute: whoever gets there first has it.
static func _tick_drop(m: Dictionary, sd: Dictionary, now: float, elapsed: float, party: Array) -> void:
	if m.get("room") != null:
		return
	var p: Variant = _near(party, sd, float(sd["x"]), 30, Depth.SEARCH_DEPTH)
	if p != null:
		sd["state"] = "done"
		sd["endedAt"] = now
		var c: Dictionary = m["collected"]
		var k := DRewards.wave_mul(int(m.get("wave", 1))) * float(m.get("valueMul", 1.0))
		var got := {ammo = int(Js.rnd(40 * k)), medicine = int(Js.rnd(6 * k)), turretAmmo = int(Js.rnd(18 * k))}
		for t: String in got:
			c[t] = int(c[t]) + int(got[t])
		Moves.give_nade(m, float(sd["x"]), now, Depth.dep(sd))
		m["soundQ"].append({t = "pickup", x = sd["x"]})
		m["effects"].append({type = "txt", x = sd["x"], y = MGY - 100 + Depth.dep(sd), v = I18n.t("CRATE OPEN  +{a} 🔫 +{m} 💊 +{tu} 🟠", {a = got["ammo"], m = got["medicine"], tu = got["turretAmmo"]}), col = "#ffd54a", at = now, dur = 2600.0})
	elif elapsed > float(sd["timeLimit"]):
		sd["state"] = "failed"
		sd["endedAt"] = now
		m["effects"].append({type = "txt", x = sd["x"], y = MGY - 90 + Depth.dep(sd), v = I18n.t("SOMEBODY TOOK THE CRATE"), col = "#ee5544", at = now, dur = 2400.0})


## The planes are on time, whatever the party is doing: once the clock is
## out, shells fall around the man in front until he leaves the street.
static func _tick_strike(m: Dictionary, now: float, dt: float) -> void:
	var st: Variant = m.get("strike")
	if not (st is Dictionary) or m["state"] != "active":
		return
	var was := float(st["left"])
	st["left"] = was - dt
	var lead: Dictionary = m["soldier"]
	for at: float in [30000.0, 10000.0]:
		if was > at and float(st["left"]) <= at:
			m["soundQ"].append({t = "siren"})
			Radio.push_radio(m, "baseHit", {line = "Thirty seconds to the bombs. Get to the van!" if at > 2e4 else "Ten seconds. Run!", urgent = true, from = "hale", cooldown = 0.0})
	if float(st["left"]) > 0:
		return
	if now >= float(st["next"]) and m.get("room") == null:
		var r := Rng.Mulberry.new(int(now))
		st["next"] = now + 520.0 + r.next() * 500.0
		st["shells"].append({x = float(lead["x"]) + (r.next() - 0.42) * 460.0, depth = r.next() * Depth.BAND, at = now})
	for i in range((st["shells"] as Array).size() - 1, -1, -1):
		var sh: Dictionary = st["shells"][i]
		if now - float(sh["at"]) >= SHELL_MS:
			st["shells"].remove_at(i)
			if m.get("room") == null:
				Moves.blast(m, float(sh["x"]), MGY + float(sh["depth"]) - 6, float(sh["depth"]), now, null)


## Seconds before the bombs, null when none are coming.
static func strike_left(m: Dictionary) -> Variant:
	var st: Variant = m.get("strike")
	return maxi(0, ceili(float(st["left"]) / 1000.0)) if st is Dictionary else null


static func sos_left(m: Dictionary, now: float) -> Variant:
	var sd: Variant = m.get("side")
	if sd is Dictionary and CLOCKED.has(sd["type"]) and sd["state"] == "active":
		var st := float(m["startedAt"]) if m.get("startedAt") else now
		return maxi(0, ceili((float(sd["timeLimit"]) - (now - st)) / 1000.0))
	return null
