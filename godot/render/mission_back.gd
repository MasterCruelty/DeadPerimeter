class_name MissionBack
## The sortie world behind the actors: sky and distant city at their
## parallax, then the street with everything that stands in it, baked in
## chunks of CHUNK world pixels (Scenery.bake). Places.plan_of says what
## is where; BuildingArt, GapArt, StreetArt and RoomArt paint it. Chunks
## around the camera are painted ahead, one per frame, and kept until the
## party leaves the street (Scenery.memory says what that holds).
##
## Drawn live: flames and smoke, lamps that flicker, door lamps, dust in
## the light, the barricade gates, the goal beam, hazards and the lead's
## flashlight. Canvas2D in world coordinates (the caller sets the
## camera).

const MGY := Depth.MGY
const CH := 530.0
const CHUNK := 480.0
const FAR := 0.12
const MID := 0.30
const SKY_H := MGY - 20.0

## Colours of the night over each kind of street: sky top, middle,
## horizon, glow of the fires, tint of the distant city.
const NIGHT := {
	town = ["#070914", "#1c1a30", "#4e3038", "#ff5a20", "#2a2440"],
	medical = ["#05101c", "#10303f", "#2f5a64", "#ff8a4a", "#1c3a4a"],
	yard = ["#0a0c0c", "#23281f", "#575038", "#ffa030", "#2e3428"],
	highway = ["#080814", "#281e34", "#6a3a34", "#ff5a18", "#302540"],
	rooftop = ["#060a18", "#142444", "#3a4a72", "#ff7030", "#202f52"],
}


static func _rect(g: Canvas2D, col: Variant, x: float, y: float, w: float, h: float) -> void:
	g.fill_style = Css.c(col)
	g.fill_rect(x, y, w, h)


static func _circle(g: Canvas2D, col: Variant, x: float, y: float, r: float) -> void:
	g.fill_style = Css.c(col)
	g.begin_path()
	g.arc(x, y, r, 0, TAU)
	g.fill()


static func _ellipse(g: Canvas2D, col: Variant, x: float, y: float, rx: float, ry: float, rot: float = 0.0) -> void:
	g.fill_style = Css.c(col)
	g.begin_path()
	g.ellipse(x, y, rx, ry, rot, 0, TAU)
	g.fill()


static func _text(g: Canvas2D, s: String, x: float, y: float, font: String, col: Variant, align: String = "center") -> void:
	g.font = font
	g.fill_style = Css.c(col)
	g.text_align = align
	g.fill_text(s, x, y)
	g.text_align = "left"


static func biome_of(key: Variant) -> Dictionary:
	return DBiomes.BIOMES.get(key, DBiomes.BIOMES[DBiomes.DEFAULT_BIOME]) if key != null else DBiomes.BIOMES[DBiomes.DEFAULT_BIOME]


# ── Frame ──────────────────────────────────────────────────────────

static func _k() -> float:
	return minf(SpriteCache.screen_scale(), Scenery.max_k())


static func _tex(g: Canvas2D, t: Texture2D, r: Rect2, a: float = 1.0) -> void:
	g.global_composite_operation = "premul"
	g.draw_texture(t, r, Color(1, 1, 1, a))
	g.global_composite_operation = "source-over"


static func _light(g: Canvas2D, x: float, y: float, rx: float, ry: float, col: Color) -> void:
	g.global_composite_operation = "lighter"
	g.draw_texture(Fx.radial([[0.0, Color(1, 1, 1, 1)], [0.35, Color(1, 1, 1, 0.52)], [0.7, Color(1, 1, 1, 0.13)], [1.0, Color(1, 1, 1, 0)]]), Rect2(x - rx, y - ry, rx * 2, ry * 2), col)
	g.global_composite_operation = "source-over"


static func _flame(g: Canvas2D, x: float, y: float, w: float, h: float, now: float, seed: float) -> void:
	g.global_composite_operation = "premul"
	g.draw_texture_region(Scenery.live_tex(Scenery.FIRE), Rect2(x - w / 2, y - h, w, h), Scenery.fire_src(now, seed))
	g.global_composite_operation = "source-over"


## The bakes of the world `key` at this scale. Not by graphics level: a
## step down must not stall on repainting the street.
static func _prefix(key: String) -> String:
	return "%s|%.2f|%s|" % [key, SpriteCache.screen_scale(), Settings.lang]


static var _shown: String = ""
static var _worlds: Array[String] = []


## Frees the last sortie's textures (the siege is on screen again).
static func forget() -> void:
	for old: String in _worlds:
		Scenery.release(old)
	_worlds.clear()
	_shown = ""


## What a chunk shows that can change: which of its doors were opened.
static func _doors_state(m: Dictionary, c: int) -> String:
	var s := ""
	for d: Dictionary in m.get("rdoors", []) if m.get("rdoors") is Array else []:
		if absf(float(d["x"]) - (c + 0.5) * CHUNK) < CHUNK / 2 + 60:
			s += "1" if d.get("visited", false) else "0"
	return s


static func chunk(m: Dictionary, pre: String, c: int) -> Texture2D:
	var id := "%s%d|" % [pre, c]
	var key := id + _doors_state(m, c)
	if not Scenery.has(key):
		Scenery.release(id)   # the same stretch with a door still shut
	return Scenery.bake(key, Rect2(c * CHUNK, 0, CHUNK, CH), _k(), func(p: Scenery.Pen) -> void: paint_world(p, m))


