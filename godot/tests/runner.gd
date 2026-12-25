extends SceneTree
## In-house headless test runner:
##
##   godot --headless --path godot -s res://tests/runner.gd [-- test_i18n]
##
## Runs every test_*.gd in res://tests (or the files named after --),
## prints one line per test and exits with the number of failures, so
## CI fails on any. Tests write only under user://tests/<process id>/
## (TestCase.DIR), so several runners can work at once. A test may
## await frames; one that leaves a script error behind fails even when
## its checks pass (an error does not stop a GDScript test by itself).

var _frames := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		# Autoloads are in the tree from the first frame, not in _init.
		_all()
	return false


func _all() -> void:
	var failed: int = await _run()
	# Sounds the tests started are released over the next frames.
	(root.get_node("Audio") as Node).call("stop_all")
	for i in 3:
		await process_frame
	quit(mini(failed, 100))


func _run() -> int:
	var dir: String = (load("res://tests/test_case.gd") as GDScript).get("DIR")
	DirAccess.make_dir_recursive_absolute(dir)
	# Keep the player's settings, run and records untouched.
	(root.get_node("Settings") as Node).call("load_from", dir + "settings.cfg")
	(root.get_node("Game") as Node).set("save_path", dir + "run.json")
	(load("res://core/profile.gd") as GDScript).call("load_from", dir + "profile.cfg")
	(load("res://sim/report.gd") as GDScript).set("records_path", dir + "run_records.json")
	var only := OS.get_cmdline_user_args()
	var files := PackedStringArray()
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			if only.is_empty() or only.has(f.get_basename()):
				files.append(f)
	files.sort()
	var log: Logger = (load("res://tests/error_log.gd") as GDScript).new()
	OS.add_logger(log)
	var passed := 0
	var failed := 0
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			print("FAIL %s: does not load" % f)
			failed += 1
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var t: TestCase = script.new()
			t.begin("%s::%s" % [f.get_basename(), name])
			t.before_each()
			var errors: PackedStringArray = log.get("errors")
			var before := errors.size()
			await t.call(name)
			t.after_each()
			errors = log.get("errors")
			for i in range(before, errors.size()):
				if not t.expects_error(errors[i]):
					t.check(false, "error: " + errors[i])
			if t.failures.is_empty():
				passed += 1
				print("ok   %s::%s" % [f.get_basename(), name])
			else:
				failed += 1
				for line in t.failures:
					print("FAIL " + line)
	print("%d passed, %d failed" % [passed, failed])
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + f)
	DirAccess.remove_absolute(dir.trim_suffix("/"))
	return failed
