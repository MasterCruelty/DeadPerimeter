class_name Moves
## Sortie moveset for the lead soldier (port of src/update/moves.js), on
## top of walk / jump / fire:
##
##   Shift  dodge roll: a short dash with invulnerability frames,
##          costs stamina, has a cooldown. Rolls across the depth band
##          too (W/S held), diagonally with A/D.
##   G      frag grenade: thrown in an arc (W/S throw it toward the
##          back / the front of the band), bounces, goes off after a
##          fuse. Radius damage to the dead, hostile survivors and (at
##          a reduced rate) the squad. Loud: it wakes everything around.
##   R      manual reload. Rounds left in the old magazine are kept
##          loose and repacked into a spare once there are enough.
##   Q      swap between the gun and the melee weapon. Holstered, fire
##          swings the melee weapon and the auto-melee takes over.
##   X      move quietly (stealth.gd).
##   F      melee swing on demand (the automatic one when the gun is
##          dry stays).
##
## Plus the hit-feel timers the frame loop applies (juice_step):
## hitstop on melee hits and kills, slow motion when a Brute, Col.
## Voss or the lead goes down, and screen shake per weapon / blast.

const ROLL_MS := 320.0
const ROLL_CD := 650.0
const ROLL_COST := 22.0
const NADE_START := 2
const NADE_MAX := 4
const NADE_FUSE := 1450.0
const NADE_R := 95.0
const NADE_DMG := 140.0
const NADE_GRAV := 0.32
const THROW_CD := 650.0
const MELEE_REACH := 54.0
const MGY := Depth.MGY

## Reduced motion: no screen shake (the browser's prefers-reduced-motion
## on the web; the screen sets it).
static var reduce_motion: bool = false


static func dodging(p: Variant) -> bool:
	return p is Dictionary and Sortie.f(p, "rollT") > 0


static func nades_of(m: Dictionary) -> int:
	return int(m["grenades"]) if m.get("grenades") != null else NADE_START


# ── Juice ──────────────────────────────────────────────────────────

static func _juice(m: Dictionary) -> Dictionary:
	if not (m.get("juice") is Dictionary):
		m["juice"] = {stop = 0.0, slow = 1.0, shake = 0.0}
	return m["juice"]


static func hitstop(m: Dictionary, ms: float) -> void:
	var j := _juice(m)
	j["stop"] = maxf(float(j["stop"]), ms)


static func slowmo(m: Dictionary, k: float = 0.3) -> void:
	var j := _juice(m)
	j["slow"] = minf(float(j["slow"]), k)


static func add_shake(m: Dictionary, v: float) -> void:
	var j := _juice(m)
	j["shake"] = minf(9.0, float(j["shake"]) + v)


## Real frame time in, simulation time out: 0 while a hitstop holds,
## scaled down during slow motion (recovers to full speed in ~0.8 s).
## m._ts is the same scale for the per-frame bullet step.
static func juice_step(m: Dictionary, dt: float) -> float:
	var j := _juice(m)
	j["shake"] = maxf(0.0, float(j["shake"]) - dt * 0.026)
	if float(j["stop"]) > 0:
		j["stop"] = float(j["stop"]) - dt
		m["_ts"] = 0.0
		return 0.0
	j["slow"] = minf(1.0, float(j["slow"]) + dt * 0.0009)
	m["_ts"] = j["slow"]
	return dt * float(j["slow"])


## Screen-space offset for the world layer. Half the shake value, so
## the strongest blast moves the picture by ~4 px; none at all when
## reduced motion is asked for.
static func shake_offset(m: Dictionary) -> Vector2:
	var a := float(m["juice"]["shake"]) if m.get("juice") is Dictionary else 0.0
	if a <= 0.05 or reduce_motion:
		return Vector2.ZERO
	return Vector2(Js.rnd((randf() - 0.5) * a), Js.rnd((randf() - 0.5) * a * 0.7))


## Recoil shake for the lead's shot, by weapon class.
static func kick(m: Dictionary, w: String) -> void:
	var b := DWeapons.wbase(w)
	add_shake(m, 3.2 if b == "shotgun" else 2.6 if b == "sniper" else (1.5 if float(DWeapons.WPN[w]["dmg"]) >= 30 else 0.9) if b == "rifle" else 0.6)


