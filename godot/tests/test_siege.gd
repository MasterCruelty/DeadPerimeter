extends TestCase
## The siege simulation (sim/*) against the React numbers in
## fixtures/siege_ref.json, determinism of
## a seeded wave, and the save round trip with the React save shape.

const GameScript := preload("res://core/game.gd")
static var PATH: String = DIR + "save.json"

var ref: Dictionary


func before_each() -> void:
	ref = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/siege_ref.json"))
	Radio.fixed_now = 0.0


func after_each() -> void:
	Radio.fixed_now = -1.0


static func _count(q: Array) -> Dictionary:
	var c := {}
	for x: Dictionary in q:
		var k: String = "boss" if x.get("boss", false) else x["type"]
		c[k] = int(c.get(k, 0)) + 1
	return c


static func _ints(d: Dictionary) -> Dictionary:
	var o := {}
	for k: String in d:
		o[k] = int(d[k])
	return o


func test_spawn_counts_match_react() -> void:
	Rng.seed(1)
	var waves: Dictionary = ref["waves"]
	for key: String in waves:
		var parts := key.split("|")
		var mod: Variant = null if parts[1] == "null" else parts[1]
		eq(_count(Ent.mk_wave(int(parts[0]), mod)), _ints(waves[key]), "wave " + key)
	var human: Dictionary = ref["human"]
	for n: String in human:
		eq(_count(Ent.mk_human_wave(int(n))), _ints(human[n]), "human wave " + n)


func test_wave_queue_is_sorted_and_paced() -> void:
	Rng.seed(7)
	var q := Ent.mk_wave(10, null)
	var last := -1.0
	for e: Dictionary in q:
		check(float(e["at"]) >= last, "sorted")
		last = e["at"]
	check(last > 30000.0, "surges spread the wave out")


func test_numbers_match_react() -> void:
	for p: Array in ref["ammo"]:
		eq(DDifficulty.wave_clear_ammo_for(int(p[0])), int(p[1]), "wave clear ammo %d" % int(p[0]))
	var s := {name = "A", state = "idle", hp = 50.0, maxHp = 100.0, xp = 0, level = 1,
		upgrades = {heavyBarrel = true, quickReload = true, vest = true}, skills = {aim = 2, reload = 1}}
	for p: Array in ref["perk"]:
		var k: String = p[0]
		check(absf(DDifficulty.get_soldier_perk_effect(s, k, 1.0 if k.ends_with("Mul") else 0.0) - float(p[1])) < 1e-9, "perk " + k)
	var x := {state = "idle", hp = 50.0, maxHp = 100.0, xp = 0}
	var got := [DProgression.add_xp(x, 70), x["level"], x["hp"], x["maxHp"], x["skillPts"]]
	got.append_array([DProgression.add_xp(x, 500), x["level"], x["hp"], x["maxHp"], x["xp"]])
	var want: Array = ref["xp"]
	for i in want.size():
		eq(float(got[i]), float(want[i]), "xp step %d" % i)
	var rep := Report.wave_report(ref["reportIn"])
	for k: String in ["pts", "grade", "score", "wallDmg", "lost", "kills"]:
		eq(str(rep[k]), str(ref["report"][k]).trim_suffix(".0"), "report " + k)


func test_rations_and_starvation() -> void:
	var gs := Ent.mk_gs()
	gs["wave"] = 3
	gs["resources"]["food"] = 12   # 4 soldiers + 1 reserve need 25
	gs["reserve"] = [{name = "R", weapon = "pistol", hp = 50}]
	gs["soldiers"][0]["hp"] = 40.0
	Siege._rations(gs)
	eq(int(gs["resources"]["food"]), 2, "two fed, 2 left")
	eq(gs["lastFoodReport"]["hungry"], 3)
	eq(float(gs["soldiers"][0]["hp"]), 25.0, "weakest starves first")
	eq(float(gs["reserve"][0]["hp"]), 100.0 if false else 50.0, "reserve fed after 3 actives")


func _run_wave(seed: int, wave: int) -> Dictionary:
	Rng.seed(seed, true)
	var gs := Ent.mk_gs()
	gs["phase"] = "management"
	gs["wave"] = wave
	gs["day"] = wave
	for s: Dictionary in gs["soldiers"]:
		s["ammo"] = int(DWeapons.WPN[s["weapon"]]["ammo"])
	Siege.start_wave(gs)
	var steps := 0
	while Siege.step(gs) and steps < 60 * 400:
		steps += 1
		gs["soundQ"].clear()
	return {gs = gs, steps = steps}


