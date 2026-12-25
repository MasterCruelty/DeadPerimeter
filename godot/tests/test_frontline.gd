extends TestCase
## Boss moves (sim/bosses.gd), traps (sim/traps.gd), wounds
## (sim/wounds.gd), bonds and morale (sim/bonds.gd), medals
## (sim/medals.gd) and the lessons (ui/drill.gd).

const GameScript := preload("res://core/game.gd")


func before_each() -> void:
	Profile.load_from(DIR + "frontline_profile.cfg")
	Profile.data()["medals"] = {}
	Profile.data()["drill"] = {}


func _siege(wave: int = 5) -> Dictionary:
	Rng.seed(5)
	var game: Node = GameScript.new()
	game.save_path = DIR + "frontline.cfg"
	game.new_game()
	var gs: Dictionary = game.state
	game.clear_save()
	game.free()
	gs["wave"] = wave
	gs["nextWaveMod"] = null
	Siege.start_wave(gs)
	gs["spawnQueue"] = []
	return gs


func _boss(gs: Dictionary, bname: String, x: float, lane: int = 0) -> Dictionary:
	var z := Ent.mk_zombie("brute", {wave = 1})
	z["boss"] = true
	z["bossName"] = bname
	z["x"] = x
	z["lane"] = lane
	z["hp"] = 4000.0
	z["maxHp"] = 4000.0
	gs["zombies"].append(z)
	Bosses.setup(gs, z)
	return z


func _named(id: String) -> String:
	for k: String in DBosses.TRICKS:
		if DBosses.TRICKS[k]["id"] == id:
			return k
	return ""


func _run(gs: Dictionary, z: Dictionary, ms: float) -> void:
	for i in int(ms / 16.0):
		gs["simNow"] = float(gs["simNow"]) + 16.0
		Bosses.tick(gs, z, gs["simNow"], 16.0)


## Its next move starts now.
func _provoke(gs: Dictionary, z: Dictionary) -> void:
	z["trick"]["t"] = 0.0
	Bosses.tick(gs, z, gs["simNow"], 16.0)


func test_every_boss_has_a_move() -> void:
	for k: String in DWaveMods.BOSS_NAMES:
		check(DBosses.of({boss = true, bossName = k}).has("hint"), k)
	eq(DBosses.of({boss = true, bossName = "NOBODY"}), {})


func test_hook_drags_or_misses() -> void:
	var gs := _siege()
	for s: Dictionary in gs["soldiers"]:
		s["lane"] = 0
		s["x"] = 300.0
	var z := _boss(gs, _named("hook"), 520.0)
	var hp := float(gs["soldiers"][0]["hp"])
	_provoke(gs, z)
	eq(Bosses.state(z), "wind")
	eq(Bosses.danger(z)["lane"], 0)
	_run(gs, z, float(DBosses.of(z)["windup"]) + 3000.0)
	check((gs["soldiers"] as Array).any(func(s: Dictionary) -> bool: return float(s["hp"]) < hp and float(s["x"]) > 400.0), "someone was dragged")
	check(not (gs["soldiers"] as Array).any(func(s: Dictionary) -> bool: return s.get("hooked", false)), "and let go")
	# Out of its lane in time: it hits nobody and is stunned.
	var gs2 := _siege()
	for s: Dictionary in gs2["soldiers"]:
		s["lane"] = 0
		s["x"] = 300.0
	var z2 := _boss(gs2, _named("hook"), 520.0)
	_provoke(gs2, z2)
	for s: Dictionary in gs2["soldiers"]:
		s["lane"] = 2
	_run(gs2, z2, float(DBosses.of(z2)["windup"]) + 60.0)
	check(Bosses.stunned(z2), "stunned")
	eq(Bosses.on_hit(gs2, z2, 10.0, false, false), 10.0 * DBosses.STUN_MUL)


func test_charge_goes_through_wood() -> void:
	var gs := _siege()
	for s: Dictionary in gs["soldiers"]:
		s["x"] = 370.0
		s["lane"] = 1
	gs["barricades"] = [Ent.mk_barricade(470.0)]
	var z := _boss(gs, _named("charge"), 600.0)
	_provoke(gs, z)
	eq(z["lane"], 1, "turned to the soldiers' lane")
	for s: Dictionary in gs["soldiers"]:
		s["lane"] = 0
	_run(gs, z, 6000.0 if float(DBosses.of(z)["stun"]) > 6000.0 else float(DBosses.of(z)["windup"]) + 2200.0)
	check((gs["barricades"] as Array).is_empty() or float(gs["barricades"][0]["hp"]) < float(gs["barricades"][0]["maxHp"]), "the barricade paid")
	check(int(gs["tally"].get("stuns", 0)) == 1, "nobody there: stunned")


