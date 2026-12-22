extends SceneTree
## Saves a screenshot of a management screen at a prepared game state
## (needs a display or xvfb-run):
##
##   xvfb-run -s "-screen 0 1280x754x24" godot --path godot -s res://tools/screens_shot.gd -- \
##     --screen command --state rich --scroll 600 --lang it --out /tmp/cmd.png
##
## screens: command, expedition, briefing, victory, gameover, result
## states: new (a fresh run), rich (wave 7, a sortie day with the
## workshop, research, armory, reserve, jobs, the Compact and a report).

var _opts := {out = "shot.png", screen = "command", state = "rich", scroll = "0", lang = "en", frames = "20", open = ""}
var _frame := 0
var _screen: Control


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size() - 1:
		_opts[args[i].trim_prefix("--")] = args[i + 1]
		i += 2


func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 1:
		(root.get_node("Settings") as Node).call("load_from", "user://tests/settings.cfg")
		(root.get_node("I18n") as Node).call("set_lang", _opts["lang"])
		# Loaded here: the game's scripts need the autoloads, which exist
		# only once the tree runs.
		var F: GDScript = load("res://tests/screens_fixture.gd")
		(load("res://core/rng.gd") as GDScript).call("seed", 7, true)
		var gs: Dictionary = F.call("state", _opts["state"])
		(root.get_node("Game") as Node).set("state", gs)
		if _opts.has("dump"):
			# The same state as a React save (persistence.js shape).
			var snap: Dictionary = (load("res://core/game.gd") as GDScript).call("snapshot", gs)
			var f := FileAccess.open(_opts["dump"], FileAccess.WRITE)
			f.store_string(JSON.stringify(snap))
			f.close()
		(root.get_node("Game") as Node).set("save_path", "user://tests/shot_save.json")
		_screen = F.call("screen", _opts["screen"], gs, _opts["open"])
		var host := Control.new()
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(host)
		(load("res://render/sprite_cache.gd") as GDScript).call("set_screen_scale", minf(root.size.x / 900.0, root.size.y / 530.0))
		host.add_child(_screen)
	if _frame == 8:
		var sc := _screen.find_child("Scroll", true, false) as ScrollContainer
		if sc != null:
			sc.scroll_vertical = int(_opts["scroll"])
	if _frame >= int(_opts["frames"]):
		var img := root.get_texture().get_image()
		print(error_string(img.save_png(_opts["out"])), " ", _opts["out"], " ", img.get_size())
		quit()
	return false
