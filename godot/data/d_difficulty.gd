class_name DDifficulty
extends "res://data/tables/difficulty.gd"
## Difficulty curve, balance knobs, recipes, research, perks
## (src/data/difficulty.js).


## One number of the run's difficulty level ("foes", "foeHp",
## "foeDmg", "supply").
static func level_mul(gs: Dictionary, key: String) -> float:
	var l: Dictionary = LEVELS.get(gs.get("difficulty", "normal"), LEVELS["normal"])
	return float(l[key]) * DModes.mul(gs, key) * (DThreats.bite(int(gs["wave"])) if key == "foeDmg" else 1.0)


static func fort_upgrade(id: String) -> Dictionary:
	for u: Dictionary in FORT_UPGRADES:
		if u["id"] == id:
			return u
	return {}


## Levels bought of a fort upgrade, and what they add up to for `key`.
static func fort_level(gs: Dictionary, id: String) -> int:
	return int((gs.get("fort", {}) as Dictionary).get(id, 0)) if gs.get("fort") is Dictionary else 0


static func fort_bonus(gs: Dictionary, id: String, key: String) -> float:
	return fort_level(gs, id) * float(fort_upgrade(id)[key])


## Ammo issued on clearing wave `wave`.
static func wave_clear_ammo_for(wave: int) -> int:
	return mini(BALANCE["waveClearAmmoMax"], BALANCE["waveClearAmmo"] + BALANCE["waveClearAmmoPerWave"] * wave)


## Is the command center before wave `wave` a sortie day?
static func is_sortie_wave(wave: int) -> bool:
	var k: int = wave - 1 - int(BALANCE["firstSortieAfterWave"])
	return k >= 0 and k % int(BALANCE["sortieEvery"]) == 0


static func next_sortie_wave(wave: int) -> int:
	var w := maxi(1, wave)
	while not is_sortie_wave(w):
		w += 1
	return w


static func research(id: String) -> Dictionary:
	for r: Dictionary in RESEARCHES:
		if r["id"] == id:
			return r
	return {}


## Per-soldier perk effect: multipliers (keys ending in Mul) compound,
## bonuses add; skill ranks stack on top.
static func get_soldier_perk_effect(sol: Dictionary, key: String, default_value: float) -> float:
	var owned: Variant = sol.get("upgrades") if not sol.is_empty() else null
	if not (owned is Dictionary):
		return DProgression.skill_effect(sol, key, default_value)
	var v := default_value
	for p: Dictionary in PERKS:
		if not (owned as Dictionary).get(p["id"], false):
			continue
		if not p.has(key):
			continue
		if key.ends_with("Mul"):
			v *= float(p[key])
		else:
			v += float(p[key])
	return DProgression.skill_effect(sol, key, v)


## Research effect for `key` over the completed nodes.
static func get_research_effect(gs: Dictionary, key: String, default_value: float) -> float:
	var completed: Array = (gs.get("research", {}) as Dictionary).get("completed", []) if gs.get("research") is Dictionary else []
	var v := default_value
	for id: Variant in completed:
		var r := research(str(id))
		if r.is_empty() or not (r.get("effects", {}) as Dictionary).has(key):
			continue
		if key.ends_with("Mul") or key.ends_with("Multiplier"):
			v *= float(r["effects"][key])
		else:
			v += float(r["effects"][key])
	return v