func test_ram_falls_on_a_barricade() -> void:
	var gs := _siege()
	gs["soldiers"] = []
	gs["barricades"] = [Ent.mk_barricade(300.0)]
	var wall := float(gs["baseHp"])
	var z := _boss(gs, _named("ram"), World.WX + 300.0)
	_provoke(gs, z)
	_run(gs, z, float(DBosses.of(z)["windup"]) + 1200.0)
	check(int(gs["tally"].get("stuns", 0)) == 1, "stopped by the wood")
	eq(gs["baseHp"], wall)
	var gs2 := _siege()
	gs2["soldiers"] = []
	gs2["barricades"] = []
	var z2 := _boss(gs2, _named("ram"), World.WX + 300.0)
	_provoke(gs2, z2)
	_run(gs2, z2, float(DBosses.of(z2)["windup"]) + 3000.0)
	check(float(gs2["baseHp"]) < wall, "the wall paid")


func test_shield_and_what_goes_through() -> void:
	var gs := _siege()
	var z := _boss(gs, _named("shield"), 500.0)
	check(float(z["shield"]) > 0.0, "it has one")
	check(Bosses.on_hit(gs, z, 100.0, false, false) < 50.0, "most stays on it")
	eq(Bosses.on_hit(gs, z, 100.0, true, false), 100.0, "a sniper round goes through")
	for i in 400:
		if not Bosses.stunned(z):
			Bosses.on_hit(gs, z, 100.0, false, false)
	check(Bosses.stunned(z) and float(z["shield"]) == 0.0, "broken")


func test_call_is_cut_short_by_focus_fire() -> void:
	var gs := _siege()
	var z := _boss(gs, _named("call"), 500.0)
	_provoke(gs, z)
	_run(gs, z, 2500.0)
	var n := (gs["zombies"] as Array).size()
	check(n > 1, "they come up")
	Bosses.on_hit(gs, z, float(z["maxHp"]), false, false)
	eq(Bosses.state(z), "wind", "any round will not do")
	Bosses.on_hit(gs, z, float(z["maxHp"]) * 0.5, false, true)
	check(Bosses.stunned(z), "aimed ones do")


func test_traps() -> void:
	var gs := _siege()
	gs["resources"]["materials"] = 200
	gs["resources"]["ammo"] = 200
	for i in 9:
		Traps.lay(gs, "mine", 500.0 + i)
	eq(Traps.count(gs, "mine"), DTraps.TRAPS["mine"]["max"])
	eq(gs["resources"]["materials"], 200 - 10 * int(DTraps.TRAPS["mine"]["max"]))
	gs["resources"]["materials"] = 0
	check(not Traps.can_lay(gs, "wire"), "not without materials")
	gs["traps"] = []
	Traps.add(gs, "mine", 500.0)
	var zs := []
	for i in 7:
		var z := Ent.mk_zombie("walker", {wave = 1})
		z["x"] = 500.0 + i * 6.0
		z["hp"] = 40.0
		gs["zombies"].append(z)
		zs.append(z)
	Traps.tick(gs, 1000.0, 16.0)
	eq(gs["traps"], [], "used up")
	check(zs.all(func(z: Dictionary) -> bool: return z["state"] == "dead"), "all gone")
	eq(gs["tally"]["traps"], 7)
	# Wire: slow, and in the end trampled.
	Traps.add(gs, "wire", 600.0)
	var w := Ent.mk_zombie("tank", {wave = 1})
	w["x"] = 600.0
	w["hp"] = 9000.0
	gs["zombies"] = [w]
	Traps.tick(gs, 1100.0, 16.0)
	check(Traps.slow(w) < 1.0, "slowed")
	for i in 3000:
		Traps.tick(gs, 1100.0 + i, 16.0)
	eq(gs["traps"], [], "flat")
	Traps.tick(gs, 9000.0, 16.0)
	# Spikes: once each, and it crawls.
	Traps.add(gs, "spikes", 600.0)
	var c := Ent.mk_zombie("walker", {wave = 1})
	c["x"] = 600.0
	c["hp"] = 100.0
	gs["zombies"] = [c]
	for i in 5:
		Traps.tick(gs, 9100.0 + i, 16.0)
	eq(c["hp"], 60.0)
	eq(Wounds.pace(c, 99999.0), Wounds.CRAWL)


