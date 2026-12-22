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
var vol_note: Dictionary = {}
var result: Dictionary = {}
var dests: Array = []

var _scroll: ScrollContainer
var _box: VBoxContainer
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
	var p := CUI.page(self, 820)
	_scroll = p[0]
	_box = p[1]
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: rebuild())
	get_viewport().size_changed.connect(rebuild)
	Prewarm.queue_siege(gs)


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
		launch_requested.emit(picked.duplicate(), dest(), mags)


# ── Page ───────────────────────────────────────────────────────────

func build() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var B := DDifficulty.BALANCE
	var sortie_day := Quests.sortie_day(gs)
	var left := Quests.sorties_left_today(gs)
	var small := size.x < 600
	var h: Container = CUI.flow(8) if small else CUI.hbox(8)
	var hl := CUI.vbox(0)
	hl.add_child(CUI.h1(I18n.t("🗺 EXPEDITION")))
	var sub := I18n.t("DAY {day} — {left}/{max} sorties left before nightfall", {day = gs["day"], left = left, max = DQuests.sorties_per_day(gs)}) if sortie_day else I18n.t("DAY {day} — no sorties today", {day = gs["day"]})
	hl.add_child(CUI.pad(CUI.txt(sub, 10, Color(C.txt, 0.5)), 0, 3, 0, 0))
	h.add_child(hl)
	if not small:
		h.add_child(CUI.spacer())
	h.add_child(CUI.txt(I18n.t("WAVE {n}/{max}", {n = gs["wave"], max = B["maxWaves"]}), 20, C.dng, true))
	_box.add_child(h)
	_box.add_child(CUI.hr())
	if result.is_empty():
		_picker()
	else:
		_result()
	_box.add_child(CUI.hr())
	var row := CUI.flow(6)
	var back := CUI.btn(I18n.t("← BACK TO COMMAND"))
	back.name = "Back"
	back.pressed.connect(func() -> void: back_requested.emit())
	row.add_child(back)
	var dep := CUI.btn(I18n.t("⚔ DEPLOY"), Color("#1a1a3e"), Color("#4444aa"))
	dep.name = "Deploy"
	dep.pressed.connect(func() -> void: deploy_requested.emit())
	row.add_child(dep)
	_box.add_child(row)
	CUI.reflow(_box, size.x)


