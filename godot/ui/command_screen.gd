class_name CommandScreen
extends Control
## The command center between waves (port of `scr === 'management'` in
## DeadPerimeter.jsx with RadioLog, CompactPanel, ReportCard and Face):
## header, intel, banners, resources, the squad with skills and perks,
## the fort's survivors and their jobs, the Compact, the radio log, the
## armory, the workshop, the reserve and evac, defences, the wall, and
## EXPEDITION / DEPLOY. Actions are the Command handlers on Game.state;
## each change saves and rebuilds the page (keeping the scroll).

signal deploy_requested
signal build_requested(kind: String)
signal title_requested
signal expedition_requested

var gs: Dictionary
var upg_open_id: Variant = null
var skill_open_id: Variant = null
var role_open_id: Variant = null
var job_note: Dictionary = {}
var arm_pick: Dictionary = {}
var radio_open: bool = false
## The lessons of a first run: which one is up, -1 for none (main.gd).
var lesson: int = -1

var _scroll: ScrollContainer
## Where the section being built puts its parts.
var _box: VBoxContainer
var _page: VBoxContainer
var _top: PanelContainer
var _foot: PanelContainer
var _keep_scroll: int = -1
var _pending_build: bool = false
## Sections of the page: id -> {slot, sig, gates}. A section is rebuilt
## only when what it shows has changed (its signature); what the stash
## can pay for is a gate, checked again on every change without a rebuild.
var _slots: Dictionary = {}
var _gates: Array = []
var _counters: Dictionary = {}
var _jump_y: float = -1.0
## How long the last page build took (ms; the web perf check reads it),
## and how many sections it rebuilt.
var build_ms: float = 0.0
var rebuilt: int = 0


func _init(state: Dictionary = {}) -> void:
	gs = state


func _ready() -> void:
	name = "Command"
	if gs.is_empty():
		gs = Game.state
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := CUI.page(self, 846)
	_scroll = p[0]
	_page = p[1]
	var st := CUI.strips(self, _scroll)
	_top = st[0]
	_foot = st[1]
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: rebuild())
	Settings.changed.connect(func(_k: String) -> void: rebuild())
	get_viewport().size_changed.connect(rebuild)
	Prewarm.queue_siege(gs)


func ambience() -> Dictionary:
	return {room = 1.0}


func music() -> Array:
	return ["command", 0.0, {}]


func _process(_d: float) -> void:
	# On a small screen the page and the siege draw at different scales.
	if not ScreenFit.small_page:
		Prewarm.run(6.0)
	if _keep_scroll >= 0:
		_scroll.scroll_vertical = _keep_scroll
		_keep_scroll = -1
	if _jump_y >= 0.0:
		var y := lerpf(_scroll.scroll_vertical, _jump_y, 1.0 if Motion.reduced() else 1.0 - exp(-minf(_d, 0.05) * 16.0))
		_scroll.scroll_vertical = roundi(y)
		if absf(y - _jump_y) < 2.0:
			_scroll.scroll_vertical = roundi(_jump_y)
			_jump_y = -1.0


## Any wheel, drag or key takes the page back from a jump.
func _input(e: InputEvent) -> void:
	if _jump_y >= 0.0 and (e is InputEventMouseButton or e is InputEventScreenDrag or e is InputEventKey):
		_jump_y = -1.0


## Scrolls the page to a section (the tabs of the top strip).
func jump(id: String) -> void:
	var slot: Control = (_slots.get(id, {}) as Dictionary).get("slot")
	if slot != null:
		var bar := _scroll.get_v_scroll_bar()
		_jump_y = clampf(slot.get_global_rect().position.y - _scroll.get_global_rect().position.y + _scroll.scroll_vertical, 0.0, maxf(0.0, bar.max_value - bar.page))


## Rebuild on the next frame, keeping the scroll position.
func rebuild() -> void:
	if _pending_build:
		return
	_pending_build = true
	(func() -> void:
		_pending_build = false
		if is_inside_tree():
			var y := _scroll.scroll_vertical
			build()
			_keep_scroll = y).call_deferred()


## After an action: save (as each React handler did) and redraw.
func changed(ok: bool = true) -> void:
	if ok:
		Game.save_game()
	rebuild()


# ── Page ───────────────────────────────────────────────────────────

func build() -> void:
	var t0 := Time.get_ticks_usec()
	_build()
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _build() -> void:
	rebuilt = 0
	var B := DDifficulty.BALANCE
	Siege.ensure_next_wave_mod(gs)
	var q := Quests.ensure_quests(gs)
	if int(gs["wave"]) >= 2:
		Quests.refresh_offers(gs)
	var city := DCity.ensure_city(gs)
	var compact := Faction.ensure_compact(gs)
	var arm := Ent.ensure_armory(gs)
	var res: Dictionary = gs["resources"]
	var wb: Variant = gs.get("workbench")
	var lab: Variant = gs.get("researchLab")
	var day := [gs["wave"], gs["day"], Quests.sorties_left_today(gs), DQuests.sorties_per_day(gs)]
	var turrets: Array = gs.get("turrets", [])
	_slot("drill", [lesson], _lesson)
	_slot("situation", [day, gs.get("nextWaveMod"), gs.get("lastSupplyDrop"), gs.get("lastConvoy"), gs.get("lastFoodReport"), gs.get("lastWaveReport"), compact["status"], Settings.sound, Settings.music, Settings.graphics], _situation)
	_slot("event", [gs.get("run"), gs.get("bondNews"), gs.get("dayEvent"), gs.get("dayNews"), DayEvents.has_room(gs)], _event)
	_slot("squad", [gs["soldiers"], (gs.get("reserve", []) as Array).size(), wb, upg_open_id, skill_open_id, role_open_id, gs.get("bonds"), DQuests.heal_cost(gs), Command.alive_count(gs)], _squad)
	_slot("fort", [gs["baseHp"], gs["baseMaxHp"], gs.get("barricades"), gs.get("traps"), turrets.size(), wb, lab, DQuests.turret_materials(gs), gs.get("fort"), int(gs["resources"].get("smoke", 0))], _fort)
	_slot("prep", [Prep.open(gs), gs.get("prep")], _prep)
	_slot("survivors", [int(gs["wave"]) >= 2, q, job_note], _survivors)
	_slot("compact", [compact, city["locs"]["compound"]["discovered"], day, res], _compact)
	_slot("radio", [Radio.radio_log().size(), Radio.radio_log().slice(0, 1), radio_open], func() -> void:
		_box.add_child(CUI.radio_log(radio_open, func() -> void:
			radio_open = not radio_open
			rebuild())))
	_slot("armory", [arm, arm_pick, (gs["soldiers"] as Array).map(func(s: Dictionary) -> Array: return [s["name"], s["state"], s["weapon"], s.get("onRoof", false)])], _armory)
	_slot("workshop", [wb, lab, gs.get("research"), day, int(gs["resources"].get("smoke", 0))], func() -> void:
		if _built("workbench") or _built("researchLab"):
			_workshop())
	_slot("reserve", [gs.get("reserve"), Command.alive_count(gs), Command.evac_cooldown_left(gs)], _reserve)
	for id: String in _slots:
		for g: Array in _slots[id]["gates"]:
			_open_gate(g)
	_build_top()
	_build_foot()


func _built(what: String) -> bool:
	return gs.get(what) is Dictionary and (gs[what] as Dictionary).get("built", false)


## Builds one section, or leaves it as it is when nothing it shows has
## changed. The focused button of a rebuilt section keeps the focus.
func _slot(id: String, shows: Array, make: Callable) -> void:
	var sig := hash([shows, I18n.lang, size.x, SpriteCache.screen_scale(), ScreenFit.small_page])
	var s: Dictionary = _slots.get(id, {})
	if s.is_empty():
		var v := CUI.vbox(0)
		v.name = "S_" + id
		_page.add_child(v)
		s = {slot = v, sig = sig + 1, gates = []}
		_slots[id] = s
	if int(s["sig"]) == sig:
		return
	s["sig"] = sig
	rebuilt += 1
	var slot: VBoxContainer = s["slot"]
	var held := ""
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f != null and slot.is_ancestor_of(f):
		held = str(f.name)
	for c in slot.get_children():
		slot.remove_child(c)
		c.queue_free()
	_box = slot
	_gates = []
	make.call()
	s["gates"] = _gates
	slot.visible = slot.get_child_count() > 0
	CUI.reflow(slot, size.x)
	if held != "":
		var n := slot.find_child(held, true, false) as Control
		if n != null and n.focus_mode != Control.FOCUS_NONE:
			n.grab_focus.call_deferred()


## Keeps `b` enabled while `can` says so. `tip`: null, a text, or a
## Callable giving the text.
func _gate(b: RichButton, can: Callable, tip: Variant = null) -> void:
	_gates.append([b, can, tip])


func _open_gate(g: Array) -> void:
	var tip: Variant = g[2]
	CUI.able(g[0], (g[1] as Callable).call(), str((tip as Callable).call()) if tip is Callable else str(tip) if tip != null else "")


func _cols(wide: int, mid: int = 2) -> int:
	return wide if size.x >= 740 else mid if size.x >= 480 else 1


const STASH := [["food", "can", "FOOD"], ["ammo", "gun", "AMMO"], ["sniperAmmo", "target", "SNIPER"], ["turretAmmo", "belt", "MG"], ["medicine", "pills", "MED"], ["materials", "wrench", "MAT"]]


## The strip on top: where we are, what is in the stash, the wave.
## Rebuilt with the language or the size; the numbers run by themselves.
func _build_top() -> void:
	var B := DDifficulty.BALANCE
	var r: Dictionary = gs["resources"]
	var tabs := _tabs()
	var sig := hash([I18n.lang, size, SpriteCache.screen_scale(), gs["wave"], gs["day"], tabs, DDifficulty.fort_level(gs, "stores")])
	if int(_top.get_meta("sig", 0)) != sig:
		_top.set_meta("sig", sig)
		_counters.clear()
		CUI.clear(_top)
		var narrow := size.x < 600
		var all := CUI.vbox(4)
		_top.add_child(all)
		var row := CUI.hbox(10)
		all.add_child(row)
		var who := CUI.vbox(0)
		who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		who.add_child(CUI.txt(I18n.t("COMMAND CENTER"), 15 if not narrow else 16, C.acc, true, false, 0.06))
		var sub := CUI.txt(I18n.t("DAY {day} — Wave {n}/{max} incoming", {day = gs["day"], n = gs["wave"], max = RunModes.last_text(gs)}), 9, Color(C.txt, 0.8), false, narrow)
		who.add_child(sub)
		if narrow:
			who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(who)
		var stash := CUI.hbox(4)
		stash.name = "Stash"
		stash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stash.tooltip_text = CUI.bare(I18n.t("📦 RESOURCES"))
		for it: Array in STASH:
			stash.add_child(_stash_cell(it, narrow))
		if not narrow:
			row.add_child(stash)
		row.add_child(WaveDial.new(int(gs["wave"]), RunModes.dial(gs), I18n.t("WAVE {n}/{max}", {n = gs["wave"], max = RunModes.last_text(gs)})))
		if narrow:
			all.add_child(stash)
		if size.y >= 480:
			var line := CUI.hbox(3)
			for t: Array in tabs:
				line.add_child(_tab(t, narrow))
			all.add_child(line)
	for it: Array in STASH:
		var c: Motion.Counter = _counters.get(it[0])
		if c != null:
			c.set_value(float(r.get(it[0], 0)), _stash_col(it[0]))


func _stash_col(id: String) -> Color:
	var v := float(gs["resources"].get(id, 0))
	if v >= DStores.cap(gs, id):
		return Color("#ffb060")
	if id == "ammo":
		return CUI.BAD if v < 20 else Color("#f0c040") if v < 50 else Color("#a6e070")
	return Color("#a6e070") if v > 0 else CUI.BAD


