class_name Quests
## Job board (port of src/update/quests.js; data in data/d_quests.gd):
## offers, accepting, completion and rewards, and the fort upgrades the
## main story unlocks. Display helpers return text in the current
## language; saved jobs keep their English fields.


static func ensure_quests(gs: Dictionary) -> Dictionary:
	if not (gs.get("quests") is Dictionary):
		gs["quests"] = {}
	var q: Dictionary = gs["quests"]
	if not (q.get("done") is Array): q["done"] = []
	if not (q.get("active") is Array): q["active"] = []
	if not (q.get("offers") is Dictionary): q["offers"] = {}
	if not (q.get("unlocks") is Dictionary): q["unlocks"] = {}
	if not (q.get("nextSide") is Dictionary): q["nextSide"] = {}
	q["seq"] = int(q.get("seq", 0)) if q.get("seq") else 0
	if not (q.get("log") is Array): q["log"] = []
	return q


static func npc_list() -> Array:
	var out := []
	for id: String in DQuests.NPCS:
		var n: Dictionary = (DQuests.NPCS[id] as Dictionary).duplicate()
		n["id"] = id
		out.append(n)
	return out


## Slots on a sortie day; none on the others.
static func sortie_day(gs: Dictionary) -> bool:
	return DDifficulty.is_sortie_wave(int(gs.get("wave", 1)) if gs.get("wave") else 1)


static func sorties_left_today(gs: Dictionary) -> int:
	if not sortie_day(gs):
		return 0
	return maxi(0, DQuests.sorties_per_day(gs) - int(gs.get("expeditionsToday", 0)))


## English name of a location (ids and saves); t_loc_name for display.
static func loc_name(id: String) -> String:
	var l := DCity.location(id)
	return l.get("name", id)


static func t_loc_name(id: String) -> String:
	return I18n.t(loc_name(id))


static func _is_side(job: Dictionary) -> bool:
	if job.get("story", false):
		return false
	for s: Dictionary in DQuests.STORY:
		if s["id"] == job.get("id"):
			return false
	return true


static func job_title(job: Dictionary) -> String:
	return I18n.t(str(job.get("title", "")))


static func job_text(job: Dictionary) -> String:
	var side := _is_side(job)
	var kind: String = job.get("kind", "")
	if side and kind == "fetch" and job.get("item"):
		return I18n.t(DQuests.FETCH_OFFER, {item = I18n.t(DQuests.with_article(job["item"])), loc = t_loc_name(job["loc"])})
	if side and kind == "clear":
		return I18n.t(DQuests.CLEAR_OFFER, {loc = t_loc_name(job["loc"])})
	if side and kind == "deliver":
		return I18n.t(DQuests.DELIVER_OFFER)
	return I18n.t(str(job.get("offer", ""))).replace("{loc}", t_loc_name(job["loc"]) if job.get("loc") else "")


static func _res_list(b: Variant) -> String:
	var parts := []
	if b is Dictionary:
		for k: String in b:
			parts.append("%s %s" % [str(b[k]), I18n.t(k)])
	return ", ".join(parts)


## Short objective line for HUDs and lists.
static func job_goal(job: Dictionary) -> String:
	match job.get("kind", ""):
		"fetch":
			return I18n.t("Recover the {item} — {loc}", {item = I18n.t(job["item"]), loc = t_loc_name(job["loc"])})
		"rescue":
			return I18n.t("Bring {person} home — {loc}", {person = I18n.t(job["person"]), loc = t_loc_name(job["loc"])})
		"clear":
			return I18n.t("Clear {loc} (infestation < {pct}%)", {loc = t_loc_name(job["loc"]), pct = roundi(float(job["below"]) * 100)})
		"deliver":
			return I18n.t("Hand over {list}", {list = _res_list(job.get("need"))})
	return I18n.t(str(job.get("title", "")))


