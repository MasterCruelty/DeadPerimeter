extends SceneTree
## Cost of the baked scenery: script time to paint each layer, shapes in
## it, texture memory held (needs a display or xvfb-run for real bakes;
## headless counts the shapes and the time all the same):
##
##   godot --headless --path godot -s res://tools/scenery_stats.gd -- [--scale 2] [--quality high]

var _o := {scale = "2", quality = "high"}
var _f := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		_o[a[i].trim_prefix("--")] = a[i + 1]


func _cls(n: String) -> GDScript:
	return load("res://" + n + ".gd")


func _process(_d: float) -> bool:
	_f += 1
	if _f < 3:
		return false
	_cls("render/gfx").call("choose", _o["quality"])
	_cls("render/sprite_cache").call("set_screen_scale", float(_o["scale"]))
	var S := _cls("render/scenery")
	var B := _cls("render/background")
	for id: String in ["sky", "far", "mid", "near", "ground"]:
		_time("siege " + id, func() -> void: B.call("layer", id))
	for st in 3:
		_time("fort %d" % st, func() -> void: _cls("render/base").call("texture", st))
	print("siege textures %.1f MB" % (int(S.call("memory")) / 1048576.0))
	S.call("release", "")
	var game: Node = root.get_node("Game")
	game.call("new_game")
	var gs: Dictionary = game.get("state")
	_cls("data/d_city").call("ensure_city", gs)
	var MB := _cls("render/mission_back")
	for id: String in ["pharm", "resid", "compound", "hospital"]:
		_cls("core/rng").call("seed_mulberry", 11)
		gs["city"]["locs"][id]["discovered"] = true
		for s: Dictionary in gs["soldiers"]:
			s["onExpedition"] = false
		var ids: Array = (gs["soldiers"] as Array).slice(0, 3).map(func(x: Dictionary) -> Variant: return x["id"])
		var scr: Control = _cls("ui/sortie_screen").call("start", gs, ids, id, 3, {free = true})
		var m: Dictionary = scr.get("m")
		m["_viewKey"] = "sortie_" + id
		var pre: String = MB.call("_prefix", m["_viewKey"])
		var plan: Dictionary = _cls("render/places").call("plan_of", m)
		for l: String in ["sky", "far", "mid"]:
			_time("%s %s" % [id, l], func() -> void: MB.call("_distant", l, m, plan, pre))
		for c in int(ceilf(float(m["W"]) / 480.0)):
			_time("%s chunk %d" % [id, c], func() -> void: MB.call("chunk", m, pre, c))
		print("%s textures if all were held %.1f MB" % [id, int(S.call("memory")) / 1048576.0])
		S.call("release", "")
		scr.free()
	quit()
	return true


func _time(id: String, fn: Callable) -> void:
	var t := Time.get_ticks_usec()
	fn.call()
	print("%-20s %6.1f ms" % [id, (Time.get_ticks_usec() - t) / 1000.0])
