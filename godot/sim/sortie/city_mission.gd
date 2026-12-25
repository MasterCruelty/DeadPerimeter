class_name CityMission
## EXPLORE missions for city-map locations (port of
## src/update/cityMission.js; the places are in data/d_city.gd).
##
## The layout is generated from the location's own seed, so a place
## looks the same every time you go back: same street, same buildings,
## same containers. A street holds 2–4 buildings you walk into (indoor
## biome, upper floor + stairs), some with rooms you can step into
## (rooms.gd). Some streets are blocked by a chained barricade: find
## bolt cutters in a container somewhere before it, or tear it down
## (slow and loud). There is no goal at the end of the street: you leave
## whenever you walk back to the van you came in.

const VAN_X := 96.0
const LEAVE_MS := 1600.0
const FORCE_MS := 4500.0
const MGY := Depth.MGY
const FLOOR_Y := MGY - 80
## Both sides are held this far from a barricade: wider than any melee
## reach (knife 52, bite 50), so nothing fights through it.
const BAR_GAP := 32.0


static func seg_at(m: Dictionary, x: float) -> Variant:
	var segs: Variant = m.get("segs")
	if not (segs is Array):
		return null
	for s: Dictionary in segs:
		if x >= float(s["x0"]) and x <= float(s["x1"]):
			return s
	return null


## Nearest open-street x to `x` (at least `margin` px from any building,
## inside a gap at least 60 px wide). null when the street has no room.
static func street_spot(m: Dictionary, x: float, margin: float = 90.0) -> Variant:
	var segs: Array = (m.get("segs") as Array).duplicate() if m.get("segs") is Array else []
	segs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["x0"]) < float(b["x0"]))
	var gaps: Array = []
	var from := 260.0
	for s: Dictionary in segs:
		gaps.append([from, float(s["x0"]) - margin])
		from = float(s["x1"]) + margin
	gaps.append([from, SortieWorld.W - 140])
	var best: Variant = null
	for g: Array in gaps:
		var a: float = g[0]
		var b: float = g[1]
		if b - a < 60:
			continue
		var c := maxf(a, minf(b, x))
		if best == null or absf(c - x) < absf(float(best) - x):
			best = c
	return null if best == null else Js.rnd(best)


## Indoor test shared by lighting / ambience (all mission kinds).
static func is_indoor_at(m: Dictionary, x: float) -> bool:
	var b: Variant = DBiomes.BIOMES.get(m.get("biomeKey", ""))
	if b is Dictionary and (b as Dictionary).get("indoor", false):
		return true
	if m.get("segs") is Array:
		return seg_at(m, x) != null
	return m.get("indoorBiomeKey") != null and float(m.get("entranceX", 0)) > 0 and x >= float(m["entranceX"])


static func _pick(r: Rng.Mulberry, a: Array) -> Variant:
	return a[int(floor(r.next() * a.size()))]


