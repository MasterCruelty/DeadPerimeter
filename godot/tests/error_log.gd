extends Logger
## Collects what the engine reports as an error or warning while the
## tests run (script errors do not stop a GDScript test by themselves).

var errors: PackedStringArray = PackedStringArray()
var warnings: PackedStringArray = PackedStringArray()
var _lock := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	var at := "%s:%d in %s" % [file, line, function]
	for bt: ScriptBacktrace in script_backtraces:
		if bt.get_frame_count() > 0:
			at = "%s:%d in %s" % [bt.get_frame_file(0), bt.get_frame_line(0), bt.get_frame_function(0)]
			break
	var text := "%s (%s)" % [rationale if rationale != "" else code, at]
	_lock.lock()
	if error_type == ERROR_TYPE_WARNING:
		warnings.append(text)
	else:
		errors.append(text)
	_lock.unlock()
