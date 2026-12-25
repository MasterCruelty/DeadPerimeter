class_name ExpeditionScreen
extends Control
## The expedition screen (port of ExpeditionScreen in DeadPerimeter.jsx
## with CityMap and CompactPanel): the party picker with faces and the
## volunteers, the city map and the destination, the loadout, LAUNCH
## SORTIE / ASSAULT THE COMPOUND; after a sortie the result panel
## (mission log, outcome, report card, loot, gear, level-ups, the
## Compact, jobs done, places scouted, the rescued recruit).

signal back_requested
signal deploy_requested
signal launch_requested(idxs: Array, dest: Dictionary, mags: int)

var gs: Dictionary
var picked: Array = []
var dest_idx: int = -1
var mags: int = 2
var night: bool = false
var vol_note: Dictionary = {}
var result: Dictionary = {}
var dests: Array = []

var _scroll: ScrollContainer
var _box: VBoxContainer
var _top: PanelContainer
var _foot: PanelContainer
var _pending: bool = false
var _keep_scroll: int = -1


func _init(state: Dictionary = {}) -> void:
	gs = state


func _ready() -> void:
	name = "Expedition"
	if gs.is_empty():
		gs = Game.state
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Destinations: every discovered place (resetExp).
	dests = DCity.city_dests(gs)
	var p := CUI.page(self, 846)
	_scroll = p[0]
	_box = p[1]
	var st := CUI.strips(self, _scroll)
	_top = st[0]
	_foot = st[1]
	resized.connect(_fill)
	_scroll.resized.connect(_fill)
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: rebuild())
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


func rebuild() -> void:
	if _pending:
		return
	_pending = true
	(func() -> void:
		_pending = false
		if is_inside_tree():
			var y := _scroll.scroll_vertical
			build()
			_keep_scroll = y).call_deferred()


# ── Rules (the derived values of the React screen) ─────────────────

func toggle_soldier(i: int) -> void:
	if picked.has(i):
		picked.erase(i)
	elif picked.size() < int(DDifficulty.BALANCE["maxExpeditionParty"]) and i < (gs["soldiers"] as Array).size() and Volunteers.sortie_ready(gs["soldiers"][i]):
		picked.append(i)
	else:
		return
	rebuild()


func dest() -> Dictionary:
	return dests[dest_idx] if dest_idx >= 0 and dest_idx < dests.size() else {}


func rations_need() -> int:
	var d := dest()
	return int(d.get("travel", 0)) * picked.size() if not d.is_empty() else 0


func slots_need() -> int:
	var d := dest()
	return int(d.get("slots", 1)) if not d.is_empty() else 1


func can_launch() -> bool:
	var party_ok := picked.size() > 0 and picked.size() <= int(DDifficulty.BALANCE["maxExpeditionParty"])
	return party_ok and dest_idx >= 0 and Quests.sorties_left_today(gs) > 0 \
		and int(gs["resources"].get("food", 0)) >= rations_need() and Quests.sorties_left_today(gs) >= slots_need()


func launch() -> void:
	if can_launch():
		var d := dest()
		if night and can_wait(d):
			d = d.duplicate()
			d["night"] = true
		launch_requested.emit(picked.duplicate(), d, mags)


## The squad can wait for the dark, unless the place is dark today
## already or it is the Compact's compound.
static func can_wait(d: Dictionary) -> bool:
	return not d.is_empty() and d.get("cond") != "night" and not d.get("faction", false)


# ── Page ───────────────────────────────────────────────────────────

func build() -> void:
	var held := ""
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f != null and is_ancestor_of(f):
		held = str(f.name)
	for c: Control in [_box, _top, _foot]:
		CUI.clear(c)
	_header()
	if result.is_empty():
		_picker()
	else:
		_result()
	_fill()
	_orders()
	CUI.reflow(_box, size.x)
	if held != "":
		var n := find_child(held, true, false) as Control
		if n != null and n.focus_mode != Control.FOCUS_NONE:
			n.grab_focus.call_deferred()


## The result fills the page (its map takes what the news leaves).
func _fill() -> void:
	(_box.get_parent() as Control).custom_minimum_size.y = 0.0 if result.is_empty() else _scroll.size.y


