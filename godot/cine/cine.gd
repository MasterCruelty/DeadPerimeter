extends Node
## Cinematics (autoload `Cine`): the opening intro, the transmissions at
## waves 10/20/25, the helicopter evac, the extraction and the defeat.
##
## Screens ask for a cinematic by name and get called back once when it
## ends, played out or skipped (Space / Enter / Esc; a click on SKIP for
## the intro, the defeat and the evac; a click anywhere for the
## transmission and the extraction, as in the React build).
##
## The cinematic draws on its own canvas layer above everything, through
## Canvas2D (cine/canvas2d.gd), the scene code being a line-by-line port
## of src/render/{intro,defeat,evac,extraction,transmission}.js. Sounds
## go to Audio.play with the React soundQ events, radio lines to
## Audio.speak.
##
## params per cinematic (what the React build passed in):
##   intro        {}
##   defeat       {}
##   transmission {wave}                      lines and drop: Transmissions
##   evac         {civCount, baseHp, baseMaxHp, reward = {food, medicine, sniperAmmo, materials}}
##   extraction   CineExtraction.mk(gs, result, party): {tier, crew, survivors, vaccine, day}
##
## on_done takes no argument, or one: {name, skipped} plus, for the
## transmission, {wave, supplyDrop}. What the React finish* functions did
## to the game state stays with the caller (Transmissions.apply_drop for
## the drop; the evac rewards; the victory / game-over routing).

signal finished(name: String)
## Lines Central Command speaks during a transmission, for the radio log
## ({line, name, who, npc}).
signal radio_logged(entry: Dictionary)

const NAMES := ["intro", "transmission", "evac", "extraction", "defeat"]
## The loops a cinematic may have started; stopped when it ends.
const STOP_LOOPS := [{t = "heliStop"}, {t = "windStop"}, {t = "cityHumStop"}, {t = "staticStop"}]

var _layer: CanvasLayer
var _view: CineView
var _name: String = ""
var _state: Dictionary = {}
var _on_done: Callable = Callable()
var _start_ms: float = 0.0
## Tests drive the clock with step(); the game uses the wall clock.
var manual_clock: bool = false
## on_done runs after the frame (true) or at once (tests).
var defer_callbacks: bool = true
var _clock: float = 100000.0
## True when the last frame was drawn to its end (tests).
var last_frame_ok: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Canvas2D.bake_host = self
	_layer = CanvasLayer.new()
	_layer.layer = 100
	_layer.visible = false
	add_child(_layer)
	_view = CineView.new()
	_view.cine = self
	_layer.add_child(_view)
	_dev_url_hook.call_deferred()


## Web build, for checks: ?cine=<name>[&at=<ms>][&wave=..] plays a
## cinematic on load (from <at> ms in) and publishes the frame rate in
## window.dpCine. Without the parameter it does nothing.
func _dev_url_hook() -> void:
	if not OS.has_feature("web"):
		return
	var q := str(JavaScriptBridge.eval("location.search", true))
	var m := RegEx.create_from_string("[?&]cine=([a-z]+)").search(q)
	if m == null:
		return
	var at := RegEx.create_from_string("[?&]at=([0-9]+)").search(q)
	var params := {wave = 10, civCount = 4, baseHp = 150, baseMaxHp = 200, reward = {food = 12, medicine = 4, sniperAmmo = 4, materials = 8}}
	if m.get_string(1) == "extraction":
		params = CineExtraction.mk({day = 31}, {tier = "gold", survivors = 4, vaccineDelivered = true}, [{name = "Alpha", id = 1}, {name = "Bravo", id = 2}])
	play(m.get_string(1), params)
	if at != null:
		_start_ms -= float(at.get_string(1))
		_state["startedAt"] = _start_ms
	_dev_fps = true


var _dev_fps: bool = false
var _dev_t: float = 0.0


## Starts a cinematic (ending any that is playing, which calls its
## on_done first).
func play(cine_name: String, params: Dictionary = {}, on_done: Callable = Callable()) -> void:
	if is_playing():
		_finish(true)
	if not NAMES.has(cine_name) or (cine_name == "transmission" and not Transmissions.DATA.has(int(params.get("wave", 0)))):
		push_warning("unknown cinematic %s" % cine_name)
		_done_later(cine_name, on_done, {name = cine_name, skipped = true})
		return
	_name = cine_name
	_on_done = on_done
	_state = params.duplicate(true)
	if cine_name == "transmission":
		var wave := int(params["wave"])
		_state["wave"] = wave
		_state["data"] = (Transmissions.DATA[wave] as Dictionary).duplicate(true)
		_state["lineIdx"] = 0
	if cine_name == "extraction" and not _state.has("script"):
		_state = CineExtraction.mk({}, {}, []).merged(_state, true)
	_state["soundQ"] = []
	_start_ms = _now_ms()
	_state["startedAt"] = _start_ms
	_layer.visible = true
	_view.begin()
	_hide_scene(true)
	_start_ahead()
	_render()


func is_playing() -> bool:
	return _name != ""


func current() -> String:
	return _name


