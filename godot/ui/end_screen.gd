class_name EndScreen
extends Control
## The screens around the finale (DeadPerimeter.jsx): the vaccine
## briefing before it ("briefing"), the victory stats ("victory", with
## the finale result: tier, report, convoy, vaccine) and the game-over
## stats ("gameover").

signal finale_requested
signal new_game_requested

const TIERS := {
	gold = {emoji = "🏆", title = "VACCINE DELIVERED — FULL EXTRACTION", color = "#f0c850",
		blurb = "Vial intact. Squad mostly intact. LZ Bravo lifts you out and Central Command broadcasts the formula across what's left of the network. Fort Omega was worth it."},
	silver = {emoji = "🥈", title = "VACCINE DELIVERED — HEAVY LOSSES", color = "#c8c8c8",
		blurb = "The vial made it onto the chopper. Most of you didn't. Central Command will name a street after every one of them — once there are streets again."},
	bronze = {emoji = "🥉", title = "EVAC — VACCINE LOST EN ROUTE", color = "#c8884a",
		blurb = "You made it out, but the sample didn't. Central Command will try again from another vault. Fort Omega bought them more time."},
	failure = {emoji = "☠", title = "CONVOY LOST", color = "#aa3030",
		blurb = "Fort Omega held. The road did not. The vial is somewhere on the asphalt of Highway 17, and Central Command is calling for volunteers from another garrison. You bought them everything you had."},
}
const DEFAULT_TIER := {emoji = "🚁", title = "EXTRACTION COMPLETE", color = "#88aaff",
	blurb = "You held the wall for 30 waves. Whoever made it out of Fort Omega is on the road now."}

var gs: Dictionary
var kind: String
var finale: Variant
var _box: VBoxContainer


func _init(state: Dictionary = {}, screen_kind: String = "gameover", finale_result: Variant = null) -> void:
	gs = state
	kind = screen_kind
	finale = finale_result


func _ready() -> void:
	name = {briefing = "Briefing", victory = "Victory", gameover = "GameOver"}.get(kind, "End")
	if gs.is_empty():
		gs = Game.state
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := CUI.page(self, {briefing = 660.0, victory = 640.0, gameover = 620.0}.get(kind, 640.0))
	_box = p[1]
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: build())


func music() -> Array:
	match kind:
		"gameover": return ["title", 0.0, {}]
		"victory":
			var tier: Variant = finale.get("tier") if finale is Dictionary else null
			return ["defeat" if tier == "failure" else "victory", 0.0, {}]
	return ["command", 0.0, {}]


## "2h 14m" / "47 min" (fmtPlayTime).
static func fmt_play_time(state: Dictionary) -> String:
	if state.is_empty():
		return "—"
	var now := int(Time.get_unix_time_from_system() * 1000.0)
	var started: int = int(state["startedAt"]) if state.get("startedAt") else now
	var total := int(state.get("playMs", 0)) + maxi(0, now - started)
	var mins := floori(total / 60000.0)
	if mins < 60:
		return "%d min" % mins
	return "%dh %dm" % [floori(mins / 60.0), mins % 60]


func _big_icon(emoji: String) -> Control:
	var t := TextureRect.new()
	var id := Icons.id_of(emoji)
	if id != "":
		t.texture = Icons.texture(id, Vector2i(46, 46))
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.custom_minimum_size = Vector2(0, 52)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id == "":
		var l := CUI.txt(emoji, 44, Color("#aa3030"))
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		return l
	return t


func size_small() -> bool:
	return size.x < 600


