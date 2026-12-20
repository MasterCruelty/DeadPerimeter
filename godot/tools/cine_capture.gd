extends SceneTree
## Saves frames of a cinematic (needs a display or xvfb-run):
##   xvfb-run -a godot --path godot -s res://tools/cine_capture.gd -- \
##     --name intro --every 2000 --out /tmp/shots [--params '{"wave":10}'] [--lang it]
## Frames are named <name>_<ms>.png, drawn at the clock time ms.

var _opts := {name = "intro", every = "2000", out = ".", params = "{}", lang = "", size = "1800x1060"}
var _f := 0
var _t := 0.0
var _cine: Node


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		_opts[a[i].trim_prefix("--")] = a[i + 1]


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		var sz: PackedStringArray = str(_opts["size"]).split("x")
		root.size = Vector2i(int(sz[0]), int(sz[1]))
		SpriteCache.set_screen_scale(minf(float(sz[0]) / World.CW, float(sz[1]) / World.CH))
		if _opts["lang"] != "":
			(root.get_node("I18n") as Node).call("set_lang", _opts["lang"])
		_cine = root.get_node("Cine")
		_cine.set("manual_clock", true)
		var p: Variant = JSON.parse_string(_opts["params"])
		var params: Dictionary = p if p is Dictionary else {}
		if _opts["name"] == "extraction":
			params = (load("res://cine/extraction.gd") as GDScript).call("mk", {day = 31}, params, [{name = "Alpha", id = 1}, {name = "Bravo", id = 2, weapon = "shotgun"}, {name = "Reyes", id = 3, civilian = true, weapon = "pistol"}])
		_cine.call("play", _opts["name"], params, func() -> void: quit())
		return false
	# Capture the frame drawn on the previous tick, then step on.
	if _f > 2 and _f % 2 == 0:
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%05d.png" % [_opts["out"], _opts["name"], int(_t)])
		_t += float(_opts["every"])
		if not _cine.call("is_playing"):
			quit()
			return false
		# Small steps in between, so timed events fire as in play.
		var left := float(_opts["every"])
		while left > 0.0 and _cine.call("is_playing"):
			var d := minf(100.0, left)
			_cine.call("step", d)
			left -= d
		if not _cine.call("is_playing"):
			quit()
	return false
