extends Node
## Cinematics (autoload `Cine`): the opening intro, the transmissions at
## waves 10/20/25, the helicopter evac, the extraction and the defeat.
##
## Screens ask for a cinematic by name and get called back once when it
## ends, played out or skipped (Space / Enter / Esc; a click on SKIP for
## the intro, the defeat and the evac; a click anywhere for the
## transmission and the extraction, as in the React build).
##
## The cinematic draws on its own canvas layer above everything, on a
## CineStage (cine/stage.gd): layers of scenery and figures under one
## camera, the light and grading of the game, the lettering on top. The
## stories, timings, texts and sounds are those of the React build
## (src/render/{intro,defeat,evac,extraction,transmission}.js). Sounds go
## to Audio.play with the React soundQ events, radio lines to Audio.speak.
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

## Before its first frame: the root fits the view to it.
signal started(name: String)
signal finished(name: String)
## Lines Central Command speaks during a transmission, for the radio log
## ({line, name, who, npc}).
signal radio_logged(entry: Dictionary)

const NAMES := ["intro", "transmission", "evac", "extraction", "defeat"]
## The loops a cinematic may have started; stopped when it ends.
const STOP_LOOPS := [{t = "heliStop"}, {t = "windStop"}, {t = "cityHumStop"}, {t = "staticStop"},
	{t = "loopStop", n = "crowd"}, {t = "loopStop", n = "fire"}, {t = "loopStop", n = "engine"}, {t = "loopStop", n = "night"}]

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
## The score has started (with the picture, not behind the dark).
var _scored: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	_dev_fps = q.contains("cinestats")
	var m := RegEx.create_from_string("[?&]cine=([a-z]+)").search(q)
	if m == null:
		return
	var at := RegEx.create_from_string("[?&]at=([0-9]+)").search(q)
	var params := {wave = 10, civCount = 4, baseHp = 150, baseMaxHp = 200, reward = {food = 12, medicine = 4, sniperAmmo = 4, materials = 8}}
	if m.get_string(1) == "extraction":
		params = CineExtraction.mk({day = 31}, {tier = "gold", survivors = 4, vaccineDelivered = true}, [{name = "Alpha", id = 1}, {name = "Bravo", id = 2}])
	play(m.get_string(1), params)
	if at != null:
		_held_at = float(at.get_string(1))
		_hold_clock()
	_dev_fps = true


var _dev_fps: bool = false
var _dev_t: float = 0.0
var _dev_black: bool = false


## Starts a cinematic (ending any that is playing, which calls its
## on_done first).
func play(cine_name: String, params: Dictionary = {}, on_done: Callable = Callable()) -> void:
	if is_playing():
		_finish(true)
	if not NAMES.has(cine_name) or (cine_name == "transmission" and not Transmissions.DATA.has(int(params.get("wave", 0)))):
		push_warning("unknown cinematic %s" % cine_name)
		_done_later(cine_name, on_done, {name = cine_name, skipped = true})
		return
	if _ready_key != _key_of(cine_name, params) or _ready_shelf != SpriteCache.shelf_scale() and _ready_shelf > 0.0:
		forget_prepared()
	_name = cine_name
	_on_done = on_done
	_state = _first_state(cine_name, params)
	started.emit(cine_name)
	_state["soundQ"] = []
	_start_ms = _now_ms()
	_state["startedAt"] = _start_ms
	_held_at = 0.0
	_layer.visible = true
	_view.begin()
	_hide_scene(true)
	_ready_key = ""
	_scored = false
	_start_ahead()
	_render()


static func _first_state(cine_name: String, params: Dictionary) -> Dictionary:
	var st := params.duplicate(true)
	if cine_name == "transmission":
		var wave := int(params["wave"])
		st["wave"] = wave
		st["data"] = (Transmissions.DATA[wave] as Dictionary).duplicate(true)
		st["lineIdx"] = 0
	if cine_name == "extraction" and not st.has("script"):
		st = CineExtraction.mk({}, {}, []).merged(st, true)
	st["soundQ"] = []
	return st


