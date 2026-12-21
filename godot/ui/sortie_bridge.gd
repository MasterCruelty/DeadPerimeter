class_name SortieBridge
## The one door from the expedition screen into a sortie.
##
## When the sortie screen exists (class SortieScreen, ui/sortie_screen.gd)
## it gets everything React's playMission had: SortieScreen.start(gs,
## party_ids, dest_id, mags_per_soldier, opts) returns the screen
## (Control) and the screen emits finished(result) with what
## finalizeMission produced (outcome, reward, report, record, quests,
## discovered, compact, recruit…). The sortie screen does the stash side
## of playMission itself (it may call Command.launch_sortie) and the
## finalize side (DCity.apply_city_visit, Faction.assault_outcome,
## Quests.complete_after_sortie, Report.submit_record, save).
##
## Until it exists, start() plays a stand-in: the launch costs as in
## React (Command.launch_sortie), a quiet sortie that brings the party
## home with a share of the place's loot, the city / quest / record
## bookkeeping of finalizeMission, a save; and hands the result back on
## the next frame, so the screen flow is complete and testable.

const SCREEN_CLASS := "SortieScreen"

## The stand-in hands its result back on the next frame; tests set this
## to false to get it at once.
static var defer: bool = true


static func screen_script() -> GDScript:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] == SCREEN_CLASS:
			return load(c["path"])
	return null


static func available() -> bool:
	return screen_script() != null


## Starts the sortie. on_screen(Control) is called with the sortie screen
## to show (none for the stand-in); on_done(result) when it is over.
## Returns false when the sortie can't leave.
static func start(gs: Dictionary, idxs: Array, dest: Dictionary, mags: int, on_screen: Callable, on_done: Callable) -> bool:
	var scr := screen_script()
	var party_ids := []
	for i: int in idxs:
		if i >= 0 and i < (gs["soldiers"] as Array).size():
			party_ids.append(gs["soldiers"][i]["id"])
	var opts := {assault = bool(dest.get("faction", false)), dest = dest, quests = dest.get("quests", [])}
	if scr != null:
		var node: Variant = null
		var is_static := false
		for m: Dictionary in scr.get_script_method_list():
			if m["name"] == "start" and int(m["flags"]) & METHOD_FLAG_STATIC:
				is_static = true
		if is_static:
			node = scr.call("start", gs, party_ids, dest.get("locId", ""), mags, opts)
		else:
			node = scr.new()
			(node as Object).call("start", gs, party_ids, dest.get("locId", ""), mags, opts)
		if not (node is Control):
			return false
		(node as Control).connect("finished", func(result: Variant) -> void: on_done.call(result))
		on_screen.call(node)
		return true
	var res := fake_result(gs, idxs, dest, mags)
	if res.is_empty():
		return false
	_later(func() -> void: on_done.call(res))
	return true


## The stand-in sortie: playMission's launch, then finalizeMission's
## bookkeeping on a quiet run. {} when the launch is refused.
static func fake_result(gs: Dictionary, idxs: Array, dest: Dictionary, mags: int) -> Dictionary:
	var party := Command.launch_sortie(gs, idxs, dest, mags)
	if party.is_empty():
		return {}
	var r: Dictionary = gs["resources"]
	var reward := {}
	var level_ups := []
	var returned := 0
	var kills := 0
	var shots := 0
	var hits := 0
	for s: Dictionary in party:
		var k := 3 + Rng.pick(6)
		kills += k
		shots += k * 3
		hits += k * 2
		s["ammo"] = maxi(0, int(s["ammo"]) - k * 2)
		if DProgression.add_xp(s, k * 5 + 20):
			level_ups.append(I18n.t("{name} → Lv {lv}", {name = s["name"], lv = s["level"]}))
		var spare := maxi(0, int(s.get("_sortieMags", 1)) - 1) * int(s["maxAmmo"]) / 2
		if spare > 0:
			var key := DWeapons.ammo_pool(s["weapon"])
			r[key] = mini(99 if key == "sniperAmmo" else 999, int(r.get(key, 0)) + spare)
			returned += spare
		s.erase("_sortieMags")
		s["onExpedition"] = false
	if returned > 0:
		reward["returnedAmmo"] = returned
	if level_ups.size():
		reward["levelUps"] = level_ups
	var loot_left := float(dest.get("lootLeft", 1.0))
	var caps := {ammo = 999, medicine = 999, food = 999, materials = 999, sniperAmmo = 99, turretAmmo = 999}
	for t: String in dest.get("loot", []):
		if not caps.has(t):
			continue
		var n := maxi(1, roundi(DRewards.box_value(t, int(gs["wave"])) * loot_left))
		r[t] = mini(int(caps[t]), int(r.get(t, 0)) + n)
		reward[t] = int(reward.get(t, 0)) + n
	gs["kills"] = int(gs.get("kills", 0)) + kills
	gs["score"] = int(gs.get("score", 0)) + kills * 10 + 50
	var pickups := []
	for i in 6:
		pickups.append({type = "food", collected = i < 4})
	var zombies := []
	for i in kills + 6:
		zombies.append({})
	var m := {state = "won", dest = dest, killedCount = kills, zombies = zombies, pickups = pickups, obstacles = [], collected = {quests = []}, rescuables = []}
	var result := {
		soldierName = party[0]["name"], soldierNames = party.map(func(s: Dictionary) -> String: return s["name"]),
		kiaNames = [], destName = dest["name"], outcome = "success", reward = reward, recruit = null, dmgTaken = 0,
	}
	result["discovered"] = DCity.apply_city_visit(gs, m)
	result["compact"] = Faction.assault_outcome(gs, m)
	result["quests"] = Quests.complete_after_sortie(gs, m)
	var acc := hits / float(maxi(1, shots))
	var pts := 50 + minf(30, acc * 60) + 8 + 10
	var rep := {kind = "sortie", won = true, pts = roundi(pts), grade = Report.grade_of(pts), score = maxi(0, roundi(pts * 10)),
		time = 240000.0, par = 300000.0, shots = shots, hits = hits, acc = acc, kills = kills, dmg = 0, lost = 0,
		party = party.size(), side = null, jobs = 0, loot = 0}
	for k: String in reward:
		if caps.has(k):
			rep["loot"] = int(rep["loot"]) + int(reward[k])
	result["report"] = rep
	var key: String = "compact" if dest.get("faction", false) else "loc:" + str(dest.get("locId", ""))
	result["record"] = Report.submit_record(key, rep)
	Game.save_game()
	return result


# ── The finale (vaccine campaign) ──────────────────────────────────

const FINALE_CLASS := "FinaleScreen"


## DEPLOY — MOVE OUT on the briefing. With class FinaleScreen
## (FinaleScreen.start(gs) -> Control emitting finished(result), result
## as finishVaccineCampaign + report = campaignReport) the campaign is
## played; until then a stand-in result: everyone makes it, the vial is
## delivered (gold), no report. on_done(result, party).
static func start_finale(gs: Dictionary, on_screen: Callable, on_done: Callable) -> void:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] == FINALE_CLASS:
			var scr: GDScript = load(c["path"])
			var node: Variant = scr.call("start", gs)
			if node is Control:
				(node as Control).connect("finished", func(result: Variant) -> void: on_done.call(result))
				on_screen.call(node)
				return
	var alive := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")
	var res := {tier = "gold", survivors = alive.size() + (gs.get("reserve", []) as Array).size(), scenariosCleared = 3, vaccineDelivered = true, retries = 0}
	_later(func() -> void: on_done.call(res))


static func _later(f: Callable) -> void:
	if defer:
		f.call_deferred()
	else:
		f.call()
