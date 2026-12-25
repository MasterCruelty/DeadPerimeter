class_name SquadOrders
## Orders to the squad during a siege, to the selected soldier or to
## everybody:
##   hold       stay put and let them come: fire only at close range, but
##              every round counts more. Any order to move ends it.
##   focus      gs.focusId: whoever has that enemy in range shoots it
##              first, whatever the lane, past whoever stands before it.
##              One target for the whole squad.
##   to_wall    run back under the wall, over the barricades.

const HOLD_RANGE := 0.6
const HOLD_DMG := 1.3
const RUN := 1.65


static func _men(gs: Dictionary) -> Array:
	var sel: Variant = gs.get("selectedSoldierId")
	return Siege.ground_soldiers(gs).filter(func(s: Dictionary) -> bool: return sel == null or s["id"] == sel)


static func holding(gs: Dictionary) -> bool:
	var men := _men(gs)
	return not men.is_empty() and men.all(func(s: Dictionary) -> bool: return s.get("hold", false))


static func hold(gs: Dictionary) -> void:
	if gs.get("phase") != "siege":
		return
	var on := not holding(gs)
	for s: Dictionary in _men(gs):
		release(s)
		if on:
			s["hold"] = true
			if s["state"] == "walk":
				s["destX"] = s["x"]
				s["state"] = "idle"
	Siege._sound(gs, {t = "shell"})


## A new order to this soldier ends the ones before.
static func release(s: Dictionary) -> void:
	s.erase("hold")
	s.erase("run")
	s.erase("patch")


## With a hole nobody is at, one man goes to it and the rest stay.
static func to_wall(gs: Dictionary) -> void:
	if gs.get("phase") == "siege" and Threats.send_all(gs):
		return
	var men := _men(gs)
	if gs.get("phase") != "siege" or men.is_empty():
		return
	for i in men.size():
		var s: Dictionary = men[i]
		if s.has("patch"):
			continue
		release(s)
		s["run"] = true
		s["destX"] = World.WX + 38.0 + i * 16.0
		if s["state"] != "reload":
			s["state"] = "walk"
	gs["squadTarget"] = World.WX + 40.0
	Radio.push_radio(gs, "retreat", {urgent = true, speaker = men[0]})


static func focus(gs: Dictionary) -> Dictionary:
	var id: Variant = gs.get("focusId")
	if id == null:
		return {}
	for e: Dictionary in gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]:
		if e["id"] == id:
			return e if e["state"] != "dead" else {}
	return {}


## Rounds fired at the target of everybody pass the others by, as long
## as it stands in the lane they were fired in.
static func aim_of(gs: Dictionary, tgt: Dictionary) -> Variant:
	return tgt["id"] if gs.get("focusId") == tgt["id"] else null


static func aimed(gs: Dictionary, b: Dictionary) -> Variant:
	if b.get("aim") == null or b["aim"] != gs.get("focusId"):
		return null
	var e := focus(gs)
	return b["aim"] if not e.is_empty() and e["lane"] == b["targetLane"] else null


static func set_focus(gs: Dictionary, e: Dictionary) -> void:
	gs["focusId"] = null if e.is_empty() or gs.get("focusId") == e["id"] else e["id"]
	if gs["focusId"] != null:
		Siege._sound(gs, {t = "shell"})


## The key: the worst enemy near the squad, then the next one, then none.
static func next_focus(gs: Dictionary) -> void:
	if gs.get("phase") != "siege":
		return
	var front := float(World.WX)
	for s: Dictionary in Siege.ground_soldiers(gs):
		front = maxf(front, float(s["x"]))
	var foes: Array = Roles._foes(gs).filter(func(e: Dictionary) -> bool: return float(e["x"]) < front + 620.0)
	foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka := Siege._worth(a)
		var kb := Siege._worth(b)
		return ka > kb or (ka == kb and float(a["x"]) < float(b["x"])))
	foes = foes.slice(0, 5)
	var at := -1
	for i in foes.size():
		if foes[i]["id"] == gs.get("focusId"):
			at = i
	gs["focusId"] = null
	if at + 1 < foes.size():
		set_focus(gs, foes[at + 1])


## An enemy under this point of the battlefield.
static func enemy_at(gs: Dictionary, wx: float, wy: float) -> Dictionary:
	var best := {}
	var bd := 20.0
	for e: Dictionary in Roles._foes(gs):
		var ly := World.lane_y(e["lane"])
		var d := absf(float(e["x"]) - wx)
		if d < bd and wy > ly - 62.0 * World.lane_sc(e["lane"]) and wy < ly + 6.0:
			bd = d
			best = e
	return best


static func dmg_mul(s: Dictionary) -> float:
	return HOLD_DMG if s.get("hold", false) else 1.0


static func reach(s: Dictionary, r: float) -> float:
	return r * HOLD_RANGE if s.get("hold", false) else r


static func tick(gs: Dictionary) -> void:
	if gs.get("focusId") != null and focus(gs).is_empty():
		gs["focusId"] = null


static func reset(gs: Dictionary) -> void:
	gs["focusId"] = null
	for s: Dictionary in gs["soldiers"]:
		release(s)
