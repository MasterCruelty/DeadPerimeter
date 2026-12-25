extends TestCase
## Roles and their abilities (sim/roles.gd), orders to the squad
## (sim/orders.gd), in a siege and on a sortie.

const GameScript := preload("res://core/game.gd")


func _siege(wave: int = 3) -> Dictionary:
	Rng.seed(5)
	var game: Node = GameScript.new()
	game.save_path = DIR + "roles.cfg"
	game.new_game()
	var gs: Dictionary = game.state
	game.clear_save()
	game.free()
	gs["wave"] = wave
	gs["nextWaveMod"] = null
	Siege.start_wave(gs)
	gs["spawnQueue"] = []
	return gs


func _foe(gs: Dictionary, x: float, type: String = "walker", lane: int = 0) -> Dictionary:
	var z := Ent.mk_zombie(type, {wave = 1})
	z["x"] = x
	z["lane"] = lane
	z["spd"] = 0.0
	z["hp"] = 5000.0
	z["maxHp"] = 5000.0
	gs["zombies"].append(z)
	return z


func _with(gs: Dictionary, role: String) -> Dictionary:
	for s: Dictionary in gs["soldiers"]:
		if DRoles.is_a(s, role):
			return s
	return {}


func test_the_first_four_have_one_role_each() -> void:
	var gs := _siege()
	var seen := {}
	for s: Dictionary in gs["soldiers"]:
		seen[s.get("role", "")] = true
	for r: String in DRoles.ORDER:
		check(seen.has(r), "someone is a " + r)
	eq(DRoles.missing({soldiers = [{role = "medic", state = "idle"}], reserve = []}), "engineer")
	# Civilians stay without one until they volunteer.
	var g2 := {soldiers = [{state = "idle", civilian = true}, {state = "idle"}], reserve = []}
	DRoles.assign(g2)
	check(not g2["soldiers"][0].has("role"), "civilian")
	eq(g2["soldiers"][1]["role"], "medic")


func test_medic_heals_and_waits() -> void:
	var gs := _siege()
	var m := _with(gs, "medic")
	check(not Roles.use(gs, m), "nobody hurt: nothing spent")
	for s: Dictionary in gs["soldiers"]:
		s["x"] = m["x"]
		s["hp"] = 40.0
	gs["resources"]["medicine"] = 2
	check(Roles.use(gs, m), "used")
	eq(gs["resources"]["medicine"], 1)
	for s: Dictionary in gs["soldiers"]:
		eq(s["hp"], 70.0, s["name"])
	check(not Roles.use(gs, m), "not again at once")
	gs["simNow"] = float(gs["simNow"]) + 32001.0
	check(Roles.can(m, gs["simNow"]), "ready again")


func test_engineer_mends_the_wall() -> void:
	var gs := _siege()
	var e := _with(gs, "engineer")
	e["x"] = World.WX + 30.0
	gs["baseHp"] = 50.0
	gs["resources"]["materials"] = 5
	check(Roles.use(gs, e), "used")
	eq(gs["baseHp"], 50.0 + DRoles.FIX_WALL)
	eq(gs["resources"]["materials"], 5 - DRoles.FIX_COST)


func test_gunner_fires_faster_and_slows() -> void:
	var gs := _siege()
	var g := _with(gs, "gunner")
	var z := _foe(gs, float(g["x"]) + 120.0, "walker", int(g["lane"]))
	check(Roles.use(gs, g), "used")
	check(Roles.rate_mul(g, gs["simNow"]) < 1.0, "faster")
	eq(Roles.on_hit(g, z, gs["simNow"]), 1.0)
	check(Roles.slowed(z, gs["simNow"]), "slowed")
	eq(Roles.pace(z, gs["simNow"]), DRoles.SLOW)