## Fills the empty offer slots (whenever the command center opens).
static func refresh_offers(gs: Dictionary) -> void:
	var q := ensure_quests(gs)
	var city := DCity.ensure_city(gs)
	var busy := {}
	for j: Dictionary in q["active"]:
		busy[j.get("npc")] = true
	var discovered := []
	for l: Dictionary in DCity.LOCATIONS:
		if city["locs"][l["id"]]["discovered"]:
			discovered.append(l["id"])
	var wave := int(gs.get("wave", 1)) if gs.get("wave") else 1
	var day := int(gs.get("day", 1)) if gs.get("day") else 1
	for npc: String in DQuests.NPCS:
		if (q["offers"] as Dictionary).get(npc) or busy.has(npc):
			continue
		var step := {}
		for s: Dictionary in DQuests.STORY:
			if s["npc"] != npc or (q["done"] as Array).has(s["id"]):
				continue
			var live := false
			for j: Dictionary in q["active"]:
				if j.get("id") == s["id"]:
					live = true
			if live:
				continue
			if s.get("after") and not (q["done"] as Array).has(s["after"]):
				continue
			if wave < int(s["minWave"]):
				continue
			step = s
			break
		if not step.is_empty():
			var o := step.duplicate(true)
			o["story"] = true
			o["reward"] = {xp = 60}
			q["offers"][npc] = o
			continue
		if int(q["nextSide"].get(npc, 0)) > day:
			continue
		var job := DQuests.side_job(npc, gs, discovered)
		if not job.is_empty():
			q["seq"] = int(q["seq"]) + 1
			job["id"] = "side%d" % q["seq"]
			job["npc"] = npc
			q["offers"][npc] = job


static func accept_job(gs: Dictionary, npc: String) -> bool:
	var q := ensure_quests(gs)
	var job: Variant = q["offers"].get(npc)
	if not (job is Dictionary) or (q["active"] as Array).size() >= int(DQuests.MAX_ACTIVE):
		return false
	q["offers"].erase(npc)
	var a: Dictionary = (job as Dictionary).duplicate(true)
	a["npc"] = npc
	a["acceptedDay"] = gs["day"]
	q["active"].append(a)
	# The NPC tells you where to go: reveal the target on the map.
	if a.get("loc"):
		DCity.ensure_city(gs)["locs"][a["loc"]]["discovered"] = true
	return true


static func decline_job(gs: Dictionary, npc: String) -> void:
	var q := ensure_quests(gs)
	var job: Variant = q["offers"].get(npc)
	if not (job is Dictionary) or job.get("story", false):
		return
	q["offers"].erase(npc)
	q["nextSide"][npc] = (int(gs.get("day", 1)) if gs.get("day") else 1) + 1


## Active fetch / rescue jobs at a location, for the mission generator.
static func jobs_at(gs: Dictionary, loc_id: String) -> Array:
	var out := []
	for j: Dictionary in ensure_quests(gs)["active"]:
		if j.get("loc") == loc_id and (j.get("kind") == "fetch" or j.get("kind") == "rescue"):
			out.append({id = j["id"], kind = j["kind"], item = j.get("item"), person = j.get("person")})
	return out


## "+12 medicine, a weapon" (translated; tr = false: the English text
## stored in the journal).
static func reward_text(r: Variant, tr: bool = true) -> String:
	var parts := []
	if r is Dictionary:
		for k: String in r:
			var v: Variant = r[k]
			if not v or k == "xp" or k == "gear":
				continue
			parts.append("+%s %s" % [Sortie.num(v), I18n.t(k) if tr else k])
		if r.get("gear"):
			parts.append(I18n.t("a weapon") if tr else "a weapon")
	return ", ".join(parts)


static func gun_text(w: Variant, tr: bool = true) -> String:
	if w is String and DWeapons.WPN.has(w):
		var n: String = DWeapons.WPN[w]["name"]
		return " + " + (I18n.t(n) if tr else n)
	return ""


## Offer card reward line: fort upgrade or resources.
static func offer_reward(job: Dictionary) -> String:
	var u: Variant = job.get("unlock")
	if u is String and DQuests.FORT_UNLOCKS.has(u):
		return "🏗 %s — %s" % [I18n.t(DQuests.FORT_UNLOCKS[u]["name"]), I18n.t(DQuests.FORT_UNLOCKS[u]["desc"])]
	return reward_text(job.get("reward"))


static func log_title(e: Dictionary) -> String:
	return I18n.t(str(e.get("title", "")))


static func log_reward(e: Dictionary) -> String:
	if e.get("res"):
		return reward_text(e["res"]) + gun_text(e.get("gun"))
	return I18n.t(str(e.get("reward", "")))


static func unlock_name(k: Variant) -> Variant:
	if k is String and DQuests.FORT_UNLOCKS.has(k):
		return I18n.t(DQuests.FORT_UNLOCKS[k]["name"])
	return null


