extends SceneTree
## Saves frames of a cinematic (needs a display or xvfb-run):
##   xvfb-run -a godot --path godot -s res://tools/cine_capture.gd -- \
##     --name intro --every 2000 --out /tmp/shots [--params '{"wave":10}'] [--lang it]
## Frames are named <name>_<ms>.png, drawn at the clock time ms.
##   --from 7000 --to 10500   only that stretch
##   --quality low|medium|high (default high)
##   --run 1   plays it in real time and prints how long the frames take
##
## The game's classes are loaded when it runs: a script given with -s is
## compiled before the autoloads they use exist.

var _opts := {name = "intro", every = "2000", out = ".", params = "{}", lang = "", size = "1800x1060", from = "0", to = "1e9", quality = "high", run = ""}
var _f := 0
var _t := 0.0
var _cine: Node
var _slow: Array = []
var _sum := 0.0
var _n := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		_opts[a[i].trim_prefix("--")] = a[i + 1]


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		var sz: PackedStringArray = str(_opts["size"]).split("x")
		root.size = Vector2i(int(sz[0]), int(sz[1]))
		(load("res://render/sprite_cache.gd") as GDScript).call("set_screen_scale", minf(float(sz[0]) / 900.0, float(sz[1]) / 530.0))
		(load("res://render/gfx.gd") as GDScript).call("choose", _opts["quality"])
		if _opts["lang"] != "":
			(root.get_node("I18n") as Node).call("set_lang", _opts["lang"])
		_cine = root.get_node("Cine")
		_cine.set("manual_clock", _opts["run"] == "")
		var p: Variant = JSON.parse_string(_opts["params"])
		var params: Dictionary = p if p is Dictionary else {}
		if _opts["name"] == "extraction":
			params = (load("res://cine/extraction.gd") as GDScript).call("mk", {day = 31}, params, [{name = "Alpha", id = 1}, {name = "Bravo", id = 2, weapon = "shotgun"}, {name = "Reyes", id = 3, civilian = true, weapon = "pistol"}])
		_cine.call("play", _opts["name"], params, func() -> void: quit())
		return false
	if _opts["run"] != "":
		_n += 1
		_sum += _d
		if _d > 0.1:
			_slow.append("%.1fs:%d" % [float(_cine.call("elapsed")) / 1000.0, int(_d * 1000.0)])
		if not _cine.call("is_playing"):
			print("%s: %d frames, mean %.1f ms, over 100 ms: %s" % [_opts["name"], _n, _sum / _n * 1000.0, " ".join(PackedStringArray(_slow))])
			quit()
		return false
	# Scenery painted in a frame shows in the next one, and in the
	# distance (CineStage.far) one later: draw the moment again.
	if _f > 2 and _f % 4 != 0:
		_cine.call("step", 0.0)
	# Capture it, then step on.
	if _f > 2 and _f % 4 == 0:
		var img := root.get_texture().get_image()
		if _t >= float(_opts["from"]):
			img.save_png("%s/%s_%05d.png" % [_opts["out"], _opts["name"], int(_t)])
		if _t >= float(_opts["to"]):
			quit()
			return false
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
