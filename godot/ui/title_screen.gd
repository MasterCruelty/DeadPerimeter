class_name TitleScreen
extends Control
## Title screen (`scr === 'menu'` in DeadPerimeter.jsx): the fort under
## attack behind it (TitleScene), the logo, and the orders panel:
## CONTINUE when a save exists, BEGIN / NEW OPERATION, the field manual,
## language, music, graphics and the donate link. Wide windows put the
## logo over the sky and the panel on the right; upright ones put the
## scene on top and the panel under the logo.

signal begin_requested
signal continue_requested

## Mode the title shows (DModes.MODES); BEGIN starts it.
static var mode: String = "campaign"
var show_bonus: bool = false
var show_medals: bool = false
var show_help: bool = false
var _confirm: Control
var _page: ScenePage
var _center: MarginContainer
var _pulse: Control
var _title: Logo
var _music: Button
var _graphics: Button
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_page = ScenePage.new()
	add_child(_page)
	_page.scene.fired.connect(_on_fired)
	_center = _page.center
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: build())
	Settings.changed.connect(_on_setting)
	get_viewport().size_changed.connect(_on_resize)
	resized.connect(_on_resize)
	_on_resize()


## The page is up and its scene in view (main.gd then prepares the next
## cinematic).
func ambience() -> Dictionary:
	return {night = 1.0, wind = 0.5, fire = 0.35}


## The men behind the menu are heard, under the music and the texts.
const FIRE_LEVEL := 0.35

func _on_fired(weapon: String, x: float) -> void:
	if not Cine.is_playing():
		Audio.play({t = "shot", w = weapon, x = Audio.listener_x + (x - World.CW / 2.0) / Audio.listener_zoom, level = FIRE_LEVEL})


func settled() -> bool:
	return _page.scene.settled()


func _on_resize() -> void:
	# Icons are textures at screen resolution: fetch them again.
	if is_inside_tree():
		build.call_deferred()


func _on_setting(key: String) -> void:
	if key == "music" and _music != null:
		_style_music()
	if key == "difficulty":
		build()
	if key == "graphics" and _graphics != null:
		_set_icon_text(_graphics, graphics_label(), Vector2i(13, 13))


const GLOW_STEP := 0.05
var _glow_at: int = -1
var _glow_wait: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	if Motion.reduced():
		return
	# With the scene behind, not between its pictures: each change here
	# draws the whole page again.
	_glow_wait += delta
	if _page.scene.drawn == _glow_at and _glow_wait < GLOW_STEP:
		return
	_glow_at = _page.scene.drawn
	_glow_wait = 0.0
	if _pulse != null:
		_pulse.modulate.a = (0.6 + 0.4 * (0.5 - 0.5 * cos(TAU * _t / 2.4)))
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
	var up := _page.upright()
	var low := size.y < 480.0
	# The logo with its line, over the sky.
	var head := CUI.vbox(0)
	_title = Logo.new()
	_title.fit(minf(size.x - 60.0, 330.0) if up else 296.0 if low else 344.0)
	_title.size_flags_horizontal = SIZE_SHRINK_CENTER if up else SIZE_SHRINK_BEGIN
	var line := ScenePage.over(Style.label(I18n.t("FORT OMEGA · 30 WAVES · ONE WALL"), 11, Color("#dcebcc"), true, 0.12, HORIZONTAL_ALIGNMENT_CENTER if up else HORIZONTAL_ALIGNMENT_LEFT))
	# The line runs above the logo: below it stands the watchtower.
	if not up and not low:
		head.add_child(Style.gap(4))
	head.add_child(line)
	head.add_child(Style.gap(2 if low else 5))
	head.add_child(_title)
	var v := _page.compose(head, 396)
	var panel := v.get_parent()

	_pulse = Style.label(I18n.t("● PRIORITY CHANNEL — CENTRAL COMMAND"), 10, CUI.BAD, true, 0.1)
	_pulse.set("autowrap_mode", TextServer.AUTOWRAP_WORD_SMART)
	v.add_child(_pulse)
	v.add_child(Style.gap(7))
	var rule := ColorRect.new()
	rule.color = Color("#35552a")
	rule.custom_minimum_size = Vector2(0, 1)
	v.add_child(rule)
	v.add_child(Style.gap(9))
	v.add_child(_intro())
	v.add_child(Style.gap(12))
	v.add_child(mode_select())
	v.add_child(Style.gap(8))
	v.add_child(_actions())
	if show_help:
		v.add_child(_manual())
	v.add_child(Style.gap(12))
	v.add_child(_bottom_row())
	v.add_child(Style.gap(8))
	v.add_child(_icon_label("🔊 click once to enable audio · auto-saves between waves", 9, Color(C.txt, 0.75), 0.0))
	if _confirm != null and is_instance_valid(_confirm):
		_confirm.queue_free()
		_confirm = null
	if up:
		for l: Node in panel.find_children("*", "Label", true, false):
			if not (l.get_parent() is HBoxContainer or l.get_parent().get_parent() is Button):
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
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", Style.regular())
	r.add_theme_font_size_override("normal_font_size", 13 if ScreenFit.small_page else 12)
	r.add_theme_color_override("default_color", Color("#d2e0c6"))
	r.add_theme_constant_override("line_separation", 4)
	r.text = "[center]%s [color=#a6e070]Fort Omega[/color] %s %s %s [color=#9ab8ff]%s[/color] %s[/center]" % [
		_esc(I18n.t("Hold")), _esc(I18n.t("across three depth lanes.")),
		_esc(I18n.t("Scavenge the dead city between waves, build, research —")),
		_esc(I18n.t("and get the")), _esc(I18n.t("vaccine")), _esc(I18n.t("out when the 30th night ends."))]
	return r


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