func is_playing() -> bool:
	return _name != ""


func current() -> String:
	return _name


## Duration in ms of the cinematic now playing.
func duration() -> float:
	return _length(_name, _state)


static func _length(cine_name: String, st: Dictionary) -> float:
	match cine_name:
		"intro": return CineIntro.INTRO_DURATION
		"defeat": return CineDefeat.DEFEAT_DURATION
		"evac": return CineEvac.EVAC_DURATION
		"extraction": return float(st.get("durMs", CineExtraction.EXTRACTION_DURATION))
		"transmission": return float((st["data"] as Dictionary)["durMs"])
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


const LEAST_MS := 10.5
var _since: float = 0.0


func _process(delta: float) -> void:
	if is_playing() and not manual_clock:
		# A 60 or 90 Hz screen gets every frame, a faster one every second
		# or third.
		_since += delta * 1000.0
		if _since < LEAST_MS:
			return
		_frame_ms = _since
		_since = 0.0
		if _opening:
			_hold_clock()
		if not _opening and elapsed() > 900.0:
			Gfx.adapt(_frame_ms)
		_tick()
	elif not is_playing() and _ready_key != "":
		_prepare_frame(delta * 1000.0)
	if _dev_fps:
		_dev_t += delta
		if _dev_t >= 0.5 or _opening != _dev_black:
			_dev_black = _opening
			_dev_t = 0.0
			JavaScriptBridge.eval("window.dpCine = {fps: %d, t: %d, name: '%s', level: %d, black: %s, cpu: %.1f}" % [Engine.get_frames_per_second(), int(elapsed()), _name, Gfx.level, _opening, _dev_render_ms])


func _tick() -> void:
	var now := _now_ms()
	var elapsed := now - _start_ms
	_render()
	if not is_playing():
		return
	if elapsed >= duration():
		_finish(false)
	elif not manual_clock:
		_backstage_item().queue_redraw()


func elapsed() -> float:
	return _now_ms() - _start_ms if is_playing() else 0.0


var _dev_render_ms: float = 0.0


func _render() -> void:
	var u0 := Time.get_ticks_usec()
	var now := _now_ms()
	last_frame_ok = false
	var st := _view.stage
	var ctx := st.hud
	CineTitles.bar_h = 0.0
	st.begin()
	ctx.begin_frame()
	if not _opening or _warming > 0:
		_scene(_name, st, _state, now)
	if _name == "extraction":
		_speak_script(_state.get("script", []), now)
	elif _name == "transmission":
		_speak_transmission(now)
	if _opening:
		CineTitles.black(ctx, 1.0)
		CineTitles.waiting(ctx, _name, _state, now - _black_ms)
	elif now - _open_at < OPEN_FADE:
		CineTitles.black(ctx, 1.0 - (now - _open_at) / OPEN_FADE)
		CineTitles.waiting(ctx, _name, _state, 0.0)
	st.end(now)
	_view.fit_bars()
	ctx.end_frame()
	last_frame_ok = true
	if not _opening and not _scored:
		_scored = true
		Audio.cue("extraction_failure" if _name == "extraction" and _state.get("tier") == "failure" else _name, elapsed() / 1000.0)
	var q: Array = _state.get("soundQ", [])
	# Positions in the sounds are those of the picture, 900 wide.
	Audio.listener_x = 450.0
	Audio.listener_zoom = 1.0
	for e: Variant in q:
		if e is Dictionary:
			Audio.play(e)
	q.clear()
	_dev_render_ms = lerpf(_dev_render_ms, (Time.get_ticks_usec() - u0) / 1000.0, 0.2)


func _scene(cine_name: String, st: CineStage, state: Dictionary, now: float) -> void:
	match cine_name:
		"intro": CineIntro.draw(st, state, now)
		"defeat": CineDefeat.draw(st, state, now)
		"evac": CineEvac.draw(st, state, now)
		"extraction": CineExtraction.draw(st, state, now)
		"transmission": CineTransmission.draw(st, state, now)


