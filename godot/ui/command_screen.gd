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
var job_note: Dictionary = {}
var arm_pick: Dictionary = {}
var radio_open: bool = false

var _scroll: ScrollContainer
var _box: VBoxContainer
var _keep_scroll: int = -1
var _pending_build: bool = false
## How long the last page build took (ms; the web perf check reads it).
var build_ms: float = 0.0


func _init(state: Dictionary = {}) -> void:
	gs = state


func _ready() -> void:
	name = "Command"
	if gs.is_empty():
		gs = Game.state
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := CUI.page(self, 820)
	_scroll = p[0]
	_box = p[1]
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: rebuild())
	Settings.changed.connect(func(_k: String) -> void: rebuild())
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
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var B := DDifficulty.BALANCE
	_header()
	_banners()
	_box.add_child(CUI.hr())
	_resources()
	_squad()
	if int(gs["wave"]) >= 2:
		_survivors()
	var city := DCity.ensure_city(gs)
	if city["locs"]["compound"]["discovered"] and Faction.ensure_compact(gs)["status"] != "destroyed":
		_box.add_child(CUI.hr())
		_box.add_child(CUI.compact_panel(gs, true, changed))
	_box.add_child(CUI.radio_log(radio_open, func() -> void:
		radio_open = not radio_open
		rebuild()))
	_armory()
	if (gs.get("workbench", {}) as Dictionary).get("built", false) or (gs.get("researchLab", {}) as Dictionary).get("built", false):
		_workshop()
	_reserve()
	var turrets: Array = gs.get("turrets", [])
	if turrets.size() > 0:
		_box.add_child(CUI.h2(I18n.t("🛠 MG TURRETS ({n}/{max})", {n = turrets.size(), max = B["maxTurrets"]})))
		_box.add_child(CUI.pad(CUI.para(I18n.t("Auto-fire at the closest hostile in range ({n} px). 1 round / shot from the dedicated 🟠 MG pool.", {n = B["turretRange"]}) + " " + I18n.t("Earns +5 🟠 every wave you survive with a turret on the wall."), 9, Color(C.txt, 0.55)), 0, 0, 0, 6))
	var bars: Array = gs.get("barricades", [])
	if bars.size() > 0:
		_box.add_child(CUI.h2(I18n.t("🪵 BARRICADES ({n}/{max})", {n = bars.size(), max = B["maxBarricades"]})))
		var row := CUI.flow()
		for b: Dictionary in bars:
			var c := CUI.card(C.uib, 90)
			var v := CUI.vbox(0)
			c.add_child(v)
			v.add_child(CUI.txt(I18n.t("ALL LANES @ x{n}", {n = roundi(float(b["x"]))}), 9, C.wrn))
			v.add_child(CUI.pad(CUI.bar(float(b["hp"]) / float(b["maxHp"]), C.wrn if float(b["hp"]) > 70 else C.dng, 3), 0, 3, 0, 0))
			v.add_child(CUI.pad(CUI.lbl("%s/%s HP" % [Report.num(b["hp"]), Report.num(b["maxHp"])]), 0, 2, 0, 0))
			row.add_child(c)
		_box.add_child(CUI.pad(row, 0, 0, 0, 5))
	_box.add_child(CUI.h2(I18n.t("🏰 BASE {hp}/{max}", {hp = Report.num(gs["baseHp"]), max = Report.num(gs["baseMaxHp"])})))
	var f := float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))
	_box.add_child(CUI.pad(CUI.bar(f, C.acc if f > 0.6 else C.wrn if f > 0.3 else C.dng, 6), 0, 0, 0, 14))
	_box.add_child(CUI.hr())
	_footer()
	CUI.reflow(_box, size.x)


func _header() -> void:
	var B := DDifficulty.BALANCE
	var small := size.x < 600
	var h: Container = CUI.vbox(8) if small else CUI.hbox(8)
	var left := CUI.vbox(0)
	left.add_child(CUI.h1(I18n.t("COMMAND CENTER")))
	left.add_child(CUI.pad(CUI.txt(I18n.t("DAY {day} — Wave {n}/{max} incoming", {day = gs["day"], n = gs["wave"], max = B["maxWaves"]}), 10, Color(C.txt, 0.5)), 0, 3, 0, 0))
	var sortie_day := Quests.sortie_day(gs)
	var line := I18n.t("🗺 SORTIE DAY — {left}/{max} sorties", {left = Quests.sorties_left_today(gs), max = DQuests.sorties_per_day(gs)}) if sortie_day else "🏠 " + next_sortie_note(gs)
	left.add_child(CUI.pad(CUI.txt(line, 10, C.acc if sortie_day else Color("#88aacc")), 0, 2, 0, 0))
	h.add_child(left)
	if not small:
		h.add_child(CUI.spacer())
	var right := CUI.vbox(5)
	var w := CUI.txt(I18n.t("WAVE {n}/{max}", {n = gs["wave"], max = B["maxWaves"]}), 20, C.dng, true)
	w.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if small else Control.SIZE_SHRINK_END
	right.add_child(w)
	var ctl: Container = CUI.flow(6) if small else CUI.hbox(6)
	ctl.size_flags_horizontal = Control.SIZE_FILL if small else Control.SIZE_SHRINK_END
	ctl.add_child(TitleScreen.lang_select(true))
	var mute := CUI.mbtn(I18n.t("🔊 SOUND") if Settings.sound else I18n.t("🔇 MUTED"))
	mute.name = "Mute"
	mute.pressed.connect(func() -> void: Settings.set_sound(not Settings.sound))
	ctl.add_child(mute)
	var mus := CUI.mbtn(I18n.t("🎵 MUSIC") if Settings.music else I18n.t("🎵 MUSIC OFF"))
	mus.name = "Music"
	mus.tooltip_text = I18n.t("Music on / off")
	mus.content.modulate.a = 1.0 if Settings.music else 0.6
	mus.pressed.connect(func() -> void: Settings.set_music(not Settings.music))
	ctl.add_child(mus)
	var gfx := CUI.mbtn(TitleScreen.graphics_label())
	gfx.name = "Graphics"
	gfx.tooltip_text = I18n.t(TitleScreen.GRAPHICS_TIP)
	gfx.pressed.connect(func() -> void: Settings.set_graphics(Settings.next_graphics()))
	ctl.add_child(gfx)
	right.add_child(ctl)
	h.add_child(right)
	_box.add_child(h)


