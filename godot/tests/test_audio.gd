extends TestCase
## Sound and music player (audio/audio.gd) against the rendered files
## (audio/sounds.json, tools/audio/render.py).

# Every soundQ event kind of the React build (processSounds) with the
# fields its callers send.
const EVENTS: Array[Dictionary] = [
	{t = "shot", w = "pistol", x = 300.0}, {t = "shot", w = "revolver"}, {t = "shot", w = "smg"},
	{t = "shot", w = "rifle", x = 900.0}, {"t": "shot", "w": "ak", "in": true}, {t = "shot", w = "mg"},
	{t = "shot", w = "shotgun"}, {"t": "shot", "w": "dbarrel", "in": true}, {t = "shot", w = "hunting"},
	{"t": "shot", "w": "sniper", "in": true}, {"t": "fire", "w": "smg", "x": 10.0, "in": true}, {t = "shot", w = "flamer"},
	{t = "shell"},
	{t = "reload", w = "pistol", dur = 300.0}, {t = "reload", w = "revolver", dur = 1700.0}, {t = "reload", w = "smg", dur = 1500.0},
	{t = "reload", w = "rifle", dur = 1900.0}, {t = "reload", w = "ak", dur = 2100.0}, {t = "reload", w = "shotgun", dur = 2200.0},
	{t = "reload", w = "dbarrel", dur = 1600.0}, {t = "reload", w = "hunting", dur = 2300.0}, {t = "reload", w = "sniper", dur = 2400.0},
	{t = "hit", x = 500.0}, {t = "hit", zt = "runner", dmg = 14.0, live = true}, {t = "hit", zt = "spitter", live = true}, {t = "hit", zt = "tank", dmg = 60.0, live = true}, {t = "hit", zt = "brute", live = true},
	{t = "hit", zt = "walker", live = true}, {t = "hit", zt = "gunman", live = false}, {t = "acid"},
	{t = "zdie", zt = "walker"}, {t = "zdie", zt = "runner"}, {t = "zdie", zt = "brute"}, {t = "zdie", zt = "tank"}, {t = "zdie", zt = "spitter"},
	{t = "groan", zt = "walker"}, {t = "groan", zt = "runner"}, {t = "groan", zt = "brute"}, {t = "groan", zt = "tank"}, {t = "groan", zt = "spitter"},
	{t = "zatk"}, {t = "zatk", zt = "runner"}, {t = "zatk", zt = "spitter"}, {t = "zatk", zt = "tank"}, {t = "zatk", zt = "brute"}, {t = "hdie", deep = 0.0}, {t = "hdie", deep = 1.0}, {t = "hshout", deep = 0.5}, {t = "hhurt"},
	{t = "melee", m = "knife"}, {t = "melee", m = "bat"}, {t = "melee", m = "machete"}, {t = "slash", m = "axe"}, {t = "melee", m = "axe", zt = "tank", kill = true}, {t = "melee", m = "bat", zt = "walker", kill = true},
	{t = "swish", m = "knife"}, {t = "swish", m = "bat"}, {t = "swish", m = "machete"}, {t = "swish", m = "axe"},
	{t = "mbreak", m = "bat"}, {t = "mbreak", m = "axe"}, {t = "mbreak", m = "machete"}, {t = "mbreak", m = "knife"},
	{t = "explosion"}, {t = "grenade"}, {t = "pin"}, {t = "clink"}, {t = "roll"}, {t = "swap"}, {t = "roar"}, {t = "roar", boss = true}, {t = "clink", m = "wood"}, {t = "bhit", m = "wood"}, {t = "spit"},
	{t = "pickup"}, {t = "thud"}, {t = "bhit"}, {t = "wclr"}, {t = "squelch"},
	{t = "staticStart", level = 0.8}, {t = "staticStop"},
	{t = "heliStart", intensity = 0.7}, {t = "heliStop"}, {t = "windStart", intensity = 0.6}, {t = "windStop"},
	{t = "cityHum"}, {t = "cityHumStop"},
	{t = "siren"}, {t = "scream"}, {t = "crackle"}, {t = "titleSting"},
	{t = "bite"}, {t = "door"}, {t = "fall"}, {t = "ricochet"}, {t = "stone"}, {t = "scream", level = 0.3}, {t = "shot", w = "pistol", level = 0.2},
	{t = "step"}, {t = "step", floor = "wood"}, {t = "step", floor = "tile"}, {t = "step", floor = "metal"},
	{t = "ui", n = "click"}, {t = "ui", n = "hover"}, {t = "ui", n = "confirm"}, {t = "ui", n = "deny"}, {t = "ui", n = "build"}, {t = "ui", n = "heal"}, {t = "ui", n = "beep"},
	{t = "loopStart", n = "fire", level = 1.0}, {t = "loopStart", n = "fire", level = 0.5}, {t = "loopStop", n = "fire"},
	{t = "chatter", pitch = "low", syllables = 2}, {t = "chatter", pitch = 180.0, syllables = 6, urgent = true},
]

