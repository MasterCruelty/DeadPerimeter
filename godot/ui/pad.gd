extends Node
## Gamepad (autoload "Pad"). Its buttons become the keys and the clicks
## the screens already answer to, by what is on show:
##
##   cine     any button skips
##   sortie   the stick walks, every button is a key
##   siege    the stick moves a cursor, A clicks, the rest gives orders
##   place    a barricade or a turret to put down: A confirms, B cancels
##   trade    A accepts, B refuses
##   menu     cursor; the D-pad jumps from button to button, the right
##            stick scrolls
##
## A screen with a map of its own is in the group "pad" and has
## pad_map(). `active` is true from the first touch of the pad to the
## first of the mouse or the keyboard: hints and prompts follow it.

## Events made here, told from those of a real mouse or keyboard.
const DEVICE := 77
const DEAD := 0.35
const WALK := 0.45
const CURSOR := 620.0

const KEYS := {
	sortie = {JOY_BUTTON_A: KEY_C, JOY_BUTTON_B: KEY_SHIFT, JOY_BUTTON_X: KEY_F, JOY_BUTTON_Y: KEY_E, JOY_BUTTON_LEFT_SHOULDER: KEY_G,
		JOY_BUTTON_RIGHT_SHOULDER: KEY_R, JOY_BUTTON_DPAD_UP: KEY_Q, JOY_BUTTON_DPAD_DOWN: KEY_X, JOY_BUTTON_DPAD_LEFT: KEY_A, JOY_BUTTON_DPAD_RIGHT: KEY_D,
		JOY_BUTTON_START: KEY_ESCAPE, "LT": KEY_V, "RT": KEY_SPACE},
	siege = {JOY_BUTTON_B: KEY_H, JOY_BUTTON_X: KEY_E, JOY_BUTTON_Y: KEY_T, JOY_BUTTON_DPAD_UP: KEY_PLUS, JOY_BUTTON_DPAD_DOWN: KEY_MINUS,
		JOY_BUTTON_DPAD_RIGHT: KEY_F, JOY_BUTTON_START: KEY_ESCAPE, "LT": KEY_B, "RT": KEY_G},
	place = {JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_START: KEY_ESCAPE},
	trade = {JOY_BUTTON_A: KEY_Y, JOY_BUTTON_B: KEY_N},
	menu = {JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_START: KEY_ESCAPE},
	cine = {JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_B: KEY_SPACE, JOY_BUTTON_X: KEY_SPACE, JOY_BUTTON_Y: KEY_SPACE, JOY_BUTTON_START: KEY_SPACE},
}
const DIRS := {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}

## What a key hint reads while the pad is in use.
const LABELS := {
	sortie = {"A/D": "LS", "W/S": "LS", "SPACE": "RT", "SPAZIO": "RT", "C": "A", "SHIFT": "B", "MAIUSC": "B", "⇧": "B", "F": "X", "E": "Y", "G": "LB", "R": "RB",
		"Q": "↑", "X": "↓", "V": "LT", "ESC": "START", "Y": "A", "N": "B"},
	siege = {"1-9": "LB/RB", "←/→": "RS", "F": "→", "E": "X", "H": "B", "T": "Y", "B": "LT", "G": "RT", "ESC": "START"},
}
const HELP := {
	sortie = ["left stick: move, also in depth · RT: fire", "A: jump · B: dodge roll · X: melee · Y: stairs, ladders, doors",
		"LB: grenade · RB: reload · LT: ability", "D-pad up: swap gun / melee weapon · down: sneak", "START: pause"],
	siege = ["left stick: cursor · A: move there, or pick a target", "LB / RB: soldier before, after · right stick: pan", "B: hold · Y: focus fire · LT: to the wall",
		"X: ability · RT: smoke · D-pad up / down: zoom · right: 2× speed"],
}

var active: bool = false
var at: Vector2 = Vector2(450, 300)
var _axis: Dictionary = {}
## Source (button, "LT", "stick left"…) -> key held down for it.
var _held: Dictionary = {}
var _repeat: Dictionary = {}
var _layer: CanvasLayer
var _cursor: Control


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_cursor = _Cursor.new()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.visible = false
	_layer.add_child(_cursor)
	set_process(false)
	Input.joy_connection_changed.connect(func(_id: int, on: bool) -> void:
		if not on:
			_leave())