static func next_sortie_note(state: Dictionary) -> String:
	var nxt := DDifficulty.next_sortie_wave(int(state["wave"]))
	if nxt > int(DDifficulty.BALANCE["maxWaves"]):
		return I18n.t("No sortie days left before the final wave.")
	return I18n.t("Next sortie window: after wave {n}.", {n = nxt - 1})


## A coloured banner: bold title line and an optional body.
func _banner(bg: Color, border: Color, title: String, title_col: Color, body: String = "", title_size: int = 13, body_size: int = 10) -> Control:
	var b := CUI.box(bg, border, 14, 10)
	var v := CUI.vbox(0)
	b.add_child(v)
	v.add_child(CUI.txt(title, title_size, title_col, true, true, 0.05))
	if body != "":
		v.add_child(CUI.pad(CUI.para(body, body_size, C.txt), 0, 4, 0, 0))
	return CUI.pad(b, 0, 8, 0, 0)


## A one-line strip (padding 6px 14px): rich content.
func _strip(bg: Color, border: Color, r: Rich, top: float = 8) -> Control:
	var b := CUI.box(bg, border, 14, 6)
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(r)
	return CUI.pad(b, 0, top, 0, 0)


func _banners() -> void:
	var B := DDifficulty.BALANCE
	var wave := int(gs["wave"])
	if DHumans.is_human_wave_number(wave):
		_box.add_child(_banner(CUI.rgba(80, 20, 20, 0.92), C.dng, I18n.t("⚠ HOSTILE HUMANS APPROACHING — WAVE {n}", {n = wave}), C.dng,
			I18n.t("Survivor gangs spotted in the perimeter. Knifemen rush the wall; gunmen open fire from a distance. They drop ammo when killed.")))
	var mod: Variant = Siege.ensure_next_wave_mod(gs)
	var intel := Siege.wave_intel(wave, mod)
	var r := Rich.make(10, C.txt)
	r.add(I18n.t("🛰 INTEL — WAVE {n}", {n = wave}), C.acc, true)
	for p: Array in intel["parts"]:
		if int(p[0]) > 0:
			r.add("   ").add(str(p[0]), C.wrn if p[1] == "tanks" or p[1] == "gunmen" else C.acc, true).add(" " + I18n.t(p[1]))
	if wave == int(B["maxWaves"]):
		r.add("   " + I18n.t("· mega-wave ×{n}", {n = B["megaWaveMultiplier"]}), C.dng)
	if intel.get("boss", "") is String and intel.get("boss", "") != "":
		r.add("   " + I18n.t("☠ BOSS: {name}", {name = I18n.t(intel["boss"])}), Color("#ff5533"), true)
	_box.add_child(_strip(CUI.rgba(14, 22, 12, 0.85), C.uib, r))
	if DFaction.raid_due(gs):
		var rr := Rich.make(10, Color("#ffcc88")).add("🏴 ").add(I18n.t("NORTHGATE COMPACT RAID"), null, true).add(" " + I18n.t("— their soldiers attack the wall instead of the dead this wave. Assault their compound to end it."))
		_box.add_child(_strip(CUI.rgba(40, 14, 8, 0.92), Color("#d8b060"), rr, 4))
	if mod is String and DWaveMods.WAVE_MODS.has(mod):
		var md: Dictionary = DWaveMods.WAVE_MODS[mod]
		var mr := Rich.make(10, C.txt).add("%s %s" % [md["icon"], I18n.t("CONDITION: {name}", {name = I18n.t(md["name"])})], Color(md["color"]), true)
		mr.add("  " + I18n.t(md["desc"]), null, null, 0, false, 0.85)
		_box.add_child(_strip(CUI.rgba(24, 22, 14, 0.9), Color(md["color"]), mr, 4))
	var drop: Variant = gs.get("lastSupplyDrop")
	if drop is Dictionary and int(drop["wave"]) == wave:
		var b := CUI.box(CUI.rgba(20, 60, 40, 0.92), Color("#44aa66"), 14, 10)
		var v := CUI.vbox(0)
		b.add_child(v)
		v.add_child(CUI.txt(I18n.t("📦 SUPPLY DROP RECEIVED — DAY {day}", {day = gs["day"]}), 13, Color("#88ee99"), true, true, 0.05))
		var dr := Rich.make(11, C.txt, false, true).add(I18n.t("Central Command parachuted a crate to your perimeter:") + " ")
		var keys: Array = (drop["breakdown"] as Dictionary).keys()
		for i in keys.size():
			var k: String = keys[i]
			dr.add("+%s %s%s" % [Report.num(drop["breakdown"][k]), Command.RES_ICON.get(k, "?"), "  " if i < keys.size() - 1 else ""], Color("#88ee99"), true)
		v.add_child(CUI.pad(dr, 0, 4, 0, 0))
		_box.add_child(CUI.pad(b, 0, 8, 0, 0))
	var conv: Variant = gs.get("lastConvoy")
	if conv is Dictionary and int(conv["wave"]) == wave:
		var cr := Rich.make(10, C.txt).add(I18n.t("🚚 COMMAND CONVOY"), Color("#88bbee"), true, 0, false).add("  " + I18n.t("No sorties today: Command sent a truck."), null, null, 0, false, 0.85)
		for k: String in conv["breakdown"]:
			cr.add("  +%s %s" % [Report.num(conv["breakdown"][k]), "🔫" if k == "ammo" else "🥫" if k == "food" else "🔧"], Color("#88bbee"), true)
		_box.add_child(_strip(CUI.rgba(16, 30, 44, 0.9), Color("#4a7aa0"), cr))
	if wave == int(B["maxWaves"]):
		_box.add_child(_banner(CUI.rgba(30, 20, 80, 0.92), Color("#5a7acc"), I18n.t("★ EXTRACTION DAY — FINAL WAVE"), Color("#88aaff"),
			I18n.t("Central Command needs the vaccine sample out. Hold the wall through one last assault — the convoy is on standby.")))
	var food: Variant = gs.get("lastFoodReport")
	if food is Dictionary and int(food.get("hungry", 0)) > 0:
		var n := int(food["hungry"])
		var body := I18n.t("{n} person went hungry and lost {dmg} HP." if n == 1 else "{n} people went hungry and lost {dmg} HP.", {n = n, dmg = Report.num(food["dmg"])})
		body += " " + I18n.t("Every soldier (active + reserve) eats {n} food per day.", {n = B["foodPerPersonPerDay"]})
		_box.add_child(_banner(CUI.rgba(80, 40, 20, 0.92), C.wrn, I18n.t("⚠ DAY {day} — RATIONS SHORT", {day = food["day"]}), C.wrn, body))
	var rep: Variant = gs.get("lastWaveReport")
	if rep is Dictionary and int(rep["wave"]) == wave - 1:
		_box.add_child(CUI.report_card(rep, I18n.t("WAVE {n} REPORT", {n = rep["wave"]}), null, true))
	if food is Dictionary and int(food.get("hungry", 0)) == 0 and int(food.get("ate", 0)) > 0:
		_box.add_child(_strip(CUI.rgba(20, 40, 20, 0.85), C.acc, Rich.make(10, C.txt).add(I18n.t("✔ Day {day}: {n} fed, rations holding.", {day = food["day"], n = food["ate"]}))))


