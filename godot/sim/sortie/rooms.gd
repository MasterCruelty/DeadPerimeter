class_name Rooms
## Enterable rooms off the street (port of src/update/rooms.js; explore
## missions, see city_mission.gd).
##
## Some buildings have doors in their back wall on the ground floor.
## Stand at one and press E to go in: the party leaves the street for a
## small one-screen room with its own dead, containers and loot. E at
## the exit door brings everyone back out where they went in.
##
## A room is a mission "world" of its own: entering swaps the street's
## world fields (zombies, pickups, obstacles, platforms...) for the
## room's, so the whole mission engine — movement, combat, searching,
## lighting — runs in it unchanged. The street is frozen meanwhile.
## What happens in a room stays: going back in finds it as you left it.

const ROOM_W := 900.0
const ROOM_EXIT_X := 70.0
const DOOR_REACH := 34.0
const MGY := Depth.MGY

## What a room can be, by the building it opens off.
const ROOM_KINDS := {
	apartment = {label = "APT", name = "Apartment", biome = "apartment_interior", box = ["desk", "locker", "crate"], loot = ["food", "food", "medicine"], door = "#5a3a24"},
	storage = {label = "STORAGE", name = "Storage room", biome = "armory_interior", box = ["crate", "ammo-crate", "workbench"], loot = ["materials", "ammo", "turretAmmo", "food"], door = "#4a4e48"},
	office = {label = "OFFICE", name = "Office", biome = "office_interior", box = ["desk", "filing-cabinet", "photocopier"], loot = ["materials", "medicine", "ammo"], door = "#6a6250"},
	clinic = {label = "CLINIC", name = "Treatment room", biome = "clinic_interior", box = ["medkit", "filing-cabinet", "locker"], loot = ["medicine", "medicine", "food"], door = "#d8dcd0"},
	lockers = {label = "LOCKERS", name = "Locker room", biome = "police_interior", box = ["locker", "evidence-box", "desk"], loot = ["ammo", "materials", "sniperAmmo"], door = "#3a4458"},
	armory = {label = "ARMS", name = "Arms locker", biome = "armory_interior", box = ["gun-rack", "glass-case", "ammo-crate"], loot = ["ammo", "ammo", "sniperAmmo", "turretAmmo"], door = "#3a3a30"},
}
const BY_BUILDING := {
	office_interior = ["office", "apartment", "storage", "clinic"],
	police_interior = ["lockers", "office", "storage"],
	armory_interior = ["armory", "storage", "apartment"],
}
const MEDICAL := ["clinic", "hospital", "pharm"]


## Doors along the street (called from setup_city_mission with its
## seeded stream).
static func place_room_doors(segs: Array, r: Rng.Mulberry, loc_id: Variant) -> Array:
	var doors: Array = []
	for s: Dictionary in segs:
		var w := float(s["x1"]) - float(s["x0"])
		if r.next() > 0.8:
			continue
		var n := 2 if w >= 560 and r.next() < 0.45 else 1
		for k in n:
			# Clear of the stairs (22% / 78% of the width) and of each other.
			var f := 0.42 + r.next() * 0.16 if n == 1 else (0.36 if k == 0 else 0.6) + r.next() * 0.05
			var pool: Array = BY_BUILDING.get(s["biomeKey"], BY_BUILDING["office_interior"])
			var kind: String = pool[int(floor(r.next() * pool.size()))]
			if MEDICAL.has(loc_id) and r.next() < 0.5:
				kind = "clinic"
			doors.append({id = doors.size(), x = Js.rnd(float(s["x0"]) + w * f), seg = s["id"], kind = kind,
				num = 1 + int(floor(r.next() * 9)) + 10 * (int(s["id"]) + 1), seed = int(floor(r.next() * 1e9)), visited = false, world = null})
	return doors


static func _zt(t: String) -> Dictionary:
	return DZombies.ZTP[t]


