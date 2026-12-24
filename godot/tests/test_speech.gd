extends TestCase
## The recorded radio voices: every line of the game has its clip.

var _lang: String


func before_each() -> void:
	_lang = I18n.lang
	Audio.unlock()
	Audio.stop_speech()
	Audio.unvoiced.clear()


func after_each() -> void:
	_use(_lang)
	Audio.stop_speech()


func _use(id: String) -> void:
	I18n.lang = id
	I18n._dict = I18n._dicts.get(id, {})


func test_every_line_is_recorded() -> void:
	var files := {}
	for l: Dictionary in I18n.langs:
		_use(l["id"])
		for e in VoiceList.all():
			var clip := Speech.find(e["voice"], e["line"], e["params"])
			if check(not clip.is_empty(), "%s %s: %s %s" % [l["id"], e["voice"], e["line"], e["params"]]):
				files[clip[0]] = maxf(files.get(clip[0], 0.0), float(clip[1]) + float(clip[2]))
	for f: String in files:
		var s := load("res://audio/voices/" + f) as AudioStreamOggVorbis
		if check(s != null, "file %s" % f):
			check(s.get_length() + 0.01 >= files[f], "%s holds its clips" % f)


# Lines written in the rules: each must be in tools/voice_list.gd
# (Radio.log_radio only writes, nobody says it).
func test_the_list_knows_every_line() -> void:
	var known := {}
	for e in VoiceList.all():
		known[e["line"]] = true
	var re := RegEx.create_from_string("(?<!log_radio\\({)line = \"([^\"]+)\"(?: if [^:]*? else \"([^\"]+)\")?")
	var fin := RegEx.create_from_string("_finish\\(gs, ev, \\w+, now, \"([^\"]+)\"")
	var n := 0
	for dir: String in ["res://sim/", "res://sim/sortie/", "res://ui/"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var src := FileAccess.get_file_as_string(dir + f)
			for m: RegExMatch in re.search_all(src) + fin.search_all(src):
				for g in m.strings.slice(1):
					if g != "":
						n += 1
						check(known.has(g), "%s: \"%s\" is not recorded" % [f, g])
	check(n > 25, "lines found: %d" % n)


func test_voices_go_with_the_faces() -> void:
	eq(Speech.voice_of({npc = "reyes"}, "high"), "reyes")
	for name: String in VoiceList.names():
		for kind: Dictionary in [{}, {civilian = true}, {veteran = true}]:
			for id in 12:
				var s := {name = name, id = id}
				s.merge(kind)
				var woman: bool = People.soldier_look(s).get("soft", false)
				check(woman or not People.WOMEN.has(name), "%s has a woman's face" % name)
				var v := Speech.voice_of({soldier = Radio.soldier_who(s)}, 160)
				check((v in Speech.WOMEN) == woman, "%s %d speaks as %s" % [name, id, v])


func test_a_line_plays_and_ends() -> void:
	for id: String in ["en", "it"]:
		_use(id)
		var st := {}
		Radio.push_radio(st, "hurt", {line = "{name} is down. I can't reach them out there.", params = {name = "Alpha"}, from = "reyes", cooldown = 0.0})
		check(Audio.speech_left() > 1.0, "Reyes speaks")
		check(float(st["radioMsg"]["dur"]) >= Audio.speech_left() * 1000.0, "the panel waits for her")
		Radio.push_radio(st, "reload", {speaker = {name = "Bravo", id = 2, voicePitch = 115}, cooldown = 0.0})
		eq(st["radioMsg"]["who"], {npc = "reyes"}, "a reload does not cut her")
		Audio.tick(12.0)
		eq(Audio.speech_left(), 0.0, "she is done")
		Radio.push_radio(st, "reload", {speaker = {name = "Bravo", id = 2, voicePitch = 115}, cooldown = 0.0})
		check(Audio.speech_left() > 0.2, "Bravo speaks")
		# A name from an old save.
		Radio.push_radio(st, "hurt", {line = "We lost {name}...", params = {name = "Zed"}, from = "reyes", cooldown = 0.0})
	eq(Audio.unvoiced, {}, "nobody is left without a voice")


# Every line of the moods' table is a line of the game, and what is
# sent as urgent is not said calmly.
func test_moods() -> void:
	var said := {}
	for e in VoiceList.all():
		said[e["line"]] = e["mood"]
	for m: String in VoiceList.MOOD:
		for l: String in VoiceList.MOOD[m]:
			eq(said.get(l, ""), m, l)
	var re := RegEx.create_from_string("line = \"([^\"]+)\"[^\\n]*urgent = true")
	var n := 0
	for dir: String in ["res://sim/", "res://sim/sortie/"]:
		for f in DirAccess.get_files_at(dir):
			for r in re.search_all(FileAccess.get_file_as_string(dir + f)) if f.ends_with(".gd") else []:
				n += 1
				check(said.get(r.get_string(1), "") in ["alarm", "shout", "hurt", "cold"], "%s is said %s" % [r.get_string(1), said.get(r.get_string(1), "")])
	check(n > 6, "urgent lines: %d" % n)


# In a cutscene the next line must not cut the one before.
func test_cutscene_lines_fit() -> void:
	var n := 0
	for l: Dictionary in I18n.langs:
		_use(l["id"])
		for e in VoiceList.all():
			if e["gap"] > 0.0:
				n += 1
				var clip := Speech.find(e["voice"], e["line"])
				check(not clip.is_empty() and float(clip[2]) < e["gap"], "%s: %s: %s in %.1f s" % [l["id"], e["line"], clip, e["gap"]])
	check(n > 40, "scripted lines: %d" % n)