func _picker() -> void:
	var B := DDifficulty.BALANCE
	var sortie_day := Quests.sortie_day(gs)
	var left := Quests.sorties_left_today(gs)
	_box.add_child(CUI.pad(CUI.txt(I18n.t("CHOOSE PARTY (max {n})", {n = B["maxExpeditionParty"]}), 12, C.acc, true, false, 0.05), 0, 0, 0, 7))
	var row := CUI.flow()
	var sols: Array = gs["soldiers"]
	for i in sols.size():
		var s: Dictionary = sols[i]
		if s["state"] == "dead":
			continue
		row.add_child(_party_card(s, i))
	_box.add_child(CUI.pad(row, 0, 0, 0, 5))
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
		var t := CUI.para(I18n.t("Fewer than {n} men fit for a sortie: the civilians in the squad can be asked to go out.", {n = B["volunteerMinAble"]}), 9, Color(C.txt, 0.7), 300)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vr.add_child(t)
		_box.add_child(CUI.pad(vr, 0, 6, 0, 0))
	if not vol_note.is_empty():
		var vn := CUI.vbox(0)
		if (vol_note["yes"] as Array).size():
			vn.add_child(CUI.txt(I18n.t("Stepped up: {names}", {names = ", ".join(vol_note["yes"])}), 10, C.acc))
		if (vol_note["no"] as Array).size():
			vn.add_child(CUI.txt(I18n.t("Refused: {names}", {names = ", ".join(vol_note["no"])}), 10, C.wrn))
		if (vol_note["yes"] as Array).is_empty():
			vn.add_child(CUI.txt(I18n.t("Nobody volunteered today."), 10, C.dng))
		_box.add_child(CUI.pad(vn, 0, 4, 0, 0))
	_box.add_child(CUI.h2(I18n.t("CHOOSE DESTINATION")))
	var q := Quests.ensure_quests(gs)
	var map := CityMap.new(DCity.ensure_city(gs), dests, dest_idx, q["active"])
	map.name = "CityMap"
	map.picked.connect(func(i: int) -> void:
		dest_idx = i
		rebuild())
	var mb := CUI.box(Color.TRANSPARENT, C.uib, 0, 0)
	mb.add_child(map)
	_box.add_child(mb)
	_box.add_child(_legend())
	_box.add_child(_details())
	var d := dest()
	if not d.is_empty() and d["locId"] == "compound":
		_box.add_child(CUI.compact_panel(gs, false, func() -> void:
			Game.save_game()
			dests = DCity.city_dests(gs)
			rebuild()))
	_box.add_child(_loadout())
	var lr := CUI.flow(8)
	var label := I18n.t("⚔ ASSAULT THE COMPOUND") if not d.is_empty() and d.get("faction", false) else I18n.t("🎮 LAUNCH SORTIE")
	var go := CUI.btn(label, Color("#1a3a18"))
	go.name = "Launch"
	CUI.able(go, can_launch())
	go.pressed.connect(launch)
	lr.add_child(go)
	var rations_ok := int(gs["resources"].get("food", 0)) >= rations_need()
	if sortie_day and rations_ok and left < slots_need():
		lr.add_child(_mid(CUI.txt(I18n.t("Too far for the sorties left today: this trip takes {n}", {n = slots_need()}), 10, C.dng)))
	if not rations_ok:
		lr.add_child(_mid(CUI.txt(I18n.t("Not enough food for the trip: need {n} 🥫", {n = rations_need()}), 10, C.dng)))
	_box.add_child(CUI.pad(lr, 0, 10, 0, 0))
	var help := Rich.make(9, Color(C.txt, 0.5), false, true)
	help.add(I18n.t("You control the first picked soldier; the others follow as AI (auto-shoot in range, knife on dry mag). Lead death = mission failed — but a surviving follower takes point. When a soldier burns through every magazine they holster the firearm and switch to a knife."))
	var note := CommandScreen.next_sortie_note(gs)
	if not sortie_day:
		help.nl().add(I18n.t("NO SORTIES TODAY"), C.dng, true).add(": " + note)
	elif left <= 0:
		help.nl().add(I18n.t("NIGHTFALL"), C.dng, true).add(": " + I18n.t("no more sorties today.") + " " + note)
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_child(CUI.pad(help, 0, 8, 0, 0))


