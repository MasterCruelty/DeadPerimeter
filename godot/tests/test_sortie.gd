extends TestCase
## The sortie (sim/sortie/*) against the React modules: seeded mission
## setups for city places, the Compact assault, pool destinations and
## the finale acts (layout, the dead, pickups, containers, rooms,
## hazards, survivors), and a scripted end through the finalize chain
## (fixtures/sortie_ref.json). Then the
## combat rules, followers climbing, rooms, and the finale checkpoints.

var ref: Dictionary


func before_each() -> void:
	ref = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/sortie_ref.json"))
	Radio.fixed_now = 0.0
	Report.records_path = DIR + "records.json"
	if FileAccess.file_exists(Report.records_path):
		DirAccess.remove_absolute(Report.records_path)
	I18n.set_lang("en")


func after_each() -> void:
	Radio.fixed_now = -1.0
	Report.records_path = Report.RECORDS_PATH
	Rng.seed(1)


static func _r3(v: Variant) -> Variant:
	if v is float or v is int:
		return roundf(float(v) * 1000.0) / 1000.0
	return v


static func _pick(o: Dictionary, keys: Array) -> Dictionary:
	var d := {}
	for k: String in keys:
		d[k] = _r3(o.get(k))
	return d


static func _map(a: Variant, keys: Array) -> Array:
	var out: Array = []
	for e: Dictionary in a if a is Array else []:
		out.append(_pick(e, keys))
	return out


## The same view of a mission as dump() in sortie-ref.mjs.
static func dump(m: Dictionary, base: int) -> Dictionary:
	var zs: Array = []
	for e: Dictionary in m["zombies"]:
		var d := _pick(e, ["type", "x", "depth", "standingY", "hp", "spd", "walkPhase", "activated"])
		d["id"] = int(e["id"]) - base
		zs.append(d)
	var ps: Array = []
	for p: Dictionary in m["pickups"]:
		var d := _pick(p, ["type", "x", "depth", "value", "standingY", "questId"])
		d["id"] = int(p["id"]) - base
		d["item"] = JSON.stringify(p["item"]) if p.get("item") is Dictionary else null
		ps.append(d)
	var party: Array = [m["soldier"]]
	party.append_array(m["followers"])
	return {
		W = m["W"], objective = m["objective"], biomeKey = m["biomeKey"], indoorBiomeKey = m.get("indoorBiomeKey"), entranceX = _r3(m.get("entranceX")),
		fork = _pick(m["fork"], ["startX", "endX"]) if m.get("fork") is Dictionary else null, cond = m.get("cond"),
		side = _pick(m["side"], ["type", "x", "depth", "hp", "timeLimit"]) if m.get("side") is Dictionary else null,
		alarm = _pick(m["alarm"], ["x", "depth"]) if m.get("alarm") is Dictionary else null,
		encounter = _pick(m["encounter"], ["type", "x"]) if m.get("encounter") is Dictionary else null,
		zombies = zs, pickups = ps,
		obstacles = _map(m["obstacles"], ["type", "x", "depth", "searchable", "searched", "hasKey", "rich"]),
		props = _map(m["props"], ["type", "x"]),
		buildings = _map(m.get("buildings"), ["x", "w", "biomeKey"]),
		platforms = _map(m.get("platforms"), ["x", "y", "w", "type"]),
		ladders = _map(m.get("ladders"), ["x", "yTop", "type"]),
		segs = _map(m.get("segs"), ["x0", "x1", "biomeKey", "locked"]),
		rdoors = _map(m.get("rdoors"), ["x", "kind", "num", "seed"]),
		hazards = _map(m["hazards"], ["type", "x", "depth", "w"]),
		humans = _map(m.get("humans"), ["x", "depth", "weapon", "hp", "compact", "colonel", "hostile"]),
		rescuables = _map(m.get("rescuables"), ["name", "x", "depth", "questId"]),
		party = _map(party, ["name", "x", "depth", "magsLeft", "walkPhase", "dmgMul", "rlMul"]),
	}