func _stash_cell(it: Array, narrow: bool) -> Control:
	var cap := DStores.cap(gs, it[0])
	var p := Plate.make("card", Color("#111b0d"), Plate.LINE, Color.TRANSPARENT, 5 if narrow else 7, 3)
	p.name = "Res_" + str(it[2])
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.tooltip_text = I18n.t("{res}: room for {n}. The store room makes more.", {res = I18n.t(it[2]), n = cap})
	var num := Motion.Counter.new(float(gs["resources"].get(it[0], 0)), 15 if not narrow else 16, _stash_col(it[0]))
	num.name = "Num"
	num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counters[it[0]] = num
	var lab := CUI.txt(("/%d" % cap) if narrow else "%s /%d" % [I18n.t(it[2]), cap], 8, Color(C.txt, 0.8))
	if narrow:
		var v := CUI.vbox(0)
		var top := CUI.hbox(3)
		top.add_child(UiArt.icon(it[1], 15))
		num.custom_minimum_size.x = 20
		top.add_child(num)
		v.add_child(top)
		lab.set("clip_text", true)
		lab.set("text_overrun_behavior", TextServer.OVERRUN_NO_TRIMMING)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(lab)
		p.add_child(v)
		return p
	var h := CUI.hbox(6)
	h.add_child(UiArt.icon(it[1], 22))
	var v := CUI.vbox(-1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(lab)
	v.add_child(num)
	h.add_child(v)
	p.add_child(h)
	return p


## Shortcuts to the sections that are on the page: [id, icon, title,
## something waits there].
func _tabs() -> Array:
	var out := []
	if gs.get("dayEvent") is Dictionary:
		out.append(["event", Icons.split(DayEvents.today(gs)["icon"])[0], "DECISION", not (gs["dayEvent"] as Dictionary).has("done")])
	out.append_array([["squad", "people", "👥 SOLDIERS", (gs["soldiers"] as Array).any(func(s: Dictionary) -> bool: return s["state"] != "dead" and int(s.get("skillPts", 0)) > 0)],
		["fort", "castle", "", float(gs["baseHp"]) < float(gs["baseMaxHp"]) * 0.6]])
	if int(gs["wave"]) >= 2:
		var q: Dictionary = gs["quests"]
		out.append(["survivors", "derelict", "🏚 SURVIVORS AT THE FORT", (q["active"] as Array).any(func(j: Dictionary) -> bool: return j.get("kind") == "deliver" and Quests.can_deliver(gs, j))])
	if (_slots["compact"]["slot"] as Control).visible:
		out.append(["compact", "flag", "Northgate Compact", false])
	for t: Array in [["radio", "radio", "📻 RADIO LOG"], ["armory", "pistol", "🔫 ARMORY"], ["workshop", "tools", "🛠 WORKSHOP"], ["reserve", "bed", "🛏 RESERVE ROSTER ({n}/{max})"]]:
		if (_slots[t[0]]["slot"] as Control).visible:
			out.append([t[0], t[1], t[2], false])
	return out


func _tab(t: Array, narrow: bool) -> Button:
	var b := Button.new()
	b.name = "Tab_" + str(t[0])
	var title := CUI.bare(I18n.t(t[2])).get_slice("(", 0).strip_edges() if t[2] != "" else "FORT OMEGA"
	b.icon = Icons.texture(t[1], Vector2i(20, 20) if narrow else Vector2i(13, 13))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if narrow else HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text = title
	Style.style_button(b, Color("#101a0c"), Color("#2b4320"), Color(C.txt, 0.9), 8, false, 4, 2)
	b.add_theme_constant_override("h_separation", 4)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 34 if ScreenFit.small_page else 19)
	if not narrow:
		b.text = title
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# Room by the length of the name, so that none is cut.
		b.size_flags_stretch_ratio = 27.0 + Style.regular().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	b.pressed.connect(jump.bind(str(t[0])))
	if t[3]:
		b.draw.connect(func() -> void: b.draw_circle(Vector2(b.size.x - 6, 6), 2.6, CUI.GOLD))
	return b


## The wave number over a rule of thirty ticks.
class WaveDial:
	extends Control
	var wave: int
	var total: int
	var text: String

	func _init(n: int, of: int, s: String) -> void:
		wave = n
		total = of
		text = s
		custom_minimum_size = Vector2(112, 32)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f := Style.bold()
		var fs := 17
		while fs > 10 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x:
			fs -= 1
		draw_string(f, Vector2(0, 17), text, HORIZONTAL_ALIGNMENT_RIGHT, size.x, fs, CUI.BAD)
		var w := size.x / total
		for i in total:
			var r := Rect2(i * w, 24, maxf(1.0, w - 1.2), 6)
			var human := DHumans.is_human_wave_number(i + 1)
			draw_rect(r, Color("#6f9a4c") if i + 1 < wave else CUI.BAD if i + 1 == wave else Color("#584828") if human else Color("#26331f"))


## "What now" for each day, then EXPEDITION and DEPLOY.
func _build_foot() -> void:
	var alive := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead" and not s.get("onExpedition", false))
	var low := float(gs["resources"].get("ammo", 0)) < 30
	var sortie_day := Quests.sortie_day(gs)
	var left := Quests.sorties_left_today(gs)
	var sig := hash([I18n.lang, size.x, SpriteCache.screen_scale(), gs["wave"], left, alive.is_empty(), low, DQuests.sorties_per_day(gs)])
	if int(_foot.get_meta("sig", 0)) == sig:
		return
	_foot.set_meta("sig", sig)
	CUI.clear(_foot)
	var narrow := size.x < 600
	var say := CUI.vbox(1)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := I18n.t("🗺 SORTIE DAY — {left}/{max} sorties", {left = left, max = DQuests.sorties_per_day(gs)}) if sortie_day else "🏠 " + next_sortie_note(gs)
	say.add_child(CUI.txt(line, 10, C.acc if sortie_day else Color("#9cc4e8"), sortie_day, true))
	if low:
		say.add_child(CUI.txt(I18n.t("⚠ Low ammo — soldiers may run dry mid-wave"), 10, C.wrn, false, true))
	if alive.is_empty():
		say.add_child(CUI.txt(I18n.t("No soldiers available"), 10, C.dng, true, true))
	var label := I18n.t("🗺 EXPEDITION")
	if not sortie_day:
		label += " — " + I18n.t("NO SORTIES TODAY")
	elif left > 0:
		label += " (%d/%d)" % [left, DQuests.sorties_per_day(gs)]
	else:
		label += " — " + I18n.t("NIGHTFALL")
	var ex := CUI.btn(label, Color("#1c2c40"), Color("#5a88b8"), 11 if narrow else 12, 9 if narrow else 14, 7)
	ex.name = "Expedition"
	CUI.able(ex, left > 0, next_sortie_note(gs) if not sortie_day else I18n.t("No sorties left today") if left <= 0 else "")
	ex.pressed.connect(func() -> void: expedition_requested.emit())
	var dep := CUI.btn(I18n.t("⚔ DEPLOY"), Color("#3f7a1c"), Color("#a8e070"), 12 if narrow else 14, 16 if narrow else 26, 7, true, Color.WHITE)
	dep.name = "Deploy"
	CUI.able(dep, alive.size() > 0)
	dep.set_meta("snd", "confirm")
	dep.pressed.connect(func() -> void: deploy_requested.emit())
	if narrow:
		var v := CUI.vbox(5)
		v.add_child(say)
		var h := CUI.hbox(6)
		for b: RichButton in [ex, dep]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(b)
		if not sortie_day or left <= 0:
			# The long label in two lines beside DEPLOY.
			ex.content.set("autowrap_mode", TextServer.AUTOWRAP_WORD_SMART)
			ex.content.custom_minimum_size.x = size.x * 0.44
		v.add_child(h)
		_foot.add_child(v)
	else:
		var h := CUI.hbox(8)
		h.add_child(say)
		h.add_child(ex)
		h.add_child(dep)
		_foot.add_child(h)


static func next_sortie_note(state: Dictionary) -> String:
	var nxt := DDifficulty.next_sortie_wave(int(state["wave"]))
	if nxt > RunModes.last_wave(state):
		return I18n.t("No sortie days left before the final wave.")
	return I18n.t("Next sortie window: after wave {n}.", {n = nxt - 1})


## A coloured banner: bold title line and an optional body.
func _banner(edge: Color, title: String, title_col: Color, body: Variant = "") -> Control:
	var v := CUI.vbox(3)
	v.add_child(CUI.txt(title, 12, title_col, true, true, 0.04))
	if body is Control:
		v.add_child(body)
	elif str(body) != "":
		v.add_child(CUI.para(str(body), 10, C.txt))
	return CUI.pad(CUI.note(edge, v, Color(edge.lerp(Color("#0c120a"), 0.82), 0.96)), 0, 6, 0, 0)


func _strip(edge: Color, r: Rich) -> Control:
	return CUI.pad(CUI.note(edge, r, Color(edge.lerp(Color("#0c120a"), 0.86), 0.96)), 0, 6, 0, 0)


## A first day at the fort: one thing at a time, with the way to it.
func _lesson() -> void:
	if lesson < 0 or lesson >= DDrill.COMMAND.size():
		return
	var d: Dictionary = DDrill.COMMAND[lesson]
	var v := CUI.vbox(5)
	v.add_child(CUI.txt("%s %d/%d" % [I18n.t("TRAINING"), lesson + 1, DDrill.COMMAND.size()], 9, Color("#c8e08a"), true, false, 0.06))
	v.add_child(CUI.para(I18n.t(d["text"]), 11, Color("#f0f6e4")))
	var row := CUI.flow(6)
	var last := lesson == DDrill.COMMAND.size() - 1
	if d["to"] != "":
		var go := CUI.sbtn(I18n.t("SHOW ME"), Color("#1a2638"), Color("#5a80b0"), 10, 10, 3)
		go.name = "LessonGo"
		go.pressed.connect(func() -> void: jump(d["to"]))
		row.add_child(go)
	var next := CUI.sbtn(I18n.t("GOT IT"), Color("#2e4a1e"), Color("#a8e070"), 10, 10, 3)
	next.name = "LessonNext"
	next.pressed.connect(func() -> void: _teach(-1 if last else lesson + 1))
	row.add_child(next)
	if not last:
		var skip := CUI.sbtn(I18n.t("SKIP"), Color("#141a11"), Color("#4a5a40"), 10, 10, 3)
		skip.name = "LessonSkip"
		skip.pressed.connect(func() -> void: _teach(-1))
		row.add_child(skip)
	v.add_child(row)
	_box.add_child(CUI.pad(CUI.note(Color("#a8c860"), v, Color(0.05, 0.075, 0.04, 0.96)), 0, 0, 0, 8))


func _teach(n: int) -> void:
	lesson = n
	if n < 0:
		Drill.done("command")
	rebuild()