func _resources() -> void:
	_box.add_child(CUI.pad(CUI.txt(I18n.t("📦 RESOURCES"), 12, C.acc, true, false, 0.05), 0, 0, 0, 7))
	var r: Dictionary = gs["resources"]
	var row := CUI.flow()
	for it: Array in [["🥫", "FOOD", r.get("food", 0)], ["🔫", "AMMO", r.get("ammo", 0)], ["🎯", "SNIPER", r.get("sniperAmmo", 0)],
			["🟠", "MG", r.get("turretAmmo", 0)], ["💊", "MED", r.get("medicine", 0)], ["🔧", "MAT", r.get("materials", 0)]]:
		var v := float(it[2])
		var ammo: bool = it[1] == "AMMO"
		var c := CUI.card(C.wrn if ammo and v < 30 else C.uib)
		c.name = "Res_" + str(it[1])
		var col := C.dng if ammo and v < 20 else C.wrn if ammo and v < 50 else C.acc
		var box := CUI.vbox(0)
		box.add_child(CUI.lbl("%s %s" % [it[0], I18n.t(it[1])]))
		box.add_child(CUI.val(Report.num(it[2]), col))
		c.add_child(box)
		row.add_child(c)
	_box.add_child(CUI.pad(row, 0, 0, 0, 5))


func _squad() -> void:
	var B := DDifficulty.BALANCE
	var sols: Array = gs["soldiers"]
	var alive := Command.alive_count(gs)
	var dead := sols.size() - alive
	var reserve: Array = gs.get("reserve", [])
	var head := I18n.t("👥 SOLDIERS") + " (" + I18n.t("{n}/{max} active", {n = alive, max = B["maxActiveSoldiers"]})
	if dead > 0:
		head += " · " + I18n.t("{n} KIA", {n = dead})
	if reserve.size() > 0:
		head += " · " + I18n.t("{n} in reserve", {n = reserve.size()})
	head += ")"
	_box.add_child(CUI.h2(head))
	var row := CUI.flow(5)
	var rec := CUI.sbtn(I18n.t("+RECRUIT") + " (🥫20 🔧15)", Color("#1a3028"), Color("#226644"), 10, 10, 4)
	rec.name = "Recruit"
	CUI.able(rec, Command.can_recruit(gs))
	rec.pressed.connect(func() -> void: changed(Command.recruit(gs)))
	row.add_child(rec)
	var bar := CUI.sbtn(I18n.t("🪵 BARRICADE") + " (🔧15)", Color("#2a1e08"), Color("#885522"), 10, 10, 4)
	bar.name = "BuildBarricade"
	CUI.able(bar, SiegeScreen.can_build(gs, "barricade"))
	bar.pressed.connect(func() -> void: build_requested.emit("barricade"))
	row.add_child(bar)
	var tur := CUI.sbtn(I18n.t("🛠 MG TURRET") + " (🔧%d 🟠%d)" % [DQuests.turret_materials(gs), B["turretCostAmmo"]], Color("#1a2438"), Color("#446699"), 10, 10, 4)
	tur.name = "BuildTurret"
	CUI.able(tur, SiegeScreen.can_build(gs, "turret"))
	tur.pressed.connect(func() -> void: build_requested.emit("turret"))
	row.add_child(tur)
	var rep := CUI.sbtn(I18n.t("🧱 REPAIR WALL") + " (🔧%d → +%d HP)" % [B["wallRepairCost"], B["wallRepairHp"]], Color("#2a1818"), Color("#883333"), 10, 10, 4)
	rep.name = "RepairWall"
	CUI.able(rep, Command.can_repair(gs))
	rep.pressed.connect(func() -> void: changed(Command.repair_wall(gs)))
	row.add_child(rep)
	if not (gs.get("workbench", {}) as Dictionary).get("built", false):
		var wb := CUI.sbtn(I18n.t("🔨 WORKBENCH") + " (🔧%d)" % B["workbenchCost"]["materials"], Color("#2a2418"), Color("#aa8833"), 10, 10, 4)
		wb.name = "Workbench"
		CUI.able(wb, float(gs["resources"].get("materials", 0)) >= float(B["workbenchCost"]["materials"]), I18n.t("Unlocks the crafting bench (convert materials to ammo / medicine)."))
		wb.pressed.connect(func() -> void: changed(Command.build_workbench(gs)))
		row.add_child(wb)
	if not (gs.get("researchLab", {}) as Dictionary).get("built", false):
		var lc: Dictionary = B["researchLabCost"]
		var lab := CUI.sbtn(I18n.t("🧪 RESEARCH LAB") + " (🔧%d 💊%d)" % [lc["materials"], lc["medicine"]], Color("#2a1828"), Color("#7744aa"), 10, 10, 4)
		lab.name = "ResearchLab"
		CUI.able(lab, Command.can_pay(gs, lc), I18n.t("Unlocks the research tree (permanent base-wide upgrades)."))
		lab.pressed.connect(func() -> void: changed(Command.build_research_lab(gs)))
		row.add_child(lab)
	_box.add_child(CUI.pad(row, 0, 0, 0, 6))
	var cards := CUI.flow()
	for i in sols.size():
		cards.add_child(_soldier_card(sols[i], i))
	_box.add_child(CUI.pad(cards, 0, 0, 0, 5))


