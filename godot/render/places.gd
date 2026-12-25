class_name Places
## What each place of the city looks like: the street outside, the
## material and sign of its buildings, how its interiors are furnished.
## plan_of(m) lays the current world of a sortie out (buildings, what
## fills the gaps between them, lamps, fires), seeded by the place, for
## the painter (MissionBack) and the lights (MissionLights). It reads the
## positions of doors, stairs and floors from the mission: scenery never
## decides where anything is.

const MGY := Depth.MGY
## The upper storey's ceiling: above it the facade, below it the front is
## torn open.
const CUT_Y := 200.0
const PIER := 38.0

## street: town, medical, yard (industrial, military), highway, rooftop.
const THEMES := {
	"conv": {sign = "24/7 CORNER MART", neon = "#ff9a3c", front = "brick", wall = "#7a4a3c", awning = "#8a3030", rooms = ["store"], street = "town"},
	"diner": {sign = "ROSIE'S DINER", neon = "#ff5a6a", front = "sheet", wall = "#6e8088", awning = "#a03038", rooms = ["diner"], street = "town"},
	"pharm": {sign = "MERIDIAN PHARMACY", neon = "#4ae08a", front = "plaster", wall = "#7c8a80", awning = "#2c6a4c", rooms = ["pharmacy", "clinic"], street = "medical", cross = true},
	"resid": {sign = "ASHGROVE COURT", neon = "", front = "brick", wall = "#84503e", awning = "#5a4634", rooms = ["flat", "flat2"], street = "town", tall = true, balconies = true},
	"school": {sign = "EASTFIELD SCHOOL", neon = "", front = "brick", wall = "#8a5a40", awning = "#30506e", rooms = ["classroom", "corridor"], street = "medical", clock = true},
	"super": {sign = "HARVEST MARKET", neon = "#ffd048", front = "concrete", wall = "#767a70", awning = "#3a7040", rooms = ["market"], street = "town"},
	"gas": {sign = "ROUTE 9 FUEL", neon = "#ff7a30", front = "sheet", wall = "#7a5648", awning = "#a04a24", rooms = ["garage", "store"], street = "town", canopy = true},
	"hardware": {sign = "BOLT & TIMBER", neon = "#ffb050", front = "sheet", wall = "#6a6048", awning = "#7a5a28", rooms = ["workshop"], street = "yard"},
	"gunshop": {sign = "FRONTIER ARMS", neon = "#ff5030", front = "brick", wall = "#665044", awning = "#54402c", rooms = ["guns"], street = "yard"},
	"police": {sign = "POLICE STATION", neon = "#5a9aff", front = "concrete", wall = "#6c7480", awning = "#2a4478", rooms = ["police", "cells"], street = "town", tall = true},
	"clinic": {sign = "ST. AMARA CLINIC", neon = "#5ad0e0", front = "plaster", wall = "#80908e", awning = "#2a6870", rooms = ["clinic"], street = "medical", cross = true},
	"office": {sign = "HOLLIS TOWER", neon = "", front = "glass", wall = "#4c5e74", awning = "#33404e", rooms = ["office", "office2"], street = "town", tall = true},
	"precinct": {sign = "9TH PRECINCT", neon = "#5a9aff", front = "concrete", wall = "#626a70", awning = "#26406e", rooms = ["police", "cells", "guns"], street = "yard", tall = true},
	"hospital": {sign = "CENTRAL HOSPITAL", neon = "#ff5a50", front = "concrete", wall = "#84908e", awning = "#a03a34", rooms = ["ward", "clinic"], street = "medical", tall = true, cross = true},
	"mall": {sign = "GALLERIA NORTE", neon = "#e070e0", front = "glass", wall = "#5e586c", awning = "#6a3a70", rooms = ["boutique", "store", "diner"], street = "town", tall = true},
	"compound": {sign = "NORTHGATE", neon = "", front = "concrete", wall = "#5e6048", awning = "#4a4c30", rooms = ["barracks", "guns", "command"], street = "yard", wire = true},
	"depot": {sign = "DEPOT 4", neon = "", front = "sheet", wall = "#5a6266", awning = "#6a5a2a", rooms = ["warehouse", "garage"], street = "yard"},
	"highway": {sign = "REST STOP 17", neon = "#ffb050", front = "sheet", wall = "#66625a", awning = "#7a4a28", rooms = ["store", "diner", "garage"], street = "highway"},
	"finale_hospital": {sign = "CENTRAL HOSPITAL", neon = "#ff5a50", front = "concrete", wall = "#84908e", awning = "#a03a34", rooms = ["ward", "clinic"], street = "medical", tall = true, cross = true},
	"rooftop": {sign = "", neon = "", front = "concrete", wall = "#5a5e66", awning = "#33404e", rooms = ["office"], street = "rooftop"},
}
const FALLBACK := {downtown = "resid", hospital = "hospital", armory = "depot"}

