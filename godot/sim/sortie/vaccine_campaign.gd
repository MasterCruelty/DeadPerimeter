class_name VaccineCampaign
## The playable wave-30 finale (port of src/expedition/vaccineCampaign.js):
## three acts on the sortie engine (highway, hospital, rooftop), the
## vial and its carrier, act checkpoints with unlimited counted retries,
## and the outcome tier.
##
## A campaign is a Dictionary: {vaccine, party, mags, current (the act's
## mission), currentIndex, scenariosCleared, vaccinePickedUp, checkpoint,
## retries, retriesByAct, grenades, acts (reports)}.

static func scenarios() -> Array:
	return DVaccineMission.VACCINE_SCENARIOS


## Every alive squad member plus every reserve member, promoted to
## gs.soldiers for the campaign (finish_campaign benches them again).
static func _gather_party(gs: Dictionary) -> Array:
	var alive: Array = (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead" and not s.get("onExpedition", false))
	var promoted: Array = []
	for r: Dictionary in gs.get("reserve", []) if gs.get("reserve") is Array else []:
		var weapon: String = r["weapon"] if r.get("weapon") else DExpeditions.RECRUIT_WEAPONS[0]
		var hp: Variant = r["hp"] if r.get("hp") != null else (DExpeditions.KIND_HP["civilian"] if r.get("civilian") else DExpeditions.KIND_HP["veteran"] if r.get("veteran") else DExpeditions.KIND_HP["recruit"])
		var s := Ent.mk_soldier(r["name"], weapon, 200, hp, 0, bool(r.get("civilian", false)), false, Ent.reserve_opts(r))
		s["state"] = "idle"
		s["fromReserve"] = true
		promoted.append(s)
		gs["soldiers"].append(s)
	gs["reserve"] = []
	return alive + promoted


static func mk_vaccine_campaign(gs: Dictionary, mags: int = 3) -> Variant:
	var party := _gather_party(gs)
	if party.is_empty():
		return null
	Prep.depart(gs, party)
	# A generous loadout: there's no resupply between acts.
	var res: Dictionary = gs["resources"]
	for s: Dictionary in party:
		var key := DWeapons.ammo_pool(s["weapon"])
		var want_loaded := maxi(0, int(s["maxAmmo"]) - int(s.get("ammo", 0)))
		var give_loaded := mini(want_loaded, int(res.get(key, 0)))
		res[key] = int(res.get(key, 0)) - give_loaded
		s["ammo"] = int(s.get("ammo", 0)) + give_loaded
		var want_spare := (mags - 1) * int(s["maxAmmo"])
		var give_spare := mini(want_spare, int(res.get(key, 0)))
		res[key] = int(res.get(key, 0)) - give_spare
		s["_sortieMags"] = 1 + int(floor(float(give_spare) / int(s["maxAmmo"]))) + (DPrep.CRATE_MAGS if Prep.has(gs, "crates") else 0)
		s["onExpedition"] = true
	var retries_by_act: Array = []
	for i in scenarios().size():
		retries_by_act.append(0)
	var campaign := {
		vaccine = true, party = party, mags = mags, current = null, currentIndex = 0, scenariosCleared = 0,
		vaccinePickedUp = false, checkpoint = null, retries = 0, retriesByAct = retries_by_act,
	}
	_build_act(campaign, gs, 0)
	save_checkpoint(campaign)
	return campaign


## Mint the mission for act `idx` from the party members still alive.
## carrier: the soldier (orig id) who walks in holding the vial; "none"
## = no vial yet; null = the lead.
static func _build_act(campaign: Dictionary, gs: Dictionary, idx: int, carrier_orig_id: Variant = "none") -> Dictionary:
	var survivors: Array = (campaign["party"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")
	var research: Array = gs["research"].get("completed", []) if gs.get("research") is Dictionary else []
	var m: Dictionary = Mission.mk_mission(survivors, scenarios()[idx], int(gs.get("wave", 1)), int(campaign["mags"]), research)
	Bonds.arm(gs, m)
	m["weather"] = Weather.of_day(gs, int(gs.get("wave", 1)))
	Mission.toughen(m, DDifficulty.level_mul(gs, "foeHp"))
	m["_vaccineCampaign"] = true
	m["_vaccineIndex"] = idx
	m["_vaccineScenarioName"] = scenarios()[idx]["name"]
	if campaign.get("grenades") != null:
		m["grenades"] = campaign["grenades"]
	elif Prep.has(gs, "crates"):
		m["grenades"] = int(m.get("grenades", 0)) + DPrep.CRATE_NADES
	if Prep.has(gs, "scouts") and idx < scenarios().size() - 1:
		Prep.thin(m)
	if not (carrier_orig_id is String and carrier_orig_id == "none"):
		var carrier: Dictionary = m["soldier"]
		for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
			if carrier_orig_id != null and p is Dictionary and p["origId"] == carrier_orig_id:
				carrier = p
				break
		m["_vaccineCollected"] = true
		m["_vaccineCarrierId"] = carrier["id"]
		m["_vaccineDropped"] = false
	campaign["current"] = m
	campaign["currentIndex"] = idx
	return m


## Snapshot taken as an act starts: everything needed to replay it.
static func save_checkpoint(campaign: Dictionary) -> Dictionary:
	var m: Dictionary = campaign["current"]
	var carrier: Variant = null
	if m.get("_vaccineCollected", false) and not m.get("_vaccineDropped", false):
		for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
			if p is Dictionary and p["id"] == m.get("_vaccineCarrierId"):
				carrier = p
				break
	var snaps: Array = []
	for s: Dictionary in campaign["party"]:
		snaps.append({id = s["id"], hp = s["hp"], maxHp = s["maxHp"], state = s["state"],
			ammo = s.get("ammo"), _sortieMags = s.get("_sortieMags"), onExpedition = s.get("onExpedition"),
			melee = (s["melee"] as Dictionary).duplicate() if s.get("melee") is Dictionary else null})
	campaign["checkpoint"] = {
		index = campaign["currentIndex"], scenariosCleared = campaign["scenariosCleared"],
		vaccinePickedUp = campaign["vaccinePickedUp"], caseHeld = carrier != null,
		carrierOrigId = carrier["origId"] if carrier != null else null,
		grenades = campaign.get("grenades"), party = snaps,
	}
	return campaign["checkpoint"]


## Restart the current act from its checkpoint: a fresh street, the
## squad, the vial and the progress as they were when the act began.
static func retry_checkpoint(campaign: Dictionary, gs: Dictionary) -> Variant:
	var cp: Variant = campaign.get("checkpoint")
	if not (cp is Dictionary):
		return null
	for snap: Dictionary in cp["party"]:
		for s: Dictionary in campaign["party"]:
			if s["id"] == snap["id"]:
				s.merge(snap, true)
				s["melee"] = (snap["melee"] as Dictionary).duplicate() if snap.get("melee") is Dictionary else null
				break
	campaign["scenariosCleared"] = cp["scenariosCleared"]
	campaign["vaccinePickedUp"] = cp["vaccinePickedUp"]
	campaign["grenades"] = cp["grenades"]
	campaign["retries"] = int(campaign.get("retries", 0)) + 1
	var rba: Array = campaign["retriesByAct"]
	rba[int(cp["index"])] = int(rba[int(cp["index"])]) + 1
	return _build_act(campaign, gs, int(cp["index"]), cp["carrierOrigId"] if cp["caseHeld"] else "none")


## Why the act that just ended counts as failed: "wiped", "case" (won,
## but the vial was lost in an act that had to keep it), or "".
static func act_failure(campaign: Variant) -> String:
	if not (campaign is Dictionary) or not (campaign.get("current") is Dictionary):
		return ""
	var m: Dictionary = campaign["current"]
	if m["state"] == "lost":
		return "wiped"
	if m["state"] != "won":
		return ""
	var cp: Variant = campaign.get("checkpoint")
	var must_hold: bool = scenarios()[int(m["_vaccineIndex"])].get("_vaccineSegment") == "hospital" or (cp is Dictionary and cp.get("caseHeld", false))
	return "case" if must_hold and not (m.get("_vaccineCollected", false) and not m.get("_vaccineDropped", false)) else ""


static func _write_back(gs: Dictionary, m: Dictionary, carry_mags: bool) -> void:
	for ms: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
		var orig: Variant = MissionFinish._soldier(gs, ms["origId"])
		if orig == null:
			continue
		if float(ms["hp"]) <= 0 or ms["state"] == "dead":
			var was_alive: bool = orig["state"] != "dead"
			orig["hp"] = 0.0
			orig["state"] = "dead"
			if was_alive:
				Ent.record_death(gs, orig)
		else:
			orig["hp"] = maxf(1.0, float(ms["hp"]))
			orig["ammo"] = ms["ammo"]
			if carry_mags:
				# Spare mags carry over; loose rounds go back into magazines.
				var loose := maxi(0, int(ms.get("_loose", 0)))
				var mag: int = int(ms["maxAmmo"]) if ms.get("maxAmmo") else (int(orig["maxAmmo"]) if orig.get("maxAmmo") else 30)
				orig["_sortieMags"] = 1 + maxi(0, int(ms.get("magsLeft", 0))) + int(floor(float(loose) / mag))
		if not carry_mags:
			orig["onExpedition"] = false


## Pull the survivors of the cleared act back into gs.soldiers and mint
## the next act. null when there is no next act or nobody left.
static func advance(campaign: Dictionary, gs: Dictionary) -> Variant:
	var m: Dictionary = campaign["current"]
	_write_back(gs, m, true)
	var next_idx := int(campaign["currentIndex"]) + 1
	campaign["scenariosCleared"] = next_idx
	if next_idx >= scenarios().size():
		return null
	if not (campaign["party"] as Array).any(func(s: Dictionary) -> bool: return s["state"] != "dead"):
		return null
	var had: bool = m.get("_vaccineCollected", false) and not m.get("_vaccineDropped", false)
	var carry: Variant = "none"
	if had:
		carry = null
		for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
			if p is Dictionary and p["id"] == m.get("_vaccineCarrierId"):
				if float(p["hp"]) > 0 and p["state"] != "dead":
					carry = p["origId"]
				break
	campaign["vaccinePickedUp"] = campaign["vaccinePickedUp"] or bool(m.get("_vaccineCollected", false))
	if m.get("grenades") != null:
		campaign["grenades"] = m["grenades"]
	Prep.between_legs(gs, campaign["party"])
	var nxt := _build_act(campaign, gs, next_idx, carry)
	save_checkpoint(campaign)
	return nxt


## Wrap up: write the act back, bench the reserve-origin survivors again,
## and work out the tier (gold / silver / bronze / failure).
static func finish(campaign: Dictionary, gs: Dictionary) -> Dictionary:
	var m: Dictionary = campaign["current"]
	_write_back(gs, m, false)
	var still_alive: Array = (campaign["party"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")
	for s: Dictionary in campaign["party"]:
		if not s.get("fromReserve", false):
			continue
		var idx := (gs["soldiers"] as Array).find(s)
		if idx >= 0:
			gs["soldiers"].remove_at(idx)
		if s["state"] != "dead":
			gs["reserve"].append(Ent.bench_entry(s))
	var cleared := maxi(int(campaign["scenariosCleared"]), int(campaign["currentIndex"]) + (1 if m["state"] == "won" else 0))
	var survivors := still_alive.size()
	var delivered: bool = campaign["vaccinePickedUp"] and cleared >= scenarios().size() and m.get("_vaccineCollected", false) and not m.get("_vaccineDropped", false)
	var tier: String
	if delivered and survivors >= (3 if DQuests.has_unlock(gs, "vaccine") else 4):
		tier = "gold"
	elif delivered and survivors >= 1:
		tier = "silver"
	elif cleared >= 2 and survivors >= 1:
		tier = "bronze"
	else:
		tier = "failure"
	return {tier = tier, survivors = survivors, scenariosCleared = cleared, vaccineDelivered = delivered, retries = int(campaign.get("retries", 0))}
