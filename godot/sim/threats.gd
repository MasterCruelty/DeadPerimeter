class_name Threats
## What asks for an answer in a siege besides aim (data/d_threats.gd):
##
##   climber  z.climb  {k 0..1, t}: going up the wall, then on top of it
##   digger   z.dig    {s: "down" | "under" | "up", t}
##   bomber   z.fuse   ms left before it goes off
##   gs.breaches  [{lane, k 0..1, at}]: holes in the wall. The dead get in
##            through them until a man closes them (s.patch = lane).


static func list(gs: Dictionary) -> Array:
	if not (gs.get("breaches") is Array):
		gs["breaches"] = []
	return gs["breaches"]


static func breach(gs: Dictionary, lane: int) -> Dictionary:
	for b: Dictionary in list(gs):
		if int(b["lane"]) == lane:
			return b
	return {}


static func reset(gs: Dictionary) -> void:
	gs["breaches"] = []
	gs["_breachMark"] = float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))


static func buried(z: Dictionary) -> bool:
	return z.get("dig") is Dictionary and z["dig"]["s"] == "under"


static func climbing(z: Dictionary) -> bool:
	return z.get("climb") is Dictionary


## Height above the road, in pixels.
static func lift(z: Dictionary) -> float:
	return DThreats.TOP * float(z["climb"]["k"]) if climbing(z) else 0.0


## Can somebody at `from_x` shoot at it?
static func in_sight(z: Dictionary, from_x: float) -> bool:
	if climbing(z):
		return from_x < World.WX + DThreats.CLIMB_SHOT
	return float(z["x"]) > World.WX and not buried(z)


## One step of a zombie at its own business. True: the walking and the
## hitting of every zombie wait.
static func tick(gs: Dictionary, z: Dictionary, now: float, dt: float) -> bool:
	match z["type"]:
		"climber": return _climber(gs, z, now, dt)
		"digger": return _digger(gs, z, now, dt)
		"bomber": return _bomber(gs, z, now, dt)
	return false


# ── Climber ────────────────────────────────────────────────────────

static func _climber(gs: Dictionary, z: Dictionary, now: float, dt: float) -> bool:
	if z.get("crawl", false):
		return false
	if not climbing(z):
		z["state"] = "walk"
		z["facing"] = -1
		z["x"] = float(z["x"]) - float(z["spd"]) * dt * Traps.slow(z) * Wounds.pace(z, now) / 16.0
		if float(z["x"]) <= World.WX + 14.0:
			z["x"] = World.WX + 14.0
			z["climb"] = {k = 0.0, t = 0.0}
			_say(gs, "climb", "Climbers on the wall! Somebody get under it!")
		return true
	var c: Dictionary = z["climb"]
	if float(c["k"]) < 1.0:
		c["k"] = minf(1.0, float(c["k"]) + dt / DThreats.CLIMB_MS)
		return true
	z["state"] = "attack"
	var post := {}
	for s: Dictionary in gs["soldiers"]:
		if s.get("onRoof", false) and Siege._alive(s):
			post = s
	var to := float(post["x"]) + 18.0 if not post.is_empty() else World.WX - 30.0
	if absf(float(z["x"]) - to) > 3.0:
		z["x"] = move_toward(float(z["x"]), to, 1.1 * dt / 16.0)
	c["t"] = float(c["t"]) + dt
	if float(c["t"]) < DThreats.TEAR_MS:
		return true
	c["t"] = 0.0
	if post.is_empty():
		hurt_wall(gs, DThreats.TEAR, now)
		return true
	Bosses._bite(gs, z, post, DThreats.MAUL)
	if Siege._alive(post):
		z["hp"] = float(z["hp"]) - DThreats.SNIPER_KNIFE
		z["hurtTimer"] = 210.0
		Siege._sound(gs, {t = "melee", m = "knife", zt = z["type"], x = z["x"]})
		if float(z["hp"]) <= 0.0:
			Siege.kill_target(gs, z, now, post, "knife", 1)
	return true


# ── Digger ─────────────────────────────────────────────────────────

static func _digger(gs: Dictionary, z: Dictionary, now: float, dt: float) -> bool:
	if not (z.get("dig") is Dictionary):
		var at := float(DThreats.DIG_AT[0]) + Volunteers.hash01("dig|%d" % int(z["id"])) * float(DThreats.DIG_AT[1] - DThreats.DIG_AT[0])
		if float(z["x"]) > World.WX + at:
			return false
		z["dig"] = {s = "down", t = DThreats.DIG_MS}
		Siege._sound(gs, {t = "stone", x = z["x"]})
	var d: Dictionary = z["dig"]
	match d["s"]:
		"done":
			return false
		"down":
			z["state"] = "attack"
			d["t"] = float(d["t"]) - dt
			if float(d["t"]) <= 0.0:
				d["s"] = "under"
				z["targetSolId"] = null
				z["targetBarId"] = null
				_say(gs, "dig", "They are digging! Watch the ground at the wall!")
		"under":
			z["state"] = "walk"
			z["x"] = float(z["x"]) - float(z["spd"]) * DThreats.UNDER * dt / 16.0
			if float(z["x"]) <= World.WX + 58.0:
				surface(gs, z)
		"up":
			d["t"] = float(d["t"]) - dt
			if float(d["t"]) <= 0.0:
				d["s"] = "done"
				z["state"] = "walk"
	return true