## The night ahead and the one behind: what is coming, under which
## conditions, how the last wave went, and what the day brought.
func _situation() -> void:
	var B := DDifficulty.BALANCE
	var wave := int(gs["wave"])
	var small := ScreenFit.small_page
	# Settings: small, out of the way.
	var ctl: Container = CUI.hbox(5) if size.x >= 740 else CUI.flow(5)
	ctl.add_child(TitleScreen.lang_select(true))
	var mute := CUI.mbtn(I18n.t("🔊 SOUND") if Settings.sound else I18n.t("🔇 MUTED"))
	mute.name = "Mute"
	mute.pressed.connect(func() -> void: Settings.set_sound(not Settings.sound))
	ctl.add_child(mute)
	var mus := CUI.mbtn(I18n.t("🎵 MUSIC") if Settings.music else I18n.t("🎵 MUSIC OFF"))
	mus.name = "Music"
	mus.tooltip_text = I18n.t("Music on / off")
	mus.content.modulate.a = 1.0 if Settings.music else 0.75
	mus.pressed.connect(func() -> void: Settings.set_music(not Settings.music))
	ctl.add_child(mus)
	var gfx := CUI.mbtn(TitleScreen.graphics_label())
	gfx.name = "Graphics"
	gfx.tooltip_text = I18n.t(TitleScreen.GRAPHICS_TIP)
	gfx.pressed.connect(func() -> void: Settings.set_graphics(Settings.next_graphics()))
	ctl.add_child(gfx)
	var rule := _day_rule()
	if size.x >= 740:
		var head := CUI.hbox(14)
		head.add_child(rule)
		ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(ctl)
		_box.add_child(head)
	else:
		_box.add_child(ctl)
		_box.add_child(CUI.pad(rule, 2, 7, 2, 0))

	var human := DHumans.is_human_wave_number(wave)
	var mod: Variant = gs.get("nextWaveMod")
	var intel := Siege.wave_intel(wave, mod, DDifficulty.level_mul(gs, "foes"))
	var two := size.x >= 740
	var rep: Variant = gs.get("lastWaveReport")
	var reported := rep is Dictionary and int(rep["wave"]) == wave - 1
	# Beside the report; without one, across the page.
	var line: Container = CUI.hbox(9) if two and reported else CUI.vbox(0)
	_box.add_child(line)
	var left := CUI.vbox(0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.55
	line.add_child(left)
	var body := CUI.section(left, "satellite", CUI.bare(I18n.t("🛰 INTEL — WAVE {n}", {n = wave})), CUI.BAD if human else C.acc)
	var foes := CUI.flow(6)
	var fh := 80.0 if not small else 66.0
	for p: Array in intel["parts"]:
		if int(p[0]) > 0:
			foes.add_child(_foe_cell(str(p[1]), str(p[0]), I18n.t(p[1]), fh))
	if intel.get("boss", "") is String and intel.get("boss", "") != "":
		foes.add_child(_foe_cell("brutes", "", I18n.t("☠ BOSS: {name}", {name = I18n.t(intel["boss"])}), fh, intel["boss"]))
	body.add_child(foes)
	# How to answer the ones who came lately.
	for k: String in DThreats.KINDS:
		if not human and DThreats.count(k, wave) > 0 and wave < int(DThreats.KINDS[k]["from"]) + 4:
			body.add_child(_strip(Color("#f0c040"), Rich.make(10, C.txt, false, true).add(I18n.t(k + "s").capitalize(), Color("#f0c040"), true).add("  " + I18n.t(DThreats.HINTS[k]), null, null, 0, false, 0.95)))
	if DBosses.TRICKS.has(intel.get("boss", "")):
		body.add_child(_strip(CUI.BAD, Rich.make(10, C.txt, false, true).add(I18n.t(intel["boss"]), Color("#ff9a80"), true).add("  " + I18n.t(DBosses.TRICKS[intel["boss"]]["hint"]), null, null, 0, false, 0.95)))
	if wave == int(B["maxWaves"]):
		body.add_child(CUI.pad(CUI.txt(I18n.t("· mega-wave ×{n}", {n = B["megaWaveMultiplier"]}), 11, C.dng, true), 0, 6, 0, 0))
	if human:
		body.add_child(_banner(CUI.BAD, I18n.t("⚠ HOSTILE HUMANS APPROACHING — WAVE {n}", {n = wave}), C.dng,
			I18n.t("Survivor gangs spotted in the perimeter. Knifemen rush the wall; gunmen open fire from a distance. They drop ammo when killed.") + " " + I18n.t("Barricades stop most of a bullet; smoke hides the squad from gunmen.")))
	else:
		var gang := DHumans.next_human_wave(wave)
		if gang - wave <= 2 and gang < RunModes.last_wave(gs):
			var gr := Rich.make(10, C.txt).add("⚠ " + I18n.t("GANG SIGHTED"), Color("#ffb070"), true)
			gr.add("  " + (I18n.t("They reach the wall tomorrow.") if gang - wave == 1 else I18n.t("They reach the wall in {n} days.", {n = gang - wave})) + " " + I18n.t("Barricades stop most of a bullet; smoke hides the squad from gunmen."), null, null, 0, false, 0.9)
			body.add_child(_strip(Color("#c07040"), gr))
	if DFaction.raid_due(gs):
		body.add_child(_strip(Color("#d8b060"), Rich.make(10, Color("#ffcc88")).add("🏴 ").add(I18n.t("NORTHGATE COMPACT RAID"), null, true).add(" " + I18n.t("— their soldiers attack the wall instead of the dead this wave. Assault their compound to end it."))))
	if mod is String and DWaveMods.WAVE_MODS.has(mod):
		var md: Dictionary = DWaveMods.WAVE_MODS[mod]
		var mr := Rich.make(10, C.txt).add("%s %s" % [md["icon"], I18n.t("CONDITION: {name}", {name = I18n.t(md["name"])})], Color(md["color"]), true)
		mr.add("  " + I18n.t(md["desc"]), null, null, 0, false, 0.9)
		body.add_child(_strip(Color(md["color"]), mr))
	if wave == int(B["maxWaves"]) and RunModes.mode(gs) == "campaign":
		body.add_child(_banner(Color("#6a8ae0"), I18n.t("★ EXTRACTION DAY — FINAL WAVE"), Color("#9ab8ff"),
			I18n.t("Central Command needs the vaccine sample out. Hold the wall through one last assault — the convoy is on standby.")))

	var right := CUI.vbox(0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if reported:
		var rb := CUI.section(right, "clipboard", I18n.t("WAVE {n} REPORT", {n = rep["wave"]}))
		rb.add_child(CUI.report_card(rep, "", null, true))
	var food: Variant = gs.get("lastFoodReport")
	if food is Dictionary and int(food.get("hungry", 0)) > 0:
		var n := int(food["hungry"])
		var bt := I18n.t("{n} person went hungry and lost {dmg} HP." if n == 1 else "{n} people went hungry and lost {dmg} HP.", {n = n, dmg = Report.num(food["dmg"])})
		bt += " " + I18n.t("Every soldier (active + reserve) eats {n} food per day.", {n = B["foodPerPersonPerDay"]})
		right.add_child(_banner(C.wrn, I18n.t("⚠ DAY {day} — RATIONS SHORT", {day = food["day"]}), C.wrn, bt))
	elif food is Dictionary and int(food.get("ate", 0)) > 0:
		right.add_child(_strip(C.acc, Rich.make(10, C.txt).add("🥫 ").add(I18n.t("✔ Day {day}: {n} fed, rations holding.", {day = food["day"], n = food["ate"]}))))
	var drop: Variant = gs.get("lastSupplyDrop")
	if drop is Dictionary and int(drop["wave"]) == wave:
		var dr := Rich.make(10, C.txt, false, true).add(I18n.t("Central Command parachuted a crate to your perimeter:") + " ")
		var keys: Array = (drop["breakdown"] as Dictionary).keys()
		for i in keys.size():
			var k: String = keys[i]
			dr.add("+%s %s%s" % [Report.num(drop["breakdown"][k]), Command.RES_ICON.get(k, "?"), "  " if i < keys.size() - 1 else ""], Color("#88ee99"), true)
		right.add_child(_banner(Color("#44aa66"), I18n.t("📦 SUPPLY DROP RECEIVED — DAY {day}", {day = gs["day"]}), Color("#88ee99"), dr))
	var conv: Variant = gs.get("lastConvoy")
	if conv is Dictionary and int(conv["wave"]) == wave:
		var cr := Rich.make(10, C.txt).add(I18n.t("🚚 COMMAND CONVOY"), Color("#9ccaf4"), true).add("  " + I18n.t("No sorties today: Command sent a truck."), null, null, 0, false, 0.9)
		for k: String in conv["breakdown"]:
			cr.add("  +%s %s" % [Report.num(conv["breakdown"][k]), "🔫" if k == "ammo" else "🥫" if k == "food" else "🔧"], Color("#9ccaf4"), true)
		right.add_child(_strip(Color("#5a90c0"), cr))
	if right.get_child_count() > 0:
		line.add_child(right)
	else:
		right.free()


## What came of the old choices, and today's.
func _event() -> void:
	var run := RunModes.of(gs)
	if run["mode"] == "daily":
		var tr := Rich.make(10, C.txt, false, true).add(I18n.t("DAILY CHALLENGE") + " · " + RunModes.date_text(run["date"]), CUI.GOLD, true)
		for id: String in run["twists"]:
			var tw: Dictionary = DModes.TWISTS[id]
			tr.add("  %s %s" % [tw["icon"], I18n.t(tw["name"])], C.dng if tw["bad"] else Color("#88ee99"), true).add(" " + I18n.t(tw["desc"]))
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(_strip(CUI.GOLD, tr))
	for id: String in run["news"]:
		_box.add_child(_strip(Color("#88ee99"), unlocked_line(id)))
	for id: String in Medals.news(gs):
		_box.add_child(_strip(CUI.GOLD, medal_line(id)))
	for b: Array in gs.get("bondNews", []) if gs.get("bondNews") is Array else []:
		var br := Rich.make(10, C.txt, false, true).add(I18n.t(Bonds.NAMES[int(b[2])]), Color("#9ad0ff"), true)
		br.add("  " + I18n.t("{a} and {b} hit {n}% harder when they are close.", {a = b[0], b = b[1], n = roundi((float(Bonds.MUL[int(b[2])]) - 1.0) * 100.0)}))
		br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(_strip(Color("#5a90c0"), br))
	for n: Dictionary in gs.get("dayNews", []) if gs.get("dayNews") is Array else []:
		_box.add_child(_strip(CUI.GOLD, _told(n, str(n["icon"]) + " ")))
	var e := DayEvents.today(gs)
	if e.is_empty():
		return
	var ev: Dictionary = gs["dayEvent"]
	var params := {who = ev["who"]}
	var done: Variant = ev.get("done")
	var body := CUI.section(_box, Icons.split(e["icon"])[0], I18n.t(e["title"]), CUI.GOLD)
	var h := CUI.hbox(10)
	for s: Dictionary in gs["soldiers"]:
		if s["name"] == ev["who"] and str(e["text"]).contains("{who}"):
			var face := Face.new({soldier = s}, 46)
			face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			h.add_child(face)
	var story := CUI.vbox(4)
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_child(CUI.para(I18n.t(e["text"], params), 11, C.txt))
	h.add_child(story)
	body.add_child(h)
	if done is Dictionary:
		body.add_child(CUI.pad(CUI.note(CUI.GOLD, _told(done), Color(0.09, 0.075, 0.03, 0.96)), 0, 8, 0, 0))
		return
	var cols := _cols((e["choices"] as Array).size(), 2)
	var row := CUI.grid(cols, 6)
	var room := (minf(size.x, 860.0) - 34.0) / cols - 34.0
	for i in (e["choices"] as Array).size():
		var c: Dictionary = e["choices"][i]
		var v := CUI.vbox(1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lab := CUI.para(I18n.t(c["label"], params), 10, CUI.WHITE_TXT, roundi(room))
		v.add_child(lab)
		var why := DayEvents.shut(gs, i)
		v.add_child(CUI.txt(I18n.t("No bed left") if why == "room" else Command.cost_label(c["cost"]) if c.has("cost") else I18n.t("free of charge"), 9, Color(CUI.WHITE_TXT, 0.8)))
		var b := RichButton.new(v, HORIZONTAL_ALIGNMENT_LEFT)
		b.name = "Event_%d" % i
		CUI.style_button(b, Color("#2c2612"), Color("#a88838"), CUI.WHITE_TXT, 10, true, 9, 6)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("snd", "confirm")
		_gate(b, func() -> bool: return DayEvents.shut(gs, i) == "")
		b.pressed.connect(func() -> void: changed(DayEvents.choose(gs, i)))
		row.add_child(b)
	body.add_child(CUI.pad(row, 0, 8, 0, 0))


static func medal_line(id: String) -> Rich:
	var d: Dictionary = DMedals.MEDALS[id]
	var r := Rich.make(10, C.txt, false, true).add(I18n.t("MEDAL"), CUI.GOLD, true).add("  %s %s: %s" % [d["icon"], I18n.t(d["name"]), I18n.t(d["desc"])])
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


static func unlocked_line(id: String) -> Rich:
	var b: Dictionary = DModes.BONUSES[id]
	var r := Rich.make(10, C.txt, false, true).add(I18n.t("NEW STARTING BONUS"), Color("#88ee99"), true).add("  %s %s: %s" % [b["icon"], I18n.t(b["name"]), I18n.t(b["desc"])])
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


## An outcome: what happened, what it gave or took, who was hurt.
func _told(o: Dictionary, lead: String = "") -> Rich:
	var r := Rich.make(11, C.txt, false, true).add(lead + DayEvents.say(o))
	for k: String in o["gain"]:
		var n := int(o["gain"][k])
		r.add("  %s%s %s" % ["+" if n > 0 else "−", absi(n), "🧱" if k == "wall" else Command.RES_ICON.get(k, "")], Color("#88ee99") if n > 0 else C.dng, true)
	if not (o.get("hurt", []) as Array).is_empty():
		r.add("  " + I18n.t("Hurt: {names}", {names = ", ".join(o["hurt"])}), C.dng)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


## One kind of enemy on the way: its figure, how many, its name.
func _foe_cell(kind: String, count: String, label: String, h: float, boss: String = "") -> Control:
	var heavy := boss != "" or kind == "tanks" or kind == "brutes" or kind == "gunmen"
	var col := CUI.BAD if boss != "" else Color("#f0c040") if heavy else Color("#a6e070")
	var p := Plate.make("card", Color("#1a0f0b") if heavy else Color("#10190d"), Color(col, 0.4), Color.TRANSPARENT, 8, 5)
	var v := CUI.vbox(2)
	p.add_child(v)
	var top := CUI.hbox(4)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	var fw := h * (1.15 if heavy and kind != "gunmen" else 0.72)
	top.add_child(UiArt.pic(func(s: Vector2) -> SpriteCache.Frame: return UiArt.foe(kind, s, boss), fw, h, Color(1.15, 1.18, 1.1)))
	if count != "":
		var n := CUI.txt(count, 20, col, true)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(n)
	v.add_child(top)
	var l := CUI.txt(label, 9, col if boss != "" else C.txt, boss != "")
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(l)
	return p


## An order that costs something: picture, name, price. The name says it
## all (the old text of the button), so it reads the same.
func _order(id: String, icon: Control, title: String, price: String, bg: Color, bd: Color, act: Callable, can: Callable, tip: Variant = null) -> RichButton:
	var h := CUI.hbox(7)
	h.add_child(icon)
	var v := CUI.vbox(0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(CUI.txt(title, 10, CUI.WHITE_TXT, true, false, 0.02))
	v.add_child(CUI.txt(price, 10, CUI.WHITE_TXT))
	h.add_child(v)
	var b := RichButton.new(h, HORIZONTAL_ALIGNMENT_LEFT)
	b.name = id
	CUI.style_button(b, bg, bd, CUI.WHITE_TXT, 10, true, 8, 4)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.set_meta("snd", "build")
	b.pressed.connect(act)
	_gate(b, can, tip)
	return b


func _squad() -> void:
	var B := DDifficulty.BALANCE
	var sols: Array = gs["soldiers"]
	var alive := Command.alive_count(gs)
	var dead := sols.size() - alive
	var reserve: Array = gs.get("reserve", [])
	var head := Rich.make(12, Color("#a6e070"), true, false, 0.04).add(CUI.bare(I18n.t("👥 SOLDIERS")))
	var narrow := size.x < 600
	var sub := I18n.t("{n}/{max} active", {n = alive, max = B["maxActiveSoldiers"]})
	if dead > 0:
		sub += " · " + I18n.t("{n} KIA", {n = dead})
	if reserve.size() > 0:
		sub += " · " + I18n.t("{n} in reserve", {n = reserve.size()})
	if not narrow:
		head.add("  " + sub, C.txt, false, 10)
	var rec := CUI.sbtn(I18n.t("+RECRUIT") + " 🥫20 🔧15", Color("#1f3a2c"), Color("#4a9a70"), 10, 10, 2)
	rec.name = "Recruit"
	_gate(rec, func() -> bool: return Command.can_recruit(gs))
	rec.set_meta("snd", "confirm")
	rec.pressed.connect(func() -> void: changed(Command.recruit(gs)))
	var body := CUI.section(_box, "people", head, C.acc, rec)
	if narrow:
		body.add_child(CUI.pad(CUI.txt(sub, 10, C.txt), 0, 0, 0, 6))
	var cards := CUI.grid(_cols(3))
	for i in sols.size():
		if sols[i]["state"] != "dead":
			cards.add_child(_soldier_card(sols[i], i))
	if cards.get_child_count() > 0:
		body.add_child(cards)
	else:
		cards.free()
	if dead > 0:
		var fallen := CUI.flow(6)
		for i in sols.size():
			if sols[i]["state"] == "dead":
				fallen.add_child(_fallen_card(sols[i], i))
		body.add_child(CUI.pad(fallen, 0, 7, 0, 0))


## The fort: the wall and its repairs, what can be built, what stands.
func _fort() -> void:
	var B := DDifficulty.BALANCE
	var f := float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))
	var fcol := Color("#8fce58") if f > 0.6 else Color("#e8b830") if f > 0.3 else CUI.BAD
	var hp := CUI.txt(CUI.bare(I18n.t("🏰 BASE {hp}/{max}", {hp = Report.num(gs["baseHp"]), max = Report.num(gs["baseMaxHp"])})), 12, fcol, true)
	var body := CUI.section(_box, "castle", "FORT OMEGA", C.acc, hp)
	body.add_child(WallBar.new(f, fcol))
	var g := CUI.grid(_cols(3, 2))
	var pic := func(k: String) -> Control: return UiArt.BuildPic.new(k, Vector2(34, 30))
	g.add_child(_order("BuildBarricade", pic.call("barricade"), CUI.bare(I18n.t("🪵 BARRICADE")), "🔧15", Color("#2c210e"), Color("#a06a30"),
		func() -> void: build_requested.emit("barricade"), func() -> bool: return SiegeScreen.can_build(gs, "barricade")))
	g.add_child(_order("BuildTurret", pic.call("turret"), CUI.bare(I18n.t("🛠 MG TURRET")), "🔧%d 🟠%d" % [DQuests.turret_materials(gs), B["turretCostAmmo"]], Color("#1a2638"), Color("#5a80b0"),
		func() -> void: build_requested.emit("turret"), func() -> bool: return SiegeScreen.can_build(gs, "turret")))
	g.add_child(_order("RepairWall", UiArt.icon("wall", 28), CUI.bare(I18n.t("🧱 REPAIR WALL")), "🔧%d → +%d HP" % [B["wallRepairCost"], Command.repair_hp(gs)], Color("#2c1a16"), Color("#a85040"),
		func() -> void: changed(Command.repair_wall(gs)), func() -> bool: return Command.can_repair(gs)))
	for k: String in DTraps.TRAPS:
		var td: Dictionary = DTraps.TRAPS[k]
		g.add_child(_order("Lay_" + k, pic.call(k), I18n.t(td["name"]), "%s · %d/%d" % [Command.cost_label(td["cost"]), Traps.count(gs, k), Traps.most(gs, k)], Color("#26241a"), Color("#8a8048"),
			func() -> void: build_requested.emit(k), func() -> bool: return Traps.can_lay(gs, k), I18n.t(td["desc"])))
	if not _built("workbench"):
		g.add_child(_order("Workbench", UiArt.icon("hammer", 28), CUI.bare(I18n.t("🔨 WORKBENCH")), "🔧%d" % B["workbenchCost"]["materials"], Color("#2a2412"), Color("#b08a38"),
			func() -> void: changed(Command.build_workbench(gs)), func() -> bool: return float(gs["resources"].get("materials", 0)) >= float(B["workbenchCost"]["materials"]), I18n.t("Unlocks the crafting bench (convert materials to ammo / medicine).")))
	if not _built("researchLab"):
		var lc: Dictionary = B["researchLabCost"]
		g.add_child(_order("ResearchLab", UiArt.icon("flask", 28), CUI.bare(I18n.t("🧪 RESEARCH LAB")), "🔧%d 💊%d" % [lc["materials"], lc["medicine"]], Color("#241830"), Color("#8a5ac0"),
			func() -> void: changed(Command.build_research_lab(gs)), func() -> bool: return Command.can_pay(gs, lc), I18n.t("Unlocks the research tree (permanent base-wide upgrades).")))
	body.add_child(CUI.pad(g, 0, 8, 0, 0))
	body.add_child(CUI.pad(CUI.txt(I18n.t("FORT UPGRADES"), 10, C.acc, true), 0, 9, 0, 4))
	var ups := CUI.grid(_cols(4, 2), 6)
	for u: Dictionary in DDifficulty.FORT_UPGRADES:
		ups.add_child(_fort_upgrade(u))
	body.add_child(ups)
	var bars: Array = gs.get("barricades", [])
	if bars.size() > 0:
		body.add_child(CUI.pad(CUI.txt(I18n.t("🪵 BARRICADES ({n}/{max})", {n = bars.size(), max = B["maxBarricades"]}), 10, C.acc, true), 0, 9, 0, 4))
		var row := CUI.flow(6)
		for b: Dictionary in bars:
			var k := float(b["hp"]) / float(b["maxHp"])
			var ok := float(b["hp"]) > 70
			var c := CUI.card(Plate.LINE, 120, Plate.FACE, C.wrn if ok else CUI.BAD)
			var v := CUI.vbox(2)
			c.add_child(v)
			v.add_child(CUI.txt(I18n.t("ALL LANES @ x{n}", {n = roundi(float(b["x"]))}), 9, C.txt))
			v.add_child(CUI.bar(k, C.wrn if ok else C.dng, 6))
			v.add_child(CUI.txt("%s/%s HP" % [Report.num(b["hp"]), Report.num(b["maxHp"])], 9, C.wrn if ok else C.dng, true))
			row.add_child(c)
		body.add_child(row)
	var turrets: Array = gs.get("turrets", [])
	if turrets.size() > 0:
		body.add_child(CUI.pad(CUI.txt(I18n.t("🛠 MG TURRETS ({n}/{max})", {n = turrets.size(), max = B["maxTurrets"]}), 10, C.acc, true), 0, 9, 0, 2))
		body.add_child(CUI.para(I18n.t("Auto-fire at the closest hostile in range ({n} px). 1 round / shot from the dedicated 🟠 MG pool.", {n = B["turretRange"]}) + " " + I18n.t("Earns +5 🟠 every wave you survive with a turret on the wall."), 9, Color(C.txt, 0.75)))


## The last ten days: what the run for the vaccine can be given.
func _prep() -> void:
	if not Prep.open(gs):
		return
	var body := CUI.section(_box, "satellite", CUI.bare(I18n.t("🛰 THE LAST RUN — READY {n}/{max}", {n = Prep.count(gs), max = DPrep.ITEMS.size()})), Color("#a8c4ff"))
	body.add_child(CUI.pad(CUI.para(I18n.t("After wave 30 the squad leaves for the vaccine. What is got ready now goes with it."), 9, Color(C.txt, 0.8)), 0, 0, 0, 6))
	var row := CUI.grid(_cols(4, 2), 6)
	for id: String in DPrep.ITEMS:
		var d: Dictionary = DPrep.ITEMS[id]
		var done := Prep.has(gs, id)
		var h := CUI.hbox(8)
		var pic := UiArt.icon(Icons.id_of(d["icon"]), 28)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(pic)
		var v := CUI.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(CUI.txt(("✔ " if done else "") + I18n.t(d["name"]), 10, Color("#a6e070") if done else CUI.WHITE_TXT, true, true))
		v.add_child(CUI.txt(I18n.t("READY") if done else Command.cost_label(d["cost"]), 10, C.acc if done else Color("#d8c89a")))
		v.add_child(CUI.para(I18n.t(d["desc"]), 9, Color(C.txt, 0.8), 90))
		h.add_child(v)
		var b := RichButton.new(h, HORIZONTAL_ALIGNMENT_FILL)
		CUI.style_button(b, Color("#141e30"), Color("#5a7acc"), CUI.WHITE_TXT, 10, true, 8, 5)
		b.name = "Prep_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("snd", "build")
		_gate(b, func() -> bool: return Prep.can(gs, id), I18n.t(d["desc"]))
		b.pressed.connect(func() -> void: changed(Prep.buy(gs, id)))
		row.add_child(b)
	body.add_child(row)


## A fort upgrade: the levels as lamps, what the next one costs.
func _fort_upgrade(u: Dictionary) -> Control:
	var id: String = u["id"]
	var n := Command.next_fort_upgrade(gs, id)
	var l := DDifficulty.fort_level(gs, id)
	var cost := I18n.t("MAX") if n.is_empty() else Command.cost_label(n["cost"])
	var h := CUI.hbox(8)
	var pic: Control = UiArt.BuildPic.new("crate", Vector2(28, 28)) if id == "stores" else UiArt.icon({wall = "wall", turret = "belt", guns = "gear", infirmary = "medic"}[id], 28)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pic)
	var v := CUI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(CUI.txt(I18n.t(u["name"]).to_upper(), 10, CUI.WHITE_TXT, true))
	v.add_child(CUI.bar(l / float((u["costs"] as Array).size()), C.acc, 6))
	(v.get_child(1) as CUI.Bar).ticks = (u["costs"] as Array).size()
	v.add_child(CUI.txt(cost, 10, C.acc if n.is_empty() else Color("#d8c89a")))
	v.add_child(CUI.para(I18n.t(u["desc"]), 9, Color(C.txt, 0.8), 90))
	h.add_child(v)
	var b := RichButton.new(h, HORIZONTAL_ALIGNMENT_FILL)
	CUI.style_button(b, Color("#1c2616"), Color("#5a7a44"), CUI.WHITE_TXT, 10, true, 8, 5)
	b.name = "Fort_" + id
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.set_meta("snd", "build")
	_gate(b, func() -> bool: return Command.can_upgrade_fort(gs, id), I18n.t(u["desc"]))
	b.pressed.connect(func() -> void: changed(Command.upgrade_fort(gs, id)))
	return b


## The wall as a course of concrete blocks: the standing ones lit, the
## broken ones fallen in.
class WallBar:
	extends Control
	var frac: float
	var col: Color

	func _init(f: float, c: Color) -> void:
		frac = clampf(f, 0.0, 1.0)
		col = c
		custom_minimum_size = Vector2(0, 18)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var n := maxi(10, floori(size.x / 26.0))
		var w := size.x / n
		var up := frac * n
		for i in n:
			var k := clampf(up - i, 0.0, 1.0)
			var r := Rect2(i * w, 2, w - 1.5, 14)
			draw_rect(r, Color("#0a0e08"))
			draw_rect(r, Color("#2a3524"), false, 1.0)
			if k <= 0.0:
				# Rubble where a block was.
				for j in 3:
					var s := 2.0 + float((i * 7 + j * 5) % 3)
					draw_rect(Rect2(r.position.x + 2 + j * (w - 6) / 3.0, r.end.y - s, s + 1, s), Color("#3a4034"))
				continue
			var h := 14.0 * lerpf(0.35, 1.0, k)
			var b := Rect2(r.position.x, r.end.y - h, r.size.x, h)
			draw_rect(b, col.darkened(0.35))
			draw_rect(Rect2(b.position, Vector2(b.size.x, 3)), col.lightened(0.1))
			draw_rect(Rect2(b.position.x, b.end.y - 2, b.size.x, 2), col.darkened(0.6))
			if k < 1.0:
				draw_line(b.position + Vector2(w * 0.3, 0), b.position + Vector2(w * 0.5, h), Color(0, 0, 0, 0.7), 1.0)


## A soldier's file: the photograph with the lane, name and tags, the
## weapon in hand, health, level and side arm, then what can be done.
func _soldier_card(s: Dictionary, i: int) -> Control:
	var hf := float(s["hp"])
	var frac := hf / maxf(1.0, float(s["maxHp"]))
	var state := Color("#7cc848") if hf > 60 else Color("#e8b830") if hf > 30 else CUI.BAD
	var card := CUI.card(Plate.LINE, 130, Plate.FACE, state)
	card.name = "Soldier_%d" % i
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if upg_open_id != null or skill_open_id != null or role_open_id != null:
		# The files beside an open one keep their own height.
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := CUI.vbox(5)
	card.add_child(v)
	var top := CUI.hbox(8)
	v.add_child(top)
	var lane := int(s.get("lane", 0))
	var letter := I18n.t("FMB").substr(lane, 1)
	var face := Face.new({soldier = s}, 58)
	face.ring = state.lerp(Color("#3a4a30"), 0.45)
	face.tag = "▲" if s.get("onRoof", false) else letter
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(face)
	var who := CUI.vbox(1)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who)
	who.add_child(_name_line(s, Color("#c4ee98")))
	var arm := CUI.hbox(4)
	var wt := CUI.vbox(0)
	wt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wt.add_child(CUI.txt(I18n.t(DWeapons.WPN[s["weapon"]]["name"]), 9, C.txt))
	wt.add_child(CUI.txt("%s %s" % [I18n.t("Lane"), letter], 9, Color(C.txt, 0.8)))
	arm.add_child(wt)
	arm.add_child(UiArt.gun_pic(s["weapon"], 86, 26, Color(1.25, 1.25, 1.2)))
	who.add_child(arm)
	var hp := CUI.hbox(5)
	hp.add_child(UiArt.icon("heart", 11))
	var hb := CUI.bar(frac, state, 7)
	hb.ticks = 4
	hp.add_child(hb)
	var hl := CUI.txt("%sHP" % Report.num(roundf(hf * 100) / 100.0), 10, state, true)
	hl.custom_minimum_size = Vector2(34, 0)
	hl.set("horizontal_alignment", HORIZONTAL_ALIGNMENT_RIGHT)
	hp.add_child(hl)
	who.add_child(hp)

	var L := DProgression.level_of(s)
	var x0 := DProgression.xp_for_level(L)
	var x1 := DProgression.xp_for_level(L + 1)
	var pct := 1.0 if L >= 10 else clampf((float(s.get("xp", 0)) - x0) / float(x1 - x0), 0.0, 1.0)
	var lv := CUI.hbox(6)
	lv.add_child(CUI.txt(I18n.t("Lv {n}", {n = L}), 10, CUI.GOLD, true))
	var xb := CUI.bar(pct, CUI.GOLD, 5)
	lv.add_child(xb)
	var melee: Variant = s.get("melee")
	var mt: String = melee["type"] if melee is Dictionary else "knife"
	var mp := UiArt.melee_pic(mt, 30, 15, Color(1.2, 1.2, 1.2))
	mp.mouse_filter = Control.MOUSE_FILTER_PASS
	lv.add_child(mp)
	if melee is Dictionary:
		var left := maxi(0, roundi(float(melee["dur"])))
		mp.tooltip_text = "%s — %s" % [I18n.t(DWeapons.MELEE[mt]["name"]), I18n.t("{n} hits left", {n = left})]
		lv.add_child(CUI.txt(str(left), 9, C.txt))
		var x := CUI.sbtn("✕", Color("#1c1f1a"), Color("#5a6052"), 8, 4, 0)
		x.name = "Unequip_%d" % i
		x.tooltip_text = I18n.t("Return to the armory")
		x.pressed.connect(func() -> void: changed(Command.equip_melee(gs, i, -1)))
		lv.add_child(x)
	else:
		mp.tooltip_text = I18n.t("Combat knife")
	var owned: Array = (s.get("upgrades", {}) as Dictionary).keys() if s.get("upgrades") is Dictionary else []
	for pid: String in owned:
		var p := Command.perk(pid)
		if p.is_empty():
			continue
		var t := CUI.txt(p["icon"], 12, C.txt)
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.tooltip_text = "%s — %s" % [I18n.t(p["name"]), I18n.t(p["desc"])]
		lv.add_child(t)
	if int(s.get("skillPts", 0)) > 0:
		var sk := CUI.sbtn("★ +%d" % int(s["skillPts"]), Color("#4a360a"), CUI.GOLD, 9, 6, 1)
		sk.name = "Skills_%d" % i
		sk.pressed.connect(func() -> void:
			skill_open_id = null if skill_open_id == s["id"] else s["id"]
			rebuild())
		lv.add_child(sk)
	for c: Control in lv.get_children():
		if not (c is CUI.Bar):
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(lv)
	v.add_child(_spirits(s))
	if skill_open_id == s["id"]:
		v.add_child(_skills(s, i))
	var acts := CUI.flow(4)
	var rd := DRoles.of(s)
	if not rd.is_empty():
		var rb := CUI.sbtn("%s %s" % [rd["icon"], I18n.t(rd["name"]).to_upper()] + (" ▴" if role_open_id == s["id"] else " ▾"), Color("#16302c"), Color(rd["color"]).darkened(0.35), 9, 7, 2)
		rb.name = "Role_%d" % i
		rb.tooltip_text = I18n.t("What this soldier is trained for: one ability in sieges and on sorties")
		rb.pressed.connect(func() -> void:
			role_open_id = null if role_open_id == s["id"] else s["id"]
			rebuild())
		acts.add_child(rb)
	if float(s["hp"]) < float(s["maxHp"]):
		var heal := CUI.sbtn(I18n.t("💊 HEAL {n}", {n = DQuests.heal_cost(gs)}), Color("#1d3a18"), Color("#5a9a3a"), 9, 7, 2)
		heal.name = "Heal_%d" % i
		_gate(heal, func() -> bool: return float(gs["resources"]["medicine"]) >= DQuests.heal_cost(gs))
		heal.set_meta("snd", "heal")
		heal.pressed.connect(func() -> void: changed(Command.heal_soldier(gs, i)))
		acts.add_child(heal)
	if not s.get("onRoof", false):
		var full := (gs.get("reserve", []) as Array).size() >= int(DDifficulty.BALANCE["maxReserveSoldiers"])
		var bench := CUI.sbtn(I18n.t("🛏 BENCH"), Color("#1a2638"), Color("#4a6a9a"), 9, 7, 2)
		bench.name = "Bench_%d" % i
		CUI.able(bench, not full, I18n.t("Reserve full") if full else I18n.t("Send to reserve"))
		bench.pressed.connect(func() -> void: changed(Command.bench_soldier(gs, i)))
		acts.add_child(bench)
	var wb := _built("workbench")
	if wb and not s.get("civilian", false):
		var up := CUI.sbtn(I18n.t("⚙ UPGRADES") + (" ▴" if upg_open_id == s["id"] else " ▾"), Color("#2c2612"), Color("#a88838"), 9, 7, 2)
		up.name = "Upgrades_%d" % i
		up.tooltip_text = I18n.t("Buy weapon perks at the workbench")
		up.pressed.connect(func() -> void:
			upg_open_id = null if upg_open_id == s["id"] else s["id"]
			rebuild())
		acts.add_child(up)
	v.add_child(acts)
	if wb and upg_open_id == s["id"]:
		v.add_child(_perks(s, i))
	if role_open_id == s["id"]:
		v.add_child(_roles(s, i))
	return card