func test_floodlight_gives_the_reach_back() -> void:
	var gs := _siege()
	gs["waveMod"] = "night"
	var k := Siege.mod_range(gs)
	check(k < 1.0, "night shortens it")
	Traps.add(gs, "light", 300.0)
	eq(Traps.reach(gs, 200.0 * k, 400.0), 200.0)
	eq(Traps.reach(gs, 200.0 * k, 900.0), 200.0 * k)


func test_bonds_grow_and_deaths_weigh() -> void:
	var gs := _siege()
	var a: Dictionary = gs["soldiers"][0]
	var b: Dictionary = gs["soldiers"][1]
	var news := []
	for i in Bonds.BROTHER:
		news += Bonds.together(gs, [a, b])
	eq(news.size(), 2, "mates, then brothers")
	eq(Bonds.tier(gs, a, b), 2)
	b["x"] = a["x"]
	eq(Bonds.dmg_mul(gs, a, gs["soldiers"]), Bonds.MUL[2])
	b["x"] = float(a["x"]) + Bonds.NEAR + 50.0
	eq(Bonds.dmg_mul(gs, a, [b]), 1.0, "too far")
	b["state"] = "dead"
	Ent.record_death(gs, b)
	check(Bonds.morale(a) <= Bonds.REST - 28.0, "the mate takes it worst")
	check(Bonds.morale(gs["soldiers"][2]) > Bonds.morale(a), "the others less")
	a["morale"] = 10.0
	check(Bonds.dmg_mul(gs, a, []) < 1.0 and Bonds.reload_mul(a) > 1.0, "shaken")
	eq(Bonds.word(a), "SHAKEN")


func test_kept_in_the_save() -> void:
	var gs := _siege()
	gs["phase"] = "management"
	Traps.add(gs, "light", 300.0)
	Bonds.together(gs, gs["soldiers"])
	gs["soldiers"][0]["morale"] = 77.0
	var raw: Dictionary = JSON.parse_string(JSON.stringify(GameScript.snapshot(gs)))
	var back: Dictionary = GameScript.restore(raw)
	eq(Traps.count(back, "light"), 1)
	eq(Bonds.book(back).size(), Bonds.book(gs).size())
	eq(back["soldiers"][0]["morale"], 77.0)


func test_medals_once() -> void:
	var gs := _siege(6)
	gs["tally"] = {traps = 6, stuns = 3, blade = 5, rounds = 10}
	gs["lastWaveReport"] = {wave = 6, kills = 20, wallDmg = 0, lost = 0, time = 50000.0, par = 60000.0, grade = "S"}
	Medals.wave(gs)
	for id: String in ["stone", "signs", "field", "blade", "rounds"]:
		check(Medals.have(id), id)
		check(Medals.news(gs).has(id), "told: " + id)
	check(not Medals.have("fast"), "from wave 8 on")
	var n := Medals.news(gs).size()
	Medals.wave(gs)
	eq(Medals.news(gs).size(), n, "not twice")
	eq(Profile.count("medals"), n)


func test_drill_steps() -> void:
	check(Drill.wanted("siege"), "first run")
	var gs := _siege(1)
	var d := Drill.over_siege(gs)
	(Engine.get_main_loop() as SceneTree).root.add_child(d)
	check(gs["drillHold"], "nobody attacks yet")
	d.tick(2000.0)
	eq(d.at, 0)
	Siege.move_squad(gs, "advance")
	d.tick(16.0)
	eq(d.at, 1, "moved")
	gs["selectedSoldierId"] = gs["soldiers"][0]["id"]
	d.tick(1500.0)
	eq(d.at, 2, "picked")
	SquadOrders.hold(gs)
	d.tick(1500.0)
	eq(d.at, 3)
	check(not gs["drillHold"], "now they come")
	# Nobody gets stuck on a step.
	for i in 6:
		d.tick(61000.0)
	check(d.at >= DDrill.SIEGE.size(), "over")
	check(not Drill.wanted("siege"), "not given twice")
	check(Drill.wanted("sortie"), "the others still are")
	Drill.again()
	check(Drill.wanted("siege"), "asked for again")
