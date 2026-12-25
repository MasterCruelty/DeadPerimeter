class_name People
## Human actors (from src/render/actors/people.js, repainted): soldiers,
## survivors, the Compact, bandits, police. The body (legs, torso, head)
## is a cached frame per look, animation and frame; the arms are cached
## in bone space and placed live on the joints (LivePaint.arm), so they
## stay locked to a gun that recoils, tilts for a reload or swings a
## blade. Who looks like what is decided by look_seed as in the React
## build, so a person has the same face, build and kit everywhere.

const BOX_STAND := Rect2(-30, -74, 70, 80)
## Arms + weapon reach further forward than the body.
const BOX_ARMS := Rect2(-30, -74, 84, 80)
const WALK_FRAMES := 16
const IDLE_FRAMES := 4

static var _looks: Dictionary[String, Dictionary] = {}


## A drawable layer: the cache key, the box and the painter.
class Layer:
	extends RefCounted
	var key: String
	var box: Rect2
	var paint: Callable

	static func of(k: String, b: Rect2, p: Callable) -> Layer:
		var l := Layer.new()
		l.key = k
		l.box = b
		l.paint = p
		return l


static func look_of(kind: String, seed: int, extra: Dictionary = {}) -> Dictionary:
	var key := "%s|%d|%s" % [kind, seed, JSON.stringify(extra) if not extra.is_empty() else ""]
	var l: Dictionary = _looks.get(key, {})
	if l.is_empty():
		l = Humanoid.human_look(kind, seed, extra)
		l["key"] = key
		_looks[key] = l
	return l


## A sortie works on copies of the soldiers (origId = the soldier at the
## fort); the look is seeded from the original so a soldier looks the
## same everywhere.
static func look_id(s: Dictionary) -> int:
	for k: String in ["lookId", "origId", "id"]:
		if s.get(k) != null:
			return int(s[k])
	return 0


static func look_seed(s: Dictionary) -> int:
	return Humanoid.hash_of("%s|%d" % [s.get("name", ""), look_id(s)])


static func actor_kind(a: Dictionary) -> String:
	if a.get("compact", false):
		return "guard"
	if a.get("police", false):
		return "swat" if a.get("swat", false) else "police"
	if a.get("bandit", false):
		return "bandit"
	if a.get("civilian", false):
		return "civilian"
	if a.get("veteran", false):
		return "veteran"
	return "recruit"


static func paint_body(T: VecCanvas, G: Humanoid.Rig, look: Dictionary, expr: Dictionary = {}) -> void:
	paint_trunk(T, G, look)
	Humanoid.paint_skull(T, G, look, expr)


## Legs, torso and neck.
static func paint_trunk(T: VecCanvas, G: Humanoid.Rig, look: Dictionary) -> void:
	Humanoid.paint_leg(T, G, G.leg_b, look, true)
	Humanoid.paint_leg(T, G, G.leg_f, look, false)
	# The shoulders and the collar close over the neck.
	Humanoid.paint_neck(T, G, look)
	Humanoid.paint_torso(T, G, look)
	Humanoid.paint_collar(T, G, look)


## How people stand when nothing happens, by look["stance"]: at ease,
## upright, braced low, weight on the back leg.
const STANCES := [
	{lean = 0.07, legF = Vector2(0.34, 0.42), legB = Vector2(-0.3, 0.1)},
	{lean = 0.03, head = 0.03, legF = Vector2(0.14, 0.1), legB = Vector2(-0.2, 0.12)},
	{lean = 0.15, head = -0.05, legF = Vector2(0.52, 0.66), legB = Vector2(-0.4, 0.34)},
	{lean = -0.01, head = 0.06, legF = Vector2(0.42, 0.2), legB = Vector2(-0.1, 0.3)},
]
## Extra dip of the gun at rest, per stance.
const STANCE_TILT := [0.0, 0.3, -0.06, 0.16]


static func pose_of(anim: String, frame: int, stance: int = 0) -> Dictionary:
	match anim:
		# Blade: guard, half way, full lunge.
		"melee":
			return Humanoid.stand_pose(0.0, [{lean = 0.1, head = 0.0, legF = Vector2(0.46, 0.6), legB = Vector2(-0.34, 0.3)},
				{lean = 0.26, head = -0.12, legF = Vector2(0.62, 0.66), legB = Vector2(-0.5, 0.22)}, {lean = 0.42, head = -0.26, legF = Vector2(0.86, 0.9), legB = Vector2(-0.68, 0.12)}][frame])
		# Knees give and the shoulders close over the gun being loaded.
		"brace":
			return Humanoid.stand_pose(0.0, [{lean = 0.12, head = 0.16, legF = Vector2(0.4, 0.52), legB = Vector2(-0.32, 0.26)}, {lean = 0.17, head = 0.24, legF = Vector2(0.48, 0.7), legB = Vector2(-0.36, 0.4)}][frame])
		# Grenade: leaning back, then through.
		"throw":
			return Humanoid.stand_pose(0.0, [{lean = -0.16, head = 0.06, legF = Vector2(0.5, 0.2), legB = Vector2(-0.16, 0.42)}, {lean = 0.36, head = -0.2, legF = Vector2(0.66, 0.6), legB = Vector2(-0.6, 0.2)}][frame])
		"hurt":
			return Humanoid.stand_pose(0.0, {lean = -0.14, head = -0.1, legF = Vector2(0.5, 0.74), legB = Vector2(-0.12, 0.5)})
		"walk": return Humanoid.walk_pose(float(frame) / WALK_FRAMES)
		"kneel": return Humanoid.kneel_pose(float(frame) / IDLE_FRAMES)
		"roll": return Humanoid.roll_pose()
		"aim": return Humanoid.stand_pose(float(frame) / IDLE_FRAMES, {lean = 0.18, head = 0.22, legF = Vector2(0.42, 0.46), legB = Vector2(-0.36, 0.16)})
	return Humanoid.stand_pose(float(frame) / IDLE_FRAMES, STANCES[stance])


static func body_layer(look: Dictionary, anim: String, frame: int) -> Layer:
	return Layer.of("h|%s|%s|%d" % [look["key"], anim, frame], BOX_STAND, func(T: VecCanvas) -> void:
		paint_body(T, Humanoid.rig(pose_of(anim, frame, look.get("stance", 0))), look))


## Animation and frame from the clock (animOf in the React code).
static func anim_of(a: Dictionary, now: float, moving: bool) -> Dictionary:
	var phase: float = a.get("walkPhase", 0.0)
	if moving:
		var p := fposmod((now / 300.0 + phase) / TAU, 1.0)
		return {anim = "walk", frame = int(p * WALK_FRAMES) % WALK_FRAMES}
	var q := fposmod((now / 900.0 + phase) / TAU, 1.0)
	var f := int(q * IDLE_FRAMES) % IDLE_FRAMES
	if a.get("kneel", false):
		return {anim = "kneel", frame = f}
	if a.get("_aim", false):
		return {anim = "aim", frame = f}
	return {anim = "idle", frame = f}


