extends TestCase
## The choices between two waves (data/d_events.gd, sim/day_events.gd).

const GameScript := preload("res://core/game.gd")


func _fort(wave: int = 8) -> Dictionary:
	Rng.seed(3)
	var game: Node = GameScript.new()
	game.save_path = DIR + "events.cfg"
	game.new_game()
	var gs: Dictionary = game.state
	game.free()
	gs["wave"] = wave
	gs["day"] = wave
	for k: String in gs["resources"]:
		gs["resources"][k] = 60
	return gs


func test_every_choice_has_an_end() -> void:
	for id: String in DEvents.EVENTS:
		var e: Dictionary = DEvents.EVENTS[id]
		check((e["choices"] as Array).size() >= 2, id + ": a choice")
		check((e["choices"] as Array).any(func(c: Dictionary) -> bool: return not c.has("cost") and not c.get("room", false)), id + ": one is always open")
		for i in (e["choices"] as Array).size():
			for outs: Array in [e["choices"][i]["out"], (e["choices"][i].get("later", {out = []}) as Dictionary)["out"]]:
				if outs.is_empty():
					continue
				check(is_equal_approx(outs.reduce(func(a: float, o: Dictionary) -> float: return a + float(o["p"]), 0.0), 1.0), "%s %d: chances" % [id, i])
			for seed in 6:
				var gs := _fort()
				gs["turrets"].append(Ent.mk_turret(0, 300.0))
				DayEvents.set_event(gs, id, seed * 977)
				check(DayEvents.choose(gs, i), "%s %d" % [id, i])
				check(not DayEvents.choose(gs, i), "once only")
				check(not DayEvents.say(gs["dayEvent"]["done"]).contains("{"), "%s %d: names filled in" % [id, i])
				for k: String in gs["resources"]:
					check(int(gs["resources"][k]) >= 0, k)
				for s: Dictionary in gs["soldiers"]:
					check(float(s["hp"]) > 0.0 and float(s["hp"]) <= float(s["maxHp"]), "alive and well")
				for d in 3:
					gs["day"] = int(gs["day"]) + 1
					DayEvents.morning(gs)
				check((gs["eventLater"] as Array).is_empty(), "%s %d: nothing left hanging" % [id, i])


func test_costs_and_beds() -> void:
	var gs := _fort()
	DayEvents.set_event(gs, "refugees", 1)
	gs["resources"]["food"] = 4
	eq(DayEvents.shut(gs, 0), "cost")
	check(not DayEvents.choose(gs, 0), "not without the food")
	gs["resources"]["food"] = 40
	var n: int = (gs["soldiers"] as Array).size()
	check(DayEvents.choose(gs, 0), "open")
	eq(gs["resources"]["food"], 30)
	eq((gs["soldiers"] as Array).size(), n + 1)
	while (gs["soldiers"] as Array).size() < int(DDifficulty.BALANCE["maxActiveSoldiers"]):
		gs["soldiers"].append(Ent.mk_soldier("X", "ak", 200))
	while (gs["reserve"] as Array).size() < int(DDifficulty.BALANCE["maxReserveSoldiers"]):
		gs["reserve"].append({name = "Y", weapon = "ak"})
	DayEvents.set_event(gs, "refugees", 1)
	eq(DayEvents.shut(gs, 0), "room")


func test_they_come_and_do_not_repeat() -> void:
	var gs := _fort(2)
	DayEvents.morning(gs)
	eq(gs["dayEvent"], null, "not on the first days")
	var last := []
	var n := 0
	for w in range(3, 31):
		gs["wave"] = w
		gs["day"] = w
		gs["score"] = w * 137
		DayEvents.morning(gs)
		if gs["dayEvent"] == null:
			continue
		n += 1
		check(not last.has(gs["dayEvent"]["id"]), "not one of the last few")
		last.append(gs["dayEvent"]["id"])
		last = last.slice(-DEvents.REMEMBER)
	check(n >= 10 and n <= 25, "%d in 28 days" % n)


func test_events_are_saved() -> void:
	var gs := _fort()
	DayEvents.set_event(gs, "bite", 5)
	DayEvents.choose(gs, 1)
	var back := GameScript.restore(JSON.parse_string(JSON.stringify(GameScript.snapshot(gs))))
	eq(back["dayEvent"]["id"], "bite")
	check(back["dayEvent"].has("done"), "chosen")
	eq((back["eventLater"] as Array).size(), 1)
	back["day"] = int(back["day"]) + 1
	DayEvents.morning(back)
	eq((back["dayNews"] as Array).size(), 1)
	check(GameScript.restore({})["dayEvent"] == null, "an old save has none")
