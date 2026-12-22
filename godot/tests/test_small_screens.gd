extends TestCase
## Small screens: the logical view (ScreenFit), the pages reflowed at a
## phone's width, and the touch buttons of the siege and the sortie.

const Fixture := preload("res://tests/screens_fixture.gd")


func after_each() -> void:
	I18n.set_lang("en")


func test_fit() -> void:
	var f := ScreenFit.fit(Vector2(1800, 1060), 1.0, true, false)
	eq(f["size"], Vector2(900, 530), "a desktop window scales the canvas")
	f = ScreenFit.fit(Vector2(1170, 2532), 3.0, true, true)
	eq(f["size"], Vector2(390, 844), "a phone's page is laid out in CSS pixels")
	f = ScreenFit.fit(Vector2(1170, 2532), 3.0, false, false)
	eq(f["size"], Vector2(900, 530), "no touch buttons for a mouse")
	f = ScreenFit.fit(Vector2(1170, 2532), 3.0, false, true)
	eq(f["canvas"], Rect2(0, 0, 900, 530), "portrait: the canvas on top")
	eq((f["pads"] as Array).size(), 1, "and one pad under it")
	f = ScreenFit.fit(Vector2(2532, 1170), 3.0, false, true)
	eq((f["pads"] as Array).size(), 2, "landscape: a pad on each side")
	check((f["canvas"] as Rect2).position.x > 60, "the canvas between them")
	f = ScreenFit.fit(Vector2(900, 540), 1.0, false, true)
	eq((f["pads"] as Array).size(), 0, "no room: the bar stays in the view")


## Every page at a phone's width: nothing sticks out on the right.
func test_pages_reflow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var host := Control.new()
	tree.root.add_child(host)
	for w: float in [390.0, 360.0]:
		host.size = Vector2(w, 800)
		# As on a phone: larger print and buttons.
		ScreenFit.small_page = true
		for lang: String in ["en", "it"]:
			I18n.set_lang(lang)
			for kind: String in ["title", "command", "late", "expedition", "result", "briefing", "victory", "gameover"]:
				Rng.seed(7, true)
				var gs: Dictionary = Fixture.state("late" if kind == "late" else "rich")
				var s: Control
				match kind:
					"title":
						s = TitleScreen.new()
						s.set("show_help", true)
					"command", "late":
						s = CommandScreen.new(gs)
						s.set("upg_open_id", gs["soldiers"][0]["id"])
						s.set("skill_open_id", gs["soldiers"][1]["id"])
						s.set("radio_open", true)
					"expedition", "result":
						var e := ExpeditionScreen.new(gs)
						if kind == "result":
							e.result = Fixture.result(gs)
						s = e
					_:
						s = EndScreen.new(gs, kind, {tier = "silver", scenariosCleared = 3, vaccineDelivered = true})
				host.add_child(s)
				if kind == "expedition":
					(s as ExpeditionScreen).dest_idx = 0
					(s as ExpeditionScreen).build()
				for i in 4:
					await tree.process_frame
				var worst := 0.0
				var widest := 0.0
				var who := ""
				for n: Node in s.find_children("*", "Control", true, false):
					var c := n as Control
					# The scene behind a title has a viewport of its own.
					if not c.is_visible_in_tree() or c is ScrollBar or c.get_viewport() != s.get_viewport():
						continue
					var over := c.get_global_rect().end.x - w
					worst = maxf(worst, over)
					# What asks for the width: a leaf wider than the page.
					if not (c is Container) and c.get_combined_minimum_size().x > maxf(w - 26, widest):
						widest = c.get_combined_minimum_size().x
						who = "%s %s %d" % [c.get_class(), str(c.get("text")).left(40), int(widest)]
				if worst > 1.0 and who == "":
					for n: Node in s.find_children("*", "Container", true, false):
						if (n as Control).get_combined_minimum_size().x > w - 24:
							who = str(s.get_path_to(n)).right(120)
				check(worst <= 1.0, "%s %s at %d px: %d px too wide (%s)" % [kind, lang, int(w), int(worst), who])
				host.remove_child(s)
				s.queue_free()
	ScreenFit.small_page = false
	host.queue_free()


