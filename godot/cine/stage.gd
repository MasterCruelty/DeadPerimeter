class_name CineStage
extends RefCounted
## What a shot is drawn on. A shot is a few layers, back to front, seen
## by one camera, lit like the rest of the game (Lighting: light map,
## bloom and grading on the levels that have them) with the lettering on
## top:
##
##   st.camera(centre, zoom, roll) / st.handheld(now, amount)
##   st.plate(key, rect, painter, par)    scenery painted once (Scenery)
##   st.back(cb, par)    live scenery: premultiplied colours, alpha 0 adds light
##   st.act(cb, par, closeup)    figures and lit props (LivePaint)
##   st.plain(cb, par)   straight colours, no light on them
##   st.far(key) ... st.near()    the layers between are the distance (below)
##   st.light(p, r, k, col, par) / st.cone(...) / st.grade({...})
##   st.top(cb)          over the light pass, under the lettering (panels)
##   st.hud              a Canvas2D over everything, for text and fades
##
## Callbacks are cb(ci: CanvasItem, v: Transform2D): v maps the shot's
## coordinates to the screen, and goes into every draw transform (the
## lights and the shadows are worked out in screen units). `par` is the
## layer's depth: 1 moves with the subject, 0 does not move at all, above
## 1 is nearer than the subject.
##
## The distance (sky, clouds, far rows, the fires behind them) is composed
## into one texture a few times a second, at the resolution of the view:
## every frame then draws one opaque layer instead of six or eight, moved
## with the camera, and it sits a little softer than the subject.
##
## They run when the canvas items draw, at the end of the frame, so they
## must capture values, not read the clock.
##
## A dry stage draws nothing: plates and frames that do not exist yet are
## noted as jobs and painted a few per frame before the shot comes up.

const CENTRE := Vector2(World.CW / 2.0, World.CH / 2.0)
const BACK := 0
const ACT := 1
const PLAIN := 2


class Layer:
	extends Node2D
	var cb: Callable
	var view: Transform2D
	var closeup: float = 0.0

	func _draw() -> void:
		if not cb.is_valid():
			return
		SpriteCache.closeup = closeup
		SpriteCache.later = CineStage.fill
		cb.call(self, view)
		SpriteCache.later = null
		SpriteCache.closeup = 0.0
		draw_set_transform_matrix(Transform2D.IDENTITY)


## While this is an Array, a frame nobody painted yet is left out of the
## picture and its job goes in here (a start that could not wait).
static var fill: Variant = null

var hud: Canvas2D
var dry: bool = false
## Scenery a dry stage found missing.
var jobs: Array[Callable] = []

var _root: Node2D
var _main: Node2D
var _back_vp: SubViewport
var _back_root: Node2D
var _back_layers: Array[Layer] = []
var _back_used: int = 0
var _back_key: String = ""
var _back_view: Transform2D
var _back_ms: int = 0
var _back_frame: int = 0
var _in_far: bool = false
var _far_par: float = FAR_PAR
var _far_sharp: bool = false
var _painted: int = 0
var _skip: bool = false
var _post: ColorRect
var _top: Node2D
var _top_layers: Array[Layer] = []
var _top_used: int = 0
var _layers: Array[Layer] = []
var _used: int = 0
var _calls: Array = []
var _scene: Dictionary = {}
var _centre: Vector2 = CENTRE
var _zoom: float = 1.0
var _roll: float = 0.0
var _shake: Vector2 = Vector2.ZERO
var _asked: Dictionary[String, bool] = {}
static var _seen: Dictionary[String, int] = {}
static var _filled: int = -1


func _init(root: Node2D = null, post: ColorRect = null, over: Node2D = null) -> void:
	_top = over
	_root = root
	_main = root
	_post = post
	dry = root == null
	if dry:
		return
	_back_vp = SubViewport.new()
	_back_vp.disable_3d = true
	_back_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_back_root = Node2D.new()
	_back_vp.add_child(_back_root)
	root.add_child(_back_vp)


func begin() -> void:
	_used = 0
	_top_used = 0
	_in_far = false
	_skip = false
	_calls.clear()
	camera()
	_shake = Vector2.ZERO
	_scene = {ambient = 0.78, tint = Vector3(0.74, 0.8, 1.0), lights = [], cones = [], moon = 1.0,
		bloom = 0.62, threshold = 0.6, scatter = 0.26, vignette = 0.42, grain = 0.035, sat = 0.96, flash = 0.0}


