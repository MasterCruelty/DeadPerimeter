extends TestCase
## Playing the game as a whole: a scripted run on the real screens, the
## replay against the React modules, what survives closing the page, and
## the keys and fingers of the siege and the sortie.

const Campaign := preload("res://tests/campaign.gd")
const REF := "res://tests/fixtures/campaign_ref.json"

var _path: String
var _records: String


func before_each() -> void:
	_path = Game.save_path
	_records = Report.records_path
	Report.records_path = "user://tests/play_records.json"
	Game.save_path = "user://tests/play.json"
	Game.clear_save()
	Cine.defer_callbacks = true


func after_each() -> void:
	Game.clear_save()
	Game.save_path = _path
	Report.records_path = _records
	I18n.set_lang("en")
	Settings.set_graphics("auto")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Four days, sorties, saves and reloads through main.tscn.
func test_short_run() -> void:
	Rng.seed(1, true)
	I18n.set_lang("it")
	I18n.missing = {}
	var c := Campaign.new()
	c.reload_every = 1
	await c.begin(_tree(), "careful")
	eq(await c.run(5), "stopped", "four days played")
	await c.close()
	for p in c.problems:
		check(false, p)
	check(c.seen.has("sortie success"), "went out and came back")
	check(c.seen.has("reload"), "went on from the save")
	# Names of guns and people stay as they are.
	for s: String in I18n.missing:
		check(not I18n.has_lang("it") or not _is_prose(s), "no Italian for \"%s\"" % s)
	I18n.missing = null


static func _is_prose(s: String) -> bool:
	var words := RegEx.create_from_string("[a-z]{3,}").search_all(s)
	for w: Dictionary in DWeapons.WPN.values():
		if w["name"] == s:
			return false
	return words.size() >= 3


## The same random stream and the same player as campaign-ref.mjs on the
## React modules: every number of every sortie and day must agree.
func test_replay_matches_react() -> void:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REF))
	for row: Array in ref["sorties"]:
		var got: Array = Campaign.new().one_sortie(row[0], int(row[1]), int(ref["wave"]))
		eq(JSON.stringify(JSON.parse_string(JSON.stringify(got))), JSON.stringify(row), "sortie %s #%d" % [row[0], int(row[1])])
	for run: Dictionary in ref["runs"]:
		var c := Campaign.new()
		c.replay = true
		c.quiet = true
		c.draw = false
		c.reload_every = 0
		Rng.seed_mulberry(int(run["seed"]))
		await c.begin(_tree(), run["style"])
		await c.run(int(run["until"]))
		await c.close()
		var want: Array = run["days"]
		eq(c.rows.size(), want.size(), "days of %s" % run["style"])
		for i in mini(c.rows.size(), want.size()):
			if not eq(JSON.stringify(JSON.parse_string(JSON.stringify(c.rows[i]))), JSON.stringify(want[i]), "%s day %d" % [run["style"], i + 1]):
				break
	Rng.seed(1, true)


## Closing the page after wave 30 or before a transmission loses nothing.
func test_reload_at_story_points() -> void:
	Game.new_game()
	Game.state["wave"] = 31
	Game.save_game()
	check(Game.load_game(), "loads")
	eq(Game.state["phase"], "vaccine-briefing", "wave 30 cleared: back to the briefing")
	Game.new_game()
	Game.state["wave"] = 10
	Game.state["pendingTransmission"] = 10
	Game.save_game()
	Game.load_game()
	eq(Game.state.get("pendingTransmission"), 10, "the transmission is still to come")
	Transmissions.apply_drop(Game.state, 10)
	Game.save_game()
	Game.load_game()
	eq(Game.state.get("pendingTransmission"), null, "and comes once")


func _siege() -> SiegeScreen:
	Game.new_game()
	Siege.start_wave(Game.state)
	var s := SiegeScreen.new(Game.state)
	_tree().root.add_child(s)
	s.frozen = true
	return s


static func _key(code: Key, down: bool = true, physical: Key = KEY_NONE) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = physical if physical != KEY_NONE else code
	k.pressed = down
	return k


func test_siege_controls() -> void:
	var s := _siege()
	var gs := s.gs
	# Orders while paused, as in the React build.
	s.toggle_pause()
	s.click(Vector2(500, World.lane_y(2) - 5))
	check(gs.get("squadTarget") != null, "a click while paused still moves the squad")
	s.toggle_pause()
	s.call("_unhandled_key_input", _key(KEY_KP_2))
	eq(gs["selectedSoldierId"], Siege.ground_soldiers(gs)[1]["id"], "keypad digits select")
	Siege.toggle_speed(gs)
	gs["phase"] = "management"
	Siege.start_wave(gs)
	eq(int(gs["speed"]), 2, "2x stays on for the next wave")
	s.call("_unhandled_key_input", _key(KEY_D))
	s.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not s._hold["right"], "a key held while the tab goes away is let go")
	s.queue_free()
	await _tree().process_frame


