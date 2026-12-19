class_name DMissionExtras
extends "res://data/tables/mission_extras.gd"
## Sortie conditions and side objectives (src/data/missionExtras.js).


static func roll_mission_extras(risk: String) -> Dictionary:
	var cond: Variant = ["night", "horde", "scavenged"][Rng.pick(3)] if Rng.rand() < 0.45 else null
	var sides := ["cache", "sos"] if risk == "LOW" else ["cache", "nest", "sos"]
	var side: Variant = sides[Rng.pick(sides.size())] if Rng.rand() < 0.65 else null
	return {cond = cond, side = side}
