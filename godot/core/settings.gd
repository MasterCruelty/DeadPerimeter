extends Node
## Player settings (autoload `Settings`): language, sound and music.
## Stored in user://settings.cfg, which the web build keeps in the
## browser's IndexedDB. An empty `lang` means the player never picked
## one: I18n then follows the browser / OS language.

signal changed(key: String)

const PATH := "user://settings.cfg"
const SECTION := "settings"

var lang: String = ""
var sound: bool = true
var music: bool = true

var _path: String = PATH


func _init() -> void:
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
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	lang = str(cfg.get_value(SECTION, "lang", ""))
	sound = bool(cfg.get_value(SECTION, "sound", true))
	music = bool(cfg.get_value(SECTION, "music", true))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "lang", lang)
	cfg.set_value(SECTION, "sound", sound)
	cfg.set_value(SECTION, "music", music)
	var err := cfg.save(_path)
	if err != OK:
		push_warning("settings not saved (%s)" % error_string(err))


func set_lang(id: String) -> void:
	_set_value("lang", id)


func set_sound(on: bool) -> void:
	_set_value("sound", on)


func set_music(on: bool) -> void:
	_set_value("music", on)


func _set_value(key: String, value: Variant) -> void:
	if get(key) == value:
		return
	set(key, value)
	save()
	changed.emit(key)

