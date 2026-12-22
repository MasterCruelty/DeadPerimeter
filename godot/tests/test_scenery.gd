extends TestCase
## The baked scenery: what the player uses is drawn where the simulation
## has it, every place has its look, layers stay within their budgets.

const MGY := Depth.MGY


func before_each() -> void:
	Gfx.level = Gfx.HIGH
	SpriteCache.set_screen_scale(2.0)


func after_each() -> void:
	Scenery.release("")
	SpriteCache.set_screen_scale(1.0)


func _mission(id: String, seed: int = 11) -> Dictionary:
	Rng.seed_mulberry(seed)
	Game.new_game()
	var gs := Game.state
	DCity.ensure_city(gs)
	gs["city"]["locs"][id]["discovered"] = true
	var dest: Dictionary
	for d: Dictionary in DCity.city_dests(gs):
		if d["locId"] == id:
			dest = d
	return Mission.mk_mission((gs["soldiers"] as Array).slice(0, 3), dest, 8, 2, [])


func _pen(m: Dictionary) -> Scenery.Pen:
	return Scenery.dry_run(Rect2(0, 0, m["W"], 530), func(p: Scenery.Pen) -> void: MissionBack.paint_world(p, m))


func _has(p: Scenery.Pen, r: Rect2, tol: float = 2.0) -> bool:
	for q: Rect2 in p.log:
		if absf(q.position.x - r.position.x) <= tol and absf(q.position.y - r.position.y) <= tol and absf(q.end.x - r.end.x) <= tol and absf(q.end.y - r.end.y) <= tol:
			return true
	return false


func test_doors_stairs_and_floors_where_they_are_used() -> void:
	var doors := 0
	var steps := 0
	for id: String in ["pharm", "police", "compound", "mall"]:
		var m := _mission(id)
		var p := _pen(m)
		for d: Dictionary in m["rdoors"]:
			doors += 1
			check(_has(p, Rect2(float(d["x"]) - 15, MGY - 60, 30, 60)), "%s: room door at %d" % [id, d["x"]])
		for l: Dictionary in m["ladders"]:
			var top := float(l["yTop"])
			if l["type"] != "stairs":
				check(_has(p, Rect2(float(l["x"]) - 6, top - 10, 2, MGY - top + 10)), "%s: ladder at %d" % [id, l["x"]])
				continue
			var sh := (MGY - top) / 6.0
			for i in 6:
				steps += 1
				var a := float(l["x"]) + float(l["slopeDir"]) * i * 12.0
				check(_has(p, Rect2(minf(a, a + float(l["slopeDir"]) * 12.0) - 1, MGY - (i + 1) * sh, 14, 2.2)), "%s: step %d of the stairs at %d" % [id, i, l["x"]])
		for q: Dictionary in m["platforms"]:
			check(_has(p, Rect2(float(q["x"]), float(q["y"]) - 2, float(q["w"]), 1)), "%s: %s at %d" % [id, q["type"], q["x"]])
		for s: Dictionary in m["segs"]:
			for x: float in [float(s["x0"]), float(s["x1"])]:
				check(_has(p, Rect2(x - 30, MGY - 110, 60, 110)), "%s: street entrance at %d" % [id, x])
	check(doors >= 3 and steps >= 24, "the streets have doors and stairs")


func test_furniture_leaves_doors_free() -> void:
	var r := Skyline.rng(3)
	var pen := Scenery.dry_run(Rect2(0, 200, 900, 220), func(p: Scenery.Pen) -> void:
		BuildingArt.furnish(p, r, ["shelf", "lockers", "vending"], 100, 800, MGY - 1, 70.0, [[400.0, 454.0]]))
	check(pen.count > 50, "furnished")
	for q: Rect2 in pen.log:
		check(q.end.x <= 402 or q.position.x >= 452, "nothing before the door")


func test_every_place_and_room_has_a_look() -> void:
	for l: Dictionary in DCity.LOCATIONS:
		check(Places.THEMES.has(l["id"]), "theme of " + str(l["id"]))
	for k: String in Rooms.ROOM_KINDS:
		check(Places.ROOM_INTERIOR.has(k), "room " + k)
	for id: String in Places.THEMES:
		var th: Dictionary = Places.THEMES[id]
		check(MissionBack.NIGHT.has(th["street"]), "sky of " + id)
		check(BuildingArt.FRONT.has(th["front"]), "front of " + id)
		for r: String in th["rooms"]:
			check(Places.INTERIORS.has(r), "%s: interior %s" % [id, r])
	for id: String in Places.INTERIORS:
		var it: Dictionary = Places.INTERIORS[id]
		for f: String in (it["ground"] as Array) + (it["upper"] as Array):
			check(Furniture.WIDTH.has(f), "%s: piece %s" % [id, f])
		for w: String in it["items"]:
			check(Furniture.WALL_WIDTH.has(w), "%s: wall item %s" % [id, w])