## Called by the frame loop after each update: reacts to what the
## update did (kills, a Brute / Voss / the lead going down).
static func juice_watch(m: Dictionary) -> void:
	var k := int(m.get("killedCount", 0))
	if m.get("_jKills") != null and k > int(m["_jKills"]):
		hitstop(m, 34)
	m["_jKills"] = k
	for z: Dictionary in m["zombies"]:
		if z["type"] == "brute" and z["state"] == "dead" and not z.get("_jDone", false):
			z["_jDone"] = true
			slowmo(m, 0.3)
			add_shake(m, 6)
	for h: Dictionary in m.get("humans", []):
		if h.get("colonel", false) and h["state"] == "dead" and not h.get("_jDone", false):
			h["_jDone"] = true
			slowmo(m, 0.3)
			add_shake(m, 5)
	var lead: Variant = m.get("_jLead")
	if lead is Dictionary and (float(lead["hp"]) <= 0 or lead["state"] == "dead") and not lead.get("_jDone", false):
		lead["_jDone"] = true
		slowmo(m, 0.35)
		add_shake(m, 5)
	m["_jLead"] = m["soldier"]


# ── Roll ───────────────────────────────────────────────────────────

## Movement half of the roll, called from the lead movement block.
## Returns true while rolling (normal walking is skipped then).
static func roll_step(m: Dictionary, s: Dictionary, dt: float) -> bool:
	if not dodging(s):
		return false
	s["rollT"] = maxf(0.0, float(s["rollT"]) - dt)
	var v := 0.36 * dt * (1.0 if float(s["rollT"]) > ROLL_MS * 0.25 else 0.5)
	var rdir := Sortie.f(s, "rollDir")
	var rdd := Sortie.f(s, "rollDirD")
	# Diagonal rolls cover a bit less of each axis.
	var k := 0.75 if rdir != 0 and rdd != 0 else 1.0
	s["x"] = float(s["x"]) + rdir * v * k
	if rdd != 0 and not Depth.aloft(s):
		var prev := Depth.dep(s)
		s["depth"] = prev + rdd * v * k * Depth.DEPTH_SPD
		Depth.clamp_depth(m, s)
		Depth.hold_fork(m, s, prev)
	if rdir != 0:
		s["facing"] = int(rdir)
	return true


static func _on_surface(s: Dictionary) -> bool:
	return Depth.jy(s) == 0.0 and Sortie.f(s, "vy") == 0.0


static func _try_roll(m: Dictionary, s: Dictionary, now: float) -> void:
	if dodging(s) or Sortie.f(s, "rollCd") > 0 or s.get("climbing") != null or not _on_surface(s) or s["state"] == "knife":
		return
	if not Ent.spend_stam(s, ROLL_COST):
		_note(m, s, now, I18n.t("TOO WINDED"), "#ffaa33")
		return
	# W/S roll across the band (alone: straight in depth; with A/D:
	# diagonally). Up on a floor it's along the floor only.
	s["rollDirD"] = 0 if Depth.aloft(s) else 1 if m.get("inputDown", false) else -1 if m.get("inputUp", false) else 0
	var f := int(s["facing"]) if s.get("facing") else 1
	s["rollDir"] = 1 if m.get("inputRight", false) else -1 if m.get("inputLeft", false) else 0 if int(s["rollDirD"]) != 0 else f
	s["rollT"] = ROLL_MS
	s["rollCd"] = ROLL_MS + ROLL_CD
	s["rollAt"] = now
	if s["state"] == "shoot" or s["state"] == "walk":
		s["state"] = "idle"
	m["soundQ"].append({t = "roll", x = s["x"]})


# ── Grenades ───────────────────────────────────────────────────────

