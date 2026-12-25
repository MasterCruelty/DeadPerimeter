extends TestCase
## The dead with a trick of their own, the holes in the wall, the store
## room, the two ways of the lab, the heat of the street, the last run.


func _gs(wave: int = 8) -> Dictionary:
	Rng.seed(5, true)
	var gs := Ent.mk_gs()
	gs["wave"] = wave
	gs["day"] = wave
	Siege.start_wave(gs)
	gs["isHumanWave"] = false
	gs["spawnQueue"] = [{type = "walker", at = 1e12}]
	gs["zombies"] = []
	gs["waveEvent"] = null
	for s: Dictionary in gs["soldiers"]:
		s["ammo"] = 0
		s["lastShot"] = 1e15
	gs["resources"]["ammo"] = 0
	gs["resources"]["sniperAmmo"] = 0
	return gs


func _foe(gs: Dictionary, type: String, x: float, lane: int = 1) -> Dictionary:
	var z := Ent.mk_zombie(type, {wave = 1})
	z["x"] = x
	z["lane"] = lane
	gs["zombies"].append(z)
	return z


## One man far from it all: without any the siege is lost.
func _nobody(gs: Dictionary) -> void:
	var s := Ent.mk_soldier("Alpha", "pistol", 1500.0, 100, 0)
	s["x"] = 1500.0
	s["state"] = "idle"
	gs["soldiers"] = [s]


func _run(gs: Dictionary, ms: float) -> void:
	for i in int(ms / Siege.STEP):
		Siege.step(gs)
		gs["soundQ"].clear()


func test_climber_goes_over_and_up() -> void:
	var gs := _gs()
	_nobody(gs)
	gs["barricades"] = [Ent.mk_barricade(400.0)]
	var z := _foe(gs, "climber", 460.0)
	var wall := float(gs["baseHp"])
	_run(gs, 6000.0)
	eq(gs["barricades"][0]["hp"], gs["barricades"][0]["maxHp"], "the barricade is not touched")
	check(Threats.climbing(z), "it is on the wall")
	check(not Threats.in_sight(z, World.WX + 300.0) and Threats.in_sight(z, World.WX + 50.0), "only men near the wall can shoot it")
	_run(gs, 9000.0)
	check(float(gs["baseHp"]) < wall, "on top it tears the wall down")


func test_climber_is_shot_from_under_the_wall() -> void:
	var gs := _gs()
	gs["resources"]["ammo"] = 300
	gs["soldiers"] = [Ent.mk_soldier("Alpha", "rifle", 230.0, 100, 0)]
	var s: Dictionary = gs["soldiers"][0]
	s["x"] = 230.0
	s["state"] = "idle"
	s["ammo"] = 30
	var z := _foe(gs, "climber", World.WX + 14.0, 2)
	z["climb"] = {k = 0.5, t = 0.0}
	_run(gs, 5000.0)
	eq(z["state"], "dead", "from another lane too")


func test_digger_passes_under_and_opens_the_wall() -> void:
	var gs := _gs()
	_nobody(gs)
	gs["barricades"] = [Ent.mk_barricade(400.0)]
	var z := _foe(gs, "digger", 560.0)
	_run(gs, 2200.0)
	check(Threats.buried(z), "under the road")
	check(not Threats.in_sight(z, 230.0), "nobody can aim at it")
	_run(gs, 14000.0)
	eq(gs["barricades"][0]["hp"], gs["barricades"][0]["maxHp"], "the barricade is not touched")
	check(not Threats.breach(gs, 1).is_empty(), "it comes up through the wall")


func test_mine_finds_a_digger() -> void:
	var gs := _gs()
	_nobody(gs)
	gs["traps"] = [{id = 1, kind = "mine", x = 400.0, hp = 1.0}]
	var z := _foe(gs, "digger", 440.0)
	z["dig"] = {s = "under", t = 0.0}
	z["hp"] = 1e4
	_run(gs, 4000.0)
	check(not Threats.buried(z), "the blast brings it up")