## Duration in ms of the cinematic now playing.
func duration() -> float:
	match _name:
		"intro": return CineIntro.INTRO_DURATION
		"defeat": return CineDefeat.DEFEAT_DURATION
		"evac": return CineEvac.EVAC_DURATION
		"extraction": return float(_state.get("durMs", CineExtraction.EXTRACTION_DURATION))
		"transmission": return float((_state["data"] as Dictionary)["durMs"])
	return 0.0


## Ends the cinematic now, as its skip does.
func skip() -> void:
	if is_playing():
		_finish(true)


## Advances the manual clock (tests) and draws a frame.
func step(ms: float) -> void:
	_clock += ms
	if is_playing():
		_tick()


func _now_ms() -> float:
	return _clock if manual_clock else Time.get_ticks_usec() / 1000.0


func _process(delta: float) -> void:
	if is_playing() and not manual_clock:
		_tick()
	if _dev_fps:
		_dev_t += delta
		if _dev_t >= 0.5:
			_dev_t = 0.0
			JavaScriptBridge.eval("window.dpCine = {fps: %d, t: %d, name: '%s', calls: %d, cpu: %.1f}" % [Engine.get_frames_per_second(), int(elapsed()), _name, _view.ctx.calls if _view.ctx != null else 0, _dev_render_ms])


func _tick() -> void:
	var now := _now_ms()
	var elapsed := now - _start_ms
	_render()
	if not is_playing():
		return
	if elapsed >= duration():
		_finish(false)
	elif not manual_clock:
		_look_ahead()


func elapsed() -> float:
	return _now_ms() - _start_ms if is_playing() else 0.0


var _dev_render_ms: float = 0.0


func _render() -> void:
	var u0 := Time.get_ticks_usec()
	var now := _now_ms()
	last_frame_ok = false
	var ctx := _view.ctx
	ctx.begin_frame()
	ctx.fill_style = Color.BLACK
	ctx.fill_rect(0, 0, World.CW, World.CH)
	_scene(ctx, _state, now)
	if _name == "extraction":
		_speak_script(_state.get("script", []), now)
	elif _name == "transmission":
		_speak_transmission(now)
	if _name == "evac":
		_evac_skip(ctx)
	ctx.end_frame()
	last_frame_ok = true
	var q: Array = _state.get("soundQ", [])
	for e: Variant in q:
		if e is Dictionary:
			Audio.play(e)
	q.clear()
	_dev_render_ms = lerpf(_dev_render_ms, (Time.get_ticks_usec() - u0) / 1000.0, 0.2)


func _scene(ctx: Canvas2D, state: Dictionary, now: float) -> void:
	match _name:
		"intro": CineIntro.d_intro_scene(ctx, state, now)
		"defeat": CineDefeat.d_defeat_scene(ctx, state, now)
		"evac": CineEvac.d_evac_scene(ctx, state, now)
		"extraction": CineExtraction.d_extraction_scene(ctx, state, now)
		"transmission": CineTransmission.d_transmission_scene(ctx, state, now)


# ── Rehearsal ──────────────────────────────────────────────────────
#
# A new shot brings characters and backdrops nobody has painted yet;
# painting them all in its first frame held the picture for seconds. So
# the scene is played ahead on a dry canvas (its own copy of the state,
# no sound, nothing drawn), which lists what the coming seconds need,
# and that is painted a few milliseconds per frame.

## How far ahead (ms), the step between the moments looked at, and the
## time per frame to spend on it.
const LOOK_AHEAD := 6000.0
const LOOK_STEP := 90.0
const LOOK_BUDGET_MS := 7.0

## True while the scene code runs for a later moment: it must not speak.
var rehearsing: bool = false
var _ahead: Dictionary = {}
var _ahead_ctx: Canvas2D
var _ahead_t: float = 0.0
var _sprite_jobs: Array[Callable] = []


func _start_ahead() -> void:
	_drop_ahead()
	_ahead = _state.duplicate(true)
	_ahead_t = 0.0


func _drop_ahead() -> void:
	_ahead = {}
	_sprite_jobs.clear()
	Canvas2D.drop_jobs()
	SpriteCache.forget_asked()


func _look_ahead() -> void:
	if _ahead.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var at := elapsed()
	if _ahead_t < at:
		_ahead_t = at + LOOK_STEP
	while (Time.get_ticks_usec() - t0) / 1000.0 < LOOK_BUDGET_MS:
		if not Canvas2D.jobs.is_empty():
			(Canvas2D.jobs.pop_front() as Callable).call()
		elif not _sprite_jobs.is_empty():
			(_sprite_jobs.pop_front() as Callable).call()
		elif _ahead_t < minf(at + LOOK_AHEAD, duration()):
			_rehearse(_ahead_t)
			_ahead_t += LOOK_STEP
		else:
			return


func _rehearse(at_ms: float) -> void:
	if _ahead_ctx == null:
		_ahead_ctx = Canvas2D.new()
		_ahead_ctx.dry = true
		_ahead_ctx._owner_groups = false
	rehearsing = true
	SpriteCache.later = _sprite_jobs
	_ahead_ctx.begin_frame()
	_scene(_ahead_ctx, _ahead, _start_ms + at_ms)
	SpriteCache.later = null
	rehearsing = false
	(_ahead.get("soundQ", []) as Array).clear()