func _center(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


func _stats(items: Array, size: int) -> Control:
	var row: Container = CUI.flow(7) if size_small() else CUI.hbox(7)
	for it: Array in items:
		row.add_child(CUI.stat(it[0], Report.num(it[1]), size))
	return row


func build() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	match kind:
		"briefing": _briefing()
		"victory": _victory()
		_: _gameover()
	CUI.reflow(_box, size.x)


func _briefing() -> void:
	var squad := (gs.get("soldiers", []) as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead").size()
	var reserve := (gs.get("reserve", []) as Array).size()
	_box.add_child(_big_icon("📡"))
	_box.add_child(_center(CUI.h1(I18n.t("FORT OMEGA — FINAL TRANSMISSION"), Color("#88aaff"), 22)))
	_box.add_child(CUI.hr())
	var v := CUI.vbox(0)
	v.add_child(CUI.para(I18n.t("Central Command, on the encrypted band:"), 12, Color(C.txt, 0.9)))
	var q := Rich.make(12, Color("#aaccff"), false, true).add("“%s”" % I18n.t("Fort Omega, this is Central. The vaccine sample at Memorial Hospital is the last working batch on the East Coast. We need it at LZ Bravo within the hour. Push down Highway 17, recover the vial, hold the rooftop for evac. Whoever’s still standing — go."), null, null, 0, true)
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var qh := CUI.hbox(10)
	var bar := ColorRect.new()
	bar.color = C.uib
	bar.custom_minimum_size = Vector2(2, 0)
	qh.add_child(bar)
	qh.add_child(q)
	v.add_child(CUI.pad(qh, 0, 8, 0, 0))
	v.add_child(CUI.pad(CUI.para(I18n.t("Three legs:"), 12, Color(C.txt, 0.9)), 0, 12, 0, 0))
	var n := 1
	for s: Dictionary in DVaccineMission.VACCINE_SCENARIOS:
		var r := Rich.make(12, Color(C.txt, 0.9), false, true).add("%d. " % n).add("%s %s" % [s["icon"], I18n.t(s["name"])], Color(s["riskColor"]), true).add(" — ").add(I18n.t(s["desc"]), null, null, 0, false, 0.8)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(CUI.pad(r, 18, 4, 0, 0))
		n += 1
	_box.add_child(v)
	_box.add_child(CUI.hr())
	_box.add_child(_stats([["Going", squad + reserve], ["Soldiers", squad], ["Civilians", reserve], ["Mags / Soldier", 3]], 20))
	_box.add_child(CUI.hr())
	var go := CUI.btn(I18n.t("📡 DEPLOY — MOVE OUT"), Color("#1a3a5a"), Color("#4474aa"))
	go.name = "MoveOut"
	go.pressed.connect(func() -> void: finale_requested.emit())
	_box.add_child(_center(go))


func _victory() -> void:
	var r: Dictionary = finale if finale is Dictionary else {}
	var meta: Dictionary = TIERS.get(r.get("tier", ""), DEFAULT_TIER)
	_box.add_child(_big_icon(meta["emoji"]))
	_box.add_child(_center(CUI.h1(I18n.t(meta["title"]), Color(meta["color"]), 22)))
	var bl := Rich.make(11, Color(C.txt, 0.7), false, true).add(I18n.t(meta["blurb"]))
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_child(CUI.pad(bl, 0, 8, 0, 0))
	if r.get("report") is Dictionary:
		_box.add_child(CUI.report_card(r["report"], I18n.t("FINALE REPORT"), r["report"].get("record")))
	_box.add_child(CUI.hr())
	var alive := (gs.get("soldiers", []) as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead").size() + (gs.get("reserve", []) as Array).size()
	_box.add_child(_stats([["Waves", DDifficulty.BALANCE["maxWaves"]], ["Days", gs.get("day", 1)], ["Kills", gs.get("kills", 0)], ["Score", gs.get("score", 0)], ["Survivors", alive]], 18))
	_box.add_child(Style.gap(6))
	_box.add_child(_stats([["Play Time", fmt_play_time(gs)], ["Soldiers Lost", gs.get("soldiersLost", 0)], ["Civilians Lost", gs.get("civiliansLost", 0)],
		["Convoy Cleared", ("%d / 3" % int(r["scenariosCleared"])) if r.has("scenariosCleared") else "—"],
		["Vaccine", ("✓" if r.get("vaccineDelivered", false) else "✗") if not r.is_empty() else "—"]], 18))
	_box.add_child(CUI.hr())
	var again := CUI.btn(I18n.t("↻ NEW OPERATION"), Color("#1a3a5a"), Color("#4474aa"))
	again.name = "NewOperation"
	again.pressed.connect(func() -> void: new_game_requested.emit())
	_box.add_child(_center(again))
	_box.add_child(Style.gap(14))
	_box.add_child(_center(CUI.donate()))


func _gameover() -> void:
	_box.add_child(_big_icon("💀"))
	_box.add_child(_center(CUI.h1(I18n.t("FORT OMEGA FALLEN"), C.dng, 22)))
	_box.add_child(CUI.hr())
	_box.add_child(_stats([["Days", gs.get("day", 1)], ["Waves Cleared", int(gs.get("wave", 1)) - 1], ["Kills", gs.get("kills", 0)], ["Score", gs.get("score", 0)]], 20))
	_box.add_child(Style.gap(6))
	_box.add_child(_stats([["Play Time", fmt_play_time(gs)], ["Soldiers Lost", gs.get("soldiersLost", 0)], ["Civilians Lost", gs.get("civiliansLost", 0)]], 18))
	_box.add_child(CUI.hr())
	var again := CUI.btn(I18n.t("↺ TRY AGAIN"), Color("#5a1a1a"), Color("#883030"))
	again.name = "TryAgain"
	again.pressed.connect(func() -> void: new_game_requested.emit())
	_box.add_child(_center(again))