static func surface(gs: Dictionary, z: Dictionary) -> void:
	z["dig"] = {s = "up", t = DThreats.RISE_MS}
	z["state"] = "attack"
	Siege._sound(gs, {t = "stone", x = z["x"]})
	Siege._fx(gs, {type = "dust", x = z["x"], y = World.lane_y(z["lane"]), at = gs["simNow"], dur = 900.0})
	if float(z["x"]) < World.WX + 80.0:
		open_breach(gs, int(z["lane"]), float(gs["simNow"]))


# ── Bomber ─────────────────────────────────────────────────────────

static func _bomber(gs: Dictionary, z: Dictionary, now: float, dt: float) -> bool:
	if z["state"] != "attack":
		return false
	if not z.has("fuse"):
		z["fuse"] = DThreats.FUSE_MS
		Siege._sound(gs, {t = "acid", x = z["x"]})
	z["fuse"] = float(z["fuse"]) - dt
	if float(z["fuse"]) <= 0.0:
		Siege.kill_target(gs, z, now, {}, "blast", 1)
	return true


## A bomber goes: whoever stands around it, friend or foe, the barricades,
## and the wall when it is against it.
static func burst(gs: Dictionary, z: Dictionary, now: float) -> void:
	var x := float(z["x"])
	z["gone"] = true
	gs["shakeTimer"] = maxf(float(gs["shakeTimer"]), 380.0)
	Siege._sound(gs, {t = "explosion", x = x})
	Siege._fx(gs, {type = "blast", x = x, y = World.lane_y(z["lane"]) - 14.0, r = 66.0, at = now, dur = 1300.0})
	for e: Dictionary in gs["zombies"]:
		var dx := absf(float(e["x"]) - x)
		if e["state"] != "dead" and e["id"] != z["id"] and dx < DThreats.BLAST and not climbing(e):
			Traps._hurt(gs, e, DThreats.BLAST_DEAD * (1.0 - 0.5 * dx / DThreats.BLAST), now, "blast", true, 1 if float(e["x"]) >= x else -1)
	for s: Dictionary in Siege.ground_soldiers(gs):
		var dx := absf(float(s["x"]) - x)
		if dx < DThreats.BLAST and absi(int(s["lane"]) - int(z["lane"])) < 2:
			Bosses._bite(gs, z, s, DThreats.BLAST_MEN * (1.0 if s["lane"] == z["lane"] else 0.5) * (1.0 - 0.5 * dx / DThreats.BLAST))
	for b: Dictionary in (gs["barricades"] as Array).duplicate():
		if absf(float(b["x"]) - x) < 70.0:
			Siege.hurt_barricade(gs, b, DThreats.BLAST_WOOD)
	if x < World.WX + 95.0:
		hurt_wall(gs, DThreats.BLAST_WALL, now)
		open_breach(gs, int(z["lane"]), now)


# ── The wall ───────────────────────────────────────────────────────

static func hurt_wall(gs: Dictionary, dmg: float, now: float) -> void:
	dmg = roundf(dmg * DDifficulty.level_mul(gs, "foeDmg"))
	gs["baseHp"] = float(gs["baseHp"]) - dmg
	gs["shakeTimer"] = maxf(float(gs["shakeTimer"]), 260.0)
	Siege._sound(gs, {t = "bhit"})
	Siege._txt(gs, World.WX / 2.0, World.GY - 120.0, "-%d" % int(dmg), "#cc3333", now, 900.0)


static func open_breach(gs: Dictionary, lane: int, now: float) -> bool:
	if gs.get("isHumanWave", false) or not breach(gs, lane).is_empty():
		return false
	list(gs).append({lane = lane, k = 0.0, at = now})
	Siege.tally(gs, "breaches")
	gs["shakeTimer"] = maxf(float(gs["shakeTimer"]), 420.0)
	Siege._sound(gs, {t = "thud", x = World.WX})
	Siege._sound(gs, {t = "stone", x = World.WX})
	Siege._txt(gs, World.WX + 60.0, World.lane_y(lane) - 92.0, I18n.t("BREACH!"), "#ff5533", now, 2000.0)
	_say(gs, "breach", "Breach in the wall! Send a man to close it!")
	return true