## Where we are and what the trip can draw on.
func _header() -> void:
	var B := DDifficulty.BALANCE
	var sortie_day := Quests.sortie_day(gs)
	var left := Quests.sorties_left_today(gs)
	var narrow := size.x < 600
	var h := CUI.hbox(10)
	h.add_child(UiArt.icon("map", 30))
	var hl := CUI.vbox(0)
	hl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl.add_child(CUI.txt(CUI.bare(I18n.t("🗺 EXPEDITION")), 16, C.acc, true, false, 0.08))
	var sub := I18n.t("DAY {day} — {left}/{max} sorties left before nightfall", {day = gs["day"], left = left, max = DQuests.sorties_per_day(gs)}) if sortie_day else I18n.t("DAY {day} — no sorties today", {day = gs["day"]})
	hl.add_child(CUI.txt(sub, 10, C.txt if sortie_day else CUI.BAD, false, true))
	h.add_child(hl)
	if not narrow:
		for it: Array in [["can", "food", "FOOD"], ["gun", "ammo", "AMMO"], ["target", "sniperAmmo", "SNIPER"]]:
			var c := CUI.hbox(5)
			c.add_child(UiArt.icon(it[0], 20))
			var v := CUI.vbox(-1)
			v.add_child(CUI.txt(I18n.t(it[2]), 8, Color(C.txt, 0.8)))
			v.add_child(CUI.txt(Report.num(gs["resources"].get(it[1], 0)), 14, Color("#a6e070"), true))
			c.add_child(v)
			h.add_child(c)
	h.add_child(CommandScreen.WaveDial.new(int(gs["wave"]), RunModes.dial(gs), I18n.t("WAVE {n}/{max}", {n = gs["wave"], max = RunModes.last_text(gs)})))
	_top.add_child(h)


## Back, the reason the squad can't leave, DEPLOY, and LAUNCH.
func _orders() -> void:
	var narrow := size.x < 600
	var back := CUI.btn(I18n.t("← BACK TO COMMAND"), Color("#1c2c17"), Color("#4c7038"), 11 if narrow else 12, 10 if narrow else 14, 7)
	back.name = "Back"
	back.pressed.connect(func() -> void: back_requested.emit())
	var dep := CUI.btn(I18n.t("⚔ DEPLOY"), Color("#1c2c40"), Color("#5a88b8"), 11 if narrow else 12, 12 if narrow else 16, 7)
	dep.name = "Deploy"
	dep.set_meta("snd", "confirm")
	dep.pressed.connect(func() -> void: deploy_requested.emit())
	if not result.is_empty():
		var h := CUI.hbox(8)
		h.add_child(back)
		h.add_child(CUI.spacer())
		h.add_child(dep)
		_foot.add_child(h)
		return
	var d := dest()
	var left := Quests.sorties_left_today(gs)
	var why := CUI.vbox(1)
	why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rations_ok := int(gs["resources"].get("food", 0)) >= rations_need()
	if Quests.sortie_day(gs) and rations_ok and left < slots_need():
		why.add_child(CUI.txt(I18n.t("Too far for the sorties left today: this trip takes {n}", {n = slots_need()}), 10, C.dng, false, true))
	if not rations_ok:
		why.add_child(CUI.txt(I18n.t("Not enough food for the trip: need {n} 🥫", {n = rations_need()}), 10, C.dng, false, true))
	var label := I18n.t("⚔ ASSAULT THE COMPOUND") if not d.is_empty() and d.get("faction", false) else I18n.t("🎮 LAUNCH SORTIE")
	var go := CUI.btn(label, Color("#3f7a1c"), Color("#a8e070"), 12 if narrow else 14, 12 if narrow else 22, 7, true, Color.WHITE)
	go.name = "Launch"
	CUI.able(go, can_launch())
	go.set_meta("snd", "confirm")
	go.pressed.connect(launch)
	if narrow:
		var v := CUI.vbox(5)
		if why.get_child_count() > 0:
			v.add_child(why)
		else:
			why.free()
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(go)
		var h := CUI.hbox(6)
		for b: RichButton in [back, dep]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(b)
		v.add_child(h)
		_foot.add_child(v)
		return
	var h := CUI.hbox(8)
	for c: Control in [back, why, dep, go]:
		h.add_child(c)
	_foot.add_child(h)