func _soldier_card(s: Dictionary, i: int) -> Control:
	var dead: bool = s["state"] == "dead"
	var card := CUI.card(C.dng if dead else C.uib, 130)
	card.name = "Soldier_%d" % i
	card.modulate.a = 0.34 if dead else 1.0
	var v := CUI.vbox(0)
	card.add_child(v)
	var top := CUI.hbox(6)
	top.add_child(Face.new({soldier = s}, 30))
	var who := CUI.vbox(0)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nm := Rich.make(11, C.dng if dead else C.acc, true).add(str(s["name"]) + (" †" if dead else ""))
	if not dead:
		if s.get("civilian", false):
			nm.add(" " + I18n.t("· civ"), CUI.CIV, true, 9)
		if s.get("volunteer", false):
			nm.add(" " + I18n.t("· volunteer"), CUI.CIV, true, 9)
		if s.get("veteran", false):
			nm.add(" " + I18n.t("· vet"), CUI.GOLD, true, 9)
	who.add_child(nm)
	var lanes := I18n.t("FMB")
	var lane := int(s.get("lane", 0))
	who.add_child(CUI.txt("%s · %s %s" % [I18n.t(DWeapons.WPN[s["weapon"]]["name"]), I18n.t("Lane"), lanes.substr(lane, 1)], 9, C.txt))
	top.add_child(who)
	v.add_child(top)
	if not dead:
		var L := DProgression.level_of(s)
		var x0 := DProgression.xp_for_level(L)
		var x1 := DProgression.xp_for_level(L + 1)
		var pct := 1.0 if L >= 10 else clampf((float(s.get("xp", 0)) - x0) / float(x1 - x0), 0.0, 1.0)
		var lv := CUI.hbox(4)
		lv.add_child(CUI.txt(I18n.t("Lv {n}", {n = L}), 8, CUI.GOLD, true))
		lv.add_child(CUI.bar(pct, CUI.GOLD, 3, 44))
		var melee: Variant = s.get("melee")
		var mi: Rich
		if melee is Dictionary:
			var M: Dictionary = DWeapons.MELEE[melee["type"]]
			var left := maxi(0, roundi(float(melee["dur"])))
			mi = CUI.txt("%s%d" % [M["icon"], left], 8, C.txt)
			mi.mouse_filter = Control.MOUSE_FILTER_PASS
			mi.tooltip_text = "%s — %s" % [I18n.t(M["name"]), I18n.t("{n} hits left", {n = left})]
		else:
			mi = CUI.txt("🔪", 8, C.txt)
			mi.mouse_filter = Control.MOUSE_FILTER_PASS
			mi.tooltip_text = I18n.t("Combat knife")
		lv.add_child(mi)
		if melee is Dictionary:
			var x := CUI.sbtn("✕", Color("#1a1a1a"), Color("#444444"), 7, 3, 0)
			x.name = "Unequip_%d" % i
			x.tooltip_text = I18n.t("Return to the armory")
			x.pressed.connect(func() -> void: changed(Command.equip_melee(gs, i, -1)))
			lv.add_child(x)
		if int(s.get("skillPts", 0)) > 0:
			var sk := CUI.sbtn("★ +%d" % int(s["skillPts"]), Color("#3a2a08"), CUI.GOLD, 8, 5, 1)
			sk.name = "Skills_%d" % i
			sk.pressed.connect(func() -> void:
				skill_open_id = null if skill_open_id == s["id"] else s["id"]
				rebuild())
			lv.add_child(sk)
		v.add_child(CUI.pad(lv, 0, 2, 0, 0))
		if skill_open_id == s["id"]:
			v.add_child(_skills(s, i))
	var hp := CUI.hbox(4)
	var hf := float(s["hp"])
	hp.add_child(CUI.bar(hf / maxf(1.0, float(s["maxHp"])), C.acc if hf > 60 else C.wrn if hf > 30 else C.dng, 3))
	var hl := CUI.lbl(I18n.t("KIA") if dead else "%sHP" % Report.num(roundf(hf * 100) / 100.0))
	hl.custom_minimum_size = Vector2(28, 0)
	hp.add_child(hl)
	v.add_child(CUI.pad(hp, 0, 4, 0, 0))
	if dead:
		return card
	var owned: Array = (s.get("upgrades", {}) as Dictionary).keys() if s.get("upgrades") is Dictionary else []
	var wb: bool = (gs.get("workbench", {}) as Dictionary).get("built", false)
	if owned.size() > 0:
		var ic := CUI.hbox(2)
		for pid: String in owned:
			var p := Command.perk(pid)
			if p.is_empty():
				continue
			var t := CUI.txt(p["icon"], 9, C.txt)
			t.mouse_filter = Control.MOUSE_FILTER_PASS
			t.tooltip_text = "%s — %s" % [I18n.t(p["name"]), I18n.t(p["desc"])]
			ic.add_child(t)
		v.add_child(CUI.pad(ic, 0, 3, 0, 0))
	var acts := CUI.hbox(3)
	if float(s["hp"]) < float(s["maxHp"]):
		var heal := CUI.sbtn(I18n.t("💊 HEAL {n}", {n = DQuests.heal_cost(gs)}), Color("#162814"), Color("#336622"), 8, 6, 2)
		heal.name = "Heal_%d" % i
		CUI.able(heal, float(gs["resources"]["medicine"]) >= DQuests.heal_cost(gs))
		heal.pressed.connect(func() -> void: changed(Command.heal_soldier(gs, i)))
		acts.add_child(heal)
	if not s.get("onRoof", false):
		var full := (gs.get("reserve", []) as Array).size() >= int(DDifficulty.BALANCE["maxReserveSoldiers"])
		var bench := CUI.sbtn(I18n.t("🛏 BENCH"), Color("#1a2435"), Color("#3a5588"), 8, 6, 2)
		bench.name = "Bench_%d" % i
		CUI.able(bench, not full, I18n.t("Reserve full") if full else I18n.t("Send to reserve"))
		bench.pressed.connect(func() -> void: changed(Command.bench_soldier(gs, i)))
		acts.add_child(bench)
	if wb and not s.get("civilian", false):
		var up := CUI.sbtn(I18n.t("⚙ UPGRADES") + (" ▴" if upg_open_id == s["id"] else " ▾"), Color("#2a2418"), Color("#aa8833"), 8, 6, 2)
		up.name = "Upgrades_%d" % i
		up.tooltip_text = I18n.t("Buy weapon perks at the workbench")
		up.pressed.connect(func() -> void:
			upg_open_id = null if upg_open_id == s["id"] else s["id"]
			rebuild())
		acts.add_child(up)
	v.add_child(CUI.pad(acts, 0, 3, 0, 0))
	if wb and upg_open_id == s["id"]:
		v.add_child(_perks(s, i))
	return card


