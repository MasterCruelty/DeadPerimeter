class_name DQuests
extends "res://data/tables/quests.gd"
## Fort survivors, jobs and unlocks (src/data/quests.js; the unlock and
## cost helpers of src/update/quests.js the siege needs).


static func has_unlock(gs: Dictionary, k: String) -> bool:
	var q: Variant = gs.get("quests")
	if not (q is Dictionary):
		return false
	var u: Variant = (q as Dictionary).get("unlocks")
	return u is Dictionary and bool((u as Dictionary).get(k, false))


static func sorties_per_day(gs: Dictionary) -> int:
	return int(DDifficulty.BALANCE["expeditionsPerDay"]) + (1 if has_unlock(gs, "radio") else 0)


static func heal_cost(gs: Dictionary) -> int:
	return 3 if has_unlock(gs, "infirmary") else 5


static func turret_materials(gs: Dictionary) -> int:
	return roundi(float(DDifficulty.BALANCE["turretCostMaterials"]) * (0.6 if has_unlock(gs, "generator") else 1.0))


## "a surgical kit", "an oxygen tank", "antibiotics", "body armor".
static func with_article(item: String) -> String:
	var l := item.to_lower()
	if l.ends_with("s") or l == "body armor":
		return l
	return ("an " if "aeiou".contains(l.left(1)) else "a ") + l


static func mk_quests() -> Dictionary:
	return {done = [], active = [], offers = {}, unlocks = {}, nextSide = {}, seq = 0}
