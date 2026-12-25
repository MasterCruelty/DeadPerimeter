class_name DCity
extends "res://data/tables/city.gd"
## City map (src/data/city.js): the places, their state and the day tick.

const SCOUT_RADIUS := 175
const START_DISCOVERED := ["conv", "diner", "pharm", "resid", "school", "super"]
const TIER_INFEST := {LOW = 0.3, MED = 0.58, HIGH = 0.9}


static func mk_loc(l: Dictionary) -> Dictionary:
	return {
		discovered = START_DISCOVERED.has(l["id"]),
		infest = minf(1.1, float(TIER_INFEST[l["tier"]]) + (Rng.rand() - 0.5) * 0.12),
		loot = 1, visits = 0, lastDay = 0,
		seed = int(floor(Rng.rand() * 2147483648.0)),
		today = null,
	}


static func mk_city() -> Dictionary:
	var locs := {}
	for l: Dictionary in LOCATIONS:
		locs[l["id"]] = mk_loc(l)
	return {locs = locs}


## Old saves have no city: build one on the fly.
static func ensure_city(gs: Dictionary) -> Dictionary:
	if not (gs.get("city") is Dictionary) or not ((gs["city"] as Dictionary).get("locs") is Dictionary):
		gs["city"] = mk_city()
	var locs: Dictionary = gs["city"]["locs"]
	for l: Dictionary in LOCATIONS:
		if not locs.has(l["id"]):
			locs[l["id"]] = mk_loc(l)
	return gs["city"]


static func risk_of(infest: float) -> String:
	return "LOW" if infest < 0.42 else "MED" if infest < 0.75 else "HIGH"


static func dist_of(l: Dictionary) -> float:
	return Vector2(float(l["x"]) - float(FORT_POS["x"]), float(l["y"]) - float(FORT_POS["y"])).length()


static func travel_cost(l: Dictionary) -> int:
	return maxi(1, ceili(dist_of(l) / 210.0))


static func travel_slots(l: Dictionary) -> int:
	return 2 if travel_cost(l) >= 3 else 1


static func location(id: String) -> Dictionary:
	for l: Dictionary in LOCATIONS:
		if l["id"] == id:
			return l
	return {}


## One day passes (wave cleared): the dead spread, shelves restock a bit.
static func city_day_tick(gs: Dictionary) -> void:
	ensure_city(gs)
	for st: Dictionary in (gs["city"]["locs"] as Dictionary).values():
		st["infest"] = minf(1.2, float(st["infest"]) + 0.025)
		st["loot"] = minf(1.0, float(st["loot"]) + 0.03)


## Today's condition + side objective (stable for the whole day).
static func today_of(gs: Dictionary, st: Dictionary) -> Dictionary:
	if not (st.get("today") is Dictionary) or st["today"].get("day") != gs["day"]:
		var ex := DMissionExtras.roll_mission_extras(risk_of(float(st["infest"])))
		st["today"] = {day = gs["day"], cond = ex["cond"], side = ex["side"]}
		# Places with nothing special may have something against the clock;
		# from the day and the place, not from the game's dice.
		var key := "%d|%d" % [int(gs["day"]), int(st["seed"])]
		if ex["cond"] == null and risk_of(float(st["infest"])) != "LOW" and Volunteers.hash01("strike|" + key) < 0.22:
			st["today"]["cond"] = "strike"
		if ex["side"] == null and Volunteers.hash01("drop|" + key) < 0.5:
			st["today"]["side"] = "drop"
	return st["today"]