## Layers of an armed soldier at time `now` (ms), back to front, plus
## where the gun sits: {layers, anchor, tilt, rcl}.
static func soldier_layers(s: Dictionary, now: float) -> Dictionary:
	var look := soldier_look(s)
	var state: String = s.get("state", "idle")
	var is_walk := state == "walk"
	var is_shoot := state == "shoot"
	# "Aiming" while engaged (shot in the last ~1.3 s); otherwise low ready.
	var since_shot := now - float(s.get("shootAt", -1e9))
	var aim_k := 1.0 if is_shoot else clampf(1.0 - (since_shot - 1300.0) / 250.0, 0.0, 1.0)
	var a := s.duplicate()
	a["_aim"] = not is_walk and aim_k > 0.5
	var am := anim_of(a, now, is_walk)
	var anim: String = am["anim"]
	var frame: int = am["frame"]
	var w: String = s.get("weapon", "rifle")
	var is_pistol := Weapons.base_of(w) == "pistol"
	var rcl := maxf(0.0, 1.0 - (now - float(s.get("shootAt", 0.0))) / 185.0) * 3.0 if is_shoot else 0.0
	# Long guns pivot on the shoulder pocket; aimed = level, low ready =
	# muzzle dipped.
	var tilt := (1.0 - aim_k) * (0.62 if is_pistol else 0.36)
	if is_shoot:
		tilt -= rcl * (0.09 if is_pistol else 0.02)   # muzzle climb
	tilt = snappedf(tilt, 0.02)
	rcl = snappedf(rcl, 0.5)
	aim_k = snappedf(aim_k, 0.05)
	var rig := arms_rig(w, anim, frame, tilt, rcl, aim_k, since_shot)
	var arms := Layer.of("ha|%s|%s|%s|%d|%.2f|%.1f|%.2f|%d" % [look["key"], w, anim, frame, tilt, rcl, aim_k, _pump_step(w, since_shot)], BOX_ARMS,
		func(T: VecCanvas) -> void:
			var G: Humanoid.Rig = rig["G"]
			Humanoid.paint_arm(T, G, rig["far"], look, true)
			var anchor: Vector2 = rig["anchor"]
			T.save()
			T.translate(anchor.x, anchor.y)
			T.rotate(tilt)
			Weapons.draw(T, w, rcl)
			T.restore()
			Humanoid.paint_arm(T, G, rig["near"], look, false))
	return {layers = [body_layer(look, anim, frame), arms], anchor = rig["anchor"], tilt = tilt, rcl = rcl}


# The shotgun's pump racks after each shot (8 cached steps).
static func _pump_step(w: String, since_shot: float) -> int:
	if w != "shotgun" or since_shot <= 120.0 or since_shot >= 520.0:
		return 0
	return 1 + int((since_shot - 120.0) / 50.0)


## The gun is held right-handed. Facing +x the right side is the near one:
## that hand is on the trigger, the far one lifts the fore-end. The body
## stands bladed, so the far shoulder is ahead of the other. From
## Rig.shoulder: both arms' roots, and the pocket the butt sits in.
const NEAR_SHOULDER := Vector2(0.0, 1.2)
const FAR_SHOULDER := Vector2(5.4, 1.2)
const FAR_SHOULDER_PISTOL := Vector2(2.6, 1.0)
const POCKET := Vector2(2.4, -2.5)


## Rig of the gun and both arms (the armed branch of drawSoldierBody).
static func arms_rig(w: String, anim: String, frame: int, tilt: float, rcl: float, aim_k: float, since_shot: float) -> Dictionary:
	var D := Humanoid.BODY
	var G := Humanoid.rig(pose_of(anim, frame))
	var is_pistol := Weapons.base_of(w) == "pistol"
	var butt := Weapons.wpt(w, "butt")
	var pivot: Vector2
	if is_pistol:
		# Two-handed pistol at arm's length, eye level when aimed.
		var reach := 13.0 - (1.0 - aim_k) * 3.0
		pivot = Vector2(G.shoulder.x + reach, G.shoulder.y - 2.0 + (1.0 - aim_k) * 5.0)
	else:
		pivot = G.shoulder + POCKET
	var c := cos(tilt)
	var sn := sin(tilt)
	var to_world := func(p: Vector2) -> Vector2:
		var x := p.x - butt.x - rcl
		var y := p.y - butt.y
		return Vector2(pivot.x + x * c - y * sn, pivot.y + x * sn + y * c)
	var origin: Vector2 = to_world.call(Vector2.ZERO)
	var anchor := origin + Vector2(rcl * c, rcl * sn)
	var near_t: Vector2 = to_world.call(Weapons.wpt(w, "grip"))
	var fore := Weapons.wpt(w, "fore")
	var step := _pump_step(w, since_shot)
	if step > 0:
		fore.x -= sin(((step - 0.5) * 50.0 / 400.0) * PI) * 5.0
	var far_t: Vector2 = to_world.call(fore)
	return {
		G = G, anchor = anchor,
		far = Humanoid.ik(G.shoulder + (FAR_SHOULDER_PISTOL if is_pistol else FAR_SHOULDER), far_t, D["upper"], D["fore"], 1.0),
		near = Humanoid.ik(G.shoulder + NEAR_SHOULDER, near_t, D["upper"], D["fore"], 1.0),
	}


## Soft contact shadow under an actor (dContactShadow).
static func shadow_layer(w: float) -> Layer:
	return Layer.of("shadow|%.1f" % w, Rect2(-w, -w * 0.28, w * 2.0, w * 0.56), func(T: VecCanvas) -> void:
		T.fill_style = T.radial_gradient(0.0, 0.0, 0.0, 0.0, 0.0, w) \
			.add_stop(0.0, Paint.rgba(0, 0, 0, 0.55)).add_stop(1.0, Paint.rgba(0, 0, 0, 0.0))
		T.scale(1.0, 0.28)
		T.fill_rect(-w, -w, w * 2.0, w * 2.0))


## Draws layers with the actor's origin at `xf` in `ci`'s space.
static func draw_layers(ci: CanvasItem, layers: Array, xf: Transform2D, res: float = 1.5) -> void:
	for l: Layer in layers:
		SpriteCache.blit(ci, SpriteCache.frame(l.key, l.box, l.paint, res), xf)


## Paints layers into one canvas (comparison renders, previews).
static func paint_layers(T: VecCanvas, layers: Array) -> void:
	for l: Layer in layers:
		T.save()
		l.paint.call(T)
		T.restore()


# ── Live drawing for the siege (drawSoldierBody, drawHostileBody) ──
# Body, corpse, gun and melee weapon are cached frames; the arms are
# drawn live (LivePaint) so they stay locked to a gun that recoils,
# tilts for a reload or swings a blade, as in the React build. `xf` maps
# actor space (feet at the origin, facing +x) to the canvas item.

const BOX_DEAD := Rect2(-90, -40, 126, 54)
const BOX_FALL := Rect2(-90, -80, 136, 94)
const FALL_FRAMES := 6
const BOX_WPN := Rect2(-17, -12, 60, 24)
const BOX_HEAD := Rect2(-17, -20, 34, 40)
const BOX_MELEE := Rect2(-8, -8, 36, 19)
const BOX_BAGS := Rect2(-26, -12, 50, 21)


## The names women go by, in the squad and among the survivors.
const WOMEN := ["Iris", "Nova", "Sierra", "Lena", "Rosa", "Nora", "Ada"]


static func _extra_of(s: Dictionary) -> Dictionary:
	var extra := {}
	if WOMEN.has(s.get("name")):
		extra["woman"] = true
	if s.get("jacket"):
		extra["jacket"] = s["jacket"]
	if s.get("colonel", false):
		extra["officer"] = true
	if actor_kind(s) in ["recruit", "veteran"] and DRoles.ROLES.has(s.get("role", "")):
		extra["role"] = s["role"]
		extra["tier"] = gear_tier(s)
	return extra


## How far a soldier's kit has come: 0 the band and the bag of the role,
## 1 (level 3) its headgear, 2 (level 5) the full kit.
static func gear_tier(s: Dictionary) -> int:
	var lv := DProgression.level_of(s)
	return 2 if lv >= 5 else 1 if lv >= 3 else 0


## The look of a soldier-like actor (field, sortie, radio portrait).
static func soldier_look(s: Dictionary) -> Dictionary:
	return look_of(actor_kind(s), look_seed(s), _extra_of(s))