func map() -> String:
	if Cine.is_playing():
		return "cine"
	var s := get_tree().get_first_node_in_group("pad")
	return str(s.call("pad_map")) if s != null else "menu"


## The word on a key cap: the pad's button while the pad is in use.
func label(k: String) -> String:
	if not active:
		return k
	var s := get_tree().get_first_node_in_group("pad")
	return (LABELS["siege" if s is SiegeScreen else "sortie"] as Dictionary).get(k, k) if s != null else k


func help(lines: Array, kind: String) -> Array:
	return HELP[kind] if active else lines


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_all()


func _input(e: InputEvent) -> void:
	if e.device == DEVICE:
		return
	if e is InputEventJoypadButton:
		_enter()
		_button((e as InputEventJoypadButton).button_index, e.is_pressed())
	elif e is InputEventJoypadMotion:
		_motion(e as InputEventJoypadMotion)
	elif active and (e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch or (e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() > 1.0)):
		_leave()


func _enter() -> void:
	if active:
		return
	active = true
	set_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _leave() -> void:
	_release_all()
	if not active:
		return
	active = false
	set_process(false)
	_cursor.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _release_all() -> void:
	for src: Variant in _held.keys():
		_hold(src, KEY_NONE)
	_axis.clear()
	_repeat.clear()


func _motion(e: InputEventJoypadMotion) -> void:
	# A stick at rest is never quite still.
	if not active and absf(e.axis_value) < 0.5:
		return
	_enter()
	_axis[e.axis] = e.axis_value
	for q: Array in [[JOY_AXIS_TRIGGER_LEFT, "LT"], [JOY_AXIS_TRIGGER_RIGHT, "RT"]]:
		if e.axis == q[0]:
			var down := e.axis_value > (0.3 if _held.has(q[1]) else 0.5)
			if down != _held.has(q[1]):
				_button(q[1], down)


func _button(b: Variant, down: bool) -> void:
	if not down:
		_repeat.erase(b)
		_hold(b, KEY_NONE)
		return
	var m := map()
	var key: Key = (KEYS[m] as Dictionary).get(b, KEY_NONE)
	if key != KEY_NONE:
		_hold(b, key)
	elif b is int and b == JOY_BUTTON_A:
		_click()
	elif m == "siege" and (b is int and (b == JOY_BUTTON_LEFT_SHOULDER or b == JOY_BUTTON_RIGHT_SHOULDER)):
		get_tree().get_first_node_in_group("pad").call("next_soldier", -1 if b == JOY_BUTTON_LEFT_SHOULDER else 1)
	elif m == "menu" and DIRS.has(b):
		_repeat[b] = 0.4
		_jump(DIRS[b])


## `src` holds `key`, or nothing: what it held before is let go.
func _hold(src: Variant, key: Key) -> void:
	var was: Key = _held.get(src, KEY_NONE)
	if was == key:
		return
	_held.erase(src)
	if was != KEY_NONE and not _held.values().has(was):
		_key(was, false)
	if key != KEY_NONE:
		var fresh := not _held.values().has(key)
		_held[src] = key
		if fresh:
			_key(key, true)


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.device = DEVICE
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	get_tree().root.push_input(e, true)


func _click() -> void:
	_move()
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.device = DEVICE
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		get_tree().root.push_input(e, true)


func _move() -> void:
	var e := InputEventMouseMotion.new()
	e.device = DEVICE
	e.position = at
	e.global_position = at
	get_tree().root.push_input(e, true)


func _stick(x: int, y: int) -> Vector2:
	var v := Vector2(_axis.get(x, 0.0), _axis.get(y, 0.0)).limit_length(1.0)
	var l := v.length()
	return Vector2.ZERO if l < DEAD else v / l * (l - DEAD) / (1.0 - DEAD)