## Interiors: wall (material, colour), dado (colour of the lower part),
## floor (material, colour), the pieces for the ground floor and
## upstairs, what hangs on the walls, lamp (colour), flag tint.
const INTERIORS := {
	store = {wall = [Scenery.PLASTER, "#8c8468"], dado = "#5c4a38", floor = [Scenery.FLOOR_TILES, "#7a7466"], ground = ["shelf", "till", "shelf", "freezer", "vending"], upper = ["boxes", "shelf", "table", "rack", "crates"], items = ["posters", "vent", "boarded", "graffiti", "clock"], lamp = "#ffe6b0"},
	diner = {wall = [Scenery.PLASTER, "#7e9a94"], dado = "#7e3630", floor = [Scenery.CHECKER, "#a49e90"], ground = ["booth", "stools", "counter", "booth", "vending"], upper = ["kitchen", "fridge", "table", "bed", "tv"], items = ["menu", "window", "clock", "posters", "picture"], lamp = "#ffd08a"},
	pharmacy = {wall = [Scenery.TILES, "#8ea69a"], dado = "#3e6e58", floor = [Scenery.FLOOR_TILES, "#7c8880"], ground = ["meds", "counter", "meds", "chairs", "meds"], upper = ["meds", "cabinet", "desk", "boxes", "meds"], items = ["cross", "posters", "cabinet_w", "window", "clock"], lamp = "#d8fff0"},
	flat = {wall = [Scenery.WALLPAPER, "#9a7a56"], dado = "#5c4230", floor = [Scenery.FLOORBOARDS, "#7c5636"], ground = ["sofa", "tv", "table", "kitchen", "books", "plant"], upper = ["bed", "books", "plant", "table", "sofa", "washer"], items = ["picture", "window", "mirror", "shelf_w", "clock", "hole"], lamp = "#ffcf8c"},
	flat2 = {wall = [Scenery.WALLPAPER, "#6e8478"], dado = "#48463a", floor = [Scenery.FLOORBOARDS, "#6e5238"], ground = ["kitchen", "fridge", "table", "washer", "sofa"], upper = ["bed", "clothes", "tv", "bed", "books"], items = ["window", "picture", "boarded", "graffiti", "shelf_w"], lamp = "#ffcf8c"},
	classroom = {wall = [Scenery.PLASTER, "#a4966a"], dado = "#4e6a5c", floor = [Scenery.FLOORBOARDS, "#84663e"], ground = ["desks", "books", "desks", "cabinet"], upper = ["desks", "bed", "books", "desks", "boxes"], items = ["blackboard", "kids", "map", "window", "clock"], lamp = "#fff0c0"},
	corridor = {wall = [Scenery.PLASTER, "#7e98a0"], dado = "#2e5468", floor = [Scenery.CHECKER, "#8e928c"], ground = ["lockers", "bench", "lockers", "vending", "lockers"], upper = ["books", "desks", "lockers", "chairs"], items = ["notice", "kids", "window", "graffiti", "exit"], lamp = "#eaf4ff"},
	market = {wall = [Scenery.PLASTER, "#98a07a"], dado = "#3e6640", floor = [Scenery.FLOOR_TILES, "#848474"], ground = ["shelf", "freezer", "shelf", "till", "freezer", "shelf"], upper = ["pallet", "rack", "crates", "desk", "pallet"], items = ["posters", "duct", "vent", "exit", "boarded"], lamp = "#f4ffe0"},
	garage = {wall = [Scenery.CONCRETE, "#7c6e5e"], dado = "#8a4a22", floor = [Scenery.EARTH, "#4c4640"], ground = ["lift", "tools", "tyres", "barrels"], upper = ["tyres", "rack", "boxes", "desk", "crates"], items = ["posters", "pipes", "vent", "hole"], lamp = "#ffd490"},
	workshop = {wall = [Scenery.PLANKS, "#8a6640"], dado = "#5a4024", floor = [Scenery.EARTH, "#54463a"], ground = ["tools", "crates", "rack", "tools", "barrels"], upper = ["rack", "crates", "generator", "pallet"], items = ["posters", "pipes", "window", "shelf_w"], lamp = "#ffcc80"},
	guns = {wall = [Scenery.PLANKS, "#6a4e36"], dado = "#3e3024", floor = [Scenery.FLOORBOARDS, "#5c4632"], ground = ["guns", "till", "guns", "crates"], upper = ["rack", "crates", "bunk", "guns"], items = ["flag", "poster", "boarded", "shelf_w"], lamp = "#ffc070", flag = "#6a3020"},
	police = {wall = [Scenery.PLASTER, "#8a8c78"], dado = "#34486a", floor = [Scenery.FLOOR_TILES, "#707064"], ground = ["desk", "cabinet", "desk", "chairs", "lockers"], upper = ["desk", "cabinet", "guns", "desk", "books"], items = ["wanted", "notice", "map", "window", "clock"], lamp = "#e8f0d8"},
	cells = {wall = [Scenery.TILES, "#84908c"], dado = "#4e5a62", floor = [Scenery.FLOOR_TILES, "#66686a"], ground = ["bars", "bench", "bars", "desk"], upper = ["lockers", "bench", "bars", "cabinet"], items = ["wanted", "vent", "pipes", "graffiti", "exit"], lamp = "#e0ecf0"},
	clinic = {wall = [Scenery.TILES, "#92aaa4"], dado = "#3c747a", floor = [Scenery.FLOOR_TILES, "#7e8a86"], ground = ["chairs", "sink", "hospital_bed", "xray", "curtain"], upper = ["hospital_bed", "curtain", "cabinet", "meds"], items = ["cross", "chart", "cabinet_w", "window", "posters"], lamp = "#d8f8ff"},
	ward = {wall = [Scenery.PLASTER, "#8eaaa6"], dado = "#2e6468", floor = [Scenery.FLOOR_TILES, "#828c88"], ground = ["hospital_bed", "curtain", "sink", "hospital_bed", "meds", "chairs"], upper = ["hospital_bed", "curtain", "hospital_bed", "xray", "cabinet"], items = ["chart", "window", "exit", "cross", "vent", "cabinet_w"], lamp = "#d4f4ff"},
	office = {wall = [Scenery.PLASTER, "#77839a"], dado = "#3a4660", floor = [Scenery.FLOOR_TILES, "#5c6472"], ground = ["desk", "plant", "chairs", "cooler", "desk"], upper = ["desk", "cabinet", "desk", "plant", "books"], items = ["window", "chart", "clock", "duct", "map"], lamp = "#e4eeff"},
	office2 = {wall = [Scenery.PLASTER, "#8e8674"], dado = "#50463c", floor = [Scenery.FLOORBOARDS, "#6a5440"], ground = ["cabinet", "desk", "vending", "sofa", "plant"], upper = ["desk", "desk", "cabinet", "books"], items = ["window", "graffiti", "board", "vent", "notice"], lamp = "#f0ecd8"},
	boutique = {wall = [Scenery.PLASTER, "#94809a"], dado = "#4c3e58", floor = [Scenery.FLOOR_TILES, "#8a8490"], ground = ["clothes", "till", "clothes", "plant", "clothes"], upper = ["boxes", "clothes", "rack", "sofa"], items = ["posters", "mirror", "vent", "graffiti", "exit"], lamp = "#ffe4f4"},
	barracks = {wall = [Scenery.CONCRETE, "#7c7a62"], dado = "#4a5034", floor = [Scenery.FLOORBOARDS, "#5e5038"], ground = ["bunk", "lockers", "crates", "bunk", "table"], upper = ["bunk", "bunk", "lockers", "generator"], items = ["flag", "notice", "boarded", "poster", "pipes"], lamp = "#ffd090", flag = "#4a5428"},
	command = {wall = [Scenery.CONCRETE, "#6c6e60"], dado = "#3e4634", floor = [Scenery.FLOOR_TILES, "#5e5e54"], ground = ["radio", "desk", "crates", "generator", "cabinet"], upper = ["radio", "bunk", "desk", "guns"], items = ["map", "flag", "panel", "notice", "duct"], lamp = "#ffe0a0", flag = "#6a2a20"},
	warehouse = {wall = [Scenery.SHEET, "#6a7478"], dado = "#8a6a20", floor = [Scenery.EARTH, "#56524c"], ground = ["rack", "pallet", "forklift", "rack", "barrels", "crates"], upper = ["crates", "pallet", "rack", "generator"], items = ["pipes", "vent", "panel", "duct", "exit"], lamp = "#ffe0a0"},
	# The rooms behind doors (Rooms.ROOM_KINDS).
	apartment = {wall = [Scenery.WALLPAPER, "#96764e"], dado = "#5a4030", floor = [Scenery.FLOORBOARDS, "#7c5636"], ground = ["kitchen", "fridge", "table", "sofa", "tv", "books", "bed", "plant"], upper = [], items = ["picture", "window", "mirror", "clock", "shelf_w", "window", "hole"], lamp = "#ffca84"},
	storage = {wall = [Scenery.BRICK, "#7c5a44"], dado = "#54443a", floor = [Scenery.EARTH, "#5a4e42"], ground = ["rack", "crates", "shelf", "pallet", "rack", "barrels", "boxes", "tools"], upper = [], items = ["pipes", "vent", "poster", "duct", "panel", "exit"], lamp = "#ffc87c"},
	office_room = {wall = [Scenery.PLASTER, "#77839a"], dado = "#3c4860", floor = [Scenery.FLOOR_TILES, "#5e6674"], ground = ["desk", "cabinet", "books", "desk", "plant", "sofa", "desk", "cooler"], upper = [], items = ["window", "board", "clock", "chart", "window", "map", "vent"], lamp = "#e4eeff"},
	clinic_room = {wall = [Scenery.TILES, "#92aaa4"], dado = "#3c747a", floor = [Scenery.FLOOR_TILES, "#7e8a86"], ground = ["sink", "curtain", "hospital_bed", "meds", "xray", "cabinet", "curtain", "hospital_bed"], upper = [], items = ["cross", "chart", "cabinet_w", "posters", "vent", "chart", "clock"], lamp = "#d8f8ff"},
	lockers_room = {wall = [Scenery.TILES, "#8c9094"], dado = "#36506e", floor = [Scenery.FLOOR_TILES, "#6e7274"], ground = ["lockers", "bench", "lockers", "sink", "lockers", "chairs", "lockers"], upper = [], items = ["notice", "mirror", "vent", "wanted", "pipes", "clock"], lamp = "#e6ecd6"},
	armory_room = {wall = [Scenery.CONCRETE, "#746a58"], dado = "#4c4a30", floor = [Scenery.FLOOR_TILES, "#565248"], ground = ["guns", "crates", "rack", "guns", "barrels", "guns", "crates"], upper = [], items = ["flag", "panel", "duct", "poster", "map", "pipes"], lamp = "#ffc070", flag = "#6a3020"},
}
const ROOM_INTERIOR := {apartment = "apartment", storage = "storage", office = "office_room", clinic = "clinic_room", lockers = "lockers_room", armory = "armory_room"}


