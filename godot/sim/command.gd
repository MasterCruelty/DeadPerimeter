class_name Command
## The command center's actions on the game state (the handlers of
## DeadPerimeter.jsx: recruit, repairWall, buildWorkbench, craft,
## buildResearchLab, startResearch, cancelResearch, benchSoldier,
## activateReserve, callEvac / applyEvac, healSoldier, upgradeSoldier,
## equipGun, equipMelee, learnSkill, askVols, and the stash side of
## playMission). Each returns whether it changed anything; the screen
## saves and redraws after a change, as the React handlers did.

const RES_ICON := {food = "🥫", ammo = "🔫", sniperAmmo = "🎯", turretAmmo = "🟠", medicine = "💊", materials = "🔧", smoke = "💨"}


static func B() -> Dictionary:
	return DDifficulty.BALANCE


static func _r(gs: Dictionary) -> Dictionary:
	return gs["resources"]


static func res_icon(k: String) -> String:
	return RES_ICON.get(k, k)


## "🔧15 💊5"
static func cost_label(cost: Dictionary) -> String:
	var parts := []
	for k: String in cost:
		parts.append("%s%s" % [res_icon(k), str(cost[k])])
	return " ".join(parts)


static func can_pay(gs: Dictionary, cost: Dictionary) -> bool:
	for k: String in cost:
		if float(_r(gs).get(k, 0)) < float(cost[k]):
			return false
	return true


static func _pay(gs: Dictionary, cost: Dictionary) -> void:
	for k: String in cost:
		_r(gs)[k] = int(_r(gs).get(k, 0)) - int(cost[k])


