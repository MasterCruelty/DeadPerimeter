extends TestCase
## Cinematics: each runs to its end without errors and calls on_done
## once; a skip calls it once; the parameters change what React's do.

var cine: Node
var done: Array = []
var errors: ErrorLog


## Counts the script errors raised while a cinematic draws.
class ErrorLog:
	extends Logger
	var count: int = 0
	var first: String = ""

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT or error_type == ERROR_TYPE_ERROR:
			count += 1
			if first == "":
				first = "%s %s" % [code, rationale]

	func _log_message(_message: String, _error: bool) -> void:
		pass


func before_each() -> void:
	cine = (Engine.get_main_loop() as SceneTree).root.get_node("Cine")
	cine.set("manual_clock", true)
	cine.set("defer_callbacks", false)
	done = []
	errors = ErrorLog.new()
	OS.add_logger(errors)


func after_each() -> void:
	OS.remove_logger(errors)
	eq(errors.count, 0, "script errors (first: %s)" % errors.first)
	if cine.call("is_playing"):
		cine.call("skip")
	cine.set("manual_clock", false)
	cine.set("defer_callbacks", true)


## The next frame: the layers of the picture draw at its end.
func _frame() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame


## Plays `name` to its end in `step` ms frames, each of them drawn;
## returns frames that did not draw to the end.
func _run(cine_name: String, params: Dictionary, step: float = 100.0) -> int:
	var bad := 0
	cine.call("play", cine_name, params, func(r: Dictionary) -> void: done.append(r))
	var guard := 0
	while cine.call("is_playing") and guard < 2000:
		cine.call("step", step)
		await _frame()
		if not cine.get("last_frame_ok"):
			bad += 1
		guard += 1
	return bad


func test_every_cinematic_runs_to_its_end() -> void:
	var cases := {
		intro = {}, defeat = {},
		transmission = {wave = 10},
		evac = {civCount = 3, baseHp = 120, baseMaxHp = 200, reward = {food = 9, medicine = 3, sniperAmmo = 3, materials = 6}},
		extraction = CineExtraction.mk({day = 31}, {tier = "gold", survivors = 4, vaccineDelivered = true},
			[{name = "Alpha", id = 1, weapon = "rifle"}, {name = "Reyes", id = 2, civilian = true, weapon = "pistol"}]),
	}
	for n: String in cases:
		var bad: int = await _run(n, cases[n])
		eq(bad, 0, n + " frames that failed")
		check(not cine.call("is_playing"), n + " ended")
	eq(done.size(), cases.size(), "on_done once each")
	for r: Dictionary in done:
		eq(r["skipped"], false, "%s played out" % r["name"])


func test_extraction_tiers_and_failure_run() -> void:
	for tier: String in ["silver", "bronze", "failure"]:
		var p := CineExtraction.mk({day = 31}, {tier = tier, survivors = 1, vaccineDelivered = tier != "bronze"}, [{name = "Bravo", id = 3}])
		eq(await _run("extraction", p, 250.0), 0, tier)


func test_transmission_waves() -> void:
	for w: int in [20, 25]:
		eq(await _run("transmission", {wave = w}, 250.0), 0, "wave %d" % w)


func test_extraction_params_follow_the_tier() -> void:
	var gold := CineExtraction.mk({}, {tier = "gold", survivors = 5, vaccineDelivered = true}, [])
	var fail := CineExtraction.mk({}, {tier = "failure", survivors = 2, vaccineDelivered = false}, [])
	eq(gold["script"], CineExtraction.SCRIPTS["gold"])
	eq(fail["script"], CineExtraction.SCRIPTS["failure"])
	eq(fail["vaccine"], false)
	eq(fail["survivors"], 2)
	var legacy := CineExtraction.mk({soldiers = [{name = "A", id = 1}, {name = "B", id = 2, state = "dead"}], reserve = [{}, {}]})
	eq(legacy["tier"], "gold")
	eq(legacy["survivors"], 3, "alive + reserve")
	eq((legacy["crew"] as Array).size(), 1)


func test_supply_drop_applies_once_and_caps() -> void:
	var gs := {resources = {ammo = 950, food = 0, sniperAmmo = 90}, pendingTransmission = 10}
	Transmissions.apply_drop(gs, 10)
	eq(gs["resources"]["ammo"], 999)
	eq(gs["resources"]["food"], 100)
	eq(gs["resources"]["sniperAmmo"], 99)
	eq(gs["lastSupplyDrop"]["breakdown"]["ammo"], 49)
	eq(gs["pendingTransmission"], null)
	Transmissions.apply_drop(gs, 10)
	eq(gs["resources"]["food"], 100, "second time: no drop")


