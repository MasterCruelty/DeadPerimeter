class_name Levels
## Upper floors for the AI (port of src/update/levels.js): followers
## and rescued civilians go up and down with the lead.
##
## A level is the street (null) or one platform (a building's upper
## floor or a fire-escape ledge). When the lead is on another level, a
## follower walks to a stair / ladder that links the two (heading to
## the back of the band first, like the lead), climbs it with the
## lead's climb and keeps formation up there: a floor is a single line
## at depth 0, so the squad spaces out along x. From one floor to
## another it goes down to the street first. No way there (nothing
## reaches the lead's floor, or it can't get to the stair): it stays
## on its level and fights from there, and looks again a bit later.
##
## Platforms and ladders are compared by identity (is_same), as the
## React code compares objects.

const CLIMB_SPD := 2.2
## Start the climb from this far back in the band (the climb slides
## the rest of the way to the wall).
const FOOT_DEPTH := 24.0
const RETRY_MS := 1500.0
const STUCK_MS := 4000.0
## Two climbing the same stair keep this far apart.
const CLIMB_GAP := 26.0
const MGY := Depth.MGY


static func _top_of(p: Dictionary) -> float:
	return float(p["y"]) - MGY


static func _on_it(p: Dictionary, x: float, pad: float = 2.0) -> bool:
	return x >= float(p["x"]) - pad and x <= float(p["x"]) + float(p["w"]) + pad


static func platform_at(m: Dictionary, x: float, sy: float) -> Variant:
	for p: Dictionary in m.get("platforms", []):
		if _on_it(p, x) and absf(_top_of(p) - sy) < 3:
			return p
	return null


## The platform a ladder's top opens onto.
static func ladder_top(m: Dictionary, l: Dictionary) -> Variant:
	for p: Dictionary in m.get("platforms", []):
		if _on_it(p, float(l["x"]), 20) and absf(float(p["y"]) - float(l["yTop"])) < 3:
			return p
	return null


static func _ladders_of(m: Dictionary, p: Dictionary) -> Array:
	var out: Array = []
	for l: Dictionary in m.get("ladders", []):
		if absf(float(l["yTop"]) - float(p["y"])) < 3 and _on_it(p, float(l["x"]), 20):
			out.append(l)
	return out


## The level someone is on, or heading to while on a ladder (a jump
## counts as the level it left).
static func level_of(m: Dictionary, e: Dictionary) -> Variant:
	var c: Variant = e.get("climbing")
	if c is Dictionary:
		return ladder_top(m, c["ladder"]) if float(c["dir"]) < 0 else null
	var sy := Depth.sy(e)
	return platform_at(m, float(e["x"]), sy) if sy < 0 else null


## One climb step (same speed and slide to the wall as the lead's).
## The direction follows where the lead is now.
static func _climb_step(m: Dictionary, e: Dictionary, want: Variant, dt: float, spd: float) -> void:
	var c: Dictionary = e["climbing"]
	var l: Dictionary = c["ladder"]
	c["dir"] = -1 if want != null and is_same(want, ladder_top(m, l)) else 1
	e["x"] = float(l["x"])
	Depth.step_depth(e, 0.0, 4.0 * (dt / 16.0))
	e["standingY"] = Depth.sy(e) + float(c["dir"]) * spd * (dt / 16.0)
	e["jumpY"] = 0.0
	e["vy"] = 0.0
	var top := float(l["yTop"]) - MGY
	if float(e["standingY"]) <= top:
		e["standingY"] = top
		e["depth"] = 0.0
		e["climbing"] = null
	elif float(e["standingY"]) >= 0:
		e["standingY"] = 0.0
		e["climbing"] = null
	if e["state"] == "idle":
		e["state"] = "walk"


## The stair / ladder to take from `here` toward `want`: down from a
## floor first, else up to the lead's floor. Nearest wins; one inside
## the fork is out of reach from its front road.
static func _pick_ladder(m: Dictionary, e: Dictionary, here: Variant, want: Variant, lead: Dictionary) -> Variant:
	var ls: Array
	var ex := float(e["x"])
	var lx := float(lead["x"])
	if here != null:
		ls = _ladders_of(m, here)
	else:
		ls = _ladders_of(m, want).filter(func(l: Dictionary) -> bool:
			return not (Depth.in_fork_at(m, float(l["x"])) and Depth.in_fork_at(m, ex) and Depth.road_of(Depth.dep(e)) != 0))
	var best: Variant = null
	var best_c := INF
	for l: Dictionary in ls:
		var c := absf(float(l["x"]) - ex) + 0.5 * absf(float(l["x"]) - lx) if here != null else absf(float(l["x"]) - ex)
		if best == null or c < best_c:
			best = l
			best_c = c
	return best