func test_seeded_wave_is_deterministic() -> void:
	var a := _run_wave(42, 3)
	var b := _run_wave(42, 3)
	var ga: Dictionary = a["gs"]
	var gb: Dictionary = b["gs"]
	eq(a["steps"], b["steps"], "same length")
	eq(ga["phase"], gb["phase"])
	eq(ga["kills"], gb["kills"])
	eq(ga["score"], gb["score"])
	eq(ga["baseHp"], gb["baseHp"])
	eq(ga["resources"], gb["resources"])
	eq(JSON.stringify(GameScript.snapshot(ga).soldiers), JSON.stringify(GameScript.snapshot(gb).soldiers))
	eq(ga["phase"], "management", "wave 3 is held: back to command")
	eq(int(ga["wave"]), 4)
	check(int(ga["kills"]) >= 9, "every zombie died")
	check(ga["lastWaveReport"] is Dictionary, "wave report")


func test_human_wave_and_raid() -> void:
	var r := _run_wave(5, 4)
	var gs: Dictionary = r["gs"]
	check(gs["phase"] == "management" or gs["phase"] == "gameover", "wave 4 ended")
	check(int(gs["kills"]) > 0, "survivors fought")
	Rng.seed(3)
	var g2 := Ent.mk_gs()
	g2["compact"]["status"] = "hostile"
	g2["compact"]["nextRaidDay"] = 1
	Siege.start_wave(g2)
	check(g2["compactRaid"] and g2["isHumanWave"], "a hostile Compact raids")
	eq(int(g2["compact"]["nextRaidDay"]), 6)


## One gunman at `x` in lane 0 against one rifleman at 230.
func _duel(x: float, mod: Variant = null) -> Dictionary:
	Rng.seed(9)
	var gs := Ent.mk_gs()
	gs["wave"] = 4
	Siege.start_wave(gs)
	gs["waveMod"] = mod
	gs["waveEvent"] = null
	gs["spawnQueue"] = []
	gs["soldiers"] = [gs["soldiers"][0]]
	var s: Dictionary = gs["soldiers"][0]
	s.merge({x = 230.0, destX = 230.0, lane = 0, state = "idle", ammo = 0}, true)
	gs["resources"]["ammo"] = 0
	var h := Ent.mk_human("gunman")
	h.merge({x = x, lane = 0, spd = 0.0}, true)
	gs["humans"] = [h]
	gs["zombiesSpawned"] = 1
	return gs


func _steps(gs: Dictionary, n: int) -> void:
	for i in n:
		Siege.step(gs)
		gs["soundQ"].clear()


func test_gunmen_cover_fog_and_smoke() -> void:
	var gs := _duel(530.0)
	_steps(gs, 400)
	var open := 100.0 - float(gs["soldiers"][0]["hp"])
	check(open >= 30.0, "in the open a gunman hits (%d)" % int(open))
	gs = _duel(530.0)
	gs["barricades"] = [Ent.mk_barricade(300.0)]
	_steps(gs, 400)
	var covered := 100.0 - float(gs["soldiers"][0]["hp"])
	check(covered > 0.0 and covered < open * 0.5, "a barricade takes most of it (%d of %d)" % [int(covered), int(open)])
	check(float(gs["barricades"][0]["hp"]) < 140.0, "and wears")
	gs = _duel(530.0, "fog")
	_steps(gs, 400)
	eq(float(gs["soldiers"][0]["hp"]), 100.0, "fog blinds the gunmen too")
	gs = _duel(530.0)
	eq(int(gs["resources"]["smoke"]), 1, "a canister to start with")
	check(Siege.throw_smoke(gs), "smoke out")
	check(not Siege.throw_smoke(gs), "one at a time")
	_steps(gs, 400)
	eq(float(gs["soldiers"][0]["hp"]), 100.0, "nobody is hit in the smoke")
	_steps(gs, 500)
	check(float(gs["soldiers"][0]["hp"]) < 100.0, "until it clears")


func test_gunmen_and_the_wall() -> void:
	var gs := _duel(260.0)
	gs["soldiers"][0]["lane"] = 2
	gs["humans"][0]["x"] = 340.0
	var delta := Ent.mk_soldier("Delta", "sniper", 0, 100, 0, false, true)
	delta.merge({x = float(World.WX - 40), state = "idle", ammo = 0}, true)
	gs["resources"]["sniperAmmo"] = 0
	delta["state"] = "reload"
	delta["reloadStart"] = 1e12
	gs["soldiers"].append(delta)
	_steps(gs, 600)
	eq(float(delta["hp"]), 100.0, "the roof is out of their line")
	check(float(gs["baseHp"]) < 300.0, "an empty lane: they fire at the wall")
	check(float(gs["humans"][0]["x"]) > World.WX, "and do not walk through it")


