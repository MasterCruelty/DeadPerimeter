extends SceneTree
## Runs the game in a window and saves screenshots (needs a display or
## xvfb-run, and a GPU or software GL):
##
##   xvfb-run -s "-screen 0 1920x1080x24" godot --path godot -s res://tools/screenshot.gd -- \
##     --out /tmp/title.png [--lang it] [--press Title/.../Begin] [--frames 30]
##
## --press takes a node name to find under the current screen and
## presses it before the shot (repeatable: --press A --press B).

var _opts := {out = "shot.png", frames = "30", lang = ""}
var _press: Array[String] = []
var _frame := 0
var _step := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size() - 1:
		var k := args[i].trim_prefix("--")
		if k == "press":
			_press.append(args[i + 1])
		else:
			_opts[k] = args[i + 1]
		i += 2


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		# Autoloads exist from the first frame on, not in _init.
		change_scene_to_file("res://scenes/main.tscn")
	if _frame == 3 and _opts["lang"] != "":
		(root.get_node("I18n") as Node).call("set_lang", _opts["lang"])
	if _frame > 5 and _step < _press.size() and _frame % 10 == 0:
		var b := root.find_child(_press[_step], true, false) as Button
		if b == null:
			push_error("no button " + _press[_step])
		else:
			b.pressed.emit()
		_step += 1
	if _step >= _press.size() and _frame >= int(_opts["frames"]) + _press.size() * 10:
		var img := root.get_texture().get_image()
		print(error_string(img.save_png(_opts["out"])), " ", _opts["out"], " ", img.get_size())
		quit()
	return false