static func _throw_nade(m: Dictionary, s: Dictionary, now: float) -> void:
	if dodging(s) or s.get("climbing") != null or Sortie.f(s, "throwCd") > 0:
		return
	if nades_of(m) <= 0:
		_note(m, s, now, I18n.t("NO GRENADES"), "#cc3333")
		return
	m["grenades"] = nades_of(m) - 1
	s["throwCd"] = THROW_CD
	s["throwAt"] = now
	var moving: bool = m.get("inputLeft", false) or m.get("inputRight", false)
	# W/S lob it toward the back / the front of the band.
	var vd := 0.0 if Depth.aloft(s) else -1.1 if m.get("inputUp", false) else 1.1 if m.get("inputDown", false) else 0.0
	if not (m.get("nades") is Array):
		m["nades"] = []
	var fc := float(s["facing"])
	m["nades"].append({
		id = Rng.uid(), x = float(s["x"]) + fc * 10, y = MGY + Depth.dep(s) - 44 + Depth.sy(s) + Depth.jy(s),
		depth = Depth.dep(s), vd = vd,
		vx = fc * (5.8 if moving else 4.9) * (0.8 if vd != 0 else 1.0), vy = -4.7, at = now, src = s, spin = 0.0,
	})
	m["soundQ"].append({t = "pin", x = s["x"]})
	Radio.push_radio(m, "kill", {line = "Frag out!", speaker = s, cooldown = 2500.0})


## A grenade keeps its depth (g.depth, drifting with g.vd); g.y is its
## screen height, so a change of depth moves it on screen as well.
static func _step_nades(m: Dictionary, now: float, dt: float) -> void:
	var f := dt / 16.0
	var band := Depth.band_of(m)
	var W := SortieWorld.W
	var keep: Array = []
	for g: Dictionary in m.get("nades", []) if m.get("nades") is Array else []:
		var ox := float(g["x"])
		var oy := float(g["y"])
		if g.get("depth") == null:
			g["depth"] = 0.0
			g["vd"] = 0.0
		g["vy"] = float(g["vy"]) + NADE_GRAV * f
		g["x"] = float(g["x"]) + float(g["vx"]) * f
		g["y"] = float(g["y"]) + float(g["vy"]) * f
		if float(g["vd"]) != 0.0:
			# The band's edges throw it back.
			var nd := float(g["depth"]) + float(g["vd"]) * f
			if nd < 0 or nd > band:
				g["vd"] = float(g["vd"]) * -0.35
				nd = maxf(0.0, minf(band, nd))
			g["y"] = float(g["y"]) + nd - float(g["depth"])
			g["depth"] = nd
		g["spin"] = float(g["spin"]) + float(g["vx"]) * 0.12 * f
		# A standing barricade or the map edge throws it back.
		if CityMission.barricade_between(m, ox, float(g["x"])) or float(g["x"]) < 8 or float(g["x"]) > W - 8:
			g["x"] = ox
			g["vx"] = float(g["vx"]) * -0.35
		# Land on a floor / ledge on the way down (they stand against the
		# back wall), or on the street at its depth.
		var ground := MGY + float(g["depth"]) - 6
		var floor_y := ground
		if float(g["vy"]) > 0 and float(g["depth"]) <= Depth.LEDGE_REACH:
			for p: Dictionary in m.get("platforms", []) if m.get("platforms") is Array else []:
				if float(g["x"]) >= float(p["x"]) and float(g["x"]) <= float(p["x"]) + float(p["w"]) and oy <= float(p["y"]) - 6 and float(g["y"]) >= float(p["y"]) - 6:
					floor_y = float(p["y"]) - 6
					g["depth"] = 0.0
					g["vd"] = 0.0
					break
		if float(g["y"]) >= floor_y:
			g["y"] = floor_y
			if absf(float(g["vy"])) > 1.2:
				m["soundQ"].append({t = "clink", x = g["x"]})
			g["vy"] = -float(g["vy"]) * 0.33 if absf(float(g["vy"])) > 1.2 else 0.0
			g["vx"] = float(g["vx"]) * 0.55
			g["vd"] = float(g["vd"]) * 0.55
		if float(g["vy"]) == 0.0:
			g["vx"] = float(g["vx"]) * pow(0.86, f)
			g["vd"] = float(g["vd"]) * pow(0.86, f)
			# Rolled off a ledge.
			if float(g["y"]) < ground - 1:
				var on := false
				for p: Dictionary in m.get("platforms", []) if m.get("platforms") is Array else []:
					if float(g["x"]) >= float(p["x"]) and float(g["x"]) <= float(p["x"]) + float(p["w"]) and absf(float(p["y"]) - 6 - float(g["y"])) < 2:
						on = true
						break
				if not on:
					g["vy"] = 0.5
		if now - float(g["at"]) >= NADE_FUSE:
			blast(m, float(g["x"]), float(g["y"]), float(g["depth"]), now, g.get("src"))
			continue
		keep.append(g)
	m["nades"] = keep


