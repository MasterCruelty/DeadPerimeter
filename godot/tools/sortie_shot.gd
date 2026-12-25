extends SceneTree
## A sortie at a given moment, and frame-rate counts (needs a display or xvfb-run):
##
##   xvfb-run -s "-screen 0 1920x1080x24" godot --path godot -s res://tools/sortie_shot.gd -- \
##     --dest pharm --seed 11 --out /tmp/s.png [--steps '[...]'] [--fps 240] [--nofx 1] [--lang it]
##
## --dest: a city location id, "compound" (the Compact assault) or
## --party 5: how many go out.
## "finale" (the vaccine acts; --act 0..2). --seed seeds the replay
## generator (Rng.seed_mulberry).
## --steps: a JSON list run before the shot, each one of
##   {"hold": ["right", "shoot"], "ms": 2000}   simulate with keys held
##   {"tp": 900, "d": 20}                       put the lead there
##   {"press": "inputGrenade"}                  a one-shot input
##   {"wake": 1}                                wake every zombie
##   {"heat": 2.5}                              how awake the street is
##   {"room": 0}                                into the street's door n
##   {"top": 1}                                 the lead on the first floor
##   {"state": "won"}                           end the sortie
##   {"defendAgo": 46000}                       the hold started that long ago
##   {"kill": 1}                                every zombie down
##   {"trade": 0}                               the trade dialog, offer n
##   {"toast": "Nest burned"}                   an objective's toast
##   {"cond": "night"}                          the sortie's condition
##   {"sneak": 1}                               on tiptoe, all the dead asleep
##   {"cond": "strike", "left": 0}              bombs in that many ms
##   {"side": "nest"}                           a side objective by the lead

var _o := {case = "", dest = "pharm", seed = "11", out = "sortie.png", steps = "[]", fps = "0", nofx = "0", lang = "", act = "0", wave = "8", pause = "0", quality = "high", touch = "0", weather = ""}
var _f := 0
var _t0 := 0
var _scr: Control


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		_o[a[i].trim_prefix("--")] = a[i + 1]