## First difference between two JSON-like values ("" when equal).
static func diff(a: Variant, b: Variant, path: String = "") -> String:
	if (a is float or a is int) and (b is float or b is int):
		return "" if absf(float(a) - float(b)) < 0.0021 else "%s: %s vs %s" % [path, a, b]
	if a is Array and b is Array:
		if a.size() != b.size():
			return "%s: size %d vs %d" % [path, a.size(), b.size()]
		for i: int in a.size():
			var d := diff(a[i], b[i], "%s[%d]" % [path, i])
			if d != "":
				return d
		return ""
	if a is Dictionary and b is Dictionary:
		for k: Variant in b:
			var d := diff(a.get(k), b[k], "%s.%s" % [path, k])
			if d != "":
				return d
		return ""
	if a == null and b is bool and not b:
		return ""
	if b == null and a is bool and not a:
		return ""
	return "" if a == b else "%s: %s vs %s" % [path, a, b]


func _build(c: Dictionary) -> Array:
	var gs: Dictionary = (c["gs"] as Dictionary).duplicate(true)
	var party: Array = (gs["soldiers"] as Array).slice(0, 3)
	Rng.seed_mulberry(int(c["seed"]))
	var base := Rng.uid()
	var m := Mission.mk_mission(party, (c["dest"] as Dictionary).duplicate(true), int(c["wave"]), 2, ["improvedMags"])
	return [gs, m, base]


func test_mission_setup_matches_react() -> void:
	for c: Dictionary in ref["cases"]:
		var b := _build(c)
		var d := diff(dump(b[1], b[2]), c["mission"], c["name"])
		eq(d, "", "setup " + str(c["name"]))


## The script() of sortie-ref.mjs.
static func script(m: Dictionary, won: bool) -> void:
	var ps: Array = m["pickups"]
	for i in ps.size():
		if i % 2 == 0:
			ps[i]["collected"] = true
	var os: Array = m["obstacles"]
	for i in os.size():
		if os[i].get("searchable", false) and i % 3 == 0:
			os[i]["searched"] = true
	var k := 0
	var zs: Array = m["zombies"]
	for i in zs.size():
		if i % 3 == 0:
			zs[i]["hp"] = 0.0
			zs[i]["state"] = "dead"
			k += 1
	var hs: Array = m.get("humans", [])
	for i in hs.size():
		if i % 2 == 0:
			hs[i]["hp"] = 0.0
			hs[i]["state"] = "dead"
			k += 1
	m["killedCount"] = k
	m["activatedCount"] = k + 4
	m["soldier"]["_kills"] = 5
	m["soldier"]["hp"] = 61.0
	var fl: Array = m["followers"]
	if fl.size() > 0:
		fl[0]["hp"] = 0.0
		fl[0]["state"] = "dead"
	if fl.size() > 1:
		fl[1]["magsLeft"] = 1
	var col: Dictionary = m["collected"]
	col["ammo"] = int(col["ammo"]) + 12
	col["food"] = int(col["food"]) + 3
	col["rescuedCivs"] = 1
	col["civilian"] = true
	col["gear"].append({kind = "gun", w = "smg"})
	m["stats"]["shots"] = 40
	m["stats"]["hits"] = 17
	m["state"] = "won" if won else "lost"
	m["startedAt"] = 1000.0
	m["endedAt"] = 181000.0


## Nobody left to kill: the exit opens whatever the count of the woken.
func test_exit_never_asks_for_the_gone() -> void:
	var b := _build(ref["cases"][0])
	var m: Dictionary = b[1]
	m["objective"] = "reach"
	m["state"] = "active"
	m["zombies"] = []
	m["humans"] = []
	m["killedCount"] = 2
	m["activatedCount"] = 5
	eq(Mission.goal_need(m), 2)
	m["soldier"]["x"] = SortieWorld.W - 45.0
	Mission._goal(m, m["soldier"], 20000.0)
	eq(m["state"], "won", "out")
	m["state"] = "active"
	m["killedCount"] = 0
	m["activatedCount"] = 2
	m["humans"] = [{state = "idle", activated = true, hostile = true}, {state = "idle", activated = true, hostile = true}]
	m["soldier"]["x"] = SortieWorld.W - 45.0
	Mission._goal(m, m["soldier"], 20000.0)
	eq(m["state"], "active", "with enemies up it still asks")