## Radius damage + knockback + noise around (x, y) at depth d: the
## distance counts the depth gap (weighted: the band is shallow) and
## the height gap (a floor above or below).
static func blast(m: Dictionary, x: float, y: float, d: float, now: float, src: Variant) -> void:
	Stealth.loud(m, now)
	var R := NADE_R
	var W := SortieWorld.W
	var lvl := y + 6 - (MGY + d)                 # 0 on the street, < 0 on a floor
	var fall := func(p: Dictionary) -> float:
		var dist := Vector3(float(p["x"]) - x, (Depth.sy(p) + Depth.jy(p) - 24 - lvl) * 1.3, (Depth.dep(p) - d) * 1.5).length()
		return 0.0 if dist > R else 1.0 - 0.6 * (dist / R)
	# A locked barricade takes the blast for whatever is behind it.
	var shielded := func(e: Dictionary) -> bool: return CityMission.barricade_between(m, x, float(e["x"]))
	m["soundQ"].append({t = "grenade", x = x})
	m["effects"].append({type = "blast", x = x, y = y, r = R, at = now, dur = 720.0, seed = Rng.rand() * 1000})
	var lead: Dictionary = m["soldier"]
	var ld := absf(float(lead["x"]) - x)
	add_shake(m, 7 * (1 - ld / 900) if ld < 700 else 0.0)

	var credit := func() -> void:
		m["killedCount"] = int(m["killedCount"]) + 1
		if src is Dictionary:
			src["_kills"] = int(src.get("_kills", 0)) + 1
	for z: Dictionary in m["zombies"]:
		if z["state"] == "dead":
			continue
		var k: float = 0.0 if shielded.call(z) else fall.call(z)
		if k <= 0:
			continue
		var dmg := int(Js.rnd(NADE_DMG * k))
		z["hp"] = float(z["hp"]) - dmg
		z["hurtTimer"] = 260.0
		z["atkTimer"] = 0.0
		if not z["activated"]:
			z["activated"] = true
			m["activatedCount"] = int(m["activatedCount"]) + 1
		var sgn := signf(float(z["x"]) - x)
		if sgn == 0:
			sgn = 1.0
		z["x"] = maxf(20.0, minf(W - 20, float(z["x"]) + sgn * (6.0 if z["type"] == "brute" else 26.0) * k))
		m["effects"].append({type = "txt", x = z["x"], y = MGY - 60 + Depth.dep(z) + Depth.sy(z), v = "-%d" % dmg, col = "#ffaa33", at = now, dur = 700.0})
		if float(z["hp"]) <= 0:
			z["hp"] = 0.0
			z["state"] = "dead"
			z["deadAt"] = now
			Wounds.fell(z, "blast", int(sgn))
			credit.call()
			m["soundQ"].append({t = "zdie", zt = z["type"], x = z["x"]})
			if z["type"] == "brute":
				m["effects"].append({type = "txt", x = z["x"], y = MGY - 110 + Depth.dep(z), v = I18n.t("☠ BRUTE DOWN"), col = "#ffcc44", at = now, dur = 2400.0})
				Radio.push_radio(m, "kill", {line = "Big one is down!", speaker = lead, cooldown = 0.0})
	# The nest side objective burns like a target too.
	var sd: Variant = m.get("side")
	if sd is Dictionary and sd["type"] == "nest" and sd["state"] == "active" and not shielded.call(sd):
		var k: float = fall.call(sd)
		if k > 0:
			MissionExtras.bullet_hits_side(m, {x = sd["x"], y = MGY - 20 + Depth.dep(sd), depth = Depth.dep(sd), dmg = Js.rnd(NADE_DMG * k), shooterY = 0.0}, now)
	for h: Dictionary in m.get("humans", []):
		if h["state"] == "dead" or not h.get("hostile", false):
			continue
		var k: float = 0.0 if shielded.call(h) else fall.call(h)
		if k <= 0:
			continue
		var dmg := int(Js.rnd(NADE_DMG * 0.8 * k))
		h["hp"] = float(h["hp"]) - dmg
		h["hurtTimer"] = 260.0
		h["_hitAt"] = now
		var sgn := signf(float(h["x"]) - x)
		if sgn == 0:
			sgn = 1.0
		h["x"] = maxf(20.0, minf(W - 20, float(h["x"]) + sgn * 18 * k))
		m["effects"].append({type = "txt", x = h["x"], y = MGY - 60 + Depth.dep(h), v = "-%d" % dmg, col = "#ffaa33", at = now, dur = 700.0})
		if float(h["hp"]) <= 0:
			h["hp"] = 0.0
			h["state"] = "dead"
			h["deadAt"] = now
			credit.call()
			m["soundQ"].append({t = "hdie", deep = Sortie.voice_of(h), x = h["x"]})
			if h.get("colonel", false):
				m["effects"].append({type = "txt", x = h["x"], y = MGY - 110 + Depth.dep(h), v = I18n.t("★ COL. VOSS DOWN"), col = "#ffd54a", at = now, dur = 2600.0})
				Radio.push_radio(m, "kill", {line = "The colonel is down! Their line is breaking!", speaker = lead, cooldown = 0.0})
	# Friendly fire: the squad takes a third of it (a roll dodges it).
	var party: Array = [m["soldier"]]
	party.append_array(m.get("followers", []))
	for p: Variant in party:
		if not (p is Dictionary) or float(p["hp"]) <= 0 or p["state"] == "dead" or dodging(p):
			continue
		var k: float = 0.0 if shielded.call(p) else fall.call(p)
		if k <= 0:
			continue
		var dmg := int(Js.rnd(NADE_DMG * 0.33 * k))
		p["hp"] = float(p["hp"]) - dmg
		p["hurtTimer"] = 320.0
		m["effects"].append({type = "txt", x = p["x"], y = MGY - 70 + Depth.dep(p), v = "-%d" % dmg, col = "#ff4400", at = now, dur = 900.0})
		if float(p["hp"]) <= 0:
			p["hp"] = 0.0
			p["state"] = "dead"
			if p["id"] == m["soldier"]["id"]:
				Mission.promote_lead_on_death(m, now)
	# Mines in the blast go off too.
	for h: Dictionary in m.get("hazards", []):
		if h["type"] == "mine" and not h["triggered"] and Vector2(float(h["x"]) - x, (Depth.dep(h) - d) * 1.5).length() < R:
			Mission.detonate_mine(m, h, now)
	# Noise: the dead far around come for it, hostiles on alert.
	for z: Dictionary in m["zombies"]:
		if z["state"] != "dead" and not z["activated"] and absf(float(z["x"]) - x) < 650:
			z["activated"] = true
			m["activatedCount"] = int(m["activatedCount"]) + 1
	for h: Dictionary in m.get("humans", []):
		if h.get("hostile", false) and h["state"] != "dead" and absf(float(h["x"]) - x) < 520:
			Mission.alert_humans(m, h)
	for z: Dictionary in m["zombies"]:
		if z["state"] != "dead" and absf(float(z["x"]) - x) < 650:
			m["soundQ"].append({t = "groan", now = now, zt = "walker", x = x + 300})
			break


