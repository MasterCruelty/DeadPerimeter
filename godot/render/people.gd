class_name People
## Human actors (port of src/render/actors/people.js).
##
## As in the React build the body (legs, torso, head) is a cached frame
## per look, animation and frame. The React build draws the arms live
## every frame, locked to a weapon that recoils and tilts; here the arms
## and the weapon form a second cached frame keyed by the quantised gun
## angle and recoil, because drawing vectors every frame is too slow in
## GDScript on the web. Quantising to 0.02 rad / 0.5 px is below what
## shows at play size.
##
## Ported so far: armed soldiers standing, aiming, firing and walking.
## Reload, melee, roll, death, civilians and hostiles come with the
## siege stage.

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


static func paint_body(T: VecCanvas, G: Humanoid.Rig, look: Dictionary) -> void:
	Humanoid.paint_leg(T, G, G.leg_b, look, true)
	Humanoid.paint_leg(T, G, G.leg_f, look, false)
	Humanoid.paint_torso(T, G, look)
	Humanoid.paint_head(T, G, look)


static func pose_of(anim: String, frame: int) -> Dictionary:
	match anim:
		"walk": return Humanoid.walk_pose(float(frame) / WALK_FRAMES)
		"kneel": return Humanoid.kneel_pose(float(frame) / IDLE_FRAMES)
		"roll": return Humanoid.roll_pose()
		"aim": return Humanoid.stand_pose(float(frame) / IDLE_FRAMES, {lean = 0.13, head = 0.2})
	return Humanoid.stand_pose(float(frame) / IDLE_FRAMES)