func test_finalize_matches_react() -> void:
	for c: Dictionary in ref["cases"]:
		var b := _build(c)
		var gs: Dictionary = b[0]
		var m: Dictionary = b[1]
		script(m, int(c["seed"]) % 2 == 1)
		var rep := SortieReport.sortie_report(m)
		eq(diff(_pick(rep, ["won", "pts", "grade", "score", "time", "par", "kills", "dmg", "lost", "party", "side", "jobs", "loot"]), c["report"], "report"), "", "report " + str(c["name"]))
		var result: Variant = MissionFinish.finish_mission(m, gs)
		if result is Dictionary:
			result["discovered"] = DCity.apply_city_visit(gs, m)
			result["compact"] = Faction.assault_outcome(gs, m)
			result["quests"] = Quests.complete_after_sortie(gs, m).map(func(q: Dictionary) -> Dictionary: return _pick(q, ["id", "title", "reward", "unlock"]))
		var want: Variant = c["result"]
		if want == null:
			eq(result, null, "result " + str(c["name"]))
			continue
		eq(diff(result, want, "result"), "", "result " + str(c["name"]))
		var after: Dictionary = c["after"]
		eq(diff(gs["resources"], after["resources"], "resources"), "", "resources " + str(c["name"]))
		eq(diff({kills = gs["kills"], score = gs["score"], soldiersLost = gs.get("soldiersLost", 0)}, {kills = after["kills"], score = after["score"], soldiersLost = after["soldiersLost"]}), "", "tally " + str(c["name"]))
		eq(diff(_map(gs["soldiers"], ["name", "hp", "state", "xp", "level", "onExpedition"]), after["soldiers"], "soldiers"), "", "soldiers " + str(c["name"]))
		eq(diff(_map(gs.get("reserve", []), ["name", "weapon", "hp"]), after["reserve"], "reserve"), "", "reserve " + str(c["name"]))
		if after["city"] != null:
			eq(diff(_pick(gs["city"]["locs"][c["dest"]["locId"]], ["infest", "loot", "visits"]), after["city"], "city"), "", "city " + str(c["name"]))
		eq(diff(gs["armory"], after["armory"], "armory"), "", "armory " + str(c["name"]))
		eq(diff(_pick(gs["compact"], ["status", "guns"]), after["compact"], "compact"), "", "compact " + str(c["name"]))
		eq(diff((gs["quests"]["active"] as Array).map(func(j: Dictionary) -> Variant: return j["id"]), after["questsActive"], "quests"), "", "quests " + str(c["name"]))


# ── Rules ──────────────────────────────────────────────────────────

## A bare street: one soldier, no dead, nothing in the way.
static func _street(w: float = 1900.0) -> Dictionary:
	Rng.seed(5, true)
	var sol := Ent.mk_soldier("Test", "rifle", 0, 100)
	sol["ammo"] = 30
	var m := Mission.mk_mission([sol], {name = "T", risk = "LOW", zSpawn = 0.0, loot = ["food"], biome = "downtown"}, 1, 2)
	for k: String in ["zombies", "pickups", "obstacles", "hazards", "rescuables", "humans", "platforms", "ladders", "bullets"]:
		m[k] = []
	m["alarm"] = null
	m["side"] = null
	m["encounter"] = null
	m["fork"] = null
	m["W"] = w
	return m


static func _zombie(x: float, d: float, type: String = "walker") -> Dictionary:
	var z := Mission._mk_z(type, x, {activated = true, state = "walk"}, d)
	z["spd"] = 0.0
	return z


static func _run(m: Dictionary, ms: float, from: float = 1000.0) -> float:
	var t := from
	while t < from + ms:
		t += 16.0
		Mission.update_mission(m, t, 16.0)
	return t


func test_bullets_hit_only_at_their_depth() -> void:
	var m := _street()
	var s: Dictionary = m["soldier"]
	s["x"] = 300.0
	s["depth"] = 20.0
	var near := _zombie(500, 20 + Depth.HIT_TOL - 1)
	var far := _zombie(520, 20 + Depth.HIT_TOL + 2)
	m["zombies"] = [far, near]
	var w: Dictionary = DWeapons.WPN["rifle"]
	Mission.fire_gun(m, s, w, 600)
	m["bullets"][0]["dd"] = 0.0
	m["bullets"][0]["dmg"] = 5.0
	_run(m, 400)
	check(float(near["hp"]) < float(near["maxHp"]), "lined-up body is hit")
	eq(float(far["hp"]), float(far["maxHp"]), "out of depth tolerance")
	# Brutes are a few px easier to line up.
	var m2 := _street()
	m2["soldier"]["x"] = 300.0
	m2["soldier"]["depth"] = 10.0
	var brute := _zombie(500, 10 + Depth.HIT_TOL + 4, "brute")
	m2["zombies"] = [brute]
	Mission.fire_gun(m2, m2["soldier"], w, 600)
	m2["bullets"][0]["dd"] = 0.0
	_run(m2, 400)
	check(float(brute["hp"]) < float(brute["maxHp"]), "brute tolerance +6")