func test_siege_mouse() -> void:
	var s := _siege()
	var gs := s.gs
	s.click(Hud.HUD_RADAR.position + Vector2(Hud.HUD_RADAR.size.x * 0.9, 5))
	check(float(gs["cameraX"]) > 600, "the radar moves the camera")
	var sound := Settings.sound
	s.click(Hud.HUD_MUTE.get_center())
	check(Settings.sound != sound, "the HUD speaker mutes")
	s.click(Hud.HUD_MUTE.get_center())
	s.click(Hud.HUD_SPEED.get_center())
	eq(int(gs["speed"]), 2, "the HUD speed button")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = Vector2(300, 300)
	var under := Siege.screen_to_world(gs, wheel.position).x
	s.call("_gui_input", wheel)
	check(Siege.zoom_of(gs) > 1.0, "the wheel zooms in")
	check(absf(Siege.screen_to_world(gs, wheel.position).x - under) < 1.0, "around the pointer")
	for k: Key in [KEY_PLUS, KEY_MINUS, KEY_MINUS, KEY_MINUS, KEY_MINUS]:
		s.call("_unhandled_key_input", _key(k))
	check(Siege.zoom_of(gs) <= 1.0, "the keys zoom out again")
	s.queue_free()
	await _tree().process_frame


## The trader's dialog: Y / N on the keyboard, the two buttons.
func test_trade_dialog() -> void:
	var offer: Dictionary = DExpeditions.TRADE_OFFERS[0]
	var res: String = (offer["give"] as Dictionary).keys()[0]
	var price := int(offer["give"][res])
	for how: String in ["Y", "N", "click"]:
		Rng.seed(3, true)
		Game.new_game()
		Game.state["wave"] = 2
		var s := SortieScreen.start(Game.state, [Game.state["soldiers"][0]["id"]], "conv", 2, {free = true})
		_tree().root.add_child(s)
		s.frozen = true
		var m := s.m
		m["encounter"] = {type = "trader", x = 400.0, resolved = false, humanIds = [901], offer = offer}
		m["humans"] = [{id = 901, x = 400.0, depth = 20.0, hp = 50.0, maxHp = 50.0, weapon = "pistol", maxAmmo = 12, ammo = 8, state = "idle", hostile = false, facing = -1, activated = false, walkPhase = 0.0, hurtTimer = 0.0, civilian = false, bandit = false, lastShot = 0.0, reloadStart = 0.0, deadAt = 0.0}]
		m["dialog"] = {type = "trade", offer = m["encounter"]["offer"]}
		for i in 100:
			await _tree().process_frame
			if (m["dialog"] as Dictionary).has("_buttons"):
				break
		Game.state["resources"][res] = 100
		if how == "click":
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = true
			mb.position = ((m["dialog"]["_buttons"] as Dictionary)["accept"] as Rect2).get_center()
			s.call("_gui_input", mb)
		else:
			s.call("_unhandled_key_input", _key(KEY_Y if how == "Y" else KEY_N))
		eq(m["dialog"], null, "%s closes the dialog" % how)
		eq(int(Game.state["resources"][res]), 100 if how == "N" else 100 - price, "%s: the price" % how)
		eq((m["humans"] as Array).size(), 1 if how == "N" else 0, "%s: the camp" % how)
		if how == "N":
			check(m["humans"][0]["hostile"], "refused: they turn hostile")
		s.queue_free()
		await _tree().process_frame


func test_placement_by_keyboard() -> void:
	Game.new_game()
	var s := SiegeScreen.new(Game.state, "barricade")
	_tree().root.add_child(s)
	var x0 := float(s.placement()["mouseWorldX"])
	s.call("_unhandled_key_input", _key(KEY_RIGHT))
	for i in 10:
		s.call("_process", 0.05)
	s.call("_unhandled_key_input", _key(KEY_RIGHT, false))
	check(float(s.placement()["mouseWorldX"]) > x0 + 100, "the arrow moves the ghost")
	# main.gd swaps the screen inside the signal; no error may follow.
	s.placement_done.connect(func(_built: bool) -> void: _tree().root.remove_child(s))
	s.call("_unhandled_key_input", _key(KEY_ENTER))
	eq((Game.state["barricades"] as Array).size(), 1, "Enter builds")
	s.queue_free()
	await _tree().process_frame


func test_key_layouts() -> void:
	eq(Keys.code(_key(KEY_Y, true, KEY_Z)), KEY_Y, "the letter on the key, not its place")
	eq(Keys.code(_key(0x0444 as Key, true, KEY_A)), KEY_A, "Cyrillic: the place of the key")
	eq(Keys.code(_key(KEY_LEFT)), KEY_LEFT)
	eq(Keys.digit(_key(KEY_3)), 2)


