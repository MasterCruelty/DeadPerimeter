extends SceneTree
## Screenshot of the siege at a given wave and moment (needs a display or xvfb-run):
##
##   xvfb-run -s "-screen 0 1920x1080x24" godot --path godot -s res://tools/siege_shot.gd -- \
##     --wave 7 --ms 30000 --seed 3 --out /tmp/siege.png [--zoom 1.5] [--cam 300] [--mod fog] [--pause 1] [--place barricade]
##     [--smoke 2500]   (a canister that many ms old)  [--plates 0-3]   (levels of wall plating)
##     [--traps wire:420:100,mine:520:1]   (kind:x:hp)
##     [--quality high|medium|low] [--breach 1:0.4]   (a hole in the wall: lane:work done, with --lineup)  [--fight 1] [--wall 0.4]   (a staged firefight: every gun firing, hits, blood, a blast)

var _o := {wave = "3", ms = "25000", seed = "1", out = "siege.png", zoom = "1", cam = "-1", mod = "", pause = "0", place = "", lang = "", lineup = "", fps = "0", nofx = "0", nomat = "0", nobg = "0", quality = "high", touch = "0", fight = "0", clear = "0", wall = "1", smoke = "", plates = "0", traps = "", weather = "", kit = "0", breach = "", drill = "-1"}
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
		if _o["touch"] != "0":   # the buttons of a touch screen, with a phone's --resolution
			(load("res://ui/screen_fit.gd") as GDScript).set("fake_touch", true)
		change_scene_to_file("res://scenes/main.tscn")
	elif _f == 4:
		if _o.has("pad"):
			root.get_node("Pad").call("_enter")
		if ResourceLoader.exists("res://render/gfx.gd"):
			(load("res://render/gfx.gd") as GDScript).call("choose", _o["quality"])
		if _o["lang"] != "":
			(root.get_node("I18n") as Node).call("set_lang", _o["lang"])
		_cls("Rng").call("seed", int(_o["seed"]), true)
		var game: Node = root.get_node("Game")
		game.call("new_game")
		var gs: Dictionary = game.get("state")
		gs["wave"] = int(_o["wave"])
		gs["day"] = int(_o["wave"])
		gs["fort"] = {wall = int(_o["plates"])}
		gs["weather"] = _o["weather"]
		if _o["kit"] != "0":   # everything built, upgrades at this level
			gs["fort"] = {wall = int(_o["plates"]), guns = int(_o["kit"]), infirmary = int(_o["kit"]), turret = int(_o["kit"])}
			gs["workbench"] = {built = true}
			gs["researchLab"] = {built = true}
			for i in 2:
				gs["turrets"].append((load("res://sim/entities.gd") as GDScript).call("mk_turret", i, 230.0 + 40.0 * i))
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
			if _o["smoke"] != "":
				S.call("throw_smoke", gs)
				for i in int(float(_o["smoke"]) / (1000.0 / 60.0)):
					S.call("step", gs, 1000.0 / 60.0)
			if _o["lineup"] != "":
				if _o["breach"] != "":   # holes: lane:work done
					for b: String in (_o["breach"] as String).split(","):
						gs["breaches"].append({lane = int(b.get_slice(":", 0)), k = float(b.get_slice(":", 1)), at = 0.0})
				_lineup(gs, JSON.parse_string(FileAccess.get_file_as_string(_o["lineup"])))
			if _o["clear"] != "0":
				# The wave-cleared band this many ms in.
				gs["waveComplete"] = true
				gs["waveClearAt"] = float(gs["simNow"]) - float(_o["clear"])
				gs["lastWaveReport"] = {kind = "wave", wave = gs["wave"], won = true, pts = 82, grade = "A", score = 820, wallDmg = 64, lost = 0, kills = 41, time = 151000.0, par = 160000.0}
			if _o["fight"] != "0":
				var more: Array = gs["zombies"] if _o["lineup"] != "" else []
				_fight(gs, float(gs["simNow"]))
				gs["zombies"].append_array(more)   # --lineup too: they join in
			gs["baseHp"] = float(gs["baseMaxHp"]) * float(_o["wall"])
			if _o["traps"] != "":
				var k := 0
				for t: String in (_o["traps"] as String).split(","):
					gs["traps"].append({id = 2000 + k, kind = t.get_slice(":", 0), x = float(t.get_slice(":", 1)), hp = float(t.get_slice(":", 2))})
					k += 1
			S.call("set_zoom", gs, float(_o["zoom"]), 450.0)
			if float(_o["cam"]) >= 0:
				gs["cameraX"] = S.call("clamp_cam", gs, float(_o["cam"]))
			scr = _cls("SiegeScreen").new(gs)
			if int(_o["drill"]) >= 0:
				var d: Control = (load("res://ui/drill.gd") as GDScript).call("over_siege", gs)
				d.set("at", int(_o["drill"]))
				scr.set("drill", d)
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
		print("fps %.1f script %.1f ms textures %.0f MB" % [float(_o["fps"]) / ((Time.get_ticks_usec() - _t0) / 1e6), p2.get("script_ms"), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	elif _f == (6 + int(_o["fps"]) + 2 if _o["fps"] != "0" else 4 + 26):
		var img := root.get_texture().get_image()
		print(error_string(img.save_png(_o["out"])), " ", _o["out"], " ", img.get_size())
		quit()
	return false


# A moment of a firefight, for judging effects and light: the squad
# firing, hits and blood on the nearest zombies, a blast, tracers.
func _fight(gs: Dictionary, now: float) -> void:
	gs["radioMsg"] = null
	gs["spawnQueue"] = []
	gs["turrets"] = [{id = 1000, x = 250.0, y = 350.0, lane = 0, lastShot = now - 25.0}]
	gs["barricades"] = [{id = 999, x = 470.0, hp = 60.0, maxHp = 140.0}]
	var guns := ["rifle", "shotgun", "pistol", "ak"]
	var i := 0
	for s: Dictionary in gs["soldiers"]:
		if s.get("onRoof", false):
			continue
		s["x"] = [300.0, 340.0, 390.0, 320.0][i % 4]
		s["lane"] = i % 3
		s["weapon"] = guns[i % 4]
		s["state"] = "shoot"
		s["facing"] = 1
		s["shootAt"] = now - [18.0, 30.0, 140.0, 40.0][i % 4]
		i += 1
	var types := ["walker", "walker", "runner", "walker", "tank", "spitter", "brute", "walker", "walker"]
	var zs := []
	for k in types.size():
		zs.append({id = 40 + k * 7, type = types[k], x = 540.0 + k * 42.0, lane = [0, 1, 2][k % 3], hp = 40.0, maxHp = 60.0, spd = 0.0, state = "attack" if k == 0 else "walk",
			facing = -1, walkPhase = k * 0.9, atkTimer = -1e12, hurtTimer = 160.0 if k in [1, 4] else 0.0, deadAt = 1.0})
	for k in 4:
		zs.append({id = 90 + k * 3, type = ["walker", "walker", "runner", "walker"][k], x = 520.0 + k * 75.0, lane = k % 3, hp = 0.0, maxHp = 60.0, spd = 0.0, state = "dead", facing = -1, walkPhase = 0.0, atkTimer = 0.0, hurtTimer = 0.0, deadAt = now - ([5000.0, 180.0, 5000.0, 300.0][k])})
	gs["zombies"] = zs
	gs["bullets"] = [{x = 430.0, y = 357.0, dx = 9.0, dy = 0.0, life = 60.0, dmg = 0.0, targetLane = 9}, {x = 470.0, y = 330.0, dx = 9.0, dy = 0.1, life = 60.0, dmg = 0.0, targetLane = 9}, {x = 600.0, y = 330.0, dx = -4.0, dy = 0.3, spit = true, life = 60.0, dmg = 0.0, targetLane = 9}]
	var fx := []
	for k in 5:
		var drops := []
		for d in 7:
			drops.append({x = 0.0, y = 0.0, vx = 1.0 + sin(d * 2.1) * 1.6, vy = -1.2 + cos(d * 1.7) * 1.3, r = 1.2 + d % 3})
		var at := now - 90.0 - k * 90.0
		fx.append({type = "blood", x = 585.0 + k * 42.0, y = [331.0, 306.0, 357.0][k % 3], drops = drops, at = at, dur = 680.0})
		fx.append({type = "hit", x = 585.0 + k * 42.0, y = [331.0, 306.0, 357.0][k % 3], at = now - 40.0 - k * 30.0, dur = 200.0})
		fx.append({type = "shell", x = 290.0 + k * 22.0, y = 357.0, vx = -1.8, at = now - 60.0 - k * 110.0, dur = 780.0})
	fx.append({type = "slash", x = 540.0, y = 372.0, at = now - 60.0, dur = 230.0})
	fx.append({type = "blast", x = 800.0, y = 398.0, r = 90.0, at = now - float(_o["fight"]), dur = 720.0, seed = 5.0})
	gs["effects"] = fx
	if not ResourceLoader.exists("res://render/decals.gd"):
		return
	var D: GDScript = load("res://render/decals.gd")
	for k in 26:
		D.call("blood", 520.0 + (k * 53) % 330, 334.0 + (k * 29) % 72, 14.0 + (k * 7) % 14, k * 5)
		D.call("casing", 270.0 + (k * 17) % 130, 336.0 + (k * 31) % 70, k * 3)


# A fixed set of zombies for painter comparisons (tools: --lineup
# file.json with [type, id, x, lane, bossName?, state?, more fields?] rows): frozen in
# place, the squad holding fire, a damaged barricade and a turret.
func _lineup(gs: Dictionary, rows: Array) -> void:
	gs["spawnQueue"] = []
	gs["waveEvent"] = null
	gs["radioMsg"] = null
	gs["zombiesSpawned"] = 99
	gs["barricades"] = [{id = 999, x = 330.0, hp = 90.0, maxHp = 140.0}]
	gs["turrets"] = [{id = 1000, x = 180.0, y = 350.0, lane = 0, lastShot = 0.0}]
	var hp := {walker = 60.0, runner = 35.0, tank = 150.0, brute = 600.0, spitter = 80.0, climber = 48.0, digger = 120.0, bomber = 95.0}
	var zs := []
	for r: Array in rows:
		var z := {id = int(r[1]), type = r[0], x = float(r[2]), lane = int(r[3]), hp = float(hp[r[0]]) * 0.6, maxHp = hp[r[0]], spd = 0.0,
			state = r[5] if r.size() > 5 and r[5] != null else "walk", facing = -1, walkPhase = 0.0, atkTimer = -1e12, hurtTimer = 0.0, deadAt = 1.0}
		if r.size() > 4 and r[4] != null:
			z.merge({boss = true, bossName = r[4], maxHp = 700.0, hp = 500.0}, true)
		if r.size() > 6:
			z.merge(r[6], true)
		if z.get("boss", false):
			gs["boss"] = z
		zs.append(z)
	gs["zombies"] = zs
	for s: Dictionary in gs["soldiers"]:
		s["lastShot"] = 1e15
		s["shootAt"] = 0.0
		s["walkPhase"] = 0.0
	gs["soldiers"][0]["hp"] = 60.0
