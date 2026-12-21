class_name Depth
## Sortie depth band, beat-'em-up style (port of src/update/depth.js).
##
## The street is a band of depth in front of the buildings, not a line:
## every mission actor and prop carries `depth`, 0 against the back wall
## (where doors, stairs and ladders are) to BAND at the front kerb. Its
## feet sit at MGY + depth on screen and it is drawn a little bigger the
## closer it is (depth_sc), sorted back to front. The camera stays
## horizontal.
##
## Combat happens at a depth: bullets carry the shooter's depth and only
## hit what is within a few px of it, bites and melee swings need the
## two to be roughly lined up, a grenade hits by distance with the depth
## gap weighted in. Upper floors and ledges are a single line at the
## back (depth 0): climbing a stair or ladder slides you there.
##
## Rooms are narrower (ROOM_BAND). The fork of reach missions is a
## concrete median along the middle of the band: the squad picks the
## back or the front road before it starts and can't cross mid-way;
## the dead and hostile survivors can't either, they go round its ends.

const MGY := 400.0
const BAND := 68.0
const ROOM_BAND := 54.0
## Depth speed as a share of the walking speed (the band is shallow).
const DEPTH_SPD := 0.67
## Bullets: within this depth gap of a body they hit it.
const HIT_TOL := 13.0
const HOSTILE_TOL := 10.0
## Bites and melee swings.
const BITE_DEPTH := 14.0
const MELEE_DEPTH := 18.0
## Pickups / containers / survivors: generous.
const GRAB_DEPTH := 22.0
const SEARCH_DEPTH := 30.0
## Doors, stairs and ladders are against the back wall: E reaches them
## from the back of the band.
const BACK_REACH := 40.0
## Platforms only catch a jump from the back of the band.
const LEDGE_REACH := 18.0


static func dep(e: Variant) -> float:
	if e is Dictionary:
		var d: Variant = (e as Dictionary).get("depth")
		return float(d) if d != null else 0.0
	return 0.0


static func band_of(m: Dictionary) -> float:
	return ROOM_BAND if m.get("room") != null else BAND


static func depth_sc(d: float) -> float:
	return 1.0 + 0.14 * maxf(0.0, d) / BAND


static func ground_y(d: float) -> float:
	return MGY + d


static func d_gap(a: Dictionary, b: Dictionary) -> float:
	return absf(dep(a) - dep(b))


## Random depth inside the band, away from the edges. `r` is a seeded
## stream (Rng.Mulberry) or null for Math.random.
static func any_depth(lo: float = 6.0, hi: float = BAND - 6.0, r: Rng.Mulberry = null) -> float:
	var v := r.next() if r != null else Rng.rand()
	return Js.rnd(lo + v * (hi - lo))


## Squad formation in depth around the lead: ±18, then ±34 (mirrored
## when it would leave the band).
const FORM := [18.0, -18.0, 34.0, -34.0, 48.0, -48.0]


static func formation_depth(lead: float, i: int, band: float = BAND) -> float:
	if i < 0:
		return lead
	var off: float = FORM[i % FORM.size()]
	var d := lead + off
	if d < 4 or d > band - 4:
		d = lead - off
	return maxf(2.0, minf(band - 2.0, d))


## Where an obstacle stands in the band. Wrecked cars are cover, at any
## depth; furniture, lockers and searchable containers stand against the
## back wall; small street clutter is anywhere.
const WALL_TYPES := ["container", "sign", "locker", "filing-cabinet", "gun-rack", "glass-case", "workbench",
	"cubicle", "photocopier", "water-cooler", "desk", "iv", "office-chair"]


static func place_obstacle(o: Dictionary, r: Rng.Mulberry = null) -> Dictionary:
	if o["type"] == "car":
		o["cover"] = true
		o["depth"] = any_depth(14.0, BAND - 10.0, r)
	elif o.get("searchable", false) or WALL_TYPES.has(o["type"]):
		var v := r.next() if r != null else Rng.rand()
		o["depth"] = Js.rnd(2.0 + v * 14.0)
	else:
		o["depth"] = any_depth(8.0, BAND - 6.0, r)
	return o


