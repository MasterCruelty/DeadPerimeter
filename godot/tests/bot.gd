extends RefCounted
## A scripted player for whole-run tests (test_campaign.gd and
## tools/campaign.gd): it decides on the state dictionaries only, with the
## React field names, so the reference run could play the
## React modules with the same policy and the two economies compare.
##
## style: party (soldiers per sortie), sorties (0 = never goes out),
## deep (how far down the street, 0..1), bail (goes home below this lead
## HP share), rooms (enters doors), trade (buys from the Compact),
## assault (attacks the compound from this wave), jobs, keep_civs
## (moves civilians into the reserve for the evac), wait (does not leave
## the rescued behind; the React twin has no such style), lanes (answers
## threats lane by lane in the siege), repair (wall share to repair to).

const STYLES := {
	careful = {party = 4, sorties = 9, deep = 0.75, bail = 0.45, rooms = true, trade = true, assault = 0, jobs = true, keep_civs = true, lanes = true, repair = 1.0},
	reckless = {party = 3, sorties = 9, deep = 1.0, bail = 0.0, rooms = true, trade = false, assault = 8, jobs = true, keep_civs = false, lanes = true, repair = 0.6, heat = 5},
	homebody = {party = 0, sorties = 0, deep = 0.0, bail = 1.0, rooms = false, trade = true, assault = 0, jobs = true, keep_civs = false, lanes = true, repair = 1.0, fort = true},
	shepherd = {party = 5, sorties = 9, deep = 0.9, bail = 0.5, rooms = false, trade = false, assault = 20, jobs = true, keep_civs = true, lanes = true, repair = 1.0},
	escort = {party = 5, sorties = 9, deep = 0.9, bail = 0.3, rooms = false, trade = false, assault = 26, jobs = true, keep_civs = true, lanes = true, repair = 1.0, wait = true},
	# Runs the days well, but at the wall it only watches.
	handsoff = {party = 4, sorties = 9, deep = 0.75, bail = 0.45, rooms = true, trade = true, assault = 0, jobs = true, keep_civs = true, lanes = false, repair = 1.0},
	# A man at the keys and not a machine: looks at the wall every four
	# seconds.
	steady = {party = 4, sorties = 9, deep = 0.75, bail = 0.45, rooms = true, trade = true, assault = 0, jobs = true, keep_civs = true, lanes = true, repair = 1.0, react = 4},
	idle = {party = 0, sorties = 0, deep = 0.0, bail = 1.0, rooms = false, trade = false, assault = 0, jobs = false, keep_civs = false, lanes = false, repair = 0.0},
}

var style: Dictionary
var _home: bool = false
var _ticks: int = 0
var _mission: Variant = null
var _stuck_x: float = 0.0
var _stuck_t: float = 0.0
var _shun: Array = []
var _goal_t: float = 0.0
var _goal_key: String = ""


func _init(style_name: String) -> void:
	style = STYLES[style_name]


# ── Siege ──────────────────────────────────────────────────────────

## Once a second: each ground soldier to the lane of one of the nearest
## threats (the nearest threat first), all at the wall.
func siege(gs: Dictionary) -> void:
	_ticks += 1
	if not style["lanes"] or _ticks % int(style.get("react", 1)) != 0:
		return
	var foes: Array = (gs["humans"] if gs["isHumanWave"] else gs["zombies"]).filter(func(z: Dictionary) -> bool: return z["state"] != "dead" and not Threats.climbing(z))
	Threats.send_all(gs)
	if foes.is_empty():
		return
	foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["x"]) < float(b["x"]))
	var lanes: Array = []
	for z: Dictionary in foes:
		if not lanes.has(int(z["lane"])):
			lanes.append(int(z["lane"]))
	# Smoke once a few gunmen have the range.
	if foes.filter(func(z: Dictionary) -> bool: return z["type"] in ["gunman", "spitter"] and z["state"] == "attack").size() >= 3:
		Siege.throw_smoke(gs)
	Roles.use(gs, Roles.siege_pick(gs))
	var boss: Variant = gs.get("boss")
	if boss is Dictionary and boss["state"] != "dead" and gs.get("focusId") == null and float(boss["x"]) < World.WX + 700:
		SquadOrders.set_focus(gs, boss)
	if gs.get("focusId") == null:
		for z: Dictionary in foes:
			if z["type"] == "bomber" and float(z["x"]) > World.WX + 280 and float(z["x"]) < World.WX + 620:
				SquadOrders.set_focus(gs, z)
				break
	var i := 0
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead" or s["onRoof"] or s["onExpedition"] or s["state"] == "reload" or s.has("patch"):
			continue
		var lane: int = lanes[i % lanes.size()]
		if int(s["lane"]) != lane:
			s["lane"] = lane
			s["destX"] = 224.0 + i * 22
			s["state"] = "walk"
		i += 1