func test_wrecked_car_is_cover() -> void:
	var m := _street()
	m["soldier"]["x"] = 300.0
	m["soldier"]["depth"] = 30.0
	m["obstacles"] = [{x = 420.0, type = "car", cover = true, depth = 32.0, searchable = false}]
	var z := _zombie(560, 30)
	m["zombies"] = [z]
	Mission.fire_gun(m, m["soldier"], DWeapons.WPN["rifle"], 600)
	m["bullets"][0]["dd"] = 0.0
	_run(m, 400)
	eq(float(z["hp"]), float(z["maxHp"]), "the car takes the round")


func test_bite_needs_depth_alignment() -> void:
	var m := _street()
	var s: Dictionary = m["soldier"]
	s["x"] = 400.0
	s["depth"] = 10.0
	var z := _zombie(430, 10 + Depth.BITE_DEPTH + 20)
	z["spd"] = 0.0001
	m["zombies"] = [z]
	_run(m, 3000)
	eq(float(s["hp"]), 100.0, "a zombie out of line in depth does not bite")
	var m2 := _street()
	m2["soldier"]["x"] = 400.0
	m2["soldier"]["depth"] = 10.0
	var z2 := _zombie(430, 12)
	m2["zombies"] = [z2]
	_run(m2, 3000)
	check(float(m2["soldier"]["hp"]) < 100.0, "lined up it bites")


func test_roll_dodges_the_bite() -> void:
	var m := _street()
	var s: Dictionary = m["soldier"]
	s["x"] = 400.0
	s["depth"] = 10.0
	var z := _zombie(425, 10)
	z["state"] = "attack"
	z["atkTimer"] = 990.0
	m["zombies"] = [z]
	s["rollT"] = Moves.ROLL_MS
	Mission.update_mission(m, 1016, 16)
	eq(float(s["hp"]), 100.0, "i-frames")
	check(float(z["atkTimer"]) == 0.0, "the swing was spent")


func test_grenade_blast_falloff() -> void:
	var m := _street()
	m["soldier"]["x"] = 100.0
	var a := _zombie(600, 30)
	var b := _zombie(600 + Moves.NADE_R * 0.5, 30)
	var c := _zombie(600, 30 + 80)
	var d := _zombie(900, 30)
	d["activated"] = false
	m["zombies"] = [a, b, c, d]
	# y: a blast on the street at depth 30 (no height gap to a body there).
	Moves.blast(m, 600, Depth.MGY + 30 - 30, 30, 1000, m["soldier"])
	eq(float(a["maxHp"]) - float(a["hp"]), minf(float(a["maxHp"]), Js.rnd(Moves.NADE_DMG)), "point blank full damage")
	eq(float(b["maxHp"]) - float(b["hp"]), minf(float(b["maxHp"]), Js.rnd(Moves.NADE_DMG * 0.7)), "falls off with distance")
	eq(float(c["hp"]), float(c["maxHp"]), "far in depth: untouched")
	check(d["activated"], "the noise wakes the dead around")


func test_followers_climb_after_the_lead() -> void:
	var m := _street()
	var f := Ent.mk_soldier("F", "rifle", 0, 100)
	Rng.seed(6, true)
	var m2 := Mission.mk_mission([Ent.mk_soldier("L", "rifle", 0, 100), f], {name = "T", risk = "LOW", zSpawn = 0.0, loot = ["food"], biome = "police_interior"}, 1, 2)
	m2["zombies"] = []
	m2["pickups"] = []
	m2["obstacles"] = []
	m2["hazards"] = []
	m2["rescuables"] = []
	m = m2
	var lead: Dictionary = m["soldier"]
	var plat: Dictionary = m["platforms"][0]
	lead["x"] = float(plat["x"]) + 300
	lead["standingY"] = float(plat["y"]) - Depth.MGY
	lead["depth"] = 0.0
	var fol: Dictionary = m["followers"][0]
	fol["x"] = float(plat["x"]) + 100
	_run(m, 12000)
	check(Depth.sy(fol) < -40, "the follower went up (sy %s)" % fol.get("standingY"))
	# Back down with the lead.
	lead["standingY"] = 0.0
	lead["depth"] = 20.0
	_run(m, 12000, 20000)
	eq(Depth.sy(fol), 0.0, "and down again")