func _skills(s: Dictionary, i: int) -> Control:
	var v := CUI.vbox(2)
	for sk: Dictionary in DProgression.SKILLS:
		var r := int((s.get("skills", {}) as Dictionary).get(sk["id"], 0)) if s.get("skills") is Dictionary else 0
		var line := CUI.hbox(4)
		line.add_child(CUI.txt(sk["icon"], 8, C.txt))
		var d := CUI.vbox(0)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_child(Rich.make(8, C.txt, true).add(I18n.t(sk["name"]) + " ").add("●".repeat(r) + "○".repeat(int(DProgression.SKILL_MAX) - r), CUI.GOLD, false))
		d.add_child(CUI.para(I18n.t(sk["desc"]), 8, Color(C.txt, 0.6), 150))
		line.add_child(d)
		var plus := CUI.sbtn("+", Color("#3a2a08"), CUI.GOLD, 8, 5, 1)
		plus.name = "Learn_%d_%s" % [i, sk["id"]]
		CUI.able(plus, int(s.get("skillPts", 0)) > 0 and r < int(DProgression.SKILL_MAX))
		var id: String = sk["id"]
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
		var can := not have and Command.can_pay(gs, p["cost"])
		var cost := Command.cost_label(p["cost"])
		var line := CUI.hbox(4)
		line.add_child(CUI.txt(p["icon"], 11, C.txt))
		var d := CUI.vbox(0)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_child(CUI.txt(I18n.t(p["name"]) + (" ✔" if have else ""), 8, C.acc if have else C.txt, true))
		d.add_child(CUI.para(I18n.t(p["desc"]), 8, Color(C.txt, 0.65), 150))
		line.add_child(d)
		if have:
			var o := CUI.txt(I18n.t("OWNED"), 8, C.acc)
			o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(o)
		else:
			var b := CUI.sbtn(I18n.t("BUY {cost}", {cost = cost}), Color("#2a2418"), Color("#aa8833"), 8, 5, 2)
			b.name = "Perk_%d_%s" % [i, p["id"]]
			CUI.able(b, can, I18n.t("Pay {cost}", {cost = cost}))
			var id: String = p["id"]
			b.pressed.connect(func() -> void: changed(Command.upgrade_soldier(gs, i, id)))
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(b)
		v.add_child(line)
	return _sub_panel(v)


## The expanded part of a card (border-top uib, 4px above).
func _sub_panel(c: Control) -> Control:
	var v := CUI.vbox(4)
	var r := ColorRect.new()
	r.color = C.uib
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r)
	v.add_child(c)
	c.custom_minimum_size = Vector2(230, 0)
	return CUI.pad(v, 0, 4, 0, 0)


func _survivors() -> void:
	var q := Quests.ensure_quests(gs)
	Quests.refresh_offers(gs)
	_box.add_child(CUI.hr())
	_box.add_child(CUI.h2_rich(Rich.make(12, C.acc, true, false, 0.05).add(I18n.t("🏚 SURVIVORS AT THE FORT"))
		.add(" " + I18n.t("· jobs {n}/{max}", {n = (q["active"] as Array).size(), max = DQuests.MAX_ACTIVE}), C.txt, false, 10, false, 0.6)))
	var unlocked := []
	for k: String in q["unlocks"]:
		if q["unlocks"][k]:
			unlocked.append(k)
	if unlocked.size() > 0:
		var u := Rich.make(9, Color("#a8e070"), false, true).add("🏗 ")
		for k: String in unlocked:
			var fu: Dictionary = DQuests.FORT_UNLOCKS[k]
			u.add(I18n.t(fu["name"]) + " ").add("(%s)" % I18n.t(fu["desc"]), null, null, 0, false, 0.7).add("    ")
		u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(CUI.pad(u, 0, 0, 0, 6))
	var row := CUI.flow()
	for n: Dictionary in Quests.npc_list():
		row.add_child(_npc_card(n, q))
	_box.add_child(CUI.pad(row, 0, 0, 0, 5))
	_box.add_child(_journal(q))
	if not job_note.is_empty():
		var jr := Rich.make(10, CUI.GOLD, false, true).add("📋 ").add(str(job_note["title"]), null, true).add(" " + I18n.t("done"))
		if job_note.get("reward"):
			jr.add(" · " + str(job_note["reward"]))
		jr.add(" — ").add("“%s”" % job_note["line"], C.txt, false, 0, true)
		jr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(CUI.pad(jr, 0, 6, 0, 0))


func _npc_card(n: Dictionary, q: Dictionary) -> Control:
	var offer: Variant = (q["offers"] as Dictionary).get(n["id"])
	var active := (q["active"] as Array).filter(func(j: Dictionary) -> bool: return j.get("npc") == n["id"])
	var story: bool = offer is Dictionary and offer.get("story", false)
	var card := CUI.card(CUI.GOLD if story else C.uib, 240)
	card.name = "Npc_" + str(n["id"])
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := CUI.vbox(0)
	card.add_child(v)
	var head := CUI.hbox(8)
	head.add_child(_npc_badge(n))
	var nv := CUI.vbox(0)
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nv.add_child(CUI.txt(I18n.t(n["name"]), 11, Color(n["color"]), true))
	nv.add_child(CUI.txt(I18n.t(n["role"]), 8, Color(C.txt, 0.65)))
	head.add_child(nv)
	v.add_child(head)
	for j: Dictionary in active:
		var jb := CUI.box(CUI.rgba(40, 40, 10, 0.35), Color(1, 213 / 255.0, 74 / 255.0, 0.4), 6, 4)
		var jv := CUI.vbox(0)
		jb.add_child(jv)
		jv.add_child(CUI.txt("▶ " + ("★ " if j.get("story", false) else "") + Quests.job_title(j), 9, CUI.GOLD, true))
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
		ov.add_child(CUI.txt((I18n.t("★ STORY · ") if story else "") + Quests.job_title(o), 9, CUI.GOLD if story else C.acc, true))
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