func test_sniper_picks_and_saves() -> void:
	var gs := _duel(600.0)
	var delta := Ent.mk_soldier("Delta", "sniper", 0, 100, 0, false, true)
	delta.merge({x = float(World.WX - 40), state = "idle", ammo = 5}, true)
	gs["soldiers"].append(delta)
	gs["resources"]["sniperAmmo"] = 50
	var k := Ent.mk_human("knifeman")
	k.merge({x = 700.0, lane = 1, spd = 0.0}, true)
	gs["humans"].append(k)
	_steps(gs, 2)
	eq(int(gs["bullets"][0]["targetLane"]), 0, "the gunman first, though nearer")
	gs["bullets"] = []
	gs["humans"] = [k]
	gs["resources"]["sniperAmmo"] = 0
	delta["ammo"] = 4
	_steps(gs, 200)
	eq(int(delta["ammo"]), 4, "the last rounds are not for knifemen")


func test_fort_upgrades() -> void:
	var gs := Ent.mk_gs()
	gs["phase"] = "management"
	check(not Command.upgrade_fort(gs, "wall"), "not without materials")
	gs["resources"].merge({materials = 999, ammo = 999, medicine = 999, food = 999, turretAmmo = 999}, true)
	for i in 3:
		check(Command.upgrade_fort(gs, "wall"), "wall level %d" % (i + 1))
	check(not Command.upgrade_fort(gs, "wall"), "three levels")
	eq(float(gs["baseMaxHp"]), 600.0)
	eq(int(gs["resources"]["materials"]), 999 - 80 - 160 - 280)
	gs["resources"]["materials"] = 999
	for id: String in ["turret", "guns", "infirmary"]:
		check(Command.upgrade_fort(gs, id), id)
	gs["soldiers"][0]["hp"] = 50.0
	Siege._night_care(gs)
	eq(float(gs["soldiers"][0]["hp"]), 58.0, "a night in the ward")
	gs["reserve"] = [{name = "R", weapon = "pistol", civilian = true, hp = 66.0}]
	Siege._night_care(gs)
	eq(float(gs["reserve"][0]["hp"]), float(DExpeditions.KIND_HP["civilian"]), "no more than full health")
	var back: Dictionary = GameScript.restore(GameScript.snapshot(gs))
	eq(DDifficulty.fort_level(back, "wall"), 3, "saved")
	eq(float(back["baseMaxHp"]), 600.0)


func test_difficulty_levels() -> void:
	var was := Settings.difficulty
	var hp := {}
	var conv := {}
	var foes := {}
	for id: String in ["easy", "normal", "hard"]:
		Rng.seed(4)
		var gs := Ent.mk_gs()
		gs["difficulty"] = id
		gs["wave"] = 2
		Siege.start_wave(gs)
		foes[id] = int(gs["waveTotal"])
		_steps(gs, 60)
		hp[id] = float(gs["zombies"][0]["maxHp"])
		Siege.end_of_day(gs)
		conv[id] = int(gs["lastConvoy"]["breakdown"]["food"])
		eq(GameScript.restore(GameScript.snapshot(gs))["difficulty"], id, "a run keeps its level")
	check(hp["easy"] < hp["normal"] and hp["normal"] < hp["hard"], "enemy health %s" % [hp])
	check(foes["easy"] < foes["normal"] and foes["normal"] < foes["hard"], "how many %s" % [foes])
	check(conv["easy"] > conv["normal"] and conv["normal"] > conv["hard"], "convoys %s" % [conv])
	var old := GameScript.snapshot(Ent.mk_gs())
	old.erase("difficulty")
	eq(GameScript.restore(old)["difficulty"], "normal", "older saves")
	Settings.difficulty = was


func test_boss_wave_spawns_named_brute() -> void:
	Rng.seed(11)
	var gs := Ent.mk_gs()
	gs["wave"] = 5
	Siege.start_wave(gs)
	var boss := false
	for i in 60 * 120:
		Siege.step(gs)
		if gs.get("boss") is Dictionary:
			boss = true
			eq(gs["boss"]["bossName"], "THE BUTCHER")
			eq(float(gs["boss"]["maxHp"]), roundf(550.0 * DThreats.hp(5)))
			eq(int(gs["boss"]["lane"]), 1)
			break
	check(boss, "the mini-boss walks in")