## A rig rotated by th around the feet and moved by (dx, dy) (corpses).
static func rotate_geom(G: Humanoid.Rig, th: float, dx: float, dy: float) -> Humanoid.Rig:
	var xf := Transform2D(th, Vector2(dx, dy))
	var R := Humanoid.Rig.new()
	R.d = G.d
	R.hip = xf * G.hip
	R.neck = xf * G.neck
	R.shoulder = xf * G.shoulder
	R.head_c = xf * G.head_c
	R.up = G.up.rotated(th)
	R.head_ang = G.head_ang + th
	R.lean = G.lean
	for pair: Array in [[G.leg_f, "f"], [G.leg_b, "b"]]:
		var L: Humanoid.Leg = pair[0]
		var n := Humanoid.Leg.new()
		n.knee = xf * L.knee
		n.ankle = xf * L.ankle
		n.shin = L.shin - th
		n.foot = (L.shin if L.foot == INF else L.foot) - th
		if pair[1] == "f":
			R.leg_f = n
		else:
			R.leg_b = n
	return R


static func _rot_arm(a: Humanoid.Arm, th: float, dx: float, dy: float) -> Humanoid.Arm:
	var xf := Transform2D(th, Vector2(dx, dy))
	return Humanoid.Arm.of(xf * a.elbow, xf * a.hand)


## The final pose of a body on the ground, one of three: arm thrown over
## the head, folded on its side, sprawled. Poses are given standing and
## laid down by fall_rig.
static func lie_pose(h: int) -> Dictionary:
	match h % 3:
		0: return {pose = {lean = 0.0, head = 0.12, legF = Vector2(0.1, 0.16), legB = Vector2(-0.06, 0.04), drop = 0.0}, af = Vector2(2.75, 0.25), ab = Vector2(-0.12, 0.15)}
		1: return {pose = {lean = 0.1, head = 0.3, legF = Vector2(0.62, 1.05), legB = Vector2(0.2, 0.5), drop = 0.0}, af = Vector2(0.42, 2.2), ab = Vector2(-0.12, 0.2)}
	return {pose = {lean = -0.06, head = -0.16, legF = Vector2(0.44, 0.8), legB = Vector2(-0.04, 0.02), drop = 0.0}, af = Vector2(0.06, 0.12), ab = Vector2(2.7, 0.3)}


## A body falling, t = 0..1: from the pose `from` (arms: shoulder and
## elbow angles) the knees give, the trunk goes over backwards about the
## feet, the arms fly up late, and it settles as `lie` on the ground.
static func fall_rig(from: Dictionary, af: Vector2, ab: Vector2, lie: Dictionary, t: float, dims: Dictionary = Humanoid.BODY, thick: float = 0.0) -> Dictionary:
	var to: Dictionary = lie["pose"]
	var turn := t * t * (1.9 - 0.9 * t)
	# A small bounce as the back meets the ground.
	var bounce := sin(clampf((t - 0.78) / 0.22, 0.0, 1.0) * PI) * 0.05
	var k := smoothstep(0.15, 1.0, t)
	var buckle := sin(minf(1.0, t * 1.25) * PI)
	var lerp2 := func(key: String) -> Vector2: return (from[key] as Vector2).lerp(to[key], k)
	var pose := {
		lean = lerpf(from["lean"], to["lean"], k) - buckle * 0.18, head = lerpf(from["head"], to["head"], k) + buckle * 0.4,
		legF = lerp2.call("legF") + Vector2(0.62, 1.15) * buckle * 0.75, legB = lerp2.call("legB") + Vector2(0.4, 0.95) * buckle * 0.75,
		drop = 0.0, hx = 0.0,
	}
	var G0 := Humanoid.rig(pose, dims)
	var fly := sin(clampf(t * 1.15, 0.0, 1.0) * PI)
	var a1 := af.lerp(lie["af"], k) + Vector2(0.9, -0.5) * fly
	var a2 := ab.lerp(lie["ab"], k) + Vector2(1.1, -0.3) * fly
	# `prone`: over the toes and down on the face.
	var th := (PI / 2.0 if lie.get("prone", false) else -PI / 2.0) * (turn - bounce)
	# Thick backs lie higher off the ground.
	var dy := -(7.0 + thick) * turn
	return {G = rotate_geom(G0, th, 0.0, dy), armF = _rot_arm(Humanoid.fk_arm(G0, a1.x, a1.y), th, 0.0, dy), armB = _rot_arm(Humanoid.fk_arm(G0, a2.x, a2.y), th, 0.0, dy)}


## Blood spreading under a body that lies along -x.
static func paint_pool(T: VecCanvas, col: Color) -> void:
	Paint.detail(T, func(g: VecCanvas) -> void:
		for e: Array in [[-32.0, 0.0, 25.0, 4.6], [-46.0, 1.4, 13.0, 3.2], [-18.0, 1.8, 14.0, 3.0]]:
			g.fill_style = col
			g.begin_path()
			g.ellipse(float(e[0]), float(e[1]), e[2], e[3], 0.0, 0.0, TAU)
			g.fill()
		g.fill_style = Color(Paint.shade(col, 0.3), 0.35)
		g.begin_path()
		g.ellipse(-26.0, 2.4, 13.0, 0.8, 0.0, 0.0, TAU)
		g.fill())


static func _paint_fall(T: VecCanvas, look: Dictionary, t: float) -> void:
	var r := fall_rig(Humanoid.stand_pose(), Vector2(0.9, -0.6), Vector2(0.7, -0.5), lie_pose(Humanoid.hash_of("lie" + str(look["key"]))), t)
	Humanoid.paint_arm(T, r["G"], r["armB"], look, true, false, "open")
	paint_body(T, r["G"], look, {mood = "shut" if t < 0.5 else "blink"})
	Humanoid.paint_arm(T, r["G"], r["armF"], look, false, false, "open")


static func corpse_frame(look: Dictionary) -> SpriteCache.Frame:
	var key := "hd|" + str(look["key"])
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_DEAD, func(T: VecCanvas) -> void:
		paint_pool(T, Paint.rgba(84, 7, 7, 0.85))
		_paint_fall(T, look, 1.0), 1.5, true)


## The fall in FALL_FRAMES steps, over the time the turn used to take.
static func fall_frame(look: Dictionary, f: int) -> SpriteCache.Frame:
	return SpriteCache.frame("hf|%s|%d" % [look["key"], f], BOX_FALL, func(T: VecCanvas) -> void:
		_paint_fall(T, look, (f + 0.5) / FALL_FRAMES), 1.5, true)


static func body_frame(look: Dictionary, anim: String, frame: int) -> SpriteCache.Frame:
	var l := body_layer(look, anim, frame)
	return SpriteCache.frame(l.key, l.box, l.paint, 1.5, true)


## Legs, torso and neck of a pose. The head is a frame of its own, so a
## few faces serve every pose and the head can turn live.
static func trunk_frame(look: Dictionary, anim: String, frame: int) -> SpriteCache.Frame:
	var key := "ht|%s|%s|%d" % [look["key"], anim, frame]
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_STAND, func(T: VecCanvas) -> void:
		paint_trunk(T, Humanoid.rig(pose_of(anim, frame, look.get("stance", 0))), look), 1.6 if Gfx.level == Gfx.HIGH else 1.5, true)


## Head of a look with one of Humanoid.MOODS on its face, centred on the
## origin and upright.
static func head_frame(look: Dictionary, mood: String) -> SpriteCache.Frame:
	var key := "hh|%s|%s" % [look["key"], mood]
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_HEAD, func(T: VecCanvas) -> void:
		Humanoid.paint_skull(T, head_rig(), look, {mood = mood}), 2.6 if Gfx.level == Gfx.HIGH else 2.0, true)


