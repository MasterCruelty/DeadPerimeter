extends SceneTree
## Screenshot of the siege at a given wave and moment, for side-by-side
## checks with the React build (needs a display or xvfb-run):
##
##   xvfb-run -s "-screen 0 1920x1080x24" godot --path godot -s res://tools/siege_shot.gd -- \
##     --wave 7 --ms 30000 --seed 3 --out /tmp/siege.png [--zoom 1.5] [--cam 300] [--mod fog] [--pause 1] [--place barricade]

var _o := {wave = "3", ms = "25000", seed = "1", out = "siege.png", zoom = "1", cam = "-1", mod = "", pause = "0", place = "", lang = "", lineup = "", fps = "0", nofx = "0", nomat = "0", nobg = "0"}
var _t0 := 0
var _f := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		_o[a[i].trim_prefix("--")] = a[i + 1]


# Classes are loaded when the autoloads exist (a -s script compiles
# before them, and the game's classes use them).
func _cls(n: String) -> GDScript:
	return load({Rng = "res://core/rng.gd", Siege = "res://sim/siege.gd", Prewarm = "res://render/prewarm.gd", SiegeScreen = "res://ui/siege_screen.gd"}[n])


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		change_scene_to_file("res://scenes/main.tscn")
	elif _f == 4:
		if _o["lang"] != "":
			(root.get_node("I18n") as Node).call("set_lang", _o["lang"])
		_cls("Rng").call("seed", int(_o["seed"]), true)
		var game: Node = root.get_node("Game")
		game.call("new_game")
		var gs: Dictionary = game.get("state")
		gs["wave"] = int(_o["wave"])
		gs["day"] = int(_o["wave"])
		if _o["mod"] != "":
			gs["nextWaveMod"] = _o["mod"]
		var S := _cls("Siege")
		var scr: Control
		if _o["place"] != "":
			gs["resources"]["materials"] = 100
			scr = _cls("SiegeScreen").new(gs, _o["place"])
		else:
			S.call("start_wave", gs)
			for i in int(float(_o["ms"]) / (1000.0 / 60.0)):
				if not S.call("step", gs, 1000.0 / 60.0):
					break
				gs["soundQ"].clear()
			if _o["lineup"] != "":
				_lineup(gs, JSON.parse_string(FileAccess.get_file_as_string(_o["lineup"])))
			S.call("set_zoom", gs, float(_o["zoom"]), 450.0)
			if float(_o["cam"]) >= 0:
				gs["cameraX"] = S.call("clamp_cam", gs, float(_o["cam"]))
			scr = _cls("SiegeScreen").new(gs)
		_cls("Prewarm").call("queue_siege", gs)
		_cls("Prewarm").call("run", 1e9)
		current_scene.call("_swap", scr)
		if _o["pause"] == "1":
			scr.call_deferred("toggle_pause")
	elif _f == 4 + 2:
		var p: Node = current_scene.get("screen")
		if _o["nomat"] == "1":
			(p.get("_world") as CanvasItem).material = null
		if _o["nofx"] == "1":
			(p.get("_post") as CanvasItem).visible = false
		if p != null and p.get("mode") == "siege" and _o["fps"] == "0":
			p.set("frozen", true)
		_t0 = Time.get_ticks_usec()
	elif _o["fps"] != "0" and _f == 6 + int(_o["fps"]):
		var p2: Node = current_scene.get("screen")
		print("fps %.1f script %.1f ms" % [float(_o["fps"]) / ((Time.get_ticks_usec() - _t0) / 1e6), p2.get("script_ms")])
	elif _f == (6 + int(_o["fps"]) + 2 if _o["fps"] != "0" else 4 + 26):
		var img := root.get_texture().get_image()
		print(error_string(img.save_png(_o["out"])), " ", _o["out"], " ", img.get_size())
		quit()
	return false


# A fixed set of zombies for painter comparisons (tools: --lineup
# file.json with [type, id, x, lane, bossName?, state?] rows): frozen in
# place, the squad holding fire, a damaged barricade and a turret.
func _lineup(gs: Dictionary, rows: Array) -> void:
	gs["spawnQueue"] = []
	gs["waveEvent"] = null
	gs["radioMsg"] = null
	gs["zombiesSpawned"] = 99
	gs["barricades"] = [{id = 999, x = 330.0, hp = 90.0, maxHp = 140.0}]
	gs["turrets"] = [{id = 1000, x = 180.0, y = 350.0, lane = 0, lastShot = 0.0}]
	var hp := {walker = 60.0, runner = 35.0, tank = 150.0, brute = 600.0, spitter = 80.0}
	var zs := []
	for r: Array in rows:
		var z := {id = int(r[1]), type = r[0], x = float(r[2]), lane = int(r[3]), hp = float(hp[r[0]]) * 0.6, maxHp = hp[r[0]], spd = 0.0,
			state = r[5] if r.size() > 5 and r[5] != null else "walk", facing = -1, walkPhase = 0.0, atkTimer = -1e12, hurtTimer = 0.0, deadAt = 1.0}
		if r.size() > 4 and r[4] != null:
			z.merge({boss = true, bossName = r[4], maxHp = 700.0, hp = 500.0}, true)
		zs.append(z)
	gs["zombies"] = zs
	for s: Dictionary in gs["soldiers"]:
		s["lastShot"] = 1e15
		s["shootAt"] = 0.0
		s["walkPhase"] = 0.0
	gs["soldiers"][0]["hp"] = 60.0
