class_name TitleScreen
extends Control
## Title screen (port of `scr === 'menu'` in DeadPerimeter.jsx): CRT
## backdrop, title, CONTINUE when a save exists, BEGIN / NEW OPERATION,
## the field manual, language, music and the donate link.

signal begin_requested
signal continue_requested

var show_help: bool = false
var _confirm: Control
var _scroll: ScrollContainer
var _center: CenterContainer
var _pulse: Control
var _title: GlowText
var _music: Button
var _graphics: Button
var _bg: ColorRect
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/crt.gdshader")
	_bg.material = mat
	add_child(_bg)
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var bar := _scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", Style.box(Color(0, 0, 0, 0.4), Color.TRANSPARENT, 0, 3, 0))
	bar.add_theme_stylebox_override("grabber", Style.box(C.uib, Color.TRANSPARENT, 0, 3, 0, 2))
	bar.add_theme_stylebox_override("grabber_highlight", Style.box(Color("#2e5a1e"), Color.TRANSPARENT, 0, 3, 0, 2))
	bar.add_theme_stylebox_override("grabber_pressed", Style.box(C.acc, Color.TRANSPARENT, 0, 3, 0, 2))
	add_child(_scroll)
	_center = CenterContainer.new()
	_center.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_center)
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: build())
	Settings.changed.connect(_on_setting)
	get_viewport().size_changed.connect(_on_resize)
	resized.connect(_on_resize)
	_on_resize()


func _on_resize() -> void:
	_center.custom_minimum_size = Vector2(0, size.y)
	var mat := _bg.material as ShaderMaterial
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("px", maxf(1.0, roundf(SpriteCache.screen_scale())))
	# Icons are textures at screen resolution: fetch them again.
	if is_inside_tree():
		build.call_deferred()


func _on_setting(key: String) -> void:
	if key == "music" and _music != null:
		_style_music()
	if key == "graphics" and _graphics != null:
		_set_icon_text(_graphics, graphics_label(), Vector2i(13, 13))


func _process(delta: float) -> void:
	_t += delta
	if _pulse != null:
		_pulse.modulate.a = 0.8 * (0.55 + 0.45 * (0.5 - 0.5 * cos(TAU * _t / 2.4)))
	if _title != null:
		_title.modulate.a = flicker(fmod(_t, 6.0) / 6.0)


## CSS dpFlicker keyframes: 0,92,100% 1 · 93% .55 · 95% .9 · 97% .4.
static func flicker(p: float) -> float:
	var keys := [[0.0, 1.0], [0.92, 1.0], [0.93, 0.55], [0.95, 0.9], [0.97, 0.4], [1.0, 1.0]]
	for i in range(1, keys.size()):
		var k0: Array = keys[i - 1]
		var k1: Array = keys[i]
		if p <= float(k1[0]):
			return lerpf(k0[1], k1[1], (p - float(k0[0])) / (float(k1[0]) - float(k0[0])))
	return 1.0


