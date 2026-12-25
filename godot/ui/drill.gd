class_name Drill
extends Control
## The lessons of a first run, one step at a time over the siege and the
## first sortie (data/d_drill.gd); the command center has its own strip.
## Given once per part (Profile "drill"), again when asked for from the
## title. During the siege's first steps nobody attacks: gs.drillHold
## stops the clock of the wave.

const W := 470.0

var part: String
var steps: Array
var at: int = 0
var world: Dictionary
var _since: float = 0.0
var _start: Dictionary = {}
var _label: Label
var _head: Label
var _small := false
var _skip: Button
var _shown: Array = []


static func wanted(p: String) -> bool:
	var d: Dictionary = Profile.data()["drill"]
	return not d.has(p) and (Profile.count("best") == 0 or d.has("again"))


static func done(p: String) -> void:
	Profile.data()["drill"][p] = true
	Profile.save()


static func again() -> void:
	Profile.data()["drill"] = {again = true}
	Profile.save()


static func over_siege(gs: Dictionary) -> Drill:
	var d := Drill.new()
	d.part = "siege"
	d.steps = DDrill.SIEGE
	d.world = gs
	gs["drillHold"] = true
	return d


static func over_sortie(m: Dictionary) -> Drill:
	var d := Drill.new()
	d.part = "sortie"
	d.steps = DDrill.SORTIE
	d.world = m
	return d


func _ready() -> void:
	name = "Drill"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.name = "Card"
	box.add_theme_stylebox_override("panel", Style.box(Color(0.05, 0.075, 0.04, 0.94), Color("#a8c860"), 1, 10, 7, 4))
	box.custom_minimum_size = Vector2(W, 0)
	box.position = Vector2((World.CW - W) / 2.0, 70 if part == "siege" else 74)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(v)
	_head = Style.label("", 9, Color("#c8e08a"), true, 0.06, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(_head)
	_label = Style.label("", 12, Color("#f0f6e4"), true, 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(W - 110.0, 0)
	v.add_child(_label)
	_skip = Button.new()
	_skip.name = "SkipDrill"
	_skip.text = I18n.t("SKIP")
	Style.mbtn(_skip)
	_skip.focus_mode = FOCUS_NONE
	_skip.custom_minimum_size = Vector2(66, CUI.touch_h() if ScreenFit.touch() else 24)
	_skip.size_flags_vertical = SIZE_SHRINK_CENTER
	_skip.pressed.connect(finish)
	h.add_child(_skip)
	fit()
	_begin()


## A phone held upright shows the view small (the HUD stands outside it):
## the card fills its width and its words double.
func fit() -> void:
	var small: bool = get_parent() != null and get_parent().get("hud_out") == true
	if small == _small:
		return
	_small = small
	var w := 880.0 if small else W
	var box: Control = get_node("Card")
	box.custom_minimum_size.x = w
	box.size = Vector2(w, 0)
	box.position.x = (World.CW - w) / 2.0
	_head.add_theme_font_size_override("font_size", 19 if small else 9)
	_label.add_theme_font_size_override("font_size", 25 if small else 12)
	_label.custom_minimum_size.x = w - (190.0 if small else 110.0)
	_skip.add_theme_font_size_override("font_size", 23 if small else 11)
	_skip.custom_minimum_size = Vector2(140, 96) if small else Vector2(66, CUI.touch_h() if ScreenFit.touch() else 24)


func _begin() -> void:
	_since = 0.0
	_start = {}
	if part == "siege":
		_start = {target = world.get("squadTarget"), lane = world.get("squadLane")}
		if at >= DDrill.SIEGE_CALM:
			world["drillHold"] = false
	else:
		var s: Dictionary = world["soldier"]
		_start = {x = float(s["x"]), depth = float(s.get("depth", 0.0))}


## The step's words for the device in use.
func text() -> String:
	var st: Dictionary = steps[at]
	if ScreenFit.touch() and not Pad.active:
		return I18n.t(st["touch"]) if st.has("touch") else I18n.t(st["text"], {k = I18n.t(st["button"])})
	return I18n.t(st["text"], {k = str(st["pad"]) if Pad.active and st.has("pad") else Pad.label(st["k"]) if st.has("k") else ""})


## Has the player done it?
func passed() -> bool:
	match steps[at]["id"]:
		"move": return world.get("squadTarget") != _start["target"] or world.get("squadLane") != _start["lane"]
		"pick": return world.get("selectedSoldierId") != null
		"hold": return SquadOrders._men(world).any(func(s: Dictionary) -> bool: return s.get("hold", false))
		"focus": return world.get("focusId") != null
		"ability": return (world["soldiers"] as Array).any(func(s: Dictionary) -> bool: return s.has("abilAt"))
		"wall": return Siege.ground_soldiers(world).any(func(s: Dictionary) -> bool: return s.get("run", false))
	var s: Dictionary = world["soldier"]
	match steps[at]["id"]:
		"walk": return absf(float(s["x"]) - float(_start["x"])) > 140.0
		"depth": return absf(float(s.get("depth", 0.0)) - float(_start["depth"])) > 14.0
		"sneak": return Stealth.on(world)
		"blade": return s["state"] == "knife"
		"doors": return world.get("room") != null
	return false


## A step of real time; the siege's and the sortie's screens call it
## while they are not paused.
func tick(ms: float) -> void:
	if at >= steps.size():
		return
	_since += ms
	# Long enough to be read, even when it is done at once.
	if (_since > 1400.0 and passed()) or _since > float(steps[at]["max"]):
		at += 1
		if at >= steps.size():
			finish()
			return
		Audio.play({t = "pickup"})
		_begin()
	fit()
	var now := [at, I18n.lang, Pad.active, ScreenFit.touch()]
	if now != _shown:
		_shown = now
		_head.text = "%s %d/%d" % [I18n.t("TRAINING"), at + 1, steps.size()]
		_label.text = text()


func finish() -> void:
	at = steps.size()
	world["drillHold"] = false
	done(part)
	queue_free()