## The world layer under the actors. `key` names this world (a street
## or a room).
static func draw(g: Canvas2D, m: Dictionary, now: float, key: String) -> void:
	var W := float(m["W"])
	var plan := Places.plan_of(m)
	var cam := float(m.get("cameraX", 0.0))
	var pre := _prefix(key)
	if pre != _shown:
		# A room keeps its street for the way back; anything else goes.
		var street := _prefix(key.get_slice("|", 0))
		for old: String in _worlds:
			if old != street and old != pre:
				Scenery.release(old)
		Scenery.release("siege|")
		Scenery.release("fort|")
		_worlds.clear()
		_worlds.append(street)
		if street != pre:
			_worlds.append(pre)
		_shown = pre
	if plan["kind"] != "room":
		_distance(g, m, plan, pre, cam)
	var last := int((W - 1) / CHUNK)
	var c0 := clampi(int(floor((cam - 12) / CHUNK)), 0, last)
	var c1 := clampi(int(floor((cam + World.CW + 12) / CHUNK)), 0, last)
	var before := Scenery.painted
	for c in range(c0, c1 + 1):
		_tex(g, chunk(m, pre, c), Rect2(c * CHUNK, 0, CHUNK, CH))
	if Scenery.painted == before and Prewarm.pending() == 0:
		for c: int in [c1 + 1, c0 - 1, c1 + 2]:
			if c >= 0 and c <= last and not Scenery.has("%s%d|%s" % [pre, c, _doors_state(m, c)]):
				chunk(m, pre, c)
				break
	_live(g, m, plan, now, cam)
	if Weather.of_mission(m) == "rain" and plan["kind"] != "room":
		_wet(g, m, plan, now, cam)
	if m.get("room") == null:
		for d: Dictionary in m.get("rdoors", []) if m.get("rdoors") is Array else []:
			if float(d["x"]) > cam - 60 and float(d["x"]) < cam + 960:
				_door_lamp(g, d, now)
	if m.get("objective") == "explore" and m.get("room") == null:
		for s: Dictionary in m.get("segs", []) if m.get("segs") is Array else []:
			if s["locked"]:
				d_barricade(g, s, now, pre)
	if m["objective"] != "defend" and m["objective"] != "explore":
		_goal(g, m, W, now)
	flashlight(g, m, now)
	# On the ground: acid pools, then mines, at their depth, back to front.
	var hz: Array = (m.get("hazards", []) as Array).duplicate()
	hz.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Depth.dep(a) < Depth.dep(b))
	for kind: String in ["acid", "mine"]:
		for h: Dictionary in hz:
			if h["type"] == kind:
				_at_depth(g, float(h["x"]), Depth.dep(h), func() -> void: d_hazard(g, h, now))


static func _at_depth(g: Canvas2D, x: float, d: float, fn: Callable, y_off: float = 0.0) -> void:
	var k := Depth.depth_sc(d)
	g.save()
	g.translate(x, MGY + d + y_off)
	g.scale(k, k)
	g.translate(-x, -MGY)
	fn.call()
	g.restore()


## Jobs that paint what the first frame of `m` shows (Prewarm).
static func prewarm_jobs(m: Dictionary, key: String) -> Array[Callable]:
	var out: Array[Callable] = []
	var pre := _prefix(key)
	var plan := Places.plan_of(m)
	if plan["kind"] != "room":
		for id: String in ["sky", "far", "mid"]:
			out.append(func() -> void: _distant(id, m, plan, pre))
	var c0 := int(maxf(0.0, float(m.get("cameraX", 0.0))) / CHUNK)
	for c in range(c0, int((float(m["W"]) - 1) / CHUNK) + 1):
		out.append(func() -> void: chunk(m, pre, c))
	return out


# ── Distance ───────────────────────────────────────────────────────

static func _far_w(W: float, f: float) -> float:
	return ceilf(World.CW + maxf(0.0, W - World.CW) * f) + 40.0


static func _distance(g: Canvas2D, m: Dictionary, plan: Dictionary, pre: String, cam: float) -> void:
	# Nothing of it shows from inside a building that fills the view.
	for b: Dictionary in plan["buildings"]:
		if float(b["x0"]) - 30 < cam and float(b["x1"]) + 30 > cam + World.CW and float(b["top"]) < 30.0:
			return
	var W := float(plan["W"])
	_tex(g, _distant("sky", m, plan, pre), Rect2(cam, 0, World.CW, SKY_H))
	var fw := _far_w(W, FAR)
	_tex(g, _distant("far", m, plan, pre), Rect2(cam * (1 - FAR) - 20, SKY_H - 300, fw, 300))
	var mw := _far_w(W, MID)
	_tex(g, _distant("mid", m, plan, pre), Rect2(cam * (1 - MID) - 20, SKY_H - 260, mw, 260))


static func _distant(id: String, m: Dictionary, plan: Dictionary, pre: String) -> Texture2D:
	var W := float(plan["W"])
	var street: String = plan["street"]
	var seed := int(plan["seed"])
	var dark: bool = m.get("dark", false)
	match id:
		"sky":
			return Scenery.bake(pre + id, Rect2(0, 0, World.CW, SKY_H), minf(_k(), 1.25), func(p: Scenery.Pen) -> void: _sky(p, street, seed, dark, str(m.get("weather", ""))), false)
		"far":
			return Scenery.bake(pre + id, Rect2(0, SKY_H - 300, _far_w(W, FAR), 300), minf(_k(), 1.0), func(p: Scenery.Pen) -> void: _city(p, street, seed, _far_w(W, FAR), 0, dark))
	return Scenery.bake(pre + id, Rect2(0, SKY_H - 260, _far_w(W, MID), 260), minf(_k(), 1.25), func(p: Scenery.Pen) -> void: _city(p, street, seed + 5, _far_w(W, MID), 1, dark, str(plan.get("district", ""))))