func test_sortie_fingers() -> void:
	Rng.seed(3, true)
	Game.new_game()
	Game.state["wave"] = 2
	var ids: Array = [Game.state["soldiers"][0]["id"]]
	var s := SortieScreen.start(Game.state, ids, "conv", 2, {free = true})
	_tree().root.add_child(s)
	var finger := func(i: int, x: float, down: bool) -> void:
		var t := InputEventScreenTouch.new()
		t.index = i
		t.position = Vector2(x, 300)
		t.pressed = down
		s.call("_gui_input", t)
	finger.call(0, 850.0, true)
	finger.call(1, 450.0, true)
	check(s._hold["tright"] and s._hold["tshoot"], "walk with one finger, fire with another")
	finger.call(1, 450.0, false)
	check(s._hold["tright"] and not s._hold["tshoot"], "letting go of fire does not stop the walk")
	finger.call(0, 850.0, false)
	check(not s._hold["tright"], "and then stand")
	# The mouse event the engine makes from the same touch does not fire.
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = Vector2(850, 300)
	mb.device = InputEvent.DEVICE_ID_EMULATION
	s.call("_gui_input", mb)
	check(not s._hold["mouse"], "walking does not shoot")
	# Every label of the touch buttons can be drawn.
	for b: Dictionary in s.touch_buttons():
		for r: Variant in RichLine._runs(b["text"]):
			if r is Dictionary:
				check(r["icon"] != "", "%s has an icon" % b["id"])
			else:
				for i in str(r).length():
					check(Style.bold().has_char(str(r).unicode_at(i)), "%s: glyph %s" % [b["id"], str(r)[i]])
	s.queue_free()
	await _tree().process_frame


func test_graphics_setting() -> void:
	var seen := []
	for i in 4:
		seen.append(Settings.graphics)
		Settings.set_graphics(Settings.next_graphics())
	eq(seen, ["auto", "high", "medium", "low"], "the button goes round")
	eq(Settings.graphics, "auto")
	I18n.set_lang("it")
	Settings.set_graphics("low")
	eq(TitleScreen.graphics_label(), "🌆 GRAFICA: BASSA")


## Retained groups freed by a resize are not touched afterwards (the
## runner fails a test on an engine error).
func test_canvas_groups_after_resize() -> void:
	var host := Control.new()
	_tree().root.add_child(host)
	var g := Canvas2D.new(host.get_canvas_item())
	var keep := SpriteCache.screen_scale()
	for k: float in [1.0, 2.0, 1.0]:
		SpriteCache.set_screen_scale(k)
		g.begin_frame()
		g.group("test", func(c: Canvas2D) -> void: c.fill_rect(0, 0, 5, 5))
		g.end_frame()
	check(true, "drawn at three scales")
	g.free_items()
	Canvas2D.clear_groups()
	SpriteCache.set_screen_scale(keep)
	host.queue_free()
	await _tree().process_frame


## React saves of every age: older ones lack the fields added since. Each
## missing field, one at a time, and the oldest shape of all, must still
## load, show the command center, fight a wave and save again.
func test_old_react_saves() -> void:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/siege_ref.json"))
	var full: Dictionary = ref["reactSave"]
	var cases: Array = [["nothing missing", full]]
	var core := ["v", "savedAt", "day", "wave", "baseHp", "baseMaxHp", "resources", "soldiers"]
	var oldest := {}
	for k: String in full:
		if k in core:
			oldest[k] = full[k]
			continue
		var d := full.duplicate(true)
		d.erase(k)
		cases.append(["no " + k, d])
	oldest = oldest.duplicate(true)
	oldest["resources"] = {food = 40, ammo = 60, medicine = 3, materials = 9}
	for sol: Dictionary in oldest["soldiers"]:
		for k: String in sol.keys():
			if not k in ["id", "name", "weapon", "hp", "maxHp", "state", "x", "lane"]:
				sol.erase(k)
	cases.append(["the oldest shape", oldest])
	for c: Array in cases:
		ReactImport.fake_storage = {"dead-perimeter-save-v3": JSON.stringify(c[1])}
		Game.clear_save()
		DirAccess.remove_absolute("user://tests/imp.cfg")
		check(ReactImport.import_save(Game.save_path, "user://tests/imp_rec.json", "user://tests/imp.cfg"), "%s: imported" % c[0])
		if not check(Game.load_game(), "%s: loads" % c[0]):
			continue
		var s := CommandScreen.new(Game.state)
		_tree().root.add_child(s)
		_tree().root.remove_child(s)
		s.free()
		Siege.start_wave(Game.state)
		for i in 600:
			Siege.step(Game.state)
		Game.state["phase"] = "management"
		check(Game.save_game() and Game.load_game(), "%s: saves again" % c[0])
	ReactImport.fake_storage = null


## The queue of frames to paint holds one screen's needs, not the run's.
func test_prewarm_queue_does_not_pile_up() -> void:
	Game.new_game()
	Prewarm.queue_siege(Game.state)
	var n := Prewarm.pending()
	Prewarm.queue_siege(Game.state)
	eq(Prewarm.pending(), n, "queued twice, kept once")
	Prewarm.clear()