func _actions() -> Control:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	Game.use_slot(mode)
	var sv := Game.peek_save()
	if mode == "daily" and not sv.is_empty() and sv["date"] != RunModes.today():
		Game.clear_save()   # yesterday's challenge is over
		sv = {}
	if not sv.is_empty():
		var b := Button.new()
		b.name = "Continue"
		Style.btn(b, Color("#3a721b"), Color("#a8e070"))
		_bigger(b)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 3)
		inner.mouse_filter = MOUSE_FILTER_IGNORE
		inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		var last: int = {campaign = Balance.MAX_WAVES, daily = DModes.DAILY_WAVES}.get(mode, 0)
		inner.add_child(Style.label(I18n.t("↻ CONTINUE — WAVE {n}/{max}", {n = mini(int(sv["wave"]), last) if last > 0 else int(sv["wave"]), max = last if last > 0 else "∞"}), 15, Color.WHITE, true, 0.03))
		inner.add_child(Style.label(I18n.t("day {day} · {alive} soldiers · {kills} kills · saved {ago}",
			{day = sv["day"], alive = sv["alive"], kills = sv["kills"], ago = fmt_ago(sv["savedAt"])}), 10, Color("#e4f4d4")))
		if sv["difficulty"] != "normal" and DDifficulty.LEVELS.has(sv["difficulty"]):
			inner.add_child(Style.label(I18n.t("level|" + str(DDifficulty.LEVELS[sv["difficulty"]]["name"])), 10, Color("#ffe08a"), true, 0.06))
		b.add_child(inner)
		# The two lines size the button once their fonts are known.
		var fit := func() -> void:
			if not is_instance_valid(b):
				return
			var m := inner.get_combined_minimum_size()
			b.custom_minimum_size = Vector2(minf(maxf(300.0, m.x + 28.0), size.x - 48.0), m.y + 18.0)
		inner.minimum_size_changed.connect(fit)
		fit.call_deferred()
		b.pressed.connect(func() -> void: continue_requested.emit())
		_center_in(box, b)
	var begin := Button.new()
	begin.set_meta("snd", "confirm")
	begin.name = "Begin"
	begin.text = "⚔ " + (I18n.t("NEW OPERATION") if not sv.is_empty() else I18n.t("BEGIN OPERATION"))
	Style.btn(begin, Color("#1c2b15") if not sv.is_empty() else Color("#3a721b"), Color("#5a8a40") if not sv.is_empty() else Color("#a8e070"))
	_bigger(begin)
	begin.custom_minimum_size = Vector2(300, CUI.touch_h())
	begin.disabled = mode == "endless" and not Profile.endless_open()
	begin.pressed.connect(func() -> void:
		if sv.is_empty():
			begin_requested.emit()
		else:
			_ask_new_game())
	_center_in(box, begin)
	if mode == "daily":
		_center_in(box, _today())
	else:
		_center_in(box, difficulty_select())
		var note := Style.label(I18n.t(DDifficulty.LEVELS[Settings.difficulty]["desc"]), 10, Color(C.txt, 0.85))
		note.name = "DifficultyNote"
		note.custom_minimum_size = Vector2(minf(300.0, size.x - 48.0), 0)
		_center_in(box, note)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	if mode != "daily":
		row.add_child(_bonus_button())
	var medals := Button.new()
	medals.name = "Medals"
	_set_icon_text(medals, "🏆 %d/%d %s" % [Profile.medals().size(), DMedals.MEDALS.size(), "▴" if show_medals else "▾"], Vector2i(13, 13))
	medals.tooltip_text = I18n.t("Medals")
	Style.mbtn(medals)
	medals.custom_minimum_size = Vector2(0, CUI.touch_h())
	medals.pressed.connect(func() -> void:
		show_medals = not show_medals
		build())
	row.add_child(medals)
	var help := Button.new()
	help.name = "Manual"
	help.text = I18n.t("▴ HIDE FIELD MANUAL") if show_help else I18n.t("▾ FIELD MANUAL")
	Style.mbtn(help)
	help.custom_minimum_size = Vector2(0, CUI.touch_h())
	help.pressed.connect(func() -> void:
		show_help = not show_help
		build())
	row.add_child(help)
	box.add_child(row)
	if show_bonus and mode != "daily":
		_bonus_list(box)
	if show_medals:
		_medal_list(box)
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
	var again := Button.new()
	again.name = "Training"
	again.text = I18n.t("GIVE ME THE TRAINING AGAIN")
	Style.mbtn(again)
	again.custom_minimum_size = Vector2(0, CUI.touch_h())
	again.tooltip_text = I18n.t("The next campaign starts with the lessons")
	again.disabled = Drill.wanted("siege")
	again.pressed.connect(func() -> void:
		Drill.again()
		build())
	_center_in(m, again)
	m.add_child(Style.gap(10))
	var sections := [
		["SIEGE", [["Click lane", "move squad / selected soldier"], ["1 – 9", "select a soldier"],
			["← → / A D", "pan camera (or click the radar)"], ["H / T / B", "hold · focus fire · to the wall"], ["B / click", "with a breach open: a man goes to close it"], ["E", "a soldier's ability"], ["G", "smoke: hides the squad from gunmen"], ["F", "toggle 2× speed"], ["Esc", "pause"]]],
		["SORTIE", [["A D / ← →", "move"], ["Space / hold mouse", "fire — hold while backing off to strafe"],
			["W S / ↑ ↓", "move in depth (toward the buildings / the kerb)"], ["C", "jump (costs stamina)"],
			["E", "climb stairs or a ladder · enter / leave a room"], ["Shift", "dodge roll — brief invulnerability, costs stamina"],
			["G", "throw a grenade (loud: draws the dead)"], ["F", "melee attack"], ["R", "reload"],
			["Q", "swap gun / melee weapon"], ["X", "sneak past the sleeping dead"], ["V", "ability of the one leading"], ["Y / N", "accept / refuse a trade"], ["Esc", "pause"]]],
		["GAMEPAD", [["LS / A", "siege and menus: cursor and click"], ["D-pad", "menus: from button to button"], ["LB / RB", "siege: soldier before, after"], ["B / Y / LT", "siege: hold · focus fire · to the wall"],
			["X / RT", "siege: ability · smoke"], ["LS / RT", "sortie: move · fire"], ["A / B / X / Y", "sortie: jump · roll · melee · doors and stairs"], ["LB / RB / LT", "sortie: grenade · reload · ability"],
			["D-pad ↑ ↓", "sortie: swap weapon · sneak"], ["START", "pause"]]],
		["CINEMATICS", [["Space / Esc / click", "skip"]]],
	]
	var first := true
	for sec: Array in sections:
		if not first:
			m.add_child(Style.gap(11))
		first = false
		m.add_child(Style.label(I18n.t(sec[0]), 12, C.acc, true, 0.05))
		m.add_child(Style.gap(7))
		for row: Array in sec[1]:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			var k := Style.label(I18n.t(row[0]), 10, C.acc, false, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
			k.custom_minimum_size = Vector2(108 if size.x >= 600 else 96, 18)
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
	row.add_theme_constant_override("v_separation", 6)
	row.add_child(lang_select())
	_music = Button.new()
	_music.name = "Music"
	Style.mbtn(_music)
	_music.custom_minimum_size = Vector2(0, CUI.touch_h())
	_music.tooltip_text = I18n.t("Music on / off")
	_music.pressed.connect(func() -> void: Settings.set_music(not Settings.music))
	_style_music()
	row.add_child(_music)
	_graphics = Button.new()
	_graphics.name = "Graphics"
	Style.mbtn(_graphics)
	_graphics.custom_minimum_size = Vector2(0, CUI.touch_h())
	_graphics.tooltip_text = I18n.t(GRAPHICS_TIP)
	_graphics.pressed.connect(func() -> void: Settings.set_graphics(Settings.next_graphics()))
	_set_icon_text(_graphics, graphics_label(), Vector2i(13, 13))
	row.add_child(_graphics)
	var donate := Button.new()
	donate.name = "Donate"
	_set_icon_text(donate, I18n.t("🍺 Buy me a beer"), Vector2i(14, 14))
	Style.style_button(donate, Color("#2a2410"), Color("#7a6420"), Color("#e8c860"), 11, false, 12, 5, 0.04)
	donate.custom_minimum_size = Vector2(0, CUI.touch_h())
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


## Campaign, endless or the daily challenge: a pill each, and under them
## what it is and how far it went.
func mode_select() -> Control:
	var v := CUI.vbox(5)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	for id: String in DModes.MODES:
		var on := id == mode
		var b := Button.new()
		b.name = "Mode_" + id
		_set_icon_text(b, "%s %s" % [DModes.MODES[id]["icon"], I18n.t(DModes.MODES[id]["name"])], Vector2i(14, 14))
		b.custom_minimum_size = Vector2(0, CUI.touch_h())
		Style.style_button(b, Color("#3a3212") if on else Color("#11180c"), Color("#c8a040") if on else Color("#3a4a30"), Color("#ffe8a8") if on else Color("#a8b89c"), 11, on, 10, 5, 0.04)
		b.pressed.connect(func() -> void:
			mode = id
			build())
		row.add_child(b)
	v.add_child(row)
	var text := I18n.t(DModes.MODES[mode]["desc"])
	match mode:
		"campaign":
			if Profile.count("best") > 0:
				text += " " + I18n.t("Best so far: wave {n}.", {n = Profile.count("best")})
		"endless":
			if not Profile.endless_open():
				text = I18n.t("Opens when you clear wave {n} of the campaign.", {n = DModes.ENDLESS_FROM})
			elif Profile.count("endless") > 0:
				text += " " + I18n.t("Record: wave {n}.", {n = Profile.count("endless")})
	var l := Style.label(text, 10, Color(C.txt, 0.9))
	l.name = "ModeNote"
	l.set("autowrap_mode", TextServer.AUTOWRAP_WORD_SMART)
	l.custom_minimum_size = Vector2(minf(330.0, size.x - 48.0), 0)
	_center_in(v, l)
	return v


## Today's rules and today's best.
func _today() -> Control:
	var v := CUI.vbox(3)
	v.name = "Today"
	var d := RunModes.today()
	var w := minf(330.0, size.x - 48.0)
	v.custom_minimum_size = Vector2(w, 0)
	for id: String in RunModes.twists_of(d):
		var tw: Dictionary = DModes.TWISTS[id]
		var r := Rich.make(10, C.txt, false, true).add("%s %s" % [tw["icon"], I18n.t(tw["name"])], C.dng if tw["bad"] else Color("#88ee99"), true).add("  " + I18n.t(tw["desc"]))
		r.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(r)
	var best := Profile.daily_score(d)
	v.add_child(CUI.pad(CUI.txt(I18n.t("Rules of {date}", {date = RunModes.date_text(d)}) + (" · " + I18n.t("best score today: {n}", {n = best}) if best > 0 else ""), 10, CUI.GOLD, true), 0, 4, 0, 0))
	return v


## The bonus the next run starts with.
func _bonus_button() -> Button:
	var now := Profile.bonus()
	var b := Button.new()
	b.name = "Bonus"
	_set_icon_text(b, "🎖 %s %s" % [I18n.t(DModes.BONUSES[now]["name"]) if now != "" else I18n.t("STARTING BONUS"), "▴" if show_bonus else "▾"], Vector2i(13, 13))
	Style.mbtn(b)
	b.custom_minimum_size = Vector2(0, CUI.touch_h())
	b.pressed.connect(func() -> void:
		show_bonus = not show_bonus
		build())
	return b


## All of them; the closed ones say what opens them.
func _bonus_list(box: Container) -> void:
	var now := Profile.bonus()
	var list := CUI.vbox(3)
	list.custom_minimum_size = Vector2(minf(340.0, size.x - 48.0), 0)
	for id: String in DModes.BONUSES:
		var d: Dictionary = DModes.BONUSES[id]
		var open := Profile.has_bonus(id)
		var on := now == id
		var h := CUI.hbox(8)
		h.add_child(UiArt.icon(Icons.id_of(d["icon"]), 18))
		var t := CUI.vbox(0)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.add_child(CUI.txt(I18n.t(d["name"]), 10, Color("#d8f0c0") if open else C.txt, true))
		var need := ""
		for k: String in d["need"]:
			need = "🔒 " + I18n.t(DModes.NEEDS[k], {n = d["need"][k]}) + (" (%d)" % Profile.count(k) if int(d["need"][k]) > 1 else "")
		var room := roundi(minf(340.0, size.x - 48.0) - 60.0)
		t.add_child(CUI.para(I18n.t(d["desc"]) if open else need, 9, C.txt, room))
		h.add_child(t)
		var rb := RichButton.new(h, HORIZONTAL_ALIGNMENT_LEFT)
		rb.name = "Bonus_" + id
		CUI.style_button(rb, Color("#2e4a1e") if on else Color("#11180c"), Color("#a8e070") if on else Color("#3a4a30"), CUI.WHITE_TXT, 10, on, 8, 4)
		rb.size_flags_horizontal = SIZE_EXPAND_FILL
		rb.disabled = not open
		if not open:
			rb.modulate.a = 0.6
		rb.pressed.connect(func() -> void:
			Profile.choose_bonus("" if on else id)
			build())
		list.add_child(rb)
	_center_in(box, list)


## The challenges, the ones done lit.
func _medal_list(box: Container) -> void:
	var w := minf(340.0, size.x - 48.0)
	var list := CUI.vbox(3)
	list.name = "MedalList"
	list.custom_minimum_size = Vector2(w, 0)
	for id: String in DMedals.MEDALS:
		var d: Dictionary = DMedals.MEDALS[id]
		var on := Medals.have(id)
		var h := CUI.hbox(8)
		h.add_child(UiArt.icon(Icons.id_of(d["icon"]), 18))
		var t := CUI.vbox(0)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.add_child(CUI.txt(I18n.t(d["name"]), 10, CUI.GOLD if on else C.txt, true))
		t.add_child(CUI.para(I18n.t(d["desc"]), 9, C.txt, roundi(w - 60.0)))
		h.add_child(t)
		var p := CUI.note(CUI.GOLD if on else Color("#3a4a30"), h, Color("#2a220a") if on else Color("#11180c"))
		p.modulate.a = 1.0 if on else 0.72
		list.add_child(p)
	_center_in(box, list)


## Difficulty of the next new run: a pill per level, the chosen one lit.
func difficulty_select() -> Control:
	var frame := PanelContainer.new()
	var fs := Style.box(Color.TRANSPARENT, Color("#3a4a30"), 1, 0, 0, 3)
	fs.draw_center = false
	frame.add_theme_stylebox_override("panel", fs)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 1)
	frame.add_child(h)
	for id: String in DDifficulty.LEVELS:
		var on := id == Settings.difficulty
		var b := Button.new()
		b.name = "Level_" + id
		b.text = I18n.t("level|" + str(DDifficulty.LEVELS[id]["name"]))
		b.tooltip_text = I18n.t(DDifficulty.LEVELS[id]["desc"])
		b.custom_minimum_size = Vector2(0, CUI.touch_h())
		Style.style_button(b, Color("#2e4a1e") if on else Color("#11180c"), Color.TRANSPARENT, Color("#d8f0c0") if on else Color("#a8b89c"), 11, on, 12, 5, 0.04)
		b.pressed.connect(func() -> void: Settings.set_difficulty(id))
		h.add_child(b)
	return frame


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
		b.custom_minimum_size = Vector2(0, CUI.touch_h())
		Style.style_button(b, Color("#2e4a1e") if on else Color("#11180c"), Color.TRANSPARENT,
			Color("#d8f0c0") if on else Color("#a8b89c"), 11, on, 8 if compact else 12, 4 if compact else 5, 0.04)
		if on:
			b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		b.pressed.connect(func() -> void: I18n.set_lang(id))
		h.add_child(b)
		if i < I18n.langs.size() - 1:
			var sep := ColorRect.new()
			sep.color = Color.TRANSPARENT
			sep.custom_minimum_size = Vector2(1, 0)
			h.add_child(sep)
	return frame


## Sets a button's text, drawing a leading emoji as an icon.
static func _set_icon_text(b: Button, text: String, icon_size: Vector2i) -> void:
	var parts := Icons.split(text)
	b.text = parts[1]
	b.icon = Icons.texture(parts[0], icon_size) if parts[0] != "" else null


func _icon_label(text: String, font_size: int, color: Color, spacing: float) -> Control:
	var r := Rich.make(font_size, color, false, true, spacing).add(I18n.t(text))
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	return r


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
