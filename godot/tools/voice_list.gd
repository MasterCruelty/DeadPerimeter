class_name VoiceList
## Every line the radio can say and the voices that say it. A line added
## to the game goes in here too (tests/test_speech.gd finds the missing
## ones), then tools/audio/voices.py records it.

const SQUAD := ["m1", "m2", "m3", "f1", "f2"]
## Lines a soldier of any voice can say.
const SOLDIER := ["{boss} is down!", "Got the crate!", "I've got point!", "Dry! Knife out!", "The colonel is down! Their line is breaking!",
	"Convoy rolling in!", "Mount up! Move move move!", "Wheels up! Going home!", "Big one is down!", "Got the {item}. Back to the van!",
	"Bolt cutters. That chained barricade will not hold now.", "Barricaded. Tearing it down, cover me!", "Frag out!", "Nest is burning!",
	"Car alarm! Here they come!", "Cracking the cache. Cover me!", "Got the survivor! Get them to the exit!", "SOS went quiet... we were too late.",
	"They heard us. More loot, more of them.", "The street is waking up. Grab what counts.", "They keep coming! Think about the van.", "The whole block is on us! Get out!"]
const NPC := {
	hale = ["{boss} incoming, middle lane! Focus fire!", "Survivor running for the gate, lane {lane}! Cover them!", "{name} is inside! Good work!", "Crate is lost. They overran it.",
		"Thirty seconds to the bombs. Get to the van!", "Ten seconds. Run!",
		"Climbers on the wall! Somebody get under it!", "They are digging! Watch the ground at the wall!", "Breach in the wall! Send a man to close it!"],
	reyes = ["{name} is down. I can't reach them out there.", "We lost {name}..."],
	jun = ["The wall is coming apart! I can patch it after, just keep them off it!"],
	voss = ["Omega, this is Colonel Voss. You had your chance. Northgate is at your wall.", "This is Colonel Voss. Turn back, Omega, or be buried with the dead."],
	command = ["Command heard we are running dry. Ammo crate inbound!", "Command dropping a crate in the field. Go get it!"],
}

## How a line is said (MOODS in tools/audio/voices.py): calm, flat, cold,
## bark, alarm, shout, hurt, grim, glad. First by the call it answers,
## then line by line; the rest is said as the voice always speaks.
const CALLS := {advance = "shout", retreat = "shout", reload = "bark", hurt = "hurt", kill = "bark", evacIn = "calm", evacBoard = "shout", evacOut = "glad"}
const MANNERS := {command = "flat", voss = "cold", m1 = "bark", m2 = "bark", m3 = "bark", f1 = "bark", f2 = "bark"}
const MOOD := {
	alarm = ["{boss} incoming, middle lane! Focus fire!", "Survivor running for the gate, lane {lane}! Cover them!",
		"The wall is coming apart! I can patch it after, just keep them off it!", "Runners! A whole pack of them!", "Big ones incoming. Focus fire!",
		"Spitters in the field! Watch the acid!", "Fog rolling in, can't see past the cars!", "Barricaded. Tearing it down, cover me!", "Cracking the cache. Cover me!",
		"\"Hold the perimeter. Civilians evacuate west.\"", "Thirty seconds to the bombs. Get to the van!",
		"Climbers on the wall! Somebody get under it!", "They are digging! Watch the ground at the wall!", "Breach in the wall! Send a man to close it!", "They keep coming! Think about the van."],
	shout = ["Dry! Knife out!", "Frag out!", "Car alarm! Here they come!", "Mount up! Move move move!", "I've got point!", "Mag dry!", "They're everywhere!", "For Fort Omega!",
		"Got the survivor! Get them to the exit!", "Ten seconds. Run!", "The whole block is on us! Get out!"],
	hurt = ["\"…command, this is 0451. We can't hold.\""],
	grim = ["{name} is down. I can't reach them out there.", "We lost {name}...", "Crate is lost. They overran it.", "SOS went quiet... we were too late.",
		"\"All we have left, this is it.\"", "This is all of us. The sample is intact.", "Negative. The sample is gone. Just get us out.",
		"We have the formula. Their names will be remembered.", "Understood, Omega. We will find another vault. Come home.",
		"No contact. Mark Highway 17 as lost.", "All garrisons, this is Command. We need volunteers.",
		"All callsigns be advised — Fort Omega has gone dark.", "God help them.", "Omega... this is Command.", "All other outposts have gone dark."],
	glad = ["{name} is inside! Good work!", "{boss} is down!", "Big one is down!", "The colonel is down! Their line is breaking!", "Nest is burning!", "Got the crate!",
		"Convoy rolling in!", "Wheels up! Going home!", "Sample secure. Everybody made it. Let's go home.", "Fort Omega, you did it. Broadcasting the formula on every channel."],
	calm = ["They heard us. More loot, more of them.", "The street is waking up. Grab what counts.", "Bolt cutters. That chained barricade will not hold now.", "Copy. Lifting off, hang on.", "Copy. Lifting.", "Lifting. Contacts on the roof, not our problem anymore."],
}


## [{line, params, voice, gap, mood}]; the values of `params` are in the current
## language, `gap` is the seconds until the next line of a script (or 0).
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: String in ["advance", "retreat", "reload", "hurt", "kill"]:
		for l: String in Radio.RADIO_LINES[c]:
			_add(out, l, SQUAD, 0.0, CALLS[c])
	for l: String in SOLDIER:
		_add(out, l, SQUAD)
	# The crew of the evacuation: CineEvac's three calls.
	for c: Array in [["evacIn", "mid"], ["evacBoard", "high"], ["evacOut", "low"]]:
		for l: String in Radio.RADIO_LINES[c[0]]:
			_add(out, l, [Speech.voice_of({}, c[1])], 0.0, CALLS[c[0]])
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


static func _add(out: Array[Dictionary], line: String, voices: Array, gap: float = 0.0, call: String = "") -> void:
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
			out.append({line = line, params = p, voice = v, gap = gap, mood = mood_of(line, v, call)})


static func mood_of(line: String, voice: String, call: String = "") -> String:
	for m: String in MOOD:
		if (MOOD[m] as Array).has(line):
			return m
	if call == "":
		# The same words as a call of the squad are said like it.
		for c: String in CALLS:
			if (Radio.RADIO_LINES[c] as Array).has(line):
				return CALLS[c]
	return call if call != "" else MANNERS.get(voice, "calm")


static func names() -> Array:
	return ["Alpha", "Bravo", "Charlie"] + DExpeditions.RECRUIT_NAMES + SiegeEvents.SURVIVOR_NAMES


static func items() -> Array:
	var out := DQuests.STORY.filter(func(q: Dictionary) -> bool: return q.get("item") != null).map(func(q: Dictionary) -> String: return q["item"])
	for l: Array in DQuests.FETCH_ITEMS.values():
		out.append_array(l)
	return out
