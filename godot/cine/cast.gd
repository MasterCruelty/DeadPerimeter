class_name CineCast
## The people of the cinematics, drawn with the game's own painters.
##
## Armed people and the dead are the figures of the siege (soldier(),
## zombie(): People.draw_soldier_body, Zombies.draw_zombie_body). puppet()
## is for acting: the trunk, the head, the arms and the hands of a look
## are separate frames placed on the joints of a pose worked out every
## frame, so somebody can read a phone, scream, be dragged or point
## without a frame per moment.
##
## Everything here runs inside a stage `act` layer.


static func at(v: Transform2D, x: float, y: float, sc: float, facing: float = 1.0, rot: float = 0.0) -> Transform2D:
	return v * Transform2D(rot, Vector2.ZERO).translated(Vector2(x, y)) * Transform2D(Vector2(sc * facing, 0), Vector2(0, sc), Vector2.ZERO)


## A soldier-like record with what the painters read. o: name, id,
## weapon, state, walkPhase, shootAt, police, civilian, unarmed...
static func who(name: String, o: Dictionary = {}) -> Dictionary:
	var s := {id = 0, name = name, weapon = "rifle", hp = 100.0, maxHp = 100.0, ammo = 30, maxAmmo = 30, state = "idle", facing = 1.0,
		walkPhase = 0.0, shootAt = 0.0, reloadStart = 0.0, hurtTimer = 0.0}
	s.merge(o, true)
	return s


## The time of the last shot of a gun firing `on` ms bursts: every `gap`
## ms, `burst` rounds, then a pause of `rest` ms. -1e9 before the first.
static func last_shot(now: float, gap: float, burst: int, rest: float, seed: float = 0.0) -> float:
	var cyc := gap * burst + rest
	var t := fposmod(now + seed * 977.0, cyc)
	return now - (t - floorf(minf(t / gap, burst - 1.0)) * gap)


## Ground covered by one cycle of a walk or a run, at scale 1. A figure
## with `dist` (what it has walked, in shot space) takes its step from it,
## so its feet stay where they land.
const WALK_STEP := 44.0
const RUN_STEP := 92.0
const DEAD_STEP := {run = 84.0, creep = 42.0, stomp = 33.0, waddle = 26.0}


static func dead_step(type: String, id: int) -> float:
	return DEAD_STEP.get((Zombies.zombie_look(type, {id = id})["pose"] as Dictionary).get("gait", ""), 36.0) * bulk_of(type)


static func bulk_of(type: String) -> float:
	return 1.7 if type == "brute" else 1.35 if type == "tank" else 1.0


## Draws the person at (x, y) with shadow and muzzle flash; returns the
## muzzle in shot space (or null).
static func soldier(ci: CanvasItem, v: Transform2D, s: Dictionary, x: float, y: float, sc: float, now: float, shadow: bool = true) -> void:
	var dead: bool = s["state"] == "dead"
	if s.has("dist"):
		s["walkPhase"] = float(s["dist"]) / (WALK_STEP * sc) * TAU - now / 300.0
	if shadow:
		ci.draw_set_transform_matrix(v)
		Fx.contact_shadow(ci, x, y + 1.0, sc, 26.0 if dead else 15.0)
	if s["state"] == "walk" and sc < 1.25:
		# Every other frame of the step, as the crowds of the dead.
		var ph := float(s["walkPhase"])
		now = ((floorf((now / 300.0 + ph) / TAU * People.WALK_FRAMES / 2.0) * 2.0 + 0.02) * TAU / People.WALK_FRAMES - ph) * 300.0
	var xf := at(v, x, y, sc, float(s.get("facing", 1.0)))
	var R := People.draw_soldier_body(ci, s, now, xf, shadow)
	var shot := float(s.get("shootAt", 0.0))
	if shot > 0.0 and not R.is_empty() and s["state"] == "shoot":
		SiegeView._flash(ci, xf, R, s["weapon"], shot, now, 10.0 if Weapons.base_of(s["weapon"]) == "pistol" else 15.0, false)
		casing(ci, xf, R, shot, now)
	ci.draw_set_transform_matrix(v)