static func theme_id(m: Dictionary) -> String:
	var dest: Dictionary = m["dest"] if m.get("dest") is Dictionary else {}
	match dest.get("_vaccineSegment"):
		"highway":
			return "highway"
		"hospital":
			return "finale_hospital"
		"rooftop":
			return "rooftop"
	var id: Variant = dest.get("locId")
	if id is String and THEMES.has(id):
		return id
	return FALLBACK.get(m.get("biomeKey"), "resid")


static func theme_of(m: Dictionary) -> Dictionary:
	return THEMES[theme_id(m)]


# ── The plan of a world ────────────────────────────────────────────

static var _plans: Dictionary[String, Dictionary] = {}


## Lays out the current world (street or room) of `m`. Cached by the
## screen's key (m._viewKey), computed afresh for a mission without one.
static func plan_of(m: Dictionary) -> Dictionary:
	var room: Variant = m.get("room")
	var key := ""
	if m.get("_viewKey") is String:
		key = str(m["_viewKey"]) + ("|r%d" % int(room["door"]["id"]) if room is Dictionary else "")
		if _plans.has(key):
			return _plans[key]
	var pl := _plan(m)
	if key != "":
		if _plans.size() > 24:
			_plans.clear()
		_plans[key] = pl
	return pl


static func _plan(m: Dictionary) -> Dictionary:
	var W := float(m["W"])
	var id := theme_id(m)
	var th: Dictionary = THEMES[id]
	var dest: Dictionary = m["dest"] if m.get("dest") is Dictionary else {}
	var seed := int(dest.get("seed", 0)) if dest.get("seed") != null else 0
	seed = (seed ^ (Humanoid.hash_of(id) & 0x7FFFFFFF)) + int(W)
	var room: Variant = m.get("room")
	if room is Dictionary:
		var d: Dictionary = room["door"]
		return {kind = "room", W = W, theme = th, id = id, seed = int(d["seed"]), interior = ROOM_INTERIOR.get(d["kind"], "storage"), door = d,
			lamps = _room_lamps(int(d["seed"])), buildings = [], gaps = [], fires = [], street = th["street"]}
	if th["street"] == "rooftop":
		return {kind = "rooftop", W = W, theme = th, id = id, seed = seed, buildings = [], gaps = [], street = "rooftop", fires = [], lamps = _roof_lamps(W)}
	var r := Skyline.rng(seed)
	var buildings: Array = []
	var segs: Array = []
	if m.get("segs") is Array:
		segs = m["segs"]
	elif m.get("indoorBiomeKey") != null and float(m.get("entranceX", 0)) > 0:
		segs = [{x0 = float(m["entranceX"]), x1 = W + 60.0}]
	elif DBiomes.BIOMES.get(m.get("biomeKey", ""), {}).get("indoor", false):
		segs = [{x0 = -60.0, x1 = W + 60.0}]
	var lamps: Array = []
	for i in segs.size():
		var x0 := float(segs[i]["x0"])
		var x1 := float(segs[i]["x1"])
		var rooms: Array = th["rooms"]
		var b := {x0 = x0, x1 = x1, i = i, seed = r.randi(), interior = rooms[(i + seed) % rooms.size()], sign = th["sign"] if i == 0 or r.randf() < 0.4 else "",
			top = Skyline.rf(r, -6.0, 26.0) if th.get("tall", false) else Skyline.rf(r, 46.0, 104.0), floor = null, stairs = [], doors = []}
		for p: Dictionary in m.get("platforms", []):
			if p["type"] == "floor" and float(p["x"]) >= x0 - 1 and float(p["x"]) < x1:
				b["floor"] = p
		for l: Dictionary in m.get("ladders", []):
			if l["type"] == "stairs" and float(l["x"]) >= x0 and float(l["x"]) <= x1:
				b["stairs"].append(l)
		if m.get("rdoors") is Array:
			for d: Dictionary in m["rdoors"]:
				if float(d["x"]) >= x0 and float(d["x"]) <= x1:
					b["doors"].append(d)
		buildings.append(b)
		lamps.append_array(_building_lamps(b))
	# What stands between the buildings.
	var gaps: Array = []
	var fires: Array = []
	var from := -60.0
	var stops := buildings.map(func(b: Dictionary) -> Array: return [float(b["x0"]) - PIER, float(b["x1"]) + PIER])
	stops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	stops.append([W + 60.0, W + 60.0])
	for s: Array in stops:
		if float(s[0]) - from > 12:
			_fill_gap(gaps, fires, r, from, float(s[0]), str(th["street"]))
		from = maxf(from, float(s[1]))
	var out := {kind = "street", W = W, theme = th, id = id, seed = seed, buildings = buildings, gaps = gaps, lamps = lamps, fires = fires, street = th["street"]}
	DistrictArt.plan_dress(out, DistrictArt.of(m))
	return out