static func sy(e: Dictionary) -> float:
	var v: Variant = e.get("standingY")
	return float(v) if v != null else 0.0


static func jy(e: Dictionary) -> float:
	var v: Variant = e.get("jumpY")
	return float(v) if v != null else 0.0


## Up on a floor, a ledge or a ladder: the single line at the back.
static func aloft(e: Dictionary) -> bool:
	return sy(e) < 0 or e.get("climbing") != null


## Move `e.depth` toward `to` by at most `step`.
static func step_depth(e: Dictionary, to: float, step: float) -> void:
	var d := to - dep(e)
	e["depth"] = dep(e) + signf(d) * minf(absf(d), step)


## Keep an actor inside the band (and at the back while aloft).
static func clamp_depth(m: Dictionary, e: Dictionary) -> void:
	if e.get("climbing") != null:
		return                       # the climb slides it to the wall
	if sy(e) < 0:
		e["depth"] = 0.0
		return
	e["depth"] = maxf(0.0, minf(band_of(m), dep(e)))


# ── Fork median ────────────────────────────────────────────────────

static func fork_mid() -> float:
	return Js.rnd(BAND / 2.0)


## Half the median's width.
const FORK_HALF := 7.0


static func in_fork_at(m: Dictionary, x: float) -> bool:
	var f: Variant = m.get("fork")
	return f is Dictionary and m.get("room") == null and x >= float(f["startX"]) and x <= float(f["endX"])


## Hold a squad member on the side of the median it was on.
static func hold_fork(m: Dictionary, p: Dictionary, prev_depth: float) -> void:
	if not in_fork_at(m, float(p["x"])) or aloft(p):
		return
	var mid := fork_mid()
	if prev_depth < mid:
		p["depth"] = minf(dep(p), mid - FORK_HALF)
	else:
		p["depth"] = maxf(dep(p), mid + FORK_HALF)


## The road the lead took (m.fork.road: 0 back, 1 front, set while the
## lead is in the fork). Followers and rescued civilians heading into
## the fork keep to it: their target depth is clamped to that road, and
## they wait at the median's end until they are on it.
static func road_of(d: float) -> int:
	return 0 if d < fork_mid() else 1


static func note_road(m: Dictionary, lead: Dictionary) -> void:
	if in_fork_at(m, float(lead["x"])) and not aloft(lead):
		(m["fork"] as Dictionary)["road"] = road_of(dep(lead))


static func road_clamp(m: Dictionary, x: float, d: float) -> float:
	var f: Variant = m.get("fork")
	if not (f is Dictionary) or m.get("room") != null or (f as Dictionary).get("road") == null \
			or x < float(f["startX"]) - 140 or x > float(f["endX"]):
		return d
	var mid := fork_mid()
	return minf(d, mid - FORK_HALF - 2) if int(f["road"]) == 0 else maxf(d, mid + FORK_HALF + 2)


static func wrong_road(m: Dictionary, p: Dictionary, nx: float) -> bool:
	var f: Variant = m.get("fork")
	return f is Dictionary and (f as Dictionary).get("road") != null \
		and in_fork_at(m, nx) and not in_fork_at(m, float(p["x"])) and road_of(dep(p)) != int(f["road"])


## The dead and the survivors on the ground are held by it too: each
## keeps to the side it was on when the median started spanning its x
## (run after their movement).
static func side_depth(road: int) -> float:
	return fork_mid() - FORK_HALF if road == 0 else fork_mid() + FORK_HALF


