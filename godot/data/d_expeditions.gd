class_name DExpeditions
extends "res://data/tables/expeditions.gd"
## Sortie destinations, recruits, trade and decor (src/data/expeditions.js).


static func loot_summary(loot: Array) -> String:
	var seen := {}
	var icons := []
	for l: Variant in loot:
		if seen.has(l):
			continue
		seen[l] = true
		icons.append(objIcons.get(l, l))
	return "  ".join(icons)


static func roll_encounter(risk: String) -> Variant:
	var chance := 0.40 if risk == "HIGH" else 0.28 if risk == "MED" else 0.0
	if Rng.rand() >= chance:
		return null
	if Rng.rand() < 0.5:
		return {type = "hostile"}
	return {type = "trader", offer = TRADE_OFFERS[Rng.pick(TRADE_OFFERS.size())]}