static func head_rig() -> Humanoid.Rig:
	var G := Humanoid.Rig.new()
	G.d = Humanoid.BODY
	G.up = Vector2.UP
	return G


## Where the head sits on rig G, turned by `turn` more than the pose has.
static func head_xf(G: Humanoid.Rig, turn: float = 0.0) -> Transform2D:
	var reach: float = float(G.d["neck"]) + float(G.d["headR"])
	var a := G.head_ang + turn * 0.4
	return Transform2D(G.head_ang + turn, G.neck + Vector2(sin(a), -cos(a)) * reach)


static func hand_frame(look: Dictionary, kind: String, back: bool) -> SpriteCache.Frame:
	var key := "hn|%s|%s|%d" % [look["key"], kind, int(back)]
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, Rect2(-5, -5, 11, 11), func(T: VecCanvas) -> void: Humanoid.paint_hand(T, look, kind, back), 2.4, true)


## The gun without its moving part (mag = false: open, being loaded), the
## moving part, and the magazine.
static func gun_frame(w: String, mag: bool = true) -> SpriteCache.Frame:
	var key := "wb|%s|%d" % [w, int(mag)]
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_WPN, func(T: VecCanvas) -> void: Weapons.paint(T, w, mag), 2.4, true)


static func gun_part_frame(w: String) -> SpriteCache.Frame:
	var key := "wp|" + w
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_WPN, func(T: VecCanvas) -> void: Weapons.paint_moving(T, w), 2.4, true)


static func mag_frame(w: String) -> SpriteCache.Frame:
	var key := "wm|" + w
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, Rect2(-8, -8, 16, 16), func(T: VecCanvas) -> void: Weapons.paint_mag(T, w), 2.4, true)


## Frames a soldier may need in the field, as jobs for Prewarm.
static func soldier_jobs(look: Dictionary, weapon: String, roof: bool = false) -> Array[Callable]:
	var jobs: Array[Callable] = []
	var anims := [["kneel", IDLE_FRAMES]] if roof else [["idle", IDLE_FRAMES], ["aim", IDLE_FRAMES], ["walk", WALK_FRAMES], ["melee", 3], ["brace", 2], ["hurt", 1]]
	for a: Array in anims:
		for f in int(a[1]):
			jobs.append(trunk_frame.bind(look, a[0], f))
	for m: String in Humanoid.MOODS:
		jobs.append(head_frame.bind(look, m))
	for back: bool in [true, false]:
		jobs.append(upper_frame.bind(look, back))
		jobs.append(fore_frame.bind(look, back, "none"))
	var pistol := Weapons.base_of(weapon) == "pistol"
	var hold: Array = [["palm", true], ["tips", true], ["fist", true], ["fist", false]]
	hold.append_array([["wrist", false]] if weapon in Weapons.WRIST else [["grip", false], ["trigger", false]])
	hold.append(["clasp" if pistol else "under", true])
	for h: Array in hold:
		jobs.append(hand_frame.bind(look, h[0], h[1]))
	return jobs


## Gun `w` as a cached frame, drawn at the weapon's origin.
static func weapon_frame(w: String) -> SpriteCache.Frame:
	return SpriteCache.frame("w|" + w, BOX_WPN, func(T: VecCanvas) -> void: Weapons.draw(T, w, 0.0), 2.0, true)


## Melee weapon in hand space (pointing +x), cached.
static func melee_frame(type: String) -> SpriteCache.Frame:
	var key := "m|" + type
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_MELEE, func(T: VecCanvas) -> void: paint_melee(T, type), 2.0, true)


## Melee weapons in hand space: the grip around the origin, the business
## end towards +x.
static func paint_melee(T: VecCanvas, type: String) -> void:
	T.z = 8.0
	match type:
		"bat":
			# Ash bat with nails driven through and a taped handle.
			for n: Array in [[17.0, -4.6, 17.6, 4.0], [20.4, -4.8, 19.8, 4.4], [22.6, -4.0, 23.2, 3.6]]:
				Paint.line(T, [Vector2(n[0], n[1]), Vector2(n[2], n[3])] as Array[Vector2], Paint.OUTLINE, 1.2)
				Paint.line(T, [Vector2(n[0], n[1]), Vector2(n[2], n[3])] as Array[Vector2], Color("#a8acb0"), 0.6)
			Paint.shape(T, [Vector2(-5.4, -1.7), Vector2(-4.4, -1.2), Vector2(4.0, -1.2), Humanoid._q(Vector2(12.0, -2.8), Vector2(22.0, -2.9)), Humanoid._q(Vector2(26.2, 0.0), Vector2(22.0, 2.9)), Humanoid._q(Vector2(12.0, 2.8), Vector2(4.0, 1.2)), Vector2(-4.4, 1.2), Vector2(-5.4, 1.7)], Color("#b88a54"))
			Paint.detail(T, func(g: VecCanvas) -> void:
				for i in 6:
					Humanoid._curve(g, Vector2(-3.8 + i * 1.3, -1.2), Vector2(-3.2 + i * 1.3, 0.0), Vector2(-3.2 + i * 1.3, 1.2), Color("#2a2622"), 0.9)
				for y: float in [-1.2, 0.5]:
					Humanoid._curve(g, Vector2(8.0, y * 0.8), Vector2(15.0, y * 1.5), Vector2(22.0, y), Paint.rgba(80, 46, 18, 0.5), 0.45)
				Zombies._stain(g, Vector2(21.0, 0.6), 4.2, 0.85))
		"machete":
			Paint.shape(T, [Vector2(-5.4, -1.2), Vector2(1.0, -1.5), Vector2(1.0, 1.6), Humanoid._q(Vector2(-4.0, 1.6), Vector2(-6.0, 2.4))], Color("#3a2614"))
			Paint.shape(T, [Vector2(1.0, -1.5), Vector2(18.0, -2.3), Humanoid._q(Vector2(24.0, -2.0), Vector2(23.0, 0.2)), Humanoid._q(Vector2(20.0, 3.6), Vector2(15.0, 2.8)), Humanoid._q(Vector2(8.0, 1.6), Vector2(1.0, 1.7))], Color("#878d94"))
			_blade(T, [Vector2(1.6, 1.2), Vector2(8.0, 1.2), Vector2(15.0, 2.2), Vector2(19.6, 2.2), Vector2(22.4, 0.2)], Vector2(2.0, -1.0), Vector2(18.0, -1.7), Vector2(17.0, 1.4))
		"axe":
			Paint.shape(T, [Vector2(-5.6, -1.7), Humanoid._q(Vector2(4.0, -0.8), Vector2(20.4, -1.4)), Vector2(20.4, 1.3), Humanoid._q(Vector2(4.0, 1.9), Vector2(-5.6, 1.9))], Color("#8a5c30"))
			Paint.shape(T, [Vector2(14.6, -2.6), Vector2(15.4, -4.0), Vector2(21.0, -2.6), Vector2(21.0, 1.6), Humanoid._q(Vector2(19.8, 4.6), Vector2(22.6, 8.0)), Humanoid._q(Vector2(17.4, 9.0), Vector2(12.6, 7.4)), Humanoid._q(Vector2(15.6, 4.0), Vector2(14.6, 1.6))], Color("#9a2c20"))
			_blade(T, [Vector2(22.4, 7.9), Vector2(17.4, 8.4), Vector2(12.9, 7.2)], Vector2(16.0, -2.8), Vector2(20.4, -1.8), Vector2(17.4, 6.4))
			Paint.detail(T, func(g: VecCanvas) -> void:
				Humanoid._curve(g, Vector2(13.4, 6.4), Vector2(17.6, 7.2), Vector2(21.8, 6.7), Color("#c8ccd2"), 1.3)
				Humanoid._curve(g, Vector2(-3.0, 0.4), Vector2(4.0, 0.6), Vector2(13.0, 0.0), Paint.rgba(60, 32, 10, 0.55), 0.4))
		_:
			# Combat knife: ribbed grip, guard, clip point with a saw back.
			Paint.shape(T, [Vector2(-4.8, -1.3), Vector2(0.8, -1.2), Vector2(0.8, 1.3), Vector2(-4.8, 1.5)], Color("#2a2a26"))
			Paint.shape(T, [Vector2(1.6, -1.2), Vector2(9.0, -1.2), Humanoid._q(Vector2(12.0, -0.8), Vector2(15.4, 0.6)), Humanoid._q(Vector2(11.0, 1.9), Vector2(1.6, 1.5))], Color("#9298a0"))
			Paint.plate(T, [Vector2(0.6, -2.4), Vector2(1.9, -2.4), Vector2(1.9, 2.6), Vector2(0.6, 2.6)], Color("#6a6e74"), 3.0, 0.4)
			_blade(T, [Vector2(2.2, 1.2), Vector2(10.4, 1.3), Vector2(14.8, 0.6)], Vector2(2.4, -0.6), Vector2(9.0, -0.6), Vector2(11.0, 0.8))
	T.z = 0.0