func _picker() -> void:
	var B := DDifficulty.BALANCE
	var sortie_day := Quests.sortie_day(gs)
	var left := Quests.sorties_left_today(gs)
	var wide := size.x >= 740
	if not sortie_day or left <= 0:
		var stop := Rich.make(10, C.txt)
		var note := CommandScreen.next_sortie_note(gs)
		if not sortie_day:
			stop.add(I18n.t("NO SORTIES TODAY"), C.dng, true).add(": " + note)
		else:
			stop.add(I18n.t("NIGHTFALL"), C.dng, true).add(": " + I18n.t("no more sorties today.") + " " + note)
		_box.add_child(CUI.note(CUI.BAD, stop, Color("#1c0f0c")))
	var body := CUI.section(_box, "people", I18n.t("CHOOSE PARTY (max {n})", {n = B["maxExpeditionParty"]}), C.acc,
		CUI.txt("%d/%d" % [picked.size(), B["maxExpeditionParty"]], 12, CUI.GOLD, true))
	var row := CUI.grid(4 if wide else 2 if size.x < 600 else 3, 6)
	var sols: Array = gs["soldiers"]
	for i in sols.size():
		var s: Dictionary = sols[i]
		if s["state"] == "dead":
			continue
		row.add_child(_party_card(s, i))
	body.add_child(row)
	var askable := Volunteers.askable_civilians(gs)
	if Volunteers.short_of_men(gs) and (askable.size() > 0 or not vol_note.is_empty()):
		var vr := CUI.flow(8)
		if askable.size() > 0:
			var ask := CUI.btn(I18n.t("🙋 ASK FOR VOLUNTEERS"), Color("#1a2a3a"), Color("#4488aa"), 11, 12, 4)
			ask.name = "AskVolunteers"
			ask.pressed.connect(func() -> void:
				vol_note = Command.ask_vols(gs)
				Game.save_game()
				rebuild())
			vr.add_child(ask)
		var t := CUI.para(I18n.t("Fewer than {n} men fit for a sortie: the civilians in the squad can be asked to go out.", {n = B["volunteerMinAble"]}), 9, Color(C.txt, 0.8), 240)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vr.add_child(t)
		body.add_child(CUI.pad(vr, 0, 7, 0, 0))
	if not vol_note.is_empty():
		var vn := CUI.vbox(0)
		if (vol_note["yes"] as Array).size():
			vn.add_child(CUI.txt(I18n.t("Stepped up: {names}", {names = ", ".join(vol_note["yes"])}), 10, C.acc, true, true))
		if (vol_note["no"] as Array).size():
			vn.add_child(CUI.txt(I18n.t("Refused: {names}", {names = ", ".join(vol_note["no"])}), 10, C.wrn, false, true))
		if (vol_note["yes"] as Array).is_empty():
			vn.add_child(CUI.txt(I18n.t("Nobody volunteered today."), 10, C.dng, false, true))
		body.add_child(CUI.pad(vn, 0, 5, 0, 0))

	var mb := CUI.section(_box, "pin", I18n.t("CHOOSE DESTINATION"), Color("#d8a848"))
	var q := Quests.ensure_quests(gs)
	var map := CityMap.new(DCity.ensure_city(gs), dests, dest_idx, q["active"])
	map.name = "CityMap"
	map.picked.connect(func(i: int) -> void:
		dest_idx = i
		rebuild())
	mb.add_child(map)
	mb.add_child(_legend())

	var line: Container = CUI.hbox(9) if wide else CUI.vbox(0)
	_box.add_child(line)
	var d := dest()
	var lc := CUI.vbox(0)
	lc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc.size_flags_stretch_ratio = 1.9
	line.add_child(lc)
	_details(lc)
	var rc := CUI.vbox(0)
	rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(rc)
	_loadout(rc)
	if not d.is_empty() and d["locId"] == "compound":
		_box.add_child(CUI.compact_panel(gs, false, func() -> void:
			Game.save_game()
			dests = DCity.city_dests(gs)
			rebuild()))
	var help := CUI.para(I18n.t("You control the first picked soldier; the others follow as AI (auto-shoot in range, knife on dry mag). Lead death = mission failed — but a surviving follower takes point. When a soldier burns through every magazine they holster the firearm and switch to a knife."), 9, Color(C.txt, 0.75))
	_box.add_child(CUI.pad(help, 4, 10, 4, 2))


