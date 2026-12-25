class_name SpriteCache
## Procedurally drawn sprites are drawn once and reused (port of the
## sprite cache in src/render/actors/paint.js).
##
## A frame is drawn by a painter (a Callable taking a VecCanvas) in
## logical units, rasterised at `res` x the screen scale so it stays
## crisp after lane scaling and zoom, and kept as a texture. Frames are
## evicted least-recently-used past MAX_FRAMES. When the window's scale
## changes enough, the cache is cleared and frames redraw at the new
## resolution on their next use.

const MAX_FRAMES := 1300
const EVICT := 24
## Rasterising above this many texels per logical pixel adds memory, not
## detail.
const MAX_K := 6.0


## A cached frame: the texture and the box it covers, in logical units
## (`ox`, `oy` = where the actor's origin sits inside the box).
class Frame:
	extends RefCounted
	var tex: Texture2D
	var w: float
	var h: float
	var ox: float
	var oy: float
	var k: float
	## Has a normal map (tex is a CanvasTexture): the light pass shapes it.
	var lit: bool = false
	## When it was last asked for.
	var used: int = 0

	func rect() -> Rect2:
		return Rect2(-ox, -oy, w, h)


## Normal maps are kept at this fraction of the colour resolution: light
## changes slowly over a body, and it costs an eighth of the colour.
const NORMAL_K := 0.5

static var _frames: Dictionary[String, Frame] = {}
static var _clock: int = 0
static var _screen: float = 1.0
## The process frame Prewarm last worked in: others wait for it. Kept here
## because Cine naming Prewarm closes a circle of scripts that the engine
## frees twice at exit.
static var queue_ran: int = -9
static var drawn: int = 0     # frames rasterised so far (stats / tests)


## Screen pixels per logical pixel. Called by the main scene on resize.
static func set_screen_scale(s: float) -> void:
	var q := step_of(s)
	if q == _screen:
		return
	_screen = q
	if q != _shelf_scale:
		clear()
		return
	# Painted beforehand for this scale: these stay, under their own names.
	for key: String in _frames.keys():
		var f := _frames[key]
		_frames.erase(key)
		if key.begins_with(SHELF):
			_frames[key.substr(SHELF.length())] = f
	_shelf_scale = 0.0


## Quarter steps: a few pixels of window resizing doesn't redraw.
static func step_of(s: float) -> float:
	return maxf(0.25, snappedf(s, 0.25))


# A page on a phone draws at another scale than the cinematic it leads
# to. What is painted ahead for that one waits under a marked name.
const SHELF := "shelf|"
static var _mark: String = ""
static var _shelf_scale: float = 0.0
static var _page_scale: float = 0.0


## Frames are asked for and painted at scale `s` until use_shelf(0).
static func use_shelf(s: float) -> void:
	if s > 0.0:
		if s != _shelf_scale:
			drop_shelf()
			_shelf_scale = s
		_page_scale = _screen
		_screen = s
		_mark = SHELF
	elif _mark != "":
		_screen = _page_scale
		_mark = ""


static func shelf_scale() -> float:
	return _shelf_scale


static func drop_shelf() -> void:
	if _shelf_scale == 0.0:
		return
	_shelf_scale = 0.0
	for key: String in _frames.keys():
		if key.begins_with(SHELF):
			_frames.erase(key)


static func screen_scale() -> float:
	return _screen


static func clear() -> void:
	_shelf_scale = 0.0
	_frames.clear()


static func count() -> int:
	return _frames.size()


static func has(key: String) -> bool:
	return _frames.has(_mark + key)


## Which frame of an animation to draw now: `f` if it is painted, or if
## nothing was painted yet in this drawn frame; else the nearest earlier
## one that is. A crowd arriving before its frames were prepared then
## moves a little coarser for a moment instead of stalling the game.
## prefix + frame number = the cache key.
static func ready_frame(prefix: String, f: int, n: int) -> int:
	if closeup > 0.0 or later is Array:
		return f
	prefix = _mark + prefix
	if _frames.has(prefix + str(f)):
		return f
	var tick := Engine.get_process_frames()
	if tick != _paint_tick:
		_paint_tick = tick
		return f
	for i in range(1, n):
		var g := posmod(f - i, n)
		if _frames.has(prefix + str(g)):
			return g
	return f


static var _paint_tick: int = -1

## A cinematic shows figures several times their usual size: while this
## is set (the scale they are drawn at), frames are painted at least that
## fine, under keys of their own.
static var closeup: float = 0.0
const MAX_CLOSEUP_K := 9.0
## On low they are painted at this at most (unless a finer one is there).
const LOW_CLOSEUP := 3.0


## Returns the frame for `key`, drawing it with `draw` the first time.
## box: Rect2(-ox, -oy, w, h), the area the painter draws in, around the
## actor's origin. `lit`: for actors and props standing in the light. The
## frame is trimmed to what was painted (its rect() is then smaller than
## `box`, which saves memory and fill) and gets a normal map unless the
## graphics level is low.
static func frame(key: String, box: Rect2, draw: Callable, res: float = 1.5, lit: bool = false) -> Frame:
	key = _mark + key
	var near := closeup > res
	if near:
		res = closeup
		if closeup > LOW_CLOSEUP and Gfx.level == Gfx.LOW and not _frames.has(key + "^%.1f" % closeup):
			res = LOW_CLOSEUP
		key += "^%.1f" % res
	var f: Frame = _frames.get(key)
	if f != null:
		_clock += 1
		f.used = _clock
		return f
	if later is Array:
		if not _asked.has(key):
			_asked[key] = true
			(later as Array).append(func() -> void:
				_asked.erase(key)
				if not _frames.has(key):
					_paint(key, box, draw, res, lit, near))
		return _blank()
	return _paint(key, box, draw, res, lit, near)