## Fires each scripted line the first time its offset is reached
## (the frame loop of DeadPerimeter.jsx).
func _speak_transmission(now: float) -> void:
	var off := now - _start_ms
	var lines: Array = (_state["data"] as Dictionary)["lines"]
	while int(_state["lineIdx"]) < lines.size() and off >= float(lines[int(_state["lineIdx"])]["at"]):
		var l: Dictionary = lines[int(_state["lineIdx"])]
		Audio.speak(l["text"], {}, {npc = "command", pitch = l["pitch"]})
		radio_logged.emit({line = l["text"], name = "Central Command", who = {npc = "command"}, npc = true})
		_state["lineIdx"] = int(_state["lineIdx"]) + 1


func _speak_script(script: Array, now: float) -> void:
	var off := now - _start_ms
	var i := int(_state.get("lineIdx", 0))
	while i < script.size() and off >= float(script[i]["at"]):
		var l: Dictionary = script[i]
		Audio.speak(l["text"], {}, {pitch = l["pitch"], speaker = l["speaker"]})
		i += 1
	_state["lineIdx"] = i


## The evac's SKIP (an HTML button under the canvas in React).
func _evac_skip(ctx: Canvas2D) -> void:
	var b := Rect2(World.CW - 96.0, World.CH - 30.0, 80.0, 22.0)
	_state["_skipBtn"] = {x = b.position.x, y = b.position.y, w = b.size.x, h = b.size.y}
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.5)
	ctx.fill_rect(b.position.x, b.position.y, b.size.x, b.size.y)
	ctx.stroke_style = C.uib
	ctx.line_width = 1.0
	ctx.stroke_rect(b.position.x, b.position.y, b.size.x, b.size.y)
	ctx.fill_style = C.acc
	ctx.font = "bold 11px monospace"
	ctx.text_align = "center"
	ctx.fill_text(I18n.t("SKIP →"), b.position.x + 40.0, b.position.y + 15.0)
	ctx.text_align = "left"


var _hidden_scene: CanvasItem


## The screen under a cinematic is covered: stop drawing it meanwhile
## (it would cost as much GPU time as the cinematic itself).
func _hide_scene(hide: bool) -> void:
	if hide:
		var cs := get_tree().current_scene as CanvasItem
		if cs != null and cs.visible:
			cs.visible = false
			_hidden_scene = cs
	elif _hidden_scene != null:
		if is_instance_valid(_hidden_scene):
			_hidden_scene.visible = true
		_hidden_scene = null


## Space / Enter / Esc.
func on_key() -> void:
	skip()


## A click or tap at `p` (logical pixels).
func on_click(p: Vector2) -> void:
	if not is_playing():
		return
	if _name == "transmission" or _name == "extraction":
		skip()
		return
	var b: Dictionary = _state.get("_skipBtn", {})
	if not b.is_empty() and Rect2(b["x"], b["y"], b["w"], b["h"]).has_point(p):
		skip()


func _finish(skipped: bool) -> void:
	var cine_name := _name
	var cb := _on_done
	var result := {name = cine_name, skipped = skipped}
	if cine_name == "transmission":
		result["wave"] = _state["wave"]
		result["supplyDrop"] = (_state["data"] as Dictionary).get("supplyDrop", {})
	_name = ""
	_on_done = Callable()
	_state = {}
	_drop_ahead()
	# A skip mid-scene would otherwise leave the rotor / wind / static
	# loops running; the radio voice stops too.
	for e: Dictionary in STOP_LOOPS:
		Audio.play(e)
	if Audio.has_method("stop_speech"):
		Audio.call("stop_speech")
	_view.end()
	_layer.visible = false
	_hide_scene(false)
	_done_later(cine_name, cb, result)


func _done_later(cine_name: String, cb: Callable, result: Dictionary) -> void:
	if not defer_callbacks:
		if cb.is_valid():
			if cb.get_argument_count() >= 1:
				cb.call(result)
			else:
				cb.call()
		finished.emit(cine_name)
		return
	if cb.is_valid():
		if cb.get_argument_count() >= 1:
			cb.call_deferred(result)
		else:
			cb.call_deferred()
	finished.emit.call_deferred(cine_name)


## The full-screen control the cinematic draws on and takes input from.
class CineView:
	extends Control
	var cine: Node
	var ctx: Canvas2D

	func _init() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_STOP
		focus_mode = FOCUS_ALL

	func begin() -> void:
		if ctx == null:
			ctx = Canvas2D.new(get_canvas_item())
		show()
		grab_focus()

	func end() -> void:
		if ctx != null:
			ctx.begin_frame()
			ctx.end_frame()
		hide()

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			cine.call("on_click", mb.position)
			accept_event()

	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		var k := e as InputEventKey
		if k != null and k.pressed and not k.echo and k.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			cine.call("on_key")
			get_viewport().set_input_as_handled()
