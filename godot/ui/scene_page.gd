class_name ScenePage
extends Control
## The frame of the title and of the end screens: the fort at night
## (TitleScene) behind, a shade the texts stand on, and a scrolling
## layer with a heading over the sky and a panel. Wide views put the
## panel on the right; upright ones (a phone) under the heading.

var scene: TitleScene
var scroll: ScrollContainer
var center: MarginContainer
var _bg: ColorRect
var _crt: ShaderMaterial
var _port: SubViewport
var _stage: TextureRect
var _shade: TextureRect


func _init(mode: String = "hold") -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_PASS
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/crt.gdshader")
	_crt = mat
	_bg.material = mat
	add_child(_bg)
	_port = SubViewport.new()
	_port.disable_3d = true
	_port.gui_disable_input = true
	_port.transparent_bg = false
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_port)
	scene = TitleScene.new(mode)
	scene.port = _port
	_port.add_child(scene)
	_stage = TextureRect.new()
	_stage.name = "Stage"
	_stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.texture = _port.get_texture()
	scene.picture = _stage
	add_child(_stage)
	_shade = TextureRect.new()
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_shade)
	scroll = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	CUI.scroll_look(scroll)
	add_child(scroll)
	center = MarginContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(center)
	resized.connect(arrange)


## Taller than wide: a phone held upright.
func upright() -> bool:
	return size.x < 600.0


func arrange() -> void:
	center.custom_minimum_size = Vector2(0, size.y)
	var mat := _crt
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("px", maxf(1.0, roundf(SpriteCache.screen_scale())))
	# The scene covers the view; upright, its upper part, over the dark
	# its shade ends in.
	var up := upright()
	_bg.color = Color(0.012, 0.022, 0.012)
	_bg.material = null if up else mat
	var room := Vector2(size.x, size.y * 0.60) if up else size
	var k := maxf(room.x / World.CW, room.y / World.CH) * (1.0 if up else 1.2)
	_stage.size = room
	# Drawn at the window's resolution, no finer than two to one.
	var px := minf(SpriteCache.screen_scale(), 2.0)
	_port.size = Vector2i((room * px).ceil())
	scene.scale = Vector2(k, k) * px
	# The street in front of the lanes is what falls out of the view.
	scene.position = (Vector2(-14.0 * k, room.y - World.CH * k) if up else Vector2(0, -4)) * px
	if scene.is_shown():
		scene.redraw()
	_shade.size = room + Vector2(0, 1)
	_shade.texture = _shadow(up)


## The dark the texts stand on: from the right, or rising from below.
static func _shadow(up: bool) -> GradientTexture2D:
	var g := Gradient.new()
	var ink := Color(0.012, 0.022, 0.012)
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.72, 1.0] if up else [0.0, 0.42, 0.62, 1.0])
	g.colors = PackedColorArray([Color(ink, 0.45), Color(ink, 0.10), Color(ink, 0.35), Color(ink, 1.0)] if up else [Color(ink, 0.10), Color(ink, 0.12), Color(ink, 0.5), Color(ink, 0.82)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 8 if up else 128
	t.height = 128 if up else 8
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(0, 1) if up else Vector2(1, 0)
	return t


## Lays out `head` (over the sky) and a new panel; returns the panel's
## box. What was there before goes.
func compose(head: Control, panel_w: float) -> VBoxContainer:
	CUI.clear(center)
	var up := upright()
	for q: Array in [["left", 6 if up else 26], ["right", 6 if up else 14], ["top", 14 if up else 8], ["bottom", 8]]:
		center.add_theme_constant_override("margin_" + str(q[0]), int(q[1]))
	var lay: BoxContainer = CUI.vbox(0) if up else CUI.hbox(18)
	center.add_child(lay)
	head.size_flags_horizontal = SIZE_EXPAND_FILL
	lay.add_child(head)
	if up:
		var air := Style.gap(maxf(24.0, size.y * 0.50 - 250.0))
		air.size_flags_vertical = SIZE_EXPAND_FILL
		lay.add_child(air)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", Style.panel_box(14 if up else 18))
	panel.custom_minimum_size = Vector2(0.0 if up else panel_w, 0)
	panel.size_flags_vertical = SIZE_SHRINK_CENTER
	panel.mouse_filter = MOUSE_FILTER_PASS
	lay.add_child(panel)
	var v := CUI.vbox(0)
	panel.add_child(v)
	return v


## Text over the scene: outlined in the dark.
static func over(l: Control) -> Control:
	l.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.01, 0.85))
	l.add_theme_constant_override("outline_size", 7)
	return l