static func body_layer(look: Dictionary, anim: String, frame: int) -> Layer:
	return Layer.of("h|%s|%s|%d" % [look["key"], anim, frame], BOX_STAND, func(T: VecCanvas) -> void:
		paint_body(T, Humanoid.rig(pose_of(anim, frame)), look))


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
	var extra := {}
	if s.get("jacket") != null:
		extra["jacket"] = s["jacket"]
	var look := look_of(actor_kind(s), look_seed(s), extra)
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
		pivot = Vector2(G.shoulder.x + 1.5, G.shoulder.y - 2.5)
	var c := cos(tilt)
	var sn := sin(tilt)
	var to_world := func(p: Vector2) -> Vector2:
		var x := p.x - butt.x - rcl
		var y := p.y - butt.y
		return Vector2(pivot.x + x * c - y * sn, pivot.y + x * sn + y * c)
	var origin: Vector2 = to_world.call(Vector2.ZERO)
	var anchor := origin + Vector2(rcl * c, rcl * sn)
	var far_t: Vector2 = to_world.call(Weapons.wpt(w, "grip"))
	var fore := Weapons.wpt(w, "fore")
	var step := _pump_step(w, since_shot)
	if step > 0:
		fore.x -= sin(((step - 0.5) * 50.0 / 400.0) * PI) * 5.0
	var near_t: Vector2 = to_world.call(fore)
	return {
		G = G, anchor = anchor,
		far = Humanoid.ik(G.shoulder + Vector2(-1.5, 0.5), far_t, D["upper"], D["fore"], 1.0),
		near = Humanoid.ik(G.shoulder + Vector2(1.0, 1.0), near_t, D["upper"], D["fore"], 1.0),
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

const BOX_DEAD := Rect2(-84, -32, 116, 42)
const BOX_FALL := Rect2(-84, -76, 124, 86)
const FALL_FRAMES := 6
const BOX_WPN := Rect2(-17, -11, 60, 22)
const BOX_MELEE := Rect2(-7, -8, 34, 16)
const BOX_BAGS := Rect2(-26, -12, 50, 21)


static func _extra_of(s: Dictionary) -> Dictionary:
	var extra := {}
	if s.get("jacket"):
		extra["jacket"] = s["jacket"]
	if s.get("colonel", false):
		extra["officer"] = true
	return extra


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
	var th := -PI / 2.0 * (turn - bounce)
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
	Humanoid.paint_arm(T, r["G"], r["armB"], look, true)
	paint_body(T, r["G"], look)
	Humanoid.paint_arm(T, r["G"], r["armF"], look, false)


static func corpse_frame(look: Dictionary) -> SpriteCache.Frame:
	return SpriteCache.frame("hd|" + str(look["key"]), BOX_DEAD, func(T: VecCanvas) -> void:
		paint_pool(T, Paint.rgba(84, 7, 7, 0.85))
		_paint_fall(T, look, 1.0), 1.5, true)


## The fall in FALL_FRAMES steps, over the time the turn used to take.
static func fall_frame(look: Dictionary, f: int) -> SpriteCache.Frame:
	return SpriteCache.frame("hf|%s|%d" % [look["key"], f], BOX_FALL, func(T: VecCanvas) -> void:
		_paint_fall(T, look, (f + 0.5) / FALL_FRAMES), 1.5, true)


static func body_frame(look: Dictionary, anim: String, frame: int) -> SpriteCache.Frame:
	var l := body_layer(look, anim, frame)
	return SpriteCache.frame(l.key, l.box, l.paint, 1.5, true)


## Gun `w` as a cached frame, drawn at the weapon's origin.
static func weapon_frame(w: String) -> SpriteCache.Frame:
	return SpriteCache.frame("w|" + w, BOX_WPN, func(T: VecCanvas) -> void: Weapons.draw(T, w, 0.0), 2.0, true)


## Melee weapon in hand space (pointing +x), cached.
static func melee_frame(type: String) -> SpriteCache.Frame:
	return SpriteCache.frame("m|" + type, BOX_MELEE, func(T: VecCanvas) -> void: paint_melee(T, type), 2.0, true)


## paintMelee / paintKnife of people.js at the origin, pointing +x.
static func paint_melee(T: VecCanvas, type: String) -> void:
	Paint.detail(T, _melee_paths.bind(type))


static func _melee_paths(g: VecCanvas, type: String) -> void:
		match type:
			"bat":
				g.fill_style = Color("#1a1208")
				g.fill_rect(-4, -1.6, 5, 3.2)
				g.fill_style = g.linear_gradient(0, -2.5, 0, 2.5).add_stop(0, Color("#c8a070")).add_stop(1, Color("#7a5530"))
				g.begin_path()
				g.move_to(0, -1.4)
				g.line_to(22, -2.8)
				g.quad_to(25, 0, 22, 2.8)
				g.line_to(0, 1.4)
				g.fill()
			"machete":
				g.fill_style = Color("#2a1a0c")
				g.fill_rect(-5, -1.6, 6, 3.2)
				g.fill_style = g.linear_gradient(0, -2.4, 0, 2).add_stop(0, Color("#e8eaf0")).add_stop(1, Color("#7a7c86"))
				g.begin_path()
				g.move_to(1, -1.6)
				g.line_to(19, -2.6)
				g.quad_to(23, -1, 21, 1.6)
				g.line_to(1, 1.4)
				g.fill()
			"axe":
				g.fill_style = Color("#6a4424")
				g.fill_rect(-4, -1.3, 24, 2.6)
				g.fill_style = Color("#b02a20")
				g.begin_path()
				g.move_to(15, -1.3)
				g.line_to(22, -6.5)
				g.quad_to(25, -1, 22, 4.5)
				g.line_to(15, 1.3)
				g.fill()
				g.fill_style = Color("#d8dce4")
				g.begin_path()
				g.move_to(22, -6.5)
				g.quad_to(25, -1, 22, 4.5)
				g.line_to(21, 4)
				g.quad_to(23.5, -1, 21, -6)
				g.fill()
			_:
				g.fill_style = Color("#3a1a08")
				g.fill_rect(-4, -1.4, 5, 2.8)
				g.fill_style = Color("#7a7a82")
				g.fill_rect(1, -2, 1.2, 4)
				g.fill_style = g.linear_gradient(0, -1.5, 0, 1.5).add_stop(0, Color("#e8eaf0")).add_stop(1, Color("#8a8c96"))
				g.begin_path()
				g.move_to(2, -1.3)
				g.line_to(14, -0.4)
				g.line_to(16, 0.4)
				g.line_to(2, 1.4)
				g.fill()


static func _death(ci: CanvasItem, look: Dictionary, dead_at: float, now: float, xf: Transform2D) -> void:
	var dp := minf(1.0, (now - dead_at) / 480.0) if dead_at else 1.0
	if dp < 1.0:
		LivePaint.blit(ci, fall_frame(look, int(dp * FALL_FRAMES)), xf)
	else:
		LivePaint.blit(ci, corpse_frame(look), xf)


## drawSoldierBody: returns {anchor, tilt, rcl} for the muzzle flash, or
## {} when no gun is shown. `shadow` also casts the body's shadow.
static func draw_soldier_body(ci: CanvasItem, s: Dictionary, now: float, xf: Transform2D, shadow: bool = false) -> Dictionary:
	var look := soldier_look(s)
	if s.get("state") == "dead":
		_death(ci, look, float(s.get("deadAt", 0.0)), now, xf)
		return {}
	if float(s.get("rollT", 0.0)) > 0:
		_roll(ci, s, look, now, xf)
		return {}
	var state: String = s.get("state", "idle")
	var is_walk := state == "walk"
	var is_shoot := state == "shoot"
	var is_rl := state == "reload"
	var is_knife: bool = state == "knife" or s.get("knifeReady", false)
	var since_shot := now - float(s.get("shootAt", -1e9) if s.get("shootAt") else -1e9)
	var aim_k := 1.0 if is_shoot else clampf(1.0 - (since_shot - 1300.0) / 250.0, 0.0, 1.0)
	var a := {walkPhase = s.get("walkPhase", 0.0), kneel = s.get("kneel", false), _aim = not is_walk and not is_knife and not is_rl and aim_k > 0.5}
	var am := anim_of(a, now, is_walk)
	var anim: String = am["anim"]
	var frame: int = am["frame"]
	var pose := pose_of(anim, frame)
	var G := Humanoid.rig(pose)
	var hurt := minf(1.0, float(s["hurtTimer"]) / 200.0) if float(s.get("hurtTimer", 0.0)) > 0 else 0.0
	if shadow:
		Fx.cast_shadow(ci, body_frame(look, anim, frame), xf)
	if hurt > 0.0:
		xf = xf * Transform2D(-hurt * hurt * 0.1, Vector2.ZERO)
	if s.get("unarmed", false):
		# Rescuable civilians: wave for help, swing arms while walking.
		var wave := sin(now / 160.0 + float(s.get("walkPhase", 0.0)))
		var sw: float = pose["swing"]
		var near := Humanoid.fk_arm(G, sw * 0.55, -0.45) if is_walk else Humanoid.fk_arm(G, 2.2 + wave * 0.22, 0.55 + wave * 0.12)
		var far := Humanoid.fk_arm(G, -sw * 0.55, -0.45) if is_walk else Humanoid.fk_arm(G, 2.65 - wave * 0.18, 0.25)
		ci.draw_set_transform_matrix(xf)
		LivePaint.arm(ci, G, far, look, true, xf)
		LivePaint.blit(ci, body_frame(look, anim, frame), xf, hurt)
		ci.draw_set_transform_matrix(xf)
		LivePaint.arm(ci, G, near, look, false, xf)
		return {}
	var w: String = s.get("weapon", "rifle")
	var D := Humanoid.BODY
	var is_pistol := Weapons.base_of(w) == "pistol"
	var rcl := maxf(0.0, 1.0 - (now - float(s.get("shootAt", 0.0))) / 185.0) * 3.0 if is_shoot else 0.0
	var wrl: float = float(DWeapons.WPN[w]["rl"]) if DWeapons.WPN.has(w) else 1900.0
	var rlp := minf(1.0, (now - float(s.get("reloadStart", 0.0))) / wrl) if is_rl else 0.0
	var rl_tilt := 0.0
	if is_rl:
		rl_tilt = rlp / 0.2 if rlp < 0.2 else (1.0 - rlp) / 0.15 if rlp > 0.85 else 1.0
	var tilt := (1.0 - aim_k) * (0.62 if is_pistol else 0.36) + rl_tilt * (0.4 if is_pistol else 0.32)
	if is_shoot:
		tilt -= rcl * (0.09 if is_pistol else 0.02)
	var butt := Weapons.wpt(w, "butt")
	var pivot: Vector2
	if is_pistol:
		var reach := 13.0 - (1.0 - aim_k) * 3.0 - rl_tilt * 4.0
		pivot = Vector2(G.shoulder.x + reach, G.shoulder.y - 2.0 + (1.0 - aim_k) * 5.0 + rl_tilt * 3.0)
	else:
		pivot = Vector2(G.shoulder.x + 1.5 - rl_tilt * 2.0, G.shoulder.y - 2.5 + rl_tilt * 2.0)
	var c := cos(tilt)
	var sn := sin(tilt)
	var to_world := func(p: Vector2) -> Vector2:
		var x := p.x - butt.x - rcl
		var y := p.y - butt.y
		return Vector2(pivot.x + x * c - y * sn, pivot.y + x * sn + y * c)
	var origin: Vector2 = to_world.call(Vector2.ZERO)
	var anchor := origin + Vector2(rcl * c, rcl * sn)
	var far_t: Vector2
	var near_t: Vector2
	var knife_ang := 0.0
	var ws: float = Weapons.WSCALE.get(w, 0.5)
	if is_knife:
		var kf := maxf(0.0, 1.0 - (now - float(s.get("shootAt", 0.0))) / 300.0) if state == "knife" else 0.0
		near_t = Vector2(G.shoulder.x + 9 + kf * 9, G.shoulder.y + 9 - kf * 5)
		far_t = Vector2(G.shoulder.x + 6, G.shoulder.y + 13)
		var heavy := DWeapons.melee_of(s) != "knife"
		knife_ang = -1.25 + kf * 1.6 if heavy else -0.5 + kf * 0.5
	else:
		far_t = to_world.call(Weapons.wpt(w, "grip"))
		var fore := Weapons.wpt(w, "fore")
		if w == "shotgun" and since_shot > 120 and since_shot < 520:
			fore.x -= sin(((since_shot - 120.0) / 400.0) * PI) * 5.0
		near_t = to_world.call(fore)
		if is_rl and rlp > 0.22 and rlp < 0.82:
			var k := (rlp - 0.22) / 0.6
			var well: Vector2 = to_world.call(Weapons.wpt(w, "grip") if is_pistol else Vector2(16, 12) * ws)
			var pouch := Vector2(G.hip.x + 7, G.hip.y - 5)
			var t := k * 2.0 if k < 0.5 else (1.0 - k) * 2.0
			near_t = well + (pouch - well) * t
	var far_arm := Humanoid.ik(G.shoulder + Vector2(-1.5, 0.5), far_t, D["upper"], D["fore"], 1.0)
	var near_arm := Humanoid.ik(G.shoulder + Vector2(1.0, 1.0), near_t, D["upper"], D["fore"], 1.0)
	LivePaint.blit(ci, body_frame(look, anim, frame), xf, hurt)
	ci.draw_set_transform_matrix(xf)
	LivePaint.arm(ci, G, far_arm, look, true, xf)
	if not is_knife:
		LivePaint.blit(ci, weapon_frame(w), xf * Transform2D(tilt, anchor) * Transform2D(0.0, Vector2(-rcl, 0.0)))
		if is_rl and rlp > 0.25 and rlp < 0.55:
			var drop := (rlp - 0.25) / 0.3 * 28.0
			var spin := (rlp - 0.25) * 6.0
			var m0: Vector2 = to_world.call(Vector2(16, 12) * ws)
			ci.draw_set_transform_matrix(xf * Transform2D(spin, m0 + Vector2(0, drop)))
			ci.draw_rect(Rect2(-1.5, -3.3, 3.0, 6.6), Color("#14120e"))
			ci.draw_rect(Rect2(-1.0, -2.8, 2.0, 5.6), Color("#3a352a"))
			ci.draw_rect(Rect2(-1.0, -2.8, 2.0, 1.1), Color("#8a6c30"))
	ci.draw_set_transform_matrix(xf)
	LivePaint.arm(ci, G, near_arm, look, false, xf)
	if is_knife:
		LivePaint.blit(ci, melee_frame(DWeapons.melee_of(s)), xf * Transform2D(knife_ang, near_arm.hand))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return {anchor = anchor, tilt = tilt, rcl = rcl}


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
	var body := body_frame(look, am["anim"], am["frame"])
	if shadow:
		Fx.cast_shadow(ci, body, xf)
	if hurt > 0.0:
		xf = xf * Transform2D(-hurt * hurt * 0.13, Vector2.ZERO)
	if kind == "gunman":
		var aiming: bool = h["state"] == "attack"
		var last := float(h.get("lastShot", 0.0))
		var kick := maxf(0.0, 1.0 - (now - last) / 160.0) * 3.0 if aiming and last else 0.0
		var near := Humanoid.ik(G.shoulder, G.shoulder + Vector2(17 - kick, 1 - kick), D["upper"], D["fore"], 1.0) if aiming \
			else Humanoid.fk_arm(G, 0.35 + swing * 0.3, -0.5)
		var far := Humanoid.fk_arm(G, -swing * 0.4, -0.3)
		ci.draw_set_transform_matrix(xf)
		LivePaint.arm(ci, G, far, look, true, xf)
		LivePaint.blit(ci, body, xf, hurt)
		var grip := Weapons.wpt("pistol", "grip")
		var gun_xf := xf * Transform2D(0.0, near.hand - grip) * Transform2D(-kick * 0.05 if aiming else 0.9, Vector2.ZERO)
		LivePaint.blit(ci, weapon_frame("pistol"), gun_xf)
		ci.draw_set_transform_matrix(xf)
		LivePaint.arm(ci, G, near, look, false, xf)
		if last and now - last < 90:
			var fa := 1.0 - (now - last) / 90.0
			var mz := Weapons.wpt("pistol", "muzzle")
			var mp := near.hand - grip + mz
			Fx.muzzle_flash(ci, mp.x, mp.y, 11.0, fa, "pistol", last)
	else:
		var atk: bool = h["state"] == "attack"
		var kf := maxf(0.0, sin(now / 140.0)) if atk else 0.0
		var near2 := Humanoid.ik(G.shoulder, G.shoulder + Vector2(9 + kf * 10, 7 - kf * 6), D["upper"], D["fore"], 1.0) if atk \
			else Humanoid.fk_arm(G, 0.5 + swing * 0.35, -0.9)
		var far2 := Humanoid.fk_arm(G, -swing * 0.5 + 0.2, -0.6)
		ci.draw_set_transform_matrix(xf)
		LivePaint.arm(ci, G, far2, look, true, xf)
		LivePaint.blit(ci, body, xf, hurt)
		ci.draw_set_transform_matrix(xf)
		LivePaint.arm(ci, G, near2, look, false, xf)
		LivePaint.blit(ci, melee_frame("knife"), xf * Transform2D(-0.3 + kf * 0.4 if atk else 1.2, near2.hand))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Upper arm / forearm of a look in bone space (joint at the origin, bone
## along +x), placed live by LivePaint.arm.
const BOX_BONE := Rect2(-7, -8, 25, 16)


static func upper_frame(look: Dictionary, back: bool) -> SpriteCache.Frame:
	return SpriteCache.frame("au|%s|%d" % [look["key"], int(back)], BOX_BONE, func(T: VecCanvas) -> void: Humanoid.paint_upper(T, look, back), 2.0, true)


static func fore_frame(look: Dictionary, back: bool) -> SpriteCache.Frame:
	return SpriteCache.frame("af|%s|%d" % [look["key"], int(back)], BOX_BONE, func(T: VecCanvas) -> void: Humanoid.paint_fore(T, look, back), 2.0, true)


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