static func hold_median(m: Dictionary, list: Variant) -> void:
	if not (list is Array):
		return
	for e: Dictionary in list:
		if e["state"] == "dead" or float(e["hp"]) <= 0:
			continue
		if aloft(e) or not in_fork_at(m, float(e["x"])):
			e.erase("_road")
			continue
		if e.get("_road") == null:
			e["_road"] = road_of(dep(e))
		e["depth"] = minf(dep(e), side_depth(0)) if int(e["_road"]) == 0 else maxf(dep(e), side_depth(1))


## Where an actor on the ground heads for a target at (tx, td) on the
## other road while the median spans the target's x: round the near
## end of the median (just past it), then across to the target's road
## before stepping back in. {} = straight at the target.
const END_GAP := 14.0


static func fork_way(m: Dictionary, e: Dictionary, tx: float, td: float) -> Dictionary:
	var f: Variant = m.get("fork")
	if not (f is Dictionary) or m.get("room") != null or aloft(e) or tx < float(f["startX"]) or tx > float(f["endX"]):
		return {}
	var want := road_of(td)
	var ex := float(e["x"])
	var inside := in_fork_at(m, ex)
	var er: int = int(e["_road"]) if e.get("_road") != null else road_of(dep(e))
	if inside and er == want:
		return {}
	# Outside it: clear of the median's width before stepping in.
	if not inside and (dep(e) <= side_depth(0) if want == 0 else dep(e) >= side_depth(1)):
		return {}
	var d := side_depth(0) - 4 if want == 0 else side_depth(1) + 4
	var sx := float(f["startX"])
	var ex1 := float(f["endX"])
	if not inside:
		return {x = minf(ex + 40, sx - 2) if ex < sx else maxf(ex - 40, ex1 + 2), d = d}
	var a := sx - END_GAP
	var b := ex1 + END_GAP
	return {x = a if absf(ex - a) + absf(tx - a) <= absf(ex - b) + absf(tx - b) else b, d = dep(e)}


# ── Cover ──────────────────────────────────────────────────────────
# Wrecked cars stop bullets fired along their depth, unless the
# shooter is right behind the car (firing over it).
const COVER_W := 24.0
const COVER_D := 10.0


static func cover_of(m: Dictionary) -> Array:
	var out: Array = []
	for o: Dictionary in m.get("obstacles", []):
		if o.get("cover", false):
			out.append(o)
	var al: Variant = m.get("alarm")
	if al is Dictionary and (al as Dictionary).get("depth") != null:
		out.append({x = al["x"], depth = al["depth"], w = 42.0})
	return out


static func cover_stops(m: Dictionary, b: Dictionary) -> Variant:
	if b.get("spit", false) or float(b.get("shooterY", 0.0)) != 0.0:
		return null
	var bx := float(b["x"])
	var ox: float = float(b["ox"]) if b.get("ox") != null else bx
	var bd := float(b["depth"])
	for c: Dictionary in cover_of(m):
		var w: float = float(c["w"]) if c.get("w") else COVER_W
		var cx := float(c["x"])
		if absf(dep(c) - bd) > COVER_D:
			continue
		if maxf(ox, bx) < cx - w or minf(ox, bx) > cx + w:
			continue
		# Point-blank over the bonnet: the car doesn't block it.
		if absf(ox - cx) < w + 14:
			continue
		return c
	return null


## A car between a shooter at (xa, depth d) and xb: AI holds its fire.
static func cover_between(m: Dictionary, xa: float, xb: float, d: float) -> bool:
	return cover_stops(m, {x = xb, ox = xa, depth = d}) != null


# ── Drawing ────────────────────────────────────────────────────────

## atDepth: the transform that puts something drawn standing at
## (x, MGY) standing at (x, MGY + d), scaled for its depth. y_off lifts
## it (floors, jumps) without scaling the lift.
static func at_depth(view: Transform2D, x: float, d: float, y_off: float = 0.0) -> Transform2D:
	var k := depth_sc(d)
	return view * Transform2D(0.0, Vector2(k, k), 0.0, Vector2(x, MGY + d + y_off)) * Transform2D(0.0, Vector2(-x, -MGY))