static func _sky(p: Scenery.Pen, street: String, seed: int, dark: bool, weather: String = "") -> void:
	var N: Array = NIGHT[street]
	var W := float(World.CW)
	var k := 0.5 if dark else 1.0
	var c0 := BuildingArt.dim(Color(N[0]), k)
	var c1 := BuildingArt.dim(Color(N[1]), k)
	var c2 := BuildingArt.dim(Color(N[2]), k)
	p.vgrad(0, 0, W, SKY_H * 0.48, c0, c1)
	p.vgrad(0, SKY_H * 0.48, W, SKY_H * 0.52, c1, c2)
	var r := Skyline.rng(seed)
	for i in 3:
		p.glow(r.randf() * W, SKY_H, 200 + r.randf() * 180, 110, Color(Color(N[3]), 0.20 + r.randf() * 0.12))
	for i in 170 if weather == "" else 0:
		var y := pow(r.randf(), 1.4) * SKY_H * 0.7
		var s := r.randf()
		p.rect(r.randf() * W, y, 0.9 if s < 0.94 else 1.5, 0.9 if s < 0.94 else 1.5, Color(0.86, 0.90, 1.0, (0.18 + s * 0.6) * (1.0 - y / SKY_H)))
	# Streaks of smoke and cloud.
	for i in 11:
		var y := 60 + r.randf() * 190
		p.glow(r.randf() * W, y, 150 + r.randf() * 190, 9 + r.randf() * 15, Color(c2.lerp(c1, r.randf()) * 1.15, 0.42), false)
	if not dark and weather == "":
		var m := Lighting.MOON_POS
		p.glow(m.x, m.y, 200, 180, Color(0.46, 0.56, 0.86, 0.28))
		p.glow(m.x, m.y, 62, 62, Color(0.74, 0.82, 1.0, 0.40))
		p.circ(m.x, m.y, 19, Color("#c9ccc6"))
		for q: Array in [[-6, -4, 5, 4], [4, 4, 4, 3], [2, -9, 3, 2], [-4, 8, 3, 2.4], [10, -4, 2.6, 3]]:
			p.ell(m.x + float(q[0]), m.y + float(q[1]), q[2], q[3], Color(0.52, 0.54, 0.54, 0.42))
		p.glow(m.x + 11, m.y + 10, 18, 18, Color(0.10, 0.13, 0.22, 0.5), false)
	if weather != "":
		# A low ceiling of cloud, thicker towards the top.
		var cc := c1.lerp(Color("#3a4252") if weather == "rain" else Color("#6a7486"), 0.7)
		for i in 26:
			p.glow(r.randf() * W, 10 + r.randf() * SKY_H * 0.55, 130 + r.randf() * 190, 26 + r.randf() * 40, Color(cc, 0.5), false)


static func _city(p: Scenery.Pen, street: String, seed: int, w: float, detail: int, dark: bool, district: String = "") -> void:
	var N: Array = NIGHT[street]
	var B := SKY_H
	var k := 0.6 if dark else 1.0
	var tint := BuildingArt.dim(Color(N[4]), k)
	var horizon := BuildingArt.dim(Color(N[2]), k)
	var wall := tint.lerp(horizon, 0.34) if detail == 0 else BuildingArt.dim(tint, 0.72)
	var pal := {wall = wall, side = BuildingArt.dim(wall, 0.76), rim = Color(0.62, 0.72, 0.96, 0.22 if detail == 0 else 0.34), dark = BuildingArt.dim(wall, 0.62), lit = Background.WARM,
		lit_k = 0.05 if detail == 0 else 0.08, detail = detail}
	var low := street == "highway" or street == "yard"
	var h := 0.55 if low else 1.25 if street == "rooftop" else 1.0
	if detail == 0:
		Skyline.crane(p, fmod(seed * 7.0, w - 200.0) + 100, B, 190 * h + 40, 70, BuildingArt.dim(wall, 0.9), Color(0.62, 0.72, 0.96, 0.25))
		Skyline.row(p, seed, -14, w, B, pal, {w0 = 26.0, w1 = 62.0, h0 = 80.0 * h, h1 = 232.0 * h, gap = 16.0, wave = 0.012})
	else:
		# The district's own landmark, never far out of view.
		var lx := 250.0 + fposmod(seed * 13.0, 90.0)
		while lx < w and district != "":
			DistrictArt.landmark(p, district, lx, B, BuildingArt.dim(wall, 1.12))
			lx += 820.0
		Skyline.row(p, seed, -14, w, B, pal, {w0 = 46.0, w1 = 98.0, h0 = 66.0 * h, h1 = 186.0 * h, gap = 44.0, wave = 0.010})
		if street == "yard":
			# Stacks of the works.
			var x := 120.0
			while x < w:
				p.poly(PackedVector2Array([Vector2(x - 8, B), Vector2(x - 5, B - 190), Vector2(x + 5, B - 190), Vector2(x + 8, B)]), BuildingArt.dim(wall, 0.85))
				for i in 3:
					p.rect(x - 5.4, B - 186 + i * 12, 10.8, 4, BuildingArt.dim(wall, 1.3))
				p.glow(x, B - 191, 6, 6, Color(1, 0.2, 0.1, 0.6))
				x += 340.0
	p.vgrad(0, B - 130, w, 130, Color(horizon, 0), Color(horizon.lerp(Color(N[3]), 0.12), 0.62 if detail == 0 else 0.42))


# ── The street ─────────────────────────────────────────────────────

## Everything baked of the current world, in its coordinates.
static func paint_world(p: Scenery.Pen, m: Dictionary) -> void:
	var plan := Places.plan_of(m)
	match plan["kind"]:
		"room":
			RoomArt.room(p, plan)
		"rooftop":
			RoomArt.rooftop(p, m, plan)
		_:
			_street(p, m, plan)


