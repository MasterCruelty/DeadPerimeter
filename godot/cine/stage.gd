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
##   st.light(p, r, k, col, par) / st.cone(...) / st.grade({...})
##   st.hud              a Canvas2D over everything, for text and fades
##
## Callbacks are cb(ci: CanvasItem, v: Transform2D): v maps the shot's
## coordinates to the screen, and goes into every draw transform (the
## lights and the shadows are worked out in screen units). `par` is the
## layer's depth: 1 moves with the subject, 0 does not move at all, above
## 1 is nearer than the subject.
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
	## Frames not painted yet are left out instead of holding the picture.
	var later: Variant = null

	func _draw() -> void:
		if not cb.is_valid():
			return
		SpriteCache.closeup = closeup
		SpriteCache.later = later
		cb.call(self, view)
		SpriteCache.closeup = 0.0
		SpriteCache.later = null
		draw_set_transform_matrix(Transform2D.IDENTITY)


var hud: Canvas2D
var dry: bool = false
## Jobs a dry (or opening) stage collects.
var jobs: Array[Callable] = []
## True while the first shot is still being painted behind black.
var opening: bool = false

var _root: Node2D
var _post: ColorRect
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


func _init(root: Node2D = null, post: ColorRect = null) -> void:
	_root = root
	_post = post
	dry = root == null


func begin() -> void:
	_used = 0
	_calls.clear()
	camera()
	_shake = Vector2.ZERO
	_scene = {ambient = 0.78, tint = Vector3(0.74, 0.8, 1.0), lights = [], cones = [], moon = 1.0,
		bloom = 0.62, threshold = 0.6, scatter = 0.26, vignette = 0.42, grain = 0.035, sat = 0.96, flash = 0.0}


func end(now: float) -> void:
	if dry:
		return
	var pass_on := Gfx.screen_pass()
	if not pass_on:
		_low_light()
	for i in range(_used, _layers.size()):
		if _layers[i].visible:
			_layers[i].visible = false
			_layers[i].cb = Callable()
	_post.visible = pass_on
	Lighting.apply(_post.material as ShaderMaterial if pass_on else null, _scene, now)
	_forget_old()


## Lets go of everything (the cinematic is over).
func clear() -> void:
	for l in _layers:
		l.cb = Callable()
		l.visible = false
	_used = 0
	_seen.clear()
	Scenery.release("cine|")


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


# ── Layers ─────────────────────────────────────────────────────────

func back(cb: Callable, par: float = 1.0) -> void:
	_layer(BACK, cb, view(par), 0.0)


## closeup: the scale the figures are drawn at when larger than in play.
func act(cb: Callable, par: float = 1.0, closeup: float = 0.0) -> void:
	_layer(ACT, cb, view(par), snappedf(closeup * maxf(1.0, _zoom), 0.5) if closeup > 0.0 else 0.0)


func plain(cb: Callable, par: float = 1.0) -> void:
	_layer(PLAIN, cb, view(par), 0.0)


func _layer(kind: int, cb: Callable, v: Transform2D, closeup: float) -> void:
	if dry:
		_calls.append([cb, v, closeup])
		return
	if _used >= _layers.size():
		var n := Layer.new()
		_root.add_child(n)
		_layers.append(n)
	var l := _layers[_used]
	_used += 1
	l.cb = cb
	l.view = v
	l.closeup = closeup
	l.later = jobs if opening else null
	var mat: Material = Scenery.premult() if kind == BACK else LivePaint.shader_material() if kind == ACT else null
	if l.material != mat:
		l.material = mat
	l.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED if kind == BACK else CanvasItem.TEXTURE_REPEAT_DISABLED
	l.visible = true
	l.queue_redraw()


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
	if not Scenery.has(key):
		if dry or opening:
			if not _asked.has(key):
				_asked[key] = true
				jobs.append(func() -> void: Scenery.bake(key, rect, k, painter))
			return null
	elif dry:
		return null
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
## lamps: one dark sheet and a soft spot per strong light.
func _low_light() -> void:
	var amb: Vector3 = (_scene["tint"] as Vector3) * float(_scene["ambient"])
	var keep := clampf(amb.dot(Vector3(0.299, 0.587, 0.114)) * 1.35, 0.25, 1.0)
	var ls: Array = (_scene["lights"] as Array).duplicate()
	ls.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) * float(a[3]) > float(b[2]) * float(b[3]))
	ls = ls.slice(0, 6)
	_layer(BACK, func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_rect(Rect2(0, 0, World.CW, World.CH), Color(amb.x * 0.02, amb.y * 0.02, amb.z * 0.03, 1.0 - keep))
		for l: Array in ls:
			var c: Vector3 = l[4]
			Scenery.light(ci, Vector2(l[0], l[1]), float(l[2]) * 0.8, float(l[2]) * 0.8, Color(c.x, c.y, c.z, 0.20 * minf(1.5, float(l[3])))), Transform2D.IDENTITY, 0.0)