func test_bomber_takes_its_own_with_it() -> void:
	var gs := _gs()
	_nobody(gs)
	var b := _foe(gs, "bomber", 700.0)
	var w := _foe(gs, "walker", 730.0, 2)
	var far := _foe(gs, "walker", 900.0)
	Siege.kill_target(gs, b, float(gs["simNow"]), {}, "rifle", 1)
	eq(w["state"], "dead", "a walker beside it")
	check(far["state"] != "dead", "not one further off")
	check(Threats.list(gs).is_empty(), "nor the wall")


func test_bomber_at_the_wall() -> void:
	var gs := _gs()
	_nobody(gs)
	_foe(gs, "bomber", World.WX + 90.0)
	var wall := float(gs["baseHp"])
	_run(gs, 4000.0)
	check(float(gs["baseHp"]) <= wall - DThreats.BLAST_WALL, "the wall takes it")
	check(not Threats.breach(gs, 1).is_empty(), "and has a hole")


func test_a_man_closes_the_breach() -> void:
	var gs := _gs()
	gs["resources"]["materials"] = 20
	Threats.open_breach(gs, 2, float(gs["simNow"]))
	check(not Threats.open_breach(gs, 2, 0.0), "one hole a lane")
	SquadOrders.to_wall(gs)
	var sent := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s.get("patch") == 2)
	eq(sent.size(), 1, "one man goes, not the squad")
	_run(gs, 12000.0)
	check(Threats.list(gs).is_empty(), "closed")
	eq(int(gs["resources"]["materials"]), 20 - int(DThreats.BREACH["cost"]), "for some materials")
	check(not sent[0].has("patch"), "and he is free again")


func test_the_dead_get_in() -> void:
	var gs := _gs()
	_nobody(gs)
	gs["resources"]["food"] = 50
	Threats.open_breach(gs, 1, float(gs["simNow"]))
	var z := _foe(gs, "walker", World.WX + 70.0)
	_run(gs, 3000.0)
	check(z.get("gone", false), "it went in")
	eq(int(gs["resources"]["food"]), 50 - int(DThreats.BREACH["loot"]["food"]), "food is gone with it")


func test_the_wall_gives_way_as_it_wears() -> void:
	var gs := _gs()
	gs["baseHp"] = 0.6 * float(gs["baseMaxHp"])
	_run(gs, 50.0)
	eq(Threats.list(gs).size(), 1, "at two thirds")
	_run(gs, 50.0)
	eq(Threats.list(gs).size(), 1, "once")


func test_waves_breathe() -> void:
	check(DThreats.pace(6) < DThreats.pace(5) and DThreats.pace(6) < DThreats.pace(9) and DThreats.pace(10) > DThreats.pace(9), "a rest after the boss, a climb to the next")
	Rng.seed(3, true)
	var count := func(n: int) -> int: return Ent.mk_wave(n).size()
	check(count.call(20) > count.call(21), "wave 21 is smaller than 20")
	for q: Dictionary in Ent.mk_wave(12):
		check(int(q["lane"]) in [0, 1, 2], "every one has its lane")


func test_stores() -> void:
	var gs := Ent.mk_gs()
	gs["resources"]["ammo"] = 440
	eq(DStores.add(gs, "ammo", 100), DStores.cap(gs, "ammo") - 440, "what fits goes in")
	gs["resources"]["food"] = 900
	eq(DStores.add(gs, "food", 10), 0, "over the cap nothing is added")
	eq(int(gs["resources"]["food"]), 900, "and nothing taken")
	var was := DStores.cap(gs, "ammo")
	gs["phase"] = "management"
	gs["resources"]["materials"] = 100
	check(Command.upgrade_fort(gs, "stores"), "a store room")
	check(DStores.cap(gs, "ammo") > was, "holds more")
	# Whatever has a price fits in some store.
	for u: Dictionary in DDifficulty.FORT_UPGRADES:
		for c: Dictionary in u["costs"]:
			for k: String in c:
				check(int(c[k]) <= DStores.at(3, k), "%s: %s" % [u["id"], k])
	for l in 3:
		var c: Dictionary = DDifficulty.fort_upgrade("stores")["costs"][l]
		for k: String in c:
			check(int(c[k]) <= DStores.at(l, k), "store room %d can be paid from the one before" % (l + 1))
	for id: String in DPrep.ITEMS:
		for k: String in DPrep.ITEMS[id]["cost"]:
			check(int(DPrep.ITEMS[id]["cost"][k]) <= DStores.at(2, k), "%s: %s" % [id, k])