# ── Command center ─────────────────────────────────────────────────

## The day's actions as [handler, args...] rows; each is a click.
func manage(gs: Dictionary) -> void:
	var r: Dictionary = gs["resources"]
	var sols: Array = gs["soldiers"]
	for i in sols.size():
		for sk: String in ["aim", "tough", "reload"]:
			while sols[i]["state"] != "dead" and int(sols[i].get("skillPts", 0)) > 0 and Command.learn_skill(gs, i, sk):
				pass
	for i in sols.size():
		while sols[i]["state"] != "dead" and float(sols[i]["hp"]) < 0.7 * float(sols[i]["maxHp"]) and Command.heal_soldier(gs, i):
			pass
	while float(gs["baseHp"]) < float(style["repair"]) * float(gs["baseMaxHp"]) - 10 and Command.repair_wall(gs):
		pass
	if not DayEvents.today(gs).is_empty() and not gs["dayEvent"].has("done"):
		for i in (DayEvents.today(gs)["choices"] as Array).size():
			if DayEvents.choose(gs, i):
				break
	if style["repair"] == 0.0:
		return
	if int(r["materials"]) >= 45:
		Command.build_workbench(gs)
	if int(r["materials"]) >= 70:
		Command.build_research_lab(gs)
	for id: String in ["improvedMags", "fieldMedicine"] + (["reinforcedWalls", "autoloaders", "trappers", "masons"] if style.get("fort", false) else ["combatDrills", "reloadDrills", "apRounds", "marksmanship"]):
		if Command.start_research(gs, id):
			break
	# Room for more first, then rounds: a big wave eats some hundreds.
	if int(gs["wave"]) >= 8:
		Command.upgrade_fort(gs, "stores")
	while int(r["ammo"]) < mini(DStores.cap(gs, "ammo") - 40, 120 + 22 * int(gs["wave"])) and int(r["materials"]) >= 12 and Command.craft(gs, "rifleMag"):
		pass
	_fortify(gs)
	while int(r["ammo"]) < 220 and int(r["materials"]) >= 12 and Command.craft(gs, "rifleMag"):
		pass
	if Command.alive_count(gs) < 7:
		Command.recruit(gs)
	if style["keep_civs"]:
		for i in range(sols.size() - 1, -1, -1):
			if sols[i].get("civilian", false) and not sols[i].get("volunteer", false) and Command.alive_count(gs) > 5:
				Command.bench_soldier(gs, i)
	if style["jobs"] and int(gs["wave"]) >= 2:
		Quests.ensure_quests(gs)
		Quests.refresh_offers(gs)
		for npc: String in ["reyes", "hale", "jun"]:
			Quests.accept_job(gs, npc)
		for j: Dictionary in (gs["quests"]["active"] as Array).duplicate():
			if j["kind"] == "deliver" and Quests.can_deliver(gs, j):
				Quests.deliver_job(gs, j["id"])
	if style["trade"] and DCity.ensure_city(gs)["locs"]["compound"]["discovered"] and Faction.ensure_compact(gs)["status"] == "neutral" and int(r["food"]) > 90:
		Faction.buy(gs, "ammo")