## Destination objects for every discovered location (cityDests), the
## shape mkMission and the loadout read.
static func city_dests(gs: Dictionary) -> Array:
	ensure_city(gs)
	var out := []
	for l: Dictionary in LOCATIONS:
		var st: Dictionary = gs["city"]["locs"][l["id"]]
		if not st["discovered"]:
			continue
		var risk := risk_of(float(st["infest"]))
		var t := today_of(gs, st)
		var cp: Variant = gs.get("compact") if l.get("faction", false) else null
		var faction: bool = cp is Dictionary and cp["status"] != "destroyed"
		var quests := []
		var q: Variant = gs.get("quests")
		if q is Dictionary and q.get("active") is Array:
			for j: Dictionary in q["active"]:
				if j.get("loc") == l["id"]:
					quests.append({id = j["id"], kind = j["kind"], item = j.get("item"), person = j.get("person"), title = j.get("title"), below = j.get("below")})
		out.append({
			faction = faction, compactStatus = cp["status"] if cp is Dictionary else null,
			compactInfo = {guns = cp["guns"], treasury = (cp["treasury"] as Dictionary).duplicate()} if faction else null,
			locId = l["id"], name = ("%s (ruins)" % l["name"]) if cp is Dictionary and not faction else l["name"], icon = l["icon"], desc = l["desc"], loot = l["loot"],
			biome = l["street"], interiors = l["interiors"], W = SIZE_W[l["size"]], size = l["size"],
			risk = risk, riskColor = RISK_COLOR[risk],
			zSpawn = 0.4 + float(st["infest"]) * 1.5,
			solDmg = [0, 0], missionLen = SIZE_W[l["size"]],
			valueMul = DRewards.dest_value_mul(float(st["infest"]), travel_cost(l)),
			infest = st["infest"], lootLeft = st["loot"], seed = st["seed"], visits = st["visits"], lastDay = st["lastDay"],
			travel = travel_cost(l), slots = travel_slots(l), district = l["district"],
			cond = t["cond"], side = t["side"],
			quests = quests,
			rewards = DExpeditions.loot_summary(l["loot"]),
		})
	return out


## After a sortie to a city location: what was taken / killed, and the
## places nearby revealed. Returns the newly discovered names (English).
static func apply_city_visit(gs: Dictionary, m: Dictionary) -> Array:
	var dest: Variant = m.get("dest")
	var id: Variant = dest.get("locId") if dest is Dictionary else null
	if not (id is String):
		return []
	ensure_city(gs)
	var st: Dictionary = gs["city"]["locs"][id]
	st["visits"] = int(st["visits"]) + 1
	st["lastDay"] = gs["day"]
	# The street plus every room the party went into.
	var worlds := [m]
	for d: Variant in m.get("rdoors", []):
		if d is Dictionary and d.get("world") is Dictionary:
			worlds.append(d["world"])
	var all := func(k: String) -> Array:
		var a := []
		for w: Dictionary in worlds:
			a.append_array(w.get(k, []))
		return a
	var z_total := maxi(1, (all.call("zombies") as Array).size())
	st["infest"] = maxf(0.1, float(st["infest"]) - 0.45 * minf(1.0, float(m.get("killedCount", 0)) / z_total))
	# Grenades are kit, not the place's stock.
	var pickups := (all.call("pickups") as Array).filter(func(p: Dictionary) -> bool: return p.get("type") != "grenade")
	var boxes := (all.call("obstacles") as Array).filter(func(o: Dictionary) -> bool: return o.get("searchable", false))
	var lootable := pickups.size() + boxes.size()
	var taken := pickups.filter(func(p: Dictionary) -> bool: return p.get("collected", false)).size() \
		+ boxes.filter(func(o: Dictionary) -> bool: return o.get("searched", false) and not o.get("_preLooted", false)).size()
	if lootable > 0:
		st["loot"] = maxf(0.05, float(st["loot"]) * (1 - 0.85 * taken / float(lootable)))
	var here := location(id)
	var found := []
	for l: Dictionary in LOCATIONS:
		var s: Dictionary = gs["city"]["locs"][l["id"]]
		if not s["discovered"] and Vector2(float(l["x"]) - float(here["x"]), float(l["y"]) - float(here["y"])).length() <= SCOUT_RADIUS:
			s["discovered"] = true
			found.append(l["name"])
	return found