## Every step, before the zombies move: the wall gives way as it wears
## down, the holes leak, the men sent to them work.
static func wall(gs: Dictionary, now: float, dt: float) -> void:
	var f := float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))
	var was := float(gs.get("_breachMark", 1.0))
	for at: float in DThreats.BREACH["at"]:
		if was > at and f <= at and f > 0.0:
			for i in 3:
				if open_breach(gs, (int(gs["wave"]) + i) % 3, now):
					break
	gs["_breachMark"] = minf(was, f)
	var holes := list(gs)
	if holes.is_empty():
		return
	if not gs.get("waveComplete", false):
		gs["baseHp"] = float(gs["baseHp"]) - float(DThreats.BREACH["leak"]) * holes.size() * dt / 1000.0
	for b: Dictionary in holes.duplicate():
		for s: Dictionary in Siege.ground_soldiers(gs):
			if s.get("patch") == b["lane"] and working(gs, s):
				if not b.get("paid", false):
					b["paid"] = true
					var cost := 0 if DDifficulty.get_research_effect(gs, "patchMul", 1.0) > 1.0 else int(DThreats.BREACH["cost"])
					b["slow"] = int(gs["resources"]["materials"]) < cost
					gs["resources"]["materials"] = maxi(0, int(gs["resources"]["materials"]) - cost)
				b["k"] = float(b["k"]) + dt / float(DThreats.BREACH["ms"]) * (2.0 if s.get("role", "") == "engineer" else 1.0) \
					* DDifficulty.get_research_effect(gs, "patchMul", 1.0) * (0.5 if b["slow"] else 1.0)
				if floorf(now / 520.0) != floorf((now - dt) / 520.0):
					Siege._sound(gs, {t = "clink", m = "wood", x = s["x"]})
		if float(b["k"]) >= 1.0:
			close(gs, b, now)


static func close(gs: Dictionary, b: Dictionary, now: float) -> void:
	list(gs).erase(b)
	Siege.tally(gs, "patched")
	Siege._sound(gs, {t = "thud", x = World.WX})
	Siege._txt(gs, World.WX + 60.0, World.lane_y(b["lane"]) - 92.0, I18n.t("BREACH CLOSED"), "#88ee99", now, 1500.0)
	for s: Dictionary in gs["soldiers"]:
		if s.get("patch") == b["lane"]:
			s.erase("patch")


## At the hole, hands free: nothing in the lane close enough to bite.
static func working(gs: Dictionary, s: Dictionary) -> bool:
	if not s.has("patch") or not Siege._alive(s) or s["state"] in ["walk", "reload"] or s["lane"] != s["patch"] or float(s["x"]) > World.WX + 60.0:
		return false
	for z: Dictionary in gs["zombies"]:
		if z["state"] != "dead" and z["lane"] == s["lane"] and not buried(z) and not climbing(z) and absf(float(z["x"]) - float(s["x"])) < 74.0:
			return false
	return true


## Sends a man to the hole in `lane`: the selected one, or the nearest
## free, engineers first.
static func send(gs: Dictionary, lane: int) -> bool:
	if breach(gs, lane).is_empty():
		return false
	var best := {}
	var bd := INF
	for s: Dictionary in Siege.ground_soldiers(gs):
		if s.get("patch") == lane:
			return false
		if not Siege._movable(s) or s.has("patch"):
			continue
		var d := absf(float(s["x"]) - World.WX) - (160.0 if s.get("role", "") == "engineer" else 0.0)
		if s["id"] == gs.get("selectedSoldierId"):
			d = -1e6
		if d < bd:
			bd = d
			best = s
	if best.is_empty():
		return false
	SquadOrders.release(best)
	best["patch"] = lane
	best["run"] = true
	best["lane"] = lane
	best["destX"] = float(World.WX + 46)
	best["state"] = "walk"
	return true


## One man to every hole nobody is at.
static func send_all(gs: Dictionary) -> bool:
	var sent := false
	for b: Dictionary in list(gs):
		sent = send(gs, int(b["lane"])) or sent
	return sent


## One of the light dead at an open hole goes in. True: it is gone.
static func walk_in(gs: Dictionary, z: Dictionary, now: float) -> bool:
	if not z["type"] in ["walker", "runner", "climber"] or breach(gs, int(z["lane"])).is_empty() or float(z["x"]) > World.WX + 62.0:
		return false
	for s: Dictionary in Siege.ground_soldiers(gs):
		if s["lane"] == z["lane"] and absf(float(s["x"]) - float(z["x"])) < 55.0:
			return false
	z["state"] = "dead"
	z["gone"] = true
	z["hp"] = 0.0
	z["deadAt"] = now
	Siege.tally(gs, "inside")
	hurt_wall(gs, float(DThreats.BREACH["inside"]), now)
	var took := []
	for k: String in DThreats.BREACH["loot"]:
		var n := mini(int(gs["resources"].get(k, 0)), int(DThreats.BREACH["loot"][k]))
		gs["resources"][k] = int(gs["resources"].get(k, 0)) - n
		if n > 0:
			took.append("-%d %s" % [n, Command.res_icon(k)])
	Siege._txt(gs, World.WX + 50.0, World.lane_y(z["lane"]) - 70.0, I18n.t("INSIDE!") + " " + "  ".join(took), "#ff7744", now, 1600.0)
	return true


## A warning on the radio, each kind once a wave.
static func _say(gs: Dictionary, what: String, line: String) -> void:
	var said: Dictionary = gs["tally"]
	if said.get("say_" + what, false):
		return
	said["say_" + what] = true
	Radio.push_radio(gs, "baseHit", {line = line, urgent = true, cooldown = 0.0, from = "hale"})
