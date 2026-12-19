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
const WALK_FRAMES := 10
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
	Humanoid.paint_torso(T, G, look)
	Humanoid.paint_leg(T, G, G.leg_f, look, false)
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