## Honed edge, a light along the flat, blood dried near the point.
static func _blade(T: VecCanvas, edge: Array[Vector2], a: Vector2, b: Vector2, stain: Vector2) -> void:
	Paint.line(T, edge, Color("#e6eaee"), 0.8)
	Paint.line(T, [a, b] as Array[Vector2], Color(1, 1, 1, 0.45), 0.5)
	Paint.detail(T, func(g: VecCanvas) -> void: Zombies._stain(g, stain, 3.0, 0.8))


static func _death(ci: CanvasItem, look: Dictionary, dead_at: float, now: float, xf: Transform2D, w: String = "") -> void:
	var dp := minf(1.0, (now - dead_at) / 480.0) if dead_at else 1.0
	if dp < 1.0:
		LivePaint.blit(ci, fall_frame(look, int(dp * FALL_FRAMES)), xf)
	else:
		LivePaint.blit(ci, corpse_frame(look), xf)
	if w != "":
		# The gun leaves the hands, turns once and lies by the feet.
		var t := minf(1.0, dp * 1.25)
		var at := Vector2(lerpf(8.0, 13.0, t), lerpf(-36.0, -1.5, t * t) - 5.0 * sin(t * PI))
		LivePaint.blit(ci, weapon_frame(w), xf * Transform2D(lerpf(0.3, 0.06, t) - 1.1 * sin(t * PI), at))


## Small life of a person standing idle, seeded so a squad is never in
## step: {turn} head, {gun} how far the weapon is raised to be looked
## over, {sway} the weight going from foot to foot, {blink}.
static func idle_life(seed: int, now: float) -> Dictionary:
	var t := now + seed % 9000
	var period := 6200.0 + seed % 2700
	var u := fposmod(t, period)
	var kind := (int(t / period) + seed) % 4
	var o := {turn = sin(t / 1900.0) * 0.03, gun = 0.0, sway = sin(t / 2300.0) * 0.012, blink = fposmod(t, 3100.0 + seed % 900) < 120.0}
	var env := func(dur: float) -> float: return smoothstep(0.0, 260.0, u) * (1.0 - smoothstep(dur - 320.0, dur, u))
	match kind:
		0:   # checks the weapon
			var e: float = env.call(1900.0)
			o["gun"] = e
			o["turn"] += 0.3 * e
		1:   # looks up at the windows, then down the street
			o["turn"] += -0.24 * float(env.call(1500.0)) + 0.16 * smoothstep(1500.0, 1800.0, u) * (1.0 - smoothstep(2500.0, 2900.0, u))
		2:   # shifts the weight
			o["sway"] += 0.035 * float(env.call(2600.0))
	return o


