extends SceneTree
## Plays one gunshot centred, hard left and hard right a second apart,
## for checking the stereo pan in a Movie Maker recording:
##   godot --headless --path godot --write-movie out.wav --fixed-fps 60 -s res://tools/pan_check.gd

var _f := 0
var _audio: Node


func _process(_dt: float) -> bool:
	_f += 1
	if _f == 2:
		_audio = root.get_node("Audio")
	var xs := {10: 450.0, 70: -1000.0, 130: 2000.0}
	if xs.has(_f):
		_audio.call("play", {t = "explosion", x = xs[_f]})
	return _f > 200