## Where the muzzle of a soldier drawn like that is, for lights and
## tracers. Works out the pose, draws nothing.
static func muzzle(s: Dictionary, x: float, y: float, sc: float, now: float) -> Vector2:
	var P := People.armed_pose(s, now)
	var m: Vector2 = (P["anchor"] as Vector2) + Weapons.wpt(s["weapon"], "muzzle").rotated(float(P["tilt"]))
	return Vector2(x, y) + Vector2(m.x * float(s.get("facing", 1.0)), m.y) * sc


## The brass of the last shot, spinning out over the shoulder.
static func casing(ci: CanvasItem, xf: Transform2D, R: Dictionary, shot: float, now: float) -> void:
	var t := (now - shot) / 1000.0
	if t < 0.02 or t > 0.62:
		return
	var o := (R["anchor"] as Vector2) + Vector2(4.0, -4.0)
	var side := CineAir.rnd(int(shot) % 9973, 1)
	var p := o + Vector2(-(16.0 + 14.0 * side) * t, -(46.0 + 20.0 * side) * t + 150.0 * t * t)
	ci.draw_set_transform_matrix(xf * Transform2D(t * 21.0 + side * 6.0, p))
	ci.draw_rect(Rect2(-1.3, -0.5, 2.6, 1.0), Color("#d9b04c"))
	ci.draw_rect(Rect2(-1.3, -0.5, 2.6, 0.4), Color("#fff0b0"))


## The faces a crowd is made of: few, so the shots share their frames.
static func crowd(i: int) -> int:
	return [7, 5, 2, 14, 3, 9, 21][posmod(i, 7)]


## `now` held to every other frame of the walk or the attack: a crowd
## needs half the paintings, and a slow sway of the body (zombie()) keeps
## it moving in between.
static func _half_rate(z: Dictionary, now: float) -> float:
	var anim := "attack" if z["state"] == "attack" else "walk"
	var speed := 260.0 if anim == "attack" else 230.0 if z["type"] == "runner" else 420.0
	var n: int = Zombies.FR[anim]
	var ph := float(z["walkPhase"])
	var x := (now / speed + ph) / TAU * n
	return ((floorf(x / 2.0) * 2.0 + 0.02) * TAU / n - ph) * speed


static func zombie(ci: CanvasItem, v: Transform2D, id: int, type: String, x: float, y: float, sc: float, now: float, o: Dictionary = {}) -> void:
	var z := {id = id, type = type, state = "walk", facing = -1.0, walkPhase = id * 0.7, deadAt = 0.0, hurtTimer = 0.0, hp = 1.0, maxHp = 1.0}
	z.merge(o, true)
	var bulk := bulk_of(type)
	if z.has("dist"):
		z["walkPhase"] = id * 0.7 + float(z["dist"]) / (dead_step(type, id) * sc) * TAU - now / (230.0 if type == "runner" else 420.0)
	if z.has("rise"):
		# Getting up: the fall backwards, 0..1.
		z["state"] = "dead"
		z["deadAt"] = now - Zombies.FALL_MS * clampf(1.0 - float(z["rise"]), 0.0, 1.0)
	var dead: bool = z["state"] == "dead"
	ci.draw_set_transform_matrix(v)
	Fx.contact_shadow(ci, x, y + 1.0, sc * bulk, 26.0 if dead else 15.0)
	var rot := float(z.get("rot", 0.0))
	if z["state"] == "walk" or z["state"] == "attack":
		rot += 0.028 * sin(now / 210.0 + id) * float(z["facing"])
		now = _half_rate(z, now)
	# The same dead in every run: not the day's pool of the siege.
	var pool := Zombies.pool_offset
	Zombies.pool_offset = 0
	Zombies.draw_zombie_body(ci, z, now, at(v, x, y, sc * bulk, float(z["facing"]), rot), true)
	Zombies.pool_offset = pool
	ci.draw_set_transform_matrix(v)


# ── Puppet ─────────────────────────────────────────────────────────

static func trunk(look: Dictionary) -> SpriteCache.Frame:
	return SpriteCache.frame("pt|" + str(look["key"]), Rect2(-20, -36, 40, 46), func(T: VecCanvas) -> void:
		var G := Humanoid.rig({lean = 0.0, head = 0.0, legF = Vector2.ZERO, legB = Vector2.ZERO})
		T.translate(-G.hip.x, -G.hip.y)
		Humanoid.paint_neck(T, G, look)
		Humanoid.paint_torso(T, G, look)
		Humanoid.paint_collar(T, G, look), 2.0, true)