var _idx: Dictionary


func before_each() -> void:
	_idx = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sounds.json"))
	Audio.unlocked = true
	Audio.tick(5.0)   # past every throttle


func after_each() -> void:
	Audio.set_music("none")
	for k: String in ["static", "heli", "wind", "cityHum", "bed"]:
		Audio._loop_stop(k, 0.01)
	Audio.tick(2.0)


func test_every_event_has_files() -> void:
	var events: Dictionary = _idx["events"]
	for name: String in events:
		var e: Dictionary = events[name]
		for bv: Array in e["v"]:
			var bank: Dictionary = _idx["banks"].get(bv[0], {})
			if not check(not bank.is_empty(), "%s: bank %s" % [name, bv[0]]):
				continue
			check(ResourceLoader.exists("res://audio/" + str(bank["file"])), "%s: %s" % [name, bank["file"]])
			check(int(bv[1]) < (bank["at"] as Array).size(), "%s: part %s" % [name, bv[1]])
		# Every variation is a different sound.
		var seen := {}
		for bv: Array in e["v"]:
			seen[str(bv)] = true
		eq(seen.size(), (e["v"] as Array).size(), name + " variations")
	for group: String in ["loop", "music", "sting", "cue"]:
		for name: String in _idx[group]:
			check(ResourceLoader.exists("res://audio/" + str(_idx[group][name]["file"])), "%s %s" % [group, name])
	# What the player looks up for each React event kind.
	for w: String in ["pistol", "revolver", "smg", "rifle", "ak", "mg", "shotgun", "dbarrel", "hunting", "sniper"]:
		check(events.has("shot.%s.out" % w), "shot " + w)
		check(w == "mg" or events.has("shot.%s.in" % w), "indoor shot " + w)
	for cls: String in _idx["reload"]:
		for i in (_idx["reload"][cls]["at"] as Array).size():
			check(events.has("reload.%s.%d" % [cls, i]), "reload %s %d" % [cls, i])
	for n: String in ["shell", "hit.flesh", "hit.light", "hit.heavy", "hit.wet", "gore", "acid", "hhurt", "zdie.thud", "explosion", "grenade", "pin", "clink.metal", "clink.wood", "roll", "swap", "roar.brute", "roar.boss", "spit",
			"pickup", "thud", "bhit", "bhit.wood", "stone", "wclr", "squelch", "siren", "scream", "crackle", "titleSting", "bedKick"]:
		check(events.has(n), n)
	for zt: String in ["walker", "runner", "spitter", "tank", "brute"]:
		for what: String in ["groan", "zatk", "zhurt", "zdie"]:
			check(events.has("%s.%s" % [what, zt]), "%s %s" % [what, zt])
	for d in 4:
		check(events.has("hdie.%d" % d) and events.has("hshout.%d" % d), "human voice %d" % d)
	for m: String in ["knife", "bat", "machete", "axe"]:
		check(events.has("melee." + m) and events.has("swish." + m), "melee " + m)
	for m: String in ["knife", "bat", "axe"]:
		check(events.has("mbreak." + m), "mbreak " + m)
	for p: String in ["low", "mid", "high"]:
		for s in range(2, 7):
			check(events.has("chatter.%s.%d" % [p, s]) and events.has("chatter.%s.%du" % [p, s]), "chatter %s %d" % [p, s])
	for k: String in ["heli", "wind", "static", "cityHum", "bed", "night", "fire", "room", "crowd", "engine", "rain"]:
		check((_idx["loop"] as Dictionary).has(k), "loop " + k)
	for k: String in ["title", "command", "siege.0", "siege.1", "siege.2", "siege.0b", "siege.1b", "siege.2b",
			"sortie.0", "sortie.1", "sortie.2", "finale.0", "finale.1", "siege.low.0", "siege.low.1", "siege.low.2"]:
		check((_idx["music"] as Dictionary).has(k), "music " + k)
	check((_idx["sting"] as Dictionary).has("victory") and (_idx["sting"] as Dictionary).has("defeat"), "stings")


# Download budget: everything under res://audio stays small.
func test_size_budget() -> void:
	var bytes := 0
	var files := 0
	for dir: String in ["res://audio/sfx", "res://audio/music"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".ogg"):
				bytes += FileAccess.get_file_as_bytes(dir + "/" + f).size()
				files += 1
	check(files > 30 and files < 400, "%d files" % files)
	check(bytes < 12_200_000, "%d bytes" % bytes)