## Pieces of a stretch of street: {t (kind), x, w, seed, h}.
static func _fill_gap(gaps: Array, fires: Array, r: RandomNumberGenerator, x0: float, x1: float, street: String) -> void:
	var x := x0
	var kinds: Array = {
		town = ["shop", "house", "alley", "shop", "house", "lot"], medical = ["house", "lot", "wall", "shop", "alley"],
		yard = ["shed", "yard", "wall", "shed", "tanks"], highway = ["rail", "rail", "rail", "billboard", "rail"],
	}[street]
	var last := ""
	while x < x1 - 1:
		var t: String = kinds[r.randi() % kinds.size()]
		if t == last and street != "highway":
			t = kinds[(kinds.find(t) + 1) % kinds.size()]
		var w: float = Skyline.rf(r, 70, 110) if t == "alley" else Skyline.rf(r, 120, 210)
		if x1 - (x + w) < 60:
			w = x1 - x
		gaps.append({t = t, x = x, w = w, seed = r.randi(), h = Skyline.rf(r, 110, 190)})
		if t in ["alley", "lot", "yard", "rail"] and w > 60 and r.randf() < 0.45:
			fires.append({x = x + w * Skyline.rf(r, 0.35, 0.65), seed = r.randf() * 6.0})
		last = t
		x += w


