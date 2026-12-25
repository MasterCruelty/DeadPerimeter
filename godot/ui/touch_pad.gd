class_name TouchPad
extends Control
## The buttons of the siege and the sortie on a touch screen, outside
## the canvas (ScreenFit decides where). A screen offers
## touch_buttons() -> [{id, text, side, on?, bar?, sub?, press?, hold?}]:
##
##   text   label, emoji drawn as icons       side  0 left, 1 right (landscape)
##   press  Callable() on touch               hold  Callable(down: bool)
##   on     lit                               bar   0..1, a health bar
##   sub    second line, small
##
## Upright there is room for PhoneHud too: it stands under the picture,
## the buttons at the bottom, by the thumbs.
##
## Every finger counts: one can hold a direction while another fires.

const GAP := 8.0

var screen: Control
var rects: Array = []
var _hud: PhoneHud
var _specs: Array = []
var _boxes: Array[Rect2] = []
var _held: Dictionary = {}
var _t: float = 0.0


func _ready() -> void:
	name = "TouchPad"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_to_group("dp_hooks")
	_refresh()


func setup(s: Control, pads: Array) -> void:
	screen = s
	rects = pads
	_refresh()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.12
		_refresh()


func _refresh() -> void:
	if screen == null or not is_instance_valid(screen):
		return
	_specs = screen.call("touch_buttons")
	_boxes = layout(_specs, rects)
	var p := panel(_specs, rects)
	if p.has_area() and _hud == null:
		_hud = PhoneHud.new()
		_hud.screen = screen
		add_child(_hud)
	if _hud != null:
		_hud.visible = p.has_area()
		_hud.screen = screen
		_hud.position = p.position
		_hud.size = p.size
	screen.call("hud_outside", p.has_area())
	queue_redraw()


## Rows of buttons that leave PhoneHud its room: {cols, h}, or {} when
## the pad is too low for both.
static func _rows(n: int, r: Rect2) -> Dictionary:
	for cols: int in [4, 5, 6]:
		var rows := ceili(maxi(n, 8) / float(cols))
		var h := minf(200.0, (r.size.y - PhoneHud.LEAST) / rows - GAP)
		if h >= 118.0:
			return {cols = cols, h = floorf(h)}
	return {}


## Where PhoneHud stands (no area: there is no room for it).
static func panel(specs: Array, pads: Array) -> Rect2:
	if pads.size() != 1:
		return Rect2()
	var r: Rect2 = (pads[0] as Rect2).grow(-GAP)
	var g := _rows(specs.size(), r)
	if g.is_empty():
		return Rect2()
	var used := ceili(maxi(specs.size(), 8) / float(g["cols"])) * (float(g["h"]) + GAP)
	return Rect2(r.position, Vector2(r.size.x, minf(PhoneHud.MOST, r.size.y - used)))


## Button rectangles: under the canvas in rows, or a column on each side.
static func layout(specs: Array, pads: Array) -> Array[Rect2]:
	var out: Array[Rect2] = []
	out.resize(specs.size())
	if pads.size() == 1:
		var r: Rect2 = (pads[0] as Rect2).grow(-GAP)
		var g := _rows(specs.size(), r)
		if not g.is_empty():
			var c: int = g["cols"]
			var bh: float = g["h"]
			var top := r.end.y - ceili(specs.size() / float(c)) * (bh + GAP) + GAP
			var bw := (r.size.x - GAP * (c - 1)) / c
			for i in specs.size():
				out[i] = Rect2(r.position.x + (i % c) * (bw + GAP), top + (i / c) * (bh + GAP), bw, bh)
			return out
		var cols := 6 if specs.size() > 5 else maxi(1, specs.size())
		var rows := ceili(specs.size() / float(cols))
		var w := (r.size.x - GAP * (cols - 1)) / cols
		var h := minf(150.0, (r.size.y - GAP * (rows - 1)) / rows)
		for i in specs.size():
			out[i] = Rect2(r.position + Vector2((i % cols) * (w + GAP), (i / cols) * (h + GAP)), Vector2(w, h))
	elif pads.size() == 2:
		for side in 2:
			var r: Rect2 = (pads[side] as Rect2).grow(-GAP)
			var idx: Array = []
			for i in specs.size():
				if int((specs[i] as Dictionary).get("side", 0)) == side:
					idx.append(i)
			if idx.is_empty():
				continue
			var cols := 2 if idx.size() > 9 else 1
			var rows := ceili(idx.size() / float(cols))
			var h := minf(96.0, (r.size.y - GAP * (rows - 1)) / rows)
			var w := (r.size.x - GAP * (cols - 1)) / cols
			# From the bottom up: where the thumbs are.
			var top := r.end.y - rows * h - (rows - 1) * GAP
			for k in idx.size():
				out[idx[k]] = Rect2(r.position.x + (k % cols) * (w + GAP), top + (k / cols) * (h + GAP), w, h)
	return out


