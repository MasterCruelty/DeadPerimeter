class_name SortieReport
## After-action report of a sortie and of the finale (the sortie and
## campaign parts of src/expedition/report.js; grades and the records
## store are Report's).
##
## Grades come from points (S ≥ 100, A ≥ 80, B ≥ 60, C below):
##   sortie    50 + lead accuracy × 60 (max 30, i.e. one hit in two across the
##             depth band; 15 if the lead never fired)
##             + side objective (+15 done, −5 failed, +8 when there is none or it was left alone)
##             + 8 per job finished here, −20 if the main goal was missed
##               (Compact still standing, vaccine vial lost)
##             + 10 under par time − 15 per soldier lost
##             − share of the party's HP lost × 40 (max 20)
##             A sortie that ends in a wipe is always C.
##   campaign  mean of the three finale acts (an act never reached counts
##             0, a lost one at most 59) + 10 vaccine delivered / −20 lost
##             − 10 per retry
## Score = points × 10; records keep the best score per city place, the
## Compact assault and the finale.


# ── Sortie tracking (mission.gd) ───────────────────────────────────
# Accuracy counts the player-controlled lead only (whoever holds point
# when the shot is fired): followers are AI and would only blur it.

static func start_sortie_stats(m: Dictionary) -> Dictionary:
	var hp := {}
	var party: Array = [m["soldier"]]
	party.append_array(m.get("followers", []))
	for p: Variant in party:
		if p is Dictionary:
			hp[p["id"]] = p["hp"]
	return {shots = 0, hits = 0, hp = hp}


static func track_shot(m: Dictionary, b: Dictionary) -> void:
	if b.has("_lead") or not (b.get("src") is Dictionary):
		return
	b["_lead"] = is_same(b["src"], m["soldier"])
	if b["_lead"] and m.get("stats") is Dictionary:
		m["stats"]["shots"] = int(m["stats"]["shots"]) + 1


static func track_hit(m: Dictionary, b: Dictionary) -> void:
	if b.get("_lead", false) and m.get("stats") is Dictionary:
		m["stats"]["hits"] = int(m["stats"]["hits"]) + 1


## Par time: walking the map at the lead's pace (150 px/s) plus room to
## fight, search and hold.
static func _sortie_par(m: Dictionary) -> float:
	var st := Objectives.street_of(m)
	var walk := (Sortie.f(st, "W", 1900.0) / 150.0) * 1000.0
	if m["objective"] == "defend":
		return Sortie.f(m, "defendDuration", 60000.0) + walk * 1.5 + 25000
	if m["objective"] == "explore":
		var nd: int = (st["rdoors"] as Array).size() if st.get("rdoors") is Array else 0
		return walk * 4.8 + 45000 + nd * 12000 + (60000.0 if m.get("compactAssault", false) else 0.0)
	return walk * 3.3 + 20000


static func _loot_units(c: Dictionary) -> int:
	var n := 0
	for k: String in c:
		var v: Variant = c[k]
		if (v is int or v is float) and k != "rescuedCivs":
			n += int(v)
	return n


## Built once the sortie is over (m is frozen from then on), so the
## end-of-sortie overlay and the result panel read the same numbers.
static func sortie_report(m: Dictionary) -> Dictionary:
	if m.get("_report") is Dictionary:
		return m["_report"]
	var st: Dictionary = m["stats"] if m.get("stats") is Dictionary else {shots = 0, hits = 0, hp = {}}
	var party: Array = []
	for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
		if p is Dictionary:
			party.append(p)
	var lost := 0
	var pool := 0.0
	var dmg := 0.0
	var hp0: Dictionary = st["hp"]
	for p: Dictionary in party:
		if float(p["hp"]) <= 0 or p["state"] == "dead":
			lost += 1
		var start := float(hp0[p["id"]]) if hp0.get(p["id"]) != null else Sortie.f(p, "maxHp", 100.0)
		pool += start
		dmg += maxf(0.0, start - maxf(0.0, float(p["hp"])))
	if pool == 0:
		pool = 1.0
	dmg = Js.rnd(dmg)
	var time := maxf(0.0, Sortie.f(m, "endedAt") - Sortie.f(m, "startedAt"))
	var par := _sortie_par(m)
	var objs := Objectives.mission_objectives(m, Sortie.f(m, "endedAt"))
	var side: Variant = null
	var jobs_done := 0
	var main_missed := false
	for o: Dictionary in objs:
		if o["id"] == "strike":
			pass
		elif o.get("side", false):
			if side == null:
				side = o
		elif o.get("job", false):
			if o["state"] == "done":
				jobs_done += 1
		elif o["state"] != "done":
			main_missed = true
	var won: bool = m["state"] == "won"
	var shots := int(st["shots"])
	var hits := int(st["hits"])
	var acc: Variant = float(hits) / shots if shots > 0 else null
	var pts := 50.0 \
		+ (15.0 if acc == null else minf(30.0, float(acc) * 60)) \
		+ ((15.0 if side["state"] == "done" else -5.0 if side["state"] == "failed" else 8.0) if side != null else 8.0) \
		+ 8.0 * jobs_done \
		+ (-20.0 if won and main_missed else 0.0) \
		+ (10.0 if won and time <= par else 0.0) \
		+ minf(10.0, 2.0 * int(m.get("quiet", 0))) \
		- 15.0 * lost \
		- minf(20.0, (dmg / pool) * 40)
	var c: Dictionary = m.get("collected", {})
	var rep := {
		kind = "sortie", won = won, pts = int(Js.rnd(pts)), grade = Report.grade_of(pts) if won else "C",
		score = maxi(0, int(Js.rnd(pts * 10))),
		time = time, par = par, shots = shots, hits = hits, acc = acc,
		kills = int(m.get("killedCount", 0)), dmg = int(dmg), lost = lost, party = party.size(),
		side = side["state"] if side != null else null, jobs = jobs_done, quiet = int(m.get("quiet", 0)),
		# Loot brought home: resource units + weapons (a wipe brings nothing).
		loot = _loot_units(c) + ((c["gear"] as Array).size() if c.get("gear") is Array else 0) if won else 0,
	}
	m["_report"] = rep
	return rep