static func legs(look: Dictionary, key: String, f: Vector2, b: Vector2) -> SpriteCache.Frame:
	return SpriteCache.frame("pl|%s|%s" % [look["key"], key], Rect2(-26, -10, 56, 42), func(T: VecCanvas) -> void:
		var G := Humanoid.rig({lean = 0.0, head = 0.0, legF = f, legB = b})
		T.translate(-G.hip.x, -G.hip.y)
		Humanoid.paint_leg(T, G, G.leg_b, look, true)
		Humanoid.paint_leg(T, G, G.leg_f, look, false), 1.6, true)


## Leg poses by name: [front (thigh, knee), back].
const LEGS := {
	stand = [Vector2(0.24, 0.2), Vector2(-0.22, 0.12)], brace = [Vector2(0.52, 0.66), Vector2(-0.42, 0.3)],
	kneel = [Vector2(1.25, 1.35), Vector2(0.12, 1.62)], sit = [Vector2(1.5, 1.45), Vector2(1.36, 1.3)],
	sprawl = [Vector2(1.2, 0.5), Vector2(0.9, 1.1)], kick = [Vector2(1.45, 0.25), Vector2(1.0, 1.35)],
}


static func _rig(o: Dictionary) -> Humanoid.Rig:
	return Humanoid.rig({lean = float(o.get("lean", 0.05)), head = float(o.get("turn", 0.0)), legF = Vector2.ZERO, legB = Vector2.ZERO})


static func _gun_at(G: Humanoid.Rig, gun: Dictionary) -> Transform2D:
	return Transform2D(float(gun["tilt"]), G.shoulder + (gun.get("butt", People.POCKET) as Vector2)) * Transform2D(0.0, -Weapons.wpt(gun["w"], "butt"))


## Where a point of the gun in a puppet's hands is; same xf and o.
static func gun_point(xf: Transform2D, o: Dictionary, p: Vector2) -> Vector2:
	var G := _rig(o)
	return xf * (_gun_at(G, o["gun"]) * p - G.hip)


## What `near` must be for the near hand to be at `p`.
static func near_to(xf: Transform2D, o: Dictionary, p: Vector2) -> Vector2:
	var G := _rig(o)
	return xf.affine_inverse() * p + G.hip - G.shoulder - Vector2(1.6, 1.2)