## Everything about a soldier holding a gun or a blade at time `now`,
## without drawing it: the pose, the joints, where the gun is and what
## the hands do. {look, anim, frame, G, turn, mood, sway, tilt, rcl, give,
## anchor, far, near: Arm, far_at, near_at: the points held, knife (angle,
## or null), slide, open, mag (or null), nade}.
static func armed_pose(s: Dictionary, now: float) -> Dictionary:
	var look := soldier_look(s)
	var state: String = s.get("state", "idle")
	var is_walk := state == "walk"
	var is_shoot := state == "shoot"
	var is_rl := state == "reload"
	var is_knife: bool = state == "knife" or s.get("knifeReady", false)
	var hurt := minf(1.0, float(s["hurtTimer"]) / 200.0) if float(s.get("hurtTimer", 0.0)) > 0 else 0.0
	var since_shot := now - float(s.get("shootAt", -1e9) if s.get("shootAt") else -1e9)
	var aim_k := 1.0 if is_shoot else clampf(1.0 - (since_shot - 1300.0) / 250.0, 0.0, 1.0)
	var since_throw := now - float(s["throwAt"]) if s.get("throwAt") else INF
	var throwing := since_throw >= 0.0 and since_throw < 380.0 and not is_rl and not is_knife
	var kneel: bool = s.get("kneel", false)
	var stance: int = look.get("stance", 0)
	var am := anim_of({walkPhase = s.get("walkPhase", 0.0), kneel = kneel, _aim = not is_walk and not is_knife and not is_rl and aim_k > 0.5}, now, is_walk)
	var anim: String = am["anim"]
	var frame: int = am["frame"]
	var mood := "aim" if aim_k > 0.5 or is_knife else "calm"
	var w: String = s.get("weapon", "rifle")
	var wrl: float = float(DWeapons.WPN[w]["rl"]) if DWeapons.WPN.has(w) else 1900.0
	var rlp := minf(1.0, (now - float(s.get("reloadStart", 0.0))) / wrl) if is_rl else 0.0
	var rl_tilt := 0.0
	if is_rl:
		rl_tilt = rlp / 0.2 if rlp < 0.2 else (1.0 - rlp) / 0.15 if rlp > 0.85 else 1.0
	var kf := maxf(0.0, 1.0 - (now - float(s.get("shootAt", 0.0))) / 300.0) if state == "knife" else 0.0
	if not is_walk and not kneel:
		if throwing:
			anim = "throw"
			frame = 0 if since_throw < 90.0 else 1
		elif is_knife:
			anim = "melee"
			frame = 2 if kf > 0.55 else 1 if kf > 0.2 else 0
		elif is_rl:
			anim = "brace"
			frame = 1 if rl_tilt > 0.6 else 0
		elif hurt > 0.4 and not is_shoot:
			anim = "hurt"
			frame = 0
	if hurt > 0.3:
		mood = "shut"
	elif throwing or kf > 0.3:
		mood = "shout"
	var life := {turn = 0.0, gun = 0.0, sway = 0.0, blink = false}
	if anim == "idle":
		life = idle_life(int(look.get("seed", 0)), now)
		life["gun"] = float(life["gun"]) * (1.0 - aim_k)
		if life["blink"] and mood == "calm":
			mood = "blink"
	elif is_walk:
		life["turn"] = sin(now / 700.0 + stance) * 0.05
	var G := Humanoid.rig(pose_of(anim, frame, stance))
	var D := Humanoid.BODY
	var is_pistol := Weapons.base_of(w) == "pistol"
	var rcl := maxf(0.0, 1.0 - (now - float(s.get("shootAt", 0.0))) / 185.0) * 3.0 if is_shoot else 0.0
	var look_over: float = life["gun"]
	var tilt := (1.0 - aim_k) * ((0.62 if is_pistol else 0.36) + (float(STANCE_TILT[stance]) if anim == "idle" else 0.0)) + rl_tilt * (0.4 if is_pistol else 0.32) - look_over * (1.0 if is_pistol else 0.75)
	if is_shoot:
		tilt -= rcl * (0.09 if is_pistol else 0.02)
	if throwing:
		tilt = 0.95
	var butt := Weapons.wpt(w, "butt")
	var pivot: Vector2
	if is_pistol:
		var reach := 17.0 - (1.0 - aim_k) * 6.0 - rl_tilt * 4.0
		pivot = Vector2(G.shoulder.x + reach, G.shoulder.y - 4.0 + (1.0 - aim_k) * 7.0 + rl_tilt * 3.0)
	else:
		pivot = Vector2(G.shoulder.x + POCKET.x - rl_tilt * 2.0, G.shoulder.y + POCKET.y + rl_tilt * 2.0 + look_over * 5.0)
	var c := cos(tilt)
	var sn := sin(tilt)
	var to_world := func(p: Vector2) -> Vector2:
		var x := p.x - butt.x - rcl
		var y := p.y - butt.y
		return Vector2(pivot.x + x * c - y * sn, pivot.y + x * sn + y * c)
	var origin: Vector2 = to_world.call(Vector2.ZERO)
	# The shoulder takes the kick: the whole body gives a little.
	var P := {look = look, anim = anim, frame = frame, G = G, turn = life["turn"], mood = mood, sway = life["sway"], hurt = hurt, tilt = tilt, rcl = rcl, weapon = w,
		give = Vector2(-rcl * (0.2 if is_pistol else 0.45), 0.0), anchor = origin + Vector2(rcl * c, rcl * sn), knife = null, slide = 0.0, open = false, mag = null, nade = null, loading = false, bolt = 0.0}
	if is_rl:
		P["turn"] += 0.1
	var sh_far := G.shoulder + (Vector2(1.0, 0.8) if is_knife else FAR_SHOULDER_PISTOL if is_pistol else FAR_SHOULDER)
	var sh_near := G.shoulder + (Vector2(1.0, 1.0) if is_knife or throwing else NEAR_SHOULDER)
	var far_t: Vector2
	var near_t: Vector2
	if is_knife:
		near_t = Vector2(G.shoulder.x + 9 + kf * 9, G.shoulder.y + 9 - kf * 5)
		var heavy := DWeapons.melee_of(s) != "knife"
		var ang := -1.25 + kf * 1.6 if heavy else -0.5 + kf * 0.5
		P["knife"] = ang
		# Both hands on a bat or an axe, the other fist guarding with a knife.
		far_t = near_t - Vector2(cos(ang), sin(ang)) * 4.6 if heavy else Vector2(G.shoulder.x + 8.0 - kf * 4.0, G.shoulder.y + 5.0 + kf * 5.0)
	else:
		near_t = to_world.call(Weapons.wpt(w, "grip"))
		var fore := Weapons.wpt(w, "fore")
		var ws: float = Weapons.WSCALE.get(w, 0.42)
		var act := Weapons.action(w, since_shot)
		P["slide"] = act * float(Weapons.TRAVEL.get(w, 0.0))
		if w == "shotgun":
			fore.x -= act * float(Weapons.TRAVEL[w])
		far_t = to_world.call(fore)
		var br := Weapons.bolt_reach(w, since_shot)
		P["bolt"] = br
		if br > 0.0:
			var knob: Vector2 = (Weapons.BOLT[w] as Vector2) * ws - Vector2(P["slide"], 0.0)
			near_t = near_t.lerp(to_world.call(knob), br)
		if is_rl and rlp > 0.22 and rlp < 0.82:
			var k := (rlp - 0.22) / 0.6
			# Shells and loose rounds go in one by one.
			var single: bool = not w in Weapons.BOX_FED
			if single:
				k = fposmod(k * 3.0, 1.0)
			var well: Vector2 = to_world.call((Weapons.WELL[w] as Vector2) * ws)
			var pouch := Vector2(G.hip.x + 8.5, G.hip.y - 6)
			var t := k * 2.0 if k < 0.5 else (1.0 - k) * 2.0
			far_t = well.lerp(pouch, smoothstep(0.0, 1.0, t))
			if k > 0.5:
				P["mag"] = far_t
			P["open"] = true
			P["loading"] = true
		elif is_rl and rlp >= 0.82 and rlp < 0.94:
			# Charged again: the action comes back once.
			P["slide"] = sin((rlp - 0.82) / 0.12 * PI) * float(Weapons.TRAVEL.get(w, 0.0))
		if is_rl and w in Weapons.BOX_FED and rlp > 0.22 and rlp < 0.5:
			P["dropped"] = (rlp - 0.22) / 0.28
			P["drop_from"] = to_world.call((Weapons.WELL[w] as Vector2) * ws)
	P["far"] = Humanoid.ik(sh_far, far_t, D["upper"], D["fore"], 1.0)
	if throwing:
		# Over the shoulder and through.
		var p := since_throw / 380.0
		var sweep := lerpf(3.7, 0.9, smoothstep(0.0, 0.75, p))
		P["near"] = Humanoid.fk_arm(G, sweep, lerpf(1.1, 0.15, smoothstep(0.0, 0.5, p)))
		near_t = (P["near"] as Humanoid.Arm).hand
		if p < 0.25:
			P["nade"] = near_t
	else:
		P["near"] = Humanoid.ik(sh_near, near_t, D["upper"], D["fore"], 1.0)
	P["far_at"] = far_t
	P["near_at"] = near_t
	return P


## The body's transform with the idle sway: a slow lean from the feet up
## and the chest rising with the breath.
static func _alive(xf: Transform2D, sway: float, seed: int, now: float) -> Transform2D:
	var b := sin((now + seed % 5000) / 820.0)
	return xf * Transform2D(Vector2(1.0, 0.0), Vector2(-sway, 1.0 + 0.007 * b), Vector2.ZERO)