## Lamps: {x, y, col, on (0..1), flick, drop (how far the light falls)}.
static func _building_lamps(b: Dictionary) -> Array:
	var out: Array = []
	var r := Skyline.rng(int(b["seed"]) ^ 77)
	var col := Color(INTERIORS[b["interior"]]["lamp"])
	var x0 := float(b["x0"]) + 60
	var x1 := float(b["x1"]) - 60
	var n := maxi(2, int((x1 - x0) / 170.0))
	for i in n:
		var x := lerpf(x0, x1, (i + 0.5) / n)
		var v := r.randf()
		out.append({x = x, y = CUT_Y + 16, col = col, on = 0.0 if v < 0.30 and i % 2 == 1 else 1.0, flick = v > 0.82, drop = 100.0})
		v = r.randf()
		out.append({x = x + 34, y = MGY - 66, col = col, on = 0.0 if v < 0.24 and i % 2 == 0 else 1.0, flick = v > 0.84, drop = 62.0})
	return out


static func _room_lamps(seed: int) -> Array:
	var r := Skyline.rng(seed ^ 77)
	var out: Array = []
	for i in 4:
		var v := r.randf()
		out.append({x = 160.0 + i * 200.0, y = ROOM_LAMP_Y, col = Color.WHITE, on = 0.0 if v < 0.2 and i != 1 else 1.0, flick = v > 0.8, drop = 190.0})
	return out