static func _mid(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


## A soldier to take along: lit and numbered in marching order when
## picked (the first is the one the player drives).
func _party_card(s: Dictionary, i: int) -> Control:
	var ready := Volunteers.sortie_ready(s)
	var on := picked.has(i)
	var h := CUI.hbox(8)
	var face := Face.new({soldier = s}, 46)
	face.ring = Color("#a8e070") if on else Color("#4a6238")
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(face)
	var v := CUI.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	v.add_child(CUI.txt(str(s["name"]), 12, CUI.CIV if not ready or s.get("volunteer", false) else Color("#c4ee98"), true))
	if not ready:
		v.add_child(CUI.txt(I18n.t(DWeapons.WPN[s["weapon"]]["name"]), 9, C.txt))
		v.add_child(CUI.para(I18n.t("civilian — to evacuate"), 9, CUI.CIV, 84))
		var c := CUI.card(Color("#28343a"), 0, Color("#0c1114"))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
		c.tooltip_text = I18n.t("Civilians are not sent on sorties. Ask for volunteers when the fort is short of men.")
		c.add_child(h)
		return c
	var gun := CUI.hbox(4)
	var wn := CUI.txt(I18n.t(DWeapons.WPN[s["weapon"]]["name"]), 9, C.txt)
	wn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gun.add_child(wn)
	if size.x >= 740:
		gun.add_child(UiArt.gun_pic(s["weapon"], 58, 17, Color(1.25, 1.25, 1.2)))
	v.add_child(gun)
	var hf := float(s["hp"])
	var hc := Color("#8fce58") if hf > 60 else Color("#e8b830") if hf > 30 else CUI.BAD
	var hp := CUI.hbox(5)
	hp.add_child(CUI.bar(hf / maxf(1.0, float(s["maxHp"])), hc, 6))
	hp.add_child(CUI.txt("%sHP" % Report.num(roundf(hf)), 9, hc, true))
	v.add_child(hp)
	if s.get("volunteer", false):
		v.add_child(CUI.txt(I18n.t("· volunteer"), 9, CUI.CIV))
	var b := RichButton.new(h, HORIZONTAL_ALIGNMENT_FILL)
	b.name = "Pick_%d" % i
	CUI.style_button(b, Color("#1f3a14") if on else Plate.FACE, Color("#a8e070") if on else Plate.LINE, C.txt, 9, false, 8, 6)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(toggle_soldier.bind(i))
	if on:
		var badge := Label.new()
		badge.text = str(picked.find(i) + 1)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_override("font", Style.bold())
		badge.add_theme_font_size_override("font_size", 11)
		badge.add_theme_color_override("font_color", Color("#061006"))
		badge.add_theme_stylebox_override("normal", Style.chamfer(Style.box(Color("#b4ec80"), Color.TRANSPARENT, 0, 0, 0), 4))
		badge.size = Vector2(17, 17)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		b.resized.connect(func() -> void: badge.position = Vector2(b.size.x - 21, 4))
	return b


func _legend() -> Control:
	var f := CUI.flow(14, 2)
	f.add_child(CUI.txt(I18n.t("● ring = risk"), 9, C.txt))
	f.add_child(CUI.txt(I18n.t("◉ red halo = infestation"), 9, Color("#ff7a66")))
	f.add_child(CUI.txt(I18n.t("▬ blue bar = loot left"), 9, Color("#88ddff")))
	f.add_child(CUI.txt(I18n.t("? = unexplored (scout nearby to reveal)"), 9, C.txt))
	return CUI.pad(f, 0, 6, 0, 0)


static func t_dest_name(n: String) -> String:
	if n.ends_with(" (ruins)"):
		return I18n.t("{name} (ruins)", {name = I18n.t(n.trim_suffix(" (ruins)"))})
	return I18n.t(n)


func _bar(icon: String, label: String, v: float, col: Color) -> Control:
	var h := CUI.hbox(6)
	h.add_child(UiArt.icon(icon, 13))
	var l := CUI.txt(label, 9, C.txt)
	l.custom_minimum_size = Vector2(74, 0)
	h.add_child(l)
	var b := CUI.bar(clampf(v, 0, 1), col, 8)
	b.ticks = 10
	h.add_child(b)
	var p := CUI.txt("%d%%" % roundi(v * 100), 10, col, true)
	p.custom_minimum_size = Vector2(34, 0)
	p.set("horizontal_alignment", HORIZONTAL_ALIGNMENT_RIGHT)
	h.add_child(p)
	return CUI.pad(h, 0, 4, 0, 0)


func _details(parent: Container) -> void:
	var sel := dest()
	if sel.is_empty():
		var none := CUI.section(parent, "eye", I18n.t("TODAY (DAY {day})", {day = gs["day"]}))
		none.add_child(CUI.txt(I18n.t("Select a location on the map."), 11, C.txt, false, true))
		return
	var rc := Style.ink(Color(sel["riskColor"]))
	var body := CUI.section(parent, Icons.id_of(sel["icon"]), t_dest_name(sel["name"]), rc,
		CUI.txt(I18n.t("RISK: {risk}", {risk = I18n.t(sel["risk"])}), 11, rc, true))
	var f := CUI.flow(16, 8)
	body.add_child(f)
	var a := CUI.vbox(0)
	a.custom_minimum_size = Vector2(230, 0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var size_word := {S = "small", M = "medium", L = "large"}
	var visits := I18n.t("visited {n}× (day {day})", {n = sel["visits"], day = sel["lastDay"]}) if int(sel["visits"]) else I18n.t("never visited")
	a.add_child(CUI.para("%s · %s" % [I18n.t("{size} area", {size = I18n.t(size_word[sel["size"]])}), visits], 9, Color(C.txt, 0.8)))
	a.add_child(CUI.pad(CUI.para(I18n.t(sel["desc"]), 10, C.txt), 0, 3, 0, 0))
	a.add_child(CUI.pad(CUI.txt(str(sel["rewards"]), 13, Color("#88ddff")), 0, 5, 0, 2))
	a.add_child(_bar("skull", I18n.t("Infestation"), float(sel["infest"]) / 1.2, Color("#e8604c")))
	a.add_child(_bar("crate", I18n.t("Loot left"), float(sel["lootLeft"]), Color("#88ddff")))
	a.add_child(CUI.pad(CUI.para(I18n.t("Travel: −{n} 🥫 per soldier", {n = sel["travel"]}) + " · " + (I18n.t("⏱ long trip (2 sorties)") if int(sel["slots"]) > 1 else I18n.t("⏱ 1 sortie")), 10, C.wrn), 0, 6, 0, 0))
	f.add_child(a)
	var t := CUI.vbox(0)
	t.custom_minimum_size = Vector2(210, 0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(CUI.txt(I18n.t("TODAY (DAY {day})", {day = gs["day"]}), 10, C.acc, true))
	var cond: Variant = sel.get("cond")
	if cond is String and DMissionExtras.MISSION_CONDS.has(cond):
		var mc: Dictionary = DMissionExtras.MISSION_CONDS[cond]
		t.add_child(CUI.pad(CUI.txt("%s %s" % [mc["icon"], I18n.t(mc["name"])], 10, Color(mc["color"]), true, true), 0, 3, 0, 0))
		t.add_child(CUI.para(I18n.t(mc["desc"]), 9, C.txt))
	else:
		t.add_child(CUI.pad(CUI.txt(I18n.t("No special conditions."), 9, Color(C.txt, 0.8)), 0, 3, 0, 0))
	var side: Variant = sel.get("side")
	if side is String and DMissionExtras.SIDE_OBJ.has(side):
		var so: Dictionary = DMissionExtras.SIDE_OBJ[side]
		var sr := Rich.make(10, CUI.GOLD, false, true).add("%s %s %s" % [I18n.t("★ SIDE:"), so["icon"], I18n.t(so["name"])], null, true).add(" " + I18n.t(so["reward"]))
		sr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_child(CUI.pad(sr, 0, 5, 0, 0))
		t.add_child(CUI.para(I18n.t(so["desc"]), 9, C.txt))
	for j: Dictionary in Quests.ensure_quests(gs)["active"]:
		if j.get("loc") != sel["locId"]:
			continue
		t.add_child(CUI.pad(CUI.txt(I18n.t("📋 JOB: {title}", {title = I18n.t(j["title"])}), 10, CUI.GOLD, true, true), 0, 5, 0, 0))
		var what := ""
		match j.get("kind"):
			"fetch": what = I18n.t("Recover the {item} (upper floor of a building).", {item = I18n.t(j["item"])})
			"rescue": what = I18n.t("Find {person} and walk them back to the van.", {person = I18n.t(j["person"])})
			_: what = I18n.t("Clear it out: infestation below {pct}%.", {pct = roundi(float(j.get("below", 0)) * 100)})
		t.add_child(CUI.para(what, 9, C.txt))
	t.add_child(CUI.pad(CUI.para(I18n.t("Explore the street and its buildings, loot what you can and walk back to the van to leave. What you take stays taken."), 9, Color(C.txt, 0.75)), 0, 6, 0, 0))
	f.add_child(t)


func _loadout(parent: Container) -> void:
	var parts := I18n.t("LOADOUT — magazines per soldier").split(" — ", true, 1)
	var v := CUI.section(parent, "mags", parts[0], Color("#a8b4bc"))
	if parts.size() > 1:
		v.add_child(CUI.pad(CUI.txt(parts[1], 10, C.txt), 0, 0, 0, 6))
	var row := CUI.grid(2, 5)
	for n: int in [1, 2, 3, 4]:
		var on := mags == n
		var mb := CUI.btn(I18n.t("{n} MAGS", {n = n}) if n > 1 else I18n.t("{n} MAG", {n = n}), Color("#2c5a1c") if on else Color("#141a11"), Color("#a8e070") if on else Color("#3a4a34"), 11, 6, 6, true, Color.WHITE if on else C.txt)
		mb.name = "Mags_%d" % n
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.pressed.connect(func() -> void:
			mags = n
			rebuild())
		row.add_child(mb)
	v.add_child(row)
	var cost := Command.sortie_ammo_cost(gs, picked, mags)
	var r: Dictionary = gs["resources"]
	var covered := int(cost["ammo"]) <= int(r.get("ammo", 0)) and int(cost["sniperAmmo"]) <= int(r.get("sniperAmmo", 0))
	var tot := int(cost["ammo"]) + int(cost["sniperAmmo"])
	var line := Rich.make(10, C.txt if covered else C.dng, false, true).add(I18n.t("Stash cost:") + " ")
	if int(cost["ammo"]) > 0:
		line.add("🔫 %d%s" % [cost["ammo"], "  ·  " if int(cost["sniperAmmo"]) > 0 else ""], null, true)
	if int(cost["sniperAmmo"]) > 0:
		line.add("🎯 %d" % cost["sniperAmmo"], null, true)
	if tot == 0:
		line.add(I18n.t("(pick a party first)"), null, null, 0, false, 0.75)
	if not covered and tot > 0:
		line.add("   " + I18n.t("⚠ stash short — soldiers will go in light"))
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(CUI.pad(line, 0, 8, 0, 0))
	if not can_wait(dest()):
		return
	v.add_child(CUI.pad(CUI.txt(I18n.t("DEPARTURE"), 10, C.acc, true), 0, 10, 0, 5))
	var when := CUI.grid(2, 5)
	for n: bool in [false, true]:
		var on := night == n
		var b := CUI.btn(I18n.t("🌙 AT NIGHT") if n else I18n.t("RIGHT AWAY"), Color("#1d2c52") if on and n else Color("#2c5a1c") if on else Color("#141a11"), Color("#8aa8f0") if on and n else Color("#a8e070") if on else Color("#3a4a34"), 11, 6, 6, true, Color.WHITE if on else C.txt)
		b.name = "Night" if n else "Now"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			night = n
			rebuild())
		when.add_child(b)
	v.add_child(when)
	v.add_child(CUI.pad(CUI.para(I18n.t("In the dark the dead wake later and loot is worth +25%, but there are 25% more of them and many run. The squad sets out sneaking.") if night else I18n.t("Press X in the street to sneak: the sleeping dead see little, and a blade from behind makes no noise."), 9, C.txt), 0, 5, 0, 0))


# ── Result ─────────────────────────────────────────────────────────

func _result() -> void:
	var res := result
	var outcome: String = res.get("outcome", "kia")
	var col := Color("#8fce58") if outcome == "success" else Color("#e8b830") if outcome == "injured" else CUI.BAD
	# The verdict: a stamp across the page, the place under it.
	var stamp := Plate.make("card", Color(col.lerp(Color("#0a0f08"), 0.86), 0.97), Color(col, 0.7), col, 16, 12)
	stamp.name = "Result"
	var sh := CUI.hbox(14)
	stamp.add_child(sh)
	var narrow := size.x < 600
	sh.add_child(UiArt.icon("trophy" if outcome == "success" else "medic" if outcome == "injured" else "skull", 38 if narrow else 46))
	var sv := CUI.vbox(2)
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(sv)
	sv.add_child(CUI.txt(I18n.t("✦ MISSION SUCCESS") if outcome == "success" else I18n.t("⚠ RETURNED INJURED") if outcome == "injured" else I18n.t("✖ SOLDIER LOST"), 18 if narrow else 22, col, true, true, 0.04))
	sv.add_child(CUI.txt("%s — %s" % [t_dest_name(str(res.get("destName", ""))).to_upper(), I18n.t("MISSION LOG")], 10, C.txt, false, true, 0.05))
	_box.add_child(stamp)
	var at := _place_of(str(res.get("destName", "")))
	if at >= 0:
		var band := MapBand.new(DCity.ensure_city(gs), dests, at)
		_box.add_child(Style.gap(9))
		_box.add_child(band)
	else:
		stamp.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END

	var wide := size.x >= 740
	var line: Container = CUI.hbox(9) if wide else CUI.vbox(0)
	_box.add_child(line)
	var left := CUI.vbox(0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(left)
	var rb := CUI.section(left, "clipboard", I18n.t("SORTIE REPORT"))
	rb.add_child(CUI.report_card(res.get("report"), "", res.get("record"), true))
	var right := CUI.vbox(0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var reward: Dictionary = res.get("reward", {}) if res.get("reward") is Dictionary else {}
	var special := ["foodCost", "returnedAmmo", "lootLost", "gear", "levelUps", "left"]
	var gained := []
	for k: String in reward:
		if not special.has(k):
			gained.append(k)
	var got := CUI.vbox(5)
	if gained.size():
		got.add_child(CUI.txt(I18n.t("Recovered:"), 10, C.acc, true))
		var tiles := CUI.flow(6)
		for k: String in gained:
			tiles.add_child(_loot_tile(k, reward[k]))
		got.add_child(tiles)
	if reward.get("gear") is Array and (reward["gear"] as Array).size():
		var names := (reward["gear"] as Array).map(func(g: Variant) -> String: return I18n.t(str(g)))
		got.add_child(_say("pistol", Rich.make(11, CUI.GOLD, false, true).add(CUI.bare(I18n.t("🔫 To the armory:")) + " ").add(", ".join(names), null, true)))
	if reward.get("levelUps") is Array and (reward["levelUps"] as Array).size():
		got.add_child(_say("star", Rich.make(11, CUI.GOLD, false, true).add(I18n.t("★ Level up:") + " ").add(" · ".join(reward["levelUps"]), null, true)))
	if reward.get("lootLost") is Dictionary:
		var parts := []
		for k: String in reward["lootLost"]:
			parts.append("%s %s" % [I18n.t(k), Report.num(reward["lootLost"][k])])
		got.add_child(_say("crate", Rich.make(11, C.dng, false, true).add(I18n.t("Nobody made it back — the loot is lost:") + " " + " · ".join(parts))))
	if reward.get("left") is Dictionary:
		var over := (reward["left"] as Dictionary).keys().map(func(k: String) -> String: return "%s %s" % [I18n.t(k), Report.num(reward["left"][k])])
		got.add_child(_say("crate", Rich.make(10, C.wrn, false, true).add(I18n.t("No room for it in the store:") + " " + " · ".join(over))))
	if int(reward.get("returnedAmmo", 0)) > 0:
		got.add_child(_say("mags", Rich.make(10, C.txt, false, true).add(I18n.t("Unused magazines back in the stash: +{n} rounds", {n = reward["returnedAmmo"]}))))
	if int(reward.get("foodCost", 0)) > 0:
		got.add_child(_say("can", Rich.make(10, C.wrn, false, true).add(I18n.t("Eaten on the road: −{n} 🥫", {n = reward["foodCost"]}))))
	if got.get_child_count() > 0:
		CUI.section(right, "crate", I18n.t("📦 RESOURCES").substr(I18n.t("📦 RESOURCES").find(" ") + 1), Color("#d8a848")).add_child(got)
	else:
		got.free()

	var news := CUI.vbox(7)
	var cp: Variant = res.get("compact")
	if cp is Dictionary:
		news.add_child(_say("flag", Rich.make(12, CUI.GOLD if cp.get("fallen", false) else C.dng, false, true).add(I18n.t(cp["line"]))))
	for q: Dictionary in res.get("quests", []) if res.get("quests") is Array else []:
		var qb := CUI.vbox(1)
		var qr := Rich.make(11, CUI.GOLD, false, true).add(I18n.t("JOB DONE — {title}", {title = q["title"]}), null, true)
		if q.get("reward"):
			qr.add(" · " + str(q["reward"]))
		if q.get("unlock"):
			qr.add(" · " + I18n.t("🏗 {name} unlocked", {name = q["unlock"]}))
		qb.add_child(qr)
		qb.add_child(Rich.make(11, C.txt, false, true).add("“%s”" % q["line"], null, null, 0, true))
		news.add_child(_say("clipboard", qb))
	var disc: Variant = res.get("discovered")
	if disc is Array and (disc as Array).size():
		var names := (disc as Array).map(func(n: Variant) -> String: return I18n.t(str(n)))
		news.add_child(_say("pin", Rich.make(11, CUI.GOLD, false, true).add(CUI.bare(I18n.t("📍 Scouted new locations:")) + " ").add(", ".join(names), null, true)))
	var rec: Variant = res.get("recruit")
	if rec is Dictionary:
		news.add_child(_say("bust", Rich.make(11, CUI.CIV, false, true).add(str(rec["name"]), null, true).add(" " + I18n.t("rescued — reporting for duty ({weapon})", {weapon = rec["weapon"]}))))
	if news.get_child_count() > 0:
		var p := Plate.make("card", Plate.DEEP, Plate.LINE, CUI.GOLD, 10, 9)
		p.add_child(news)
		right.add_child(CUI.pad(p, 0, 9, 0, 0))
	else:
		news.free()
	if right.get_child_count() > 0:
		if wide:
			for col_box: Control in [left, right]:
				(col_box.get_child(-1) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
		line.add_child(right)
	else:
		right.free()


## The destination called `place` (a taken compound is now its ruins),
## or -1.
func _place_of(place: String) -> int:
	for i in dests.size():
		var n := str(dests[i]["name"])
		if place != "" and (n.begins_with(place) or place.begins_with(n)):
			return i
	return -1


## A line of the report behind its icon.
static func _say(icon: String, c: Control) -> Control:
	var h := CUI.hbox(8)
	var i := UiArt.icon(icon, 18)
	i.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(i)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	return h


## What came back of one kind: icon, amount, name.
static func _loot_tile(k: String, n: Variant) -> Control:
	var icon: String = {food = "can", ammo = "gun", sniperAmmo = "target", turretAmmo = "belt", medicine = "pills", materials = "wrench"}.get(k, Icons.id_of(str(DExpeditions.objIcons.get(k, ""))))
	var p := Plate.make("card", Color("#16240f"), Color("#4c7038"), Color.TRANSPARENT, 9, 5)
	var h := CUI.hbox(7)
	p.add_child(h)
	if icon != "" and Icons.has(icon):
		h.add_child(UiArt.icon(icon, 24))
	var v := CUI.vbox(-1)
	v.add_child(CUI.txt("+%s" % Report.num(n), 15, Color("#b4ec80"), true))
	v.add_child(CUI.txt(I18n.t(k), 9, C.txt))
	h.add_child(v)
	return p
