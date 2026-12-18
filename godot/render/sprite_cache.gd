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

const MAX_FRAMES := 900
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

	func rect() -> Rect2:
		return Rect2(-ox, -oy, w, h)


static var _frames: Dictionary[String, Frame] = {}
static var _screen: float = 1.0
static var drawn: int = 0     # frames rasterised so far (stats / tests)


## Screen pixels per logical pixel. Called by the main scene on resize.
static func set_screen_scale(s: float) -> void:
	# Quarter steps: a few pixels of window resizing doesn't redraw.
	var q := maxf(0.25, snappedf(s, 0.25))
	if q == _screen:
		return
	_screen = q
	clear()


static func screen_scale() -> float:
	return _screen


static func clear() -> void:
	_frames.clear()


static func count() -> int:
	return _frames.size()


## Returns the frame for `key`, drawing it with `draw` the first time.
## box: Rect2(-ox, -oy, w, h), the area the painter draws in, around the
## actor's origin.
static func frame(key: String, box: Rect2, draw: Callable, res: float = 1.5) -> Frame:
	var f: Frame = _frames.get(key)
	if f != null:
		_frames.erase(key)   # LRU touch: move to the back
		_frames[key] = f
		return f
	var k := minf(res * _screen, MAX_K)
	var img := render(box, draw, k)
	f = Frame.new()
	f.tex = ImageTexture.create_from_image(img)
	f.w = box.size.x
	f.h = box.size.y
	f.ox = -box.position.x
	f.oy = -box.position.y
	f.k = k
	_frames[key] = f
	drawn += 1
	if _frames.size() > MAX_FRAMES:
		_frames.erase(_frames.keys()[0])
	return f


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