static func _grant(gs: Dictionary, job: Dictionary) -> Dictionary:
	var q := ensure_quests(gs)
	q["active"] = (q["active"] as Array).filter(func(j: Dictionary) -> bool: return j["id"] != job["id"])
	if not (q["done"] as Array).has(job["id"]):
		q["done"].append(job["id"])
	var r: Dictionary = job.get("reward", {}) if job.get("reward") is Dictionary else {}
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
	var xp := int(r.get("xp", 0)) if r.get("xp") else int(job.get("xp", 0))
	if xp:
		for s: Dictionary in gs["soldiers"]:
			if s["state"] != "dead":
				DProgression.add_xp(s, roundi(xp / 2.0))
	var unlock: Variant = job.get("unlock")
	if unlock:
		q["unlocks"][unlock] = true
		if unlock == "radio":
			# First thing the new radio picks up: the Compact's broadcast.
			var st: Variant = DCity.ensure_city(gs)["locs"].get("compound")
			if st is Dictionary:
				st["discovered"] = true
		if unlock == "cole":
			var alive := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead").size()
			if alive >= int(DDifficulty.BALANCE["maxActiveSoldiers"]):
				# Squad full: he waits on the bench (the reserve keeps no XP).
				gs["reserve"].append({name = "Cole", weapon = "ak", veteran = true, hp = 120, role = "gunner"})
			else:
				var cole := Ent.mk_soldier("Cole", "ak", 270, 120, 1, false, false, {veteran = true, role = "gunner"})
				cole["ammo"] = 0
				cole["level"] = 3
				cole["xp"] = 180
				cole["skillPts"] = 2
				gs["soldiers"].append(cole)
			if gs.get("usedNames") is Array and not (gs["usedNames"] as Array).has("Cole"):
				gs["usedNames"].append("Cole")
	var day := int(gs.get("day", 1)) if gs.get("day") else 1
	if not job.get("story", false):
		q["nextSide"][job["npc"]] = day + 1
	# Journal entry (newest first, capped): `reward` keeps the English
	# text; `res` / `gun` let log_reward rebuild it in the current language.
	q["log"].push_front({day = day, npc = job["npc"], title = job["title"], story = bool(job.get("story", false)),
		reward = reward_text(r, false) + gun_text(gun, false), res = r, gun = gun, unlock = unlock if unlock else null})
	if (q["log"] as Array).size() > 30:
		(q["log"] as Array).resize(30)
	var thanks: Array = DQuests.SIDE_THANKS.get(job["npc"], ["Good work out there."])
	var line: String = job["done"] if job.get("done") else thanks[Rng.pick(3) % thanks.size()]
	return {
		id = job["id"], npc = job["npc"], title = I18n.t(job["title"]),
		line = I18n.t(line), reward = reward_text(r) + gun_text(gun), unlock = unlock_name(unlock),
	}


## After a sortie: items / people brought back, places cleared.
static func complete_after_sortie(gs: Dictionary, m: Dictionary) -> Array:
	var q := ensure_quests(gs)
	var out := []
	if m.get("state") == "won":
		var got := {}
		var col: Dictionary = m.get("collected", {}) if m.get("collected") is Dictionary else {}
		for id: Variant in col.get("quests", []):
			got[id] = true
		for r: Dictionary in m.get("rescuables", []):
			if r.get("questId") and r.get("state") == "following" and float(r.get("hp", 0)) > 0 and float(r.get("x", 0)) < 420:
				got[r["questId"]] = true
		for j: Dictionary in (q["active"] as Array).duplicate():
			if got.has(j["id"]):
				out.append(_grant(gs, j))
	var city := DCity.ensure_city(gs)
	for j: Dictionary in (q["active"] as Array).duplicate():
		if j.get("kind") == "clear" and city["locs"].has(j["loc"]) and float(city["locs"][j["loc"]]["infest"]) < float(j["below"]):
			out.append(_grant(gs, j))
	return out


static func can_deliver(gs: Dictionary, job: Dictionary) -> bool:
	if job.get("kind") != "deliver":
		return false
	for k: String in job["need"]:
		if float(gs["resources"].get(k, 0)) < float(job["need"][k]):
			return false
	return true


static func deliver_job(gs: Dictionary, id: String) -> Dictionary:
	var q := ensure_quests(gs)
	var job := {}
	for j: Dictionary in q["active"]:
		if j["id"] == id:
			job = j
	if job.is_empty() or not can_deliver(gs, job):
		return {}
	for k: String in job["need"]:
		gs["resources"][k] = int(gs["resources"][k]) - int(job["need"][k])
	return _grant(gs, job)