const ROOM_LAMP_Y := 206.0


static func _roof_lamps(W: float) -> Array:
	var out: Array = []
	var x := 180.0
	while x < W:
		out.append({x = x, y = MGY - 118, col = Color("#dce8ff"), on = 1.0, flick = int(x) % 3 == 0, drop = 118.0})
		x += 420.0
	return out


## Where a prop hung inside a building (sign, flag, poster) shows: moved
## in from the wall piers, which would cut it.
static func hung_x(plan: Dictionary, x: float) -> float:
	for b: Dictionary in plan["buildings"]:
		if x > float(b["x0"]) - 40 and x < float(b["x1"]) + 40:
			return clampf(x, float(b["x0"]) + 66, float(b["x1"]) - 66)
	return x


## Brightness of a lamp now.
static func lamp_now(l: Dictionary, now: float) -> float:
	var on: float = l["on"]
	if on > 0.0 and l["flick"]:
		var s := sin(now / 310.0 + float(l["x"])) * sin(now / 83.0 + float(l["x"]) * 0.3)
		return on * (0.18 if s > 0.45 else 0.86 + 0.14 * s)
	return on


## The stretches of the street under a roof: [[x0, x1], …].
static func roofed(m: Dictionary) -> Array:
	var plan := plan_of(m)
	if not plan.has("roofed"):
		plan["roofed"] = (plan["buildings"] as Array).map(func(b: Dictionary) -> Array: return [b["x0"], b["x1"]])
	return plan["roofed"]