# ── Painting ahead ─────────────────────────────────────────────────
#
# A new shot brings characters and scenery nobody has painted yet;
# painting them all in its first frame held the picture for seconds. So
# the scene is played ahead on a dry stage (its own copy of the state, no
# sound, nothing drawn), which lists what the coming seconds need, and
# that is painted a few milliseconds per frame.
#
# The first shot has nobody ahead of it. The screen before may have
# prepared it (prepare()); what is still missing is painted behind a dark
# screen, CineTitles.waiting, for MAX_WAIT at most: after that the
# picture comes up and the rest fills in.

## How far ahead (ms) and the step between the moments looked at: shorter
## than a frame of a fall (80 ms).
const LOOK_AHEAD := 6000.0
const LOOK_STEP := 75.0
## Time per frame to spend on it: this much, or a share of a slow frame.
const LOOK_BUDGET_MS := 7.0
const LOOK_SHARE := 0.12
## With less than this painted ahead (ms) it hurries.
const LOOK_NEAR := 1500.0
const OPEN_BUDGET_MS := 40.0
## Painting stops here so the picture can be tried under the dark, and
## that ends at MAX_WAIT whatever is missing.
const OPEN_MAX := 1200.0
const MAX_WAIT := 2200.0
## What it waits for: the pictures of the first moments (ms).
const OPEN_SHOWN := 360.0
const OPEN_FADE := 500.0
const WARM_FRAMES := 4
## Frames this slow at the opening cost a graphics level at once ("auto").
const WARM_SLOW_MS := 60.0
## After a start with pictures missing they pop in for this long.
const FILL_MS := 1600.0

## prepare(): how much of the cinematic (ms), how much scenery (bytes),
## and the rest after a job, in lengths of that job.
const READY_MS := 3000.0
const READY_BYTES := 28 << 20
const READY_REST := 4.0
## Nothing is painted for this long after the player did something (ms):
## one large picture can hold a frame for half a second.
const READY_QUIET := 1500.0

## True while the scene code runs for a later moment: it must not speak.
var rehearsing: bool = false
var _ahead: Dictionary = {}
var _ahead_name: String = ""
var _ahead_start: float = 0.0
var _ahead_stage: CineStage
var _ahead_t: float = 0.0
var _sprite_jobs: Array[Callable] = []
var _fill_jobs: Array[Callable] = []
var _opening: bool = false
var _open_at: float = 0.0
## When the dark came up; the scene's clock stands at _held_at meanwhile.
var _black_ms: float = 0.0
var _held_at: float = 0.0
var _warming: int = 0
var _warm_ms: float = 0.0
var _frame_ms: float = 16.0
var _ready_key: String = ""
var _ready_shelf: float = 0.0
var _ready_done: bool = false
var _rest_ms: float = 0.0
var _backstage: Node2D


static func _key_of(cine_name: String, params: Dictionary) -> String:
	return "%s%s" % [cine_name, params.get("wave", "")]


## Paints the first seconds of a cinematic that is likely to come next, a
## job now and then while the present screen runs. The frames go in the
## sprite cache like any other; the scenery is dropped by
## forget_prepared() or when another cinematic plays.
func prepare(cine_name: String, params: Dictionary = {}) -> void:
	var key := _key_of(cine_name, params)
	if is_playing() or key == _ready_key:
		return
	forget_prepared()
	_ready_key = key
	_ready_done = false
	_ready_shelf = _shelf()
	_rest_ms = 600.0
	_set_ahead(cine_name, _first_state(cine_name, params), 0.0)


## A hand on the mouse, the keys or the screen: preparing waits.
func _input(_e: InputEvent) -> void:
	if _ready_key != "" and not _ready_done:
		_rest_ms = maxf(_rest_ms, READY_QUIET)


func forget_prepared() -> void:
	if _ready_key == "":
		return
	_ready_key = ""
	_drop_ahead()
	Scenery.release("cine|")
	SpriteCache.drop_shelf()


## True when all that prepare() was asked for is painted.
func is_prepared() -> bool:
	return _ready_key != "" and _ready_done


