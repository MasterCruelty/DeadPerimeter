class_name Radio
## Tactical radio (port of src/audio/radio.js): picks a line from a
## category, voices it through Audio.speak and leaves a subtitle on the
## state (state.radioMsg) for the radio panel. Scripted lines (an
## explicit line or an NPC speaker) also go to the radio log.
##
## As in the React build the cooldown and the panel's timing run on the
## wall clock (Time.get_ticks_msec), not the siege's simulated clock, so
## the panel keeps its pace at 2x. Line picks use their own generator so
## the radio never shifts the siege's seeded random sequence.

## Named voices besides the squad (names and colours from the NPC and
## Compact tables, as in the React build).
static var SPEAKERS: Dictionary = {
	reyes = {name = DQuests.NPCS["reyes"]["name"], color = DQuests.NPCS["reyes"]["color"], pitch = "high"},
	hale = {name = DQuests.NPCS["hale"]["name"], color = DQuests.NPCS["hale"]["color"], pitch = "low"},
	jun = {name = DQuests.NPCS["jun"]["name"], color = DQuests.NPCS["jun"]["color"], pitch = "mid"},
	voss = {name = DFaction.COMPACT["leader"], color = DFaction.COMPACT["color"], pitch = "mid"},
	command = {name = "Central Command", color = "#ff9a70", pitch = "low"},
}

const RADIO_LINES := {
	advance = ["Moving up!", "Pushing forward!", "On the move!", "Advancing!", "Squad, forward!"],
	retreat = ["Falling back!", "Pulling back!", "Cover me!", "Back to the wall!", "Withdrawing!"],
	reload = ["Reloading!", "Mag out!", "Switching mags!", "Cover, reloading!", "Last one in!"],
	hurt = ["I'm hit!", "Took one!", "Medic!", "I'm bleeding!", "They got me!"],
	kill = ["Got him!", "Target down!", "One less!", "Clear!", "Hostile down!"],
	evacIn = ["Black Hawk inbound", "Bird on approach", "Eyes on the LZ"],
	evacBoard = ["Door's open!", "Move move move!", "Get them aboard!", "Last call, civvies!"],
	evacOut = ["Wheels up!", "Going home!", "RTB confirmed", "Omega, we have them"],
	deploy = ["Manning the wall!", "Defensive positions!", "Ready up!"],
	lowAmmo = ["Almost dry!", "Running low!", "Ammo!", "Cover, I'm out!"],
	baseHit = ["Wall took a hit!", "Breach attempt!", "They're at the gate!"],
	sortieOut = ["Radio check. Get what you need and get back to the van.",
		"Hale here. Keep the chatter short and the van close.",
		"We keep the gate warm for you. Eyes open out there."],
	defeat = ["I'm out!", "They're everywhere!", "For Fort Omega!", "Cover me!",
		"Mag dry!", "Tell my family...", "Hold the line!", "No more rounds!"],
}

const PITCHES := ["low", "mid", "high"]
const LOG_MAX := 40

static var _log: Array = []
static var _story: bool = false         # the last call was a named voice's
static var _pick := RandomNumberGenerator.new()
## Tests pin the clock of the cooldowns and the panel here (ms).
static var fixed_now: float = -1.0


static func now() -> float:
	return fixed_now if fixed_now >= 0.0 else float(Time.get_ticks_msec())


static func radio_log() -> Array:
	return _log


static func clear_radio_log() -> void:
	_log.clear()


static func log_radio(e: Dictionary) -> void:
	var entry := e.duplicate()
	entry["when"] = int(Time.get_unix_time_from_system() * 1000.0)
	_log.push_front(entry)
	if _log.size() > LOG_MAX:
		_log.resize(LOG_MAX)


## Display name (translated) and colour of a radioMsg or log entry.
static func speaker_info(m: Dictionary) -> Dictionary:
	var who: Variant = m.get("who")
	if who is Dictionary and (who as Dictionary).has("npc") and SPEAKERS.has(who["npc"]):
		var npc: Dictionary = SPEAKERS[who["npc"]]
		return {name = I18n.t(npc["name"]), color = npc["color"]}
	var name: Variant = m.get("name")
	var soldier: bool = who is Dictionary and (who as Dictionary).has("soldier")
	return {name = name if name else I18n.t("Radio"), color = "#8aff8a" if soldier else "#9ad0ff"}


## The bits of a soldier the portrait needs.
static func soldier_who(s: Dictionary) -> Dictionary:
	return {
		name = s.get("name", ""), id = s.get("lookId", s.get("origId", s.get("id", 0))),
		veteran = bool(s.get("veteran", false)), civilian = bool(s.get("civilian", false)), compact = bool(s.get("compact", false)),
		police = bool(s.get("police", false)), swat = bool(s.get("swat", false)), bandit = bool(s.get("bandit", false)),
		jacket = s.get("jacket"), colonel = bool(s.get("colonel", false)),
	}


## pushRadio(state, category, opts): opts = {speaker, from, pitch, urgent,
## line, params, cooldown (ms, default 1300), dur, log}.
static func push_radio(state: Dictionary, category: String, opts: Dictionary = {}) -> void:
	var t := now()
	var cd: float = opts.get("cooldown", 1300.0)
	if state.get("_lastRadioAt") and t - float(state["_lastRadioAt"]) < cd:
		return
	# A routine call does not cut somebody with something to say.
	if not opts.get("line") and _story and Audio.speech_left() > 0.0:
		return
	state["_lastRadioAt"] = t
	var pool: Array = RADIO_LINES.get(category, [])
	if pool.is_empty():
		return
	var text: String = opts["line"] if opts.get("line") else pool[_pick.randi() % pool.size()]
	var from: String = opts.get("from", "")
	var npc: Dictionary = SPEAKERS.get(from, {})
	var speaker: Dictionary = opts.get("speaker", {})
	var pitch: Variant
	if opts.has("pitch"):
		pitch = opts["pitch"]
	elif not speaker.is_empty() and speaker.get("voicePitch") is int:
		pitch = speaker["voicePitch"]
	elif not npc.is_empty():
		pitch = npc["pitch"]
	else:
		var h := 0
		for i in text.length():
			h = Ent._i32(h * 31 + text.unicode_at(i))
		pitch = PITCHES[absi(h) % PITCHES.size()]
	var name: Variant = speaker.get("name") if not speaker.is_empty() else (npc["name"] if not npc.is_empty() else null)
	var params: Dictionary = opts.get("params", {}) if opts.get("params") is Dictionary else {}
	var body := I18n.t(text, params)
	var subtitle: String = ("%s: %s" % [I18n.t(name) if not npc.is_empty() else name, body]) if name else body
	var who: Variant = {soldier = soldier_who(speaker)} if not speaker.is_empty() else ({npc = from} if not npc.is_empty() else null)
	state["radioMsg"] = {
		text = subtitle, line = text, params = params, name = name, who = who, npc = not npc.is_empty(),
		at = t, dur = float(opts.get("dur", 2200.0)), category = category, urgent = bool(opts.get("urgent", false)),
	}
	if not npc.is_empty() or opts.get("log", false):
		log_radio({line = text, params = params, name = name, who = who, npc = not npc.is_empty(), category = category})
	var voice := {pitch = pitch, urgent = bool(opts.get("urgent", false)), name = name}
	if who is Dictionary:
		voice.merge(who)
	Audio.speak(text, params, voice)
	_story = not npc.is_empty()
	# The panel stays as long as the voice.
	state["radioMsg"]["dur"] = maxf(state["radioMsg"]["dur"], Audio.speech_left() * 1000.0 + 300.0)