# ── Melee on demand ────────────────────────────────────────────────

static func _try_melee(m: Dictionary, s: Dictionary, now: float) -> void:
	if dodging(s) or s.get("climbing") != null or s["state"] == "reload" or Sortie.f(s, "meleeCd") > 0:
		return
	var ms := Ent.melee_stats(s)
	s["meleeCd"] = float(ms["rate"]) * 0.8
	s["knifeTimer"] = 0.0
	s["state"] = "knife"
	s["shootAt"] = now
	var sy := Depth.sy(s) + Depth.jy(s)
	var sx := float(s["x"])
	var fc := float(s["facing"])
	var in_reach := func(e: Dictionary) -> bool:
		return e["state"] != "dead" and float(e["hp"]) > 0 \
			and absf(float(e["x"]) - sx) < MELEE_REACH and (float(e["x"]) - sx) * fc > -12 \
			and absf(Depth.dep(e) - Depth.dep(s)) < Depth.MELEE_DEPTH and absf(Depth.sy(e) - sy) < 24
	var cands: Array = (m["zombies"] as Array).filter(in_reach)
	cands.append_array((m.get("humans", []) as Array).filter(func(h: Dictionary) -> bool: return h.get("hostile", false) and in_reach.call(h)))
	var tgt: Variant = null
	for c: Dictionary in cands:   # stable: the first of the nearest
		if tgt == null or absf(float(c["x"]) - sx) < absf(float(tgt["x"]) - sx):
			tgt = c
	if tgt == null:
		Ent.spend_stam(s, Ent.SWING_COST * 0.5)
		m["soundQ"].append({t = "swish", m = ms["type"], x = s["x"]})
		return
	s["facing"] = 1 if float(tgt["x"]) > sx else -1
	Mission.melee_hit(m, s, tgt, now)
	if tgt["state"] != "dead":
		# Whatever was hit is awake now; survivors call their friends.
		if not tgt.get("type"):
			Mission.alert_humans(m, tgt)
		elif not tgt.get("activated", false):
			tgt["activated"] = true
			m["activatedCount"] = int(m["activatedCount"]) + 1
	tgt["atkTimer"] = 0.0
	if tgt["state"] != "dead":
		tgt["x"] = float(tgt["x"]) + float(s["facing"]) * (2.0 if tgt.get("type") == "brute" else 9.0)
	hitstop(m, 60)
	add_shake(m, 2.2)