static func _paint(key: String, box: Rect2, draw: Callable, res: float, lit: bool, near: bool) -> Frame:
	var f: Frame
	var k := minf(res * _screen, MAX_CLOSEUP_K if near else MAX_K)
	if lit:
		f = _lit_frame(box, draw, k)
		_store(key, f)
		return f
	var img := render(box, draw, k)
	f = Frame.new()
	f.tex = ImageTexture.create_from_image(img)
	f.w = box.size.x
	f.h = box.size.y
	f.ox = -box.position.x
	f.oy = -box.position.y
	f.k = k
	_store(key, f)
	return f


## While this is an Array, a missing frame is not painted: the job that
## paints it goes in here and an empty frame comes back (a cinematic
## rehearsing its next shot).
static var later: Variant = null
static var _asked: Dictionary[String, bool] = {}
static var _empty: Frame


static func forget_asked() -> void:
	_asked.clear()


static func _blank() -> Frame:
	if _empty == null:
		_empty = Frame.new()
		_empty.tex = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
		_empty.w = 1.0
		_empty.h = 1.0
		_empty.k = 1.0
	return _empty


static func _store(key: String, f: Frame) -> void:
	_frames[key] = f
	drawn += 1
	_clock += 1
	f.used = _clock
	if _frames.size() > MAX_FRAMES:
		_evict()


## Drops the frames not asked for the longest, some at a time: looking
## for them takes a walk through all.
static func _evict() -> void:
	var by_use := _frames.keys()
	by_use.sort_custom(func(a: String, b: String) -> bool: return _frames[a].used < _frames[b].used)
	for i in _frames.size() - MAX_FRAMES + EVICT:
		_frames.erase(by_use[i])


## The frame `key` when it is painted and nothing special is going on (a
## close-up, a scale painted ahead), else null: ask frame() then. Spares
## the callers of every frame the painter they would not use.
static func painted(key: String) -> Frame:
	if closeup > 0.0 or _mark != "":
		return null
	var f: Frame = _frames.get(key)
	if f != null:
		_clock += 1
		f.used = _clock
	return f


static func _lit_frame(box: Rect2, draw: Callable, k: float) -> Frame:
	var normals := Gfx.normal_maps()
	var c := VecCanvas.new()
	c.relief_on = normals
	c.set_transform(k, 0.0, 0.0, k, -box.position.x * k, -box.position.y * k)
	draw.call(c)
	var size := Vector2i(ceili(box.size.x * k), ceili(box.size.y * k))
	var img := c.rasterize(size.x, size.y)
	# Trim to the painted area, on whole texels of the normal map.
	var step := roundi(1.0 / NORMAL_K)
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		used = Rect2i(0, 0, step, step)
	var a := Vector2i(used.position.x / step * step, used.position.y / step * step)
	var b := used.end
	b = Vector2i(ceili(float(b.x) / step) * step, ceili(float(b.y) / step) * step)
	var r := Rect2i(a, b - a)
	var f := Frame.new()
	f.w = r.size.x / k
	f.h = r.size.y / k
	f.ox = -(box.position.x + a.x / k)
	f.oy = -(box.position.y + a.y / k)
	f.k = k
	var col := ImageTexture.create_from_image(img.get_region(r))
	f.tex = col
	var nm := c.normal_map(size.x, size.y, k, NORMAL_K) if normals else null
	if nm != null:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = col
		ct.normal_texture = ImageTexture.create_from_image(nm.get_region(Rect2i(a / step, r.size / step)))
		f.tex = ct
		f.lit = true
	return f


## Texture memory of the cached frames, in bytes (perf checks): RGBA8
## colour plus the RG8 normal map.
static func memory() -> int:
	var sum := 0
	for key: String in _frames:
		var f := _frames[key]
		var px := roundi(f.w * f.k) * roundi(f.h * f.k)
		sum += px * 4 + (int(px * NORMAL_K * NORMAL_K) * 2 if f.lit else 0)
	return sum


## Draws the painter into an image at k texels per logical unit.
static func render(box: Rect2, draw: Callable, k: float) -> Image:
	var c := VecCanvas.new()
	c.set_transform(k, 0.0, 0.0, k, -box.position.x * k, -box.position.y * k)
	draw.call(c)
	return c.rasterize(ceili(box.size.x * k), ceili(box.size.y * k))


## Draws a frame with its origin at `xf` (actor space -> canvas item).
static func blit(ci: CanvasItem, f: Frame, xf: Transform2D = Transform2D.IDENTITY, modulate: Color = Color.WHITE) -> void:
	ci.draw_set_transform_matrix(xf)
	ci.draw_texture_rect(f.tex, f.rect(), false, modulate)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
