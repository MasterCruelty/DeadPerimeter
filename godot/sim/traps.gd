class_name Traps
## Traps in front of the wall (data/d_traps.gd), laid from the command
## center and saved with the game:
##
##   gs.traps  [{id, kind, x, hp}]


static func list(gs: Dictionary) -> Array:
	if not (gs.get("traps") is Array):
		gs["traps"] = []
	return gs["traps"]


static func count(gs: Dictionary, kind: String) -> int:
	return list(gs).filter(func(t: Dictionary) -> bool: return t["kind"] == kind).size()


static func most(gs: Dictionary, kind: String) -> int:
	return int(DTraps.of(kind)["max"]) + int(DDifficulty.get_research_effect(gs, "trapExtra", 0))


static func can_lay(gs: Dictionary, kind: String) -> bool:
	var d := DTraps.of(kind)
	return not d.is_empty() and count(gs, kind) < most(gs, kind) and Command.can_pay(gs, d["cost"])


static func lay(gs: Dictionary, kind: String, x: float) -> bool:
	if not can_lay(gs, kind):
		return false
	var d := DTraps.of(kind)
	for k: String in d["cost"]:
		gs["resources"][k] = int(gs["resources"][k]) - int(d["cost"][k])
	add(gs, kind, x)
	return true


static func add(gs: Dictionary, kind: String, x: float) -> void:
	list(gs).append({id = Rng.uid(), kind = kind, x = x, hp = float(DTraps.of(kind)["hp"])})


## Is x under a floodlight?
static func lit(gs: Dictionary, x: float) -> bool:
	for t: Dictionary in list(gs):
		if t["kind"] == "light":
			var d: Dictionary = DTraps.TRAPS["light"]
			if x > float(t["x"]) - float(d["back"]) and x < float(t["x"]) + float(d["ahead"]):
				return true
	return false


## The reach of ours on something at x: weather does not count there.
static func reach(gs: Dictionary, r: float, x: float) -> float:
	var k := Siege.mod_range(gs)
	return r / k if k < 1.0 and lit(gs, x) else r


static func tick(gs: Dictionary, now: float, dt: float) -> void:
	if list(gs).is_empty():
		return
	var human: bool = gs.get("isHumanWave", false)
	var gone := false
	for e: Dictionary in gs["humans"] if human else gs["zombies"]:
		if e["state"] == "dead":
			continue
		e.erase("wired")
		for t: Dictionary in gs["traps"]:
			var d: Dictionary = DTraps.TRAPS[t["kind"]]
			if Threats.climbing(e) or (t["kind"] == "wire" and Threats.buried(e)):
				continue
			if float(t["hp"]) <= 0.0 or absf(float(t["x"]) - float(e["x"])) > float(d["half"]) or t["kind"] == "light":
				continue
			match t["kind"]:
				"wire":
					e["wired"] = true
					t["hp"] = float(t["hp"]) - float(d["wear"]) * (3.0 if e.get("boss", false) else 1.0) * dt / 1000.0
					_hurt(gs, e, float(d["dps"]) * dt / 1000.0, now, "wire", false)
				"spikes":
					if not (t.get("seen") is Dictionary):
						t["seen"] = {}
					if t["seen"].has(e["id"]):
						continue
					t["seen"][e["id"]] = true
					t["hp"] = float(t["hp"]) - 1.0
					Siege._sound(gs, {t = "melee", m = "knife", zt = e["type"], x = e["x"]})
					_hurt(gs, e, float(d["dmg"]), now, "spikes")
					if e["state"] != "dead":
						Wounds.cripple(e, now)
				"mine":
					t["hp"] = 0.0
					_blast(gs, t, d, now)
			gone = gone or float(t["hp"]) <= 0.0
	if gone:
		gs["traps"] = list(gs).filter(func(t: Dictionary) -> bool: return float(t["hp"]) > 0.0)


static func _blast(gs: Dictionary, t: Dictionary, d: Dictionary, now: float) -> void:
	var x := float(t["x"])
	gs["shakeTimer"] = maxf(float(gs["shakeTimer"]), 420.0)
	Siege._sound(gs, {t = "explosion", x = x})
	Siege._fx(gs, {type = "blast", x = x, y = World.lane_y(1) - 14.0, r = 80.0, at = now, dur = 1500.0})
	for e: Dictionary in gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]:
		var dx := absf(float(e["x"]) - x)
		if e["state"] == "dead" or dx > float(d["blast"]):
			continue
		if e.get("boss", false) and Bosses.state(e) in ["wind", "go"]:
			Bosses.stun(gs, e)
		_hurt(gs, e, float(d["dmg"]) * (1.0 - 0.6 * dx / float(d["blast"])), now, "blast", true, 1 if float(e["x"]) >= x else -1)


static func _hurt(gs: Dictionary, e: Dictionary, dmg: float, now: float, by: String, show: bool = true, push: int = 0) -> void:
	dmg *= DDifficulty.get_research_effect(gs, "trapMul", 1.0) if by in ["wire", "spikes", "blast"] else 1.0
	e["hp"] = float(e["hp"]) - dmg
	if Threats.buried(e):
		Threats.surface(gs, e)
	if show:
		e["hurtTimer"] = 210.0
		Siege._txt(gs, float(e["x"]), World.lane_y(e["lane"]) - 60.0, "-%d" % roundi(dmg), "#ff9a4a", now, 720.0)
	if float(e["hp"]) <= 0.0:
		Siege.tally(gs, "traps")
		Siege.kill_target(gs, e, now, {}, by, push)


static func slow(e: Dictionary) -> float:
	return float(DTraps.TRAPS["wire"]["slow"]) if e.get("wired", false) else 1.0