## drawSoldierBody: returns {anchor, tilt, rcl} for the muzzle flash, or
## {} when no gun is shown. `shadow` also casts the body's shadow.
static func draw_soldier_body(ci: CanvasItem, s: Dictionary, now: float, xf: Transform2D, shadow: bool = false) -> Dictionary:
	if s.get("state") == "dead":
		_death(ci, soldier_look(s), float(s.get("deadAt", 0.0)), now, xf, "" if s.get("unarmed", false) else str(s.get("weapon", "")))
		return {}
	if float(s.get("rollT", 0.0)) > 0:
		_roll(ci, s, soldier_look(s), now, xf)
		return {}
	if s.get("unarmed", false):
		_unarmed(ci, s, now, xf, shadow)
		return {}
	var P := armed_pose(s, now)
	var look: Dictionary = P["look"]
	var G: Humanoid.Rig = P["G"]
	var hurt: float = P["hurt"]
	var trunk := trunk_frame(look, P["anim"], P["frame"])
	var head := head_frame(look, P["mood"])
	var hx := head_xf(G, P["turn"])
	if P["anim"] == "idle" or P["anim"] == "aim" or P["anim"] == "kneel":
		xf = _alive(xf, P["sway"], int(look.get("seed", 0)), now)
	if shadow:
		Fx.cast_shadow(ci, trunk, xf)
		Fx.cast_shadow(ci, head, xf, hx, 0.55)
	if hurt > 0.0:
		xf = xf * Transform2D(-hurt * hurt * 0.1, Vector2.ZERO)
	xf = xf * Transform2D(0.0, P["give"])
	var tilt: float = P["tilt"]
	var rcl: float = P["rcl"]
	var w: String = P["weapon"]
	var far: Humanoid.Arm = P["far"]
	var near: Humanoid.Arm = P["near"]
	var knife: bool = P["knife"] != null
	var pistol := Weapons.base_of(w) == "pistol"
	var far_xf := xf * Transform2D(tilt, far.hand)
	var throwing: bool = P["anim"] == "throw"
	if knife:
		if not pistol:
			_slung(ci, w, G, xf)
		far_xf = xf * Transform2D(float(P["knife"]), far.hand)
	LivePaint.arm(ci, G, far, look, true, xf, "none")
	LivePaint.blit(ci, hand_frame(look, "fist" if knife else "palm" if pistol or P["loading"] else "under", true), far_xf)
	LivePaint.blit(ci, trunk, xf, hurt)
	LivePaint.blit(ci, head, xf * hx, hurt)
	var at_gun := xf * Transform2D(tilt, P["anchor"]) * Transform2D(0.0, Vector2(-rcl, 0.0))
	var near_hand := "fist"
	var near_ang := (near.hand - near.elbow).angle()
	if not knife:
		if P.has("dropped"):
			var dt: float = P["dropped"]
			LivePaint.blit(ci, mag_frame(w), xf * Transform2D(tilt + dt * 2.2, (P["drop_from"] as Vector2) + Vector2(dt * 3.0, dt * dt * 30.0)))
		if P["mag"] != null:
			# Comes up from the pouch and into the well, behind its lips.
			LivePaint.blit(ci, mag_frame(w), xf * Transform2D(tilt, P["mag"]))
			LivePaint.blit(ci, hand_frame(look, "tips", true), far_xf * Transform2D(0.0, Vector2(0.0, 1.2)))
		LivePaint.blit(ci, gun_frame(w, not P["open"]), at_gun)
		if Weapons.TRAVEL.has(w):
			LivePaint.blit(ci, gun_part_frame(w), at_gun * Transform2D(0.0, Vector2(-float(P["slide"]), 0.0)))
		if not P["loading"] and not pistol:
			LivePaint.blit(ci, hand_frame(look, "tips", true), far_xf)
		if P["nade"] != null:
			ci.draw_set_transform_matrix(xf)
			ci.draw_circle((P["nade"] as Vector2) + Vector2(-0.6, -3.4), 2.4, LivePaint.OUTLINE)
			ci.draw_circle((P["nade"] as Vector2) + Vector2(-0.6, -3.4), 1.8, Color("#46542e"))
		elif not throwing and float(P["bolt"]) < 0.3:
			near_hand = "wrist" if w in Weapons.WRIST else "trigger" if P["mood"] == "aim" else "grip"
			near_ang = tilt
	else:
		near_ang = P["knife"]
		LivePaint.blit(ci, melee_frame(DWeapons.melee_of(s)), xf * Transform2D(near_ang, near.hand))
	LivePaint.arm(ci, G, near, look, false, xf, "none")
	LivePaint.blit(ci, hand_frame(look, near_hand, false), xf * Transform2D(near_ang, near.hand))
	if pistol and not knife and not throwing and not P["loading"]:
		LivePaint.blit(ci, hand_frame(look, "clasp", true), far_xf)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return {anchor = (P["anchor"] as Vector2) + (P["give"] as Vector2), tilt = tilt, rcl = rcl}


## A long gun on the back while the hands are busy with a blade: muzzle
## down, behind the pack.
static func _slung(ci: CanvasItem, w: String, G: Humanoid.Rig, xf: Transform2D) -> void:
	var at := Humanoid.torso_point(G, -8.0, 24.0)
	LivePaint.blit(ci, gun_frame(w), xf * Transform2D(PI / 2.0 + 0.32 + G.lean, at) * Transform2D(0.0, -Weapons.wpt(w, "butt")))


## Rescuable civilians: they call out behind a hand and wave the other
## arm, swing both walking.
static func _unarmed(ci: CanvasItem, s: Dictionary, now: float, xf: Transform2D, shadow: bool) -> void:
	var look := soldier_look(s)
	var is_walk: bool = s.get("state", "idle") == "walk"
	var am := anim_of({walkPhase = s.get("walkPhase", 0.0)}, now, is_walk)
	var pose := pose_of(am["anim"], am["frame"], look.get("stance", 0))
	var G := Humanoid.rig(pose)
	var hurt := minf(1.0, float(s["hurtTimer"]) / 200.0) if float(s.get("hurtTimer", 0.0)) > 0 else 0.0
	var trunk := trunk_frame(look, am["anim"], am["frame"])
	var head := head_frame(look, "shut" if hurt > 0.3 else "calm" if is_walk else "shout" if fposmod(now / 900.0 + G.shoulder.x, 3.0) < 1.6 else "calm")
	var hx := head_xf(G, 0.0 if is_walk else -0.1 + 0.05 * sin(now / 400.0))
	if shadow:
		Fx.cast_shadow(ci, trunk, xf)
		Fx.cast_shadow(ci, head, xf, hx, 0.55)
	if hurt > 0.0:
		xf = xf * Transform2D(-hurt * hurt * 0.1, Vector2.ZERO)
	var wave := sin(now / 160.0 + float(s.get("walkPhase", 0.0)))
	var sw: float = pose["swing"]
	var near := Humanoid.fk_arm(G, sw * 0.55, 0.45) if is_walk else Humanoid.fk_arm(G, 0.72 + wave * 0.05, 1.95)
	var far := Humanoid.fk_arm(G, -sw * 0.55, 0.45) if is_walk else Humanoid.fk_arm(G, 2.7 - wave * 0.26, 0.3 - wave * 0.2)
	LivePaint.arm(ci, G, far, look, true, xf, "open")
	LivePaint.blit(ci, trunk, xf, hurt)
	LivePaint.blit(ci, head, xf * hx, hurt)
	LivePaint.arm(ci, G, near, look, false, xf, "open")
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Dodge roll (sortie): the tucked body turns one full forward
## somersault around its middle, arms hugging the shins; the gun is slung.
static func _roll(ci: CanvasItem, s: Dictionary, look: Dictionary, now: float, xf: Transform2D) -> void:
	var p := minf(1.0, 1.0 - float(s["rollT"]) / 320.0)
	var G := Humanoid.rig(Humanoid.roll_pose())
	var knee: Vector2 = G.leg_f.knee
	var D := Humanoid.BODY
	var hug := func(dx: float, dy: float) -> Humanoid.Arm: return Humanoid.ik(G.shoulder, knee + Vector2(dx, dy), D["upper"], D["fore"], -1.0)
	var spin := xf * Transform2D(0.0, Vector2(0, -13 - 6 * sin(p * PI))) * Transform2D(p * TAU, Vector2.ZERO) * Transform2D(0.0, Vector2(-14, 11))
	var hurt := minf(1.0, float(s["hurtTimer"]) / 200.0) if float(s.get("hurtTimer", 0.0)) > 0 else 0.0
	ci.draw_set_transform_matrix(spin)
	LivePaint.arm(ci, G, hug.call(-1.0, 2.0), look, true, spin)
	LivePaint.blit(ci, body_frame(look, "roll", 0), spin, hurt)
	ci.draw_set_transform_matrix(spin)
	LivePaint.arm(ci, G, hug.call(2.0, 4.0), look, false, spin)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## drawHostileBody: knifemen, gunmen and Compact raiders.