func test_touch_pad() -> void:
	var gs := Ent.mk_gs()
	Siege.start_wave(gs)
	var s := SiegeScreen.new(gs)
	var specs: Array = s.touch_buttons()
	for pads: Array in [[Rect2(0, 530, 900, 1400)], [Rect2(0, 0, 110, 530), Rect2(1010, 0, 110, 530)]]:
		var boxes := TouchPad.layout(specs, pads)
		for i in boxes.size():
			check(boxes[i].size.x > 40 and boxes[i].size.y > 40, "%s is big enough" % specs[i]["id"])
			var side: int = specs[i].get("side", 0) if pads.size() == 2 else 0
			check((pads[side] as Rect2).encloses(boxes[i]), "%s inside its pad" % specs[i]["id"])
			for j in i:
				check(not boxes[i].intersects(boxes[j]), "%s over %s" % [specs[i]["id"], specs[j]["id"]])
	s.free()


## The title with a saved run fits the canvas without scrolling.
func test_title_fits_the_canvas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var path := Game.save_path
	Game.save_path = DIR + "title.json"
	Game.new_game()
	Game.save_game()
	for lang: String in ["en", "it"]:
		I18n.set_lang(lang)
		var host := Control.new()
		host.size = Vector2(900, 530)
		tree.root.add_child(host)
		var t := TitleScreen.new()
		host.add_child(t)
		for i in 4:
			await tree.process_frame
		var h := (t.get("_center") as Control).get_combined_minimum_size().y
		check(h <= 530, "%s: %d px of 530" % [lang, int(h)])
		host.queue_free()
	Game.clear_save()
	Game.save_path = path


## A phone held upright: what must be read stands under the picture, the
## buttons keep their size below it, and the picture keeps its own band
## wherever there is no room for that.
func test_phone_hud() -> void:
	var gs := Ent.mk_gs()
	Siege.start_wave(gs)
	var s := SiegeScreen.new(gs)
	var specs: Array = s.touch_buttons()
	while specs.size() < 25:
		specs.append({id = "Extra_%d" % specs.size(), text = "Extra"})
	for h: float in [1066.0, 1418.0, 1700.0]:
		var pads := [Rect2(0, 530, 900, h)]
		for n: int in [0, 4, 10, 13, 25]:
			var some := specs.slice(0, n)
			var p := TouchPad.panel(some, pads)
			if n <= 13 or h > 1400.0:
				check(p.size.y >= PhoneHud.LEAST, "%d buttons in %d: the panel shows" % [n, int(h)])
			var boxes := TouchPad.layout(some, pads)
			for i in boxes.size():
				check(boxes[i].size.x * 0.43 >= 44 and boxes[i].size.y * 0.43 >= 44, "%d buttons in %d: big enough" % [n, int(h)])
				check((pads[0] as Rect2).encloses(boxes[i]) and not boxes[i].intersects(p), "%d buttons in %d: clear of the panel" % [n, int(h)])
				for j in i:
					check(not boxes[i].intersects(boxes[j]), "%d over %d" % [i, j])
	check(not TouchPad.panel(specs, [Rect2(0, 530, 900, 360)]).has_area(), "a low pad has the buttons alone")
	check(not TouchPad.panel(specs, [Rect2(0, 0, 110, 530), Rect2(1010, 0, 110, 530)]).has_area(), "none in landscape")
	# With the band goes its sound button: the pad has one.
	var has := func() -> bool: return s.touch_buttons().any(func(b: Dictionary) -> bool: return b["id"] == "Mute")
	check(not has.call(), "the band has the sound button")
	s.hud_outside(true)
	check(has.call(), "the pad has it")
	s.free()


## Mornings are for those who brought the vaccine out.
func test_dawn_for_a_won_run() -> void:
	for q: Array in [["gold", "dawn"], ["silver", "dawn"], ["bronze", "quiet"], ["failure", "quiet"]]:
		var e := EndScreen.new({}, "victory", {tier = q[0]})
		eq(e.scene_mode(), q[1], q[0])
		e.free()
	var b := EndScreen.new({}, "briefing")
	eq(b.scene_mode(), "quiet")
	b.free()


## The headings of the end screens stay over the watchtower: two lines.
func test_end_headings_take_two_lines() -> void:
	for lang: String in ["en", "it"]:
		I18n.set_lang(lang)
		var titles := [I18n.t("FORT OMEGA — FINAL TRANSMISSION"), I18n.t(EndScreen.DEFAULT_TIER["title"])]
		for t: String in EndScreen.TIERS:
			titles.append(I18n.t(EndScreen.TIERS[t]["title"]))
		for t: String in titles:
			for w: float in [342.0, 372.0, 262.0]:
				check(EndScreen.two_lines(t, w) > 17, "%s in %d px" % [t, int(w)])