func test_lab_takes_one_way() -> void:
	var gs := Ent.mk_gs()
	gs["researchLab"] = {built = true}
	gs["resources"]["materials"] = 160
	check(Command.start_research(gs, "masons"), "fortification")
	Command.cancel_research(gs)
	gs["research"]["completed"] = ["masons"]
	check(not Command.start_research(gs, "combatDrills"), "firepower is closed")
	check(Command.start_research(gs, "improvedMags"), "the common ones are not")
	Command.cancel_research(gs)
	gs["research"]["completed"] = ["masons", "combatDrills"]
	check(not Command.branch_closed(gs, DDifficulty.research("apRounds")) and not Command.branch_closed(gs, DDifficulty.research("trappers")), "a run from before keeps both")


func test_heat() -> void:
	var m := {objective = "explore", _ventured = true, valueMul = 1.0, W = 1900, zombies = [], effects = [], soundQ = [], activatedCount = 0, wave = 5, _spitDmgScaled = 5.0, _spitRateScaled = 1.0,
		soldier = {id = 1, name = "Alpha", x = 900.0, y = float(Depth.MGY), hp = 100.0, state = "walk", facing = 1}}
	var now := 0.0
	for i in int(DHeat.STAGE_MS * 2.2 / 100.0):
		now += 100.0
		Heat.tick(m, now, 100.0)
	eq(Heat.stage(m), 2, "two stages in their time")
	check(is_equal_approx(float(m["valueMul"]), 1.0 + 2 * DHeat.LOOT), "the loot is worth more")
	check((m["zombies"] as Array).size() >= 5, "they come")
	var h := float(m["heat"])
	Heat.shot(m)
	check(float(m["heat"]) > h, "a shot wakes the street")
	m["_vaccineCampaign"] = true
	eq(Heat.mul(m), 1.0, "not on the last run")


func test_last_run_prepared() -> void:
	var gs := Ent.mk_gs()
	gs["fort"] = {stores = 3}
	gs["resources"].merge({materials = 400, medicine = 300, ammo = 900, food = 400}, true)
	gs["wave"] = DPrep.FROM - 1
	check(not Prep.buy(gs, "plates"), "not yet")
	gs["wave"] = DPrep.FROM
	for id: String in DPrep.ITEMS:
		check(Prep.buy(gs, id), id)
		check(not Prep.buy(gs, id), id + " once")
	var bare := Ent.mk_gs()
	bare["resources"]["ammo"] = 900
	Rng.seed(9, true)
	var a: Dictionary = VaccineCampaign.mk_vaccine_campaign(bare, 3)
	Rng.seed(9, true)
	var b: Dictionary = VaccineCampaign.mk_vaccine_campaign(gs, 3)
	eq(float(b["party"][0]["maxHp"]), float(a["party"][0]["maxHp"]) + DPrep.PLATES_HP, "plates")
	eq(int(b["party"][0]["_sortieMags"]), int(a["party"][0]["_sortieMags"]) + DPrep.CRATE_MAGS, "magazines")
	check((b["current"]["zombies"] as Array).size() < (a["current"]["zombies"] as Array).size(), "fewer on the road")


func test_a_vest_stays_with_the_stores() -> void:
	var s := Ent.mk_soldier("Omar", "pistol", 0.0, 75.0, 0, true)
	eq(float(s["hp"]), float(s["maxHp"]), "never more hit points than he has")


func test_the_road_has_a_limit() -> void:
	Rng.seed(4)
	var gs := Ent.mk_gs()
	_nobody(gs)
	gs["wave"] = 25
	Siege.start_wave(gs)
	gs["waveTime"] = 1e9
	Siege.step(gs)
	eq((gs["zombies"] as Array).size(), DThreats.MOST, "the others wait")
	check((gs["spawnQueue"] as Array).size() > 0, "for their turn")
	for z: Dictionary in gs["zombies"]:
		z["state"] = "dead"
	Siege.step(gs)
	check((gs["zombies"] as Array).size() > DThreats.MOST, "and come when there is room")