## Someone else from the party just set off on this ladder the same
## way: wait for them to get a little ahead.
static func _queued(m: Dictionary, e: Dictionary, l: Dictionary, dir: int) -> bool:
	var all: Array = [m["soldier"]]
	all.append_array(m.get("followers", []))
	all.append_array(m.get("rescuables", []))
	for o: Variant in all:
		if not (o is Dictionary) or is_same(o, e) or float(o["hp"]) <= 0:
			continue
		var c: Variant = (o as Dictionary).get("climbing")
		if c is Dictionary and is_same(c["ladder"], l) and int(c["dir"]) == dir \
				and absf(Depth.sy(o) - (0.0 if dir < 0 else float(l["yTop"]) - MGY)) < CLIMB_GAP:
			return true
	return false


## Walk along a floor toward x (a single line, kept on it).
static func _walk_floor(e: Dictionary, p: Dictionary, x: float, spd: float) -> void:
	var tx := maxf(float(p["x"]) + 8, minf(float(p["x"]) + float(p["w"]) - 8, x))
	var dx := tx - float(e["x"])
	e["depth"] = 0.0
	if absf(dx) > 4:
		e["x"] = float(e["x"]) + signf(dx) * minf(absf(dx), spd)
		e["facing"] = 1 if dx > 0 else -1
		if e["state"] == "idle":
			e["state"] = "walk"
	elif e["state"] == "walk":
		e["state"] = "idle"


## Formation slot on a floor: behind the lead, or ahead of it when the
## floor ends behind.
static func _floor_slot(p: Dictionary, lead: Dictionary, k: float) -> float:
	var x := float(lead["x"]) - k * float(lead["facing"])
	return x if _on_it(p, x, -8) else float(lead["x"]) + k * float(lead["facing"])


## Moves `e` when it is (or has to get) off the street level the
## ground code handles. `slot` is its distance behind the lead.
## Returns false when both are on the street (the caller moves it), or
## when `busy` (reloading, swinging) holds it in place between climbs.
## o = {spd, slot, climbSpd?, busy?}
static func follow_level(m: Dictionary, e: Dictionary, lead: Dictionary, now: float, dt: float, o: Dictionary) -> bool:
	var spd: float = o["spd"]
	var slot: float = o["slot"]
	var climb_spd: float = o.get("climbSpd", CLIMB_SPD)
	var want: Variant = level_of(m, lead)
	if e.get("climbing") != null:
		_climb_step(m, e, want, dt, climb_spd)
		return true
	var here: Variant = level_of(m, e)
	if o.get("busy", false):
		return here != null
	if is_same(want, here) or now < float(e.get("_lvlRetry", 0.0)):
		e["_lvlGoal"] = null
		if here == null:
			return false
		_walk_floor(e, here, _floor_slot(here, lead, slot) if is_same(want, here) else float(lead["x"]), spd)
		return true
	var again := {spd = spd, slot = slot, climbSpd = climb_spd}
	var l: Variant = _pick_ladder(m, e, here, want, lead)
	if l == null:
		e["_lvlRetry"] = now + RETRY_MS
		return follow_level(m, e, lead, now, dt, again)
	var dx := float(l["x"]) - float(e["x"])
	# Stuck (a barricade, the median, a crowd): give up for a while.
	var left := absf(dx) + (0.0 if here != null else maxf(0.0, Depth.dep(e) - FOOT_DEPTH))
	var g: Variant = e.get("_lvlGoal")
	if not (g is Dictionary) or not is_same(g["l"], l) or left < float(g["left"]) - 2:
		e["_lvlGoal"] = {l = l, left = left, stuck = 0.0}
	else:
		g["stuck"] = float(g["stuck"]) + dt
		if float(g["stuck"]) > STUCK_MS:
			e["_lvlGoal"] = null
			e["_lvlRetry"] = now + RETRY_MS
			return follow_level(m, e, lead, now, dt, again)
	var dir := 1 if here != null else -1
	if absf(dx) < 6 and (here != null or Depth.dep(e) <= FOOT_DEPTH):
		if not _queued(m, e, l, dir):
			e["climbing"] = {ladder = l, dir = dir}
			e["_lvlGoal"] = null
			_climb_step(m, e, want, dt, climb_spd)
		elif e["state"] == "walk":
			e["state"] = "idle"
		return true
	if here != null:
		_walk_floor(e, here, float(l["x"]), spd)
		return true
	# On the street: to the back of the band while walking over.
	var prev := Depth.dep(e)
	Depth.step_depth(e, minf(prev, FOOT_DEPTH - 6), spd * Depth.DEPTH_SPD * 1.2)
	Depth.hold_fork(m, e, prev)
	if absf(dx) > 4:
		e["x"] = float(e["x"]) + signf(dx) * minf(absf(dx), spd)
		e["facing"] = 1 if dx > 0 else -1
	if e["state"] == "idle":
		e["state"] = "walk"
	return true
