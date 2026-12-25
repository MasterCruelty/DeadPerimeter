class_name Prep
## The preparations for the vaccine run: gs.prep = {id: true}.


static func has(gs: Dictionary, id: String) -> bool:
	return gs.get("prep") is Dictionary and (gs["prep"] as Dictionary).get(id, false)


static func open(gs: Dictionary) -> bool:
	return int(gs["wave"]) >= DPrep.FROM and RunModes.mode(gs) == "campaign"


static func can(gs: Dictionary, id: String) -> bool:
	return open(gs) and not has(gs, id) and Command.can_pay(gs, DPrep.ITEMS[id]["cost"])


static func buy(gs: Dictionary, id: String) -> bool:
	if not can(gs, id):
		return false
	Command._pay(gs, DPrep.ITEMS[id]["cost"])
	if not (gs.get("prep") is Dictionary):
		gs["prep"] = {}
	gs["prep"][id] = true
	return true


static func count(gs: Dictionary) -> int:
	return DPrep.ITEMS.keys().filter(func(id: String) -> bool: return has(gs, id)).size()


## The convoy leaves: plates on.
static func depart(gs: Dictionary, party: Array) -> void:
	if not has(gs, "plates"):
		return
	for s: Dictionary in party:
		s["maxHp"] = float(s["maxHp"]) + DPrep.PLATES_HP
		s["hp"] = float(s["hp"]) + DPrep.PLATES_HP


static func between_legs(gs: Dictionary, party: Array) -> void:
	if not has(gs, "aid"):
		return
	for s: Dictionary in party:
		if s["state"] != "dead":
			s["hp"] = minf(float(s["maxHp"]), float(s["hp"]) + DPrep.AID_HP)


## A road looked at first: part of the sleepers is not met at all.
static func thin(m: Dictionary) -> void:
	var kept := []
	var n := 0.0
	for z: Dictionary in m["zombies"]:
		if z.get("boss", false) or z.get("activated", false) or z["type"] == "brute":
			kept.append(z)
			continue
		n += DPrep.SCOUT_MUL
		if n >= 1.0:
			n -= 1.0
			kept.append(z)
	m["zombies"] = kept
