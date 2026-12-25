class_name MissionFinish
## After a sortie (port of src/expedition/missionFinish.js finishMission,
## and finalizeMission of DeadPerimeter.jsx, which runs it with
## DCity.apply_city_visit, Faction.assault_outcome and
## Quests.complete_after_sortie, in order).


## finishMission: writes the party back onto gs.soldiers and banks the
## haul. Returns the result for the expedition panel (or null).
static func finish_mission(m: Dictionary, gs: Dictionary) -> Variant:
	var party: Array = [m["soldier"]]
	party.append_array(m.get("followers", []))
	var returned := 0
	var level_ups: Array = []
	var res: Dictionary = gs["resources"]
	var run := RunModes.of(gs)
	run["quiet"] = int(run.get("quiet", 0)) + int(m.get("quiet", 0))
	for ms: Dictionary in party:
		var orig: Variant = _soldier(gs, ms["origId"])
		if orig == null:
			continue
		if float(ms["hp"]) <= 0 or ms["state"] == "dead":
			# Only NEW deaths count (a body left behind on an earlier
			# failed expedition is not tallied twice).
			var was_alive: bool = orig["state"] != "dead"
			orig["hp"] = 0.0
			orig["state"] = "dead"
			if was_alive:
				Ent.record_death(gs, orig)
		else:
			orig["hp"] = maxf(1.0, float(ms["hp"]))
			orig["ammo"] = ms["ammo"]
			orig["melee"] = (ms["melee"] as Dictionary).duplicate() if ms.get("melee") is Dictionary else null
			# XP: own kills + bringing the sortie home.
			var ups := DProgression.add_xp(orig, int(ms.get("_kills", 0)) * 5 + (20 if m["state"] == "won" else 0))
			if ups:
				level_ups.append(I18n.t("{name} → Lv {lv}", {name = orig["name"], lv = orig["level"]}))
			# Unused spare magazines go back into the stash.
			var spare := maxi(0, int(ms.get("magsLeft", 0))) * int(ms.get("maxAmmo", 0)) + maxi(0, int(ms.get("_loose", 0)))
			if spare > 0:
				var key := DWeapons.ammo_pool(ms["weapon"])
				DStores.add(gs, key, spare)
				returned += spare
		orig["onExpedition"] = false
	Bonds.after_sortie(gs, party, m["state"] == "won")
	Medals.sortie(m, gs, party)

	if _soldier(gs, m["origSoldier"]["id"]) == null:
		return null
	var outcome := "success" if m["state"] == "won" else "kia"
	var survivors := 0
	for ms: Dictionary in party:
		if float(ms["hp"]) > 0 and ms["state"] != "dead":
			survivors += 1
	# City sorties already paid their travel rations at launch.
	var dest: Dictionary = m["dest"]
	var food_cost := 0 if dest.get("locId") else mini(int(res.get("food", 0)), survivors * int(DDifficulty.BALANCE["sortieFoodCostPerSoldier"]))
	res["food"] = maxi(0, int(res.get("food", 0)) - food_cost)

	var reward := {}
	if food_cost > 0:
		reward["foodCost"] = food_cost
	if returned > 0:
		reward["returnedAmmo"] = returned
	if not level_ups.is_empty():
		reward["levelUps"] = level_ups
	gs["kills"] = int(gs.get("kills", 0)) + int(m.get("killedCount", 0))
	gs["score"] = int(gs.get("score", 0)) + int(m.get("killedCount", 0)) * 10 + (50 if m["state"] == "won" else 0)
	var c: Dictionary = m["collected"]
	# A party wipe brings nothing home.
	if m["state"] == "lost":
		var lost := {}
		for k: String in c:
			if (c[k] is int or c[k] is float) and float(c[k]) > 0 and k != "rescuedCivs":
				lost[k] = c[k]
		if not lost.is_empty():
			reward["lootLost"] = lost
	else:
		if c.get("gear") is Array and (c["gear"] as Array).size() > 0:
			var names: Array = []
			for item: Dictionary in c["gear"]:
				Ent.stash_gear(gs, item)
				names.append(Sortie.gear_name(item))
			reward["gear"] = names
		for k: String in ["ammo", "medicine", "food", "materials", "sniperAmmo", "turretAmmo"]:
			var v := int(c.get(k, 0))
			if v:
				var kept := DStores.add(gs, k, v)
				reward[k] = v
				if kept < v:
					if not reward.has("left"):
						reward["left"] = {}
					reward["left"][k] = v - kept

	# Rescued civilians go to the reserve as future recruits.
	var rescued := int(c.get("rescuedCivs", 0))
	if rescued > 0 and outcome == "success":
		if not (gs.get("reserve") is Array):
			gs["reserve"] = []
		for i in rescued:
			if (gs["reserve"] as Array).size() >= int(DDifficulty.BALANCE["maxReserveSoldiers"]):
				break
			var avail := _avail_names(gs)
			if avail.is_empty():
				break
			var name: String = avail[Rng.pick(avail.size())]
			var weapon: String = DExpeditions.CIVILIAN_WEAPONS[Rng.pick(DExpeditions.CIVILIAN_WEAPONS.size())]
			(gs["usedNames"] as Array).append(name)
			gs["reserve"].append({name = name, weapon = weapon, civilian = true, hp = DExpeditions.KIND_HP["civilian"], lookId = Rng.uid()})
		reward["rescuedCivs"] = rescued

	var recruit: Variant = null
	if c.get("civilian") and outcome == "success":
		recruit = _push_recruit(gs, "civilian")
	if c.get("lostSoldier") and outcome == "success":
		var vet: Variant = _push_recruit(gs, "veteran")
		if vet != null:
			reward["lostSoldier"] = 1
			recruit = vet
	var total_dmg := 0.0
	var names_all: Array = []
	var kia: Array = []
	for ms: Dictionary in party:
		total_dmg += maxf(0.0, float(ms["maxHp"]) - float(ms["hp"]))
		names_all.append(ms["name"])
		if float(ms["hp"]) <= 0 or ms["state"] == "dead":
			kia.append(ms["name"])
	return {
		soldierName = m["soldier"]["name"], soldierNames = names_all, kiaNames = kia,
		destName = dest.get("name", ""), outcome = outcome, reward = reward, recruit = recruit, dmgTaken = total_dmg,
	}