## The round badge with the NPC's emblem (30 px, coloured ring).
func _npc_badge(n: Dictionary) -> Control:
	var b := PanelContainer.new()
	var sb := Style.box(Color("#141a12"), Color(n["color"]), 2, 0, 0, 15)
	b.add_theme_stylebox_override("panel", sb)
	b.custom_minimum_size = Vector2(30, 30)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := CUI.txt(n["icon"], 15, Color(n["color"]))
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_child(t)
	return b


func _journal(q: Dictionary) -> Control:
	var b := CUI.box(CUI.rgba(8, 14, 8, 0.7), C.uib, 10, 6)
	var v := CUI.vbox(0)
	b.add_child(v)
	var done: Array = q["done"]
	var story_done := DQuests.STORY.filter(func(st: Dictionary) -> bool: return done.has(st["id"])).size()
	v.add_child(CUI.txt(I18n.t("📖 JOURNAL · STORY {n}/{max}", {n = story_done, max = DQuests.STORY.size()}), 9, CUI.GOLD, true, false, 0.05))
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
		steps.add_child(CUI.txt(t, 9, C.acc if is_done else CUI.GOLD if live else CUI.rgba(184, 204, 170, 0.4)))
	v.add_child(CUI.pad(steps, 0, 3, 0, 0))
	var log: Array = q["log"]
	if log.size() > 0:
		var lv := CUI.vbox(0)
		var dash := ColorRect.new()
		dash.color = Color(C.uib, 0.8)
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


func _armory() -> void:
	var a := Ent.ensure_armory(gs)
	var guns := []
	for w: String in a["guns"]:
		if int(a["guns"][w]) > 0:
			guns.append(w)
	var melee: Array = a["melee"]
	if guns.is_empty() and melee.is_empty():
		return
	_box.add_child(CUI.hr())
	_box.add_child(CUI.h2(I18n.t("🔫 ARMORY")))
	_box.add_child(CUI.pad(CUI.para(I18n.t("Weapons found on sorties or crafted. Equipping swaps the soldier's current one back into the armory."), 9, Color(C.txt, 0.55)), 0, 0, 0, 4))
	var pickable := []
	for i in (gs["soldiers"] as Array).size():
		if gs["soldiers"][i]["state"] != "dead":
			pickable.append(i)
	var v := CUI.vbox(3)
	for w: String in guns:
		var W: Dictionary = DWeapons.WPN[w]
		var key := "g:" + w
		var list := pickable.filter(func(i: int) -> bool: return not gs["soldiers"][i].get("onRoof", false) and gs["soldiers"][i]["weapon"] != w)
		var dmg := "%s%s" % [Report.num(W["dmg"]), ("×%s" % Report.num(W["pel"])) if W.get("pel") else ""]
		var info := I18n.t("DMG {dmg} · RNG {rng} · MAG {mag} · {rpm} rpm", {dmg = dmg, rng = W["range"], mag = W["ammo"], rpm = roundi(60000.0 / float(W["rate"]))})
		if W.get("desc"):
			info += " · " + I18n.t(W["desc"])
		v.add_child(_arm_row("🔫 %s ×%d" % [W["name"], int(a["guns"][w])], info, key, list, func(target: int) -> void:
			arm_pick.erase(key)
			changed(Command.equip_gun(gs, target, w))))
	for k in melee.size():
		var it: Dictionary = melee[k]
		var M: Dictionary = DWeapons.MELEE[it["type"]]
		var key := "m:%d" % k
		var info := I18n.t("DMG {dmg} · {n} swings/min · {left}/{max} hits left", {dmg = M["dmg"], n = roundi(60000.0 / float(M["rate"])), left = maxi(0, roundi(float(it["dur"]))), max = M["dur"]})
		v.add_child(_arm_row("%s %s" % [M["icon"], I18n.t(M["name"])], info, key, pickable, func(target: int) -> void:
			arm_pick.clear()
			changed(Command.equip_melee(gs, target, k))))
	_box.add_child(v)


func _arm_row(title: String, info: String, key: String, list: Array, on_equip: Callable) -> Control:
	var c := CUI.box(CUI.CARD_BG, C.uib, 8, 4)
	var h: Container = CUI.flow(8) if size.x < 600 else CUI.hbox(8)
	c.add_child(h)
	var t := CUI.txt(title, 9, C.acc, true)
	t.custom_minimum_size = Vector2(110, 0)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	var i := CUI.para(info, 9, Color(C.txt, 0.75), 120)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(i)
	var sel := OptionButton.new()
	sel.name = "Pick_" + key.replace(":", "_")
	Style.style_button(sel, Color("#0c140a"), C.uib, C.txt, 9, false, 4, 1)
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
	sel.item_selected.connect(func(n: int) -> void:
		var id := sel.get_item_id(n)
		if id < 0:
			arm_pick.erase(key)
		else:
			arm_pick[key] = id
		rebuild())
	_style_popup(sel.get_popup())
	sel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(sel)
	var eq := CUI.sbtn(I18n.t("EQUIP"), Color("#1a3a18"), C.acc, 9, 8, 2)
	eq.name = "Equip_" + key.replace(":", "_")
	CUI.able(eq, cur != null)
	eq.pressed.connect(func() -> void: on_equip.call(int(arm_pick.get(key, -1))))
	eq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(eq)
	return c


static func _style_popup(p: PopupMenu) -> void:
	p.add_theme_stylebox_override("panel", Style.box(Color("#0c140a"), C.uib, 1, 4, 4))
	p.add_theme_stylebox_override("hover", Style.box(Color("#243e12"), Color.TRANSPARENT, 0))
	p.add_theme_font_override("font", Style.regular())
	p.add_theme_font_size_override("font_size", 10)
	p.add_theme_color_override("font_color", C.txt)
	p.add_theme_color_override("font_hover_color", Color("#e8f0e0"))


