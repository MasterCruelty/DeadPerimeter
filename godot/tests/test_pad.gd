extends TestCase
## The gamepad: buttons as keys on the sortie, cursor and orders in the
## siege, buttons reached by the D-pad in the menus.


func _press(b: JoyButton, down: bool = true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Pad._input(e)


func _tap(b: JoyButton) -> void:
	_press(b)
	_press(b, false)


func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Pad._input(e)
	Pad._process(0.016)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _add(c: Control) -> void:
	_root().add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The headless window is small, and other tests leave their own view.
func before_each() -> void:
	_root().content_scale_size = Vector2i(900, 530)
	_root().size = Vector2i(900, 530)


func after_each() -> void:
	Pad._leave()


func test_sortie() -> void:
	var gs := Ent.mk_gs()
	var dest: Dictionary = DCity.city_dests(gs)[0]
	var scr := SortieScreen.start(gs, [gs["soldiers"][0]["id"]], dest["locId"], 2, {dest = dest, quests = [], free = true})
	_add(scr)
	eq(Pad.map(), "sortie")
	eq(Pad.label("E"), "E", "keyboard names until the pad is touched")
	_axis(JOY_AXIS_LEFT_X, 0.2)
	check(not Pad.active, "a loose stick does not count")
	_axis(JOY_AXIS_LEFT_X, 0.9)
	check(Pad.active and scr._hold["right"], "walks right")
	eq(Pad.label("E"), "Y")
	_axis(JOY_AXIS_LEFT_X, -0.9)
	check(scr._hold["left"] and not scr._hold["right"], "and turns")
	_press(JOY_BUTTON_DPAD_LEFT)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	check(scr._hold["left"], "the D-pad still holds it")
	_press(JOY_BUTTON_DPAD_LEFT, false)
	check(not scr._hold["left"], "let go")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check(scr._hold["shoot"], "fires")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check(not scr._hold["shoot"], "stops")
	for q: Array in [[JOY_BUTTON_A, "inputJump"], [JOY_BUTTON_B, "inputRoll"], [JOY_BUTTON_X, "inputMelee"], [JOY_BUTTON_Y, "inputInteract"], [JOY_BUTTON_LEFT_SHOULDER, "inputGrenade"],
			[JOY_BUTTON_RIGHT_SHOULDER, "inputReload"], [JOY_BUTTON_DPAD_UP, "inputSwap"], [JOY_BUTTON_DPAD_DOWN, "inputSneak"]]:
		scr.m[q[1]] = false
		_tap(q[0])
		check(scr.m[q[1]], q[1])
	_axis(JOY_AXIS_LEFT_X, 0.9)
	_tap(JOY_BUTTON_START)
	check(scr.paused, "START pauses")
	Pad._process(0.016)
	check(not scr._hold["right"], "a pause lets the stick go")
	eq(Pad.map(), "menu")
	_tap(JOY_BUTTON_START)
	check(not scr.paused, "and resumes")
	var k := InputEventKey.new()
	k.keycode = KEY_A
	k.pressed = true
	Pad._input(k)
	check(not Pad.active, "back to the keyboard")
	scr.free()


func test_siege() -> void:
	var gs := Ent.mk_gs()
	Siege.start_wave(gs)
	var scr := SiegeScreen.new(gs)
	_add(scr)
	eq(Pad.map(), "siege")
	var g := Siege.ground_soldiers(gs)
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	eq(gs["selectedSoldierId"], g[0]["id"], "RB: the first")
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	eq(gs["selectedSoldierId"], g[1]["id"], "the next")
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	eq(gs["selectedSoldierId"], g[0]["id"], "LB: back")
	_tap(JOY_BUTTON_B)
	check(SquadOrders.holding(gs), "B: hold")
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	check(scr._hold["right"], "right stick pans")
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	check(not scr._hold["right"], "")
	var was := Pad.at
	_axis(JOY_AXIS_LEFT_X, 1.0)
	check(Pad.at.x > was.x, "the cursor moves")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_tap(JOY_BUTTON_START)
	check(scr.paused, "START pauses")
	scr.free()


func test_menu() -> void:
	# Screens other tests are still letting go of.
	var others := _root().get_children().filter(func(n: Node) -> bool: return n is Control and (n as Control).visible)
	for n: Control in others:
		n.visible = false
	var page := Control.new()
	_add(page)
	var hit := []
	for i in 3:
		var b := Button.new()
		b.position = Vector2(100, 100 + i * 60)
		b.size = Vector2(200, 40)
		b.disabled = i == 1
		b.pressed.connect(func() -> void: hit.append(i))
		page.add_child(b)
	eq(Pad.map(), "menu")
	Pad.at = Vector2(200, 20)
	_tap(JOY_BUTTON_DPAD_DOWN)
	eq(Pad.at, Vector2(200, 120), "the first button")
	_tap(JOY_BUTTON_DPAD_DOWN)
	eq(Pad.at, Vector2(200, 240), "past the one that is off")
	_tap(JOY_BUTTON_A)
	eq(hit, [2], "pressed")
	page.free()
	for n: Control in others:
		n.visible = true


func test_every_line_is_translated() -> void:
	var it: String = FileAccess.get_file_as_string("res://i18n/translations.json")
	for id: String in Pad.HELP:
		for s: String in Pad.HELP[id]:
			check(it.contains(JSON.stringify(s)), s)