## First visit: furnish the room (seeded, so the same door always holds
## the same room), scaled by what is left at the location and how
## infested it is.
static func _build_room(m: Dictionary, door: Dictionary) -> Dictionary:
	var r := Rng.Mulberry.new(int(door["seed"]))
	var K: Dictionary = ROOM_KINDS[door["kind"]]
	var dest: Dictionary = m.get("dest", {})
	var loot_left: float = float(dest["lootLeft"]) if dest.get("lootLeft") != null else 1.0
	var infest: float = float(dest["infest"]) if dest.get("infest") != null else 0.5
	var obstacles: Array = []
	var pickups: Array = []
	var zombies: Array = []
	var n_box := 2 + int(floor(r.next() * 3))
	var boxes: Array = K["box"]
	var loots: Array = K["loot"]
	for i in n_box:
		var x := Js.rnd(230 + i * (560.0 / n_box) + r.next() * 60)
		var t: String = boxes[int(floor(r.next() * boxes.size()))]
		# A detour off the street pays like a locked building.
		var dd := Js.rnd(2 + r.next() * 10)
		obstacles.append({x = x, depth = dd, type = t, searchable = true, searched = r.next() > 0.25 + 0.75 * loot_left, rich = true})
	for o: Dictionary in obstacles:
		if o["searched"]:
			o["_preLooted"] = true
	var n_pick := 1 + int(floor(r.next() * 2)) if r.next() < 0.25 + 0.6 * loot_left else 0
	var wave := int(m.get("wave", 1))
	var vmul := float(m.get("valueMul", 1.0)) * 1.2
	for i in n_pick:
		var type: String = loots[int(floor(r.next() * loots.size()))]
		var x := Js.rnd(380 + r.next() * 420)
		var d := Depth.any_depth(8, Depth.ROOM_BAND - 6, r)
		pickups.append({id = Rng.uid(), x = x, depth = d, type = type, value = DRewards.pickup_value(type, wave, 0.8, 1.0, vmul), collected = false, lane = 0})
	if r.next() < 0.14 * loot_left:
		var item: Dictionary
		if r.next() < 0.5:
			item = {kind = "gun", w = DWeapons.FOUND_GUNS[int(floor(r.next() * DWeapons.FOUND_GUNS.size()))]}
		else:
			item = {kind = "melee", type = DWeapons.MELEE_FINDS[int(floor(r.next() * DWeapons.MELEE_FINDS.size()))]}
		var gx := Js.rnd(600 + r.next() * 200)
		pickups.append({id = Rng.uid(), x = gx, depth = Depth.any_depth(8, Depth.ROOM_BAND - 6, r), type = "gear", item = item, value = 1, collected = false, lane = 0})
	var n_z := int(Js.rnd(r.next() * (1 + 4 * infest)))
	for i in n_z:
		var t := "runner" if r.next() < 0.2 else "walker"
		var z := _zt(t)
		var zid := Rng.uid()
		var zx := Js.rnd(420 + r.next() * 420)
		var zd := Depth.any_depth(6, Depth.ROOM_BAND - 6, r)
		var spd := float(z["spd"]) * (0.85 + r.next() * 0.3)
		zombies.append({id = zid, type = t, z = z, x = zx, depth = zd, hp = float(z["hp"]), maxHp = float(z["hp"]), spd = spd,
			state = "idle", facing = -1, walkPhase = r.next() * 6, atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0, lane = 0, activated = false, standingY = 0.0})
	# Now and then a grenade (moves.gd), mostly in military stock.
	if r.next() < (0.35 if ["storage", "armory", "lockers"].has(door["kind"]) else 0.08) * (0.5 + 0.5 * loot_left):
		var nx := Js.rnd(300 + r.next() * 480)
		pickups.append({id = Rng.uid(), x = nx, depth = Depth.any_depth(8, Depth.ROOM_BAND - 6, r), type = "grenade", value = 1, collected = false, lane = 0})
	return {
		W = ROOM_W, biomeKey = K["biome"], segs = null, buildings = [], platforms = [], ladders = [], props = [],
		obstacles = obstacles, pickups = pickups, zombies = zombies, hazards = [], humans = [], rescuables = [], encounter = null, side = null, alarm = null,
		entranceX = 0.0, indoorBiomeKey = null, fork = null, rdoors = [],
	}


const WORLD_KEYS := ["W", "biomeKey", "segs", "buildings", "platforms", "ladders", "props", "obstacles", "pickups", "zombies",
	"hazards", "humans", "rescuables", "encounter", "side", "alarm", "entranceX", "indoorBiomeKey", "fork", "rdoors", "cameraX"]


static func _take(m: Dictionary) -> Dictionary:
	var out := {}
	for k: String in WORLD_KEYS:
		out[k] = m.get(k)
	return out


## Lined up at a door: the lead in front of it, the others fanned out
## across the band behind.
static func _place_party(party: Array, x: float, dir: int, d0: float) -> void:
	for i in party.size():
		var p: Dictionary = party[i]
		p["x"] = x - dir * i * 28
		p["facing"] = dir
		p["standingY"] = 0.0
		p["jumpY"] = 0.0
		p["vy"] = 0.0
		p["climbing"] = null
		p["depth"] = Depth.formation_depth(d0, i - 1, Depth.ROOM_BAND)
		p.erase("_aimDepth")