func _workshop() -> void:
	_box.add_child(CUI.hr())
	_box.add_child(CUI.h2(I18n.t("🛠 WORKSHOP")))
	if (gs.get("workbench", {}) as Dictionary).get("built", false):
		var v := CUI.vbox(0)
		v.add_child(CUI.lbl(I18n.t("🔨 CRAFTING BENCH"), Color("#ffcc66")))
		var mul := DDifficulty.get_research_effect(gs, "craftMultiplier", 1)
		var d := Rich.make(9, Color(C.txt, 0.55), false, true).add(I18n.t("Convert raw materials into combat consumables."))
		if mul > 1:
			d.add("  " + I18n.t("· Improved Mags active (+{n}% yield)", {n = roundi((mul - 1) * 100)}), CUI.GOLD)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(CUI.pad(d, 0, 0, 0, 4))
		var row := CUI.flow()
		for r: Dictionary in DDifficulty.CRAFT_RECIPES:
			var cost := Command.cost_label(r["cost"])
			var out := ""
			if r.get("melee"):
				out = I18n.t(DWeapons.MELEE[r["melee"]]["name"])
			else:
				var o := Command.craft_output(gs, r)
				var parts := []
				for k: String in o:
					parts.append("+%d%s" % [int(o[k]), Command.res_icon(k)])
				out = " ".join(parts)
			var b := CUI.btn("%s %s" % [r["icon"], out], Color("#2a2410"), Color("#aa8822"), 9, 8, 4, true, CUI.WHITE_TXT, I18n.t("cost {cost}", {cost = cost}), HORIZONTAL_ALIGNMENT_LEFT)
			b.name = "Craft_" + str(r["id"])
			b.min_width = 110
			CUI.able(b, Command.can_pay(gs, r["cost"]), I18n.t("{name}: pay {cost}, get {out}", {name = I18n.t(r["name"]), cost = cost, out = out}))
			var id: String = r["id"]
			b.pressed.connect(func() -> void: changed(Command.craft(gs, id)))
			row.add_child(b)
		v.add_child(CUI.pad(row, 0, 0, 0, 5))
		_box.add_child(CUI.pad(v, 0, 0, 0, 6))
	if (gs.get("researchLab", {}) as Dictionary).get("built", false):
		_research()


func _research() -> void:
	var res: Dictionary = gs.get("research", {}) if gs.get("research") is Dictionary else {}
	var active := DDifficulty.research(str(res["activeId"])) if res.get("activeId") != null else {}
	var completed: Array = res.get("completed", [])
	var v := CUI.vbox(0)
	v.add_child(CUI.lbl(I18n.t("🧪 RESEARCH LAB"), Color("#cc99ff")))
	v.add_child(CUI.pad(CUI.para(I18n.t("One node at a time. Progress ticks +1 per wave clear. Costs paid up-front; cancel forfeits the spend."), 9, Color(C.txt, 0.55)), 0, 0, 0, 4))
	if not active.is_empty():
		var b := CUI.box(CUI.rgba(40, 20, 60, 0.6), Color("#5a3a88"), 10, 6)
		var av := CUI.vbox(0)
		b.add_child(av)
		var top := CUI.hbox(6)
		top.add_child(CUI.txt("⏳ " + I18n.t(active["name"]), 11, Color("#cc99ff"), true))
		top.add_child(CUI.spacer())
		var cancel := CUI.sbtn(I18n.t("CANCEL"), Color("#2a1818"), Color("#883333"), 8, 6, 2)
		cancel.name = "CancelResearch"
		cancel.pressed.connect(func() -> void: changed(Command.cancel_research(gs)))
		top.add_child(cancel)
		av.add_child(top)
		av.add_child(CUI.para(I18n.t(active["desc"]), 9, Color(C.txt, 0.7)))
		var prog := int(res.get("progress", 0))
		av.add_child(CUI.pad(CUI.bar(minf(1.0, prog / float(active["waves"])), Color("#aa66ff"), 4), 0, 4, 0, 0))
		av.add_child(CUI.pad(CUI.lbl(I18n.t("{n}/{max} waves", {n = prog, max = active["waves"]})), 0, 2, 0, 0))
		v.add_child(CUI.pad(b, 0, 0, 0, 6))
	var row := CUI.flow()
	for r: Dictionary in DDifficulty.RESEARCHES:
		if not active.is_empty() and active["id"] == r["id"]:
			continue
		var done := completed.has(r["id"])
		var can := active.is_empty() and not done and Command.can_pay(gs, r["cost"])
		var cost := Command.cost_label(r["cost"])
		var c := CUI.card(Color("#446644") if done else Color("#3a2a55"), 170, CUI.rgba(20, 40, 20, 0.6) if done else CUI.rgba(30, 20, 50, 0.6))
		c.name = "Research_" + str(r["id"])
		c.modulate.a = 0.7 if done else 1.0
		var cv := CUI.vbox(0)
		cv.custom_minimum_size = Vector2(148, 0)
		c.add_child(cv)
		cv.add_child(CUI.txt(("✔ " if done else "") + I18n.t(r["name"]), 11, C.acc if done else Color("#cc99ff"), true))
		cv.add_child(CUI.pad(CUI.para(I18n.t(r["desc"]), 9, Color(C.txt, 0.75), 148), 0, 2, 0, 0))
		cv.add_child(CUI.pad(CUI.lbl(I18n.t("{n} waves · {cost}", {n = r["waves"], cost = cost})), 0, 4, 0, 0))
		if not done:
			var st := CUI.sbtn(I18n.t("▶ START"), Color("#2a1838"), Color("#7744aa"), 9, 8, 3)
			st.name = "Start_" + str(r["id"])
			st.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			CUI.able(st, can, I18n.t("Another research is already running") if not active.is_empty() else I18n.t("Not enough resources") if not can else I18n.t("Begin research"))
			var id: String = r["id"]
			st.pressed.connect(func() -> void: changed(Command.start_research(gs, id)))
			cv.add_child(CUI.pad(st, 0, 3, 0, 0))
		row.add_child(c)
	v.add_child(CUI.pad(row, 0, 0, 0, 5))
	_box.add_child(v)