# No tool or encoder tags in the files: the Vorbis comment header is
# empty (no vendor string, no tags).
func test_files_carry_no_tags() -> void:
	for dir: String in ["res://audio/sfx", "res://audio/music"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".ogg"):
				continue
			var b := FileAccess.get_file_as_bytes(dir + "/" + f)
			var s := b.get_string_from_ascii()
			check(b.size() > 0 and s.find("Lavf") < 0 and s.find("libVorbis") < 0 and s.find("encoder") < 0, f)


func test_plays_every_event() -> void:
	for e in EVENTS:
		Audio.play(e)
		Audio.tick(0.3)
	Audio.tick(3.0)
	check(true)


func test_shot_voice_limit() -> void:
	# Automatic fire from a full squad and the wall guns: the gate holds
	# 16 voices, and players never exceed the pool.
	var max_live := 0
	for i in 120:
		for w: String in ["rifle", "smg", "mg", "pistol", "ak", "shotgun"]:
			Audio.play({t = "shot", w = w, x = 200.0 + i})
		max_live = maxi(max_live, Audio.live_shots())
		Audio.tick(0.017)
	check(max_live <= 16, "live shots %d" % max_live)
	check(max_live >= 12, "the gate let the fire through (%d)" % max_live)
	var playing := 0
	for c in Audio.get_children():
		if c is AudioStreamPlayer2D and (c as AudioStreamPlayer2D).playing:
			playing += 1
	check(playing <= Audio.VOICES, "players %d" % playing)


func test_same_gun_same_instant_plays_once() -> void:
	Audio.play({t = "shot", w = "rifle"})
	Audio.play({t = "shot", w = "rifle"})
	eq(Audio.live_shots(), 1)


func test_melee_pileup_plays_three() -> void:
	var before := Audio.started
	for i in 6:
		Audio.play({t = "melee", m = "bat"})
	eq(Audio.started - before, 3)


func test_groan_spacing() -> void:
	var before := Audio.started
	Audio.play({t = "groan", zt = "walker"})
	Audio.play({t = "groan", zt = "walker"})
	Audio.tick(0.5)
	Audio.play({t = "groan", zt = "runner"})
	eq(Audio.started - before, 1, "one groan per 0.65–1.15 s")
	Audio.tick(1.2)
	Audio.play({t = "groan", zt = "runner"})
	eq(Audio.started - before, 2)


func test_reload_layers_follow_the_reload_time() -> void:
	var before := Audio.started
	Audio.play({t = "reload", w = "rifle", dur = 2000.0})
	eq(Audio.started - before, 1, "first layer at once")
	Audio.tick(0.85)
	eq(Audio.started - before, 2, "mag seated at 42 %")
	Audio.tick(0.65)
	eq(Audio.started - before, 3, "charging handle at 74 %")


func test_music_follows_intensity() -> void:
	Audio.set_music("siege", 0.0, {})
	eq(Audio.music_debug()["key"], "siege.0")
	for i in 20:
		Audio.set_music("siege", 1.0, {})
	eq(Audio.music_debug()["key"], "siege.2", "rises fast")
	Audio.set_music("siege", 1.0, {boss = true, low = true})
	eq(Audio.music_debug()["key"], "siege.2b", "boss layer")
	check(Audio.music_debug()["low"], "low-wall voice")
	for i in 4:
		Audio.set_music("siege", 0.0, {})
	eq(Audio.music_debug()["key"], "siege.2", "settles slowly")
	for i in 60:
		Audio.set_music("siege", 0.0, {})
	eq(Audio.music_debug()["key"], "siege.0")
	Audio.set_music("victory")
	eq(Audio.music_debug()["state"], "victory")
	Audio.tick(7.0)
	eq(Audio.music_debug()["key"], "title", "the title theme after the sting")


func test_music_off_and_duck() -> void:
	Settings.music = false
	Audio.set_music("command")
	eq(Audio.music_debug()["state"], "none")
	Settings.music = true
	Audio.set_music("command")
	eq(Audio.music_debug()["key"], "command")
	Audio.duck(true)
	Audio.tick(0.5)
	check(Audio.music_debug()["ducked"], "ducked under a voice")
	Audio.duck(false)
	Audio.tick(3.0)
	check(not Audio.music_debug()["ducked"], "restored")