static func _street(p: Scenery.Pen, m: Dictionary, plan: Dictionary) -> void:
	var W := float(plan["W"])
	p.vgrad(-20, MGY - 60, W + 40, 60, Color(0.03, 0.035, 0.05, 0.0), Color(0.03, 0.035, 0.05, 0.85))
	for q: Dictionary in plan["gaps"]:
		GapArt.piece(p, q)
	_props(p, m, true)
	_ground(p, plan, str(m.get("weather", "")))
	for b: Dictionary in plan["buildings"]:
		BuildingArt.building(p, b, plan["theme"], plan)
		_inside_floor(p, b, plan)
	if plan["theme"].get("canopy", false):
		_canopy(p, plan)
	for q: Dictionary in m.get("platforms", []) if m.get("platforms") is Array else []:
		if q["type"] != "floor":
			BuildingArt.ledge(p, float(q["x"]), float(q["y"]), float(q["w"]))
	for l: Dictionary in m.get("ladders", []) if m.get("ladders") is Array else []:
		if l["type"] != "stairs":
			BuildingArt.ladder(p, l)
	DistrictArt.paint(p, plan)
	_props(p, m, false)
	for f: Dictionary in plan["fires"]:
		StreetArt.barrel(p, f["x"], MGY + 2, 1.0, Color("#5a4434"))
		p.glow(f["x"], MGY + 8, 84, 14, Color(1.0, 0.42, 0.12, 0.34))
	if m.get("objective") == "explore":
		_checkpoint(p)


## Pavement, road and kerbs.
static func _ground(p: Scenery.Pen, plan: Dictionary, weather: String = "") -> void:
	var W := float(plan["W"])
	var front := MGY + Depth.BAND + 6
	var street: String = plan["street"]
	var seed := int(plan["seed"])
	var r := Skyline.rng(seed + 2)
	var road: Color = {town = Color("#4a464a"), medical = Color("#46505a"), yard = Color("#544f42"), highway = Color("#4c4a50")}[street]
	var walk: Color = {town = Color("#6a6264"), medical = Color("#6a7880"), yard = Color("#6c6650"), highway = Color("#565256")}[street]
	var top := MGY
	if street != "highway":
		top = MGY + 17
		p.surf(Scenery.CONCRETE, -20, MGY, W + 40, 14, walk, Vector2(seed % 300, 0))
		var x := 0.0
		while x < W:
			p.line(x, MGY, x - 3, MGY + 14, 0.8, Color(0, 0, 0, 0.5))
			x += 34.0
		p.rect(-20, MGY + 13, W + 40, 1.4, BuildingArt.dim(walk, 1.5))
		p.rect(-20, MGY + 14.4, W + 40, 3.6, BuildingArt.dim(walk, 0.42))
	p.surf(Scenery.EARTH if street == "yard" else Scenery.ASPHALT, -20, top, W + 40, front - top, road, Vector2(seed % 700, 0))
	p.vgrad(-20, top, W + 40, 8, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0))
	var x := -20.0
	var y := MGY + 44
	if street == "highway":
		p.rect(-20, MGY + 7, W + 40, 1.8, _c(0.84, 0.82, 0.76, 0.42))
		p.rect(-20, front - 6, W + 40, 2.4, _c(0.84, 0.66, 0.22, 0.5))
	while x < W:
		if r.randf() < 0.86 and street != "yard":
			p.rect(x, y, 34 * (0.7 + 0.3 * r.randf()), 2.4, _c(0.86, 0.82, 0.66, 0.22 + 0.22 * r.randf()))
		x += 74.0
	for i in int(W / 190):
		var px := r.randf() * W
		var py := top + 4 + r.randf() * (front - top - 16)
		var pw := 30 + r.randf() * 70
		p.poly(PackedVector2Array([Vector2(px, py), Vector2(px + pw, py + 1), Vector2(px + pw - 4, py + 10), Vector2(px - 5, py + 9)]), Color(0.03, 0.03, 0.04, 0.40), false)
	for i in int(W / 420):
		StreetArt.tyre_marks(p, r.randf() * W, top + 8 + r.randf() * 26, 160 + r.randf() * 120, StreetArt.rfn(r, 18))
		StreetArt.manhole(p, r.randf() * W, top + 14 + r.randf() * 30)
	var sky := Color(NIGHT[street][1]).lightened(0.16)
	for i in int(W / 230):
		StreetArt.puddle(p, r.randf() * W, top + 6 + r.randf() * (front - top - 14), 22 + r.randf() * 46, 3.4 + r.randf() * 3.6, r.randi() % 999, sky, r.randf())
	for i in int(W / 420):
		StreetArt.blood(p, 240 + r.randf() * (W - 300), MGY + 8 + r.randf() * 54, 18 + r.randf() * 16, r.randi() % 999)
	StreetArt.litter(p, 0, W, MGY + 2, front - 3, int(W / 9), seed)
	Weather.ground(p, weather, W, MGY + 1, front, seed)
	_kerb(p, -20, W + 40, front, walk)


static func _c(r: float, g: float, b: float, a: float) -> Color:
	return Color(r, g, b, a)


## The near edge of the street and the dark in front of it.
static func _kerb(p: Scenery.Pen, x: float, w: float, front: float, col: Color) -> void:
	p.rect(x, front, w, 1.4, BuildingArt.dim(col, 1.35))
	p.surf(Scenery.CONCRETE, x, front + 1.4, w, 8, BuildingArt.dim(col, 0.55))
	p.vgrad(x, front + 9, w, CH - front - 9, _c(0.055, 0.055, 0.07, 1), _c(0.02, 0.02, 0.03, 1))


