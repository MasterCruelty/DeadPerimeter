class_name DFaction
extends "res://data/tables/faction.gd"
## The Northgate Compact (src/data/faction.js; its logic is
## src/update/faction.js, the day tick and raids ported here).


static func tier_of(standing: float) -> int:
	return 2 if standing >= 60 else 1 if standing >= 25 else 0


static func discount_of(standing: float) -> float:
	return 0.85 if standing >= 60 else 1.0


static func mk_compact() -> Dictionary:
	return {
		status = "neutral", standing = 0, guns = 3,
		treasury = {materials = 30, food = 40, medicine = 8, ammo = 120},
		envoyDay = -1, nextRaidDay = 0,
	}


static func ensure_compact(gs: Dictionary) -> Dictionary:
	if not (gs.get("compact") is Dictionary):
		gs["compact"] = mk_compact()
	return gs["compact"]


## A day passes: the Compact's stockpile grows.
static func compact_day_tick(gs: Dictionary) -> void:
	var c := ensure_compact(gs)
	if c["status"] == "destroyed":
		return
	var t: Dictionary = c["treasury"]
	t["materials"] = int(t["materials"]) + 4
	t["food"] = int(t["food"]) + 6
	t["medicine"] = int(t["medicine"]) + 2
	t["ammo"] = int(t["ammo"]) + 10
	if int(gs.get("day", 1)) % 4 == 0:
		c["guns"] = mini(8, int(c["guns"]) + 1)


## Hostile Compact: every few days a raid replaces the wave's enemies.
static func raid_due(gs: Dictionary) -> bool:
	var c := ensure_compact(gs)
	return c["status"] == "hostile" and int(gs.get("day", 1)) >= int(c["nextRaidDay"])


static func raid_launched(gs: Dictionary) -> void:
	ensure_compact(gs)["nextRaidDay"] = int(gs.get("day", 1)) + 5