static func enter_room(m: Dictionary, door: Dictionary, party: Array, now: float) -> void:
	if m.get("room") != null:
		return
	if door.get("world") == null:
		door["world"] = _build_room(m, door)
	var street := _take(m)
	m.merge(door["world"], true)
	m["cameraX"] = 0.0
	m["bullets"] = []
	m["room"] = {door = door, street = street, enteredAt = now}
	SortieWorld.set_mission_width(m["W"])
	_place_party(party, ROOM_EXIT_X + 60, 1, 16)
	_hide_fallen(m, true)
	var K: Dictionary = ROOM_KINDS[door["kind"]]
	m["soundQ"].append({t = "door", x = ROOM_EXIT_X})
	m["effects"].append({type = "txt", x = ROOM_EXIT_X + 120, y = MGY - 110, v = "🚪 " + I18n.t(K["name"]).to_upper() + ("" if door["visited"] else I18n.t(" — CHECK IT")), col = "#e8d8b0", at = now, dur = 1800.0})
	door["visited"] = true


static func exit_room(m: Dictionary, party: Array, now: Variant = null) -> void:
	if m.get("room") == null:
		return
	var rm: Dictionary = m["room"]
	var door: Dictionary = rm["door"]
	door["world"] = _take(m)
	m.merge(rm["street"], true)
	m["bullets"] = []
	m["room"] = null
	SortieWorld.set_mission_width(m["W"])
	_place_party(party, float(door["x"]), -1, 12)
	_hide_fallen(m, false)
	# The street is frozen while you're inside: the clock of an SOS or a crate waits too.
	var sd: Variant = m.get("side")
	if now != null and sd is Dictionary and MissionExtras.CLOCKED.has(sd["type"]) and sd["state"] == "active":
		sd["timeLimit"] = float(sd["timeLimit"]) + float(now) - float(rm["enteredAt"])
	if now != null:
		m["soundQ"].append({t = "door", x = door["x"]})


## Fallen squad members stay where they fell: hide street corpses while
## inside a room, and leave the ones who fell in a room inside it.
static func _hide_fallen(m: Dictionary, entering: bool) -> void:
	var all: Array = [m["soldier"]]
	all.append_array(m.get("followers", []))
	for p: Variant in all:
		if not (p is Dictionary) or (float(p["hp"]) > 0 and p["state"] != "dead"):
			continue
		if entering:
			if p.get("_streetX") == null:
				p["_streetX"] = p["x"]
				p["x"] = -9999.0
		elif p.get("_streetX") != null:
			p["x"] = p["_streetX"]
			p.erase("_streetX")
		else:
			p["x"] = -9999.0


## The door the lead is standing at (street: the door dict), the exit
## ("exit", in a room), or null.
static func door_at(m: Dictionary) -> Variant:
	var s: Variant = m.get("soldier")
	# Doors are in the back wall: reach them from the back of the band.
	if not (s is Dictionary) or absf(Depth.sy(s)) >= 18 or Depth.dep(s) > Depth.BACK_REACH:
		return null
	if m.get("room") != null:
		return "exit" if float(s["x"]) < ROOM_EXIT_X + DOOR_REACH + 30 else null
	for d: Dictionary in m.get("rdoors", []) if m.get("rdoors") is Array else []:
		if absf(float(s["x"]) - float(d["x"])) < DOOR_REACH:
			return d
	return null


static func tick_rooms(m: Dictionary, now: float, party: Array) -> void:
	if not m.get("inputInteract", false):
		return
	m["inputInteract"] = false
	var d: Variant = door_at(m)
	if d is String:
		exit_room(m, party, now)
	elif d is Dictionary:
		enter_room(m, d, party, now)


## Mission over while inside: put everyone back on the street so the
## result (location loot, infestation, assault outcome) reads the street.
static func leave_room_if_inside(m: Dictionary) -> void:
	if m.get("room") != null:
		var party: Array = [m["soldier"]]
		party.append_array(m.get("followers", []))
		exit_room(m, party)


static func room_kind(door: Dictionary) -> Dictionary:
	return ROOM_KINDS[door["kind"]]


static func room_biome(m: Dictionary) -> Variant:
	if m.get("room") == null:
		return null
	return DBiomes.BIOMES.get(ROOM_KINDS[m["room"]["door"]["kind"]]["biome"])