func test_skip_and_end_report_once() -> void:
	var calls := [0]
	cine.call("play", "intro", {}, func() -> void: calls[0] += 1)
	cine.call("step", 500.0)
	cine.call("skip")
	cine.call("skip")
	check(not cine.call("is_playing"), "skip ends it")
	eq(calls[0], 1, "on_done once after two skips")
	cine.call("play", "evac", {civCount = 1, reward = {}}, func(r: Dictionary) -> void: done.append(r))
	cine.call("on_click", Vector2(450, 200))
	check(cine.call("is_playing"), "a click off the SKIP button does not skip the evac")
	cine.call("on_click", Vector2(World.CW - 56.0, World.CH - 19.0))
	check(not cine.call("is_playing"), "SKIP button skips the evac")
	eq(done.size(), 1)
	eq(done[0]["skipped"], true)
	cine.call("play", "transmission", {wave = 10}, func(r: Dictionary) -> void: done.append(r))
	cine.call("on_click", Vector2(10, 10))
	eq(done[1]["wave"], 10, "the transmission reports its wave")
	eq(done[1]["supplyDrop"]["ammo"], 100)
	check(not cine.call("is_playing"), "a click anywhere skips the transmission")
	cine.call("play", "defeat", {}, Callable())
	cine.call("on_key")
	check(not cine.call("is_playing"), "a key skips the defeat")


## What the coming seconds need is painted beforehand: playing them then
## paints (almost) nothing new, neither figures nor scenery.
func test_next_shot_is_prepared() -> void:
	var own: Node = (load("res://cine/cine.gd") as GDScript).new()
	(Engine.get_main_loop() as SceneTree).root.add_child(own)
	own.set("manual_clock", true)
	own.set("defer_callbacks", false)
	for n: String in ["defeat", "intro"]:
		SpriteCache.clear()
		own.call("play", n, {})
		var ahead: CanvasItem = (own.get("_view") as Control).get("ahead")
		for i in 4000:
			ahead.queue_redraw()
			await _frame()
			if not _waiting(own) and float(own.get("_ahead_t")) >= 6000.0:
				break
		var painted := SpriteCache.drawn
		var plates := Scenery.painted
		check(painted > 0, "something was painted ahead")
		for i in 58:
			own.call("step", 100.0)
			await _frame()
		check(SpriteCache.drawn - painted <= 3, "%s: %d frames painted during the shots" % [n, SpriteCache.drawn - painted])
		check(Scenery.painted - plates <= 1, "%s: %d plates painted during the shots" % [n, Scenery.painted - plates])
		own.call("skip")
		check(not _waiting(own), "nothing left to paint after the end")
	own.queue_free()


func _waiting(c: Node) -> bool:
	var st: CineStage = c.get("_ahead_stage")
	return not (c.get("_sprite_jobs") as Array).is_empty() or (st != null and not st.jobs.is_empty())


## A cinematic opens on black until its first picture is painted, and
## never waits for long.
func test_opens_on_black_then_lifts() -> void:
	SpriteCache.clear()
	cine.set("manual_clock", false)
	cine.call("play", "intro", {})
	check(cine.get("_opening"), "black at first")
	var t0 := Time.get_ticks_msec()
	while cine.get("_opening") and Time.get_ticks_msec() - t0 < 6000:
		await _frame()
	check(not cine.get("_opening"), "it lifts")
	cine.call("skip")
	cine.set("manual_clock", true)


## Every graphics level draws every kind of shot.
func test_graphics_levels() -> void:
	var was := Gfx.level
	for l: int in [Gfx.LOW, Gfx.MEDIUM, Gfx.HIGH]:
		Gfx.level = l
		eq(await _run("intro", {}, 1700.0), 0, "intro, level %d" % l)
		Gfx.level = l
		eq(await _run("defeat", {}, 1700.0), 0, "defeat, level %d" % l)
		Gfx.level = l
		eq(await _run("extraction", CineExtraction.mk({day = 31}, {tier = "silver", survivors = 2, vaccineDelivered = true}, [{name = "Bravo", id = 3}]), 1700.0), 0, "extraction, level %d" % l)
	Gfx.level = was


## The evacuation copes with none, one and many civilians and with
## parameters left out.
func test_evac_params() -> void:
	for p: Dictionary in [{}, {civCount = 0}, {civCount = 1, reward = {food = 2}}, {civCount = 12, baseHp = 20, baseMaxHp = 200, reward = {}}]:
		eq(await _run("evac", p, 150.0), 0, str(p))


## The scenery of a cinematic is let go when it ends.
func test_plates_are_released() -> void:
	cine.call("play", "intro", {})
	cine.call("step", 200.0)
	await _frame()
	check(Scenery.memory("cine|") > 0, "plates while it plays")
	cine.call("skip")
	eq(Scenery.memory("cine|"), 0, "none after")
