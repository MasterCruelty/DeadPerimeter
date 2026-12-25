class_name Objectives
## Sortie objectives, live (port of src/update/objectives.js): what the
## squad is out there for (primary), the jobs from the fort tied to this
## place, and the optional side objective (mission_extras.gd). Each entry
## carries a state ('active' | 'done' | 'failed') and, when it helps, a
## short counter. Drawn by MissionHud; tick_objectives pops a toast when
## one completes or fails mid-sortie.
##
## Rooms swap the street's world fields out (rooms.gd), so the side
## objective, the garrison and the job people are read from the street
## even while the party is inside.


static func street_of(m: Dictionary) -> Dictionary:
	return m["room"]["street"] if m.get("room") != null else m


static func garrison_of(m: Dictionary) -> Dictionary:
	var troops: Array = []
	var hs: Variant = street_of(m).get("humans")
	for h: Dictionary in hs if hs is Array else []:
		if h.get("compact", false):
			troops.append(h)
	var down := 0
	var voss := false
	for h: Dictionary in troops:
		if h["state"] == "dead" or float(h["hp"]) <= 0:
			down += 1
			if h.get("colonel", false):
				voss = true
	var need := ceili(troops.size() * 0.8)
	return {down = down, total = troops.size(), need = need, voss = voss, done = voss or (need > 0 and down >= need)}


## Infestation the place will have after this sortie (same formula as
## AfterSortie.apply_city_visit), for "clear the place" jobs.
static func _infest_after(m: Dictionary) -> float:
	var st := street_of(m)
	var worlds: Array = [st]
	for d: Dictionary in st.get("rdoors", []) if st.get("rdoors") is Array else []:
		if d.get("world") is Dictionary:
			worlds.append(d["world"])
	var n := 0
	for w: Dictionary in worlds:
		n += (w.get("zombies", []) as Array).size() if w.get("zombies") is Array else 0
	var z_total := maxi(1, n)
	return maxf(0.1, Sortie.f(m["dest"], "infest") - 0.45 * minf(1.0, float(m.get("killedCount", 0)) / z_total))


const SIDE_TEXT := {cache = "Crack the military cache", nest = "Burn the nest", sos = "Answer the SOS", drop = "Reach the supply crate"}


