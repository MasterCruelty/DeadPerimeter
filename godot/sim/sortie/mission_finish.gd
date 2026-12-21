class_name MissionFinish
## After a sortie (port of src/expedition/missionFinish.js finishMission,
## the sortie parts of src/data/city.js applyCityVisit / cityDests and
## of src/update/quests.js completeAfterSortie, and finalizeMission of
## DeadPerimeter.jsx, which runs them in order).


## finishMission: writes the party back onto gs.soldiers and banks the
## haul. Returns the result for the expedition panel (or null).
static func finish_mission(m: Dictionary, gs: Dictionary) -> Variant:
	var party: Array = [m["soldier"]]
	party.append_array(m.get("followers", []))
	var returned := 0
	var level_ups: Array = []
	var res: Dictionary = gs["resources"]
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
				res[key] = mini(99 if key == "sniperAmmo" else 999, int(res.get(key, 0)) + spare)
				returned += spare
		orig["onExpedition"] = false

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
				res[k] = mini(99 if k == "sniperAmmo" else 999, int(res.get(k, 0)) + v)
				reward[k] = v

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
	elif (gs.get("reserve", []) as Array).size() < int(DDifficulty.BALANCE["maxReserveSoldiers"]):
		if not (gs.get("reserve") is Array):
			gs["reserve"] = []
		gs["reserve"].append({name = name, weapon = weapon, civilian = not is_vet, veteran = is_vet, hp = hp, lookId = Rng.uid()})
	else:
		return null
	return {name = name, weapon = weapon, hp = hp, civilian = not is_vet, veteran = is_vet}


# ── City (src/data/city.js) ────────────────────────────────────────

## Today's condition + side objective (stable for the whole day).
static func _today_of(gs: Dictionary, st: Dictionary) -> Dictionary:
	if not (st.get("today") is Dictionary) or st["today"].get("day") != gs.get("day"):
		var ex := DMissionExtras.roll_mission_extras(DCity.risk_of(float(st["infest"])))
		st["today"] = {day = gs.get("day"), cond = ex.get("cond"), side = ex.get("side")}
	return st["today"]


## Destination objects for every discovered location (cityDests), shaped
## like the old DEST_POOL entries so mk_mission / the loadout keep working.
static func city_dests(gs: Dictionary) -> Array:
	DCity.ensure_city(gs)
	var out: Array = []
	for l: Dictionary in DCity.LOCATIONS:
		var st: Dictionary = gs["city"]["locs"][l["id"]]
		if not st.get("discovered", false):
			continue
		var risk := DCity.risk_of(float(st["infest"]))
		var td := _today_of(gs, st)
		var cp: Variant = gs.get("compact") if l.get("faction", false) else null
		var faction: bool = cp is Dictionary and cp["status"] != "destroyed"
		var quests: Array = []
		var q: Variant = gs.get("quests")
		for j: Dictionary in (q["active"] if q is Dictionary and q.get("active") is Array else []):
			if j.get("loc") == l["id"]:
				quests.append({id = j["id"], kind = j["kind"], item = j.get("item"), person = j.get("person"), title = j.get("title"), below = j.get("below")})
		var size: String = l["size"]
		out.append({
			faction = faction, compactStatus = cp["status"] if cp is Dictionary else null,
			compactInfo = {guns = cp["guns"], treasury = (cp["treasury"] as Dictionary).duplicate()} if faction else null,
			locId = l["id"], name = ("%s (ruins)" % l["name"]) if cp is Dictionary and not faction else l["name"], icon = l.get("icon"), desc = l.get("desc"), loot = l.get("loot", []),
			biome = l.get("street"), interiors = l.get("interiors"), W = DCity.SIZE_W[size], size = size,
			risk = risk, riskColor = DCity.RISK_COLOR[risk],
			zSpawn = 0.4 + float(st["infest"]) * 1.5,
			solDmg = [0, 0], missionLen = DCity.SIZE_W[size],
			valueMul = DRewards.dest_value_mul(float(st["infest"]), DCity.travel_cost(l)),
			infest = st["infest"], lootLeft = st["loot"], seed = st["seed"], visits = st["visits"], lastDay = st["lastDay"],
			travel = DCity.travel_cost(l), slots = DCity.travel_slots(l), district = l.get("district"),
			cond = td.get("cond"), side = td.get("side"),
			quests = quests, rewards = DExpeditions.loot_summary(l.get("loot", [])),
		})
	return out


