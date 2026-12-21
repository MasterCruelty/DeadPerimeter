class_name Assault
## The assault on the Northgate Compact (the sortie parts of
## src/update/faction.js: setupAssault, mkTrooper, assaultOutcome).


## Called from setup_city_mission when the destination is the compound:
## few dead, a garrison of trained soldiers (incl. the colonel), and the
## locked armory holding their guns and treasury.
static func setup_assault(m: Dictionary, dest: Dictionary, segs: Array, locked_seg: Variant, wave: int) -> void:
	var info: Dictionary = dest["compactInfo"] if dest.get("compactInfo") is Dictionary else DFaction.mk_compact()
	m["compactAssault"] = true
	# The garrison keeps the dead away.
	var keep: Array = []
	var zs: Array = m["zombies"]
	for i in zs.size():
		if i % 3 == 0 and zs[i]["type"] != "brute":
			keep.append(zs[i])
	m["zombies"] = keep
	var n := mini(14, 8 + int(floor(wave / 4.0)))
	var guns := ["rifle", "rifle", "ak", "smg", "shotgun", "pistol"]
	var W: float = float(segs[segs.size() - 1]["x1"]) + 200 if segs.size() > 0 else 2400.0
	for i in n:
		var inside: bool = i % 5 >= 2 and segs.size() > 0
		var s: Variant = segs[i % segs.size()] if inside else null
		var x: float = float(s["x0"]) + 60 + Rng.rand() * (float(s["x1"]) - float(s["x0"]) - 120) if s != null else 600 + Rng.rand() * (W - 800)
		m["humans"].append(mk_trooper(guns[i % guns.size()], x, 80))
	var arm: Variant = locked_seg if locked_seg != null else (segs[segs.size() - 1] if segs.size() > 0 else null)
	var voss := mk_trooper("ak", float(arm["x1"]) - 80 if arm != null else W - 300, 260)
	voss["colonel"] = true
	voss["name"] = DFaction.COMPACT["leader"]
	voss["depth"] = Js.rnd(Depth.BAND / 2.0)
	m["humans"].append(voss)
	m["compactTotal"] = n + 1
	# Armory + treasury: everything behind the barricade.
	if arm != null:
		var a0 := float(arm["x0"])
		var aw := float(arm["x1"]) - a0
		var at := func(k: float) -> float: return Js.rnd(a0 + 80 + (aw - 160) * k)
		var ng := int(info["guns"])
		for g in ng:
			var gx: float = at.call((g + 0.5) / maxf(1.0, ng))
			m["pickups"].append({id = Rng.uid(), x = gx, depth = Depth.any_depth(), type = "gear", item = {kind = "gun", w = DWeapons.FOUND_GUNS[g % DWeapons.FOUND_GUNS.size()]}, value = 1, collected = false, lane = 0})
		var j := 0
		var tr: Dictionary = info["treasury"]
		for k: String in tr:
			var v := float(tr[k])
			if v > 0:
				var half := ceili(v / 2.0)
				var x1: float = at.call(0.15 + j * 0.2)
				m["pickups"].append({id = Rng.uid(), x = x1, depth = Depth.any_depth(), type = k, value = half, collected = false, lane = 0})
				var x2: float = at.call(0.25 + j * 0.2)
				m["pickups"].append({id = Rng.uid(), x = x2, depth = Depth.any_depth(), type = k, value = int(v) - half, collected = false, lane = 0})
			j += 1


static func mk_trooper(weapon: String, x: float, hp: float) -> Dictionary:
	var meta: Dictionary = DWeapons.WPN[weapon]
	var id := Rng.uid()
	var d := Depth.any_depth()
	return {
		id = id, x = x, depth = d, hp = hp, maxHp = hp, weapon = weapon, maxAmmo = int(meta["ammo"]), ammo = int(meta["ammo"]),
		state = "idle", facing = -1, civilian = false, bandit = false, hostile = true, compact = true,
		walkPhase = Rng.rand() * PI * 2, lastShot = 0.0, reloadStart = 0.0, hurtTimer = 0.0, deadAt = 0.0,
		activated = false,
	}


## After the assault sortie: did the Compact fall? null when the sortie
## was not the assault.
static func assault_outcome(gs: Dictionary, m: Dictionary) -> Variant:
	if not m.get("compactAssault", false):
		return null
	var c := DFaction.ensure_compact(gs)
	var troops: Array = (m.get("humans", []) as Array).filter(func(h: Dictionary) -> bool: return h.get("compact", false))
	var dead := 0
	var colonel := false
	for h: Dictionary in troops:
		var gone: bool = h["state"] == "dead" or float(h["hp"]) <= 0
		if gone:
			dead += 1
			if h.get("colonel", false):
				colonel = true
	var name: String = DFaction.COMPACT["name"]
	if m["state"] == "won" and (colonel or dead >= ceili(troops.size() * 0.8)):
		c["status"] = "destroyed"
		c["guns"] = 0
		c["treasury"] = {materials = 0, food = 0, medicine = 0, ammo = 0}
		var st: Variant = DCity.ensure_city(gs)["locs"].get(DFaction.COMPACT["locId"])
		if st is Dictionary:
			st["infest"] = 0.15
			st["loot"] = 0.1
		return {fallen = true, line = I18n.t("{name} is finished. Their armory is ours.", {name = name})}
	c["status"] = "hostile"
	c["nextRaidDay"] = int(gs.get("day", 1)) + 1
	return {fallen = false, line = I18n.t("{name} survived the attack. Expect them at the wall.", {name = name})}