## Two barricades ahead of the line, then guns on the wall, fed from the
## bench: what the FORT panel offers, with some materials kept aside.
func _fortify(gs: Dictionary) -> void:
	var r: Dictionary = gs["resources"]
	while (gs["barricades"] as Array).size() < 2 and int(r["materials"]) >= 30:
		r["materials"] = int(r["materials"]) - 15
		gs["barricades"].append(Ent.mk_barricade(480.0 + 40.0 * (gs["barricades"] as Array).size()))
	for k: String in ["wire", "mine", "spikes", "mine"]:
		if int(r["materials"]) >= 45 and int(r["ammo"]) >= 200:
			Traps.lay(gs, k, {wire = 540.0, mine = 610.0, spikes = 575.0}[k] + 24.0 * Traps.count(gs, k))
	while SiegeScreen.can_build(gs, "turret") and int(r["materials"]) >= 60:
		r["materials"] = int(r["materials"]) - DQuests.turret_materials(gs)
		r["turretAmmo"] = int(r["turretAmmo"]) - int(DDifficulty.BALANCE["turretCostAmmo"])
		gs["turrets"].append(Ent.mk_turret((gs["turrets"] as Array).size(), World.WX + 60.0 + 30.0 * (gs["turrets"] as Array).size()))
	while (gs["turrets"] as Array).size() > 0 and int(r["turretAmmo"]) < 150 and int(r["materials"]) >= 40 and Command.craft(gs, "turretBelt"):
		pass
	while (gs["turrets"] as Array).size() > 0 and int(r["turretAmmo"]) < 300 and int(r["ammo"]) >= 700 and Command.craft(gs, "relink"):
		pass
	while int(r.get("smoke", 0)) < 2 and int(r["materials"]) >= 40 and Command.craft(gs, "smokeCan"):
		pass
	while int(r["sniperAmmo"]) < 20 and int(r["materials"]) >= 50 and Command.craft(gs, "sniperBox"):
		pass
	# Upgrades with what is left over a working reserve.
	for id: String in DPrep.ITEMS:
		if id != "crates" or int(r["ammo"]) >= 1100:
			Prep.buy(gs, id)
	for id: String in ["stores", "wall", "guns", "turret", "infirmary"]:
		var n := Command.next_fort_upgrade(gs, id)
		if n.is_empty():
			continue
		var keep := {materials = 40, ammo = 200, food = 80, medicine = 20, turretAmmo = 40}
		if (n["cost"] as Dictionary).keys().all(func(k: String) -> bool: return int(r[k]) >= int(n["cost"][k]) + int(keep[k])):
			Command.upgrade_fort(gs, id)


## Party (soldier indices) for the next sortie, [] to stay home.
func pick_party(gs: Dictionary) -> Array:
	if int(style["party"]) == 0 or Quests.sorties_left_today(gs) <= 0:
		return []
	var able: Array = []
	var sols: Array = gs["soldiers"]
	for i in sols.size():
		var s: Dictionary = sols[i]
		if s["state"] != "dead" and not s["onRoof"] and Volunteers.sortie_ready(s) and float(s["hp"]) >= float(style["bail"]) * float(s["maxHp"]):
			able.append(i)
	able.sort_custom(func(a: int, b: int) -> bool: return float(sols[a]["hp"]) > float(sols[b]["hp"]) if sols[a]["hp"] != sols[b]["hp"] else a < b)
	return able.slice(0, int(style["party"])) if able.size() >= 2 else []


## Destination: the assault when due, a job's place, else the best loot
## left for the food it costs.
func pick_dest(gs: Dictionary, party: int) -> Dictionary:
	var left := Quests.sorties_left_today(gs)
	var food := int(gs["resources"]["food"])
	var best := {}
	var score := -1e9
	for d: Dictionary in DCity.city_dests(gs):
		if int(d["slots"]) > left or int(d["travel"]) * party > food:
			continue
		if d.get("faction", false):
			if int(style["assault"]) > 0 and int(gs["wave"]) >= int(style["assault"]):
				return d
			continue
		var sc := float(d["lootLeft"]) * 3 - float(d["infest"]) * (2.0 if float(style["bail"]) > 0 else 0.5) - int(d["travel"]) * 0.1
		for q: Dictionary in d.get("quests", []) if d.get("quests") is Array else []:
			sc += 3.0
		if sc > score:
			score = sc
			best = d
	return best