static func mission_objectives(m: Dictionary, now: float) -> Array:
	var out: Array = []
	var won: bool = m["state"] == "won"
	var over: bool = m["state"] != "active"
	var st := street_of(m)
	var prim := func(id: String, text: String, ok: bool, count: Variant = null) -> void:
		out.append({id = id, text = text, count = count, state = "done" if ok else ("failed" if over and not won else "active")})

	# Vaccine vial: secured in the hospital, kept on the rooftop.
	var vial := func() -> void:
		var held: bool = m.get("_vaccineCollected", false) and not m.get("_vaccineDropped", false)
		if m.get("_vaccineDropped", false):
			prim.call("vial", I18n.t("Recover the dropped vial"), false)
		elif int(m.get("_vaccineIndex", -1)) == 1:
			prim.call("vial", I18n.t("Secure the vaccine sample"), held)
		else:
			prim.call("vial", I18n.t("Keep the vial safe"), held and won)

	if m["objective"] == "defend":
		var text: String
		var count: Variant = null
		if m.get("extraction") != null:
			text = I18n.t("Board the extraction")
		elif m.get("defendStartedAt"):
			text = I18n.t("Hold the rooftop for the chopper") if m.get("_vaccineCampaign", false) else I18n.t("Hold the flag")
			count = "%ds" % maxi(0, ceili((float(m["defendDuration"]) - (now - float(m["defendStartedAt"]))) / 1000.0))
		else:
			text = I18n.t("Reach the defend flag")
		prim.call("main", text, won, count)
		if m.get("_vaccineCampaign", false) and m.get("_vaccineCollected", false):
			vial.call()
	elif m["objective"] == "explore":
		if m.get("compactAssault", false):
			var g := garrison_of(m)
			prim.call("garrison", I18n.t("Kill Col. Voss or most of the garrison"), g["done"], I18n.t("VOSS DOWN") if g["voss"] else "%d/%d" % [g["down"], g["need"]])
			prim.call("main", I18n.t("Get back to the van"), won)
		else:
			prim.call("main", I18n.t("Search the area · back to the van"), won)
	else:
		if int(m.get("_vaccineIndex", -1)) == 1:
			vial.call()
		var need := Mission.goal_need(m)
		prim.call("main", I18n.t("Break through to the end of Highway 17") if int(m.get("_vaccineIndex", -1)) == 0 else I18n.t("Reach the exit"), won,
			"%d/%d" % [mini(int(m["killedCount"]), need), need] if need > 0 else null)

	var bombs: Variant = MissionExtras.strike_left(m)
	if bombs != null:
		out.append({id = "strike", side = true, text = I18n.t("Be out before the bombs"), count = "%ds" % int(bombs) if int(bombs) > 0 and not over else null,
			state = ("done" if won else "failed") if over else "failed" if int(bombs) <= 0 else "active", clear = true})

	# Jobs from the fort at this place.
	var dest: Dictionary = m["dest"]
	for q: Dictionary in dest.get("quests", []) if dest.get("quests") is Array else []:
		var text := ""
		var state := "active"
		var count: Variant = null
		if q["kind"] == "fetch":
			text = I18n.t("Recover the {item}", {item = I18n.t(q["item"])})
			if (m["collected"].get("quests", []) as Array).has(q["id"]):
				state = "done"
		elif q["kind"] == "rescue":
			text = I18n.t("Bring {person} home", {person = I18n.t(q["person"])})
			var pool: Array = (st.get("rescuables", []) as Array).duplicate()
			if m.get("room") != null:
				pool.append_array(m.get("rescuables", []))
			var r: Variant = null
			for x: Dictionary in pool:
				if x.get("questId") == q["id"]:
					r = x
					break
			if r != null and (float(r["hp"]) <= 0 or r["state"] == "dead"):
				state = "failed"
			elif r != null and r["state"] == "following":
				state = "done"
		elif q["kind"] == "clear" and (q.get("below") is float or q.get("below") is int) and (dest.get("infest") is float or dest.get("infest") is int):
			var now_ := _infest_after(m)
			text = I18n.t("Clear the place")
			count = "%d%% / <%d%%" % [roundi(now_ * 100), roundi(float(q["below"]) * 100)]
			if now_ < float(q["below"]):
				state = "done"
		else:
			continue
		if state == "active" and over and not won:
			state = "failed"
		# Items and people only count once they reach the van.
		if state == "done" and q["kind"] != "clear" and over and not won:
			state = "failed"
		out.append({id = "job:%s" % str(q["id"]), job = true, clear = q["kind"] == "clear", text = text, count = count, state = state})

	var sd: Variant = st.get("side")
	if sd is Dictionary and SIDE_TEXT.has(sd["type"]):
		var count: Variant = null
		if sd["state"] == "active":
			if sd["type"] == "cache":
				count = "%d%%" % roundi(float(sd["progress"]) * 100)
			elif sd["type"] == "nest":
				count = "%d%%" % maxi(0, roundi((float(sd["hp"]) / float(sd["maxHp"])) * 100))
			else:
				# The street clock stands still while the party is in a room.
				var at: float = float(m["room"]["enteredAt"]) if m.get("room") != null else now
				var started: float = float(m["startedAt"]) if m.get("startedAt") else at
				count = "%ds" % maxi(0, ceili((float(sd["timeLimit"]) - (at - started)) / 1000.0))
		out.append({id = "side", side = true, text = I18n.t(SIDE_TEXT[sd["type"]]), count = count,
			state = "done" if sd["state"] == "done" else "failed" if sd["state"] == "failed" else "active"})
	return out


## Toast on completion / failure while the sortie is still running.
static func tick_objectives(m: Dictionary, now: float) -> void:
	if m["state"] != "active":
		return
	if not (m.get("_objSeen") is Dictionary):
		m["_objSeen"] = {}
	var seen: Dictionary = m["_objSeen"]
	for o: Dictionary in mission_objectives(m, now):
		var was: Variant = seen.get(o["id"])
		seen[o["id"]] = o["state"]
		# A clear job's estimate moves with every kill and every new pack:
		# no toast for it.
		if was == null or was == o["state"] or o["state"] == "active" or o.get("clear", false):
			continue
		var side: bool = o.get("side", false)
		m["objToast"] = {
			title = (I18n.t("SIDE OBJECTIVE FAILED") if side else I18n.t("OBJECTIVE FAILED")) if o["state"] == "failed"
				else (I18n.t("SIDE OBJECTIVE COMPLETE") if side else I18n.t("OBJECTIVE COMPLETE")),
			text = o["text"], ok = o["state"] == "done", at = now,
		}
		if o["state"] == "done":
			m["soundQ"].append({t = "pickup", x = m["soldier"]["x"]})