## Records key of a sortie: a city place, the Compact assault, or none
## (the finale keeps its own).
static func record_key(m: Dictionary) -> String:
	if m.get("_vaccineCampaign", false):
		return ""
	if m.get("compactAssault", false):
		return "compact"
	var d: Variant = m.get("dest")
	return "loc:" + str(d["locId"]) if d is Dictionary and d.get("locId") else ""


# ── Vaccine finale (three acts) ────────────────────────────────────

static func record_act(campaign: Dictionary, m: Dictionary) -> void:
	if not campaign.get("acts") is Array:
		campaign["acts"] = []
	var acts: Array = campaign["acts"]
	var i := int(m["_vaccineIndex"]) if m.get("_vaccineIndex") != null else int(campaign.get("currentIndex", 0))
	while acts.size() <= i:
		acts.append(null)
	acts[i] = sortie_report(m)


static func campaign_report(campaign: Dictionary, result: Dictionary) -> Dictionary:
	var acts: Array = []
	var src: Array = campaign.get("acts", []) if campaign.get("acts") is Array else []
	for i in 3:
		acts.append(src[i] if i < src.size() else null)
	var act_pts := 0.0
	for a: Variant in acts:
		act_pts += 0.0 if a == null else float(a["pts"]) if a["won"] else minf(59.0, float(a["pts"]))
	var retries: int = int(result["retries"]) if result.get("retries") != null else int(campaign.get("retries", 0))
	var delivered: bool = result.get("vaccineDelivered", false)
	var pts := act_pts / 3.0 + (10.0 if delivered else -20.0) - 10.0 * retries
	var done: Array = acts.filter(func(a: Variant) -> bool: return a != null)
	var sum := func(k: String) -> float:
		var n := 0.0
		for a: Dictionary in done:
			n += float(a[k])
		return n
	var rep := {
		kind = "campaign", won = delivered, pts = int(Js.rnd(pts)), grade = Report.grade_of(pts),
		score = maxi(0, int(Js.rnd(pts * 10))),
		acts = acts.map(func(a: Variant) -> String: return a["grade"] if a != null else "—"), retries = retries, delivered = delivered,
		time = sum.call("time"), kills = int(sum.call("kills")), dmg = int(sum.call("dmg")), lost = int(sum.call("lost")),
		shots = int(sum.call("shots")), hits = int(sum.call("hits")),
	}
	rep["acc"] = float(rep["hits"]) / float(rep["shots"]) if int(rep["shots"]) > 0 else null
	rep["record"] = Report.submit_record("vaccine", rep)
	return rep


## Display rows [label, value], translated at call time (reportRows).
static func report_rows(r: Dictionary) -> Array:
	var pct := "—" if r.get("acc") == null else "%d%%" % roundi(float(r["acc"]) * 100)
	if r["kind"] == "wave":
		return Report.wave_rows(r)
	if r["kind"] == "campaign":
		return [
			[I18n.t("Acts"), " · ".join(PackedStringArray(r["acts"]))],
			[I18n.t("Time"), Report.fmt_time(r["time"])],
			[I18n.t("Kills"), str(r["kills"])],
			[I18n.t("Accuracy"), pct],
			[I18n.t("Damage taken"), str(r["dmg"])],
			[I18n.t("Soldiers lost"), str(r["lost"])],
			[I18n.t("Retries"), str(r["retries"])],
			[I18n.t("Score"), str(r["score"])],
		]
	var side_txt := {done = "✔", failed = "✖", active = "—"}
	var rows := [
		[I18n.t("Time"), "%s / %s" % [Report.fmt_time(r["time"]), Report.fmt_time(r["par"])]],
		[I18n.t("Kills"), str(r["kills"])],
		[I18n.t("Accuracy"), "%s (%d/%d)" % [pct, r["hits"], r["shots"]] if int(r["shots"]) > 0 else pct],
		[I18n.t("Damage taken"), str(r["dmg"])],
		[I18n.t("Soldiers lost"), "%d/%d" % [r["lost"], r["party"]]],
		[I18n.t("Side objective"), side_txt[r["side"]] if r.get("side") != null else "—"],
	]
	if int(r.get("quiet", 0)) > 0:
		rows.append([I18n.t("Silent kills"), str(r["quiet"])])
	if int(r.get("jobs", 0)) > 0:
		rows.append([I18n.t("Jobs done"), str(r["jobs"])])
	rows.append([I18n.t("Loot home"), str(r["loot"]) if int(r["loot"]) > 0 else "—"])
	rows.append([I18n.t("Score"), str(r["score"])])
	return rows
