class_name VoiceList
## Every line the radio can say and the voices that say it. A line added
## to the game goes in here too (tests/test_speech.gd finds the missing
## ones), then tools/audio/voices.py records it.

const SQUAD := ["m1", "m2", "m3", "f1", "f2"]
## Lines a soldier of any voice can say.
const SOLDIER := ["{boss} is down!", "Got the crate!", "I've got point!", "Dry! Knife out!", "The colonel is down! Their line is breaking!",
	"Convoy rolling in!", "Mount up! Move move move!", "Wheels up! Going home!", "Big one is down!", "Got the {item}. Back to the van!",
	"Bolt cutters. That chained barricade will not hold now.", "Barricaded. Tearing it down, cover me!", "Frag out!", "Nest is burning!",
	"Car alarm! Here they come!", "Cracking the cache. Cover me!", "Got the survivor! Get them to the exit!", "SOS went quiet... we were too late."]
const NPC := {
	hale = ["{boss} incoming, middle lane! Focus fire!", "Survivor running for the gate, lane {lane}! Cover them!", "{name} is inside! Good work!", "Crate is lost. They overran it."],
	reyes = ["{name} is down. I can't reach them out there.", "We lost {name}..."],
	jun = ["The wall is coming apart! I can patch it after, just keep them off it!"],
	voss = ["Omega, this is Colonel Voss. You had your chance. Northgate is at your wall.", "This is Colonel Voss. Turn back, Omega, or be buried with the dead."],
	command = ["Command heard we are running dry. Ammo crate inbound!", "Command dropping a crate in the field. Go get it!"],
}


## [{line, params, voice, gap}]; the values of `params` are in the current
## language, `gap` is the seconds until the next line of a script (or 0).
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: String in ["advance", "retreat", "reload", "hurt", "kill"]:
		for l: String in Radio.RADIO_LINES[c]:
			_add(out, l, SQUAD)
	for l: String in SOLDIER:
		_add(out, l, SQUAD)
	# The crew of the evacuation: CineEvac's three calls.
	for c: Array in [["evacIn", "mid"], ["evacBoard", "high"], ["evacOut", "low"]]:
		for l: String in Radio.RADIO_LINES[c[0]]:
			_add(out, l, [Speech.voice_of({}, c[1])])
	for l: String in Radio.RADIO_LINES["sortieOut"]:
		_add(out, l, ["hale"])
	for m: Variant in DWaveMods.WAVE_MODS.values():
		if m is Dictionary and m.get("radio"):
			_add(out, m["radio"], ["hale"])
	for v: String in NPC:
		for l: String in NPC[v]:
			_add(out, l, [v])
	for d: Dictionary in CineDefeat.DEFENDERS:
		_add(out, d["line"], [Speech.voice_of({}, Ent.pick_voice_pitch(d["name"], "recruit"))])
	for script: Array in scripts():
		for i in script.size():
			var l: Dictionary = script[i]
			var gap := (float(script[i + 1]["at"]) - float(l["at"])) / 1000.0 if i + 1 < script.size() else 0.0
			_add(out, l["text"], [Speech.voice_of({npc = "command"} if l["speaker"] == "Command" else {name = l["speaker"]}, l["pitch"])], gap)
	for s: Array in CineIntro.SOUNDS:
		if s[1]["t"] == "say":
			_add(out, s[1]["line"], [Speech.voice_of(s[1]["who"], s[1]["who"]["pitch"])])
	return out


## The scripted lines of the cinematics, [{at (ms), speaker, pitch, text}].
static func scripts() -> Array:
	return CineExtraction.SCRIPTS.values() + [CineDefeat.COMMAND_LINES] + Transmissions.DATA.values().map(func(t: Dictionary) -> Array: return t["lines"])


static func _add(out: Array[Dictionary], line: String, voices: Array, gap: float = 0.0) -> void:
	var fills: Array[Dictionary] = []
	if line.contains("{name}"):
		for n: String in names() + [Speech.ANYONE[I18n.speech_lang()]]:
			fills.append({name = n})
	elif line.contains("{boss}"):
		for b: String in DWaveMods.BOSS_NAMES:
			fills.append({boss = I18n.t(b)})
	elif line.contains("{item}"):
		for i: String in items():
			fills.append({item = I18n.t(i).to_lower()})
	elif line.contains("{lane}"):
		for i in 3:
			fills.append({lane = i + 1})
	else:
		fills.append({})
	for v: String in voices:
		for p in fills:
			out.append({line = line, params = p, voice = v, gap = gap})


static func names() -> Array:
	return ["Alpha", "Bravo", "Charlie"] + DExpeditions.RECRUIT_NAMES + SiegeEvents.SURVIVOR_NAMES


static func items() -> Array:
	var out := DQuests.STORY.filter(func(q: Dictionary) -> bool: return q.get("item") != null).map(func(q: Dictionary) -> String: return q["item"])
	for l: Array in DQuests.FETCH_ITEMS.values():
		out.append_array(l)
	return out