func end(now: float) -> void:
	if dry:
		return
	var pass_on := Gfx.screen_pass()
	if pass_on:
		_root.modulate = Color.WHITE
	else:
		_low_light()
	for i in range(_used, _layers.size()):
		if _layers[i].visible:
			_layers[i].visible = false
			_layers[i].cb = Callable()
	for i in range(_top_used, _top_layers.size()):
		_top_layers[i].visible = false
	_post.visible = pass_on
	Lighting.apply(_post.material as ShaderMaterial if pass_on else null, _scene, now)
	_forget_old()


## Lets go of everything (the cinematic is over).
func clear() -> void:
	hide_all()
	_seen.clear()
	Scenery.release("cine|")


func hide_all() -> void:
	for l in _layers + _back_layers + _top_layers:
		l.cb = Callable()
		l.visible = false
	_used = 0
	_back_key = ""


# ── Camera ─────────────────────────────────────────────────────────

func camera(centre: Vector2 = CENTRE, zoom: float = 1.0, roll: float = 0.0) -> void:
	_centre = centre
	_zoom = zoom
	_roll = roll


## The breath of a hand-held camera; `k` = how nervous (1 = calm).
func handheld(now: float, k: float = 1.0) -> void:
	var t := now / 1000.0
	_shake += Vector2(sin(t * 0.9) * 1.6 + sin(t * 2.3 + 1.0) * 0.7 + sin(t * 5.1 + 2.0) * 0.22 * k, sin(t * 1.1 + 4.0) * 1.2 + sin(t * 2.9) * 0.55 + sin(t * 6.3) * 0.25 * k) * k
	_roll += (sin(t * 0.7 + 2.0) * 0.0016 + sin(t * 1.9) * 0.0007) * k


## A jolt that dies away: `age` ms since the blow.
func jolt(age: float, amp: float, dur: float = 420.0) -> void:
	if age < 0.0 or age >= dur:
		return
	var k := pow(1.0 - age / dur, 2.0) * amp
	_shake += Vector2(sin(age * 0.081) * k, cos(age * 0.107) * k)


func view(par: float = 1.0) -> Transform2D:
	var z := 1.0 + (_zoom - 1.0) * par
	var c := CENTRE + (_centre - CENTRE) * par
	return Transform2D(_roll, Vector2(z, z), 0.0, CENTRE + _shake * par) * Transform2D(0.0, -c)


# ── Distance ───────────────────────────────────────────────────────

## Room around the view, so the picture can follow the camera until it is
## painted again.
const PAD := 26.0
const FAR_PAR := 0.25


## The layers from here to near() are the distance of the shot `key`.
## `par`: the depth it follows the camera at. `sharp`: at the screen's
## own resolution (a distance that is most of the picture).
func far(key: String, par: float = FAR_PAR, sharp: bool = false) -> void:
	_in_far = true
	_far_par = par
	_far_sharp = sharp
	_painted = Scenery.painted
	if dry:
		return
	var t := Time.get_ticks_msec()
	var f := Engine.get_frames_drawn()
	var every := 62 if Gfx.level == Gfx.HIGH else 100 if Gfx.level == Gfx.MEDIUM else 240
	_skip = key == _back_key and (t - _back_ms < every or f - _back_frame < (4 if Gfx.level > Gfx.LOW else 7)) and not Cine.manual_clock
	if _skip:
		return
	_back_key = key
	_back_ms = t
	_back_frame = f
	_back_view = view(par)
	_back_used = 0


## Texels per unit of the distance.
func _far_k() -> float:
	return Scenery.max_k() if _far_sharp else 1.25 if Gfx.level == Gfx.HIGH else 1.0 if Gfx.level == Gfx.MEDIUM else 0.8


func near() -> void:
	_in_far = false
	if dry:
		return
	if not _skip:
		for i in range(_back_used, _back_layers.size()):
			_back_layers[i].visible = false
		var k := minf(SpriteCache.screen_scale(), _far_k())
		var size := Vector2i(((Vector2(World.CW, World.CH) + Vector2(PAD, PAD) * 2.0) * k).ceil())
		if _back_vp.size != size:
			_back_vp.size = size
		_back_root.transform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2(PAD, PAD) * k)
		_back_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		if Scenery.painted != _painted:
			# Scenery painted this very frame is not in the picture yet.
			_back_key = ""
	_skip = false
	var follow := view(_far_par) * _back_view.affine_inverse()
	var tex := _back_vp.get_texture()
	_layer(BACK, func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		ci.draw_texture_rect(tex, Rect2(-PAD, -PAD, World.CW + PAD * 2.0, World.CH + PAD * 2.0), false), follow, 0.0)