## The floor of a building, from its back wall to the open front.
static func _inside_floor(p: Scenery.Pen, b: Dictionary, plan: Dictionary) -> void:
	var it: Dictionary = Places.INTERIORS[b["interior"]]
	var x0 := maxf(-20.0, float(b["x0"]))
	var x1 := minf(float(plan["W"]) + 20.0, float(b["x1"]))
	if p.out(Rect2(x0 - 40, MGY, x1 - x0 + 80, 130)):
		return
	RoomArt._floor(p, it, x0, x1, Depth.BAND - 2, plan["lamps"], Color(it["lamp"]), int(b["seed"]), x0, x1)
	# A sill where the wall line crosses the floor.
	for x: float in [x0, x1]:
		if x > -10 and x < float(plan["W"]) + 10:
			p.poly(PackedVector2Array([Vector2(x - 4, MGY + 2), Vector2(x + 4, MGY + 2), Vector2(x + 4, MGY + Depth.BAND + 6), Vector2(x - 4, MGY + Depth.BAND + 6)]), Color(0.06, 0.055, 0.05, 0.85), false)
			p.rect(x - 3, MGY + 2, 2.0, Depth.BAND + 4, Color(0.80, 0.72, 0.56, 0.34))


## Props the mission placed: lamp posts and fences on the street
## (`back` = behind the buildings' fronts), flags, posters and exit signs
## inside.
static func _props(p: Scenery.Pen, m: Dictionary, back: bool) -> void:
	var plan := Places.plan_of(m)
	for q: Dictionary in m.get("props", []):
		var x := float(q["x"])
		if q["type"] in ["wall-poster", "wall-flag", "exit-sign"]:
			x = Places.hung_x(plan, x)
		if p.out(Rect2(x - 60, 100, 120, 330)):
			continue
		match q["type"]:
			"lamppost-hospital":
				if not back:
					StreetArt.lamp(p, x - 20, MGY + 3, 118, 1.0, true, 0.0, Color(0.17, 0.22, 0.27))
					p.glow(x + 4, MGY - 122, 30, 24, Color(0.62, 0.84, 1.0, 0.6))
					p.shade(PackedVector2Array([Vector2(x - 2, MGY - 120), Vector2(x + 10, MGY - 120), Vector2(x + 56, MGY + 20), Vector2(x - 48, MGY + 20)]),
						PackedColorArray([Color(0.13, 0.19, 0.24), Color(0.13, 0.19, 0.24), Color(0, 0, 0), Color(0, 0, 0)]), true)
			"streetlamp-broken":
				if not back:
					StreetArt.lamp(p, x - 20, MGY + 3, 112, 1.0, false, 0.03 if int(x) % 2 else -0.04, Color(0.15, 0.13, 0.13))
			"fence-military":
				if not back:
					StreetArt.barrier(p, x - 22, MGY + 3, 42, 1.0, int(x))
					StreetArt.barrier(p, x + 22, MGY + 3, 42, 1.0, int(x) + 7)
					StreetArt.wire(p, x - 42, x + 42, MGY - 23, 5)
			"wall-poster":
				if not back:
					Furniture.wall_item(p, "wanted", x - 24, MGY - 158, Skyline.rng(int(x)), Color.GRAY)
			"wall-flag":
				if not back:
					Furniture.wall_item(p, "flag", x - 17, MGY - 176, Skyline.rng(int(x)), Color("#6a3020"))
			"exit-sign":
				if not back:
					p.rect(x - 1, MGY - 200, 2, 14, Color(0.03, 0.03, 0.04))
					p.rect(x - 19, MGY - 187, 38, 15, Color(0.03, 0.03, 0.04))
					p.rect(x - 18, MGY - 186, 36, 13, Color(0.80, 0.16, 0.12))
					p.text(x, MGY - 176, I18n.t("EXIT"), 9, Color(1, 0.95, 0.9))
					p.glow(x, MGY - 180, 40, 26, Color(1.0, 0.22, 0.14, 0.34))


## Where the squad left the van: sandbags, a barrier, a sign.
static func _checkpoint(p: Scenery.Pen) -> void:
	StreetArt.barrier(p, 24, MGY + 1, 44, 1.0, 3)
	var r := Skyline.rng(4)
	for row in 3:
		for i in 4 - row:
			Base.bag(p, 168 + row * 8 + i * 17, MGY + 1 - row * 6.6, 9.4, r.randf())
	StreetArt.sign_post(p, 226, MGY + 1, 1.05, 11, Color("#3a5a34"), "RALLY", Color("#d8dcc0"))


## The roof over the pumps of a petrol station, on the first gap.
static func _canopy(p: Scenery.Pen, plan: Dictionary) -> void:
	var x := 262.0
	var w := 236.0
	var aw := Color(plan["theme"]["awning"])
	for px: float in [x + 26, x + w - 34]:
		p.rect(px - 1, MGY - 150, 10, 152, Color(0.03, 0.03, 0.04))
		p.surf(Scenery.STEEL, px, MGY - 150, 8, 151, Color("#8a8a84"), Vector2(px, 0))
		p.rect(px, MGY - 150, 1.4, 151, Color(1, 1, 1, 0.3))
	p.poly(PackedVector2Array([Vector2(x - 2, MGY - 182), Vector2(x + w + 2, MGY - 174), Vector2(x + w + 2, MGY - 146), Vector2(x - 2, MGY - 150)]), Color(0.03, 0.03, 0.04))
	p.surf_poly(Scenery.STEEL, PackedVector2Array([Vector2(x, MGY - 180), Vector2(x + w, MGY - 172), Vector2(x + w, MGY - 148), Vector2(x, MGY - 152)]), aw, Vector2(90, 0))
	p.line(x, MGY - 180, x + w, MGY - 172, 1.4, Color(0.8, 0.86, 1, 0.6))
	p.text(x + w / 2, MGY - 158, "ROUTE 9", 15, Color(0.94, 0.88, 0.72))
	p.shade(PackedVector2Array([Vector2(x + 60, MGY - 147), Vector2(x + 170, MGY - 146), Vector2(x + 210, MGY + 20), Vector2(x + 20, MGY + 20)]),
		PackedColorArray([Color(0.26, 0.22, 0.14), Color(0.26, 0.22, 0.14), Color(0, 0, 0), Color(0, 0, 0)]), true)
	p.rect(x + 60, MGY - 148, 110, 2.6, Color(1.0, 0.93, 0.76))
	for px: float in [x + 72, x + 134]:
		p.glow(px + 13, MGY + 1, 26, 4, Color(0, 0, 0, 0.6), false)
		Furniture.box(p, px, MGY - 50, 26, 50, Color("#93402e"))
		p.rect(px + 4, MGY - 45, 18, 12, Color(0.05, 0.07, 0.08))
		p.text(px + 13, MGY - 36.6, "0.00", 6, Color(1.0, 0.55, 0.2))
		p.rect(px + 5, MGY - 28, 16, 9, Color(0.86, 0.80, 0.66, 0.8))
		p.path(PackedVector2Array([Vector2(px + 26, MGY - 34), Vector2(px + 33, MGY - 26), Vector2(px + 32, MGY - 8), Vector2(px + 27, MGY - 14)]), 1.8, Color(0.03, 0.03, 0.04))


