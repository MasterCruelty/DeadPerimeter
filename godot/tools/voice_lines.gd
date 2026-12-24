extends SceneTree
## Writes the lines tools/audio/voices.py records, in every language:
##
##   godot --headless --path godot -s res://tools/voice_lines.gd -- lines.json
##
## The file: [{lang, voice, text, gap, mood}], each once.

var _frames := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		(load("res://tools/voice_lines_write.gd") as GDScript).new().run(OS.get_cmdline_user_args()[0])
		quit()
	return false
