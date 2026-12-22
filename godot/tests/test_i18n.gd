extends TestCase
## t() semantics (core/i18n.gd) and the dictionary.

const I18nScript := preload("res://core/i18n.gd")

var i18n: Node


func before_each() -> void:
	i18n = I18nScript.new()


func after_each() -> void:
	i18n.free()


func _lang(id: String) -> void:
	i18n.set_lang(id)


func test_english_is_the_key() -> void:
	_lang("en")
	eq(i18n.t("BEGIN OPERATION"), "BEGIN OPERATION")
	eq(i18n.t("A line nobody translated"), "A line nobody translated")


func test_italian() -> void:
	_lang("it")
	eq(i18n.t("BEGIN OPERATION"), "INIZIA L'OPERAZIONE")
	eq(i18n.t("A line nobody translated"), "A line nobody translated", "falls back to English")
	eq(i18n.t_if_any("A line nobody translated"), "", "t_if_any: nothing")
	eq(i18n.t_if_any("BEGIN OPERATION"), "INIZIA L'OPERAZIONE")


func test_params() -> void:
	_lang("it")
	eq(i18n.t("↻ CONTINUE — WAVE {n}/{max}", {n = 12, max = 30}), "↻ CONTINUA — ONDATA 12/30")
	eq(i18n.t("{m} min ago", {m = 5.0}), "5 min fa", "whole floats print as ints")
	_lang("en")
	eq(i18n.t("Wave {n}/{max}", {n = 3}), "Wave 3/{max}", "unknown placeholder stays")
	eq(i18n.t("{a}{a} {b}", {a = "x", b = 1.5}), "xx 1.5")
	eq(i18n.t("no {braces here", {n = 1}), "no {braces here")


func test_context_keys() -> void:
	_lang("it")
	var it: String = i18n.t("ammo|LOW")
	check(it != "LOW" and it != "ammo|LOW", "ammo|LOW has its own translation (%s)" % it)
	_lang("en")
	eq(i18n.t("ammo|LOW"), "LOW", "context dropped without a translation")
	eq(i18n.t("Ammo|LOW"), "Ammo|LOW", "only a lowercase word is a context")
	eq(i18n.t("|LOW"), "|LOW")


func test_initial_language() -> void:
	eq(i18n.initial_lang("", "it"), "it", "follows the system")
	eq(i18n.initial_lang("", "IT_it"), "it")
	eq(i18n.initial_lang("", "de"), "en", "unknown system language: English")
	eq(i18n.initial_lang("en", "it"), "en", "the saved choice wins")
	eq(i18n.initial_lang("xx", "it"), "it", "an unknown saved choice is ignored")


func test_signal_and_setting() -> void:
	_lang("en")
	var got: Array[String] = []
	i18n.lang_changed.connect(func(id: String) -> void: got.append(id))
	_lang("it")
	_lang("it")
	_lang("xx")
	eq(got, ["it"] as Array[String])
	eq(i18n.speech_lang(), "it")
	eq(Engine.get_main_loop().root.get_node("Settings").get("lang"), "it", "choice persisted")


func test_dictionary() -> void:
	check(i18n.load_data(I18nScript.DATA_PATH), "loads")
	eq(i18n.langs.map(func(l: Dictionary) -> String: return l["id"]), ["en", "it"])
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(I18nScript.DATA_PATH))
	check((d["dicts"]["it"] as Dictionary).size() > 900, "the whole Italian dictionary")
	for k: String in d["dicts"]["it"]:
		if not (d["dicts"]["it"][k] is String):
			check(false, "%s is not a string" % k)
			break
	# A placeholder the English text does not have would show as {name}.
	var ph := RegEx.create_from_string("\\{\\w+\\}")
	for k: String in d["dicts"]["it"]:
		for m: RegExMatch in ph.search_all(d["dicts"]["it"][k]):
			check(k.contains(m.get_string()), "%s in the Italian of: %s" % [m.get_string(), k])
