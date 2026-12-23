class_name DProgression
extends "res://data/tables/progression.gd"
## Soldier XP, levels and skills (src/data/progression.js).


static func xp_for_level(L: int) -> int:
	return int(60.0 * (L - 1) * L / 2.0)


static func level_of(sol: Dictionary) -> int:
	return int(sol.get("level", 1)) if sol.get("level") else 1


## Adds XP; returns how many levels were gained (applies HP + points).
static func add_xp(sol: Dictionary, n: float) -> int:
	if sol.is_empty() or sol.get("state") == "dead" or not (n > 0):
		return 0
	sol["xp"] = float(sol.get("xp", 0)) + n
	var ups := 0
	while level_of(sol) < MAX_LEVEL and float(sol["xp"]) >= xp_for_level(level_of(sol) + 1):
		sol["level"] = level_of(sol) + 1
		ups += 1
		sol["skillPts"] = int(sol.get("skillPts", 0)) + 1
		sol["maxHp"] = float(sol["maxHp"]) + 5
		sol["hp"] = minf(float(sol["maxHp"]), float(sol["hp"]) + 5)
	return ups


static func spend_skill(sol: Dictionary, id: String) -> bool:
	if sol.is_empty() or not (int(sol.get("skillPts", 0)) > 0):
		return false
	if not (sol.get("skills") is Dictionary):
		sol["skills"] = {}
	var skills: Dictionary = sol["skills"]
	if int(skills.get(id, 0)) >= SKILL_MAX:
		return false
	skills[id] = int(skills.get(id, 0)) + 1
	sol["skillPts"] = int(sol["skillPts"]) - 1
	if id == "tough":
		sol["maxHp"] = float(sol["maxHp"]) + 12
		sol["hp"] = minf(float(sol["maxHp"]), float(sol["hp"]) + 12)
	return true


## Skill contribution to the shared perk-effect lookup.
static func skill_effect(sol: Dictionary, key: String, v: float) -> float:
	var sk: Variant = sol.get("skills")
	if not (sk is Dictionary):
		return v
	var s: Dictionary = sk
	var r := func(k: String) -> float: return float(s.get(k, 0))
	if key == "damageMul" and r.call("aim"): return v * (1 + 0.06 * r.call("aim"))
	if key == "reloadMul" and r.call("reload"): return v * (1 - 0.06 * r.call("reload"))
	if key == "meleeMul" and r.call("melee"): return v * (1 + 0.15 * r.call("melee"))
	if key == "wearMul" and r.call("melee"): return v * (1 - 0.15 * r.call("melee"))
	if key == "stamMul" and r.call("endurance"): return v * (1 + 0.2 * r.call("endurance"))
	return v