## The siege's own backdrop and fort (Background, Base) as the distance
## of a shot. hp 0..1, mod: a wave condition or null.
func siege(key: String, now: float, hp: float, mod: Variant = null, extra: Callable = Callable()) -> void:
	if dry:
		if not _asked.has("siege"):
			_asked["siege"] = true
			for id: String in Background.LAYERS:
				jobs.append(func() -> void: Background.layer(id, mod))
		var stage := Base.stage_of(hp)
		if not _asked.has("fort%d" % stage):
			_asked["fort%d" % stage] = true
			jobs.append(func() -> void: Base.texture(stage))
		return
	far(key, 1.0, true)
	back(func(ci: CanvasItem, v: Transform2D) -> void:
		# How far right the camera is, for the parallax of the skyline.
		_backdrop(ci, v, maxf(0.0, -v.origin.x / v.x.length()), now, mod)
		Base.d_base(ci, v, hp * 200.0, 200.0, now, 0.0 if mod == "night" else 1.0))
	if extra.is_valid():
		back(extra)
	near()


## Background.d_bg without its own cache of the skyline: this layer is
## one already, and a cache inside a cache shows a camera move late.
static func _backdrop(ci: CanvasItem, v: Transform2D, cam_x: float, now: float, mod: Variant) -> void:
	Background._draw_skyline(ci, v, cam_x, now, mod)
	ci.draw_set_transform_matrix(v * Transform2D(0.0, Vector2(cam_x * (1.0 - Background.CITY_FIRE_PARALLAX), 0)))
	Background.d_plumes(ci, now, cam_x * Background.CITY_FIRE_PARALLAX)
	ci.draw_set_transform_matrix(v)
	var hy := float(Background.HORIZON)
	if Gfx.level == Gfx.HIGH:
		Background.d_mist(ci, now, cam_x, hy - 34.0, 46.0, Color(0.42, 0.40, 0.46, 0.42))
	Background._d_ground(ci, cam_x, v)
	Background.d_street_fires(ci, now, cam_x)
	Background.d_lamps(ci, now, cam_x)
	if Gfx.level == Gfx.HIGH or mod == "fog":
		Background.d_mist(ci, now * 1.3 + 9e4, cam_x, hy - 4.0, 34.0, Color(0.50, 0.54, 0.62, 0.42 if mod == "fog" else 0.20))
	if Gfx.level == Gfx.HIGH:
		Background.d_embers(ci, v, now, cam_x)


# ── Layers ─────────────────────────────────────────────────────────

func back(cb: Callable, par: float = 1.0) -> void:
	_layer(BACK, cb, view(par), 0.0)


## closeup: the scale the figures are drawn at when larger than in play;
## negative: as it is, whatever the zoom (one set of frames for a shot
## that moves in on them).
func act(cb: Callable, par: float = 1.0, closeup: float = 0.0) -> void:
	# A few sizes only, so shots share their frames.
	var need := -closeup if closeup < 0.0 else closeup * maxf(1.0, _zoom)
	_layer(ACT, cb, view(par), 0.0 if need < 1.9 else 2.0 if need < 2.4 else 3.0 if need < 3.5 else 4.5)


func plain(cb: Callable, par: float = 1.0) -> void:
	_layer(PLAIN, cb, view(par), 0.0)


func top(cb: Callable, premultiplied: bool = false) -> void:
	if dry:
		_calls.append([cb, Transform2D.IDENTITY, 0.0])
		return
	var l := _next(_top_layers, _top_used, _top)
	_top_used += 1
	l.cb = cb
	l.view = Transform2D.IDENTITY
	l.material = Scenery.premult() if premultiplied else null
	l.visible = true
	l.queue_redraw()


func _layer(kind: int, cb: Callable, v: Transform2D, closeup: float) -> void:
	if dry:
		_calls.append([cb, v, closeup])
		return
	if _skip:
		return
	var l: Layer
	if _in_far:
		l = _next(_back_layers, _back_used, _back_root)
		_back_used += 1
	else:
		l = _next(_layers, _used, _main)
		_used += 1
	l.cb = cb
	l.view = v
	l.closeup = closeup
	var mat: Material = Scenery.premult() if kind == BACK else LivePaint.shader_material() if kind == ACT else null
	if l.material != mat:
		l.material = mat
	l.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED if kind == BACK else CanvasItem.TEXTURE_REPEAT_DISABLED
	l.visible = true
	l.queue_redraw()