func test_scout_marks_the_worst() -> void:
	var gs := _siege()
	var s := _with(gs, "scout")
	var foes := []
	for i in 6:
		foes.append(_foe(gs, 700.0 + i * 20.0))
	var tank := _foe(gs, 900.0, "tank")
	check(Roles.use(gs, s), "used")
	check(Roles.marked(tank, gs["simNow"]), "the tank")
	eq(foes.filter(func(z: Dictionary) -> bool: return Roles.marked(z, gs["simNow"])).size(), DRoles.MARK_COUNT - 1)
	eq(Roles.on_hit(null, tank, gs["simNow"]), DRoles.MARK_MUL)


func test_focus_fire_and_hold() -> void:
	var gs := _siege()
	var men := Siege.ground_soldiers(gs)
	for s: Dictionary in men:
		s["x"] = 300.0
		s["destX"] = 300.0
		s["state"] = "idle"
		s["lane"] = 0
		s["ammo"] = 30
	_foe(gs, 400.0)
	var far := _foe(gs, 460.0)
	SquadOrders.set_focus(gs, far)
	for i in 240:
		Siege.step(gs)
	check(float(far["hp"]) < 5000.0, "the far one is shot over the near one")
	far["state"] = "dead"
	Siege.step(gs)
	eq(gs["focusId"], null, "gone with the target")
	SquadOrders.hold(gs)
	check(SquadOrders.holding(gs), "holding")
	eq(SquadOrders.reach(men[0], 100.0), 60.0)
	Siege.move_squad(gs, "advance")
	check(not SquadOrders.holding(gs), "a new order ends it")
	SquadOrders.next_focus(gs)
	check(gs["focusId"] != null, "the key finds a target")


func test_to_the_wall() -> void:
	var gs := _siege()
	for s: Dictionary in Siege.ground_soldiers(gs):
		s["x"] = 700.0
		s["state"] = "idle"
	SquadOrders.to_wall(gs)
	for i in 700:
		Siege.step(gs)
	for s: Dictionary in Siege.ground_soldiers(gs):
		check(float(s["x"]) < World.WX + 130.0, "%s is back (%d)" % [s["name"], int(s["x"])])


func test_abilities_on_a_sortie() -> void:
	var gs := _siege()
	Rng.seed(9)
	var party := [_with(gs, "medic"), _with(gs, "engineer"), _with(gs, "scout")]
	var m := Mission.mk_mission(party, {id = "x", name = "X", risk = "LOW", zSpawn = 1, loot = ["ammo"], biome = "street"}, 3)
	eq(m["soldier"]["role"], "medic")
	var now := 10000.0
	m["soldier"]["hp"] = 50.0
	eq(Roles.sortie_pick(m, now)["id"], m["soldier"]["id"])
	check(Roles.use_on_sortie(m, m["soldier"], now), "medic")
	eq(m["soldier"]["hp"], 80.0)
	eq(Roles.uses_left(m["soldier"]), 1)
	var eng: Dictionary = m["followers"][0]
	m["hazards"] = [{id = 1, type = "mine", x = float(eng["x"]) + 100.0, depth = 10.0, dmg = 30.0, triggered = false, triggeredAt = 0.0, hp = 1, radius = 40.0}]
	check(Roles.use_on_sortie(m, eng, now), "engineer")
	check(m["hazards"][0]["triggered"], "disarmed")
	var sc: Dictionary = m["followers"][1]
	var z := Mission._mk_z("walker", float(sc["x"]) + 300.0)
	m["zombies"] = [z]
	m["inputAbility"] = true
	m["simNow"] = now + 1.0
	Mission.update_mission(m, now + 1.0, 16.0)
	check(Roles.marked(z, now + 2.0), "the key finds the scout")


func test_role_from_the_command_center() -> void:
	var gs := _siege()
	gs["phase"] = "management"
	check(Command.set_role(gs, 0, "medic"), "changed")
	eq(gs["soldiers"][0]["role"], "medic")
	check(not Command.set_role(gs, 0, "medic"), "already")
	check(not Command.set_role(gs, 0, "cook"), "no such role")