## Rebuilds every control (language change, window scale change).
func build() -> void:
	for c in _center.get_children():
		_center.remove_child(c)
		c.queue_free()
	var panel := PanelContainer.new()
	# On a phone (size.x in CSS pixels) lines wrap and the padding shrinks.
	var small := size.x < 600
	panel.add_theme_stylebox_override("panel", Style.panel_box(14 if small else 34))
	panel.custom_minimum_size = Vector2(minf(520 + 68, size.x - 12), 0)
	panel.mouse_filter = MOUSE_FILTER_PASS
	_center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	panel.add_child(v)

	_pulse = Style.label(I18n.t("● PRIORITY CHANNEL — CENTRAL COMMAND"), 10, C.dng, false, 0.35)
	v.add_child(_pulse)
	v.add_child(Style.gap(10))
	var z := TextureRect.new()
	z.texture = Icons.texture("zombie", Vector2i(64, 64))
	z.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	z.custom_minimum_size = Vector2(0, 64)
	z.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(z)
	v.add_child(Style.gap(2))
	_title = GlowText.new()
	_title.text = "DEAD PERIMETER"
	var fs := clampi(int((size.x - 60) / 10.5), 20, 34)
	_title.font_size = fs
	_title.font = Style.font(true, 0.16, fs)
	_title.color = C.acc
	_title.glow = Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.45)
	v.add_child(_title)
	v.add_child(Style.gap(6))
	v.add_child(Style.label(I18n.t("FORT OMEGA · 30 WAVES · ONE WALL"), 10, Color(C.txt, 0.55), false, 0.3))
	v.add_child(Style.gap(2))
	v.add_child(Style.hr())
	v.add_child(_intro())
	v.add_child(Style.gap(16))
	v.add_child(_actions())
	if show_help:
		v.add_child(_manual())
	v.add_child(Style.gap(14))
	v.add_child(_bottom_row())
	v.add_child(Style.gap(10))
	v.add_child(_icon_label("🔊 click once to enable audio · auto-saves between waves", 9, Color("#4a5a40"), 0.05))
	if _confirm != null and is_instance_valid(_confirm):
		_confirm.queue_free()
		_confirm = null
	if small:
		for l: Node in panel.find_children("*", "Label", true, false):
			if not (l.get_parent() is HBoxContainer):
				(l as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A finger that starts on a button can still scroll the page.
	for b: Node in panel.find_children("*", "Control", true, false):
		if (b as Control).mouse_filter == MOUSE_FILTER_STOP:
			(b as Control).mouse_filter = MOUSE_FILTER_PASS


func _intro() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if size.x < 600 else TextServer.AUTOWRAP_OFF
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", Style.regular())
	r.add_theme_font_size_override("normal_font_size", 12)
	r.add_theme_color_override("default_color", C.txt)
	r.add_theme_constant_override("line_separation", 8)
	var acc := C.acc.to_html(false)
	r.text = "[center]%s [color=#%s]Fort Omega[/color] %s\n%s\n%s [color=#88aaff]%s[/color] %s[/center]" % [
		_esc(I18n.t("Hold")), acc, _esc(I18n.t("across three depth lanes.")),
		_esc(I18n.t("Scavenge the dead city between waves, build, research —")),
		_esc(I18n.t("and get the")), _esc(I18n.t("vaccine")), _esc(I18n.t("out when the 30th night ends."))]
	return r


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


func _actions() -> Control:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	var sv := Game.peek_save()
	if not sv.is_empty():
		var b := Button.new()
		b.name = "Continue"
		Style.btn(b, Color("#1a3a18"), C.acc)
		_bigger(b)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 3)
		inner.mouse_filter = MOUSE_FILTER_IGNORE
		inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_child(Style.label(I18n.t("↻ CONTINUE — WAVE {n}/{max}", {n = mini(int(sv["wave"]), Balance.MAX_WAVES), max = Balance.MAX_WAVES}), 13, Color("#e8f0e0"), true, 0.05))
		inner.add_child(Style.label(I18n.t("day {day} · {alive} soldiers · {kills} kills · saved {ago}",
			{day = sv["day"], alive = sv["alive"], kills = sv["kills"], ago = fmt_ago(sv["savedAt"])}), 9, Color("#e8f0e0", 0.7)))
		b.add_child(inner)
		# The two lines size the button once their fonts are known.
		var fit := func() -> void:
			if not is_instance_valid(b):
				return
			var m := inner.get_combined_minimum_size()
			b.custom_minimum_size = Vector2(maxf(280.0, m.x + 48.0), m.y + 20.0)
		inner.minimum_size_changed.connect(fit)
		fit.call_deferred()
		b.pressed.connect(func() -> void: continue_requested.emit())
		_center_in(box, b)
	var begin := Button.new()
	begin.name = "Begin"
	begin.text = "⚔ " + (I18n.t("NEW OPERATION") if not sv.is_empty() else I18n.t("BEGIN OPERATION"))
	Style.btn(begin, Color("#1c2414") if not sv.is_empty() else Color("#243e12"))
	_bigger(begin)
	begin.custom_minimum_size = Vector2(280, 0)
	begin.pressed.connect(func() -> void:
		if sv.is_empty():
			begin_requested.emit()
		else:
			_ask_new_game())
	_center_in(box, begin)
	var help := Button.new()
	help.name = "Manual"
	help.text = I18n.t("▴ HIDE FIELD MANUAL") if show_help else I18n.t("▾ FIELD MANUAL (controls)")
	Style.mbtn(help)
	help.pressed.connect(func() -> void:
		show_help = not show_help
		build())
	box.add_child(Style.gap(4))
	_center_in(box, help)
	return box