## A person acting. `xf` places the hip. o:
##   lean, turn (of the head), mood, legs (name in LEGS, or ""),
##   near, far: Vector2 the hand reaches for, from the shoulder
##   near_hand, far_hand: kind of hand; near_ang, far_ang: its angle
##   bend (+1 elbow down, -1 up), far_bend
##   held: Callable(ci, Transform2D at the near hand), drawn under it
##   far_held: the same for the far hand
##   gun: {w, tilt, butt: Vector2 of the stock's end from the shoulder,
##     slide}: a gun in both hands as the soldiers hold it; the arms and
##     hands follow it
##   breath: 0..1 (chest), head_k: size of the head (children)
static func puppet(ci: CanvasItem, xf: Transform2D, look: Dictionary, o: Dictionary) -> void:
	var lean: float = o.get("lean", 0.05)
	var G := _rig(o)
	xf = xf * Transform2D(0.0, -G.hip)
	var D := Humanoid.BODY
	var lg: String = o.get("legs", "")
	var sh_far := G.shoulder + Vector2(-1.0, 0.6)
	var sh_near := G.shoulder + Vector2(1.6, 1.2)
	var far_a := Humanoid.ik(sh_far, sh_far + (o.get("far", Vector2(3, 18)) as Vector2), D["upper"], D["fore"], o.get("far_bend", 1.0))
	var near_a := Humanoid.ik(sh_near, sh_near + (o.get("near", Vector2(4, 18)) as Vector2), D["upper"], D["fore"], o.get("bend", 1.0))
	var gun: Dictionary = o.get("gun", {})
	var w: String = gun.get("w", "")
	var tilt: float = gun.get("tilt", 0.0)
	var at_gun := Transform2D.IDENTITY
	if w != "":
		at_gun = _gun_at(G, gun)
		var pistol := Weapons.base_of(w) == "pistol"
		far_a = Humanoid.ik(G.shoulder + (People.FAR_SHOULDER_PISTOL if pistol else People.FAR_SHOULDER), at_gun * Weapons.wpt(w, "fore"), D["upper"], D["fore"], 1.0)
		near_a = Humanoid.ik(G.shoulder + People.NEAR_SHOULDER, at_gun * Weapons.wpt(w, "grip"), D["upper"], D["fore"], 1.0)
		o = o.merged({far_hand = "palm" if pistol else "under", far_ang = tilt, near_hand = "wrist" if w in Weapons.WRIST else "trigger", near_ang = tilt})
	var far_ang: float = o.get("far_ang", (far_a.hand - far_a.elbow).angle())
	var near_ang: float = o.get("near_ang", (near_a.hand - near_a.elbow).angle())
	LivePaint.arm(ci, G, far_a, look, true, xf, "none")
	if o.has("far_held"):
		(o["far_held"] as Callable).call(ci, xf * Transform2D(far_ang, far_a.hand))
	LivePaint.blit(ci, People.hand_frame(look, o.get("far_hand", "fist"), true), xf * Transform2D(far_ang, far_a.hand))
	var hip := xf * Transform2D(0.0, G.hip)
	if lg != "":
		var fb: Array = o["legs_at"] if o.has("legs_at") else LEGS[lg]
		LivePaint.blit(ci, legs(look, lg, fb[0], fb[1]), hip)
	var br: float = o.get("breath", 0.0)
	LivePaint.blit(ci, trunk(look), hip * Transform2D(Vector2(1.0 + 0.012 * br, 0.0).rotated(lean), Vector2(0.0, 1.0 + 0.02 * br).rotated(lean), Vector2.ZERO))
	var hk: float = o.get("head_k", 1.0)
	LivePaint.blit(ci, People.head_frame(look, o.get("mood", "calm")), xf * People.head_xf(G) * Transform2D(0.0, Vector2(hk, hk), 0.0, Vector2(0, -2.0 * (hk - 1.0))))
	if o.has("over"):
		(o["over"] as Callable).call(ci, xf, G)
	if w != "":
		LivePaint.blit(ci, People.gun_frame(w), xf * at_gun)
		if Weapons.TRAVEL.has(w):
			LivePaint.blit(ci, People.gun_part_frame(w), xf * at_gun * Transform2D(0.0, Vector2(-float(gun.get("slide", 0.0)), 0.0)))
		if o["far_hand"] == "under":
			LivePaint.blit(ci, People.hand_frame(look, "tips", true), xf * Transform2D(tilt, far_a.hand))
	var hand := xf * Transform2D(near_ang, near_a.hand)
	if o.has("held"):
		(o["held"] as Callable).call(ci, hand)
	LivePaint.arm(ci, G, near_a, look, false, xf, "none")
	LivePaint.blit(ci, People.hand_frame(look, o.get("near_hand", "fist"), false), hand)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


const RUN_FRAMES := 8


## Somebody walking with something to do with the hands: feet at (x, y),
## `dist` walked so far. o: as puppet().
static func stroller(ci: CanvasItem, v: Transform2D, look: Dictionary, x: float, y: float, sc: float, facing: float, dist: float, o: Dictionary = {}) -> void:
	var phase := dist / (WALK_STEP * sc)
	var f := posmod(int(phase * RUN_FRAMES), RUN_FRAMES)
	var pose := Humanoid.walk_pose(float(f) / RUN_FRAMES)
	var G := Humanoid.rig(pose)
	var sw := sin(phase * TAU)
	ci.draw_set_transform_matrix(v)
	Fx.contact_shadow(ci, x, y + 1.0, sc, 14.0)
	var p := {lean = pose["lean"], legs = "step%d" % f, legs_at = [pose["legF"], pose["legB"]], near = Vector2(3.0 - sw * 8.0, 18.0), far = Vector2(3.0 + sw * 8.0, 18.0)}
	p.merge(o, true)
	puppet(ci, at(v, x, y, sc, facing) * Transform2D(0.0, G.hip), look, p)
	ci.draw_set_transform_matrix(v)


