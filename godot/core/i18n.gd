extends Node
## Game languages (autoload `I18n`). English is the source: every string
## on screen is written in English and passed through t(), which returns
## the translation for the current language, or the English text when
## there is none, so nothing ever shows blank.
##
##   I18n.t("LAUNCH SORTIE")                       -> "LANCIA LA SORTITA"
##   I18n.t("Wave {n}/{max}", {n = 3, max = 30})   -> "Ondata 3/30"
##
## A key may carry a context ("ammo|LOW") when the same English word
## needs different translations; without a translation the context is
## dropped ("LOW").
##
## The dictionaries live in src/i18n (shared with the React build) and
## reach Godot through tools/i18n-to-godot.mjs, which writes
## res://i18n/translations.json. Translate at display time only: values
## that double as ids (place names in saves...) stay in English.

signal lang_changed(id: String)

const DATA_PATH := "res://i18n/translations.json"

## [{id, label, speech}] in display order.
var langs: Array[Dictionary] = []
var lang: String = "en"

var _dicts: Dictionary[String, Dictionary] = {}
var _dict: Dictionary = {}
static var _param_re: RegEx
static var _ctx_re: RegEx
## Test runs set this to {} to collect the strings with no translation.
var missing: Variant = null


func _init() -> void:
	load_data(DATA_PATH)


func _ready() -> void:
	lang = initial_lang(Settings.lang, OS.get_locale_language())
	_dict = _dicts.get(lang, {})
	_sync_document_lang()


## Loads the converted dictionaries. Returns false if the file is missing
## or malformed (the game then shows English).
func load_data(path: String) -> bool:
	langs.clear()
	_dicts.clear()
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text) if text != "" else null
	if not (data is Dictionary) or int(data.get("format", 0)) != 1:
		push_error("i18n: cannot read %s" % path)
		langs.append({id = "en", label = "English", speech = "en"})
		return false
	for l: Variant in data["langs"]:
		langs.append(l as Dictionary)
	var dicts: Dictionary = data["dicts"]
	for id: String in dicts:
		_dicts[id] = dicts[id]
	_dict = _dicts.get(lang, {})
	return true


func has_lang(id: String) -> bool:
	return langs.any(func(l: Dictionary) -> bool: return l["id"] == id)


## First-launch rule: the saved choice, else the system language when it
## is one of ours, else English.
func initial_lang(saved: String, system: String) -> String:
	if saved != "" and has_lang(saved):
		return saved
	var sys := system.to_lower()
	for l in langs:
		if sys.begins_with(l["id"]):
			return l["id"]
	return "en"


func set_lang(id: String) -> void:
	if not has_lang(id) or id == lang:
		return
	lang = id
	_dict = _dicts.get(lang, {})
	Settings.set_lang(id)
	_sync_document_lang()
	lang_changed.emit(id)


## Language code for text-to-speech voices.
func speech_lang() -> String:
	for l in langs:
		if l["id"] == lang:
			return l["speech"]
	return "en"


func t(s: String, params: Dictionary = {}) -> String:
	var d: Variant = _dict.get(s)
	if missing != null and lang != "en" and not (d is String):
		missing[s] = true
	return fill(d if d is String else bare(s), params)


## The translation only when one exists ("" otherwise): speech falls back
## to the English line with an English voice.
func t_if_any(s: String, params: Dictionary = {}) -> String:
	var d: Variant = _dict.get(s)
	return fill(d, params) if d is String else ""


## Replaces {name} with params.name; unknown placeholders stay as written.
static func fill(s: String, params: Dictionary) -> String:
	if params.is_empty() or s.find("{") < 0:
		return s
	if _param_re == null:
		_param_re = RegEx.create_from_string("\\{(\\w+)\\}")
	var out := ""
	var at := 0
	for m in _param_re.search_all(s):
		var k := m.get_string(1)
		out += s.substr(at, m.get_start() - at)
		out += _fmt(params[k]) if params.has(k) else m.get_string()
		at = m.get_end()
	return out + s.substr(at)


## "ammo|LOW" -> "LOW"; anything else unchanged.
static func bare(s: String) -> String:
	var i := s.find("|")
	if i <= 0:
		return s
	if _ctx_re == null:
		_ctx_re = RegEx.create_from_string("^[a-z]+$")
	return s.substr(i + 1) if _ctx_re.search(s.substr(0, i)) else s


# Numbers print as JavaScript would (3, not 3.0).
static func _fmt(v: Variant) -> String:
	if v is float and is_finite(v) and v == floorf(v) and absf(v) < 1e15:
		return str(int(v))
	return str(v)


func _sync_document_lang() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.documentElement.lang = %s" % JSON.stringify(lang))