## After a sortie to a city location: record what was taken / killed and
## reveal nearby places. Returns the newly discovered location names.
static func apply_city_visit(gs: Dictionary, m: Dictionary) -> Array:
	var dest: Dictionary = m.get("dest", {})
	var id: Variant = dest.get("locId")
	if not id:
		return []
	DCity.ensure_city(gs)
	var st: Dictionary = gs["city"]["locs"][id]
	st["visits"] = int(st["visits"]) + 1
	st["lastDay"] = gs.get("day")
	# The street plus every room the party went into.
	var worlds: Array = [m]
	for d: Dictionary in m.get("rdoors", []) if m.get("rdoors") is Array else []:
		if d.get("world") is Dictionary:
			worlds.append(d["world"])
	var zs := 0
	var pickups: Array = []
	var boxes: Array = []
	for w: Dictionary in worlds:
		zs += (w.get("zombies", []) as Array).size()
		for p: Dictionary in w.get("pickups", []):
			if p["type"] != "grenade":
				pickups.append(p)
		for o: Dictionary in w.get("obstacles", []):
			if o.get("searchable", false):
				boxes.append(o)
	var z_total := maxi(1, zs)
	st["infest"] = maxf(0.1, float(st["infest"]) - 0.45 * minf(1.0, float(m.get("killedCount", 0)) / z_total))
	var lootable := pickups.size() + boxes.size()
	var taken := 0
	for p: Dictionary in pickups:
		if p["collected"]:
			taken += 1
	for o: Dictionary in boxes:
		if o.get("searched", false) and not o.get("_preLooted", false):
			taken += 1
	if lootable > 0:
		st["loot"] = maxf(0.05, float(st["loot"]) * (1 - 0.85 * taken / float(lootable)))
	var here := DCity.location(str(id))
	var found: Array = []
	for l: Dictionary in DCity.LOCATIONS:
		var s: Dictionary = gs["city"]["locs"][l["id"]]
		if not s.get("discovered", false) and Vector2(float(l["x"]) - float(here["x"]), float(l["y"]) - float(here["y"])).length() <= DCity.SCOUT_RADIUS:
			s["discovered"] = true
			found.append(l["name"])
	return found


# ── Jobs (src/update/quests.js) ────────────────────────────────────

static func ensure_quests(gs: Dictionary) -> Dictionary:
	if not (gs.get("quests") is Dictionary):
		gs["quests"] = {}
	var q: Dictionary = gs["quests"]
	for k: String in ["done", "active", "log"]:
		if not (q.get(k) is Array):
			q[k] = []
	for k: String in ["offers", "unlocks", "nextSide"]:
		if not (q.get(k) is Dictionary):
			q[k] = {}
	if not q.get("seq"):
		q["seq"] = 0
	return q


static func reward_text(r: Variant, tr: bool = true) -> String:
	var parts: Array = []
	if r is Dictionary:
		for k: String in r:
			if r[k] and k != "xp" and k != "gear":
				parts.append("+%s %s" % [Sortie.num(r[k]), I18n.t(k) if tr else k])
		if r.get("gear"):
			parts.append(I18n.t("a weapon") if tr else "a weapon")
	return ", ".join(PackedStringArray(parts))


static func _gun_text(w: Variant, tr: bool = true) -> String:
	if w is String and DWeapons.WPN.has(w):
		var n: String = DWeapons.WPN[w]["name"]
		return " + " + (I18n.t(n) if tr else n)
	return ""


static func _unlock_name(k: Variant) -> Variant:
	return I18n.t(DQuests.FORT_UNLOCKS[k]["name"]) if k and DQuests.FORT_UNLOCKS.has(k) else null