func test_streets_differ_and_repeat() -> void:
	var a := Places._plan(_mission("resid", 11))
	var b := Places._plan(_mission("resid", 12))
	var c := Places._plan(_mission("resid", 11))
	check(str(a["gaps"]) != str(b["gaps"]), "two residential streets differ")
	eq(str(a), str(c), "the same street comes back the same")


func test_worlds_draw() -> void:
	var g := Canvas2D.new(RenderingServer.canvas_item_create())
	var m := _mission("pharm")
	var lead: Dictionary = m["soldier"]
	for step in 3:
		g.begin_frame()
		MissionBack.draw(g, m, 1000.0 + step, "sortie_t")
		MissionFront.draw(g, m, 1000.0 + step)
		g.end_frame()
	check(Scenery.memory("sortie_t|") > 0, "the street is held")
	lead["x"] = m["rdoors"][0]["x"]
	lead["depth"] = 10.0
	m["inputInteract"] = true
	Rooms.tick_rooms(m, 2000.0, [lead] + (m["followers"] as Array))
	check(m.get("room") is Dictionary, "in the room")
	g.begin_frame()
	MissionBack.draw(g, m, 2100.0, "sortie_t|room0")
	g.end_frame()
	check(Scenery.memory("sortie_t|room0|") > 0, "the room is painted")
	check(Scenery.memory("sortie_t|2") > 0, "the street waits outside")
	g.begin_frame()
	MissionBack.draw(g, _mission("diner"), 2200.0, "sortie_u")
	g.end_frame()
	eq(Scenery.memory("sortie_t"), 0, "the next sortie frees the last one")
	g.free_items()


func test_near_things_stay_off_the_street() -> void:
	check(MissionFront.NEAR_Y >= MGY + Depth.BAND + 6, "under the front edge")
	for f: Dictionary in Background.STREET_FIRES:
		check(float(f["y"]) < World.lane_y(2), "siege fires burn behind the last lane")


func test_backdrop_without_its_own_cache() -> void:
	var ci := Node2D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ci)
	var drawn := [0]
	ci.draw.connect(func() -> void:
		drawn[0] += 1
		Background.d_bg(ci, Transform2D.IDENTITY, 300.0, 5000.0, null, drawn[0] > 1))
	Background._sky_key = "untouched"
	ci.queue_redraw()
	await (Engine.get_main_loop() as SceneTree).process_frame
	await (Engine.get_main_loop() as SceneTree).process_frame
	eq(drawn[0], 1, "drawn once")
	eq(Background._sky_key, "untouched", "cached = false leaves the cache alone")
	ci.queue_redraw()
	await (Engine.get_main_loop() as SceneTree).process_frame
	await (Engine.get_main_loop() as SceneTree).process_frame
	check(Background._sky_key != "untouched", "the siege uses it")
	ci.queue_free()


func test_roof_flames_are_uneven_with_soft_feet() -> void:
	var bed := Scenery.FlameBed.new()
	bed.add(Vector2(50, 100), 20.0, 40.0, 0.0, 0.0)
	eq(bed._pts[0], Vector2(40, 60), "top left")
	eq(bed._pts[5], Vector2(60, 100), "foot right")
	eq(bed._cols[5].a, 0.0, "the foot fades out")
	eq(bed._cols[0].a, 1.0)


func test_scenery_budgets() -> void:
	for id: String in Background.LAYERS:
		Background.layer(id)
	for st in 3:
		Base.texture(st)
	check(Scenery.memory() < 32 << 20, "siege layers: %.1f MB" % (Scenery.memory() / 1048576.0))
	Scenery.release("")
	for id: String in ["compound", "hospital"]:
		var m := _mission(id)
		for job: Callable in MissionBack.prewarm_jobs(m, "sortie_b"):
			job.call()
		check(Scenery.memory() < 44 << 20, "%s street: %.1f MB" % [id, Scenery.memory() / 1048576.0])
		Scenery.release("")
		for c in int(float(m["W"]) / MissionBack.CHUNK):
			var p := Scenery.dry_run(Rect2(c * MissionBack.CHUNK, 0, MissionBack.CHUNK, 530), func(q: Scenery.Pen) -> void: MissionBack.paint_world(q, m))
			check(p.count < 9000, "%s chunk %d: %d shapes" % [id, c, p.count])
	Gfx.level = Gfx.MEDIUM
	var mm := _mission("compound")
	for job: Callable in MissionBack.prewarm_jobs(mm, "sortie_b"):
		job.call()
	check(Scenery.memory() < 26 << 20, "medium street: %.1f MB" % (Scenery.memory() / 1048576.0))
	Gfx.level = Gfx.HIGH