func _reserve() -> void:
	var B := DDifficulty.BALANCE
	var reserve: Array = gs.get("reserve", [])
	if reserve.is_empty():
		return
	var civs := Command.reserve_civ_count(gs)
	var cool := Command.evac_cooldown_left(gs)
	var head: Container = CUI.flow(8) if size.x < 600 else CUI.hbox(8)
	head.add_child(CUI.h2(I18n.t("🛏 RESERVE ROSTER ({n}/{max})", {n = reserve.size(), max = B["maxReserveSoldiers"]})))
	head.add_child(CUI.spacer())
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
		var ev := CUI.sbtn(label, Color("#1a2c3a"), Color("#3380b8"), 10, 10, 4)
		ev.name = "Evac"
		CUI.able(ev, Command.can_evac(gs), tip)
		ev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ev.pressed.connect(call_evac)
		head.add_child(ev)
	_box.add_child(head)
	var note := I18n.t("Civilians and recruits at rest. Auto-promoted to active duty when a slot opens up after each wave.") + " " + I18n.t("Helicopter evac unlocks at") + " "
	var nr := Rich.make(9, Color(C.txt, 0.55), false, true).add(note).add(I18n.t("{n} civilians", {n = B["evacMinReserve"]}), null, true)
	nr.add(" " + I18n.t("in reserve, then needs a {n}-wave cool-down between calls.", {n = B["evacWaveCooldown"]}) + " " + I18n.t("Reward per civ: +{food} food, +{med} med, +{sniper} sniper ammo, +{mat} materials.", {food = B["evacFoodPerCiv"], med = B["evacMedicinePerCiv"], sniper = B["evacSniperAmmoPerCiv"], mat = B["evacMaterialsPerCiv"]}))
	nr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_child(CUI.pad(nr, 0, 0, 0, 6))
	var full := Command.alive_count(gs) >= int(B["maxActiveSoldiers"])
	var row := CUI.flow()
	for i in reserve.size():
		var r: Dictionary = reserve[i]
		var c := CUI.card(Color("#1a3a52"), 110, CUI.rgba(12, 20, 30, 0.85))
		c.name = "Reserve_%d" % i
		var v := CUI.vbox(0)
		c.add_child(v)
		var top := CUI.hbox(6)
		top.add_child(Face.new({soldier = r}, 30))
		var who := CUI.vbox(0)
		who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var nm := Rich.make(11, CUI.CIV, true).add(str(r["name"]))
		if r.get("civilian", false):
			nm.add(" " + I18n.t("· civ"), null, null, 8)
		if r.get("volunteer", false):
			nm.add(" " + I18n.t("· volunteer"), null, null, 8)
		if r.get("veteran", false):
			nm.add(" " + I18n.t("· vet"), CUI.GOLD, null, 8)
		who.add_child(nm)
		who.add_child(CUI.txt(I18n.t(DWeapons.WPN[r["weapon"]]["name"]), 9, C.txt))
		top.add_child(who)
		v.add_child(top)
		v.add_child(CUI.pad(CUI.txt(I18n.t("standby"), 8, Color(C.txt, 0.6)), 0, 2, 0, 0))
		var act := CUI.sbtn(I18n.t("⚔ ACTIVATE"), Color("#1a3028"), Color("#338866"), 8, 6, 2)
		act.name = "Activate_%d" % i
		act.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		CUI.able(act, not full, I18n.t("Active squad full — bench someone first") if full else I18n.t("Promote to active duty"))
		act.pressed.connect(func() -> void: changed(Command.activate_reserve(gs, i)))
		v.add_child(CUI.pad(act, 0, 3, 0, 0))
		row.add_child(c)
	_box.add_child(CUI.pad(row, 0, 0, 0, 5))


## callEvac: the helicopter cinematic, then the airlift is applied.
func call_evac() -> void:
	var plan := Command.evac_plan(gs)
	if plan.is_empty():
		return
	Cine.play("evac", plan, func(_r: Variant = null) -> void:
		Command.apply_evac(gs, plan)
		changed())


func _footer() -> void:
	var B := DDifficulty.BALANCE
	var sortie_day := Quests.sortie_day(gs)
	var left := Quests.sorties_left_today(gs)
	var note := next_sortie_note(gs)
	var label := I18n.t("🗺 EXPEDITION")
	if not sortie_day:
		label += " — " + I18n.t("NO SORTIES TODAY")
	elif left > 0:
		label += " (%d/%d)" % [left, DQuests.sorties_per_day(gs)]
	else:
		label += " — " + I18n.t("NIGHTFALL")
	var row := CUI.flow(6)
	var ex := CUI.btn(label, Color("#1a1a3e"), Color("#4444aa"))
	ex.name = "Expedition"
	CUI.able(ex, left > 0, note if not sortie_day else I18n.t("No sorties left today") if left <= 0 else "")
	ex.pressed.connect(func() -> void: expedition_requested.emit())
	row.add_child(ex)
	if not sortie_day:
		_box.add_child(row)
		var n := Rich.make(9, Color(C.txt, 0.55), false, true).add(note, null, true).add(" " + I18n.t("Squads go into the city every {n} waves. Days in between are for the fort: build, research, heal, repair, craft, recruit, evac, trade with the Compact.", {n = B["sortieEvery"]}))
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(CUI.pad(n, 0, 4, 0, 4))
		row = CUI.flow(6)
	var alive := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead" and not s.get("onExpedition", false))
	var dep := CUI.btn(I18n.t("⚔ DEPLOY"))
	dep.name = "Deploy"
	CUI.able(dep, alive.size() > 0)
	dep.pressed.connect(func() -> void: deploy_requested.emit())
	row.add_child(dep)
	if alive.is_empty():
		var t := CUI.txt(I18n.t("No soldiers available"), 11, C.dng)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(t)
	_box.add_child(CUI.pad(row, 0, 4, 0, 0))
	if float(gs["resources"].get("ammo", 0)) < 30:
		_box.add_child(CUI.pad(CUI.txt(I18n.t("⚠ Low ammo — soldiers may run dry mid-wave"), 10, C.wrn), 0, 6, 0, 0))
