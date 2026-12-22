class_name Motion
## Short movements of the screens. They only touch how things look:
## nothing waits for them, and input works from the first frame. Off
## when the player asks the system for less motion.

const PAGE_MS := 170.0
const OPEN_MS := 140.0

static var _reduced: Variant = null
## Tests and the screenshot tools set it (true: nothing moves).
static var still: bool = false


static func reduced() -> bool:
	if still:
		return true
	if _reduced == null:
		_reduced = false
		if OS.has_feature("web"):
			_reduced = bool(JavaScriptBridge.eval("!!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches)", true))
	return _reduced


## A panel that has just opened: it comes up from half light.
static func open(c: Control) -> void:
	if reduced() or not c.is_inside_tree():
		return
	c.modulate.a = 0.25
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 1.0, OPEN_MS / 1000.0).set_ease(Tween.EASE_OUT)


## The sheet over a screen that has just been put up: dark, then gone.
## It never takes the pointer.
static func page(host: Control) -> void:
	if reduced() or not host.is_inside_tree():
		return
	var s := Sheet.new()
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(s)


## Two dark halves drawing apart with a lit seam, like the terminal's
## tube catching up with the new picture.
class Sheet:
	extends Control
	var t := 0.0

	func _process(delta: float) -> void:
		# A slow first frame (the page being built) does not eat it all.
		t += minf(delta, 0.04) * 1000.0 / PAGE_MS
		if t >= 1.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := clampf(t, 0.0, 1.0)
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		var h := size.y / 2.0 * (1.0 - e)
		var dark := Color(0.012, 0.022, 0.012, 1.0 - k * 0.6)
		draw_rect(Rect2(0, 0, size.x, h), dark)
		draw_rect(Rect2(0, size.y - h, size.x, h), dark)
		var line := Color(C.acc, 0.55 * (1.0 - k))
		draw_rect(Rect2(0, h - 1, size.x, 1), line)
		draw_rect(Rect2(0, size.y - h, size.x, 1), line)


## A number that runs to its new value and flashes when it changes:
## green up, red down. The text is right from the first frame on
## `value`; only the drawing catches up.
class Counter:
	extends Control
	var value: float = 0.0
	var shown: float = 0.0
	var px: int = 15
	var color: Color = C.acc
	var centered: bool = false
	var _flash: float = 0.0
	var _up: bool = true

	func _init(v: float, size_px: int, col: Color) -> void:
		value = v
		shown = v
		px = size_px
		color = col
		mouse_filter = MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, px + 3)
		set_process(false)

	func set_value(v: float, col: Color) -> void:
		color = col
		if v != value:
			_up = v > value
			value = v
			_flash = 1.0
			if Motion.reduced():
				shown = v
			set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		var d := minf(delta, 0.05)
		shown = lerpf(shown, value, 1.0 - exp(-d * 14.0))
		if absf(shown - value) < 0.5:
			shown = value
		_flash = maxf(0.0, _flash - d / 0.7)
		if shown == value and _flash <= 0.0:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var f := Style.bold()
		var s := Report.num(value) if shown == value else str(roundi(shown))
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var fs := px
		if w > size.x and size.x > 4.0:
			fs = maxi(8, floori(px * size.x / w))
			w = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var col := color.lerp(Color("#d8ffb8") if _up else Color("#ff8a78"), _flash)
		draw_string(f, Vector2((size.x - w) / 2.0 if centered else 0.0, size.y - 3.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