func test_rooms_enter_and_exit() -> void:
	var b := _build(ref["cases"][0])
	var m: Dictionary = b[1]
	var door: Dictionary = m["rdoors"][0]
	var street_z: Array = m["zombies"]
	var s: Dictionary = m["soldier"]
	s["x"] = float(door["x"])
	s["depth"] = 10.0
	s["standingY"] = 0.0
	for z: Dictionary in street_z:
		z["activated"] = false
	m["inputInteract"] = true
	var party := Mission.alive_party(m)
	Rooms.tick_rooms(m, 2000, party)
	check(m.get("room") is Dictionary, "inside")
	eq(float(m["W"]), Rooms.ROOM_W, "the room's world")
	check(not is_same(m["zombies"], street_z), "the room's own dead")
	var room_world: Array = m["zombies"]
	s["x"] = 60.0
	s["depth"] = 10.0
	m["inputInteract"] = true
	Rooms.tick_rooms(m, 5000, party)
	check(m.get("room") == null, "back outside")
	check(is_same(m["zombies"], street_z), "the street as it was")
	eq(float(s["x"]), float(door["x"]), "out at the door")
	check(is_same(door["world"]["zombies"], room_world), "the room is kept")
	check(door["visited"], "visited")


func test_explore_leave_by_the_van() -> void:
	var b := _build(ref["cases"][2])
	var m: Dictionary = b[1]
	m["zombies"] = []
	m["humans"] = []
	m["hazards"] = []
	m["side"] = null
	var s: Dictionary = m["soldier"]
	s["x"] = 600.0
	_run(m, 32, 1000)
	s["x"] = CityMission.VAN_X + 20
	s["depth"] = 20.0
	_run(m, 2000, 2000)
	eq(m["state"], "won", "back at the van")


func test_vaccine_checkpoint_and_retry() -> void:
	Rng.seed(9, true)
	var gs := Ent.mk_gs()
	gs["wave"] = 30
	var camp: Dictionary = VaccineCampaign.mk_vaccine_campaign(gs, 3)
	check(camp != null, "campaign")
	var m: Dictionary = camp["current"]
	eq(int(m["_vaccineIndex"]), 0, "act 1")
	var hp0 := float(camp["party"][0]["hp"])
	# Act 1 wiped: retry restores the squad.
	for p: Dictionary in [m["soldier"]] + (m["followers"] as Array):
		p["hp"] = 0.0
		p["state"] = "dead"
	m["state"] = "lost"
	eq(VaccineCampaign.act_failure(camp), "wiped", "wipe")
	var m2: Variant = VaccineCampaign.retry_checkpoint(camp, gs)
	check(m2 is Dictionary and not is_same(m2, m), "a fresh act")
	eq(int(camp["retries"]), 1, "retry counted")
	eq(float(camp["party"][0]["hp"]), hp0, "hp back")
	# Win act 1 and 2 with the vial.
	m = camp["current"]
	m["state"] = "won"
	var nxt: Dictionary = VaccineCampaign.advance(camp, gs)
	eq(int(nxt["_vaccineIndex"]), 1, "act 2")
	nxt["state"] = "won"
	eq(VaccineCampaign.act_failure(camp), "case", "hospital without the vial fails")
	nxt["_vaccineCollected"] = true
	nxt["_vaccineCarrierId"] = nxt["soldier"]["id"]
	eq(VaccineCampaign.act_failure(camp), "", "with the vial")
	var act3: Dictionary = VaccineCampaign.advance(camp, gs)
	eq(int(act3["_vaccineIndex"]), 2, "act 3")
	check(act3.get("_vaccineCollected", false), "the carrier walks in with it")
	eq(act3["objective"], "defend", "rooftop hold")
	# Drop it on the rooftop, retry from the checkpoint: held again.
	act3["_vaccineDropped"] = true
	act3["state"] = "won"
	eq(VaccineCampaign.act_failure(camp), "case", "vial lost on the roof")
	var again: Dictionary = VaccineCampaign.retry_checkpoint(camp, gs)
	check(again.get("_vaccineCollected", false) and not again.get("_vaccineDropped", false), "held again")
	again["state"] = "won"
	check(VaccineCampaign.advance(camp, gs) == null, "no fourth act")
	var res := VaccineCampaign.finish(camp, gs)
	eq(res["vaccineDelivered"], true, "delivered")
	eq(int(res["retries"]), 2, "two retries")
	var rep := SortieReport.campaign_report(camp, res)
	eq(rep["kind"], "campaign", "report")
	for s: Dictionary in gs["soldiers"]:
		check(not s.get("onExpedition", false), "back home")
