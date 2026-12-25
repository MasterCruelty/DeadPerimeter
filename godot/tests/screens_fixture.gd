class_name ScreensFixture
## Game states and screens for the management-screen tests and the
## screenshot tool (tools/screens_shot.gd).


## "new": a fresh run as BEGIN leaves it. "rich": wave 7 (a sortie day)
## with most panels showing. "late": wave 25, a boss under fog, ten in the
## squad, the Compact at war with the fort and its raid due, long lists.
static func state(kind: String) -> Dictionary:
	var gs := Ent.mk_gs()
	gs["phase"] = "management"
	for s: Dictionary in gs["soldiers"]:
		s["ammo"] = int(DWeapons.WPN[s["weapon"]]["ammo"])
	Radio.clear_radio_log()
	if kind == "new":
		return gs
	if kind.begins_with("save:"):
		# A React save object (tools: the same state on both builds).
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(kind.substr(5)))
		return Game.restore(data)
	if kind == "late":
		return _late(state("rich"))
	gs["wave"] = 7
	gs["day"] = 7
	gs["kills"] = 312
	gs["score"] = 4150
	gs["baseHp"] = 236.0
	gs["resources"] = {food = 142, ammo = 41, medicine = 23, materials = 88, sniperAmmo = 11, turretAmmo = 64}
	gs["workbench"] = {built = true}
	gs["researchLab"] = {built = true}
	gs["research"] = {activeId = "combatDrills", progress = 1, completed = ["improvedMags"]}
	var s0: Dictionary = gs["soldiers"][0]
	s0["level"] = 3
	s0["xp"] = 230
	s0["skillPts"] = 2
	s0["skills"] = {aim = 1}
	s0["melee"] = {type = "axe", dur = 14}
	s0["upgrades"] = {vest = true}
	s0["hp"] = 74.0
	gs["soldiers"][2]["state"] = "dead"
	gs["soldiers"][2]["hp"] = 0.0
	var civ := Ent.mk_soldier("Mara", "pistol", 270, 55, 1, true)
	gs["soldiers"].append(civ)
	gs["reserve"] = [
		{name = "Lena", weapon = "pistol", civilian = true, hp = 60, lookId = 7004},
		{name = "Tomas", weapon = "shotgun", civilian = true, hp = 70, lookId = 7005},
		{name = "Ivo", weapon = "rifle", veteran = true, hp = 120, lookId = 7006},
	]
	gs["barricades"] = [Ent.mk_barricade(420.0)]
	gs["barricades"][0]["hp"] = 88
	gs["turrets"] = [Ent.mk_turret(0, 180.0)]
	var a := Ent.ensure_armory(gs)
	a["guns"] = {smg = 1, dbarrel = 2}
	a["melee"] = [{type = "machete", dur = 30}]
	gs["city"]["locs"]["compound"]["discovered"] = true
	gs["city"]["locs"]["police"]["discovered"] = true
	gs["city"]["locs"]["gas"]["discovered"] = true
	gs["city"]["locs"]["super"]["visits"] = 2
	gs["city"]["locs"]["super"]["lastDay"] = 4
	gs["compact"]["standing"] = 32
	DRoles.assign(gs)
	DayEvents.set_event(gs, "bite", 5)
	gs["dayNews"] = [{icon = "🚪", text = "The family from the gate made it. They left a crate on the road for you.", who = "Alpha", gain = {materials = 14, medicine = 3}, new = "", hurt = []}]
	var q := Quests.ensure_quests(gs)
	q["done"] = ["s1"]
	q["unlocks"] = {infirmary = true}
	q["log"] = [{day = 4, npc = "reyes", title = "Cold chain", story = true, reward = "", res = {xp = 60}, gun = null, unlock = "infirmary"}]
	Quests.refresh_offers(gs)
	Quests.accept_job(gs, "jun")
	gs["lastWaveReport"] = {kind = "wave", wave = 6, won = true, pts = 82, grade = "A", score = 820, wallDmg = 64, lost = 0, kills = 41, time = 151000.0, par = 160000.0}
	gs["lastFoodReport"] = {day = 7, hungry = 0, ate = 8, dmg = 0}
	Radio.log_radio({line = "Volunteers: {names}. Out there, keep the new ones behind you.", params = {names = "Mara"}, who = {npc = "hale"}, npc = true})
	Radio.log_radio({line = "Hear that hum? Steady power. I can machine turret parts for a lot less now.", who = {npc = "jun"}, npc = true})
	return gs


static func _late(gs: Dictionary) -> Dictionary:
	gs["wave"] = 25
	gs["day"] = 25
	gs["nextWaveMod"] = "fog"
	gs["kills"] = 14312
	gs["score"] = 248150
	gs["resources"] = {food = 1420, ammo = 2410, medicine = 231, materials = 884, sniperAmmo = 311, turretAmmo = 1264}
	gs["soldiers"][2]["state"] = "idle"
	gs["soldiers"][2]["hp"] = 31.0
	var guns: Array = DWeapons.WPN.keys()
	while (gs["soldiers"] as Array).size() < 10:
		var n: int = (gs["soldiers"] as Array).size()
		var s := Ent.mk_soldier("Bartholomew %d" % n, guns[n % guns.size()], 200.0 + n * 9, 55, n % 3, false)
		s["level"] = 5
		s["hp"] = 100.0 - n * 7
		gs["soldiers"].append(s)
	gs["compact"]["status"] = "hostile"
	gs["compact"]["standing"] = -60
	gs["compact"]["nextRaidDay"] = 25
	return gs


## A sortie result as the expedition result panel reads it: a real
## sortie, half its loot picked up, the squad back at the van.
static func result(gs: Dictionary) -> Dictionary:
	var dest: Dictionary = DCity.city_dests(gs)[0]
	var ids := [gs["soldiers"][0]["id"], gs["soldiers"][1]["id"]]
	var sc := SortieScreen.start(gs, ids, dest["locId"], 2, {free = true, dest = dest})
	var m := sc.m
	var ps: Array = m["pickups"]
	for i in ps.size():
		if i % 2 == 0 and ps[i]["type"] != "quest" and ps[i]["type"] != "gear":
			ps[i]["collected"] = true
			m["collected"][ps[i]["type"]] = int(m["collected"].get(ps[i]["type"], 0)) + int(ps[i]["value"])
	m["killedCount"] = 9
	m["state"] = "won"
	m["startedAt"] = 1000.0
	m["endedAt"] = 241000.0
	var r: Variant = MissionFinish.finalize(m, gs)
	sc.free()
	return r if r is Dictionary else {}


static func screen(kind: String, gs: Dictionary, open: String = "") -> Control:
	match kind:
		"expedition":
			var e := ExpeditionScreen.new(gs)
			if open == "pick":
				e.picked = [0, 1]
				e.dest_idx = 0
			return e
		"result":
			var e := ExpeditionScreen.new(gs)
			e.result = result(gs)
			return e
		"briefing":
			return EndScreen.new(gs, "briefing")
		"victory":
			return EndScreen.new(gs, "victory", {tier = open if EndScreen.TIERS.has(open) else "silver", scenariosCleared = 3, vaccineDelivered = open not in ["bronze", "failure"]})
		"daily":
			return EndScreen.new(gs, "daily")
		"gameover":
			return EndScreen.new(gs, "gameover")
	var c := CommandScreen.new(gs)
	if open == "open":
		c.upg_open_id = gs["soldiers"][0]["id"]
		c.skill_open_id = gs["soldiers"][0]["id"]
	return c