static func draw_hostile_body(ci: CanvasItem, h: Dictionary, now: float, xf: Transform2D, shadow: bool = false) -> void:
	var seed := Humanoid.hash_of("h%d" % int(h["id"]))
	var kind := "gunman" if h["type"] == "gunman" else "knifeman"
	var meta: Dictionary = DHumans.HTP[h["type"]]
	var look: Dictionary
	if h.get("compact", false):
		look = look_of("guard", seed, {officer = true} if h.get("colonel", false) else {})
	else:
		look = look_of(kind, seed, {color = meta["color"], cap = meta["cap"]})
	if h["state"] == "dead":
		_death(ci, look, float(h.get("deadAt", 0.0)), now, xf)
		return
	var moving: bool = h["state"] == "walk"
	var am := anim_of({walkPhase = h.get("walkPhase", 0.0)}, now * 1.06, moving)
	var pose := pose_of(am["anim"], am["frame"])
	var G := Humanoid.rig(pose)
	var hurt := minf(1.0, float(h["hurtTimer"]) / 200.0) if float(h.get("hurtTimer", 0.0)) > 0 else 0.0
	var swing: float = pose["swing"] if moving else 0.0
	var D := Humanoid.BODY
	var atk: bool = h["state"] == "attack"
	var kf := maxf(0.0, sin(now / 140.0)) if atk and kind != "gunman" else 0.0
	if atk:
		# A gunman squares up behind the pistol, a knifeman lunges.
		am = {anim = "aim", frame = am["frame"]} if kind == "gunman" else {anim = "melee", frame = 2 if kf > 0.7 else 1 if kf > 0.25 else 0}
		G = Humanoid.rig(pose_of(am["anim"], am["frame"], look.get("stance", 0)))
	var trunk := trunk_frame(look, am["anim"], am["frame"])
	var head := head_frame(look, "shut" if hurt > 0.3 else "shout" if kf > 0.25 else "aim" if atk or moving else "calm")
	var hx := head_xf(G, 0.0)
	if shadow:
		Fx.cast_shadow(ci, trunk, xf)
		Fx.cast_shadow(ci, head, xf, hx, 0.55)
	if hurt > 0.0:
		xf = xf * Transform2D(-hurt * hurt * 0.13, Vector2.ZERO)
	if kind == "gunman":
		var last := float(h.get("lastShot", 0.0))
		var kick := maxf(0.0, 1.0 - (now - last) / 160.0) * 3.0 if atk and last else 0.0
		var near := Humanoid.ik(G.shoulder, G.shoulder + Vector2(17 - kick, 1 - kick), D["upper"], D["fore"], 1.0) if atk \
			else Humanoid.fk_arm(G, 0.1 + swing * 0.3, 0.6)
		var far := Humanoid.ik(G.shoulder + FAR_SHOULDER_PISTOL, near.hand + Vector2(0.6, 0.4), D["upper"], D["fore"], 1.0) if atk else Humanoid.fk_arm(G, -swing * 0.4, 0.4)
		var ga := -kick * 0.05 if atk else 1.1
		LivePaint.arm(ci, G, far, look, true, xf, "palm" if atk else "fist")
		LivePaint.blit(ci, trunk, xf, hurt)
		LivePaint.blit(ci, head, xf * hx, hurt)
		var grip := Weapons.wpt("pistol", "grip")
		var gun_xf := xf * Transform2D(ga, near.hand) * Transform2D(0.0, -grip)
		LivePaint.blit(ci, gun_frame("pistol"), gun_xf)
		LivePaint.blit(ci, gun_part_frame("pistol"), gun_xf * Transform2D(0.0, Vector2(-Weapons.action("pistol", now - last if last else INF) * float(Weapons.TRAVEL["pistol"]), 0.0)))
		LivePaint.arm(ci, G, near, look, false, xf, "none")
		LivePaint.blit(ci, hand_frame(look, "trigger" if atk else "grip", false), xf * Transform2D(ga, near.hand))
		if atk:
			LivePaint.blit(ci, hand_frame(look, "clasp", true), xf * Transform2D(ga, far.hand))
		if last and now - last < 90:
			var fa := 1.0 - (now - last) / 90.0
			var mz := Weapons.wpt("pistol", "muzzle")
			var mp := near.hand + (mz - grip).rotated(ga)
			ci.draw_set_transform_matrix(xf)
			Fx.muzzle_flash(ci, mp.x, mp.y, 11.0, fa, "pistol", last)
	else:
		var near2 := Humanoid.ik(G.shoulder, G.shoulder + Vector2(9 + kf * 10, 7 - kf * 6), D["upper"], D["fore"], 1.0) if atk \
			else Humanoid.fk_arm(G, 0.2 + swing * 0.35, 0.9)
		var far2 := Humanoid.fk_arm(G, 0.5 - kf * 0.8, 1.5) if atk else Humanoid.fk_arm(G, -swing * 0.5 - 0.1, 0.7)
		var ka := -0.3 + kf * 0.4 if atk else 0.7
		LivePaint.arm(ci, G, far2, look, true, xf, "fist")
		LivePaint.blit(ci, trunk, xf, hurt)
		LivePaint.blit(ci, head, xf * hx, hurt)
		LivePaint.blit(ci, melee_frame("knife"), xf * Transform2D(ka, near2.hand))
		LivePaint.arm(ci, G, near2, look, false, xf, "none")
		LivePaint.blit(ci, hand_frame(look, "fist", false), xf * Transform2D(ka, near2.hand))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Upper arm / forearm of a look in bone space (joint at the origin, bone
## along +x), placed live by LivePaint.arm.
const BOX_BONE := Rect2(-7, -8, 25, 16)


static func upper_frame(look: Dictionary, back: bool) -> SpriteCache.Frame:
	var key := "au|%s|%d" % [look["key"], int(back)]
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_BONE, func(T: VecCanvas) -> void: Humanoid.paint_upper(T, look, back), 2.0, true)


static func fore_frame(look: Dictionary, back: bool, hand: String = "fist") -> SpriteCache.Frame:
	var key := "af|%s|%d|%s" % [look["key"], int(back), hand]
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_BONE, func(T: VecCanvas) -> void: Humanoid.paint_fore(T, look, back, false, 10.0, hand), 2.0, true)


## Sandbags in front of the kneeling rooftop sniper (cached).
static func bags_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("bags", BOX_BAGS, func(T: VecCanvas) -> void:
		for b: Array in [[-12, 2.4, 12, 5, 0.04, "#5a4c34"], [9, 2.4, 13, 5, -0.03, "#54462f"], [-2, -5, 12.5, 5, -0.05, "#625339"]]:
			sandbag(T, float(b[0]), float(b[1]), float(b[2]), float(b[3]), float(b[4]), Color(b[5])), 2.0, true)


## One filled sandbag: slumped sides, tied neck, weave and a seam.
static func sandbag(T: VecCanvas, x: float, y: float, rx: float, ry: float, rot: float, col: Color) -> void:
	T.save()
	T.translate(x, y)
	T.rotate(rot)
	var q := func(cx: float, cy: float, px: float, py: float) -> Vector4: return Vector4(cx * rx, cy * ry, px * rx, py * ry)
	Paint.shape(T, [Vector2(-rx * 0.9, ry * 0.7), q.call(-1.08, -0.1, -0.84, -0.7), q.call(-0.4, -1.12, 0.1, -0.96), q.call(0.7, -1.1, 0.9, -0.55), q.call(1.1, 0.1, 0.92, 0.72), q.call(0.3, 1.1, -0.9, 0.7)], col)
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.stroke_style = Color(Paint.shade(col, -0.5), 0.6)
		g.line_width = 0.5
		g.begin_path()
		g.move_to(-rx * 0.8, -ry * 0.2)
		g.quad_to(0, ry * 0.1, rx * 0.86, -ry * 0.16)
		g.stroke()
		g.stroke_style = Color(Paint.shade(col, 0.35), 0.35)
		g.line_width = 0.4
		for i in 4:
			var vx := rx * (-0.6 + i * 0.38)
			g.begin_path()
			g.move_to(vx, -ry * 0.72)
			g.quad_to(vx + 0.8, -ry * 0.4, vx + 0.2, -ry * 0.1)
			g.stroke())
	T.restore()
