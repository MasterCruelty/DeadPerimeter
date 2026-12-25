class_name Bosses
## The named bosses' own moves (data/d_bosses.gd). A boss keeps
##
##   z.trick  {state, t, …}: "wait" (t ms to the next go), "wind" (the
##            warning), "go" (the move itself), "stun" (on its knees)
##   z.shield, z.shieldMax   THE WARDEN's
##
## Getting it right (a miss, a barricade in the way, the shield broken,
## the call cut short) stuns it, and a stunned boss takes more.


static func setup(gs: Dictionary, z: Dictionary) -> void:
	var d := DBosses.of(z)
	if d.is_empty():
		return
	z["trick"] = {state = "wait", t = float(d["first"]), calls = 0}
	if d["id"] == "shield":
		z["shieldMax"] = float(roundi(float(z["maxHp"]) * float(d["shield"])))
		z["shield"] = z["shieldMax"]
	gs["bossHintAt"] = gs.get("simNow", 0.0)


static func state(z: Dictionary) -> String:
	var t: Variant = z.get("trick")
	return str(t["state"]) if t is Dictionary else ""


static func stunned(z: Dictionary) -> bool:
	return state(z) == "stun"


static func stun(gs: Dictionary, z: Dictionary, ms: float = -1.0) -> void:
	var d := DBosses.of(z)
	if d.is_empty() or z["state"] == "dead":
		return
	_drop(gs, z)
	var t: Dictionary = z["trick"]
	t["state"] = "stun"
	t["t"] = float(d["stun"]) if ms < 0.0 else ms
	z["state"] = "walk"
	z["targetSolId"] = null
	z["targetBarId"] = null
	gs["shakeTimer"] = maxf(float(gs["shakeTimer"]), 260.0)
	Siege.tally(gs, "stuns")
	Siege._sound(gs, {t = "roar", x = z["x"]})
	Siege._txt(gs, float(z["x"]), World.lane_y(z["lane"]) - 112.0, I18n.t("STUNNED!"), "#ffe27a", gs["simNow"], 1500.0)


## One step of the boss's move. True while it is busy with it: the
## walking and hitting of every zombie waits.
static func tick(gs: Dictionary, z: Dictionary, now: float, dt: float) -> bool:
	var d := DBosses.of(z)
	if d.is_empty() or not (z.get("trick") is Dictionary):
		return false
	var t: Dictionary = z["trick"]
	match t["state"]:
		"stun":
			t["t"] = float(t["t"]) - dt
			if float(t["t"]) <= 0.0:
				_rest(z, d)
			return true
		"wind":
			t["t"] = float(t["t"]) - dt
			if d["id"] == "call":
				_calling(gs, z, d, t)
			elif float(t["t"]) <= 0.0:
				_go(gs, z, d, t)
			return true
		"go":
			if d["id"] == "hook":
				_reel(gs, z, d, t, dt)
			else:
				_run(gs, z, d, t, now, dt)
			return true
	if d["id"] == "shield" or float(z["x"]) > World.WX + DBosses.REACH:
		return false
	t["t"] = float(t["t"]) - dt
	if float(t["t"]) > 0.0:
		return false
	return _wind(gs, z, d, t)


static func _rest(z: Dictionary, d: Dictionary) -> void:
	z["trick"]["state"] = "wait"
	z["trick"]["t"] = float(d["cd"])


static func _nearest(gs: Dictionary, z: Dictionary, reach: float, own_lane: bool) -> Dictionary:
	var best := {}
	for s: Dictionary in Siege.ground_soldiers(gs):
		var dx := float(z["x"]) - float(s["x"])
		if dx > 60.0 and dx <= reach and (not own_lane or s["lane"] == z["lane"]) and (best.is_empty() or float(s["x"]) > float(best["x"])):
			best = s
	return best


