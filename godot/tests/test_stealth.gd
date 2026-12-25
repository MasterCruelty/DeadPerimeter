extends TestCase
## Sneaking, leaving at night and what runs against the clock.


func _m(extra: Dictionary = {}) -> Dictionary:
	Rng.seed(11)
	var gs := Ent.mk_gs()
	gs["wave"] = 7
	gs["day"] = 7
	var dest: Dictionary = DCity.city_dests(gs)[0].duplicate(true)
	dest["cond"] = null
	dest["side"] = null
	dest.merge(extra, true)
	for s: Dictionary in gs["soldiers"]:
		s["ammo"] = 20
		s["_sortieMags"] = 2
	var m := Mission.mk_mission([gs["soldiers"][0], gs["soldiers"][1]], dest, 7, 2, [])
	m["alarm"] = null
	return m


func _run(m: Dictionary, ms: float, held: Array = []) -> void:
	var t := float(m.get("simNow", 10000.0)) if m.get("simNow") != null else 10000.0
	var end := t + ms
	while t < end and m["state"] == "active":
		for k: String in held:
			m[k] = true
		t += 16.0
		Mission.update_mission(m, t, 16.0)
	m["simNow"] = t


func _one(m: Dictionary, x: float) -> Dictionary:
	var z := MissionExtras.mz("walker", x, false, {depth = Depth.dep(m["soldier"])})
	m["zombies"] = [z]
	m["humans"] = []
	m["hazards"] = []
	m["encounter"] = null
	return z


## A sim time (after the start) when `z` looks that way for two seconds.
func _when(z: Dictionary, way: int) -> float:
	var t := 10000.0
	while Stealth.looks(z, t) != way or Stealth.looks(z, t + 2000.0) != way:
		t += 100.0
	return t


func test_sleepers_wake_unless_sneaking() -> void:
	var m := _m()
	var z := _one(m, float(m["soldier"]["x"]) + 400.0)
	_run(m, 100.0)
	check(z["activated"], "walking in wakes it")
	m = _m()
	z = _one(m, float(m["soldier"]["x"]) + 400.0)
	m["sneak"] = true
	_run(m, 3000.0)
	check(not z["activated"], "on tiptoe it sleeps on")


func test_what_a_sleeper_sees() -> void:
	var m := _m()
	var s: Dictionary = m["soldier"]
	var z := _one(m, float(s["x"]) + 100.0)
	check(Stealth.seen(m, z, _when(z, -1)), "in front of it")
	check(not Stealth.seen(m, z, _when(z, 1)), "behind its back")
	z["depth"] = Depth.dep(s) + 45.0
	check(not Stealth.seen(m, z, _when(z, -1)), "across the road")


func test_blade_from_behind() -> void:
	var m := _m()
	var s: Dictionary = m["soldier"]
	var z := _one(m, float(s["x"]) + 44.0)
	z["hp"] = 90.0
	m["sneak"] = true
	m["simNow"] = _when(z, 1)
	m["inputMelee"] = true
	s["facing"] = 1
	_run(m, 32.0)
	eq(z["state"], "dead")
	eq(m["quiet"], 1)
	check(Stealth.on(m), "nobody heard")


func test_a_shot_gives_them_away() -> void:
	var m := _m()
	var z := _one(m, float(m["soldier"]["x"]) + 420.0)
	m["sneak"] = true
	_run(m, 100.0)
	check(not z["activated"], "asleep")
	_run(m, 60.0, ["inputShoot"])
	m["inputShoot"] = false
	check(not Stealth.on(m), "heard")
	check(z["activated"], "awake")
	check(not Stealth.toggle(m, float(m["simNow"])), "too soon")
	check(Stealth.toggle(m, float(m["simNow"]) + Stealth.LOUD_MS), "later")


func test_followers_hold_their_fire() -> void:
	var m := _m()
	var f: Dictionary = m["followers"][0]
	var z := _one(m, float(f["x"]) + 300.0)
	z["activated"] = true
	z["spd"] = 0.0
	z["depth"] = Depth.dep(f)
	m["sneak"] = true
	var n := int(f["ammo"])
	_run(m, 1200.0)
	eq(f["ammo"], n)
	m["sneak"] = false
	_run(m, 1200.0)
	check(int(f["ammo"]) < n, "free to fire again")


func test_leaving_at_night() -> void:
	var day := _m()
	var dark := _m({night = true})
	check(not day["dark"] and dark["dark"], "dark")
	check((dark["zombies"] as Array).size() > (day["zombies"] as Array).size(), "more dead")
	check(float(dark["activationMul"]) < 1.0, "they wake later")
	check(not ExpeditionScreen.can_wait({cond = "night"}) and ExpeditionScreen.can_wait({cond = "horde"}), "no choice where it is dark already")


func test_crate_against_the_clock() -> void:
	var m := _m({side = "drop"})
	var sd: Dictionary = m["side"]
	check(CityMission.seg_at(m, float(sd["x"])) == null or not CityMission.seg_at(m, float(sd["x"]))["locked"], "within reach")
	m["zombies"] = []
	_run(m, 50.0)
	var had := int(m["collected"]["ammo"])
	m["soldier"]["x"] = sd["x"]
	m["soldier"]["depth"] = sd["depth"]
	_run(m, 50.0)
	eq(sd["state"], "done")
	check(int(m["collected"]["ammo"]) > had, "rounds")
	m = _m({side = "drop"})
	m["zombies"] = []
	m["humans"] = []
	_run(m, 50.0)
	m["side"]["timeLimit"] = 500.0
	_run(m, 1000.0)
	eq(m["side"]["state"], "failed")


func test_bombing_run() -> void:
	var m := _m({cond = "strike"})
	m["zombies"] = []
	m["humans"] = []
	m["hazards"] = []
	check(int(MissionExtras.strike_left(m)) >= 90, "time to look around")
	m["strike"]["left"] = 200.0
	_run(m, 15000.0)
	check(float(m["soldier"]["hp"]) < float(m["soldier"]["maxHp"]), "the bombs do not wait")
	check(Objectives.mission_objectives(m, 0.0).any(func(o: Dictionary) -> bool: return o["id"] == "strike" and o["state"] == "failed"), "on the list")
