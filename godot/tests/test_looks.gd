extends TestCase
## Weather, the fort's kit, the five districts, what role and level put
## on a soldier.


func before_each() -> void:
	Rng.seed_mulberry(5)
	Game.new_game()


func test_weather_is_the_run_s_own_and_costs_no_rolls() -> void:
	var gs := Game.state
	var seen := {}
	for wave in range(1, 60):
		var w := Weather.of_day(gs, wave)
		check(w in ["", "rain", "snow"], "known weather: '%s'" % w)
		eq(Weather.of_day(gs, wave), w, "same day, same sky")
		seen[w] = true
	eq(seen.size(), 3, "a long run sees all three")
	var a := Rng.rand()
	Rng.seed_mulberry(5)
	Game.new_game()
	for wave in 9:
		Weather.of_day(Game.state, wave)
	eq(Rng.rand(), a, "the main stream is not touched")


func test_fort_shows_what_was_bought() -> void:
	var gs := Game.state
	var bare := FortKit.fit_of(gs, false)
	gs["fort"] = {wall = 2, guns = 1}
	var built := FortKit.fit_of(gs, false)
	check(built != bare, "plates and guns show")
	gs["workbench"] = {built = true}
	check(FortKit.fit_of(gs, false) != built, "so does the workbench")
	check(FortKit.fit_of(gs, true) != FortKit.fit_of(gs, false), "and the snow")


func test_wall_gives_way_in_four_stages() -> void:
	var seen := {}
	for pct: float in [1.0, 0.6, 0.4, 0.1]:
		seen[Base.stage_of(pct)] = true
	eq(seen.size(), 4)


func test_every_place_has_its_district() -> void:
	var used := {}
	for l: Dictionary in DCity.LOCATIONS:
		var d := DistrictArt.of({dest = {locId = l["id"]}})
		check(DistrictArt.LOOKS.has(d), "%s stands in a district with a look" % l["id"])
		used[d] = true
	eq(used.size(), 5)
	eq(DistrictArt.of({dest = {}}), "")
	eq(DistrictArt.of({dest = {_vaccineSegment = "highway"}}), "")


func test_street_furniture_keeps_clear_of_the_van() -> void:
	DCity.ensure_city(Game.state)
	for d: Dictionary in DCity.city_dests(Game.state):
		var m := Mission.mk_mission((Game.state["soldiers"] as Array).slice(0, 2), d, 5, 2, [])
		for q: Dictionary in Places.plan_of(m)["dress"]:
			check(float(q["x"]) >= 150.0, "%s at %d" % [q["t"], q["x"]])
			for b: Dictionary in Places.plan_of(m)["buildings"]:
				check(float(q["x"]) < float(b["x0"]) or float(q["x"]) > float(b["x1"]), "%s not inside a building" % q["t"])


func test_kit_follows_role_and_level_and_goes_on_sorties() -> void:
	var s: Dictionary = Game.state["soldiers"][0]
	var keys := {}
	for r: String in DRoles.ROLES:
		for lv: int in [1, 3, 5]:
			s["role"] = r
			s["level"] = lv
			var look := People.soldier_look(s)
			keys[look["key"]] = true
			eq(look["band"], r)
			eq(look["seed"], People.look_seed(s), "the same person under it")
			var m := Mission.mk_mission([s], {name = "x", risk = "low", loot = {}, biome = "downtown"}, 3, 2, [])
			eq(People.soldier_look(m["soldier"])["key"], look["key"], "%s level %d looks the same on a sortie" % [r, lv])
	eq(keys.size(), 12)


func test_neither_civilians_nor_raiders_wear_it() -> void:
	check(not People.soldier_look({name = "Ada", id = 1, civilian = true, role = "medic"}).has("band"), "civilian")
	check(not People.soldier_look({name = "x", id = 1, bandit = true, role = "medic"}).has("band"), "raider")
