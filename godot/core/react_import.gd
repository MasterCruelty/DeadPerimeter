class_name ReactImport
## One-time move from the React build (web only). Both builds share the
## GitHub Pages origin (React at the root, Godot under /godot/), so the
## React build's localStorage is readable here:
##   dead-perimeter-save-v3  the run       -> user://save.json
##   dp-records              best scores   -> user://records.json
##   dp-lang / dp-music      settings      -> user://settings.cfg
## Each is copied only when the Godot side has nothing yet, and only once
## (a marker file), so a finished or abandoned Godot run never brings an
## old React save back.

const MARKER := "user://react_import.cfg"
const SAVE_KEY := "dead-perimeter-save-v3"

## Tests stand in for localStorage with this (key -> value).
static var fake_storage: Variant = null


static func _storage(key: String) -> Variant:
	if fake_storage is Dictionary:
		return (fake_storage as Dictionary).get(key)
	if not OS.has_feature("web"):
		return null
	return JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s)}catch(e){return null}})()" % JSON.stringify(key), true)


static func _done(what: String, marker: String = MARKER) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(marker)
	return bool(cfg.get_value("import", what, false))


static func _mark(what: String, marker: String = MARKER) -> void:
	var cfg := ConfigFile.new()
	cfg.load(marker)
	cfg.set_value("import", what, true)
	cfg.save(marker)


## The run and the records. Returns true when a save was imported.
static func import_save(save_path: String, records_path: String = Report.RECORDS_PATH, marker: String = MARKER) -> bool:
	var got := false
	if fake_storage == null and not OS.has_feature("web"):
		return false
	if not _done("save", marker):
		var raw: Variant = _storage(SAVE_KEY)
		if raw is String and not FileAccess.file_exists(save_path):
			var data: Variant = JSON.parse_string(raw)
			if data is Dictionary and int((data as Dictionary).get("v", 0)) == 3:
				var f := FileAccess.open(save_path, FileAccess.WRITE)
				if f != null:
					f.store_string(raw)
					f.close()
					got = true
		_mark("save", marker)
	if not _done("records", marker):
		var rec: Variant = _storage("dp-records")
		if rec is String and not FileAccess.file_exists(records_path):
			var d: Variant = JSON.parse_string(rec)
			if d is Dictionary:
				var f2 := FileAccess.open(records_path, FileAccess.WRITE)
				if f2 != null:
					f2.store_string(JSON.stringify(d))
		_mark("records", marker)
	return got


## Language and music switch, before the dictionaries load. Returns the
## settings to apply ({lang?, music?}); empty when nothing to import.
static func import_settings(settings_exist: bool, marker: String = MARKER) -> Dictionary:
	if _done("settings", marker):
		return {}
	var out := {}
	if not settings_exist:
		var lang: Variant = _storage("dp-lang")
		if lang is String and ["en", "it"].has(lang):
			out["lang"] = lang
		var music: Variant = _storage("dp-music")
		if music is String:
			out["music"] = music == "1"
	if OS.has_feature("web"):
		_mark("settings", marker)
	return out