# ── Sortie ─────────────────────────────────────────────────────────

const KEYS := ["inputLeft", "inputRight", "inputUp", "inputDown", "inputShoot"]


## Sets the held inputs and one-shot presses for the next steps.
func drive(m: Dictionary, now: float) -> void:
	if not (_mission is Dictionary) or not is_same(_mission, m):
		_mission = m
		_home = false
		_shun = []
		_goal_key = ""
		_goal_t = now
	for k: String in KEYS:
		m[k] = false
	if m["state"] != "active" or m.get("dialog") != null:
		return
	var s: Dictionary = m["soldier"]
	var sy := Depth.sy(s)
	var x := float(s["x"])
	if s.get("climbing") != null:
		return
	# Threats on this level.
	var foe := {}
	var fd := INF
	for z: Dictionary in (m["zombies"] as Array) + (m.get("humans", []) as Array):
		if z["state"] == "dead" or not z.get("activated", false) or (z.has("hostile") and not z["hostile"]):
			continue
		var d := absf(float(z["x"]) - x)
		if d < fd and absf(Depth.sy(z) - sy) < 22 and not CityMission.barricade_between(m, x, float(z["x"])):
			fd = d
			foe = z
	var gun: bool = int(s["ammo"]) > 0 and not s.get("knifeReady", false)
	if not foe.is_empty() and fd < (330.0 if gun else 90.0):
		var dir := 1 if float(foe["x"]) > x else -1
		var gap := Depth.dep(foe) - Depth.dep(s)
		if gap > 5:
			m["inputDown"] = true
		elif gap < -5:
			m["inputUp"] = true
		if gun:
			if int(s["facing"]) != dir:
				m["inputRight" if dir > 0 else "inputLeft"] = true
			else:
				m["inputShoot"] = absf(gap) < 10
				if fd < 110:
					m["inputLeft" if dir > 0 else "inputRight"] = true
		if fd < 46 and float(s["hp"]) < 0.5 * float(s["maxHp"]):
			m["inputRoll"] = true
		if fd < 260 and Moves.nades_of(m) > 0 and foe.get("type", "") == "brute":
			m["inputGrenade"] = true
		if fd < 160 or gun:
			return
	if style.get("wait", false) and _home and foe.is_empty():
		for r: Dictionary in m.get("rescuables", []):
			if r["state"] == "following" and float(r["hp"]) > 0 and float(r["x"]) - x > 120:
				return
	_walk(m, s, _goal(m, s, now), now)


func _done(e: Dictionary) -> bool:
	return _shun.has(e.get("id", e["x"]))


