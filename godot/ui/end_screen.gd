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
var _page: ScenePage


func _init(state: Dictionary = {}, screen_kind: String = "gameover", finale_result: Variant = null) -> void:
	gs = state
	kind = screen_kind
	finale = finale_result


func _ready() -> void:
	name = {briefing = "Briefing", victory = "Victory", gameover = "GameOver"}.get(kind, "End")
	if gs.is_empty():
		gs = Game.state
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_page = ScenePage.new(scene_mode())
	add_child(_page)
	build()
	I18n.lang_changed.connect(func(_id: String) -> void: build())
	resized.connect(func() -> void: build.call_deferred())


## The view behind: morning for a run that brought the vaccine out.
func scene_mode() -> String:
	if kind == "gameover":
		return "fallen"
	var won: bool = kind == "victory" and finale is Dictionary and finale.get("tier") in ["gold", "silver"]
	return "dawn" if won else "quiet"


func ambience() -> Dictionary:
	return {night = 1.0, wind = 0.4}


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


## The page is up and its scene in view (main.gd then prepares the next
## cinematic).
func settled() -> bool:
	return _page.scene.settled()


func size_small() -> bool:
	return size.x < 600


func _center(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


## The verdict over the scene: its emblem and its words, as large as two
## lines above the watchtower allow.
func _head(icon: String, title: String, col: Color, panel_w: float) -> Control:
	var up := size_small()
	var v := CUI.vbox(8)
	if not up:
		v.add_child(Style.gap(2 if size.y < 480.0 else 8))
	var i := UiArt.icon(icon, 48 if up else 54)
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if up else Control.SIZE_SHRINK_BEGIN
	v.add_child(i)
	var l := Style.label(title, 24 if up else two_lines(title, size.x - panel_w - (112.0 if size.y < 480.0 else 58.0)), col, true, 0.04, HORIZONTAL_ALIGNMENT_CENTER if up else HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(ScenePage.over(l))
	return v


## The largest size at which `title` takes no more than two lines `w` wide.
static func two_lines(title: String, w: float) -> int:
	for s in range(30, 17, -1):
		var f := Style.font(true, 0.04, s)
		if f.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, w, s).y < f.get_height(s) * 2.5:
			return s
	return 17


## Figures of the run: [icon, label, value].
func _stats(items: Array, cols: int) -> Control:
	var g := CUI.grid(cols, 6)
	for it: Array in items:
		var c := CUI.card(Plate.LINE, 0, Color("#0f170c"))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := CUI.hbox(8)
		c.add_child(h)
		h.add_child(UiArt.icon(it[0], 20))
		var v := CUI.vbox(-1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(CUI.txt(I18n.t(it[1]), 9, Color(C.txt, 0.85)))
		v.add_child(CUI.txt(Report.num(it[2]), 16, Color("#b4ec80"), true))
		h.add_child(v)
		g.add_child(c)
	return g


func build() -> void:
	if size.x < 10:
		return
	match kind:
		"briefing": _briefing()
		"victory": _victory()
		_: _gameover()
	CUI.reflow(_box, size.x)


func _briefing() -> void:
	var squad := (gs.get("soldiers", []) as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead").size()
	var reserve := (gs.get("reserve", []) as Array).size()
	_box = _page.compose(_head("dish", I18n.t("FORT OMEGA — FINAL TRANSMISSION"), Color("#a8c4ff"), 500), 500)
	var top := CUI.hbox(11)
	var face := Face.new({npc = "command"}, 64)
	face.ring = Color("#5a7acc")
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(face)
	var say := CUI.vbox(4)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	say.add_child(CUI.para(I18n.t("Central Command, on the encrypted band:"), 10, C.txt))
	var q := Rich.make(11, Color("#bcd4ff"), false, true).add("“%s”" % I18n.t("Fort Omega, this is Central. The vaccine sample at Memorial Hospital is the last working batch on the East Coast. We need it at LZ Bravo within the hour. Push down Highway 17, recover the vial, hold the rooftop for evac. Whoever’s still standing — go."), null, null, 0, true)
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	say.add_child(q)
	top.add_child(say)
	_box.add_child(top)
	_box.add_child(CUI.pad(CUI.txt(I18n.t("Three legs:"), 11, C.acc, true), 0, 9, 0, 4))
	var n := 1
	for s: Dictionary in DVaccineMission.VACCINE_SCENARIOS:
		var col := Style.ink(Color(s["riskColor"]))
		var h := CUI.hbox(9)
		h.add_child(UiArt.icon(Icons.id_of(s["icon"]), 24))
		var v := CUI.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(CUI.txt("%d. %s" % [n, I18n.t(s["name"])], 11, col, true, true))
		v.add_child(CUI.para(I18n.t(s["desc"]), 9, C.txt))
		h.add_child(v)
		var p := Plate.make("card", Color("#0f170c"), Plate.LINE, col, 8, 4)
		p.add_child(h)
		_box.add_child(CUI.pad(p, 0, 0, 0, 5))
		n += 1
	_box.add_child(Style.gap(3))
	_box.add_child(_stats([["runner", "Going", squad + reserve], ["helmet", "Soldiers", squad], ["people", "Civilians", reserve], ["mags", "Mags / Soldier", 3]], 2 if size_small() else 4))
	_box.add_child(Style.gap(9))
	var go := CUI.btn(I18n.t("📡 DEPLOY — MOVE OUT"), Color("#1f4a78"), Color("#8ab8f0"), 14, 22, 8, true, Color.WHITE)
	go.name = "MoveOut"
	go.set_meta("snd", "confirm")
	go.pressed.connect(func() -> void: finale_requested.emit())
	_box.add_child(_center(go))


func _victory() -> void:
	var r: Dictionary = finale if finale is Dictionary else {}
	var meta: Dictionary = TIERS.get(r.get("tier", ""), DEFAULT_TIER)
	var icon := Icons.id_of(meta["emoji"])
	_box = _page.compose(_head(icon if icon != "" else "skull", I18n.t(meta["title"]), Style.ink(Color(meta["color"])), 470), 470)
	_box.add_child(CUI.para(I18n.t(meta["blurb"]), 11, Color("#d2e0c6")))
	if r.get("report") is Dictionary:
		_box.add_child(CUI.report_card(r["report"], I18n.t("FINALE REPORT"), r["report"].get("record")))
	_box.add_child(Style.gap(10))
	var alive := (gs.get("soldiers", []) as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead").size() + (gs.get("reserve", []) as Array).size()
	_box.add_child(_stats([["shield", "Waves", DDifficulty.BALANCE["maxWaves"]], ["crescent", "Days", gs.get("day", 1)], ["skull", "Kills", gs.get("kills", 0)], ["star", "Score", gs.get("score", 0)], ["people", "Survivors", alive],
		["clock", "Play Time", fmt_play_time(gs)], ["helmet", "Soldiers Lost", gs.get("soldiersLost", 0)], ["bust", "Civilians Lost", gs.get("civiliansLost", 0)],
		["truck", "Convoy Cleared", ("%d / 3" % int(r["scenariosCleared"])) if r.has("scenariosCleared") else "—"],
		["syringe", "Vaccine", ("✓" if r.get("vaccineDelivered", false) else "✗") if not r.is_empty() else "—"]], 2 if size_small() else 3))
	_box.add_child(Style.gap(12))
	var again := CUI.btn(I18n.t("↻ NEW OPERATION"), Color("#1f4a78"), Color("#8ab8f0"), 14, 22, 8, true, Color.WHITE)
	again.name = "NewOperation"
	again.set_meta("snd", "confirm")
	again.pressed.connect(func() -> void: new_game_requested.emit())
	_box.add_child(_center(again))
	_box.add_child(Style.gap(8))
	_box.add_child(_center(CUI.donate()))


func _gameover() -> void:
	_box = _page.compose(_head("skull", I18n.t("FORT OMEGA FALLEN"), CUI.BAD, 400), 400)
	_box.add_child(_stats([["crescent", "Days", gs.get("day", 1)], ["shield", "Waves Cleared", int(gs.get("wave", 1)) - 1], ["skull", "Kills", gs.get("kills", 0)], ["star", "Score", gs.get("score", 0)],
		["clock", "Play Time", fmt_play_time(gs)], ["helmet", "Soldiers Lost", gs.get("soldiersLost", 0)], ["bust", "Civilians Lost", gs.get("civiliansLost", 0)]], 2))
	_box.add_child(Style.gap(14))
	var again := CUI.btn(I18n.t("↺ TRY AGAIN"), Color("#7a2018"), Color("#ff9a88"), 14, 26, 8, true, Color.WHITE)
	again.name = "TryAgain"
	again.set_meta("snd", "confirm")
	again.pressed.connect(func() -> void: new_game_requested.emit())
	_box.add_child(_center(again))
