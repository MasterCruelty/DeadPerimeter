class_name StageScreen
extends Control
## Where BEGIN / CONTINUE lead until the siege is ported: the operation
## exists and is saved, the squad stands at the wall.

signal back_requested

var _bg: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/crt.gdshader")
	_bg.material = mat
	add_child(_bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cc.name = "Center"
	add_child(cc)
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: build())
	resized.connect(_on_resize)
	_on_resize()


func _on_resize() -> void:
	var mat := _bg.material as ShaderMaterial
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("px", maxf(1.0, roundf(SpriteCache.screen_scale())))


func build() -> void:
	var cc := get_node("Center") as CenterContainer
	for c in cc.get_children():
		cc.remove_child(c)
		c.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.panel_box())
	p.custom_minimum_size = Vector2(520 + 68, 0)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var st := Game.state
	v.add_child(Style.label(I18n.t("COMMAND CENTER"), 24, C.acc, true, 0.1))
	v.add_child(Style.gap(4))
	v.add_child(Style.label(I18n.t("DAY {day} — Wave {n}/{max} incoming", {day = st.get("day", 1), n = st.get("wave", 1), max = Balance.MAX_WAVES}), 10, Color(C.txt, 0.6)))
	v.add_child(Style.hr())
	var squad := SquadView.new()
	squad.name = "Squad"
	squad.soldiers = (st.get("soldiers", []) as Array).filter(func(s: Dictionary) -> bool: return not s.get("onRoof", false))
	v.add_child(squad)
	v.add_child(Style.gap(14))
	v.add_child(Style.label(I18n.t("THE SIEGE IS BEING REBUILT"), 13, C.wrn, true, 0.05))
	v.add_child(Style.gap(8))
	var msg := Style.label(I18n.t("This build reaches the wall in the next update. Your operation is saved: CONTINUE picks it up from here."), 11, C.txt)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(520, 0)
	v.add_child(msg)
	v.add_child(Style.gap(16))
	var back := Button.new()
	back.name = "Back"
	back.text = I18n.t("◂ TITLE SCREEN")
	Style.mbtn(back)
	back.size_flags_horizontal = SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: back_requested.emit())
	v.add_child(back)