## The four roles, the one the soldier has marked.
func _roles(s: Dictionary, i: int) -> Control:
	var v := CUI.vbox(4)
	for id: String in DRoles.ORDER:
		var r: Dictionary = DRoles.ROLES[id]
		var on := DRoles.is_a(s, id)
		var line := CUI.hbox(4)
		line.add_child(_mark(r["icon"], 13))
		var d := CUI.vbox(0)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_child(Rich.make(9, Color(r["color"]) if on else C.txt, true, true).add("%s · %s" % [I18n.t(r["name"]), I18n.t(r["ability"])]))
		d.add_child(CUI.para(I18n.t(r["desc"]) + " " + I18n.t(r["perk"]), 9, Color(C.txt, 0.8), 84))
		line.add_child(d)
		if on:
			var o := CUI.txt("✔", 10, C.acc)
			o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(o)
		else:
			var b := CUI.sbtn(I18n.t("CHOOSE"), Color("#16302c"), Color(r["color"]).darkened(0.35), 8, 5, 2)
			b.name = "PickRole_%d_%s" % [i, id]
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.pressed.connect(func() -> void:
				role_open_id = null
				changed(Command.set_role(gs, i, id)))
			line.add_child(b)
		v.add_child(line)
	return _sub_panel(v)


## Name with what the person is: civilian, volunteer, veteran.
## Morale, and the closest mate.
func _spirits(s: Dictionary) -> Control:
	var m := Bonds.morale(s)
	var col := Color("#88ee99") if m >= Bonds.HIGH else C.dng if m <= Bonds.LOW else Color("#9ab08a")
	var h := CUI.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.tooltip_text = I18n.t("Morale: over {hi} they hit 5% harder and reload faster, under {lo} they hit 10% softer and reload slower. Deaths and hunger bring it down, waves and sorties done bring it up.", {hi = int(Bonds.HIGH), lo = int(Bonds.LOW)})
	var w := CUI.txt(I18n.t(Bonds.word(s)), 9, col, true)
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(w)
	var b := CUI.bar(m / 100.0, col, 4)
	h.add_child(b)
	var mate := Bonds.mate(gs, s)
	if not mate.is_empty():
		var t := CUI.txt(("♥♥ " if int(mate[1]) == 2 else "♥ ") + str(mate[0]["name"]), 9, Color("#9ad0ff"), true)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(t)
	return h