static func _wind(gs: Dictionary, z: Dictionary, d: Dictionary, t: Dictionary) -> bool:
	match d["id"]:
		"hook":
			if _nearest(gs, z, d["reach"], true).is_empty():
				return false
		"charge":
			var s := _nearest(gs, z, d["reach"], false)
			if s.is_empty():
				return false
			z["lane"] = s["lane"]
			t["to"] = float(s["x"]) - 130.0
		"ram":
			if float(z["x"]) - World.WX > float(d["reach"]) or float(z["x"]) - World.WX < 160.0:
				return false
			t["to"] = 0.0
		"call":
			if int(t["calls"]) >= int(d["calls"]):
				return false
			t["calls"] = int(t["calls"]) + 1
			t["hurt"] = 0.0
			t["next"] = 700.0
	t["state"] = "wind"
	t["t"] = float(d["windup"])
	t["hit"] = []
	z["state"] = "walk"
	z["targetSolId"] = null
	z["targetBarId"] = null
	Siege._sound(gs, {t = "roar", boss = true, x = z["x"]})
	return true


static func _go(gs: Dictionary, z: Dictionary, d: Dictionary, t: Dictionary) -> void:
	t["state"] = "go"
	if d["id"] != "hook":
		return
	Siege._sound(gs, {t = "melee", m = "machete", x = z["x"]})
	var s := _nearest(gs, z, float(d["reach"]) + 30.0, true)
	for b: Dictionary in gs["barricades"]:
		if not s.is_empty() and float(b["x"]) > float(s["x"]) and float(b["x"]) < float(z["x"]):
			Siege.hurt_barricade(gs, b, 60.0)
			s = {}
			break
	if s.is_empty():
		stun(gs, z)
		return
	t["prey"] = s["id"]
	_bite(gs, z, s, float(d["dmg"]))


## The chain comes back with whoever is on it.
static func _reel(gs: Dictionary, z: Dictionary, d: Dictionary, t: Dictionary, dt: float) -> void:
	var s := Siege._soldier(gs, t.get("prey"))
	if s.is_empty() or s["state"] == "dead":
		_drop(gs, z)
		_rest(z, d)
		return
	s["hooked"] = true
	s["state"] = "idle"
	s["lane"] = z["lane"]
	s["x"] = minf(float(z["x"]) - 40.0, float(s["x"]) + 7.0 * dt / 16.0)
	s["destX"] = s["x"]
	if float(s["x"]) >= float(z["x"]) - 44.0:
		_drop(gs, z)
		_rest(z, d)


static func _drop(gs: Dictionary, z: Dictionary) -> void:
	var t: Dictionary = z["trick"]
	var s := Siege._soldier(gs, t.get("prey"))
	s.erase("hooked")
	t.erase("prey")


## A soldier is hit by the move.
static func _bite(gs: Dictionary, z: Dictionary, s: Dictionary, dmg: float) -> void:
	dmg = roundf(dmg * DDifficulty.level_mul(gs, "foeDmg"))
	s["hp"] = float(s["hp"]) - dmg
	s["hurtTimer"] = 360.0
	Siege._sound(gs, {t = "zatk", zt = z["type"], x = s["x"]})
	Siege._txt(gs, float(s["x"]), World.lane_y(s["lane"]) - 60.0, "-%d" % int(dmg), "#cc3333", gs["simNow"], 720.0)
	if float(s["hp"]) <= 0.0:
		s["hp"] = 0.0
		s["state"] = "dead"
		Ent.record_death(gs, s)
	else:
		Siege.hurt_callout(gs, s)