## Replaces the generic sortie layout with the location's persistent one.
static func setup_city_mission(m: Dictionary, dest: Dictionary) -> void:
	var W := SortieWorld.W
	var seed0: int = int(dest["seed"]) if dest.get("seed") else 1
	var r := Rng.Mulberry.new(seed0)
	# Depths come from their own stream, so the rest of the layout stays
	# what the seed always gave.
	var rd := Rng.Mulberry.new((seed0 ^ 0x5bd1e995) & 0xFFFFFFFF)
	var street: Dictionary = DBiomes.BIOMES.get(dest.get("biome", ""), DBiomes.BIOMES["downtown"])
	var interiors: Array = dest["interiors"] if dest.get("interiors") is Array and (dest["interiors"] as Array).size() > 0 else ["office_interior"]
	var loot: float = float(dest["lootLeft"]) if dest.get("lootLeft") != null else 1.0

	# Buildings along the street.
	var nB: int = {S = 2, M = 3, L = 4}.get(dest.get("size", ""), 2)
	var span := W - 560 - 300
	var slot := span / nB
	var segs: Array = []
	for i in nB:
		var w := Js.rnd(minf(slot - 180, 420 + r.next() * 300))
		var x0 := Js.rnd(560 + i * slot + r.next() * maxf(0.0, slot - w - 160))
		segs.append({x0 = x0, x1 = x0 + w, biomeKey = _pick(r, interiors), locked = false, force = 0.0, id = i})
	# A locked building (never the first one), key hidden before it.
	var locked_seg: Variant = null
	if segs.size() >= 2 and r.next() < 0.7:
		locked_seg = segs[1 + int(floor(r.next() * (segs.size() - 1)))]
		locked_seg["locked"] = true
	# Assault on the Compact: the armory is the last building, always locked.
	if dest.get("faction", false) and segs.size() > 0:
		for s: Dictionary in segs:
			s["locked"] = false
		locked_seg = segs[segs.size() - 1]
		locked_seg["locked"] = true
	var key_hidden: bool = locked_seg != null and not dest.get("faction", false) and r.next() < 0.65

	# Doors to rooms in the back walls (press E at one to go in).
	var rdoors := Rooms.place_room_doors(segs, r, dest.get("locId"))

	var buildings: Array = []
	var platforms: Array = []
	var ladders: Array = []
	for s: Dictionary in segs:
		var w := float(s["x1"]) - float(s["x0"])
		var sx0 := float(s["x0"])
		buildings.append({x = sx0 + 30, w = w - 60, floorY = FLOOR_Y, biomeKey = s["biomeKey"]})
		platforms.append({x = sx0 + 70, y = FLOOR_Y, w = w - 140, type = "floor"})
		ladders.append({x = sx0 + Js.rnd(w * 0.22), yTop = FLOOR_Y, yBot = MGY, type = "stairs", slopeDir = 1})
		ladders.append({x = sx0 + Js.rnd(w * 0.78), yTop = FLOOR_Y, yBot = MGY, type = "stairs", slopeDir = -1})
	# A fire-escape ledge or two on the open street between buildings.
	for i in segs.size() - 1:
		var gap0 := float(segs[i]["x1"]) + 40
		var gap1 := float(segs[i + 1]["x0"]) - 40
		if gap1 - gap0 > 260 and r.next() < 0.6:
			var lx := gap0 + 30 + r.next() * (gap1 - gap0 - 220)
			var ly := MGY - 50 - r.next() * 15
			var lw := 130 + r.next() * 50
			platforms.append({x = lx, y = ly, w = lw, type = "ledge"})
			ladders.append({x = lx + 10, yTop = ly, yBot = MGY, type = "ladder", slopeDir = 1})

	var in_seg := func(x: float) -> Variant:
		for s: Dictionary in segs:
			if x >= float(s["x0"]) - 30 and x <= float(s["x1"]) + 30:
				return s
		return null
	# Containers / obstacles: street pieces between buildings, furniture inside.
	var obstacles: Array = []
	var x := 300 + r.next() * 80
	var street_obs: Array = street["obstacles"]
	while x < W - 140:
		if in_seg.call(x) == null:
			var t: String = _pick(r, street_obs)
			var srch: bool = DBiomes.SEARCHABLE_TYPES.has(t) and r.next() < 0.32
			obstacles.append(Depth.place_obstacle({x = Js.rnd(x), type = t, searchable = srch, searched = false}, rd))
		x += 200 + r.next() * 140
	for s: Dictionary in segs:
		var ib: Dictionary = DBiomes.BIOMES[s["biomeKey"]]
		var iobs: Array = ib["obstacles"]
		var ox := float(s["x0"]) + 70 + r.next() * 40
		while ox < float(s["x1"]) - 60:
			var t: String = _pick(r, iobs)
			var srch: bool = DBiomes.SEARCHABLE_TYPES.has(t) and r.next() < 0.6
			obstacles.append(Depth.place_obstacle({x = Js.rnd(ox), type = t, searchable = srch, searched = false}, rd))
			ox += 140 + r.next() * 110
	# What earlier visits took stays taken.
	for o: Dictionary in obstacles:
		if o["searchable"] and r.next() > loot:
			o["searched"] = true
			o["_preLooted"] = true
	if key_hidden:
		var before: Array = obstacles.filter(func(o: Dictionary) -> bool:
			return o["searchable"] and not o.get("_preLooted", false) and float(o["x"]) < float(locked_seg["x0"]) - 40)
		var holder: Variant = before[int(floor(r.next() * before.size()))] if before.size() > 0 else null
		if holder != null:
			holder["hasKey"] = true

	var props: Array = []
	var pstep := float(street["propsPerStep"])
	var px := pstep
	while px < W - 50:
		var s: Variant = in_seg.call(px)
		props.append({x = px + Js.rnd((r.next() - 0.5) * 60), depth = 0.0, type = DBiomes.BIOMES[s["biomeKey"]]["propType"] if s != null else street["propType"]})
		px += pstep

	# Behind a barricade the shelves are untouched: tearing it down costs
	# time and noise, so it pays more.
	var segw := {segs = segs}
	for o: Dictionary in obstacles:
		var s: Variant = seg_at(segw, float(o["x"]))
		if s != null and s["locked"]:
			o["rich"] = true
	for p: Dictionary in m["pickups"]:
		var s: Variant = seg_at(segw, float(p["x"]))
		if s != null and s["locked"] and (p["value"] is int or p["value"] is float) and p["type"] != "civilian" and p["type"] != "lostSoldier":
			p["value"] = int(Js.rnd(float(p["value"]) * DRewards.LOCKED_MUL))
	# Found weapons: deep in the street, inside a building (the locked
	# one first — that's where the good stuff is).
	var gear := DWeapons.roll_gear(str(dest.get("locId", "")), loot)
	for i in gear.size():
		var s: Dictionary = locked_seg if locked_seg != null and i == 0 else segs[segs.size() - 1 - (i % segs.size())]
		var gx := Js.rnd(float(s["x0"]) + 90 + Rng.rand() * maxf(20.0, float(s["x1"]) - float(s["x0"]) - 180))
		m["pickups"].append({id = Rng.uid(), x = gx, depth = Depth.any_depth(), type = "gear", item = gear[i], value = 1, collected = false, lane = 0})

	if dest.get("faction", false):
		Assault.setup_assault(m, dest, segs, locked_seg, int(m.get("wave", 1)))

	# Job targets (quests): the item / person sits in the last building
	# (the locked one if there is one), on the upper floor.
	var quests: Array = dest.get("quests", []) if dest.get("quests") is Array else []
	for i in quests.size():
		var q: Dictionary = quests[i]
		var s: Dictionary = locked_seg if locked_seg != null else segs[segs.size() - 1 - (i % segs.size())]
		var qx := Js.rnd(float(s["x0"]) + (float(s["x1"]) - float(s["x0"])) * (0.45 + 0.1 * i))
		if q["kind"] == "fetch":
			m["pickups"].append({id = Rng.uid(), x = qx, depth = 0.0, type = "quest", questId = q["id"], label = q["item"], value = 1, collected = false, lane = 0, _questUpper = true})
		elif q["kind"] == "rescue":
			m["rescuables"].append({id = Rng.uid(), name = q["person"], x = qx, depth = Depth.any_depth(), hp = 60.0, maxHp = 60.0, facing = -1, state = "idle", hurtTimer = 0.0, walkPhase = 0.0, questId = q["id"]})

	# Loot on the upper floors pays a bit more; some dead wait up there.
	for p: Dictionary in m["pickups"]:
		p.erase("standingY")
		var s: Variant = seg_at(segw, float(p["x"]))
		if p.get("_questUpper", false):
			p["standingY"] = FLOOR_Y - MGY
			continue
		if s != null and not p.get("fork", false) and p["type"] != "vaccine" and Rng.rand() < 0.38 and float(p["x"]) > float(s["x0"]) + 80 and float(p["x"]) < float(s["x1"]) - 80:
			p["standingY"] = FLOOR_Y - MGY
			p["depth"] = 0.0
			p["value"] = int(Js.rnd(float(p["value"] if p.get("value") else 1) * 1.4))
	for z: Dictionary in m["zombies"]:
		z["standingY"] = 0.0
		var s: Variant = seg_at(segw, float(z["x"]))
		if s != null and z["type"] != "tank" and z["type"] != "brute" and Rng.rand() < 0.25:
			z["standingY"] = FLOOR_Y - MGY
			z["depth"] = 0.0

	# Survivor camps set up on the street, not inside a building.
	var enc: Variant = m.get("encounter")
	if enc is Dictionary and seg_at(segw, float(enc["x"])) != null:
		var nx: Variant = street_spot(segw, float(enc["x"]), 140)
		if nx != null:
			var dx := float(nx) - float(enc["x"])
			enc["x"] = float(nx)
			for h: Dictionary in m.get("humans", []):
				h["x"] = float(h["x"]) + dx
			var cr: float = float(enc["clearRadius"]) if enc.get("clearRadius") else 220.0
			var zs: Array = m["zombies"]
			for i in range(zs.size() - 1, -1, -1):
				if absf(float(zs[i]["x"]) - float(enc["x"])) <= cr:
					zs.remove_at(i)

	m.merge({
		objective = "explore", fork = null, entranceX = 0.0, indoorBiomeKey = null,
		segs = segs, rdoors = rdoors, buildings = buildings, platforms = platforms, ladders = ladders, obstacles = obstacles, props = props, keys = 0, room = null,
	}, true)
	# Start next to the van, spread across the street.
	var d0 := Js.rnd(Depth.BAND / 2.0)
	var party: Array = [m["soldier"]]
	party.append_array(m.get("followers", []))
	for i in party.size():
		var p: Dictionary = party[i]
		p["x"] = 200.0 - i * 30
		p["depth"] = Depth.formation_depth(d0, i - 1)


