extends TestCase
## Settings persistence (core/settings.gd).

const SettingsScript := preload("res://core/settings.gd")
static var PATH: String = DIR + "settings_case.cfg"


func before_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func _fresh() -> Node:
	var s: Node = SettingsScript.new()
	s.load_from(PATH)
	return s


func test_defaults() -> void:
	var s := _fresh()
	eq(s.lang, "", "no language chosen yet")
	eq(s.sound, true)
	eq(s.music, true)
	eq(s.graphics, "auto")
	s.free()


func test_persists() -> void:
	var s := _fresh()
	var seen: Array[String] = []
	s.changed.connect(func(k: String) -> void: seen.append(k))
	s.set_lang("it")
	s.set_music(false)
	s.set_sound(false)
	s.set_music(false)   # no change, no signal
	eq(seen, ["lang", "music", "sound"] as Array[String], "signals")
	s.free()
	var again := _fresh()
	eq(again.lang, "it")
	eq(again.music, false)
	eq(again.sound, false)
	again.free()


func test_graphics_level() -> void:
	var s := _fresh()
	s.set_graphics("medium")
	var again := _fresh()
	eq(again.graphics, "medium", "kept")
	again.free()
	s.set_graphics("ultra")
	eq(s.graphics, "auto", "unknown levels fall back")
	s.free()