static func _soldier(gs: Dictionary, id: Variant) -> Variant:
	for s: Dictionary in gs["soldiers"]:
		if s["id"] == id:
			return s
	return null


static func _avail_names(gs: Dictionary) -> Array:
	if not (gs.get("usedNames") is Array):
		gs["usedNames"] = []
	var used: Array = gs["usedNames"]
	return (DExpeditions.RECRUIT_NAMES as Array).filter(func(n: String) -> bool: return not used.has(n))


## A civilian or a recovered soldier joins: active duty if there is
## room, else the reserve.
static func _push_recruit(gs: Dictionary, kind: String) -> Variant:
	var avail := _avail_names(gs)
	if avail.is_empty():
		return null
	var is_vet := kind == "veteran"
	var name: String = avail[Rng.pick(avail.size())]
	var pool: Array = DExpeditions.VETERAN_WEAPONS if is_vet else DExpeditions.CIVILIAN_WEAPONS
	var weapon: String = pool[Rng.pick(pool.size())]
	var cap: int = DExpeditions.KIND_HP["veteran"] if is_vet else DExpeditions.KIND_HP["civilian"]
	var hp := Rng.rng(70, cap - 10) if is_vet else Rng.rng(35, cap - 10)
	(gs["usedNames"] as Array).append(name)
	var active := 0
	for s: Dictionary in gs["soldiers"]:
		if s["state"] != "dead":
			active += 1
	if active < int(DDifficulty.BALANCE["maxActiveSoldiers"]):
		var ns := Ent.mk_soldier(name, weapon, 270, hp, Rng.pick(3), not is_vet, false, {veteran = is_vet})
		ns["ammo"] = 0
		gs["soldiers"].append(ns)
		DRoles.assign(gs)
	elif (gs.get("reserve", []) as Array).size() < int(DDifficulty.BALANCE["maxReserveSoldiers"]):
		if not (gs.get("reserve") is Array):
			gs["reserve"] = []
		gs["reserve"].append({name = name, weapon = weapon, civilian = not is_vet, veteran = is_vet, hp = hp, lookId = Rng.uid()})
		DRoles.assign(gs)
	else:
		return null
	return {name = name, weapon = weapon, hp = hp, civilian = not is_vet, veteran = is_vet}


# ── finalizeMission ────────────────────────────────────────────────

## Everything finalizeMission did, in its order: the report (before
## leaving a room), back on the street, finishMission, the city visit,
## the assault outcome, jobs, records. Returns the result for the
## expedition result panel (null when the lead's soldier is gone).
static func finalize(m: Dictionary, gs: Dictionary) -> Variant:
	var report := SortieReport.sortie_report(m)
	Rooms.leave_room_if_inside(m)
	var result: Variant = finish_mission(m, gs)
	if result is Dictionary:
		result["discovered"] = DCity.apply_city_visit(gs, m)
		result["compact"] = Faction.assault_outcome(gs, m)
		result["quests"] = Quests.complete_after_sortie(gs, m)
		result["report"] = report
		result["record"] = Report.submit_record(SortieReport.record_key(m), report) if SortieReport.record_key(m) != "" else null
	return result