static func _pack_at(m: Dictionary, xs: Array, standing_y: float = 0.0) -> void:
	for i in xs.size():
		var t := "runner" if i % 3 == 1 else "walker"
		var z: Dictionary = DZombies.ZTP[t]
		var zid := Rng.uid()
		var d := 0.0 if standing_y < 0 else Depth.any_depth()
		m["zombies"].append({
			id = zid, type = t, z = z, x = float(xs[i]), depth = d, hp = float(z["hp"]), maxHp = float(z["hp"]), spd = float(z["spd"]) * (0.85 + Rng.rand() * 0.3),
			state = "walk", facing = -1, walkPhase = Rng.rand() * 6, atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0,
			lane = 0, activated = true, standingY = standing_y,
		})
		m["activatedCount"] = int(m["activatedCount"]) + 1


## Container searched (called from the mission's search loop).
static func on_container_searched(m: Dictionary, o: Dictionary, now: float) -> void:
	# Gun racks / glass cases sometimes still hold a gun; lockers and
	# workbenches a melee weapon.
	var gun_box: bool = o["type"] == "gun-rack" or o["type"] == "glass-case"
	var melee_box: bool = o["type"] == "workbench" or o["type"] == "locker"
	if (gun_box and Rng.rand() < 0.12) or (melee_box and Rng.rand() < 0.1):
		var item: Dictionary
		if gun_box:
			item = {kind = "gun", w = DWeapons.FOUND_GUNS[Rng.pick(DWeapons.FOUND_GUNS.size())]}
		else:
			item = {kind = "melee", type = DWeapons.MELEE_FINDS[Rng.pick(DWeapons.MELEE_FINDS.size())]}
		var c: Dictionary = m["collected"]
		if not (c.get("gear") is Array):
			c["gear"] = []
		c["gear"].append(item)
		m["effects"].append({type = "txt", x = o["x"], y = MGY - 100 + Depth.dep(o), v = "%s %s!" % [Sortie.gear_icon(item), I18n.t(Sortie.gear_name(item)).to_upper()], col = "#ffd54a", at = now, dur = 2000.0})
	if not o.get("hasKey", false):
		return
	o["hasKey"] = false
	m["keys"] = int(m.get("keys", 0)) + 1
	m["soundQ"].append({t = "pickup", x = o["x"]})
	m["effects"].append({type = "txt", x = o["x"], y = MGY - 90 + Depth.dep(o), v = I18n.t("✂ BOLT CUTTERS"), col = "#ffd54a", at = now, dur = 2200.0})
	Radio.push_radio(m, "kill", {line = "Bolt cutters. That chained barricade will not hold now.", speaker = m["soldier"], cooldown = 0.0})


