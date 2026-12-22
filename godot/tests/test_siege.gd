extends TestCase
## The siege simulation (sim/*) against the React numbers in
## fixtures/siege_ref.json (tools/compare/siege-ref.mjs), determinism of
## a seeded wave, and the save round trip with the React save shape.

const GameScript := preload("res://core/game.gd")
const PATH := "user://tests/save.json"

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
			eq(float(gs["boss"]["maxHp"]), 550.0)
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
		# Extra here: a transmission not yet seen survives a reload.
		if k != "pendingTransmission":
			check(keys.has(k), "React save knows " + k)
	var sk: Array = (ref["reactSave"]["soldiers"][0] as Dictionary).keys()
	for k: String in (raw["soldiers"][0] as Dictionary):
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
	var marker := "user://tests/import.cfg"
	var rec := "user://tests/records.json"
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
