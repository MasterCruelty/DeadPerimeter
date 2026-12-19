class_name DWeapons
extends "res://data/tables/weapons.gd"
## Weapons (src/data/weapons.js): tables generated, helpers ported.


static func wbase(w: String) -> String:
	var d: Dictionary = WPN.get(w, {})
	return d.get("base", w)


static func ammo_pool(w: String) -> String:
	var d: Dictionary = WPN.get(w, {})
	return d.get("pool", "ammo")


static func melee_of(sol: Dictionary) -> String:
	var m: Variant = sol.get("melee")
	if m is Dictionary and MELEE.has((m as Dictionary).get("type", "")):
		return m["type"]
	return "knife"


static func roll_gear(loc_id: String, loot_left: float = 1.0) -> Array:
	var t: Dictionary = GEAR_LOOT.get(loc_id, GEAR_LOOT["_default"])
	var out := []
	var k := 0.4 + 0.6 * loot_left
	if Rng.rand() < float(t["gun"]) * k:
		var guns: Array = t["guns"]
		out.append({kind = "gun", w = guns[Rng.pick(guns.size())]})
	if Rng.rand() < float(t["melee"]) * k:
		out.append({kind = "melee", type = MELEE_FINDS[Rng.pick(MELEE_FINDS.size())]})
	return out
