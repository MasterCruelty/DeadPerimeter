extends TestCase
## The look of the screens, as far as numbers can tell: readable texts,
## names that are not cut, pages that rebuild only what changed, the
## city map's labels, icons that leave a mark, the scene behind the title.

const Fixture := preload("res://tests/screens_fixture.gd")


func after_each() -> void:
	I18n.set_lang("en")


func _host(size: Vector2) -> Control:
	var h := Control.new()
	h.size = size
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	return h


func _frames(n: int) -> void:
	for i in n:
		await (Engine.get_main_loop() as SceneTree).process_frame


func test_texts_are_readable() -> void:
	for c: Color in [C.txt, C.acc, C.dng, C.wrn, Color(C.txt, 0.4), Color("#334422"), Color("#882222"), Color("#2a4a8a"), Color.BLACK, Color(C.acc, 0.2)]:
		var o := Style.ink(c)
		check(Style.contrast(o, Style.PAPER) >= 4.5, "%s: %.1f to 1" % [c.to_html(), Style.contrast(o, Style.PAPER)])
		eq(o.a, 1.0, "solid")
	eq(Style.ink(Color.WHITE), Color.WHITE, "a readable colour stays as it is")


## The section tabs are the only buttons that could cut their name.
func test_tabs_are_not_cut() -> void:
	for lang: String in ["en", "it"]:
		I18n.set_lang(lang)
		var host := _host(Vector2(900, 530))
		var s := CommandScreen.new(Fixture.state("late"))
		host.add_child(s)
		await _frames(3)
		var n := 0
		for b: Button in s.find_children("Tab_*", "Button", true, false):
			n += 1
			check(b.text != "", "%s has a name" % b.name)
			var f := b.get_theme_font("font")
			var need := f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + 13 + 4 + b.get_theme_stylebox("normal").get_minimum_size().x
			check(b.size.x >= need - 0.5, "%s %s: %d px of %d" % [lang, b.text, int(b.size.x), int(need)])
		eq(n, 9, "a tab for each section")
		host.queue_free()


func test_page_rebuilds_what_changed() -> void:
	var host := _host(Vector2(900, 530))
	var gs: Dictionary = Fixture.state("rich")
	var s := CommandScreen.new(gs)
	host.add_child(s)
	await _frames(3)
	s.build()
	eq(s.rebuilt, 0, "nothing changed, nothing rebuilt")
	var scroll := s.find_child("Scroll", true, false) as ScrollContainer
	scroll.scroll_vertical = 700
	await _frames(1)
	var at := scroll.scroll_vertical
	check(at > 300, "scrolled")
	check(Command.heal_soldier(gs, 0), "healed")
	s.build()
	check(s.rebuilt >= 1 and s.rebuilt <= 3, "a treatment touches %d sections" % s.rebuilt)
	await _frames(2)
	eq(scroll.scroll_vertical, at, "the page stays where it was")
	I18n.set_lang("it")
	s.build()
	check(s.rebuilt >= 8, "another language: everything (%d)" % s.rebuilt)
	host.queue_free()


func test_focus_survives_a_rebuild() -> void:
	var host := _host(Vector2(900, 530))
	var gs: Dictionary = Fixture.state("rich")
	var s := CommandScreen.new(gs)
	host.add_child(s)
	await _frames(3)
	var b := s.find_child("RepairWall", true, false) as Control
	if check(b != null, "the repair order"):
		b.grab_focus()
		gs["baseHp"] = float(gs["baseHp"]) + 5.0
		s.build()
		await _frames(3)
		var f := host.get_viewport().gui_get_focus_owner()
		check(f != null and f != b and str(f.name) == "RepairWall", "the new button has the focus")
	host.queue_free()


func test_map_names_keep_apart() -> void:
	for lang: String in ["en", "it"]:
		I18n.set_lang(lang)
		var gs: Dictionary = Fixture.state("late")
		for id: String in gs["city"]["locs"]:
			gs["city"]["locs"][id]["discovered"] = true
		for w: float in [860.0, 340.0]:
			var host := _host(Vector2(w, 800))
			var map := CityMap.new(gs["city"], DCity.city_dests(gs), 0, [])
			var box := VBoxContainer.new()
			box.size = Vector2(w, 700)
			box.add_child(map)
			host.add_child(box)
			await _frames(6)
			check(map.labels.size() > 8, "%s %d: %d names" % [lang, int(w), map.labels.size()])
			for i in map.labels.size():
				check(Rect2(Vector2.ZERO, map.size).encloses(map.labels[i]), "%s %d: inside the map" % [lang, int(w)])
				for j in i:
					var both := map.labels[i].intersection(map.labels[j]).get_area()
					check(both <= 0.25 * minf(map.labels[i].get_area(), map.labels[j].get_area()), "%s %d: names %d and %d" % [lang, int(w), i, j])
			host.queue_free()


func test_gear_icons_paint() -> void:
	for id in IconsGear.IDS:
		var t := Icons.texture(id, Vector2i(24, 24))
		if not check(t != null, id):
			continue
		var img := t.get_image()
		var box := img.get_used_rect()
		check(box.size.x >= img.get_width() / 3 and box.size.y >= img.get_height() / 3, "%s fills its square: %s of %s" % [id, box.size, img.get_size()])


static func _run() -> String:
	var d: Dictionary = Game.snapshot(Game.state)
	d.erase("savedAt")
	d.erase("playMs")
	return JSON.stringify(d)


## The staged fight behind the title is a picture: it neither draws from
## the game's random stream nor touches the run.
func test_title_scene_leaves_the_run_alone() -> void:
	Game.new_game()
	var before := _run()
	for mode: String in ["hold", "quiet", "fallen"]:
		Rng.seed_mulberry(5)
		var n := Rng.draws()
		var sc := TitleScene.new(mode)
		var heard := {}
		sc.fired.connect(func(w: String, x: float) -> void:
			heard[w] = true
			check(x > 0.0 and x < 450.0, "from the fort's side"))
		for i in 600:
			sc.step(1000.0 / 60.0)
		eq(heard.size(), 4 if mode == "hold" else 0, "%s: each gun of the picture fires" % mode)
		eq(Rng.draws(), n, "%s: no draw from the game's stream" % mode)
		check((sc.gs["effects"] as Array).size() < 200, "%s: effects do not pile up" % mode)
		sc.free()
	Rng.seed(1, true)
	check(_run() == before, "the run is as it was")
	eq(Settings.graphics, "auto", "nor a setting")


## The sheet of a screen change never takes a click, and goes away.
func test_page_sheet() -> void:
	var host := _host(Vector2(900, 530))
	var was := Motion.still
	Motion.still = false
	Motion.page(host)
	eq(host.get_child_count(), 1)
	eq((host.get_child(0) as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)
	for i in 120:
		await _frames(1)
		if host.get_child_count() == 0:
			break
	Motion.still = true
	Motion.page(host)
	check(host.get_children().all(func(c: Node) -> bool: return c.is_queued_for_deletion()), "none with less motion")
	Motion.still = was
	host.queue_free()