func test_click_moves_squad_and_selection() -> void:
	Rng.seed(2)
	var gs := Ent.mk_gs()
	Siege.start_wave(gs)
	Siege.click_world(gs, 600.0, World.GY - 40.0)
	eq(gs["squadLane"], 1, "middle lane")
	for s: Dictionary in gs["soldiers"]:
		if not s["onRoof"]:
			eq(s["lane"], 1)
			eq(s["state"], "walk")
	Siege.select_index(gs, 0)
	eq(gs["selectedSoldierId"], gs["soldiers"][0]["id"])
	Siege.set_zoom(gs, 2.0, 450.0)
	eq(Siege.zoom_of(gs), 2.0)
	var w := Siege.screen_to_world(gs, Vector2(450, World.ZOOM_FY))
	var back := Siege.view_xform(gs) * w
	check(back.distance_to(Vector2(450, World.ZOOM_FY)) < 0.01, "screen <-> world")


func test_save_round_trip_react_shape() -> void:
	var game: Node = GameScript.new()
	game.save_path = PATH
	game.clear_save()
	game.new_game()
	game.state["wave"] = 6
	game.state["soldiers"][0]["xp"] = 33
	game.state["barricades"].append(Ent.mk_barricade(500.0))
	check(game.save_game(), "saved")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var keys: Array = (ref["reactSave"] as Dictionary).keys()
	for k: String in keys:
		if k != "nextWaveMod":
			check(raw.has(k), "save has " + k)
	for k: String in raw:
		# Extra here: a transmission not yet seen survives a reload, and the
		# fort upgrades and the difficulty are not of the React game.
		if not k in ["pendingTransmission", "fort", "difficulty"] + Array(GameScript.EVENT_KEYS) + ["run", "traps", "bonds", "bondNews"]:
			check(keys.has(k), "React save knows " + k)
	var sk: Array = (ref["reactSave"]["soldiers"][0] as Dictionary).keys()
	for k: String in (raw["soldiers"][0] as Dictionary):
		if not k in ["role", "morale"]:
			check(sk.has(k), "soldier field " + k)
	var other: Node = GameScript.new()
	other.save_path = PATH
	check(other.load_game(), "loaded")
	eq(other.state["wave"], 6)
	eq(other.state["soldiers"][0]["xp"], 33)
	eq(other.state["barricades"].size(), 1)
	eq(other.state["phase"], "management")
	other.free()
	game.clear_save()
	game.free()


func test_react_save_import() -> void:
	var marker := DIR + "import.cfg"
	var rec := DIR + "records.json"
	for p: String in [PATH, marker, rec]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var store := {"dead-perimeter-save-v3": JSON.stringify(ref["reactSave"]), "dp-records": '{"loc:pharm":{"score":900,"grade":"A"}}'}
	ReactImport.fake_storage = store
	check(ReactImport.import_save(PATH, rec, marker), "imported")
	check(not ReactImport.import_save(PATH, rec, marker), "only once")
	ReactImport.fake_storage = null
	var game: Node = GameScript.new()
	game.save_path = PATH
	check(game.load_game(), "React save loads")
	var gs: Dictionary = game.state
	eq(gs["wave"], 7)
	eq(gs["kills"], 123)
	eq(gs["resources"]["ammo"], 95)
	eq(gs["soldiers"][1]["skills"], {aim = 1})
	eq(gs["soldiers"][0]["melee"], {type = "axe", dur = 12})
	eq(gs["soldiers"][2]["state"], "dead")
	eq(gs["nextWaveMod"], "fog")
	eq(gs["reserve"][0]["lookId"], 7004)
	eq(gs["research"]["completed"], ["improvedMags"])
	eq(gs["turrets"][0]["x"], 180)
	check(FileAccess.file_exists(rec), "records imported")
	# A wave runs on the imported run.
	Siege.start_wave(gs)
	for i in 600:
		Siege.step(gs)
	check(gs["phase"] == "siege", "fighting")
	check(Rng.uid() > 1000, "new ids past the saved ones")
	game.clear_save()
	game.free()
	for p: String in [marker, rec]:
		DirAccess.remove_absolute(p)


func test_siege_symbols_have_glyphs() -> void:
	# Symbols the siege draws as text (emoji go through the icons).
	var f := Style.bold()
	for c: String in ["⚔", "☠", "⚠", "✦", "✔", "✖", "▸", "◉", "●", "○", "★", "◀", "▶", "×", "→", "←", "−", "☣", "Ω", "▲", "·", "—", "…"]:
		check(f.has_char(c.unicode_at(0)), "glyph " + c)
	for e: String in ["🔫", "🎯", "🟠", "🔧", "💊", "📦", "🧍", "📻", "🔪", "🔍", "⭐", "⏸", "🪵", "🛠", "🌫", "🌑", "🏃", "🛡"]:
		var parts := Icons.split(e + " x")
		check(parts[0] != "" and Icons.has(parts[0]), "icon for " + e)