func _cls(n: String) -> GDScript:
	return load({Rng = "res://core/rng.gd", Mission = "res://sim/sortie/mission.gd", SortieScreen = "res://ui/sortie_screen.gd",
		Prewarm = "res://render/prewarm.gd", Rooms = "res://sim/sortie/rooms.gd", DCity = "res://data/d_city.gd"}[n])


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		if _o["touch"] != "0":   # the buttons of a touch screen, with a phone's --resolution
			(load("res://ui/screen_fit.gd") as GDScript).set("fake_touch", true)
		change_scene_to_file("res://scenes/main.tscn")
	elif _f == 4:
		if _o.has("pad"):
			root.get_node("Pad").call("_enter")
		(load("res://render/gfx.gd") as GDScript).call("choose", _o["quality"])
		if _o["lang"] != "":
			(root.get_node("I18n") as Node).call("set_lang", _o["lang"])
		var game: Node = root.get_node("Game")
		game.call("new_game")
		var gs: Dictionary = game.get("state")
		gs["wave"] = int(_o["wave"])
		gs["day"] = int(_o["wave"])
		gs["weather"] = _o["weather"]
		_cls("Rng").call("seed_mulberry", int(_o["seed"]))
		var S := _cls("SortieScreen")
		if _o["case"] != "":
			# The street of a reference case (tests/fixtures/sortie_ref.json),
			# built exactly as in fixtures/sortie_ref.json.
			var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/sortie_ref.json"))
			for c: Dictionary in ref["cases"]:
				if c["name"] == _o["case"]:
					var cgs: Dictionary = (c["gs"] as Dictionary).duplicate(true)
					_cls("Rng").call("seed_mulberry", int(c["seed"]))
					_cls("Rng").call("uid")
					var mm: Dictionary = _cls("Mission").call("mk_mission", (cgs["soldiers"] as Array).slice(0, 3), (c["dest"] as Dictionary).duplicate(true), int(c["wave"]), 2, ["improvedMags"])
					_scr = S.new()
					_scr.set("gs", gs)
					_scr.set("m", mm)
		elif _o["dest"] == "finale":
			gs["wave"] = 30
			_scr = S.call("start_vaccine", gs, 3)
			var camp: Dictionary = _scr.get("campaign")
			for i in int(_o["act"]):
				var mm: Dictionary = camp["current"]
				mm["state"] = "won"
				mm["_vaccineCollected"] = true
				mm["_vaccineCarrierId"] = mm["soldier"]["id"]
				load("res://sim/sortie/vaccine_campaign.gd").call("advance", camp, gs)
			_scr.set("m", camp["current"])
			_scr.call("_checkpoint_banner")
		else:
			_cls("DCity").call("ensure_city", gs)
			if gs["city"]["locs"].has(_o["dest"]):
				gs["city"]["locs"][_o["dest"]]["discovered"] = true
			if _o.has("party"):
				_cls("Rng").call("bump_uid", 1000)
				for i in int(_o["party"]) - (gs["soldiers"] as Array).size():
					(gs["soldiers"] as Array).append((load("res://sim/entities.gd") as GDScript).call("mk_soldier", ["Echo", "Foxtrot"][i], "rifle", 200.0, 100, 1))
			var ids: Array = (gs["soldiers"] as Array).slice(0, int(_o.get("party", 3))).map(func(x: Dictionary) -> Variant: return x["id"])
			_scr = S.call("start", gs, ids, _o["dest"], 3, {free = true})
		var m: Dictionary = _scr.get("m")
		_run_steps(m, gs, JSON.parse_string(_o["steps"]))
		if _o["case"] != "":
			m["radioMsg"] = null
		current_scene.call("_swap", _scr)
		_cls("Prewarm").call("run", 1e9)
	elif _f == 6:
		_scr.set("_warm_until", 0.0)
		if _o["nofx"] == "1":
			(_scr.get("_post") as CanvasItem).visible = false
		if _o["fps"] == "0":
			_scr.set("frozen", true)
		if _o["pause"] == "1":
			_scr.call("toggle_pause")
		_t0 = Time.get_ticks_usec()
	elif _o["fps"] != "0" and _f == 6 + int(_o["fps"]):
		print("fps %.1f script %.1f ms zombies %d textures %.0f MB" % [float(_o["fps"]) / ((Time.get_ticks_usec() - _t0) / 1e6), _scr.get("script_ms"), (_scr.get("m")["zombies"] as Array).size(), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	elif _f == (6 + int(_o["fps"]) + 2 if _o["fps"] != "0" else 6 + 20):
		var img := root.get_texture().get_image()
		print(error_string(img.save_png(_o["out"])), " ", _o["out"], " ", img.get_size())
		quit()
	return false


func _run_steps(m: Dictionary, gs: Dictionary, steps: Variant) -> void:
	var M := _cls("Mission")
	var t := 10000.0
	m["simNow"] = t
	for st: Dictionary in steps if steps is Array else []:
		if st.has("tp"):
			m["soldier"]["x"] = float(st["tp"])
			m["soldier"]["depth"] = float(st.get("d", m["soldier"].get("depth", 30)))
			var i := 1
			for f: Dictionary in m["followers"]:
				f["x"] = float(st["tp"]) - 36 * i
				i += 1
		if st.has("cond"):
			m["cond"] = st["cond"]
			m["dark"] = st["cond"] == "night"
			if st["cond"] == "strike":
				m["strike"] = {ms = 90000.0, left = float(st.get("left", 60000.0)), next = 0.0, shells = []}
		if st.has("sneak"):
			m["sneak"] = true
			for z: Dictionary in m["zombies"]:
				z["activated"] = false
		if st.has("side"):
			m["side"] = {type = st["side"], x = float(m["soldier"]["x"]) + 130.0, depth = 26.0, hp = 60.0, maxHp = 100.0, nextSpawn = 1e12, spawned = 0, progress = 0.0, state = "active", timeLimit = 60000.0}
		if st.has("heat"):
			m["heat"] = float(st["heat"])
		if st.has("wake"):
			for z: Dictionary in m["zombies"]:
				z["activated"] = true
		if st.has("room"):
			var door: Dictionary = m["rdoors"][int(st["room"])]
			m["soldier"]["x"] = door["x"]
			m["soldier"]["depth"] = 10.0
			m["inputInteract"] = true
			var party: Array = [m["soldier"]] + (m["followers"] as Array)
			_cls("Rooms").call("tick_rooms", m, t, party)
		if st.has("top"):
			var p: Dictionary = m["platforms"][0]
			m["soldier"]["x"] = float(p["x"]) + 120
			m["soldier"]["standingY"] = float(p["y"]) - 400.0
			m["soldier"]["depth"] = 0.0
		if st.has("defendAgo"):
			m["defendStartedAt"] = t - float(st["defendAgo"])
		if st.has("kill"):
			for z: Dictionary in m["zombies"]:
				z["hp"] = 0.0
				z["state"] = "dead"
				z["deadAt"] = t - 1000
		if st.has("trade"):
			var offers: Array = (load("res://data/tables/expeditions.gd") as GDScript).get_script_constant_map()["TRADE_OFFERS"]
			m["dialog"] = {type = "trade", offer = offers[int(st["trade"])]}
		if st.has("toast"):
			m["objToast"] = {title = "OBJECTIVE COMPLETE", text = st["toast"], ok = true, at = t - 400}
		if st.has("press"):
			m[st["press"]] = true
		if st.has("state"):
			m["state"] = st["state"]
			m["endedAt"] = t - 1000
		if st.has("ms"):
			var hold: Array = st.get("hold", [])
			var n := int(float(st["ms"]) / (1000.0 / 60.0))
			for k in n:
				m["inputLeft"] = hold.has("left")
				m["inputRight"] = hold.has("right")
				m["inputUp"] = hold.has("up")
				m["inputDown"] = hold.has("down")
				m["inputShoot"] = hold.has("shoot")
				t += 1000.0 / 60.0
				M.call("update_mission", m, t, 1000.0 / 60.0)
				(m["soundQ"] as Array).clear()
				if m["state"] != "active":
					break
	m["simNow"] = t
