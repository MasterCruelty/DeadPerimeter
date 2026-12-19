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