# ── Reload / swap ──────────────────────────────────────────────────

static func _reload(m: Dictionary, s: Dictionary, now: float) -> void:
	if dodging(s) or s["state"] == "reload":
		return
	var w: Dictionary = DWeapons.WPN[s["weapon"]]
	if int(s["ammo"]) >= int(s["maxAmmo"]):
		if s.get("knifeReady", false):
			_swap(m, s, now)
		return
	if int(s.get("magsLeft", 0)) <= 0:
		# No full magazines left: load whatever loose rounds there are.
		if int(s.get("_loose", 0)) <= 0:
			_note(m, s, now, I18n.t("NO SPARE MAGS"), "#cc3333")
			return
		var n := mini(int(s["_loose"]), int(s["maxAmmo"]) - int(s["ammo"]))
		s["ammo"] = int(s["ammo"]) + n
		s["_loose"] = int(s["_loose"]) - n
	else:
		s["_loose"] = int(s.get("_loose", 0)) + int(s["ammo"])
		s["ammo"] = int(s["maxAmmo"])
		s["magsLeft"] = int(s["magsLeft"]) - 1
		if int(s["_loose"]) >= int(s["maxAmmo"]):
			s["_loose"] = int(s["_loose"]) - int(s["maxAmmo"])
			s["magsLeft"] = int(s["magsLeft"]) + 1
	s["knifeReady"] = false
	s["state"] = "reload"
	s["reloadStart"] = now
	m["soundQ"].append({t = "reload", w = s["weapon"], dur = float(w["rl"]) * Sortie.f(s, "rlMul", 1.0)})
	Radio.push_radio(m, "reload", {speaker = s})


static func _swap(m: Dictionary, s: Dictionary, now: float) -> void:
	if dodging(s) or s["state"] == "reload":
		return
	if s.get("knifeReady", false):
		if int(s["ammo"]) <= 0 and int(s.get("magsLeft", 0)) <= 0 and int(s.get("_loose", 0)) <= 0:
			_note(m, s, now, I18n.t("NO AMMO"), "#cc3333")
			return
		s["knifeReady"] = false
		if int(s["ammo"]) <= 0:
			_reload(m, s, now)
			return
	else:
		s["knifeReady"] = true
	s["state"] = "idle"
	s["swapAt"] = now
	m["soundQ"].append({t = "swap", x = s["x"]})