# Every cutscene has its score, as long as the cutscene.
func test_cutscene_scores() -> void:
	var len := {intro = CineIntro.INTRO_DURATION, defeat = CineDefeat.DEFEAT_DURATION, evac = CineEvac.EVAC_DURATION,
		extraction = CineExtraction.EXTRACTION_DURATION, extraction_failure = CineExtraction.EXTRACTION_DURATION}
	for k: String in len:
		check(float(_idx["cue"][k]["len"]) >= float(len[k]) / 1000.0, "cue " + k)
	Audio.cue("intro", 3.0)
	eq(Audio.music_debug()["cue"], "intro")
	Audio.cue_stop()
	eq(Audio.music_debug()["cue"], "")
	Audio.cue("transmission")
	eq(Audio.music_debug()["cue"], "transmission", "a loop: transmissions differ in length")
	Audio.cue_stop()
	Settings.music = false
	Audio.cue("intro")
	eq(Audio.music_debug()["cue"], "", "MUSIC off")
	Settings.music = true


# What the cutscenes' sound tables ask for exists.
func test_cutscene_sounds_exist() -> void:
	for row: Array in CineIntro.SOUNDS + CineDefeat.SOUNDS:
		var e: Dictionary = row[1]
		if str(e["t"]).begins_with("loop"):
			check((_idx["loop"] as Dictionary).has(e["n"]), str(e))
		elif e["t"] == "say":
			check(FileAccess.get_file_as_string("res://cine/intro.gd").contains("I18n.t(\"%s\")" % str(e["line"]).replace("\"", "\\\"")), "spoken as captioned: " + str(e["line"]))


func test_ambience_follows_the_screen() -> void:
	Audio.set_ambience({night = 1.0, fire = 0.5})
	eq((Audio.music_debug()["ambience"] as Array).size(), 2)
	Audio.set_ambience({room = 1.0})
	eq(Audio.music_debug()["ambience"], ["room"])
	Audio.set_ambience({})
	eq((Audio.music_debug()["ambience"] as Array).size(), 0)


func test_buttons_click() -> void:
	var b := Button.new()
	Audio.add_child(b)
	var before := Audio.started
	b.pressed.emit()
	eq(Audio.started - before, 1)
	b.set_meta("snd", "")
	Audio.tick(1.0)
	b.pressed.emit()
	eq(Audio.started - before, 1, "a silent button")
	b.free()


func _playing() -> int:
	var n := 0
	for c in Audio.get_children():
		if c is AudioStreamPlayer2D and (c as AudioStreamPlayer2D).playing:
			n += 1
	return n


# On the web AudioServer.add_bus() cuts Master off the speakers
# (audio.gd, _setup_buses): the buses must come from the layout file.
func test_buses_come_from_the_layout() -> void:
	var l: AudioBusLayout = load("res://default_bus_layout.tres")
	for i in 3:
		eq(str(l.get("bus/%d/name" % i)) if i > 0 else AudioServer.get_bus_name(0), ["Master", "SFX", "Music"][i])
		eq(AudioServer.get_bus_name(i), ["Master", "SFX", "Music"][i])
	eq(AudioServer.bus_count, 3)
	eq(AudioServer.get_bus_effect_count(0), 1)
	check(not FileAccess.get_file_as_string("res://audio/audio.gd").contains("AudioServer.add_bus()\n"), "no bus made in code")


# Who is hit, by what and what they are changes what is heard.
func test_sounds_follow_who_and_what() -> void:
	var heard := func(e: Dictionary) -> Array:
		Audio.tick(5.0)
		Audio._last_pick.clear()
		Audio.play(e)
		Audio.tick(0.5)
		return Audio._last_pick.keys()
	for zt: String in ["walker", "runner", "spitter", "tank", "brute"]:
		check(heard.call({t = "groan", zt = zt}).has("groan." + zt), "groan " + zt)
		check(heard.call({t = "zatk", zt = zt}).has("zatk." + zt), "attack " + zt)
		check(heard.call({t = "zdie", zt = zt}).has("zdie." + zt), "death " + zt)
	check(heard.call({t = "hit", zt = "brute"}).has("hit.heavy"), "a bullet in a brute")
	check(heard.call({t = "hit", zt = "spitter"}).has("hit.wet"), "a bullet in a spitter")
	check(heard.call({t = "hit"}).has("hit.flesh"), "a bullet in a man")
	var axe: Array = heard.call({t = "melee", m = "axe", zt = "tank", kill = true})
	check(axe.has("melee.axe") and axe.has("hit.heavy") and axe.has("gore"), "an axe finishing a tank")
	eq(heard.call({t = "melee", m = "knife", zt = "walker"}), ["melee.knife"], "a knife that does not kill")
	check(heard.call({t = "clink", m = "wood"}).has("clink.wood"), "a bullet in wood")
	check(heard.call({t = "bhit", m = "wood"}).has("bhit.wood"), "a blow on a barricade")
	check(heard.call({t = "roar", boss = true}).has("roar.boss"), "a boss")