func _process(dt: float) -> void:
	var m := map()
	var walks := m == "sortie"
	var lx: float = _axis.get(JOY_AXIS_LEFT_X, 0.0)
	var ly: float = _axis.get(JOY_AXIS_LEFT_Y, 0.0)
	_hold("stick left", KEY_A if walks and lx < -WALK else KEY_NONE)
	_hold("stick right", KEY_D if walks and lx > WALK else KEY_NONE)
	_hold("stick up", KEY_W if walks and ly < -WALK - 0.1 else KEY_NONE)
	_hold("stick down", KEY_S if walks and ly > WALK + 0.1 else KEY_NONE)
	var rx: float = _axis.get(JOY_AXIS_RIGHT_X, 0.0)
	var pans := m == "siege"
	_hold("pan left", KEY_LEFT if pans and rx < -WALK else KEY_NONE)
	_hold("pan right", KEY_RIGHT if pans and rx > WALK else KEY_NONE)
	var pointed := m in ["siege", "place", "menu"]
	_cursor.visible = pointed
	if not pointed:
		return
	var view := get_tree().root.get_visible_rect().size
	var v := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if v != Vector2.ZERO:
		var to := at + v * v.length() * CURSOR * dt * maxf(0.6, minf(view.x, view.y) / 530.0)
		if m == "menu" and (to.y < 0.0 or to.y > view.y):
			_scroll(signf(v.y) * 700.0 * dt)
		at = to.clamp(Vector2.ONE, view - Vector2.ONE)
		_move()
	at = at.clamp(Vector2.ONE, view - Vector2.ONE)
	_cursor.position = at
	if m == "menu":
		var s := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		if s.y != 0.0:
			_scroll(s.y * 900.0 * dt)
		for b: int in _repeat.keys():
			_repeat[b] = float(_repeat[b]) - dt
			if float(_repeat[b]) <= 0.0:
				_repeat[b] = 0.13
				_jump(DIRS[b])


## Scrolls the page under the cursor, else the first there is.
func _scroll(px: float) -> void:
	var best: ScrollContainer = null
	for n: ScrollContainer in _shown("ScrollContainer"):
		if n.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and (best == null or n.get_global_rect().has_point(at)):
			best = n
	if best != null:
		best.scroll_vertical += roundi(px) if absf(px) >= 1.0 else int(signf(px))


func _shown(type: String) -> Array:
	return get_tree().root.find_children("*", type, true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree())


## From the cursor to the nearest button that way, which is scrolled
## into view. With none, the page scrolls.
func _jump(dir: Vector2) -> void:
	var view := get_tree().root.get_visible_rect()
	var best: BaseButton = null
	var least := INF
	for b: BaseButton in _shown("BaseButton"):
		if b.disabled or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		var r := b.get_global_rect()
		if r.has_point(at) or (_page_of(b) == null and not view.intersects(r)):
			continue
		# From the nearest edge, so that wide buttons are not far away.
		var d := r.get_center() - at
		var ahead := d.dot(dir)
		if ahead <= 2.0:
			continue
		var side := maxf(0.0, absf(d.dot(dir.orthogonal())) - (r.size.x if dir.x == 0.0 else r.size.y) / 2.0)
		var cost := ahead + side * 3.0
		if cost < least:
			least = cost
			best = b
	if best == null:
		_scroll(dir.y * 120.0)
		return
	var page := _page_of(best)
	if page != null:
		page.ensure_control_visible(best)
		await get_tree().process_frame
		if not is_instance_valid(best) or not best.is_inside_tree():
			return
	at = best.get_global_rect().get_center().clamp(Vector2.ONE, view.size - Vector2.ONE)
	_move()


func _page_of(c: Node) -> ScrollContainer:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return p
		p = p.get_parent()
	return null


class _Cursor:
	extends Control

	func _draw() -> void:
		for q: Array in [[Color(0, 0, 0, 0.75), 4.0], [Color("#ffe8a8"), 1.8]]:
			draw_arc(Vector2.ZERO, 9.0, 0, TAU, 32, q[0], q[1], true)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(d * 6.0, d * 13.0, q[0], q[1], true)
		draw_circle(Vector2.ZERO, 1.6, Color("#ffe8a8"))