static func _mid(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _party_card(s: Dictionary, i: int) -> Control:
	if not Volunteers.sortie_ready(s):
		var c := CUI.card(Color("#2a2a26"))
		c.modulate.a = 0.4
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
		c.tooltip_text = I18n.t("Civilians are not sent on sorties. Ask for volunteers when the fort is short of men.")
		var v := CUI.vbox(0)
		v.add_child(_face_row(s, CUI.CIV))
		v.add_child(CUI.txt(I18n.t("civilian — to evacuate"), 9, CUI.CIV))
		c.add_child(v)
		return c
	var on := picked.has(i)
	var r := CUI.vbox(0)
	r.add_child(_face_row(s, C.acc))
	var hf := float(s["hp"])
	var hp := Rich.make(9, C.acc if hf > 60 else C.wrn if hf > 30 else C.dng).add("%sHP" % Report.num(roundf(hf)))
	if s.get("volunteer", false):
		hp.add(" " + I18n.t("· volunteer"), CUI.CIV)
	r.add_child(hp)
	var b := RichButton.new(r, HORIZONTAL_ALIGNMENT_LEFT)
	b.name = "Pick_%d" % i
	CUI.style_button(b, CUI.CARD_BG, C.acc if on else C.uib, C.txt, 9, false, 11, 7)
	b.min_width = 110
	b.content.modulate.a = 1.0 if on else 0.7
	b.pressed.connect(toggle_soldier.bind(i))
	if on:
		var badge := Label.new()
		badge.text = str(picked.find(i) + 1)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_override("font", Style.bold())
		badge.add_theme_font_size_override("font_size", 9)
		badge.add_theme_color_override("font_color", Color("#061006"))
		badge.add_theme_stylebox_override("normal", Style.box(C.acc, Color.TRANSPARENT, 0, 0, 0, 7))
		badge.size = Vector2(14, 14)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		b.resized.connect(func() -> void: badge.position = Vector2(b.size.x - 20, 4))
	return b


func _face_row(s: Dictionary, col: Color) -> Control:
	var h := CUI.hbox(6)
	h.add_child(Face.new({soldier = s}, 26))
	var v := CUI.vbox(0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(CUI.txt(str(s["name"]), 11, col, true))
	v.add_child(CUI.txt(I18n.t(DWeapons.WPN[s["weapon"]]["name"]), 9, C.txt))
	h.add_child(v)
	return h


func _legend() -> Control:
	var f := CUI.flow(12, 2)
	var dim := CUI.rgba(184, 204, 170, 0.7)
	f.add_child(CUI.txt(I18n.t("● ring = risk"), 8, dim))
	f.add_child(CUI.txt(I18n.t("◉ red halo = infestation"), 8, Color("#dd5544")))
	f.add_child(CUI.txt(I18n.t("▬ blue bar = loot left"), 8, Color("#88ddff")))
	f.add_child(CUI.txt(I18n.t("? = unexplored (scout nearby to reveal)"), 8, dim))
	return CUI.pad(f, 0, 3, 0, 0)


static func t_dest_name(n: String) -> String:
	if n.ends_with(" (ruins)"):
		return I18n.t("{name} (ruins)", {name = I18n.t(n.trim_suffix(" (ruins)"))})
	return I18n.t(n)


func _bar(label: String, v: float, col: Color) -> Control:
	var h := CUI.hbox(6)
	var l := CUI.txt(label, 9, Color(C.txt, 0.8))
	l.custom_minimum_size = Vector2(74, 0)
	h.add_child(l)
	h.add_child(CUI.bar(clampf(v, 0, 1), col, 6, 0, Color("#141612"), C.uib))
	var p := CUI.txt("%d%%" % roundi(v * 100), 9, C.txt)
	p.custom_minimum_size = Vector2(30, 0)
	p.set("horizontal_alignment", HORIZONTAL_ALIGNMENT_RIGHT)
	h.add_child(p)
	return CUI.pad(h, 0, 3, 0, 0)


func _details() -> Control:
	var sel := dest()
	if sel.is_empty():
		return CUI.pad(CUI.txt(I18n.t("Select a location on the map."), 10, CUI.rgba(184, 204, 170, 0.6)), 0, 6, 0, 0)
	var rc := Color(sel["riskColor"])
	var b := CUI.box(CUI.rgba(8, 16, 8, 0.85), rc, 12, 8)
	var f := CUI.flow(14)
	b.add_child(f)
	var a := CUI.vbox(0)
	a.custom_minimum_size = Vector2(240, 0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_child(CUI.txt("%s %s" % [sel["icon"], t_dest_name(sel["name"])], 12, C.acc, true))
	var size_word := {S = "small", M = "medium", L = "large"}
	var visits := I18n.t("visited {n}× (day {day})", {n = sel["visits"], day = sel["lastDay"]}) if int(sel["visits"]) else I18n.t("never visited")
	a.add_child(CUI.pad(CUI.para("%s · %s · %s" % [I18n.t("RISK: {risk}", {risk = I18n.t(sel["risk"])}), I18n.t("{size} area", {size = I18n.t(size_word[sel["size"]])}), visits], 9, rc), 0, 2, 0, 0))
	var desc := CUI.para(I18n.t(sel["desc"]), 9, C.txt)
	a.add_child(CUI.pad(desc, 0, 4, 0, 0))
	a.add_child(CUI.pad(CUI.txt(str(sel["rewards"]), 9, Color("#88ddff")), 0, 3, 0, 0))
	a.add_child(_bar(I18n.t("Infestation"), float(sel["infest"]) / 1.2, Color("#cc4433")))
	a.add_child(_bar(I18n.t("Loot left"), float(sel["lootLeft"]), Color("#88ddff")))
	a.add_child(CUI.pad(CUI.para(I18n.t("Travel: −{n} 🥫 per soldier", {n = sel["travel"]}) + " · " + (I18n.t("⏱ long trip (2 sorties)") if int(sel["slots"]) > 1 else I18n.t("⏱ 1 sortie")), 9, C.wrn), 0, 4, 0, 0))
	f.add_child(a)
	var t := CUI.vbox(0)
	t.custom_minimum_size = Vector2(220, 0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(CUI.txt(I18n.t("TODAY (DAY {day})", {day = gs["day"]}), 9, CUI.rgba(184, 204, 170, 0.6)))
	var cond: Variant = sel.get("cond")
	if cond is String and DMissionExtras.MISSION_CONDS.has(cond):
		var mc: Dictionary = DMissionExtras.MISSION_CONDS[cond]
		t.add_child(CUI.pad(CUI.txt("%s %s" % [mc["icon"], I18n.t(mc["name"])], 9, Color(mc["color"]), true), 0, 3, 0, 0))
		t.add_child(CUI.para(I18n.t(mc["desc"]), 9, Color(C.txt, 0.85)))
	else:
		t.add_child(CUI.pad(CUI.txt(I18n.t("No special conditions."), 9, Color(C.txt, 0.6)), 0, 3, 0, 0))
	var side: Variant = sel.get("side")
	if side is String and DMissionExtras.SIDE_OBJ.has(side):
		var so: Dictionary = DMissionExtras.SIDE_OBJ[side]
		var sr := Rich.make(9, CUI.GOLD, false, true).add("%s %s %s" % [I18n.t("★ SIDE:"), so["icon"], I18n.t(so["name"])], null, true).add(" " + I18n.t(so["reward"]))
		sr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_child(CUI.pad(sr, 0, 5, 0, 0))
		t.add_child(CUI.para(I18n.t(so["desc"]), 9, Color(C.txt, 0.85)))
	for j: Dictionary in Quests.ensure_quests(gs)["active"]:
		if j.get("loc") != sel["locId"]:
			continue
		t.add_child(CUI.pad(CUI.txt(I18n.t("📋 JOB: {title}", {title = I18n.t(j["title"])}), 9, CUI.GOLD, true), 0, 5, 0, 0))
		var what := ""
		match j.get("kind"):
			"fetch": what = I18n.t("Recover the {item} (upper floor of a building).", {item = I18n.t(j["item"])})
			"rescue": what = I18n.t("Find {person} and walk them back to the van.", {person = I18n.t(j["person"])})
			_: what = I18n.t("Clear it out: infestation below {pct}%.", {pct = roundi(float(j.get("below", 0)) * 100)})
		t.add_child(CUI.para(what, 9, Color(C.txt, 0.85)))
	t.add_child(CUI.pad(CUI.para(I18n.t("Explore the street and its buildings, loot what you can and walk back to the van to leave. What you take stays taken."), 9, CUI.rgba(184, 204, 170, 0.6)), 0, 6, 0, 0))
	f.add_child(t)
	return CUI.pad(b, 0, 6, 0, 0)


func _loadout() -> Control:
	var b := CUI.box(CUI.rgba(8, 16, 8, 0.7), C.uib, 12, 8)
	var v := CUI.vbox(0)
	b.add_child(v)
	v.add_child(CUI.pad(CUI.txt(I18n.t("LOADOUT — magazines per soldier"), 11, C.txt, false, false, 0.04), 0, 0, 0, 6))
	var row := CUI.flow(5)
	for n: int in [1, 2, 3, 4]:
		var on := mags == n
		var mb := CUI.btn(I18n.t("{n} MAGS", {n = n}) if n > 1 else I18n.t("{n} MAG", {n = n}), Color("#225522") if on else Color("#1a1a18"), Color("#44aa44") if on else Color("#3a3a36"), 11, 14, 4)
		mb.name = "Mags_%d" % n
		mb.pressed.connect(func() -> void:
			mags = n
			rebuild())
		row.add_child(mb)
	v.add_child(row)
	var cost := Command.sortie_ammo_cost(gs, picked, mags)
	var r: Dictionary = gs["resources"]
	var covered := int(cost["ammo"]) <= int(r.get("ammo", 0)) and int(cost["sniperAmmo"]) <= int(r.get("sniperAmmo", 0))
	var tot := int(cost["ammo"]) + int(cost["sniperAmmo"])
	var line := Rich.make(9, Color(C.txt if covered else C.dng, 0.9), false, true).add(I18n.t("Stash cost:") + " ")
	if int(cost["ammo"]) > 0:
		line.add("🔫 %d%s" % [cost["ammo"], "  ·  " if int(cost["sniperAmmo"]) > 0 else ""])
	if int(cost["sniperAmmo"]) > 0:
		line.add("🎯 %d" % cost["sniperAmmo"])
	if tot == 0:
		line.add(I18n.t("(pick a party first)"), null, null, 0, false, 0.5)
	if not covered and tot > 0:
		line.add("   " + I18n.t("⚠ stash short — soldiers will go in light"))
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(CUI.pad(line, 0, 6, 0, 0))
	return CUI.pad(b, 0, 10, 0, 0)


# ── Result ─────────────────────────────────────────────────────────

func _result() -> void:
	var res := result
	var log := CUI.box(CUI.rgba(4, 12, 4, 0.9), C.uib, 16, 14)
	var lv := CUI.vbox(0)
	lv.custom_minimum_size = Vector2(0, 30)
	log.add_child(lv)
	lv.add_child(CUI.txt("%s — %s" % [t_dest_name(str(res.get("destName", ""))).to_upper(), I18n.t("MISSION LOG")], 10, Color(C.txt, 0.5), false, false, 0.05))
	_box.add_child(log)
	var outcome: String = res.get("outcome", "kia")
	var col := C.acc if outcome == "success" else C.wrn if outcome == "injured" else C.dng
	var bg := CUI.rgba(10, 40, 10, 0.9) if outcome == "success" else CUI.rgba(50, 35, 8, 0.9) if outcome == "injured" else CUI.rgba(50, 8, 8, 0.9)
	var b := CUI.box(bg, col, 14, 10)
	b.name = "Result"
	var v := CUI.vbox(0)
	b.add_child(v)
	v.add_child(CUI.txt(I18n.t("✦ MISSION SUCCESS") if outcome == "success" else I18n.t("⚠ RETURNED INJURED") if outcome == "injured" else I18n.t("✖ SOLDIER LOST"), 13, col, true))
	v.add_child(CUI.report_card(res.get("report"), I18n.t("SORTIE REPORT"), res.get("record")))
	var reward: Dictionary = res.get("reward", {}) if res.get("reward") is Dictionary else {}
	var special := ["foodCost", "returnedAmmo", "lootLost", "gear", "levelUps"]
	var gained := []
	for k: String in reward:
		if not special.has(k):
			gained.append("%s +%s" % [I18n.t(k), Report.num(reward[k])])
	if gained.size():
		v.add_child(CUI.pad(CUI.para(I18n.t("Recovered:") + " " + "  ·  ".join(gained), 11, C.acc), 0, 5, 0, 0))
	if reward.get("gear") is Array and (reward["gear"] as Array).size():
		var names := (reward["gear"] as Array).map(func(g: Variant) -> String: return I18n.t(str(g)))
		v.add_child(CUI.pad(Rich.make(11, CUI.GOLD, false, true).add(I18n.t("🔫 To the armory:") + " ").add(", ".join(names), null, true), 0, 3, 0, 0))
	if reward.get("levelUps") is Array and (reward["levelUps"] as Array).size():
		v.add_child(CUI.pad(CUI.para(I18n.t("★ Level up:") + " " + " · ".join(reward["levelUps"]), 11, CUI.GOLD), 0, 3, 0, 0))
	if reward.get("lootLost") is Dictionary:
		var parts := []
		for k: String in reward["lootLost"]:
			parts.append("%s %s" % [I18n.t(k), Report.num(reward["lootLost"][k])])
		v.add_child(CUI.pad(CUI.para(I18n.t("Nobody made it back — the loot is lost:") + " " + " · ".join(parts), 11, C.dng), 0, 3, 0, 0))
	if int(reward.get("returnedAmmo", 0)) > 0:
		v.add_child(CUI.pad(CUI.para(I18n.t("Unused magazines back in the stash: +{n} rounds", {n = reward["returnedAmmo"]}), 11, C.txt), 0, 3, 0, 0))
	if int(reward.get("foodCost", 0)) > 0:
		v.add_child(CUI.pad(CUI.para(I18n.t("Eaten on the road: −{n} 🥫", {n = reward["foodCost"]}), 11, C.wrn), 0, 3, 0, 0))
	var cp: Variant = res.get("compact")
	if cp is Dictionary:
		v.add_child(CUI.pad(CUI.para("🏴 " + I18n.t(cp["line"]), 12, CUI.GOLD if cp.get("fallen", false) else C.dng), 0, 5, 0, 0))
	for q: Dictionary in res.get("quests", []) if res.get("quests") is Array else []:
		var qb := CUI.vbox(0)
		var qr := Rich.make(11, CUI.GOLD, false, true).add("📋 ").add(I18n.t("JOB DONE — {title}", {title = q["title"]}), null, true)
		if q.get("reward"):
			qr.add(" · " + str(q["reward"]))
		if q.get("unlock"):
			qr.add(" · " + I18n.t("🏗 {name} unlocked", {name = q["unlock"]}))
		qr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.add_child(qr)
		qb.add_child(Rich.make(11, Color(C.txt, 0.85), false, true).add("“%s”" % q["line"], null, null, 0, true))
		var bar := ColorRect.new()
		bar.color = CUI.GOLD
		bar.custom_minimum_size = Vector2(2, 0)
		var hb := CUI.hbox(6)
		hb.add_child(bar)
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(qb)
		v.add_child(CUI.pad(hb, 0, 5, 0, 0))
	var disc: Variant = res.get("discovered")
	if disc is Array and (disc as Array).size():
		var names := (disc as Array).map(func(n: Variant) -> String: return I18n.t(str(n)))
		v.add_child(CUI.pad(Rich.make(11, CUI.GOLD, false, true).add(I18n.t("📍 Scouted new locations:") + " ").add(", ".join(names), null, true), 0, 4, 0, 0))
	var rec: Variant = res.get("recruit")
	if rec is Dictionary:
		v.add_child(CUI.pad(Rich.make(11, CUI.CIV, false, true).add("👤 ").add(str(rec["name"]), null, true).add(" " + I18n.t("rescued — reporting for duty ({weapon})", {weapon = rec["weapon"]})), 0, 4, 0, 0))
	_box.add_child(CUI.pad(b, 0, 10, 0, 0))
