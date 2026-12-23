extends SceneTree
## Loads every script of the project and reports the ones that fail to
## parse or compile (quicker than running the game to find a typo):
##
##   godot --headless --path godot -s res://tools/check_scripts.gd

var _frames := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		quit(_check("res://"))
	return false


func _check(dir: String) -> int:
	var bad := 0
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			bad += _check(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var s: Script = load(dir.path_join(f))
			if s == null or not s.can_instantiate():
				print("FAIL ", dir.path_join(f))
				bad += 1
	return bad