static func _grant(gs: Dictionary, job: Dictionary) -> Dictionary:
	var q := ensure_quests(gs)
	q["active"] = (q["active"] as Array).filter(func(j: Dictionary) -> bool: return j["id"] != job["id"])
	if not (q["done"] as Array).has(job["id"]):
		q["done"].append(job["id"])
	var r: Dictionary = job["reward"] if job.get("reward") is Dictionary else {}
	var res: Dictionary = gs["resources"]
	for k: String in r:
		var v: Variant = r[k]
		if k == "xp" or k == "gear" or not (v is int or v is float):
			continue
		res[k] = mini(99 if k == "sniperAmmo" else 999, int(res.get(k, 0)) + int(v))
	var gun: Variant = null
	if r.get("gear"):
		gun = DWeapons.FOUND_GUNS[Rng.pick(DWeapons.FOUND_GUNS.size())]
		Ent.stash_gear(gs, {kind = "gun", w = gun})
	var xp := int(r.get("xp", job.get("xp", 0)) if r.get("xp") else job.get("xp", 0))
	if xp:
		for s: Dictionary in gs["soldiers"]:
			if s["state"] != "dead":
				DProgression.add_xp(s, Js.rnd(xp / 2.0))
	var unlock: Variant = job.get("unlock")
	if unlock:
		q["unlocks"][unlock] = true
		if unlock == "radio":
			var st: Variant = DCity.ensure_city(gs)["locs"].get("compound")
			if st is Dictionary:
				st["discovered"] = true
		if unlock == "cole":
			var alive := 0
			for s: Dictionary in gs["soldiers"]:
				if s["state"] != "dead":
					alive += 1
			if alive >= int(DDifficulty.BALANCE["maxActiveSoldiers"]):
				if not (gs.get("reserve") is Array):
					gs["reserve"] = []
				gs["reserve"].append({name = "Cole", weapon = "ak", veteran = true, hp = 120})
			else:
				var cole := Ent.mk_soldier("Cole", "ak", 270, 120, 1, false, false, {veteran = true})
				cole["ammo"] = 0
				cole["level"] = 3
				cole["xp"] = 180
				cole["skillPts"] = 2
				gs["soldiers"].append(cole)
			if gs.get("usedNames") is Array and not (gs["usedNames"] as Array).has("Cole"):
				gs["usedNames"].append("Cole")
	if not job.get("story", false):
		q["nextSide"][job["npc"]] = int(gs.get("day", 1)) + 1
	q["log"].push_front({day = int(gs.get("day", 1)), npc = job["npc"], title = job["title"], story = bool(job.get("story", false)),
		reward = reward_text(r, false) + _gun_text(gun, false), res = r, gun = gun, unlock = unlock if unlock else null})
	if (q["log"] as Array).size() > 30:
		q["log"].resize(30)
	var thanks: Array = DQuests.SIDE_THANKS.get(job["npc"], ["Good work out there."])
	var line: String = job["done"] if job.get("done") else thanks[Rng.pick(3) % thanks.size()]
	return {id = job["id"], npc = job["npc"], title = I18n.t(job["title"]), line = I18n.t(line),
		reward = reward_text(r) + _gun_text(gun), unlock = _unlock_name(unlock)}


## After a sortie: items / people brought back, places cleared.
static func complete_after_sortie(gs: Dictionary, m: Dictionary) -> Array:
	var q := ensure_quests(gs)
	var out: Array = []
	if m["state"] == "won":
		var got: Array = (m["collected"].get("quests", []) as Array).duplicate()
		for r: Dictionary in m.get("rescuables", []):
			if r.get("questId") != null and r["state"] == "following" and float(r["hp"]) > 0 and float(r["x"]) < 420:
				got.append(r["questId"])
		for j: Dictionary in (q["active"] as Array).duplicate():
			if got.has(j["id"]):
				out.append(_grant(gs, j))
	var city := DCity.ensure_city(gs)
	for j: Dictionary in (q["active"] as Array).duplicate():
		if j["kind"] == "clear" and city["locs"].has(j["loc"]) and float(city["locs"][j["loc"]]["infest"]) < float(j["below"]):
			out.append(_grant(gs, j))
	return out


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
		result["discovered"] = apply_city_visit(gs, m)
		result["compact"] = Assault.assault_outcome(gs, m)
		result["quests"] = complete_after_sortie(gs, m)
		result["report"] = report
		result["record"] = Report.submit_record(SortieReport.record_key(m), report) if SortieReport.record_key(m) != "" else null
	return result