## Where to go next: {x, d, sy, act} (act: press E there).
func _goal(m: Dictionary, s: Dictionary, now: float) -> Dictionary:
	var W := float(m["W"])
	var x := float(s["x"])
	if m["objective"] == "defend":
		return {x = float(m["defendAnchor"]) + 10, d = 30.0, sy = 0.0}
	var hurt := float(s["hp"]) < float(style["bail"]) * float(s["maxHp"]) or (int(s["ammo"]) <= 0 and int(s["magsLeft"]) <= 0)
	if m["objective"] == "explore" and (hurt or (m.get("strike") is Dictionary and float(m["strike"]["left"]) < x / 150.0 * 1600.0 + 14000.0) or Heat.stage(m) >= int(style.get("heat", 3)) or now - float(m["startedAt"] if m.get("startedAt") else now) > 240000):
		_home = true
	var best := {}
	var bd := INF
	if not _home or m["objective"] == "reach":
		var lim := W * (float(style["deep"]) if m["objective"] == "explore" and m.get("room") == null else 1.0)
		for o: Dictionary in m["obstacles"]:
			if o.get("searchable", false) and not o.get("searched", false) and not _done(o) and float(o["x"]) < lim and absf(float(o["x"]) - x) < bd:
				bd = absf(float(o["x"]) - x)
				best = {x = float(o["x"]), d = Depth.dep(o), sy = 0.0, id = o["x"]}
		for p: Dictionary in m["pickups"]:
			if not p["collected"] and not _done(p) and (float(p["x"]) < lim or p["type"] == "quest" or p["type"] == "vaccine") and absf(float(p["x"]) - x) < bd:
				bd = absf(float(p["x"]) - x)
				best = {x = float(p["x"]), d = Depth.dep(p), sy = Depth.sy(p), id = p["id"]}
		for r: Dictionary in m.get("rescuables", []):
			if r["state"] == "idle" and float(r["hp"]) > 0 and not _done(r) and absf(float(r["x"]) - x) < bd:
				bd = absf(float(r["x"]) - x)
				best = {x = float(r["x"]), d = Depth.dep(r), sy = 0.0, id = r["id"]}
		if style["rooms"] and m.get("room") == null:
			for d: Dictionary in m["rdoors"] if m.get("rdoors") is Array else []:
				if not d["visited"] and not _done(d) and float(d["x"]) < lim and absf(float(d["x"]) - x) < bd:
					bd = absf(float(d["x"]) - x)
					best = {x = float(d["x"]), d = 4.0, sy = 0.0, id = d["id"], act = true}
	if best.is_empty():
		if m.get("room") != null:
			return {x = Rooms.ROOM_EXIT_X, d = 4.0, sy = 0.0, act = true, id = "exit"}
		if m["objective"] == "reach":
			return {x = W - 20, d = 30.0, sy = 0.0, id = "end"}
		_home = true
		return {x = 150.0 if x > 530 or m.get("_ventured", false) else 560.0, d = 30.0, sy = 0.0, id = "van"}
	return best


func _walk(m: Dictionary, s: Dictionary, g: Dictionary, now: float) -> void:
	# The same goal for 25 s: give it up (blocked by a barricade, out of
	# reach); standing still for long is what the runs look for.
	var key := str(g.get("id", g["x"]))
	if key != _goal_key:
		_goal_key = key
		_goal_t = now
	elif now - _goal_t > 25000 and g.has("id") and not ["end", "van", "exit"].has(key):
		_shun.append(g["id"])
	var x := float(s["x"])
	var sy := Depth.sy(s)
	var tx := float(g["x"])
	var td := float(g["d"])
	if absf(float(g["sy"]) - sy) > 6:
		# Another floor: the nearest stairs that serve it.
		var want := float(g["sy"]) if float(g["sy"]) < -6 else sy
		var best: Variant = null
		for l: Dictionary in m.get("ladders", []):
			var p: Variant = Levels.ladder_top(m, l)
			if absf(float(l["yTop"]) - Depth.MGY - want) < 6 and (best == null or absf(float(l["x"]) - tx) < absf(float(best["x"]) - tx)) \
					and (float(g["sy"]) >= -6 or (p is Dictionary and tx > float(p["x"]) - 4 and tx < float(p["x"]) + float(p["w"]) + 4)) \
					and (sy >= -6 or (p is Dictionary and x > float(p["x"]) - 30 and x < float(p["x"]) + float(p["w"]) + 30)):
				best = l
		if best == null:
			if g.has("id"):
				_shun.append(g["id"])
			return
		tx = float(best["x"])
		td = 4.0
		if absf(tx - x) < 14 and (sy < -6 or Depth.dep(s) < 30):
			m["inputInteract"] = true
			return
	if tx - x > 6:
		m["inputRight"] = true
	elif tx - x < -6:
		m["inputLeft"] = true
	elif g.get("act", false) and Depth.dep(s) < 30:
		m["inputInteract"] = true
	if sy >= -6:
		if td - Depth.dep(s) > 4:
			m["inputDown"] = true
		elif td - Depth.dep(s) < -4:
			m["inputUp"] = true
