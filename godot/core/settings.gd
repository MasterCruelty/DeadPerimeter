extends Node
## Player settings (autoload `Settings`): language, sound, music
## and graphics level.
## Stored in user://settings.cfg, with a copy in the browser that is
## written at once (WebStore). An empty `lang` means the player never picked
## one: I18n then follows the browser / OS language.

signal changed(key: String)

const PATH := "user://settings.cfg"
const SECTION := "settings"

var lang: String = ""
var sound: bool = true
var music: bool = true
## Graphics level: "auto" (steps down by frame time), "high", "medium"
## or "low" (render/gfx.gd).
var graphics: String = "auto"
## Difficulty of the next new run (DDifficulty.LEVELS); a run keeps its own.
var difficulty: String = "normal"

var _path: String = PATH


func _init() -> void:
	WebStore.restore(PATH)
	var existed := FileAccess.file_exists(PATH)
	load_from(PATH)
	# First run after the React build: carry its language and music over.
	var imported := ReactImport.import_settings(existed)
	if not imported.is_empty():
		lang = imported.get("lang", lang)
		music = imported.get("music", music)
		save()


## Reads the settings from `path` (missing file or keys keep the defaults).
func load_from(path: String) -> void:
	_path = path
	lang = ""
	sound = true
	music = true
	graphics = "auto"
	difficulty = "normal"
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	lang = str(cfg.get_value(SECTION, "lang", ""))
	sound = bool(cfg.get_value(SECTION, "sound", true))
	music = bool(cfg.get_value(SECTION, "music", true))
	difficulty = str(cfg.get_value(SECTION, "difficulty", "normal"))
	if not DDifficulty.LEVELS.has(difficulty):
		difficulty = "normal"
	graphics = _level(cfg.get_value(SECTION, "graphics", "auto"))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "lang", lang)
	cfg.set_value(SECTION, "sound", sound)
	cfg.set_value(SECTION, "music", music)
	cfg.set_value(SECTION, "graphics", graphics)
	cfg.set_value(SECTION, "difficulty", difficulty)
	var err := cfg.save(_path)
	if err != OK:
		push_warning("settings not saved (%s)" % error_string(err))
		return
	WebStore.keep(_path)


func set_lang(id: String) -> void:
	_set_value("lang", id)


func set_sound(on: bool) -> void:
	_set_value("sound", on)


func set_music(on: bool) -> void:
	_set_value("music", on)


func set_graphics(id: String) -> void:
	_set_value("graphics", _level(id))


func set_difficulty(id: String) -> void:
	_set_value("difficulty", id if DDifficulty.LEVELS.has(id) else "normal")


## The next level of the graphics button: auto, high, medium, low.
func next_graphics() -> String:
	var all := ["auto", "high", "medium", "low"]
	return all[(all.find(graphics) + 1) % all.size()]


func _level(v: Variant) -> String:
	return str(v) if str(v) in ["auto", "high", "medium", "low"] else "auto"


func _set_value(key: String, value: Variant) -> void:
	if get(key) == value:
		return
	set(key, value)
	save()
	changed.emit(key)