# ── Live ───────────────────────────────────────────────────────────

## Fires, lamps and signs in the wet road.
static func _wet(g: Canvas2D, m: Dictionary, plan: Dictionary, now: float, cam: float) -> void:
	var out := []
	for f: Dictionary in plan["fires"]:
		out.append([float(f["x"]), 24.0, Color(1.0, 0.42, 0.12, 0.42 * Lighting.flick(now, float(f["x"])))])
	for p: Dictionary in m.get("props", []):
		if p["type"] == "streetlamp-broken":
			out.append([float(p["x"]) + 4, 15.0, Color(1.0, 0.56, 0.24, 0.34 * lamp_flicker(float(p["x"]), now))])
		elif p["type"] == "lamppost-hospital":
			out.append([float(p["x"]) + 4, 15.0, Color(0.7, 0.88, 1.0, 0.32)])
	for b: Dictionary in plan["buildings"]:
		if str(b["sign"]) != "" and str(plan["theme"]["neon"]) != "":
			out.append([(float(b["x0"]) + float(b["x1"])) / 2.0, 60.0, Color(Color(plan["theme"]["neon"]), 0.26)])
	for b: Dictionary in plan.get("beacons", []):
		if float(b["r"]) > 20.0:
			var c: Color = b["col"]
			out.append([float(b["x"]), 14.0, Color(c, c.a * 0.55 * DistrictArt.glow_now(b, now))])
	for l: Array in out:
		var x := float(l[0])
		if x < cam - 140 or x > cam + World.CW + 140:
			continue
		var c: Color = l[2]
		_light(g, x, MGY + 46, l[1], 34, Color(c, c.a * 0.8))
		for k in 3:
			_light(g, x + 3.0 * sin(now / 310.0 + k * 2.2 + x), MGY + 26 + k * 17, float(l[1]) * (1.5 - 0.25 * k), 2.6, Color(c, c.a * (0.9 - 0.2 * k)))



static func _live(g: Canvas2D, m: Dictionary, plan: Dictionary, now: float, cam: float) -> void:
	for l: Dictionary in plan["lamps"]:
		var x := float(l["x"])
		if x < cam - 120 or x > cam + World.CW + 120:
			continue
		var on := Places.lamp_now(l, now)
		if on <= 0.02:
			continue
		var col: Color = l["col"] if plan["kind"] != "room" else Color(Places.INTERIORS[plan["interior"]]["lamp"])
		_light(g, x, float(l["y"]) + 3, 24, 18, Color(col, 0.50 * on))
		if l["flick"]:
			_light(g, x, float(l["y"]) + float(l["drop"]) * 0.45, float(l["drop"]) * 0.9, float(l["drop"]) * 0.7, Color(col, 0.16 * on))
		# Dust turning in the light.
		if Gfx.level == Gfx.HIGH:
			g.fill_style = Color(col, 0.42 * on)
			for i in 4:
				var t := fposmod(now / (5200.0 + i * 700.0) + i * 0.27 + x * 0.013, 1.0)
				var d := float(l["drop"]) * (0.2 + 0.7 * t)
				g.fill_rect(x + sin(now / 1500.0 + i * 2.4 + x) * d * 0.4, float(l["y"]) + d, 1.1, 1.1)
	for p: Dictionary in m.get("props", []):
		if p["type"] == "streetlamp-broken" and float(p["x"]) > cam - 60 and float(p["x"]) < cam + 960:
			var on := lamp_flicker(float(p["x"]), now)
			_light(g, float(p["x"]) + 4, MGY - 114, 28, 22, Color(1.0, 0.56, 0.24, 0.8 * on))
			_light(g, float(p["x"]) + 4, MGY - 40, 52, 92, Color(1.0, 0.50, 0.20, 0.15 * on))
	DistrictArt.live(g, plan, now, cam)
	for f: Dictionary in plan["fires"]:
		var x := float(f["x"])
		if x < cam - 120 or x > cam + World.CW + 120:
			continue
		var fl := 0.80 + 0.20 * sin(now / 83 + x) * sin(now / 47 + x)
		_light(g, x, MGY - 26, 64, 58, Color(1.0, 0.42, 0.12, 0.42 * fl))
		_flame(g, x, MGY - 15, 21, 33, now, f["seed"])


## How bright a failing street lamp is now.
static func lamp_flicker(x: float, now: float) -> float:
	var s := sin(now / 260.0 + x) * sin(now / 91.0 + x * 0.7)
	return 0.15 if s > 0.5 else 0.85 + 0.15 * s