## The scale cinematics play at, if this screen (a page on a phone) has
## another; 0 = the same.
func _shelf() -> float:
	var s := SpriteCache.step_of(ScreenFit.scale_of(Vector2(get_tree().root.size), ScreenFit.CANVAS))
	return 0.0 if s == SpriteCache.screen_scale() else s


func _prepare_frame(delta_ms: float) -> void:
	_rest_ms -= delta_ms
	if _ready_done or _rest_ms > 0.0 or Engine.get_process_frames() - SpriteCache.queue_ran < 3:
		return
	if _shelf() != _ready_shelf:
		# The window changed size: from the start.
		var n := _ahead_name
		var st := _ahead
		forget_prepared()
		prepare(n, st)
		return
	_backstage_item().queue_redraw()


func _prepare_step() -> void:
	var t0 := Time.get_ticks_usec()
	if ShaderWarm.pending():
		ShaderWarm.step()
		_rest_ms = 250.0
		return
	SpriteCache.use_shelf(_ready_shelf)
	if not _next_job():
		if _ahead_t < READY_MS and Scenery.memory("cine|") < READY_BYTES:
			_rehearse(_ahead_t)
			_ahead_t += LOOK_STEP
		else:
			_ready_done = true
	SpriteCache.use_shelf(0.0)
	_rest_ms = (Time.get_ticks_usec() - t0) / 1000.0 * READY_REST


## An item nobody sees: what the rehearsal draws on.
func _backstage_item() -> Node2D:
	if _backstage == null:
		_backstage = Node2D.new()
		_backstage.draw.connect(func() -> void:
			if is_playing():
				_look_ahead()
			elif _ready_key != "":
				_prepare_step()
			RenderingServer.canvas_item_clear(_backstage.get_canvas_item()))
		add_child(_backstage)
	return _backstage


func _set_ahead(cine_name: String, st: Dictionary, start: float) -> void:
	_ahead = st
	_ahead_name = cine_name
	_ahead_start = start
	_ahead["startedAt"] = start
	_ahead_t = 0.0


func _start_ahead() -> void:
	_drop_ahead()
	_set_ahead(_name, _state.duplicate(true), _start_ms)
	_opening = not manual_clock
	_black_ms = _now_ms()
	_open_at = _start_ms - (OPEN_FADE if manual_clock else 0.0)


## The story starts when the picture does: a slow machine misses nothing.
func _hold_clock() -> void:
	_start_ms = _now_ms() - _held_at
	_state["startedAt"] = _start_ms
	_ahead_start = _start_ms
	_ahead["startedAt"] = _start_ms


func _drop_ahead() -> void:
	_ahead = {}
	_opening = false
	_warming = 0
	_sprite_jobs.clear()
	_fill_jobs.clear()
	CineStage.fill = null
	SpriteCache.forget_asked()
	if _ahead_stage != null:
		_ahead_stage.forget_asked()


## Paints the next thing on the lists, false when there is none.
func _next_job() -> bool:
	for list: Array in [_fill_jobs, _ahead_stage.jobs if _ahead_stage != null else [], _sprite_jobs]:
		if not list.is_empty():
			(list.pop_front() as Callable).call()
			return true
	return false


## Called while the hidden item draws: the scene's layers draw on it when
## they are rehearsed.
func _look_ahead() -> void:
	if _ahead.is_empty():
		return
	var waited := _now_ms() - _black_ms
	if _opening and waited > MAX_WAIT:
		_lift(true)
		return
	if _warming > 0:
		_lift()
		return
	if CineStage.fill != null and _now_ms() - _open_at > FILL_MS:
		CineStage.fill = null
	var t0 := Time.get_ticks_usec()
	var at := elapsed()
	var budget := OPEN_BUDGET_MS if _opening else clampf(_frame_ms * LOOK_SHARE, LOOK_BUDGET_MS, 40.0)
	if not _opening and _ahead_t < at + LOOK_NEAR:
		budget *= 1.7
	if _ahead_t < at and not _opening:
		_ahead_t = at + LOOK_STEP
	var scenery := Scenery.painted
	while (Time.get_ticks_usec() - t0) / 1000.0 < budget:
		if _next_job():
			if Scenery.painted != scenery:
				# The GPU paints it with this frame: one is enough.
				break
		elif _opening and _ahead_t > _held_at + OPEN_SHOWN:
			_lift()
			return
		elif _ahead_t < minf(at + LOOK_AHEAD, duration()):
			_rehearse(_ahead_t)
			_ahead_t += LOOK_STEP
		else:
			return
	if _opening and waited > OPEN_MAX:
		_lift()


