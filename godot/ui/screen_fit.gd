class_name ScreenFit
## How the logical view maps onto the window.
##
## Normally it is the 900 x 530 canvas, scaled to the window keeping its
## aspect. Two cases need more on small screens:
##
## - pages (title, command center, expedition, end screens) were HTML in
##   the React build: on a window smaller than the canvas they reflowed
##   at CSS pixel size instead of shrinking. There the logical view is
##   the window in CSS pixels, so text and buttons keep their size.
## - siege and sortie on a touch screen: the buttons under the React
##   canvas. The view grows by the part of the window the canvas leaves
##   free, and TouchPad puts large buttons there (under the canvas in
##   portrait, on both sides in landscape).

const CANVAS := Vector2(900, 530)
## Room (logical px) needed to put the touch buttons outside the canvas.
const MIN_UNDER := 90.0
const MIN_SIDE := 80.0

## Tests set it (true / false); null asks the platform.
static var fake_touch: Variant = null
## True while pages use CSS pixels (the siege then draws at another scale).
static var small_page: bool = false
static var _touch: Variant = null


## A finger is the main pointer.
static func touch() -> bool:
	if fake_touch is bool:
		return fake_touch
	if _touch == null:
		if OS.has_feature("web"):
			_touch = bool(JavaScriptBridge.eval("!!(window.matchMedia && matchMedia('(pointer: coarse)').matches)", true))
		else:
			_touch = OS.has_feature("mobile")
	return _touch


## CSS pixels per window pixel's inverse (devicePixelRatio).
static func dpr() -> float:
	return maxf(1.0, DisplayServer.screen_get_scale()) if OS.has_feature("web") else 1.0


## {size: logical view, canvas: where the 900 x 530 canvas goes in it,
## pads: [Rect2] free for touch buttons}.
static func fit(window: Vector2, ratio: float, page: bool, is_touch: bool) -> Dictionary:
	var css := window / ratio
	if window.x < 1 or window.y < 1:
		return {size = CANVAS, canvas = Rect2(Vector2.ZERO, CANVAS), pads = []}
	if page:
		if minf(css.x / CANVAS.x, css.y / CANVAS.y) < 1.0:
			var sz := Vector2(maxf(320.0, css.x), maxf(200.0, css.y))
			return {size = sz.round(), canvas = Rect2(Vector2.ZERO, sz.round()), pads = []}
		return {size = CANVAS, canvas = Rect2(Vector2.ZERO, CANVAS), pads = []}
	if is_touch:
		var h := CANVAS.x * css.y / css.x
		if h - CANVAS.y >= MIN_UNDER:
			var sz := Vector2(CANVAS.x, floorf(h))
			return {size = sz, canvas = Rect2(Vector2.ZERO, CANVAS), pads = [Rect2(0, CANVAS.y, sz.x, sz.y - CANVAS.y)]}
		var w := CANVAS.y * css.x / css.y
		var side := floorf((w - CANVAS.x) / 2.0)
		if side >= MIN_SIDE:
			return {size = Vector2(CANVAS.x + side * 2, CANVAS.y), canvas = Rect2(Vector2(side, 0), CANVAS),
				pads = [Rect2(0, 0, side, CANVAS.y), Rect2(side + CANVAS.x, 0, side, CANVAS.y)]}
	return {size = CANVAS, canvas = Rect2(Vector2.ZERO, CANVAS), pads = []}


## Window pixels per logical pixel of a fitted view.
static func scale_of(window: Vector2, size: Vector2) -> float:
	return minf(window.x / size.x, window.y / size.y)