static func tick_city(m: Dictionary, now: float, dt: float, party: Array) -> void:
	if m.get("objective") != "explore":
		return
	var lead: Dictionary = m["soldier"]
	Rooms.tick_rooms(m, now, party)
	Heat.tick(m, now, dt)
	if m.get("room") != null:
		return                       # inside a room: the street is frozen
	if float(lead["x"]) > 520:
		m["_ventured"] = true

	# Barricades: the party can't get past until the chain is cut or the
	# barricade is torn down.
	for s: Dictionary in m.get("segs", []) if m.get("segs") is Array else []:
		if not s["locked"]:
			continue
		var x0 := float(s["x0"])
		for p: Dictionary in party:
			if float(p["x"]) > x0 - BAR_GAP and float(p["x"]) < float(s["x1"]):
				p["x"] = x0 - BAR_GAP
		var at_door: bool = float(lead["x"]) >= x0 - 50 and absf(Depth.sy(lead)) < 18
		if not at_door:
			continue
		if int(m.get("keys", 0)) > 0:
			m["keys"] = int(m["keys"]) - 1
			s["locked"] = false
			m["soundQ"].append({t = "reload", w = "pistol", dur = 300})
			m["effects"].append({type = "txt", x = x0, y = MGY - 100, v = I18n.t("✂ CHAIN CUT"), col = "#88ee99", at = now, dur = 1800.0})
			continue
		if float(s["force"]) == 0.0:
			Radio.push_radio(m, "deploy", {line = "Barricaded. Tearing it down, cover me!", speaker = lead, cooldown = 0.0})
			_pack_at(m, [x0 + 120, x0 + 170, x0 + 230])
			_pack_at(m, [maxf(40.0, x0 - 520), maxf(40.0, x0 - 470)])
		s["force"] = minf(1.0, float(s["force"]) + dt / FORCE_MS)
		if floor(now / 420.0) != floor((now - dt) / 420.0):
			m["soundQ"].append({t = "bhit", x = x0})
		if float(s["force"]) >= 1:
			s["locked"] = false
			m["soundQ"].append({t = "thud", x = x0})
			m["effects"].append({type = "txt", x = x0, y = MGY - 100, v = I18n.t("BARRICADE DOWN"), col = "#ffcc44", at = now, dur = 1800.0})

	# Leave: walk back to the van after heading out.
	if m.get("_ventured", false) and float(lead["x"]) < VAN_X + 80 and absf(Depth.sy(lead)) < 4:
		if not m.get("_leaveAt"):
			m["_leaveAt"] = now
		if now - float(m["_leaveAt"]) >= LEAVE_MS:
			# Only civilians who actually made it to the van count.
			var n := 0
			for r: Dictionary in m.get("rescuables", []):
				if r["state"] == "following" and float(r["hp"]) > 0 and float(r["x"]) < VAN_X + 320 and r.get("questId") == null:
					n += 1
			m["collected"]["rescuedCivs"] = n
			m["state"] = "won"
			m["endedAt"] = now
	else:
		m["_leaveAt"] = 0.0