func _name_line(s: Dictionary, col: Color) -> Rich:
	var nm := Rich.make(13, col, true, true).add(str(s["name"]))
	if s.get("civilian", false):
		nm.add(" " + I18n.t("· civ"), CUI.CIV, true, 9)
	if s.get("volunteer", false):
		nm.add(" " + I18n.t("· volunteer"), CUI.CIV, true, 9)
	if s.get("veteran", false):
		nm.add(" " + I18n.t("· vet"), CUI.GOLD, true, 9)
	return nm


## Someone who is not coming back: a small file, closed.
func _fallen_card(s: Dictionary, i: int) -> Control:
	var card := CUI.card(Color("#4a2620"), 130, Color(0.075, 0.042, 0.036, 0.95), Color("#8a3a30"))
	card.name = "Soldier_%d" % i
	var h := CUI.hbox(7)
	card.add_child(h)
	var face := Face.new({soldier = s}, 30)
	face.gone = true
	face.ring = Color("#6a3a32")
	h.add_child(face)
	var v := CUI.vbox(0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(CUI.txt(str(s["name"]) + " †", 11, C.dng, true))
	v.add_child(CUI.txt("%s · %s %s" % [I18n.t(DWeapons.WPN[s["weapon"]]["name"]), I18n.t("Lane"), I18n.t("FMB").substr(int(s.get("lane", 0)), 1)], 9, Color(C.txt, 0.7)))
	h.add_child(v)
	var k := CUI.txt(I18n.t("KIA"), 13, C.dng, true)
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(CUI.pad(k, 6, 0, 0, 0))
	return card


func _skills(s: Dictionary, i: int) -> Control:
	var v := CUI.vbox(2)
	for sk: Dictionary in DProgression.SKILLS:
		var r := int((s.get("skills", {}) as Dictionary).get(sk["id"], 0)) if s.get("skills") is Dictionary else 0
		var line := CUI.hbox(4)
		line.add_child(_mark(sk["icon"], 13))
		var d := CUI.vbox(0)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_child(Rich.make(9, C.txt, true).add(I18n.t(sk["name"]) + " ").add("●".repeat(r) + "○".repeat(int(DProgression.SKILL_MAX) - r), CUI.GOLD, false))
		d.add_child(CUI.para(I18n.t(sk["desc"]), 9, Color(C.txt, 0.8), 84))
		line.add_child(d)
		var plus := CUI.sbtn("+", Color("#3a2a08"), CUI.GOLD, 8, 5, 1)
		plus.name = "Learn_%d_%s" % [i, sk["id"]]
		plus.min_width = 24
		CUI.able(plus, int(s.get("skillPts", 0)) > 0 and r < int(DProgression.SKILL_MAX))
		var id: String = sk["id"]
		plus.set_meta("snd", "confirm")
		plus.pressed.connect(func() -> void: changed(Command.learn_skill(gs, i, id)))
		plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(plus)
		v.add_child(line)
	return _sub_panel(v)


func _perks(s: Dictionary, i: int) -> Control:
	var v := CUI.vbox(3)
	for p: Dictionary in DDifficulty.PERKS:
		if not Command.perk_fits(p, s):
			continue
		var have: bool = s.get("upgrades") is Dictionary and (s["upgrades"] as Dictionary).get(p["id"], false)
		var cost := Command.cost_label(p["cost"])
		var line := CUI.hbox(4)
		line.add_child(_mark(p["icon"], 13))
		var d := CUI.vbox(0)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_child(CUI.txt(I18n.t(p["name"]) + (" ✔" if have else ""), 9, C.acc if have else C.txt, true, true))
		d.add_child(CUI.para(I18n.t(p["desc"]), 9, Color(C.txt, 0.8), 84))
		line.add_child(d)
		if have:
			var o := CUI.txt(I18n.t("OWNED"), 8, C.acc)
			o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(o)
		else:
			var b := CUI.sbtn(I18n.t("BUY {cost}", {cost = cost}), Color("#2a2418"), Color("#aa8833"), 8, 5, 2)
			b.name = "Perk_%d_%s" % [i, p["id"]]
			_gate(b, func() -> bool: return Command.can_pay(gs, p["cost"]), I18n.t("Pay {cost}", {cost = cost}))
			var id: String = p["id"]
			b.set_meta("snd", "build")
			b.pressed.connect(func() -> void: changed(Command.upgrade_soldier(gs, i, id)))
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(b)
		v.add_child(line)
	return _sub_panel(v)


static func _mid(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


## An emblem centred in a column of its own.
static func _mark(emoji: String, px: int) -> Control:
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(20, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(CUI.txt(emoji, px, C.txt))
	return c


## The drawer of a card: sunk under it, fading in when it opens.
func _sub_panel(c: Control) -> Control:
	var p := Plate.make("note", Color(0.02, 0.03, 0.018, 0.9), Color("#3a5a2c"), Color.TRANSPARENT, 7, 6)
	p.add_child(c)
	p.tree_entered.connect(func() -> void: Motion.open(p), CONNECT_ONE_SHOT)
	return p


func _survivors() -> void:
	if int(gs["wave"]) < 2:
		return
	var q: Dictionary = gs["quests"]
	var jobs := CUI.txt(I18n.t("· jobs {n}/{max}", {n = (q["active"] as Array).size(), max = DQuests.MAX_ACTIVE}), 10, C.txt)
	var body := CUI.section(_box, "derelict", CUI.bare(I18n.t("🏚 SURVIVORS AT THE FORT")), Color("#c8b070"), jobs if size.x >= 380 else null)
	if size.x < 380:
		body.add_child(CUI.pad(jobs, 0, 0, 0, 5))
	var unlocked := []
	for k: String in q["unlocks"]:
		if q["unlocks"][k]:
			unlocked.append(k)
	if unlocked.size() > 0:
		var u := Rich.make(9, Color("#a8e070"), false, true).add("🏗 ")
		for k: String in unlocked:
			var fu: Dictionary = DQuests.FORT_UNLOCKS[k]
			u.add(I18n.t(fu["name"]) + " ", null, true).add("(%s)" % I18n.t(fu["desc"]), C.txt, null, 0, false, 0.85).add("    ")
		u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(CUI.pad(u, 0, 0, 0, 7))
	var row := CUI.grid(_cols(3, 1 if size.x < 700 else 3))
	for n: Dictionary in Quests.npc_list():
		row.add_child(_npc_card(n, q))
	body.add_child(row)
	if not job_note.is_empty():
		var jr := Rich.make(10, CUI.GOLD, false, true).add("📋 ").add(str(job_note["title"]), null, true).add(" " + I18n.t("done"))
		if job_note.get("reward"):
			jr.add(" · " + str(job_note["reward"]))
		jr.add(" — ").add("“%s”" % job_note["line"], C.txt, false, 0, true)
		body.add_child(CUI.pad(CUI.note(CUI.GOLD, jr), 0, 7, 0, 0))
	body.add_child(_journal(q))


func _npc_card(n: Dictionary, q: Dictionary) -> Control:
	var offer: Variant = (q["offers"] as Dictionary).get(n["id"])
	var active := (q["active"] as Array).filter(func(j: Dictionary) -> bool: return j.get("npc") == n["id"])
	var story: bool = offer is Dictionary and offer.get("story", false)
	var card := CUI.card(Color("#8a7430") if story else Plate.LINE, 220, Plate.FACE, Color(n["color"]))
	card.name = "Npc_" + str(n["id"])
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := CUI.vbox(0)
	card.add_child(v)
	var head := CUI.hbox(8)
	var face := Face.new({npc = n["id"]}, 54)
	face.ring = Color(n["color"]).lerp(Color("#3a4a30"), 0.35)
	head.add_child(face)
	var nv := CUI.vbox(0)
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nv.add_child(CUI.txt(I18n.t(n["name"]), 12, Color(n["color"]), true))
	nv.add_child(CUI.txt("%s %s" % [n["icon"], I18n.t(n["role"])], 9, Color(C.txt, 0.85)))
	head.add_child(nv)
	v.add_child(head)
	for j: Dictionary in active:
		var jb := CUI.box(CUI.rgba(40, 40, 10, 0.35), Color(1, 213 / 255.0, 74 / 255.0, 0.4), 6, 4)
		var jv := CUI.vbox(0)
		jb.add_child(jv)
		jv.add_child(CUI.txt("▶ " + ("★ " if j.get("story", false) else "") + Quests.job_title(j), 10, CUI.GOLD, true, true))
		jv.add_child(CUI.para(Quests.job_goal(j), 9, C.txt, 200))
		if j.get("kind") == "deliver":
			var hb := CUI.sbtn(I18n.t("HAND OVER"), Color("#1a3a18"), C.acc, 9, 8, 2)
			hb.name = "HandOver_" + str(j["id"])
			hb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			CUI.able(hb, Quests.can_deliver(gs, j))
			var jid: String = j["id"]
			hb.pressed.connect(func() -> void:
				var r := Quests.deliver_job(gs, jid)
				if not r.is_empty():
					job_note = r
				changed(not r.is_empty()))
			jv.add_child(CUI.pad(hb, 0, 3, 0, 0))
		v.add_child(CUI.pad(jb, 0, 6, 0, 0))
	if offer is Dictionary:
		var o: Dictionary = offer
		var ov := CUI.vbox(0)
		ov.add_child(CUI.txt((I18n.t("★ STORY · ") if story else "") + Quests.job_title(o), 10, CUI.GOLD if story else C.acc, true, true))
		var quote := Rich.make(9, Color(C.txt, 0.9), false, true).add("“%s”" % Quests.job_text(o), null, null, 0, true)
		quote.custom_minimum_size = Vector2(200, 0)
		ov.add_child(CUI.pad(quote, 0, 2, 0, 2))
		ov.add_child(CUI.para(I18n.t("Goal: {goal}", {goal = Quests.job_goal(o)}), 9, Color(C.txt, 0.8), 200))
		ov.add_child(CUI.para(I18n.t("Reward: {reward}", {reward = Quests.offer_reward(o)}), 9, Color(CUI.CIV, 0.9), 200))
		var bb := CUI.hbox(4)
		var acc := CUI.sbtn(I18n.t("ACCEPT"), Color("#1a3a18"), C.acc, 9, 8, 2)
		acc.name = "Accept_" + str(n["id"])
		CUI.able(acc, (q["active"] as Array).size() < int(DQuests.MAX_ACTIVE))
		var nid: String = n["id"]
		acc.set_meta("snd", "confirm")
		acc.pressed.connect(func() -> void: changed(Quests.accept_job(gs, nid)))
		bb.add_child(acc)
		if not story:
			var dec := CUI.sbtn(I18n.t("NOT NOW"), Color("#2a1a1a"), Color("#664444"), 9, 8, 2)
			dec.name = "Decline_" + str(n["id"])
			dec.pressed.connect(func() -> void:
				Quests.decline_job(gs, nid)
				changed())
			bb.add_child(dec)
		ov.add_child(CUI.pad(bb, 0, 4, 0, 0))
		v.add_child(CUI.pad(ov, 0, 6, 0, 0))
	elif active.is_empty():
		v.add_child(CUI.pad(CUI.para(I18n.t(n["intro"]), 9, Color(C.txt, 0.55), 200), 0, 6, 0, 0))
	return card


func _journal(q: Dictionary) -> Control:
	var b := Plate.make("note", Color(0.02, 0.03, 0.018, 0.9), Color("#4a4426"), Color.TRANSPARENT, 10, 7)
	var v := CUI.vbox(0)
	b.add_child(v)
	var done: Array = q["done"]
	var story_done := DQuests.STORY.filter(func(st: Dictionary) -> bool: return done.has(st["id"])).size()
	v.add_child(CUI.txt(I18n.t("📖 JOURNAL · STORY {n}/{max}", {n = story_done, max = DQuests.STORY.size()}), 10, CUI.GOLD, true, false, 0.05))
	var steps := CUI.flow(14, 4)
	for k in DQuests.STORY.size():
		var st: Dictionary = DQuests.STORY[k]
		var is_done := done.has(st["id"])
		var live := false
		for j: Dictionary in q["active"]:
			if j.get("id") == st["id"]:
				live = true
		for o: Variant in (q["offers"] as Dictionary).values():
			if o is Dictionary and o.get("id") == st["id"]:
				live = true
		var seen := is_done or live
		var t := "%s %d. %s" % ["✔" if is_done else "▶" if live else "·", k + 1, I18n.t(st["title"]) if seen else "???"]
		if is_done and st.get("unlock"):
			t += " (%s)" % Quests.unlock_name(st["unlock"])
		steps.add_child(CUI.txt(t, 9, C.acc if is_done else CUI.GOLD if live else CUI.rgba(184, 204, 170, 0.5), is_done or live))
	v.add_child(CUI.pad(steps, 0, 3, 0, 0))
	var log: Array = q["log"]
	if log.size() > 0:
		var lv := CUI.vbox(0)
		var dash := ColorRect.new()
		dash.color = Color("#3a3a20")
		dash.custom_minimum_size = Vector2(0, 1)
		lv.add_child(dash)
		for e: Dictionary in log.slice(0, 6):
			var npc := str(e.get("npc", ""))
			var nm: String = DQuests.NPCS[npc]["name"] if DQuests.NPCS.has(npc) else npc
			var line := "%s · %s · %s%s" % [I18n.t("Day {n}", {n = e.get("day", 1)}), I18n.t(nm), "★ " if e.get("story", false) else "", Quests.log_title(e)]
			if e.get("reward"):
				line += " — " + Quests.log_reward(e)
			if e.get("unlock"):
				line += " — 🏗 " + str(Quests.unlock_name(e["unlock"]))
			lv.add_child(CUI.pad(CUI.para(line, 9, Color(C.txt, 0.85)), 0, 2, 0, 0))
		if log.size() > 6:
			lv.add_child(CUI.txt(I18n.t("…and {n} earlier jobs", {n = log.size() - 6}), 9, Color(C.txt, 0.85 * 0.6)))
		v.add_child(CUI.pad(lv, 0, 5, 0, 0))
	return CUI.pad(b, 0, 8, 0, 0)


func _compact() -> void:
	var city := DCity.ensure_city(gs)
	if city["locs"]["compound"]["discovered"] and Faction.ensure_compact(gs)["status"] != "destroyed":
		_box.add_child(CUI.compact_panel(gs, true, changed))


func _armory() -> void:
	var a := Ent.ensure_armory(gs)
	var guns := []
	for w: String in a["guns"]:
		if int(a["guns"][w]) > 0:
			guns.append(w)
	var melee: Array = a["melee"]
	if guns.is_empty() and melee.is_empty():
		return
	var body := CUI.section(_box, "pistol", CUI.bare(I18n.t("🔫 ARMORY")), Color("#a8b4bc"))
	body.add_child(CUI.pad(CUI.para(I18n.t("Weapons found on sorties or crafted. Equipping swaps the soldier's current one back into the armory."), 9, Color(C.txt, 0.75)), 0, 0, 0, 6))
	var pickable := []
	for i in (gs["soldiers"] as Array).size():
		if gs["soldiers"][i]["state"] != "dead":
			pickable.append(i)
	var v := CUI.grid(2 if size.x >= 740 else 1, 6)
	for w: String in guns:
		var W: Dictionary = DWeapons.WPN[w]
		var key := "g:" + w
		var list := pickable.filter(func(i: int) -> bool: return not gs["soldiers"][i].get("onRoof", false) and gs["soldiers"][i]["weapon"] != w)
		var dmg := "%s%s" % [Report.num(W["dmg"]), ("×%s" % Report.num(W["pel"])) if W.get("pel") else ""]
		var info := I18n.t("DMG {dmg} · RNG {rng} · MAG {mag} · {rpm} rpm", {dmg = dmg, rng = W["range"], mag = W["ammo"], rpm = roundi(60000.0 / float(W["rate"]))})
		if W.get("desc"):
			info += " · " + I18n.t(W["desc"])
		v.add_child(_arm_row(UiArt.gun_pic(w, 96, 34, Color(1.25, 1.25, 1.2)), "%s ×%d" % [W["name"], int(a["guns"][w])], info, key, list, func(target: int) -> void:
			arm_pick.erase(key)
			changed(Command.equip_gun(gs, target, w))))
	for k in melee.size():
		var it: Dictionary = melee[k]
		var M: Dictionary = DWeapons.MELEE[it["type"]]
		var key := "m:%d" % k
		var info := I18n.t("DMG {dmg} · {n} swings/min · {left}/{max} hits left", {dmg = M["dmg"], n = roundi(60000.0 / float(M["rate"])), left = maxi(0, roundi(float(it["dur"]))), max = M["dur"]})
		v.add_child(_arm_row(UiArt.melee_pic(it["type"], 96, 30, Color(1.15, 1.15, 1.15)), I18n.t(M["name"]), info, key, pickable, func(target: int) -> void:
			arm_pick.clear()
			changed(Command.equip_melee(gs, target, k))))
	body.add_child(v)


## A weapon on its rack: picture, name, figures, who gets it.
func _arm_row(pic: Control, title: String, info: String, key: String, list: Array, on_equip: Callable) -> Control:
	var c := CUI.card(Plate.LINE, 0, Plate.FACE)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := CUI.hbox(9)
	c.add_child(h)
	var rack := Plate.make("card", Color("#070b06"), Color("#26331f"), Color.TRANSPARENT, 4, 4)
	rack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rack.add_child(pic)
	h.add_child(rack)
	var v := CUI.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(CUI.txt(title, 11, Color("#c4ee98"), true))
	v.add_child(CUI.para(info, 9, Color(C.txt, 0.85), 100))
	var act := CUI.hbox(5)
	v.add_child(act)
	var sel := OptionButton.new()
	sel.name = "Pick_" + key.replace(":", "_")
	Style.style_button(sel, Color("#0c140a"), Color("#3a5a2c"), C.txt, CUI.fs(9), false, 6, 2)
	sel.custom_minimum_size = Vector2(0, CUI.touch_h())
	sel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel.fit_to_longest_item = false
	sel.clip_text = true
	sel.mouse_filter = Control.MOUSE_FILTER_PASS
	sel.add_item(I18n.t("— soldier —"), -1)
	for idx: int in list:
		var s: Dictionary = gs["soldiers"][idx]
		sel.add_item("%s (%s)" % [s["name"], I18n.t(DWeapons.WPN[s["weapon"]]["name"])], idx)
	var cur: Variant = arm_pick.get(key)
	sel.select(0)
	if cur != null:
		for n in sel.item_count:
			if sel.get_item_id(n) == int(cur):
				sel.select(n)
	var eq := CUI.sbtn(I18n.t("EQUIP"), Color("#1f4218"), C.acc, 9, 10, 2)
	sel.item_selected.connect(func(n: int) -> void:
		var id := sel.get_item_id(n)
		if id < 0:
			arm_pick.erase(key)
		else:
			arm_pick[key] = id
		rebuild())
	_style_popup(sel.get_popup())
	act.add_child(sel)
	eq.name = "Equip_" + key.replace(":", "_")
	CUI.able(eq, cur != null)
	eq.pressed.connect(func() -> void: on_equip.call(int(arm_pick.get(key, -1))))
	act.add_child(eq)
	return c


static func _style_popup(p: PopupMenu) -> void:
	p.add_theme_stylebox_override("panel", Style.box(Color("#0c140a"), C.uib, 1, 4, 4))
	p.add_theme_stylebox_override("hover", Style.box(Color("#243e12"), Color.TRANSPARENT, 0))
	p.add_theme_font_override("font", Style.regular())
	p.add_theme_font_size_override("font_size", 14 if ScreenFit.small_page else 10)
	p.add_theme_constant_override("v_separation", 12 if ScreenFit.small_page else 4)
	p.add_theme_color_override("font_color", C.txt)
	p.add_theme_color_override("font_hover_color", Color("#e8f0e0"))


func _workshop() -> void:
	var body := CUI.section(_box, "tools", CUI.bare(I18n.t("🛠 WORKSHOP")), Color("#d8a848"))
	if _built("workbench"):
		body.add_child(_sub_title("hammer", CUI.bare(I18n.t("🔨 CRAFTING BENCH")), Color("#ffcc66")))
		var mul := DDifficulty.get_research_effect(gs, "craftMultiplier", 1)
		var d := Rich.make(9, Color(C.txt, 0.75), false, true).add(I18n.t("Convert raw materials into combat consumables."))
		if mul > 1:
			d.add("  " + I18n.t("· Improved Mags active (+{n}% yield)", {n = roundi((mul - 1) * 100)}), CUI.GOLD)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(CUI.pad(d, 0, 0, 0, 6))
		var row := CUI.grid(_cols(4, 3) if size.x >= 480 else 2 if size.x >= 385 else 1, 6)
		for r: Dictionary in DDifficulty.CRAFT_RECIPES:
			row.add_child(_recipe(r))
		body.add_child(row)
	if _built("researchLab"):
		if _built("workbench"):
			body.add_child(Style.gap(10))
		_research(body)


func _sub_title(icon: String, text: String, col: Color) -> Control:
	var h := CUI.hbox(6)
	h.add_child(UiArt.icon(icon, 14))
	h.add_child(CUI.txt(text, 10, col, true, false, 0.05))
	var r := ColorRect.new()
	r.color = Color(col, 0.28)
	r.custom_minimum_size = Vector2(0, 1)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(r)
	return CUI.pad(h, 0, 0, 0, 4)


## A recipe: what comes off the bench, drawn, and what it takes.
func _recipe(r: Dictionary) -> Control:
	var cost := Command.cost_label(r["cost"])
	var out := ""
	var pic: Control
	if r.get("melee"):
		out = I18n.t(DWeapons.MELEE[r["melee"]]["name"])
		pic = UiArt.melee_pic(r["melee"], 44, 26, Color(1.15, 1.15, 1.15))
	else:
		var o := Command.craft_output(gs, r)
		var parts := []
		for k: String in o:
			parts.append("+%d%s" % [int(o[k]), Command.res_icon(k)])
		out = " ".join(parts)
		var ic: String = {rifleMag = "mags", pistolMag = "pistol", firstAid = "medic", turretBelt = "belt", sniperBox = "scope", smokeCan = "smoke", relink = "belt"}.get(r["id"], Icons.id_of(r["icon"]))
		pic = UiArt.icon(ic, 28)
	var h := CUI.hbox(8)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pic)
	var v := CUI.vbox(1)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(CUI.txt(out, 11, CUI.WHITE_TXT, true))
	var held := " · %d/%d" % [int(gs["resources"].get("smoke", 0)), DStores.cap(gs, "smoke")] if r["id"] == "smokeCan" else ""
	v.add_child(CUI.txt(I18n.t("cost {cost}", {cost = cost}) + held, 9, Color("#d8c89a")))
	h.add_child(v)
	var b := RichButton.new(h, HORIZONTAL_ALIGNMENT_LEFT)
	CUI.style_button(b, Color("#2a2410"), Color("#8a7028"), CUI.WHITE_TXT, 10, true, 8, 5)
	b.name = "Craft_" + str(r["id"])
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gate(b, func() -> bool: return Command.can_craft(gs, r), I18n.t("{name}: pay {cost}, get {out}", {name = I18n.t(r["name"]), cost = cost, out = out}))
	var id: String = r["id"]
	b.set_meta("snd", "build")
	b.pressed.connect(func() -> void: changed(Command.craft(gs, id)))
	return b


const LAB_ICON := {improvedMags = "mags", reinforcedWalls = "wall", combatDrills = "drill", fieldMedicine = "medic", apRounds = "pierce", marksmanship = "scope", reloadDrills = "reload", masons = "wall", trappers = "gear", autoloaders = "belt"}


func _research(body: VBoxContainer) -> void:
	var res: Dictionary = gs.get("research", {}) if gs.get("research") is Dictionary else {}
	var active := DDifficulty.research(str(res["activeId"])) if res.get("activeId") != null else {}
	var completed: Array = res.get("completed", [])
	var lilac := Color("#cfa4ff")
	body.add_child(_sub_title("flask", CUI.bare(I18n.t("🧪 RESEARCH LAB")), lilac))
	body.add_child(CUI.pad(CUI.para(I18n.t("One node at a time. Progress ticks +1 per wave clear. Costs paid up-front; cancel forfeits the spend."), 9, Color(C.txt, 0.75)), 0, 0, 0, 6))
	if not active.is_empty():
		var b := Plate.make("card", Color("#1a1026"), Color("#6a4a98"), Color("#aa66ff"), 9, 8)
		var h := CUI.hbox(10)
		b.add_child(h)
		h.add_child(UiArt.icon(LAB_ICON.get(active["id"], "flask"), 34))
		var av := CUI.vbox(2)
		av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(av)
		av.add_child(CUI.txt("⏳ " + I18n.t(active["name"]), 12, lilac, true, true))
		av.add_child(CUI.para(I18n.t(active["desc"]), 9, Color(C.txt, 0.85)))
		var prog := int(res.get("progress", 0))
		var line := CUI.hbox(8)
		var pb := CUI.bar(minf(1.0, prog / float(active["waves"])), Color("#aa66ff"), 9)
		pb.ticks = int(active["waves"])
		line.add_child(pb)
		line.add_child(CUI.txt(I18n.t("{n}/{max} waves", {n = prog, max = active["waves"]}), 10, lilac, true))
		av.add_child(line)
		var cancel := CUI.sbtn(I18n.t("CANCEL"), Color("#2c1816"), Color("#a04a40"), 9, 8, 2)
		cancel.name = "CancelResearch"
		cancel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cancel.pressed.connect(func() -> void: changed(Command.cancel_research(gs)))
		h.add_child(cancel)
		body.add_child(CUI.pad(b, 0, 0, 0, 6))
	for part: Array in [["", "", lilac], ["fire", "FIREPOWER", Color("#ff9a5a")], ["fort", "FORTIFICATION", Color("#8ac8ff")]]:
		var row := CUI.grid(_cols(4, 2) if part[0] != "" else _cols(3), 6)
		var closed := false
		for r: Dictionary in DDifficulty.RESEARCHES:
			if r.get("branch", "") == part[0] and not (not active.is_empty() and active["id"] == r["id"]):
				closed = Command.branch_closed(gs, r)
				row.add_child(_node(r, active, completed, closed))
		if part[0] != "":
			body.add_child(CUI.pad(CUI.txt(I18n.t(part[1]) + (" · " + I18n.t("CLOSED: the lab went the other way") if closed else ""), 10, Color(part[2], 0.5 if closed else 1.0), true), 0, 9, 0, 4))
		body.add_child(row)
		if part[0] == "" and Command.in_branch(gs, "fire") + Command.in_branch(gs, "fort") == 0:
			body.add_child(CUI.pad(CUI.para(I18n.t("Two ways from here, and only one can be taken: the first node of one closes the other."), 10, Color("#ffd54a")), 0, 7, 0, 0))


func _node(r: Dictionary, active: Dictionary, completed: Array, closed: bool) -> Control:
	var lilac := Color("#cfa4ff")
	var done := completed.has(r["id"])
	var c := CUI.card(Color("#3e5e38") if done else Color("#443060"), 150, Color("#0e180c") if done else Color("#130e1c"), C.acc if done else Color.TRANSPARENT)
	c.name = "Research_" + str(r["id"])
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := CUI.hbox(8)
	c.add_child(h)
	var ic := UiArt.icon(LAB_ICON.get(r["id"], "flask"), 28)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var cv := CUI.vbox(2)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(cv)
	cv.add_child(CUI.para(("✔ " if done else "") + I18n.t(r["name"]), 11, Color("#a6e070") if done else lilac, 90))
	(cv.get_child(0) as Label).add_theme_font_override("font", Style.bold())
	cv.add_child(CUI.para(I18n.t(r["desc"]), 9, Color(C.txt, 0.85), 90))
	var foot := CUI.flow(8, 4)
	foot.add_child(_mid(CUI.txt(I18n.t("{n} waves · {cost}", {n = r["waves"], cost = Command.cost_label(r["cost"])}), 9, Color(C.txt, 0.85))))
	if not done:
		var st := CUI.sbtn(I18n.t("▶ START"), Color("#2c1c40"), Color("#8a5ac0"), 9, 9, 2)
		st.name = "Start_" + str(r["id"])
		_gate(st, func() -> bool: return active.is_empty() and not closed and Command.can_pay(gs, r["cost"]),
			func() -> String: return I18n.t("CLOSED: the lab went the other way") if closed else I18n.t("Another research is already running") if not active.is_empty() else I18n.t("Begin research") if Command.can_pay(gs, r["cost"]) else I18n.t("Not enough resources"))
		var id: String = r["id"]
		st.set_meta("snd", "confirm")
		st.pressed.connect(func() -> void: changed(Command.start_research(gs, id)))
		foot.add_child(st)
	cv.add_child(foot)
	c.modulate.a = 0.45 if closed and not done else 1.0
	return c


func _reserve() -> void:
	var B := DDifficulty.BALANCE
	var reserve: Array = gs.get("reserve", [])
	if reserve.is_empty():
		return
	var civs := Command.reserve_civ_count(gs)
	var cool := Command.evac_cooldown_left(gs)
	var ev: RichButton = null
	if civs > 0:
		var need := int(B["evacMinReserve"]) - civs
		var label := I18n.t("🚁 EVAC") + " (%d/%d)" % [civs, B["evacMinReserve"]]
		if need > 0:
			label += " — " + I18n.t("need {n}", {n = need})
		elif cool > 0:
			label += " — " + I18n.t("wait {n}w", {n = cool})
		var tip := ""
		if need > 0:
			tip = I18n.t("Need {n} more civilian in reserve" if need == 1 else "Need {n} more civilians in reserve", {n = need})
		elif cool > 0:
			tip = I18n.t("Cool-down: {n} more wave" if cool == 1 else "Cool-down: {n} more waves", {n = cool})
		else:
			tip = I18n.t("Airlift {n} civilian" if civs == 1 else "Airlift {n} civilians", {n = civs})
		ev = CUI.sbtn(label, Color("#1a3044"), Color("#4a94c8"), 10, 10, 2)
		ev.name = "Evac"
		CUI.able(ev, Command.can_evac(gs), tip)
		ev.pressed.connect(call_evac)
	var narrow := size.x < 600
	var body := CUI.section(_box, "bed", CUI.bare(I18n.t("🛏 RESERVE ROSTER ({n}/{max})", {n = reserve.size(), max = B["maxReserveSoldiers"]})), Color("#6aa8d8"), null if narrow else ev)
	if narrow and ev != null:
		body.add_child(CUI.pad(ev, 0, 0, 0, 7))
	var note := I18n.t("Civilians and recruits at rest. Auto-promoted to active duty when a slot opens up after each wave.") + " " + I18n.t("Helicopter evac unlocks at") + " "
	var nr := Rich.make(9, Color(C.txt, 0.75), false, true).add(note).add(I18n.t("{n} civilians", {n = B["evacMinReserve"]}), null, true)
	nr.add(" " + I18n.t("in reserve, then needs a {n}-wave cool-down between calls.", {n = B["evacWaveCooldown"]}) + " " + I18n.t("Reward per civ: +{food} food, +{med} med, +{sniper} sniper ammo, +{mat} materials.", {food = B["evacFoodPerCiv"], med = B["evacMedicinePerCiv"], sniper = B["evacSniperAmmoPerCiv"], mat = B["evacMaterialsPerCiv"]}))
	nr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(CUI.pad(nr, 0, 0, 0, 7))
	var full := Command.alive_count(gs) >= int(B["maxActiveSoldiers"])
	var row := CUI.grid(_cols(4, 2), 6)
	for i in reserve.size():
		var r: Dictionary = reserve[i]
		var c := CUI.card(Color("#2a4a60"), 110, Color("#0c141c"))
		c.name = "Reserve_%d" % i
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := CUI.hbox(8)
		c.add_child(h)
		var face := Face.new({soldier = r}, 48)
		face.ring = Color("#3a6480")
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(face)
		var v := CUI.vbox(1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(_name_line(r, CUI.CIV))
		v.add_child(CUI.txt("%s · %s" % [I18n.t(DWeapons.WPN[r["weapon"]]["name"]), I18n.t("standby")], 9, C.txt))
		var act := CUI.sbtn(I18n.t("⚔ ACTIVATE"), Color("#1c3a2c"), Color("#4a9a70"), 9, 7, 2)
		act.name = "Activate_%d" % i
		act.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		CUI.able(act, not full, I18n.t("Active squad full — bench someone first") if full else I18n.t("Promote to active duty"))
		act.pressed.connect(func() -> void: changed(Command.activate_reserve(gs, i)))
		v.add_child(CUI.pad(act, 0, 2, 0, 0))
		row.add_child(c)
	body.add_child(row)


## callEvac: the helicopter cinematic, then the airlift is applied.
func call_evac() -> void:
	var plan := Command.evac_plan(gs)
	if plan.is_empty():
		return
	Cine.play("evac", plan, func(_r: Variant = null) -> void:
		Command.apply_evac(gs, plan)
		changed())


## What the day is for: sorties, or work in the fort.
func _day_rule() -> Control:
	var n := Rich.make(9, Color(C.txt, 0.8), false, true)
	if Quests.sortie_day(gs):
		n.add(I18n.t("🗺 SORTIE DAY — {left}/{max} sorties", {left = Quests.sorties_left_today(gs), max = DQuests.sorties_per_day(gs)}), C.acc, true, 11)
	else:
		n.add(next_sortie_note(gs), Color("#9cc4e8"), true).add(" " + I18n.t("Squads go into the city every {n} waves. Days in between are for the fort: build, research, heal, repair, craft, recruit, evac, trade with the Compact.", {n = DDifficulty.BALANCE["sortieEvery"]}))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return n