static func alive_count(gs: Dictionary) -> int:
	return (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead").size()


# ── Availability (the disabled= of the React buttons) ──────────────

static func can_recruit(gs: Dictionary) -> bool:
	return float(_r(gs)["food"]) >= 20 and float(_r(gs)["materials"]) >= 15 and alive_count(gs) < int(B()["maxActiveSoldiers"])


static func can_repair(gs: Dictionary) -> bool:
	return float(gs["baseHp"]) < float(gs["baseMaxHp"]) and float(_r(gs).get("materials", 0)) >= float(B()["wallRepairCost"])


static func reserve_civ_count(gs: Dictionary) -> int:
	return (gs.get("reserve", []) as Array).filter(func(r: Dictionary) -> bool: return r.get("civilian", false)).size()


static func evac_cooldown_left(gs: Dictionary) -> int:
	var last: int = int(gs["lastEvacWave"]) if gs.get("lastEvacWave") != null else -10
	return maxi(0, int(B()["evacWaveCooldown"]) - (int(gs["wave"]) - last))


static func can_evac(gs: Dictionary) -> bool:
	return reserve_civ_count(gs) >= int(B()["evacMinReserve"]) and evac_cooldown_left(gs) == 0


# ── Handlers ───────────────────────────────────────────────────────

static func recruit(gs: Dictionary) -> bool:
	if not can_recruit(gs):
		return false
	# Pick the name before charging, so an exhausted pool costs nothing.
	var used: Array = gs.get("usedNames", [])
	var avail := DExpeditions.RECRUIT_NAMES.filter(func(n: String) -> bool: return not used.has(n))
	if avail.is_empty():
		return false
	_r(gs)["food"] = int(_r(gs)["food"]) - 20
	_r(gs)["materials"] = int(_r(gs)["materials"]) - 15
	var name: String = avail[Rng.pick(avail.size())]
	var weapon: String = DExpeditions.RECRUIT_WEAPONS[Rng.pick(DExpeditions.RECRUIT_WEAPONS.size())]
	used.append(name)
	gs["usedNames"] = used
	var ns := Ent.mk_soldier(name, weapon, 270, 100, Rng.pick(3), false, false, {role = DRoles.missing(gs)})
	ns["ammo"] = 0
	gs["soldiers"].append(ns)
	return true


## A soldier trains for another role.
static func set_role(gs: Dictionary, idx: int, role: String) -> bool:
	if gs.get("phase") != "management" or idx < 0 or idx >= (gs["soldiers"] as Array).size() or not DRoles.ROLES.has(role):
		return false
	var s: Dictionary = gs["soldiers"][idx]
	if s["state"] == "dead" or not Volunteers.sortie_ready(s) or s.get("role", "") == role:
		return false
	s["role"] = role
	return true


static func repair_wall(gs: Dictionary) -> bool:
	if gs.get("phase") != "management" or not can_repair(gs):
		return false
	_r(gs)["materials"] = int(_r(gs)["materials"]) - int(B()["wallRepairCost"])
	gs["baseHp"] = minf(float(gs["baseMaxHp"]), float(gs["baseHp"]) + repair_hp(gs))
	return true


## Wall HP one repair gives.
static func repair_hp(gs: Dictionary) -> float:
	return float(B()["wallRepairHp"]) + DDifficulty.get_research_effect(gs, "wallRepairBonus", 0) + (DRoles.REPAIR_BONUS if Roles.has(gs, "engineer") else 0.0)


static func build_workbench(gs: Dictionary) -> bool:
	if gs.get("phase") != "management" or (gs.get("workbench", {}) as Dictionary).get("built", false):
		return false
	var cost: Dictionary = B()["workbenchCost"]
	if float(_r(gs).get("materials", 0)) < float(cost["materials"]):
		return false
	_r(gs)["materials"] = int(_r(gs)["materials"]) - int(cost["materials"])
	gs["workbench"] = {built = true}
	return true


## The next level of a fort upgrade: {cost, level} or {} at the top.
static func next_fort_upgrade(gs: Dictionary, id: String) -> Dictionary:
	var u := DDifficulty.fort_upgrade(id)
	var l := DDifficulty.fort_level(gs, id)
	return {level = l + 1, cost = u["costs"][l]} if l < (u["costs"] as Array).size() else {}


static func can_upgrade_fort(gs: Dictionary, id: String) -> bool:
	var n := next_fort_upgrade(gs, id)
	return not n.is_empty() and can_pay(gs, n["cost"])


static func upgrade_fort(gs: Dictionary, id: String) -> bool:
	if gs.get("phase") != "management" or not can_upgrade_fort(gs, id):
		return false
	var n := next_fort_upgrade(gs, id)
	_pay(gs, n["cost"])
	if not (gs.get("fort") is Dictionary):
		gs["fort"] = {}
	gs["fort"][id] = n["level"]
	if id == "wall":
		var hp := float(DDifficulty.fort_upgrade(id)["wallHp"])
		gs["baseMaxHp"] = float(gs["baseMaxHp"]) + hp
		gs["baseHp"] = float(gs["baseHp"]) + hp
	return true


static func recipe(id: String) -> Dictionary:
	for r: Dictionary in DDifficulty.CRAFT_RECIPES:
		if r["id"] == id:
			return r
	return {}


## Output of one batch with the research multiplier: {res: n}.
static func craft_output(gs: Dictionary, r: Dictionary) -> Dictionary:
	var mul := DDifficulty.get_research_effect(gs, "craftMultiplier", 1)
	var out := {}
	var o: Dictionary = r.get("output", {}) if r.get("output") is Dictionary else {}
	for k: String in o:
		out[k] = maxi(1, roundi(float(o[k]) * mul))
	return out


## Payable, and not a canister more than the squad can carry.
static func can_craft(gs: Dictionary, r: Dictionary) -> bool:
	if r["id"] == "smokeCan" and int(_r(gs).get("smoke", 0)) >= DStores.cap(gs, "smoke"):
		return false
	return can_pay(gs, r["cost"])


static func craft(gs: Dictionary, recipe_id: String) -> bool:
	if not (gs.get("workbench", {}) as Dictionary).get("built", false):
		return false
	var r := recipe(recipe_id)
	if r.is_empty() or not can_craft(gs, r):
		return false
	_pay(gs, r["cost"])
	if r.get("melee"):
		Ent.stash_gear(gs, {kind = "melee", type = r["melee"]})
	var out := craft_output(gs, r)
	for k: String in out:
		DStores.add(gs, k, int(out[k]))
	return true


static func build_research_lab(gs: Dictionary) -> bool:
	if gs.get("phase") != "management" or (gs.get("researchLab", {}) as Dictionary).get("built", false):
		return false
	var cost: Dictionary = B()["researchLabCost"]
	if not can_pay(gs, cost):
		return false
	_pay(gs, cost)
	gs["researchLab"] = {built = true}
	return true


static func _research(gs: Dictionary) -> Dictionary:
	if not (gs.get("research") is Dictionary):
		gs["research"] = {activeId = null, progress = 0, completed = []}
	return gs["research"]


## Nodes of `branch` finished or under way.
static func in_branch(gs: Dictionary, branch: String) -> int:
	var res := _research(gs)
	var ids: Array = (res.get("completed", []) as Array) + ([res["activeId"]] if res.get("activeId") != null else [])
	return ids.filter(func(id: String) -> bool: return DDifficulty.research(id).get("branch", "") == branch).size()


## The lab goes one way: the first node of a branch closes the other.
static func branch_closed(gs: Dictionary, r: Dictionary) -> bool:
	if not r.has("branch") or in_branch(gs, r["branch"]) > 0:
		return false
	return in_branch(gs, "fort" if r["branch"] == "fire" else "fire") > 0


static func start_research(gs: Dictionary, id: String) -> bool:
	if not (gs.get("researchLab", {}) as Dictionary).get("built", false):
		return false
	var res := _research(gs)
	if res.get("activeId") != null:
		return false
	if (res.get("completed", []) as Array).has(id):
		return false
	var r := DDifficulty.research(id)
	if r.is_empty() or not can_pay(gs, r["cost"]) or branch_closed(gs, r):
		return false
	_pay(gs, r["cost"])
	var n := res.duplicate(true)
	n["activeId"] = id
	n["progress"] = 0
	gs["research"] = n
	return true


## Cancels the running research: what was paid is lost.
static func cancel_research(gs: Dictionary) -> bool:
	var res := _research(gs)
	if res.get("activeId") == null:
		return false
	var n := res.duplicate(true)
	n["activeId"] = null
	n["progress"] = 0
	gs["research"] = n
	return true


static func bench_soldier(gs: Dictionary, idx: int) -> bool:
	if idx < 0 or idx >= (gs["soldiers"] as Array).size():
		return false
	var s: Dictionary = gs["soldiers"][idx]
	# The rooftop sniper can't be benched (she would lose her post).
	if s["state"] == "dead" or s.get("onRoof", false):
		return false
	if (gs.get("reserve", []) as Array).size() >= int(B()["maxReserveSoldiers"]):
		return false
	gs["reserve"].append(Ent.bench_entry(s))
	gs["soldiers"].remove_at(idx)
	return true


static func activate_reserve(gs: Dictionary, idx: int) -> bool:
	var reserve: Array = gs.get("reserve", [])
	if idx < 0 or idx >= reserve.size():
		return false
	if alive_count(gs) >= int(B()["maxActiveSoldiers"]):
		return false
	var r: Dictionary = reserve[idx]
	var ns := Ent.mk_soldier(r["name"], r["weapon"], 270, r.get("hp", 100) if r.get("hp") != null else 100, Rng.pick(3), bool(r.get("civilian", false)), false, Ent.reserve_opts(r))
	ns["ammo"] = 0
	gs["soldiers"].append(ns)
	reserve.remove_at(idx)
	return true


## callEvac: the cinematic's parameters, or {} when the evac can't fly.
## The state changes when the helicopter is gone (apply_evac).
static func evac_plan(gs: Dictionary) -> Dictionary:
	var civs := reserve_civ_count(gs)
	if not can_evac(gs):
		return {}
	return {
		civCount = civs, baseHp = gs["baseHp"], baseMaxHp = gs["baseMaxHp"],
		reward = {
			food = civs * int(B()["evacFoodPerCiv"]),
			medicine = civs * int(B()["evacMedicinePerCiv"]),
			sniperAmmo = civs * int(B()["evacSniperAmmoPerCiv"]),
			materials = civs * int(B()["evacMaterialsPerCiv"]),
		},
	}


static func apply_evac(gs: Dictionary, evac: Dictionary) -> void:
	gs["reserve"] = (gs.get("reserve", []) as Array).filter(func(r: Dictionary) -> bool: return not r.get("civilian", false))
	var rw: Dictionary = evac["reward"]
	for k: String in ["food", "medicine", "sniperAmmo", "materials"]:
		DStores.add(gs, k, int(rw.get(k, 0)))
	gs["lastEvacWave"] = gs["wave"]


static func heal_amount(gs: Dictionary) -> int:
	return roundi(40 * DDifficulty.get_research_effect(gs, "medicineMul", 1))


static func heal_soldier(gs: Dictionary, idx: int) -> bool:
	var cost := DQuests.heal_cost(gs)
	if float(_r(gs)["medicine"]) < cost or idx < 0 or idx >= (gs["soldiers"] as Array).size():
		return false
	var s: Dictionary = gs["soldiers"][idx]
	if s["state"] == "dead":
		return false
	_r(gs)["medicine"] = int(_r(gs)["medicine"]) - cost
	s["hp"] = minf(float(s["maxHp"]), float(s["hp"]) + heal_amount(gs))
	return true


static func perk(id: String) -> Dictionary:
	for p: Dictionary in DDifficulty.PERKS:
		if p["id"] == id:
			return p
	return {}


static func perk_fits(p: Dictionary, s: Dictionary) -> bool:
	return p["weapons"] is String and p["weapons"] == "all" or (p["weapons"] is Array and (p["weapons"] as Array).has(DWeapons.wbase(s["weapon"])))


static func upgrade_soldier(gs: Dictionary, idx: int, perk_id: String) -> bool:
	if not (gs.get("workbench", {}) as Dictionary).get("built", false) or idx < 0 or idx >= (gs["soldiers"] as Array).size():
		return false
	var s: Dictionary = gs["soldiers"][idx]
	if s["state"] == "dead":
		return false
	var p := perk(perk_id)
	if p.is_empty():
		return false
	if s.get("upgrades") is Dictionary and (s["upgrades"] as Dictionary).get(perk_id, false):
		return false
	if not perk_fits(p, s) or not can_pay(gs, p["cost"]):
		return false
	_pay(gs, p["cost"])
	var up: Dictionary = (s["upgrades"] as Dictionary).duplicate() if s.get("upgrades") is Dictionary else {}
	up[perk_id] = true
	s["upgrades"] = up
	if p.get("maxHpBonus"):
		s["maxHp"] = float(s["maxHp"]) + float(p["maxHpBonus"])
		s["hp"] = minf(float(s["maxHp"]), float(s["hp"]) + float(p["maxHpBonus"]))
	if p.get("maxAmmoBonus"):
		s["maxAmmo"] = int(s["maxAmmo"]) + int(p["maxAmmoBonus"])
	return true


## Armory: a spare gun for soldier `idx`; their old one goes back with
## its rounds, the new one is loaded from the stash.
static func equip_gun(gs: Dictionary, idx: int, w: String) -> bool:
	if gs.get("phase") != "management" or idx < 0 or idx >= (gs["soldiers"] as Array).size():
		return false
	var s: Dictionary = gs["soldiers"][idx]
	var a := Ent.ensure_armory(gs)
	if s["state"] == "dead" or s.get("onRoof", false) or not (int(a["guns"].get(w, 0)) > 0):
		return false
	a["guns"][w] = int(a["guns"][w]) - 1
	if int(a["guns"][w]) <= 0:
		a["guns"].erase(w)
	a["guns"][s["weapon"]] = int(a["guns"].get(s["weapon"], 0)) + 1
	var old_pool := DWeapons.ammo_pool(s["weapon"])
	_r(gs)[old_pool] = int(_r(gs).get(old_pool, 0)) + int(s.get("ammo", 0))
	s["weapon"] = w
	s["maxAmmo"] = Ent.mag_size(s, w)
	var pool := DWeapons.ammo_pool(w)
	var give := mini(int(s["maxAmmo"]), int(_r(gs).get(pool, 0)))
	_r(gs)[pool] = int(_r(gs).get(pool, 0)) - give
	s["ammo"] = give
	return true


## k = index in the armory's melee list, or -1 to hand the soldier's
## blade back.
static func equip_melee(gs: Dictionary, idx: int, k: int) -> bool:
	if gs.get("phase") != "management" or idx < 0 or idx >= (gs["soldiers"] as Array).size():
		return false
	var s: Dictionary = gs["soldiers"][idx]
	var a := Ent.ensure_armory(gs)
	if s["state"] == "dead":
		return false
	var melee: Array = a["melee"]
	if k < 0:
		if s.get("melee") is Dictionary:
			melee.append(s["melee"])
			s["melee"] = null
			return true
		return false
	if k >= melee.size():
		return false
	var item: Dictionary = melee[k]
	melee.remove_at(k)
	if s.get("melee") is Dictionary:
		melee.append(s["melee"])
	s["melee"] = item
	return true


static func learn_skill(gs: Dictionary, idx: int, id: String) -> bool:
	if idx < 0 or idx >= (gs["soldiers"] as Array).size():
		return false
	return DProgression.spend_skill(gs["soldiers"][idx], id)


## ASK FOR VOLUNTEERS: the answer goes on the radio log (Hale).
static func ask_vols(gs: Dictionary) -> Dictionary:
	var res := Volunteers.ask_volunteers(gs)
	if (res["yes"] as Array).size():
		Radio.log_radio({line = "Volunteers: {names}. Out there, keep the new ones behind you.", params = {names = ", ".join(res["yes"])}, who = {npc = "hale"}, npc = true})
	else:
		Radio.log_radio({line = "Nobody's stepping up. Can't say I blame them.", who = {npc = "hale"}, npc = true})
	return res


# ── Sorties ────────────────────────────────────────────────────────

## Rounds the picked party would draw from the stash with `mags`
## magazines each (sortieAmmoCost).
static func sortie_ammo_cost(gs: Dictionary, idxs: Array, mags: int) -> Dictionary:
	var totals := {ammo = 0, sniperAmmo = 0}
	if idxs.is_empty() or idxs.size() > int(B()["maxExpeditionParty"]):
		return totals
	for i: int in idxs:
		if i < 0 or i >= (gs["soldiers"] as Array).size():
			continue
		var s: Dictionary = gs["soldiers"][i]
		if s["state"] == "dead":
			continue
		var key := DWeapons.ammo_pool(s["weapon"])
		var want_loaded := maxi(0, int(s["maxAmmo"]) - int(s.get("ammo", 0)))
		var want_spare := (mags - 1) * int(s["maxAmmo"])
		totals[key] = int(totals.get(key, 0)) + want_loaded + want_spare
	return totals


## The stash side of playMission: checks the launch, pays the travel
## rations, issues the magazines, marks the party out and spends the
## slots. Returns the party (soldier dictionaries) or [] when the sortie
## can't leave.
static func launch_sortie(gs: Dictionary, idxs: Array, dest: Dictionary, mags_req: int) -> Array:
	if idxs.is_empty() or dest.is_empty():
		return []
	if Quests.sorties_left_today(gs) <= 0:
		return []
	var party := []
	for i: int in idxs:
		if i >= 0 and i < (gs["soldiers"] as Array).size():
			var s: Dictionary = gs["soldiers"][i]
			if s["state"] != "dead" and Volunteers.sortie_ready(s):
				party.append(s)
	if party.is_empty():
		return []
	var slots := int(dest.get("slots", 1)) if dest.get("slots") else 1
	if slots > Quests.sorties_left_today(gs):
		return []
	var rations := int(dest.get("travel", 0)) * party.size()
	if int(_r(gs).get("food", 0)) < rations:
		return []
	_r(gs)["food"] = int(_r(gs)["food"]) - rations
	var mags := maxi(1, mini(4, mags_req if mags_req else 2))
	for s: Dictionary in party:
		var pool := DWeapons.ammo_pool(s["weapon"])
		var want_loaded := maxi(0, int(s["maxAmmo"]) - int(s.get("ammo", 0)))
		var give_loaded := mini(want_loaded, int(_r(gs).get(pool, 0)))
		_r(gs)[pool] = int(_r(gs).get(pool, 0)) - give_loaded
		s["ammo"] = int(s.get("ammo", 0)) + give_loaded
		var want_spare := (mags - 1) * int(s["maxAmmo"])
		var give_spare := mini(want_spare, int(_r(gs).get(pool, 0)))
		_r(gs)[pool] = int(_r(gs).get(pool, 0)) - give_spare
		s["_sortieMags"] = 1 + floori(give_spare / float(s["maxAmmo"]))
		s["onExpedition"] = true
	gs["expeditionsToday"] = int(gs.get("expeditionsToday", 0)) + slots
	return party