func _bigger(b: Button) -> void:
	Style.style_button(b, (b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, (b.get_theme_stylebox("normal") as StyleBoxFlat).border_color,
		Color("#e8f0e0"), 13, true, 24, 10, 0.05)


static func _center_in(box: Container, c: Control) -> void:
	c.size_flags_horizontal = SIZE_SHRINK_CENTER
	box.add_child(c)


func _manual() -> Control:
	var m := VBoxContainer.new()
	m.add_theme_constant_override("separation", 0)
	m.add_child(Style.gap(12))
	var line := ColorRect.new()
	line.color = C.uib
	line.custom_minimum_size = Vector2(0, 1)
	m.add_child(line)
	m.add_child(Style.gap(10))
	var sections := [
		["SIEGE", [["Click lane", "move squad / selected soldier"], ["1 – 9", "select a soldier"],
			["← → / A D", "pan camera (or click the radar)"], ["F", "toggle 2× speed"], ["Esc", "pause"]]],
		["SORTIE", [["A D / ← →", "move"], ["Space / hold mouse", "fire — hold while backing off to strafe"],
			["W S / ↑ ↓", "move in depth (toward the buildings / the kerb)"], ["C", "jump (costs stamina)"],
			["E", "climb stairs or a ladder · enter / leave a room"], ["Shift", "dodge roll — brief invulnerability, costs stamina"],
			["G", "throw a grenade (loud: draws the dead)"], ["F", "melee attack"], ["R", "reload"],
			["Q", "swap gun / melee weapon"], ["Y / N", "accept / refuse a trade"], ["Esc", "pause"]]],
		["CINEMATICS", [["Space / Esc / click", "skip"]]],
	]
	var first := true
	for sec: Array in sections:
		if not first:
			m.add_child(Style.gap(16))
		first = false
		m.add_child(Style.label(I18n.t(sec[0]), 12, C.acc, true, 0.05))
		m.add_child(Style.gap(7))
		for row: Array in sec[1]:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			var k := Style.label(I18n.t(row[0]), 10, C.acc, false, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
			k.custom_minimum_size = Vector2(120 if size.x >= 600 else 96, 19)
			k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var d := Style.label(I18n.t(row[1]), 10, Color(C.txt, 0.85), false, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
			d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.size_flags_horizontal = SIZE_EXPAND_FILL
			h.add_child(k)
			h.add_child(d)
			m.add_child(h)
	return m


func _bottom_row() -> Control:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	row.add_child(lang_select())
	_music = Button.new()
	_music.name = "Music"
	Style.mbtn(_music)
	_music.tooltip_text = I18n.t("Music on / off")
	_music.pressed.connect(func() -> void: Settings.set_music(not Settings.music))
	_style_music()
	row.add_child(_music)
	_graphics = Button.new()
	_graphics.name = "Graphics"
	Style.mbtn(_graphics)
	_graphics.tooltip_text = I18n.t(GRAPHICS_TIP)
	_graphics.pressed.connect(func() -> void: Settings.set_graphics(Settings.next_graphics()))
	_set_icon_text(_graphics, graphics_label(), Vector2i(13, 13))
	row.add_child(_graphics)
	var donate := Button.new()
	donate.name = "Donate"
	_set_icon_text(donate, I18n.t("🍺 Buy me a beer"), Vector2i(14, 14))
	Style.style_button(donate, Color("#2a2410"), Color("#7a6420"), Color("#e8c860"), 11, false, 12, 5, 0.04)
	donate.tooltip_text = "paypal.me/mastercruelty"
	donate.pressed.connect(func() -> void: Links.open(Links.DONATE_URL))
	row.add_child(donate)
	return row


const GRAPHICS_TIP := "Graphics level: auto lowers it when frames get slow"


## "GRAPHICS: AUTO": the level the light, shadows and effects run at.
static func graphics_label() -> String:
	return I18n.t("🌆 GRAPHICS: {level}", {level = I18n.t("gfx|" + Settings.graphics.to_upper())})


func _style_music() -> void:
	_set_icon_text(_music, I18n.t("🎵 MUSIC") if Settings.music else I18n.t("🎵 MUSIC OFF"), Vector2i(13, 13))
	_music.modulate.a = 1.0 if Settings.music else 0.6


## Language selector: a pill per language, the current one lit.
static func lang_select(compact: bool = false) -> Control:
	var frame := PanelContainer.new()
	var fs := Style.box(Color.TRANSPARENT, Color("#3a4a30"), 1, 0, 0, 3)
	fs.draw_center = false
	frame.add_theme_stylebox_override("panel", fs)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	frame.add_child(h)
	for i in I18n.langs.size():
		var l := I18n.langs[i]
		var id: String = l["id"]
		var on := id == I18n.lang
		var b := Button.new()
		b.name = "Lang_" + id
		b.text = id.to_upper() if compact else str(l["label"])
		b.icon = Icons.texture("flag_" + id, Vector2i(16, 11))
		b.tooltip_text = str(l["label"])
		Style.style_button(b, Color("#2e4a1e") if on else Color("#11180c"), Color.TRANSPARENT,
			Color("#d8f0c0") if on else Color("#7a8a70"), 11, on, 8 if compact else 12, 4 if compact else 5, 0.04)
		if on:
			b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		b.pressed.connect(func() -> void: I18n.set_lang(id))
		h.add_child(b)
		if i < I18n.langs.size() - 1:
			var sep := ColorRect.new()
			sep.color = Color("#3a4a30")
			sep.custom_minimum_size = Vector2(1, 0)
			h.add_child(sep)
	return frame


## Sets a button's text, drawing a leading emoji as an icon.
static func _set_icon_text(b: Button, text: String, icon_size: Vector2i) -> void:
	var parts := Icons.split(text)
	b.text = parts[1]
	b.icon = Icons.texture(parts[0], icon_size) if parts[0] != "" else null


func _icon_label(text: String, font_size: int, color: Color, spacing: float) -> Control:
	var parts := Icons.split(I18n.t(text))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	if parts[0] != "":
		var icon := TextureRect.new()
		icon.texture = Icons.texture(parts[0], Vector2i(font_size + 2, font_size + 2))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.modulate = Color(1, 1, 1, 0.45)
		h.add_child(icon)
	var l := Style.label(parts[1], font_size, color, false, spacing)
	h.add_child(l)
	if size.x < 600:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = SIZE_EXPAND_FILL
	return h


## The browser's confirm(): new operation over a saved one.
func _ask_new_game() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.name = "Confirm"
	add_child(dim)
	_confirm = dim
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.add_child(cc)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.panel_box(14 if size.x < 600 else 34))
	p.custom_minimum_size = Vector2(minf(380, size.x - 12), 0)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var msg := Style.label(I18n.t("Start a new operation? Your saved run will be overwritten."), 12, C.txt)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(minf(300, size.x - 90), 0)
	v.add_child(msg)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	var yes := Button.new()
	yes.name = "Yes"
	yes.text = "⚔ " + I18n.t("NEW OPERATION")
	Style.btn(yes, Color("#3a1818"), C.dng)
	yes.pressed.connect(func() -> void:
		dim.queue_free()
		begin_requested.emit())
	var no := Button.new()
	no.name = "No"
	no.text = I18n.t("CANCEL")
	Style.mbtn(no)
	no.pressed.connect(func() -> void: dim.queue_free())
	h.add_child(yes)
	h.add_child(no)
	v.add_child(h)
	no.grab_focus.call_deferred()


## "just now" / "5 min ago" / "3h ago" / "2d ago" (fmtAgo).
static func fmt_ago(ts_ms: int, now_ms: int = -1) -> String:
	if ts_ms <= 0:
		return ""
	if now_ms < 0:
		now_ms = int(Time.get_unix_time_from_system() * 1000.0)
	var m := int(floor((now_ms - ts_ms) / 60000.0))
	if m < 1:
		return I18n.t("just now")
	if m < 60:
		return I18n.t("{m} min ago", {m = m})
	var h := floori(m / 60.0)
	if h < 24:
		return I18n.t("{h}h ago", {h = h})
	return I18n.t("{d}d ago", {d = floori(h / 24.0)})
