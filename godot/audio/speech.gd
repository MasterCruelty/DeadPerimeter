class_name Speech
## Recorded radio voices: who speaks with which voice, and where each
## line is. The clips are made beforehand by tools/audio/voices.py
## (index: res://audio/voices.json, language -> voice -> text -> [file,
## start, length]), so a line sounds the same on every device, offline
## too. tools/voice_list.gd lists every line that needs one.

const INDEX := "res://audio/voices.json"
## Voices with a name of their own on the net.
const NPCS := ["reyes", "hale", "jun", "voss", "command"]
## The squad's: three men and two women.
const MEN := ["m1", "m2", "m3"]
const WOMEN := ["f1", "f2"]
## Voices of the cinematics' callsigns.
const CALLSIGNS := {"NHPD": "m2", "0451": "m3", "Omega-7": "m1", "Omega": "m1", "Dustoff 2-1": "m3"}
## Said for a name nobody recorded (an old save's).
const ANYONE := {en = "one of ours", it = "uno dei nostri"}

static var _idx: Dictionary = {}


static func index() -> Dictionary:
	if _idx.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		_idx = d if d is Dictionary else {lines = {}, db = {}}
	return _idx


## The voice of a radio `who` ({npc} | {soldier} | {name}); `pitch` is a
## soldier's own (115-235) or a preset. A soldier's goes with the face.
static func voice_of(who: Dictionary, pitch: Variant) -> String:
	if NPCS.has(str(who.get("npc", ""))):
		return who["npc"]
	var k := 1
	if pitch is int or pitch is float:
		k = 0 if float(pitch) < 150.0 else (1 if float(pitch) < 200.0 else 2)
	elif str(pitch) in ["low", "high"]:
		k = 0 if str(pitch) == "low" else 2
	if who.get("soldier") is Dictionary and People.soldier_look(who["soldier"]).get("soft", false):
		return WOMEN[k % 2]
	return CALLSIGNS.get(str(who.get("name", "")), MEN[k])


## `line` as it is said in `lang`, without quotes.
static func text(line: String, params: Dictionary, lang: String) -> String:
	var s := I18n.fill(line, params) if lang == "en" else I18n.t_if_any(line, params)
	return s.replace("\"", "").strip_edges()


## [file, start, length] of a line in the game's language, [] if nobody
## recorded it.
static func find(voice: String, line: String, params: Dictionary = {}) -> Array:
	var lang := I18n.speech_lang()
	var said: Dictionary = (index()["lines"] as Dictionary).get(lang, {}).get(voice, {})
	var clip: Array = said.get(text(line, params, lang), [])
	if clip.is_empty() and params.has("name"):
		var p := params.duplicate()
		p["name"] = ANYONE.get(lang, "")
		clip = said.get(text(line, p, lang), [])
	return clip
