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


# ── Side jobs (sideJob of src/data/quests.js and its private tables) ──

const FETCH_ITEMS := {
	reyes = ["Surgical kit", "Antibiotics", "Blood bags", "Oxygen tank"],
	hale = ["Ammo crate", "Field rations", "Night-vision goggles", "Body armor"],
	jun = ["Car battery", "Welding torch", "Spare parts", "Fuel can"],
}
const FETCH_LOCS := {
	reyes = ["pharm", "clinic", "school", "hospital"],
	hale = ["police", "precinct", "gunshop", "super"],
	jun = ["hardware", "gas", "depot", "mall"],
}
const DELIVER := {
	reyes = [{medicine = 15}, {food = 40}],
	hale = [{ammo = 120}, {food = 50}],
	jun = [{materials = 25}, {turretAmmo = 60}],
}
const REWARD_POOL := {
	reyes = ["medicine", "food"],
	hale = ["ammo", "sniperAmmo"],
	jun = ["materials", "turretAmmo"],
}
const SIDE_BASE := {medicine = 10, food = 30, ammo = 80, sniperAmmo = 8, materials = 18, turretAmmo = 50}


## A side job for `npc` (fetch, clear or deliver). `rnd` defaults to Rng.rand.
static func side_job(npc: String, gs: Dictionary, discovered_ids: Array, rnd: Callable = Callable()) -> Dictionary:
	if not rnd.is_valid():
		rnd = Rng.rand
	var w := int(gs.get("wave", 1)) if gs.get("wave") else 1
	var reward := func(res: String) -> Dictionary:
		var out := {}
		out[res] = roundi(float(SIDE_BASE[res]) * (1 + 0.04 * w))
		if float(rnd.call()) < 0.3:
			out["gear"] = true
		return out
	var r: float = rnd.call()
	var pool: Array = REWARD_POOL[npc]
	var res: String = pool[int(floor(float(rnd.call()) * pool.size()))]
	if r < 0.45:
		var locs: Array = FETCH_LOCS[npc]
		var loc: String = locs[int(floor(float(rnd.call()) * locs.size()))]
		var items: Array = FETCH_ITEMS[npc]
		var item: String = items[int(floor(float(rnd.call()) * items.size()))]
		return {kind = "fetch", loc = loc, item = item, title = "%s run" % item, offer = FETCH_OFFER, reward = reward.call(res), xp = 30}
	if r < 0.75:
		var hot := discovered_ids.filter(func(id: String) -> bool:
			return id != "compound" and float(gs["city"]["locs"][id].get("infest", 0)) > 0.5)
		if hot.size():
			var loc: String = hot[int(floor(float(rnd.call()) * hot.size()))]
			return {kind = "clear", loc = loc, below = 0.35, title = "Thin the herd", offer = CLEAR_OFFER, reward = reward.call(res), xp = 40}
	var needs: Array = DELIVER[npc]
	var need: Dictionary = (needs[int(floor(float(rnd.call()) * needs.size()))] as Dictionary).duplicate()
	return {kind = "deliver", need = need, title = "Supplies", offer = DELIVER_OFFER, reward = reward.call(res), xp = 20}