## Short status text over the lead, throttled.
static func _note(m: Dictionary, s: Dictionary, now: float, v: String, col: String) -> void:
	if now - Sortie.f(m, "_moveNoteAt", -1e9) < 700:
		return
	m["_moveNoteAt"] = now
	m["effects"].append({type = "txt", x = s["x"], y = MGY - 84 + Depth.dep(s) + Depth.sy(s), v = v, col = col, at = now, dur = 900.0})


## Per-frame tick, called from update_mission after the lead's own
## fire / auto-melee.
static func tick_moves(m: Dictionary, now: float, dt: float) -> void:
	var s: Dictionary = m["soldier"]
	if m.get("grenades") == null:
		m["grenades"] = NADE_START
	# Rooms swap the world: anything still in flight stays behind.
	if not is_same(m.get("_nadeRoom"), m.get("room")):
		m["nades"] = []
		m["_nadeRoom"] = m.get("room")
	s["rollCd"] = maxf(0.0, Sortie.f(s, "rollCd") - dt)
	s["throwCd"] = maxf(0.0, Sortie.f(s, "throwCd") - dt)
	s["meleeCd"] = maxf(0.0, Sortie.f(s, "meleeCd") - dt)
	if float(s["hp"]) > 0 and s["state"] != "dead":
		if m.get("inputRoll", false):
			_try_roll(m, s, now)
		if m.get("inputGrenade", false):
			_throw_nade(m, s, now)
		if m.get("inputReload", false):
			_reload(m, s, now)
		if m.get("inputSwap", false):
			_swap(m, s, now)
		if m.get("inputMelee", false) or (m.get("inputShoot", false) and s.get("knifeReady", false) and int(s["ammo"]) > 0):
			_try_melee(m, s, now)
		if s["state"] == "knife" and now - float(s["shootAt"]) > 300 and int(s["ammo"]) > 0 and not s.get("knifeReady", false):
			s["state"] = "idle"
		if m.get("inputAbility", false) and not Roles.use_on_sortie(m, Roles.sortie_pick(m, now), now):
			_note(m, s, now, I18n.t("NOTHING TO USE NOW"), "#cc9933")
		if m.get("inputSneak", false) and not Stealth.toggle(m, now):
			_note(m, s, now, I18n.t("THEY ARE STILL LISTENING"), "#cc9933")
	m["inputSneak"] = false
	m["inputAbility"] = false
	m["inputRoll"] = false
	m["inputGrenade"] = false
	m["inputReload"] = false
	m["inputSwap"] = false
	m["inputMelee"] = false
	_step_nades(m, now, dt)


## Container search: a small chance of a grenade, better in military
## stock. Rooms place their own grenade pickups (rooms.gd).
const NADE_BOX := {"ammo-crate": 0.3, "gun-rack": 0.3, "evidence-box": 0.22, "locker": 0.18, "crate": 0.14, "container": 0.14}


static func nade_find(m: Dictionary, o: Dictionary, now: float) -> void:
	var p: float = float(NADE_BOX.get(o["type"], 0.04)) * (1.5 if o.get("rich", false) else 1.0)
	if Rng.rand() >= p:
		return
	give_nade(m, float(o["x"]), now, Depth.dep(o))


static func give_nade(m: Dictionary, x: float, now: float, d: float = 0.0) -> bool:
	if nades_of(m) >= NADE_MAX:
		if now - Sortie.f(m, "_nadeFullAt", -1e9) < 1500:
			return false
		m["_nadeFullAt"] = now
		m["effects"].append({type = "txt", x = x, y = MGY - 92 + d, v = I18n.t("💣 GRENADES FULL"), col = "rgba(184,204,170,0.8)", at = now, dur = 1000.0})
		return false
	m["grenades"] = nades_of(m) + 1
	m["soundQ"].append({t = "pickup", x = x})
	m["effects"].append({type = "txt", x = x, y = MGY - 92 + d, v = I18n.t("+1 💣 GRENADE"), col = "#ffd54a", at = now, dur = 1300.0})
	return true