## A person going down backwards: `k` 0 on their feet, 1 on the ground
## (the game's own fall). For a body that was acting until then.
static func fallen(ci: CanvasItem, v: Transform2D, look: Dictionary, x: float, y: float, sc: float, facing: float, k: float) -> void:
	ci.draw_set_transform_matrix(v)
	Fx.contact_shadow(ci, x, y + 1.0, sc, lerpf(15.0, 26.0, k))
	var f := People.corpse_frame(look) if k >= 1.0 else People.fall_frame(look, int(clampf(k, 0.0, 0.99) * People.FALL_FRAMES))
	LivePaint.blit(ci, f, at(v, x, y, sc, facing))
	ci.draw_set_transform_matrix(v)


## Somebody running for their life: feet at (x, y). phase in strides.
## o: as puppet(), and `lead`: Vector2 the near hand is pulled towards.
static func runner(ci: CanvasItem, v: Transform2D, look: Dictionary, x: float, y: float, sc: float, facing: float, phase: float, o: Dictionary = {}) -> void:
	var f := posmod(int(phase * RUN_FRAMES), RUN_FRAMES)
	var pose := Humanoid.walk_pose(float(f) / RUN_FRAMES, {stride = 0.88, knee = 1.5})
	var G := Humanoid.rig(pose)
	var w := phase * TAU
	var hop := -absf(sin(w)) * 2.4
	ci.draw_set_transform_matrix(v)
	Fx.contact_shadow(ci, x, y + 1.0, sc, 14.0)
	var p := {lean = 0.34 + 0.05 * sin(w * 2.0), turn = -0.22, legs = "run%d" % f, legs_at = [pose["legF"], pose["legB"]],
		near = Vector2(9.0 - sin(w) * 11.0, 9.0 + cos(w) * 3.0), far = Vector2(9.0 + sin(w) * 11.0, 9.0 - cos(w) * 3.0), mood = "shout"}
	p.merge(o, true)
	puppet(ci, at(v, x, y, sc, facing) * Transform2D(0.0, G.hip + Vector2(0, hop)), look, p)
	ci.draw_set_transform_matrix(v)


## A look of the game's table with some of it changed, under its own key.
static func look(kind: String, seed: int, tag: String, o: Dictionary = {}) -> Dictionary:
	var key := "cine|%s|%d|%s" % [kind, seed, tag]
	var l: Dictionary = _looks.get(key, {})
	if l.is_empty():
		l = Humanoid.human_look(kind, seed)
		l.merge(o, true)
		l["key"] = key
		_looks[key] = l
	return l


static var _looks: Dictionary[String, Dictionary] = {}


# ── Blood ──────────────────────────────────────────────────────────

## A spurt from p along `ang`: `age` ms since the wound. Drops thrown out
## in a fan, each a streak along its own fall, thinning as they go.
static func spurt(ci: CanvasItem, v: Transform2D, p: Vector2, ang: float, k: float, age: float, i: int) -> void:
	if age < 0.0 or age > 520.0:
		return
	ci.draw_set_transform_matrix(v)
	var fade := minf(1.0, (520.0 - age) / 170.0)
	for j in 11:
		var t := (age - j * 9.0) / 1000.0
		if t <= 0.0:
			continue
		var r := CineAir.rnd(i * 17 + j, 5)
		var a := ang + (CineAir.rnd(i * 17 + j, 6) - 0.5) * 0.85
		var vel := Vector2(cos(a), sin(a)) * (46.0 + 96.0 * r) * k
		var g := Vector2(0, 250.0 * k)
		var q := p + vel * t + g * t * t * 0.5
		var u := (vel + g * t).normalized()
		var n := Vector2(-u.y, u.x) * (0.55 + 0.75 * CineAir.rnd(i * 17 + j, 7)) * k * (1.0 - 0.9 * t)
		var tail := q - u * (3.0 + 7.0 * r) * k * (1.0 - t)
		ci.draw_colored_polygon(PackedVector2Array([tail, q - n, q + u * n.length() * 1.1, q + n]), Color(0.42, 0.03, 0.03, fade))
		ci.draw_colored_polygon(PackedVector2Array([tail.lerp(q, 0.4), q - n * 0.5, q + u * n.length() * 0.5, q + n * 0.25]), Color(0.72, 0.12, 0.09, fade))
