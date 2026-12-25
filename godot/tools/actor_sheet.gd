extends SceneTree
## Sheets of the live-drawn actors, large enough to judge the painting
## (needs a display or xvfb-run):
##
##   xvfb-run -s "-screen 0 2000x1400x24" godot --path godot -s res://tools/actor_sheet.gd -- \
##     --sheet squad|roles|heads|portraits|women|life|states|walk|reload|people|zombies|gait|threats|bosses|death|down|guns --out sheet.png [--zoom 5] [--now 0]
##
## Each cell is one actor drawn by the same calls as the siege view.

var _o := {sheet = "squad", out = "sheet.png", zoom = "5", now = "100000", bg = "2a2e2a", type = "walker", mat = "1"}
var _f := 0
var _sheet: Node2D


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		_o[a[i].trim_prefix("--")] = a[i + 1]


func _process(_d: float) -> bool:
	_f += 1
	if _f == 2:
		_sheet = (load("res://tools/actor_sheet_draw.gd") as GDScript).new()
		_sheet.set("o", _o)
		var win: Vector2i = _sheet.call("sheet_size")
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = win
		root.add_child(_sheet)
	elif _f == 8:
		var img := root.get_texture().get_image()
		print(error_string(img.save_png(_o["out"])), " ", _o["out"], " ", img.get_size())
		quit()
	return false