## GOLIATH's charge and THE OX's run at the wall.
static func _run(gs: Dictionary, z: Dictionary, d: Dictionary, t: Dictionary, now: float, dt: float) -> void:
	z["x"] = float(z["x"]) - float(d["spd"]) * dt / 16.0
	var x := float(z["x"])
	for b: Dictionary in (gs["barricades"] as Array).duplicate():
		if absf(float(b["x"]) - x) < 26.0 and not (t["hit"] as Array).has(b["id"]):
			t["hit"].append(b["id"])
			Siege.hurt_barricade(gs, b, float(d["wood"]))
			gs["shakeTimer"] = 300.0
			if d["id"] == "ram":
				z["x"] = float(b["x"]) + 30.0
				stun(gs, z)
				return
	for s: Dictionary in Siege.ground_soldiers(gs):
		if s["lane"] == z["lane"] and absf(float(s["x"]) - x) < 34.0 and not (t["hit"] as Array).has(s["id"]):
			t["hit"].append(s["id"])
			t["men"] = true
			_bite(gs, z, s, float(d["dmg"]))
			s["x"] = maxf(World.WX + 35.0, float(s["x"]) - 46.0)
			s["destX"] = s["x"]
	if x <= World.WX + 50.0:
		z["x"] = float(World.WX + 50)
		var dmg := roundf(float(d["wall"]) * DDifficulty.level_mul(gs, "foeDmg"))
		gs["baseHp"] = float(gs["baseHp"]) - dmg
		gs["shakeTimer"] = 500.0
		Siege._sound(gs, {t = "bhit"})
		Siege._txt(gs, World.WX / 2.0, World.GY - 120.0, "-%d" % int(dmg), "#cc3333", now, 900.0)
		if d["id"] == "ram":
			Threats.open_breach(gs, int(z["lane"]), now)
		_rest(z, d)
	elif x <= float(t["to"]):
		if t.get("men", false):
			_rest(z, d)
		else:
			stun(gs, z)
	if state(z) != "go":
		t.erase("men")


## MOTHER screams: the dead come up around her until she stops.
static func _calling(gs: Dictionary, z: Dictionary, d: Dictionary, t: Dictionary) -> void:
	var spent := float(d["windup"]) - float(t["t"])
	if spent >= float(t["next"]):
		t["next"] = float(t["next"]) + float(d["every"])
		var n := (gs["zombies"] as Array).size()
		var w := Ent.mk_zombie("walker")
		w["lane"] = n % 3
		w["x"] = minf(World.WORLD_W - 20.0, float(z["x"]) + 60.0 + 34.0 * (n % 4))
		w["risen"] = gs["simNow"]
		Siege._toughen(gs, w)
		gs["zombies"].append(w)
		gs["waveTotal"] = int(gs.get("waveTotal", 0)) + 1
		gs["zombiesSpawned"] = int(gs["zombiesSpawned"]) + 1
		Siege._sound(gs, {t = "groan", now = gs["simNow"], zt = "walker", x = w["x"]})
	if float(t["t"]) <= 0.0:
		_rest(z, d)


## What a round does to a boss: `through` for sniper rounds and blasts,
## `aimed` when it was fired under a focus order.
static func on_hit(gs: Dictionary, z: Dictionary, dmg: float, through: bool, aimed: bool) -> float:
	var d := DBosses.of(z)
	if d.is_empty() or not (z.get("trick") is Dictionary):
		return dmg
	if stunned(z):
		return dmg * DBosses.STUN_MUL
	if float(z.get("shield", 0.0)) > 0.0 and not through:
		var taken := dmg * float(d["share"])
		z["shield"] = float(z["shield"]) - taken
		Siege._sound(gs, {t = "clink", m = "metal", x = z["x"]})
		if float(z["shield"]) <= 0.0:
			z["shield"] = 0.0
			stun(gs, z)
		return dmg - taken
	if d["id"] == "call" and state(z) == "wind" and (aimed or through):
		dmg *= float(d["crit"])
		var t: Dictionary = z["trick"]
		t["hurt"] = float(t["hurt"]) + dmg
		if float(t["hurt"]) >= float(z["maxHp"]) * float(d["need"]):
			stun(gs, z)
	return dmg


## The strip of road about to be hit: {lane, x0, x1, k 0..1}, or {}.
static func danger(z: Dictionary) -> Dictionary:
	var d := DBosses.of(z)
	if d.is_empty() or state(z) != "wind" or d["id"] == "call":
		return {}
	var t: Dictionary = z["trick"]
	var x1 := float(z["x"]) - 24.0
	var x0 := x1 - float(d["reach"]) if d["id"] == "hook" else maxf(World.WX + 40.0, float(t["to"]))
	return {lane = z["lane"], x0 = maxf(World.WX + 30.0, x0), x1 = x1, k = 1.0 - clampf(float(t["t"]) / float(d["windup"]), 0.0, 1.0)}