static func _next(pool: Array[Layer], i: int, parent: Node2D) -> Layer:
	if i >= pool.size():
		var n := Layer.new()
		parent.add_child(n)
		pool.append(n)
	return pool[i]


## The layers a dry stage met, run on a canvas item nobody sees.
func run_dry(ci: CanvasItem) -> void:
	for c: Array in _calls:
		SpriteCache.closeup = c[2]
		(c[0] as Callable).call(ci, c[1])
	SpriteCache.closeup = 0.0
	_calls.clear()


## Scenery painted once: `rect` of the shot's space, by painter(p: Pen).
## `fine`: texels per unit against the screen's (more for a layer the
## camera comes close to). `at` moves the picture without repainting it.
func plate(key: String, rect: Rect2, painter: Callable, par: float = 1.0, fine: float = 1.0, at: Vector2 = Vector2.ZERO, a: float = 1.0) -> void:
	var t := texture(key, rect, painter, fine)
	if t == null:
		return
	var r := Rect2(rect.position + at, rect.size)
	back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		ci.draw_texture_rect(t, r, false, Color(a, a, a, a)), par)


## The texture of a plate, or null while it waits to be painted.
func texture(key: String, rect: Rect2, painter: Callable, fine: float = 1.0) -> Texture2D:
	var sc := SpriteCache.screen_scale()
	key = "cine|%s|%.2f" % [key, sc]
	var k := minf(sc * fine, Scenery.max_k() * maxf(1.0, fine))
	if _in_far:
		# No finer than the picture it goes into, but for the zoom.
		k = minf(k, _far_k() * 1.1)
	if not Scenery.has(key):
		if dry:
			if not _asked.has(key):
				_asked[key] = true
				jobs.append(func() -> void: Scenery.bake(key, rect, k, painter))
			return null
	elif dry:
		return null
	if fill != null and not Scenery.has(key):
		# One a frame.
		var f := Engine.get_frames_drawn()
		if f == _filled:
			return null
		_filled = f
	_seen[key] = Time.get_ticks_msec()
	return Scenery.bake(key, rect, k, painter)


## Plates of shots gone by are freed, one at a time.
func _forget_old() -> void:
	var t := Time.get_ticks_msec()
	for key: String in _seen:
		if t - _seen[key] > 1500:
			Scenery.release(key)
			_seen.erase(key)
			return


func forget_asked() -> void:
	_asked.clear()
	jobs.clear()


# ── Light ──────────────────────────────────────────────────────────

func light(p: Vector2, r: float, k: float, col: Vector3, par: float = 1.0) -> void:
	var v := view(par)
	var q := v * p
	var rr := r * v.x.length()
	if k <= 0.01 or q.x < -rr or q.x > World.CW + rr or q.y < -rr or q.y > World.CH + rr:
		return
	(_scene["lights"] as Array).append([q.x, q.y, rr, k, col])


## A beam: from p at angle a (0 = right, down is positive), half width.
func cone(p: Vector2, a: float, half: float, reach: float, k: float, col: Vector3, par: float = 1.0) -> void:
	var v := view(par)
	var q := v * p
	(_scene["cones"] as Array).append([q.x, q.y, a + _roll, half, reach * v.x.length(), k, col])


## Overrides of the shot's grading (the keys of Lighting's scene).
func grade(o: Dictionary) -> void:
	_scene.merge(o, true)


## Without the screen pass the shot still needs its darkness and its
## lamps: the picture is tinted as it draws (no sheet over it to blend)
## and the strongest lights get a soft spot.
func _low_light() -> void:
	var amb: Vector3 = (_scene["tint"] as Vector3) * float(_scene["ambient"])
	var keep := clampf(amb.dot(Vector3(0.299, 0.587, 0.114)) * 1.65, 0.46, 1.0)
	_root.modulate = Color(keep, keep, keep)
	var ls: Array = (_scene["lights"] as Array).duplicate()
	ls.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) * float(a[3]) > float(b[2]) * float(b[3]))
	ls = ls.slice(0, 2)
	_layer(BACK, func(ci: CanvasItem, _v: Transform2D) -> void:
		for l: Array in ls:
			var c: Vector3 = l[4]
			var a := 0.13 * minf(1.5, float(l[3])) / keep
			Scenery.light(ci, Vector2(l[0], l[1]), float(l[2]) * 0.5, float(l[2]) * 0.5, Color(c.x, c.y, c.z, a)), Transform2D.IDENTITY, 0.0)