## The picture is drawn under the dark for a few frames first: what a
## texture or a shader costs on its first use is paid where nobody sees
## it, and a machine too slow for the graphics level is known before the
## picture comes up rather than after seconds of it. `at_once`: no more tries.
func _lift(at_once: bool = false) -> void:
	_warming += 1
	if _warming == WARM_FRAMES - 1:
		_warm_ms = _frame_ms
	if _warming < WARM_FRAMES and not at_once:
		return
	var cost := minf(_warm_ms, _frame_ms) if _warming >= WARM_FRAMES else _frame_ms if _warming > 1 else 0.0
	if cost > WARM_SLOW_MS and Gfx.level > Gfx.LOW:
		var was := Gfx.level
		# Far too slow: medium, about half the cost, would not do either.
		var to := Gfx.LOW if cost > WARM_SLOW_MS * 4.0 else was - 1
		for i in 60:
			if Gfx.adapt(cost) and Gfx.level <= to:
				break
		if Gfx.level != was and not at_once:
			# Low is the last one: nothing left to find out.
			_warming = WARM_FRAMES - 2 if Gfx.level == Gfx.LOW else 1
			return
	_opening = false
	_warming = 0
	_open_at = _now_ms()
	CineStage.fill = _fill_jobs


func _rehearse(at_ms: float) -> void:
	if _ahead_stage == null:
		_ahead_stage = CineStage.new()
		_ahead_stage.hud = Canvas2D.new()
		_ahead_stage.hud.dry = true
		_ahead_stage.hud._owner_groups = false
	rehearsing = true
	_ahead_stage.hud.begin_frame()
	_ahead_stage.begin()
	_scene(_ahead_name, _ahead_stage, _ahead, _ahead_start + at_ms)
	SpriteCache.later = _sprite_jobs
	_ahead_stage.run_dry(_backstage_item())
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
		Audio.speak(l["text"], {}, {npc = "command"} if l["speaker"] == "Command" else {pitch = l["pitch"], name = l["speaker"]})
		i += 1
	_state["lineIdx"] = i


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
	Audio.cue_stop()
	Audio.stop_speech()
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


## The full-screen control the cinematic draws on and takes input from:
## the world, the light pass over it, the lettering.
class CineView:
	extends Control
	var cine: Node
	var stage: CineStage
	var _hud: Control
	var _window: Control
	var _world: Node2D

	## Leaves out what the bars cover.
	func fit_bars() -> void:
		var h := floorf(CineTitles.bar_h)
		_window.position = Vector2(0, h)
		_window.size = Vector2(World.CW, World.CH - 2.0 * h)
		_world.position = Vector2(0, -h)

	func _init() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_STOP
		focus_mode = FOCUS_ALL

	func begin() -> void:
		if stage == null:
			_build()
		Gfx.settle()
		stage.hide_all()
		show()
		grab_focus()

	func _build() -> void:
		_window = Control.new()
		_window.clip_contents = true
		_window.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_window)
		_world = Node2D.new()
		_window.add_child(_world)
		var post := ColorRect.new()
		_fill(post)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://render/postfx.gdshader")
		post.material = mat
		var over := Node2D.new()
		add_child(over)
		_hud = Control.new()
		_fill(_hud)
		stage = CineStage.new(_world, post, over)
		stage.hud = Canvas2D.new(_hud.get_canvas_item())

	func _fill(c: Control) -> void:
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)

	func end() -> void:
		if stage != null:
			stage.hud.begin_frame()
			stage.hud.end_frame()
			stage.clear()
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