static func _door_lamp(g: Canvas2D, d: Dictionary, now: float) -> void:
	var x := float(d["x"])
	var top := MGY - 60
	var on := 0.85 + 0.15 * sin(now / 900.0 + x)
	_light(g, x, top - 11, 26, 22, Color(1, 214 / 255.0, 140 / 255.0, 0.42 * on))
	_rect(g, Color(1, 226 / 255.0, 160 / 255.0, on), x - 4, top - 13, 8, 3)


## The goal of a reach mission: a beam at the back, a lit line across.
static func _goal(g: Canvas2D, m: Dictionary, W: float, now: float) -> void:
	var gx := W - 30
	var pulse := 0.6 + 0.4 * sin(now / 300.0)
	var band := Depth.band_of(m)
	_light(g, gx, MGY - 50, 60, 110, Color(0.45, 0.85, 0.28, 0.30 * pulse))
	_rect(g, Color(114 / 255.0, 188 / 255.0, 64 / 255.0, pulse * 0.4), gx - 3, MGY - 120, 6, 120)
	g.fill_style = Color(114 / 255.0, 188 / 255.0, 64 / 255.0, pulse * 0.30)
	g.begin_path()
	g.move_to(gx - 3, MGY)
	g.line_to(gx + 3, MGY)
	g.line_to(gx + 5, MGY + band + 6)
	g.line_to(gx - 5, MGY + band + 6)
	g.close_path()
	g.fill()
	_text(g, I18n.t("★ GOAL ★"), gx - 26, MGY - 128, "bold 11px monospace", C.acc, "left")


# ── Flashlight ─────────────────────────────────────────────────────

const BEAM_L := 330.0


static func _bc(k: float) -> Color:
	return Color(k, k * 0.96, k * 0.85)


static func _beam_tex() -> Texture2D:
	return Scenery.bake("flashlight", Rect2(0, -100, BEAM_L, 200), 0.75, func(p: Scenery.Pen) -> void:
		# Two nested cones, each fading along its length and to its edges.
		for c: Array in [[0.30, 0.42], [0.17, 0.34]]:
			var n := 14
			for i in n:
				var a0 := float(c[0]) * (i / float(n) * 2.0 - 1.0)
				var a1 := float(c[0]) * ((i + 1) / float(n) * 2.0 - 1.0)
				var k0 := cos(a0 / float(c[0]) * PI / 2)
				var k1 := cos(a1 / float(c[0]) * PI / 2)
				for s in 6:
					var t0 := s / 6.0
					var t1 := (s + 1) / 6.0
					var f0 := pow(1.0 - t0, 0.7) * float(c[1])
					var f1 := pow(1.0 - t1, 0.7) * float(c[1])
					var r0 := 6 + t0 * (BEAM_L - 8)
					var r1 := 6 + t1 * (BEAM_L - 8)
					p.shade(PackedVector2Array([Vector2(r0, sin(a0) * r0 * 1.06 + 3.0 * (a0 / float(c[0]))), Vector2(r1, sin(a0) * r1 * 1.06 + 3.0 * (a0 / float(c[0]))), Vector2(r1, sin(a1) * r1 * 1.06 + 3.0 * (a1 / float(c[0]))), Vector2(r0, sin(a1) * r0 * 1.06 + 3.0 * (a1 / float(c[0])))]),
						PackedColorArray([_bc(f0 * k0), _bc(f1 * k0), _bc(f1 * k1), _bc(f0 * k1)]), true), false)


## The lead's flashlight: the lit air of its cone, behind the actors
## (what it lights is in MissionLights).
static func flashlight(g: Canvas2D, m: Dictionary, _now: float) -> void:
	var s: Dictionary = m["soldier"]
	if float(s["hp"]) <= 0 or s["state"] == "dead" or m["state"] != "active":
		return
	var f := Sortie.f(s, "facing", 1.0)
	var dark: bool = m.get("dark", false) or CityMission.is_indoor_at(m, float(s["x"]))
	g.save()
	g.translate(float(s["x"]) + f * 16, MGY - 36 + Depth.dep(s) + Depth.sy(s) + Depth.jy(s))
	g.scale(f, 1)
	g.rotate(0.05)
	g.global_composite_operation = "lighter"
	g.draw_texture(_beam_tex(), Rect2(0, -100, BEAM_L, 200), Color(1, 1, 1, 0.58 if dark else 0.50))
	g.global_composite_operation = "source-over"
	g.restore()


# ── Barricade gate ─────────────────────────────────────────────────

const GATE_BOX := Rect2(-46, -118, 92, 126)


static func d_barricade(g: Canvas2D, s: Dictionary, now: float, pre: String = "") -> void:
	var x := float(s["x0"])
	var y := MGY
	var force := float(s.get("force", 0.0))
	_tex(g, Scenery.bake((pre if pre != "" else "sortie|") + "gate", GATE_BOX, _k(), _gate), Rect2(GATE_BOX.position + Vector2(x, y), GATE_BOX.size))
	if force < 0.5:
		g.stroke_style = Css.c("#0c0c0e")
		g.line_width = 3.4
		for pass_ in 2:
			for k in 6:
				g.begin_path()
				g.ellipse(x - 14 + k * 5.5, y - 66 + (k % 2), 3, 2, 0, 0, TAU)
				g.stroke()
			g.stroke_style = Css.c("#b8b8b0")
			g.line_width = 1.8
		_rect(g, "#0c0c0e", x - 5, y - 65, 11, 10)
		_rect(g, "#d8b048", x - 4, y - 64, 9, 8)
		g.stroke_style = Css.c("#d8b048")
		g.begin_path()
		g.arc(x + 0.5, y - 64, 3.5, PI, TAU)
		g.stroke()
	if force > 0:
		g.stroke_style = Color(0, 0, 0, 0.6)
		g.line_width = 4
		g.begin_path()
		g.arc(x, y - 122, 11, 0, TAU)
		g.stroke()
		g.stroke_style = Css.c("#ffb030")
		g.line_width = 3
		g.begin_path()
		g.arc(x, y - 122, 11, -PI / 2, -PI / 2 + TAU * force)
		g.stroke()
	var b := sin(now / 220.0) * 2
	var t := I18n.t("TEARING DOWN…") if force > 0 else I18n.t("⛓ BARRICADE")
	_text(g, t, x + 1, y - 119 + b, "bold 9px monospace", Color(0, 0, 0, 0.7))
	_text(g, t, x, y - 120 + b, "bold 9px monospace", "#ff9a6a")