## Keep the dead, civilians and survivors on their side of a barricade
## (after AI movement; the party is held back in tick_city). The dead
## stuck behind it pound on it instead of walking into it, and the
## barricade stops bullets both ways (see barricade_stops).
static func clamp_city(m: Dictionary) -> void:
	if not (m.get("segs") is Array):
		return
	for s: Dictionary in m["segs"]:
		if not s["locked"]:
			continue
		var x0 := float(s["x0"])
		var x1 := float(s["x1"])
		var k := "_in%d" % int(s["id"])
		var all: Array = (m["zombies"] as Array).duplicate()
		all.append_array(m.get("rescuables", []))
		all.append_array(m.get("humans", []))
		for z: Dictionary in all:
			if z["state"] == "dead" or float(z["hp"]) <= 0:
				continue
			if z.get(k) == null:
				z[k] = float(z["x"]) > x0 and float(z["x"]) < x1
			var zx := float(z["x"])
			if z[k]:
				var nx := maxf(x0 + BAR_GAP, minf(x1 - 14, zx))
				if z.get("type") and nx > zx and z.get("activated", false):     # pressed against the barricade
					z["state"] = "attack"
					z["facing"] = -1
					if Rng.rand() < 0.004:
						m["soundQ"].append({t = "bhit", x = x0})
				z["x"] = nx
			elif zx > x0 - BAR_GAP and zx < x1 + 14:
				z["x"] = x0 - BAR_GAP if zx < (x0 + x1) / 2 else x1 + 14


## A bullet whose path crosses a standing barricade stops in it. The
## path starts at the shooter (a muzzle can sit past the barricade line
## when its owner is pressed against it).
static func barricade_stops(m: Dictionary, b: Dictionary) -> bool:
	if b.get("ox") == null:
		b["ox"] = float(b["src"]["x"]) if b.get("src") is Dictionary else float(b["x"]) - float(b.get("dx", 0.0))
	if not (m.get("segs") is Array):
		return false
	for s: Dictionary in m["segs"]:
		if s["locked"] and (float(b["ox"]) - float(s["x0"])) * (float(b["x"]) - float(s["x0"])) <= 0:
			return true
	return false


## A standing barricade between two x positions (no shooting / biting
## through it).
static func barricade_between(m: Dictionary, xa: float, xb: float) -> bool:
	if not (m.get("segs") is Array):
		return false
	for s: Dictionary in m["segs"]:
		if s["locked"] and (xa - float(s["x0"])) * (xb - float(s["x0"])) < 0:
			return true
	return false


static func leave_progress(m: Dictionary, now: float) -> float:
	return minf(1.0, (now - float(m["_leaveAt"])) / LEAVE_MS) if m.get("_leaveAt") else 0.0