func _hit(p: Vector2) -> int:
	for i in _boxes.size():
		if _boxes[i].grow(GAP / 2).has_point(p):
			return i
	return -1


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or screen == null:
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		var p := get_global_transform().affine_inverse() * t.position
		if t.pressed:
			var i := _hit(p)
			if i >= 0:
				_down(i, t.index)
				get_viewport().set_input_as_handled()
		elif _held.has(t.index):
			_up(t.index)
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		# The mouse event the engine makes from a touch, and a real mouse.
		var mb := e as InputEventMouseButton
		var i := _hit(get_global_transform().affine_inverse() * mb.position)
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			if i >= 0:
				get_viewport().set_input_as_handled()
		elif mb.pressed and i >= 0:
			_down(i, -1)
			get_viewport().set_input_as_handled()
		elif not mb.pressed and _held.has(-1):
			_up(-1)


func _down(i: int, finger: int) -> void:
	var s: Dictionary = _specs[i]
	_held[finger] = s
	if s.has("hold"):
		(s["hold"] as Callable).call(true)
	if s.has("press"):
		(s["press"] as Callable).call()
	_t = 0.0
	queue_redraw()


func _up(finger: int) -> void:
	var s: Dictionary = _held[finger]
	_held.erase(finger)
	if s.has("hold"):
		(s["hold"] as Callable).call(false)
	queue_redraw()


func _exit_tree() -> void:
	for f: Variant in _held.keys():
		_up(f)


func _draw() -> void:
	for r: Rect2 in rects:
		draw_rect(r, Color("#030504"))
	var held := {}
	for f: Variant in _held:
		held[(_held[f] as Dictionary)["id"]] = true
	for i in _specs.size():
		var s: Dictionary = _specs[i]
		var b := _boxes[i]
		var on: bool = s.get("on", false) or held.has(s["id"])
		var press := held.has(s["id"])
		HudKit.plate(self, b, Color("#c8f4a0") if on else Color("#4c7038"), 1.0, Color.TRANSPARENT, Color("#3a721b") if press else Color("#2c5a1c") if on else Color("#142010"), 12, 2)
		# A key's lower edge, gone while it is down.
		if not press:
			draw_rect(Rect2(b.position.x + 12, b.end.y - 5, b.size.x - 24, 2), Color(0, 0, 0, 0.35))
		var text: String = s["text"]
		var f := Style.bold()
		var large := b.size.x > 160.0 and b.size.y > 110.0
		var size := (56 if large else 34) if text.length() <= 3 else 32 if large else 22
		var w := RichLine.width(f, text, size)
		if w > b.size.x - 12:
			size = maxi(11, floori(size * (b.size.x - 12) / w))
		var two := s.has("sub") or s.has("bar")
		var cy := b.get_center().y + size * 0.35 - ((20.0 if large else 10.0) if two else 0.0)
		RichLine.draw(self, f, Vector2(b.get_center().x, cy), text, size, Color.WHITE if on else Style.ink(s.get("col", HudKit.TXT)), 0)
		if s.has("sub"):
			var ss := 27 if large else 16
			var sw := RichLine.width(Style.regular(), s["sub"], ss)
			if sw > b.size.x - 8:
				ss = maxi(8, floori(ss * (b.size.x - 8) / sw))
			RichLine.draw(self, Style.regular(), Vector2(b.get_center().x, cy + (36 if large else 20)), s["sub"], ss, HudKit.TXT, 0)
		if s.has("bar"):
			var v := clampf(float(s["bar"]), 0.0, 1.0)
			var br := Rect2(b.position.x + 8, b.end.y - (20 if large else 12), b.size.x - 16, 12 if large else 5)
			HudKit.bar(self, br, v, HudKit.level_col(v))


## Test hooks (core/web_hooks.gd): "Pad_<id>" for every button.
func hook_points() -> Dictionary:
	var out := {}
	for i in _specs.size():
		out["Pad_" + str((_specs[i] as Dictionary)["id"])] = _boxes[i].get_center()
	return out