## The static part of a gate, at the origin (x = s.x0, y = MGY).
static func _gate(p: Scenery.Pen) -> void:
	var ink := Color(0.03, 0.03, 0.038)
	p.glow(0, 0, 44, 7, Color(0, 0, 0, 0.7), false)
	# A car door and a mattress behind the boards.
	p.poly(PackedVector2Array([Vector2(-32, -62), Vector2(24, -70), Vector2(30, -14), Vector2(-28, -8)]), ink)
	p.surf_poly(Scenery.STEEL, PackedVector2Array([Vector2(-30, -60), Vector2(22, -68), Vector2(28, -16), Vector2(-26, -10)]), Color("#7a3a2c"), Vector2(30, 0))
	p.poly(PackedVector2Array([Vector2(-22, -57), Vector2(14, -62), Vector2(16, -46), Vector2(-20, -42)]), Color(0.10, 0.14, 0.19))
	p.line(-14, -56, -6, -44, 0.7, Color(0.7, 0.8, 0.95, 0.6))
	for x: float in [-20.0, 13.0]:
		p.rect(x - 1, -103, 9, 103, ink)
		p.surf(Scenery.STEEL, x, -102, 7, 102, Color("#6e6a62"), Vector2(x, 0))
		p.rect(x, -102, 1.2, 102, Color(1, 1, 1, 0.28))
	for q: Array in [[-60.0, 0.30], [-44.0, -0.26], [-78.0, 0.05], [-26.0, 0.11], [-92.0, -0.08]]:
		p.save()
		p.at(0, q[0], 1, 1, q[1])
		p.rect(-35, -5.4, 70, 10.8, ink)
		p.surf(Scenery.PLANKS, -34, -4.4, 68, 8.8, Color("#a07848"), Vector2(float(q[0]) * 9, 1.4))
		p.rect(-34, -4.4, 68, 1.0, Color(1, 0.94, 0.8, 0.35))
		for nx: float in [-28.0, 27.0]:
			p.circ(nx, 0, 1.2, ink)
		p.restore()
	var r := Skyline.rng(6)
	for k in 3:
		for j in 3 - k:
			Base.bag(p, -18 + j * 18 + k * 9, -k * 7.4, 10.6, r.randf())
	StreetArt.wire(p, -34, 34, -105, 5)


# ── Hazards ────────────────────────────────────────────────────────

static func d_hazard(g: Canvas2D, h: Dictionary, now: float) -> void:
	var x := float(h["x"])
	if h["type"] == "mine":
		if h["triggered"]:
			return
		var r := Sortie.f(h, "radius", 40.0)
		var blink := sin(now / 220.0) * 0.5 + 0.5
		g.stroke_style = Color(235 / 255.0, 70 / 255.0, 34 / 255.0, 0.30 + blink * 0.28)
		g.line_width = 1.5
		g.set_line_dash([4, 3])
		g.begin_path()
		g.ellipse(x, MGY + 1, r, 6, 0, 0, TAU)
		g.stroke()
		g.set_line_dash([])
		_ellipse(g, "#08080a", x, MGY - 0.6, 11.4, 4.4)
		_ellipse(g, "#5a5f42", x, MGY - 1.6, 10, 3.5)
		_ellipse(g, "#7c8258", x, MGY - 2.4, 8, 2.4)
		_ellipse(g, "#2a2620", x, MGY - 3, 4.6, 1.6)
		_rect(g, "#1a1814", x - 1.4, MGY - 6, 2.8, 4)
		_light(g, x, MGY - 6, 16, 12, Color(1, 0.22, 0.10, 0.35 + blink * 0.65))
		_circle(g, "#ff7040", x, MGY - 6, 1.7)
	elif h["type"] == "acid":
		var w := float(h["w"])
		_ellipse(g, Color(0.03, 0.07, 0.02, 0.8), x, MGY + 2.6, w / 2 + 3, 8)
		_ellipse(g, "#3f7a1e", x, MGY + 2, w / 2, 6.4)
		_ellipse(g, "#6cba34", x - w * 0.04, MGY + 1.4, w * 0.40, 4.4)
		_ellipse(g, "#a6ec5a", x - w * 0.10, MGY + 0.6, w * 0.20, 1.9)
		_light(g, x, MGY - 2, w * 0.8, 24, Color(0.45, 1.0, 0.25, 0.26 + 0.05 * sin(now / 300.0 + x)))
		g.fill_style = Css.c("rgba(196,255,130,0.75)")
		for bi in 4:
			var bx := x - w / 2 + fmod(bi * 31 + int(now / 120), w)
			var by := MGY + 1 + sin(now / 200.0 + bi) * 1.5
			g.begin_path()
			g.arc(bx, by, 1.4 + (bi % 3) * 0.6, 0, TAU)
			g.fill()
		g.stroke_style = Css.c("rgba(190,255,90,0.85)")
		g.line_width = 1
		g.begin_path()
		g.ellipse(x, MGY + 2, w / 2, 6.4, 0, 0, TAU)
		g.stroke()
