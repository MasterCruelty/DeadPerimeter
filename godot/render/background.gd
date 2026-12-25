class_name Background
## The siege backdrop: a ruined night city in depth, with the street in
## front of it. Every layer is painted once by the GPU (Scenery.bake);
## what moves (clouds, smoke, flames, mist, embers, a few windows) is
## drawn live from textures computed once.
##
##   layer        parallax   content
##   sky          0.00       gradient, stars, moon, clouds drifting
##   far city     0.14       hazy silhouettes, cranes, masts
##   mid city     0.30       blocks with lit and broken windows
##   near ruins   0.50       worn walls, burning buildings (CITY_FIRES)
##   ground       1.00       fences and wrecks behind the street, lanes,
##                           road, kerbs, decor (world space)
##
## d_bg() draws in world space (the caller's transform includes the
## camera); each layer counter-moves by camX * (1 - parallax). The canvas
## item gets the premultiplied material (Scenery.premult): colours drawn
## here carry their alpha, alpha 0 adds light.

const HORIZON := World.GY - 66
const FAR := 0.14
const MID := 0.30
const CITY_FIRE_PARALLAX := 0.5
## Fires in the near ruins, at x - camX * CITY_FIRE_PARALLAX on screen.
## A burning building is painted under each of them.
const CITY_FIRES := [
	{x = 330.0, y = HORIZON - 70.0, s = 1.0},
	{x = 760.0, y = HORIZON - 40.0, s = 1.3},
	{x = 1180.0, y = HORIZON - 90.0, s = 0.8},
]
## Fires on the street, behind the last lane: burning wrecks and barrels,
## {x, y, w, h} of the flames in world space.
const STREET_FIRES := [
	{x = 503.0, y = 318.0, w = 30.0, h = 34.0, wreck = true},
	{x = 716.0, y = 318.0, w = 12.0, h = 22.0, wreck = false},
	{x = 1003.0, y = 318.0, w = 30.0, h = 36.0, wreck = true},
	{x = 1286.0, y = 318.0, w = 12.0, h = 22.0, wreck = false},
	{x = 1703.0, y = 318.0, w = 30.0, h = 34.0, wreck = true},
]
## The tall things behind the street start here.
const GROUND_TOP := 196.0
const MOON_R := 22.0
const LAYERS := ["sky", "far", "mid", "near", "ground"]

const WARM := [Color(1.0, 0.72, 0.36), Color(1.0, 0.62, 0.28), Color(1.0, 0.82, 0.52), Color(0.72, 0.84, 1.0)]


static func layer_w(f: float) -> float:
	return ceilf(World.CW + (World.WORLD_W - World.CW) * f) + 40.0


static func _rgba(r: float, g: float, b: float, a: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


# ── Painters ───────────────────────────────────────────────────────

static func _sky(p: Scenery.Pen, mod: String) -> void:
	var W := float(World.CW)
	var H := float(HORIZON) + 2.0
	var c0 := Color("#04070f")
	var c1 := Color("#0c1a30")
	var c2 := Color("#24304a")
	var c3 := Color("#5a3a34")
	match mod:
		"night":
			c0 = Color("#010206")
			c1 = Color("#050912")
			c2 = Color("#0c1220")
			c3 = Color("#33201c")
		"fog":
			c0 = Color("#0c1119")
			c1 = Color("#1c2530")
			c2 = Color("#364250")
			c3 = Color("#55585c")
		"acid":
			c0 = Color("#040a08")
			c1 = Color("#0c201a")
			c2 = Color("#263c26")
			c3 = Color("#5a5424")
		"dawn":
			c0 = Color("#2a3358")
			c1 = Color("#6d5276")
			c2 = Color("#cf7a5c")
			c3 = Color("#ffc47a")
	p.vgrad(0, 0, W, H * 0.45, c0, c1)
	p.vgrad(0, H * 0.45, W, H * 0.35, c1, c2)
	p.vgrad(0, H * 0.80, W, H * 0.20, c2, c3)
	# The glow of districts burning behind the skyline.
	for g: Array in [[130, 200, 0.26], [610, 280, 0.34], [860, 170, 0.22]]:
		p.glow(g[0], H, g[1], 120, Color(1.0, 0.36, 0.12, g[2]))
	var r := Skyline.rng(7)
	if mod == "dawn":
		pass
	elif mod != "fog":
		for i in 230:
			var y := pow(r.randf(), 1.4) * (H - 90)
			var x := r.randf() * W
			var s := r.randf()
			var a := (0.18 + s * 0.6) * (1.0 - y / H)
			var d := 1.5 if s > 0.95 else 0.8
			var c := Color(0.80 + 0.2 * r.randf(), 0.88, 1.0, a)
			p.rect(x, y, d, d, c)
			if s > 0.97:
				p.glow(x + 0.7, y + 0.7, 3.4, 3.4, Color(0.7, 0.8, 1.0, 0.22))
	else:
		r.randf()
	if mod == "night":
		return
	if mod == "dawn":
		_sunrise(p, W, H)
		return
	var mx := Lighting.MOON_POS.x
	var my := Lighting.MOON_POS.y
	var dim := 0.45 if mod == "fog" else 1.0
	p.glow(mx, my, 230, 200, Color(0.40, 0.52, 0.86, 0.34 * dim))
	p.glow(mx, my, 72, 72, Color(0.70, 0.80, 1.0, 0.42 * dim))
	p.circ(mx, my, MOON_R, Color("#c9ccc6") if mod != "acid" else Color("#c2ccaa"))
	p.glow(mx - 7, my - 6, 20, 20, Color(1, 1, 0.96, 0.32))
	for m: Array in [[-7, -5, 6, 5], [5, 4, 5, 4], [2, -10, 4, 2.6], [-5, 9, 4, 3], [11, -5, 3, 4], [-13, 4, 2.6, 3], [9, 12, 3, 2]]:
		p.ell(mx + float(m[0]), my + float(m[1]), m[2], m[3], Color(0.52, 0.54, 0.54, 0.40))
	# The terminator: the lower right in shadow.
	p.glow(mx + 13, my + 12, 21, 21, Color(0.10, 0.13, 0.22, 0.55), false)


## The sun coming up behind the city, its light under the last clouds.
static func _sunrise(p: Scenery.Pen, W: float, H: float) -> void:
	var s := Lighting.SUN_POS
	p.glow(s.x, H, W * 0.75, 170, Color(1.0, 0.55, 0.26, 0.55))
	p.glow(s.x, s.y, 230, 170, Color(1.0, 0.74, 0.40, 0.60))
	for a: float in [-2.62, -2.30, -2.02, -1.72, -1.44, -1.12, -0.80, -0.50]:
		var u := Vector2.from_angle(a)
		var n := Vector2(-u.y, u.x)
		for q: Array in [[300.0, 0.022], [230.0, 0.022], [160.0, 0.024]]:
			var o := s + u * 24.0
			var e := s + u * float(q[0])
			p.poly(PackedVector2Array([o - n * 2.0, o + n * 2.0, e + n * float(q[0]) * 0.055, e - n * float(q[0]) * 0.055]), Color(1.0, 0.80, 0.50, q[1]))
	p.glow(s.x, s.y, 64, 64, Color(1.0, 0.86, 0.56, 0.85))
	p.circ(s.x, s.y, 19, Color("#fff0c0"))
	p.glow(s.x, s.y, 22, 22, Color(1, 1, 0.92, 0.8))
	# Bars of cloud lit from below.
	var r := Skyline.rng(23)
	for i in 26:
		var y := 26.0 + r.randf() * (H - 90)
		var x := r.randf() * W
		var w := 70.0 + r.randf() * 190.0
		var near := clampf(1.0 - absf(x - s.x) / 520.0, 0.0, 1.0)
		p.glow(x, y, w, 5.0 + r.randf() * 6.0, Color(0.30, 0.22, 0.38, 0.40))
		p.glow(x + 6, y + 4.5, w * 0.8, 2.6 + r.randf() * 2.0, Color(1.0, 0.62 + 0.16 * near, 0.42, 0.28 + 0.42 * near))


static func _pal_far() -> Dictionary:
	return {wall = Color("#1c2a44"), side = Color("#16223a"), rim = Color(0.55, 0.68, 0.95, 0.22), dark = Color("#131d32"), lit = WARM, lit_k = 0.10, detail = 0}


static func _pal_mid() -> Dictionary:
	return {wall = Color("#182238"), side = Color("#0f1728"), rim = Color(0.55, 0.68, 0.98, 0.34), dark = Color("#0a101e"), lit = WARM, lit_k = 0.10, detail = 1}


static func _pal_near() -> Dictionary:
	return {wall = Color("#20242e"), side = Color("#12151d"), rim = Color(0.60, 0.72, 1.0, 0.42), dark = Color("#07090f"), lit = WARM, lit_k = 0.07, detail = 2}


static func _far(p: Scenery.Pen) -> void:
	var w := layer_w(FAR)
	var B := float(HORIZON) + 2
	var pal := _pal_far()
	var back := pal.duplicate()
	back["wall"] = Color("#253450")
	back["side"] = Color("#1f2c47")
	back["dark"] = Color("#1c2842")
	Skyline.row(p, 41, -14, w, B, back, {w0 = 22.0, w1 = 48.0, h0 = 96.0, h1 = 232.0, gap = 14.0, wave = 0.013})
	p.vgrad(0, B - 210, w, 210, _rgba(52, 66, 96, 0), _rgba(74, 70, 84, 0.55))
	Skyline.crane(p, 172, B, 206, 74, Color("#1a2740"), Color(0.55, 0.68, 0.95, 0.3))
	Skyline.crane(p, 905, B, 190, -66, Color("#1a2740"), Color(0.55, 0.68, 0.95, 0.3))
	Skyline.row(p, 11, -10, w, B, pal, {w0 = 26.0, w1 = 58.0, h0 = 70.0, h1 = 178.0, gap = 20.0, wave = 0.017})
	p.vgrad(0, B - 150, w, 150, _rgba(48, 58, 84, 0), _rgba(92, 70, 72, 0.62))


static func _mid(p: Scenery.Pen) -> void:
	var w := layer_w(MID)
	var B := float(HORIZON) + 2
	Skyline.crane(p, 640, B, 196, 92, Color("#0e1626"), Color(0.55, 0.68, 0.98, 0.4))
	Skyline.row(p, 27, -14, w, B, _pal_mid(), {w0 = 40.0, w1 = 86.0, h0 = 58.0, h1 = 168.0, gap = 26.0, wave = 0.012})
	# An elevated road, a span of it down.
	var c := Color("#141d30")
	for seg: Array in [[380, 560], [612, 760]]:
		p.rect(seg[0], B - 48, float(seg[1]) - float(seg[0]), 7, c)
		p.rect(seg[0], B - 48, float(seg[1]) - float(seg[0]), 0.9, Color(0.55, 0.68, 0.98, 0.35))
		var x: float = float(seg[0]) + 14
		while x < float(seg[1]):
			p.rect(x, B - 41, 6, 43, c)
			p.rect(x - 3, B - 42, 12, 3, c)
			x += 46.0
	p.poly(PackedVector2Array([Vector2(556, B - 48), Vector2(590, B - 20), Vector2(586, B - 14), Vector2(556, B - 41)]), c)
	p.vgrad(0, B - 120, w, 120, _rgba(40, 46, 66, 0), _rgba(98, 62, 52, 0.55))


static func _near(p: Scenery.Pen) -> void:
	var w := layer_w(CITY_FIRE_PARALLAX)
	var B := float(HORIZON) + 2
	var pal := _pal_near()
	var skip := []
	for f: Dictionary in CITY_FIRES:
		skip.append([float(f["x"]) + 20 - 58, float(f["x"]) + 20 + 58])
	Skyline.row(p, 63, -10, w, B, pal, {w0 = 52.0, w1 = 108.0, h0 = 44.0, h1 = 128.0, gap = 34.0, wave = 0.011}, skip)
	for i in CITY_FIRES.size():
		_burning(p, float(CITY_FIRES[i]["x"]) + 20, float(CITY_FIRES[i]["y"]), float(CITY_FIRES[i]["s"]), B, 100 + i * 7, pal)
	p.vgrad(0, B - 64, w, 64, _rgba(60, 36, 26, 0), _rgba(82, 48, 34, 0.50))


## The building under a city fire: its top floors gone, the fire in the
## gap and behind the windows below.
static func _burning(p: Scenery.Pen, x: float, y: float, s: float, base: float, seed: int, pal: Dictionary) -> void:
	var r := Skyline.rng(seed)
	var w := 54.0 * s
	var wall: Color = Color("#2a2322")
	var side: Color = pal["side"]
	var rim := Color(1.0, 0.56, 0.24, 0.65)
	p.glow(x, y - 4, 120 * s, 92 * s, Color(1.0, 0.34, 0.08, 0.42))
	# The back wall of the burnt floors, lit from inside.
	p.poly(PackedVector2Array([Vector2(x - w, y + 6), Vector2(x - w, y - 30 * s), Vector2(x - w * 0.72, y - 24 * s), Vector2(x - w * 0.55, y - 6 * s), Vector2(x + w * 0.3, y - 2), Vector2(x + w * 0.52, y - 14 * s), Vector2(x + w * 0.74, y - 12 * s), Vector2(x + w * 0.86, y + 6)]), Color(0.30, 0.13, 0.08))
	var front := PackedVector2Array([Vector2(x - w, base), Vector2(x - w, y - 22 * s), Vector2(x - w * 0.86, y - 18 * s), Vector2(x - w * 0.80, y - 4 * s)])
	var n := 9
	for i in n:
		front.append(Vector2(lerpf(x - w * 0.66, x + w * 0.60, i / float(n - 1)), y + 5 + StreetArt.rfn(r, 4.0)))
	front.append_array([Vector2(x + w * 0.70, y - 8 * s), Vector2(x + w * 0.84, y - 10 * s), Vector2(x + w * 0.84, base)])
	p.surf_poly(Scenery.BRICK, front, wall, Vector2(seed * 31, 0))
	p.poly(PackedVector2Array([Vector2(x + w * 0.84, y - 10 * s), Vector2(x + w * 1.08, y - 5 * s), Vector2(x + w * 1.08, base), Vector2(x + w * 0.84, base)]), side)
	p.path(front.slice(1, front.size() - 1), 1.2, rim)
	p.vgrad(x - w, y, w * 1.84, 40, Color(0.02, 0.015, 0.015, 0.75), Color(0.02, 0.015, 0.015, 0))
	for k in 5:
		var bx := x - w * 0.7 + k * w * 0.32
		p.line(bx, y + 4, bx + StreetArt.rfn(r, 4), y - 5 - r.randf() * 12, 0.8, Color(0.10, 0.06, 0.05))
	var floors := int((base - y - 16) / 17.0)
	for f in floors:
		var fy := y + 16 + f * 17.0
		if f < 2:
			Skyline.burning_floor(p, x - w * 0.84, fy, 6, w * 0.28, w * 0.13, 9.0, seed + f)
		else:
			for i in 6:
				p.rect(x - w * 0.84 + i * w * 0.28, fy, w * 0.13, 9.0, pal["dark"])
				p.rect(x - w * 0.85 + i * w * 0.28, fy + 9.0, w * 0.15, 0.9, Color(0.24, 0.19, 0.18))


## The street: what stands behind it, the pavement, the road.
static func _ground(p: Scenery.Pen) -> void:
	var W := float(World.WORLD_W)
	var H := float(HORIZON)
	var GY := float(World.GY)
	var CH := float(World.CH)
	_backlot(p, W, H)
	# Pavement behind the last lane.
	p.surf(Scenery.CONCRETE, 0, H - 3, W, 14, Color("#4a484a"))
	p.vgrad(0, H - 3, W, 7, Color(0, 0, 0, 0.62), Color(0, 0, 0, 0))
	var x := 0.0
	while x < W:
		p.line(x, H - 3, x - 5, H + 9, 0.7, Color(0, 0, 0, 0.45))
		x += 27.0
	p.rect(0, H + 9, W, 1.2, Color("#8a8886"))
	p.rect(0, H + 10.2, W, 4.2, Color("#29282a"))
	# The road, darker near the viewer.
	var top := H + 14.0
	p.surf(Scenery.ASPHALT, 0, top, W, CH - top, Color("#3c3b3e"))
	p.vgrad(0, top, W, 9, Color(0, 0, 0, 0.42), Color(0, 0, 0, 0))
	p.vgrad(0, GY + 46, W, CH - GY - 46, Color(0, 0, 0, 0), Color(0, 0, 0, 0.62))
	# Patches of newer tar and the seams of the slabs.
	var r := Skyline.rng(99)
	for i in 15:
		var px := World.WX + r.randf() * (W - World.WX)
		var py := top + 10 + r.randf() * 110
		var pw := 34 + r.randf() * 80
		var ph := 7 + r.randf() * 12
		var sk := StreetArt.rfn(r, 6)
		p.poly(PackedVector2Array([Vector2(px, py), Vector2(px + pw, py + 1), Vector2(px + pw + sk, py + ph), Vector2(px + sk, py + ph - 1)]), Color(0.06, 0.06, 0.07, 0.42), false)
	# Lane marks: thin and worn between the lanes, a double line in front.
	for m: Array in [[351.0, 1.4, 58.0, 26.0, 0.32], [383.5, 1.9, 74.0, 34.0, 0.34]]:
		x = World.WX + 20.0
		while x < W:
			if r.randf() < 0.82:
				p.rect(x, m[0], float(m[3]) * (0.6 + 0.4 * r.randf()), m[1], Color(0.80, 0.80, 0.76, float(m[4]) * (0.5 + 0.5 * r.randf())))
			x += float(m[2])
	x = 0.0
	while x < W:
		var a := 0.16 + 0.26 * r.randf()
		p.rect(x, GY + 37, 21, 2.0, Color(0.82, 0.62, 0.20, a))
		p.rect(x, GY + 42, 21, 2.0, Color(0.82, 0.62, 0.20, a * 0.9))
		x += 22.0 if r.randf() < 0.9 else 40.0
	# The wall's zone: a kill line of worn hazard paint in front of it.
	for i in 9:
		p.poly(PackedVector2Array([Vector2(World.WX + 96 - i * 2, 352 + i * 14), Vector2(World.WX + 104 - i * 2, 352 + i * 14), Vector2(World.WX + 101 - i * 2, 361 + i * 14), Vector2(World.WX + 93 - i * 2, 361 + i * 14)]), Color(0.78, 0.60, 0.18, 0.18), false)
	for t: Array in [[300, 352, 230, 26], [720, 436, 300, -34], [1120, 376, 260, 40], [1480, 420, 240, -22]]:
		StreetArt.tyre_marks(p, t[0], t[1], t[2], t[3])
	StreetArt.manhole(p, 610, 436)
	StreetArt.manhole(p, 1390, 366)
	var sky := Color("#2c405f")
	for q: Array in [[372, 442, 44, 7, 0.4], [596, 352, 34, 4, 1.0], [778, 418, 60, 8, 0.8], [1060, 354, 40, 4.4, 1.0], [1168, 444, 66, 9, 0.5], [1455, 396, 46, 6, 0.4], [1720, 353, 42, 4.4, 1.0], [1830, 438, 58, 8, 0.5], [930, 470, 80, 10, 0.4]]:
		StreetArt.puddle(p, q[0], q[1], q[2], q[3], int(q[0]), sky, q[4])
	StreetArt.litter(p, World.WX + 30, W, top + 3, CH - 34, 420, 5)
	var decor: Array = DExpeditions.SIEGE_DECOR
	for d: Dictionary in decor:
		var dx := float(d["x"])
		if dx <= World.WX:
			continue
		var ly := World.lane_y(int(d.get("lane", 0)))
		if d["type"] == "crater":
			StreetArt.crater(p, dx, ly + 24, 27, int(dx))
		elif d["type"] == "blood":
			StreetArt.blood(p, dx, ly + 6, 26, int(dx))
	Base.apron(p)
	Weather.ground(p, weather, W, top, CH, 99)
	StreetArt.blood(p, 700, 372, 30, 3)
	StreetArt.blood(p, 1010, 350, 22, 4)
	# The names of the lanes, stencilled on the road.
	for l in 3:
		p.save()
		p.at(World.WX + 24, World.lane_y(l) + 12, 1, 1)
		p.text(0, 0, I18n.t(["FRONT", "MID", "BACK"][l]), 8, Color(0.80, 0.78, 0.66, 0.30), -1, false)
		p.restore()


## Behind the last lane, in the shade: broken walls, a fence, wrecks,
## lamp posts, what the siege decor lists, burn barrels.
static func _backlot(p: Scenery.Pen, W: float, H: float) -> void:
	var r := Skyline.rng(17)
	var y := H
	p.vgrad(0, H - 70, W, 72, _rgba(30, 28, 34, 0), _rgba(26, 24, 30, 0.80))
	# Remains of low buildings along the street.
	for q: Array in [[196, 70, 44, Scenery.BRICK], [372, 74, 58, Scenery.CONCRETE], [560, 88, 42, Scenery.BRICK], [776, 62, 66, Scenery.PLASTER], [900, 74, 46, Scenery.BRICK], [1086, 96, 56, Scenery.CONCRETE],
			[1216, 60, 40, Scenery.BRICK], [1452, 84, 60, Scenery.BRICK], [1560, 70, 40, Scenery.PLASTER], [1752, 92, 54, Scenery.CONCRETE], [1890, 80, 44, Scenery.BRICK]]:
		_ruin_wall(p, r, float(q[0]), float(q[1]), float(q[2]), y, int(q[3]))
	StreetArt.fence(p, 270, 372, y, 30, 3)
	StreetArt.fence(p, 648, 776, y, 30, 4)
	StreetArt.fence(p, 976, 1086, y, 30, 5)
	StreetArt.fence(p, 1300, 1452, y, 30, 6)
	StreetArt.fence(p, 1630, 1752, y, 30, 7)
	# Poles and their cables, some down.
	var poles := [250.0, 548.0, 846.0, 1150.0, 1420.0, 1742.0]
	var pc := Color("#17161a")
	for i in poles.size():
		var x: float = poles[i]
		var lean := 0.10 if i == 2 else -0.03 if i == 4 else 0.015
		p.save()
		p.at(x, y, 1, 1, lean)
		p.rect(-1.8, -116, 3.6, 116, pc)
		p.rect(-1.8, -116, 0.8, 116, Color(0.5, 0.58, 0.75, 0.30))
		p.rect(-15, -108, 30, 2.4, pc)
		p.rect(-11, -98, 22, 2.0, pc)
		for k: float in [-13.0, -5.0, 5.0, 13.0]:
			p.rect(k - 0.8, -112, 1.6, 4, _rgba(90, 100, 110, 1))
		p.restore()
		if i > 0 and i != 3:
			for k: float in [-13.0, 13.0]:
				p.cable(float(poles[i - 1]) + k, y - 111, x + k + sin(lean) * 111, y - 111, 15 + r.randf() * 8, 0.7, Color(0.04, 0.04, 0.05, 0.95))
	p.path(PackedVector2Array([Vector2(1150 + 13, y - 110), Vector2(1172, y - 70), Vector2(1186, y - 30), Vector2(1204, y - 2)]), 0.8, Color(0.04, 0.04, 0.05))
	for d: Dictionary in DExpeditions.SIEGE_DECOR:
		var x := float(d["x"])
		if x <= World.WX:
			continue
		match d["type"]:
			"wreck":
				StreetArt.wreck(p, x, y - 1, 0.92, int(x), int(x / 100.0) % 3, _is_fire(x))
			"rubble":
				StreetArt.rubble(p, x, y, 0.95, int(x))
			"lamppost":
				StreetArt.lamp(p, x, y, 108, 1.0, int(x) == 730, 0.05 if int(x) == 1140 else 0.0)
			"sign":
				StreetArt.sign_post(p, x, y, 0.95, int(x), Color("#6a2018"), "DANGER" if int(x) != 1320 else "SECTOR 9", Color("#d8ccb8"))
	for f: Dictionary in STREET_FIRES:
		if not f["wreck"]:
			StreetArt.barrel(p, f["x"], y - 1, 0.9, Color("#4a3a30"))
		p.glow(f["x"], y + 2, 70, 12, Color(1.0, 0.42, 0.12, 0.34))
	StreetArt.barrier(p, 604, y + 3, 40, 0.9, 5)
	StreetArt.barrier(p, 1224, y + 3, 40, 0.9, 9)
	StreetArt.bags(p, 466, y + 1, 0.9, 4)
	StreetArt.bags(p, 1110, y + 1, 0.9, 5, 4)
	StreetArt.bags(p, 1590, y + 1, 0.9, 6)


static func _is_fire(x: float) -> bool:
	for f: Dictionary in STREET_FIRES:
		if f["wreck"] and absf(float(f["x"]) - x) < 10.0:
			return true
	return false


static func _ruin_wall(p: Scenery.Pen, r: RandomNumberGenerator, x: float, w: float, h: float, y: float, kind: int) -> void:
	var n := maxi(5, int(w / 8.0))
	var top := PackedVector2Array()
	var hi := r.randf() < 0.5
	for i in n + 1:
		var t := i / float(n)
		var f := (1.0 - t) if hi else t
		top.append(Vector2(x + w * t, y - h * (0.30 + 0.70 * floorf(f * 4.0 + r.randf() * 0.8) / 4.0) + r.randf() * 2))
	var pts := top.duplicate()
	pts.append(Vector2(x + w, y))
	pts.append(Vector2(x, y))
	var cols := {Scenery.BRICK: Color("#4a302a"), Scenery.CONCRETE: Color("#403f44"), Scenery.PLASTER: Color("#474238")}
	p.surf_poly(kind, pts, cols[kind], Vector2(x * 1.7, 0))
	p.path(top, 1.5, Color(0.62, 0.70, 0.90, 0.40))
	# A doorway or window, seen through to the dark.
	var wx := x + w * (0.22 if hi else 0.58)
	p.rect(wx - 1, y - h * 0.46 - 1, 15, h * 0.30 + 2, Color("#1b1a1e"))
	p.rect(wx, y - h * 0.46, 13, h * 0.30, Color("#08080c"))
	p.line(wx, y - h * 0.32, wx + 13, y - h * 0.40, 1.6, Color("#38291f"))
	p.vgrad(x, y - 20, w, 20, Color(0, 0, 0, 0), Color(0, 0, 0, 0.55))
	StreetArt.rubble(p, x + (w if hi else 0.0), y, 0.55, int(x) + 3, 40)


# ── Layers ─────────────────────────────────────────────────────────

const VARIANTS := ["night", "fog", "acid", "dawn"]


static func _variant(mod: Variant) -> String:
	return mod if mod is String and VARIANTS.has(mod) else ""


## A layer's texture, painted on first use.
static func layer(id: String, mod: Variant = null) -> Texture2D:
	var sc := SpriteCache.screen_scale()
	# Not the graphics level: a step down must not stall on repainting.
	var key := "siege|%.2f|" % sc
	if key != _key:
		Scenery.release("siege|")
		Scenery.release("fort|")
		_key = key
	var q := minf(sc, Scenery.max_k())
	match id:
		"sky":
			var v := _variant(mod)
			return Scenery.bake(key + "sky" + v, _box("sky"), minf(q, 1.5), func(p: Scenery.Pen) -> void: _sky(p, v), false)
		"far":
			return Scenery.bake(key + id, _box(id), minf(q, 1.25), _far)
		"mid":
			return Scenery.bake(key + id, _box(id), minf(q, 1.5), _mid)
		"near":
			return Scenery.bake(key + id, _box(id), q, _near)
	var gid := key + "ground" + Settings.lang + weather
	if not Scenery.has(gid):
		Scenery.release(key + "ground")   # yesterday's weather
	return Scenery.bake(gid, _box("ground"), q, _ground)


static var _key: String = ""
## Rain or snow on the ground ("" for neither), and how far the sun is
## up (0..1): set by who draws, before d_bg.
static var weather: String = ""
static var dawn: float = 0.0


static func _box(id: String) -> Rect2:
	var h := float(HORIZON) + 2.0
	match id:
		"sky":
			return Rect2(0, 0, World.CW, h)
		"far":
			return Rect2(0, h - 246, layer_w(FAR), 246)
		"mid":
			return Rect2(0, h - 226, layer_w(MID), 226)
		"near":
			return Rect2(0, h - 170, layer_w(CITY_FIRE_PARALLAX), 170)
	return Rect2(0, GROUND_TOP, World.WORLD_W, World.CH - GROUND_TOP)


## Paints one missing layer (so a loading screen can spread them over
## frames). Returns true when all are ready.
static func warm_step(mod: Variant = null) -> bool:
	for id: String in LAYERS:
		var before := Scenery.painted
		layer(id, mod)
		if Scenery.painted != before:
			return false
	return true


static func _blit(ci: CanvasItem, id: String, x: float, mod: Variant = null) -> void:
	var b := _box(id)
	b.position.x += x
	ci.draw_texture_rect(layer(id, mod), b, false)


## The street, only the stretch on screen.
static func _d_ground(ci: CanvasItem, cam_x: float, view: Transform2D) -> void:
	var b := _box("ground")
	var t := layer("ground")
	var x0 := clampf(cam_x - 12.0, 0.0, b.size.x)
	var r := Rect2(x0, b.position.y, minf(b.size.x - x0, World.CW / view.x.x + 24.0), b.size.y)
	var k := t.get_width() / b.size.x
	ci.draw_texture_rect_region(t, r, Rect2(x0 * k, 0, r.size.x * k, t.get_height()))


# The sky, its clouds and the rows of buildings are composed into one
# texture a few times a second (or when the camera moves): every frame
# then draws one opaque layer instead of five blended ones.
const SKY_PAD := 8.0
static var _sky_vp: SubViewport
static var _sky_item: Node2D
static var _sky_key: String = ""
static var _sky_tick: int = 0
static var _sky_drawn: int = 0
static var _sky_due: int = 0
static var _sky_draw: Callable


static func _cloud_step() -> float:
	return 100.0 if Gfx.level == Gfx.HIGH else 1500.0 if Gfx.level == Gfx.MEDIUM else 1e9


static func _draw_skyline(ci: CanvasItem, view: Transform2D, cam_x: float, now: float, mod: Variant, up: float) -> void:
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x, 0)))
	_blit(ci, "sky", 0, mod)
	if up > 0.0:
		# The morning's sky over the night's.
		var b := _box("sky")
		ci.draw_texture_rect(layer("sky", "dawn"), b, false, Color(up, up, up, up))
	var tint := Color(0.42, 0.48, 0.64, 0.85)
	if weather != "":
		tint = Color(0.30, 0.35, 0.46, 1.0) if weather == "rain" else Color(0.50, 0.56, 0.68, 1.0)
	match mod:
		"night":
			tint = Color(0.09, 0.10, 0.15, 0.7)
		"fog":
			tint = Color(0.44, 0.50, 0.56, 0.8)
		"acid":
			tint = Color(0.32, 0.42, 0.26, 0.7)
		"dawn":
			tint = Color(0.86, 0.52, 0.46, 0.45)
	tint = tint.lerp(Color(0.86, 0.52, 0.46, 0.45), up)
	if weather != "":
		_clouds(ci, now if Gfx.level > Gfx.LOW else 0.0, 0, 190, 760, 0.0040, tint, 0.9 * (1.0 - up * 0.6))
	if Gfx.level > Gfx.LOW:
		_clouds(ci, now, 18, 122, 620, 0.0052, tint, 0.85)
		_clouds(ci, now, 120, 150, 900, 0.0030, tint * Color(0.9, 0.7, 0.66), 0.62)
	else:
		_clouds(ci, 0.0, 60, 150, 900, 0.0, tint, 0.7)
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x * (1 - FAR), 0)))
	_blit(ci, "far", -20)
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x * (1 - MID), 0)))
	_blit(ci, "mid", -20)
	_flicker(ci, now)
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x * (1 - CITY_FIRE_PARALLAX), 0)))
	_blit(ci, "near", -20)


## A sheet of clouds `h` high drifting left, repeated every `w`.
static func _clouds(ci: CanvasItem, now: float, y: float, h: float, w: float, speed: float, col: Color, a: float) -> void:
	var u := fposmod(now * speed / w, 1.0)
	var k := col.a * a
	ci.draw_texture_rect_region(Scenery.live_tex(Scenery.CLOUDS), Rect2(-10, y, World.CW + 20, h), Rect2(u * 512, 0, (World.CW + 20) / w * 512, 128), Color(col.r * k, col.g * k, col.b * k, k))


## The fires and lamps of the street in the wet road.
static func d_wet(ci: CanvasItem, now: float, cam_x: float) -> void:
	var out := []
	for i in STREET_FIRES.size():
		var f: Dictionary = STREET_FIRES[i]
		if absf(float(f["x"]) - cam_x - World.CW * 0.5) < World.CW * 0.8:
			var big: bool = f["wreck"]
			out.append([f["x"], 330.0, 30.0 if big else 13.0, 96.0 if big else 64.0, Color(1.0, 0.44, 0.14, (0.42 if big else 0.3) * Lighting.flick(now, i + 3))])
	out.append([754.0, 330.0, 15.0, 110.0, Color(1.0, 0.72, 0.40, 0.34 * lamp_level(now))])
	for q: Array in [[210.0, 0.24], [262.0, 0.2]]:
		out.append([q[0], 356.0, 20.0, 80.0, Color(1.0, 0.92, 0.74, q[1])])
	Weather.reflections(ci, out, now)


## Lamps that fail in the mid city.
static func _flicker(ci: CanvasItem, now: float) -> void:
	var r := Skyline.rng(5)
	for i in 5:
		var x := 60 + r.randf() * (layer_w(MID) - 120)
		var y := HORIZON - 30 - r.randf() * 50
		if sin(now / (170.0 + i * 41.0) + i * 2.0) * sin(now / (610.0 + i * 77.0)) > -0.15:
			ci.draw_rect(Rect2(x, y, 3.4, 5.0), Color(1.0, 0.78, 0.46, 1.0))
			Scenery.light(ci, Vector2(x + 1.7, y + 2.5), 11, 11, Color(1.0, 0.66, 0.30, 0.35))


static func _d_skyline(ci: CanvasItem, view: Transform2D, cam_x: float, now: float, mod: Variant) -> void:
	var z := view.x.x
	var still := Transform2D(Vector2(z, 0), Vector2(0, z), Vector2(-cam_x * z, World.ZOOM_FY * (1.0 - z)))
	var shake := view.origin - still.origin
	var size := Vector2(World.CW + SKY_PAD * 2.0, HORIZON + 2 + SKY_PAD)
	var k := minf(SpriteCache.screen_scale(), minf(Scenery.max_k(), 1.5))
	if _sky_vp == null or not is_instance_valid(_sky_vp):
		_sky_vp = SubViewport.new()
		_sky_vp.name = "Skyline"
		_sky_vp.disable_3d = true
		_sky_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_sky_item = Node2D.new()
		_sky_item.material = Scenery.premult()
		_sky_item.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_sky_item.draw.connect(func() -> void:
			if _sky_draw.is_valid():
				_sky_draw.call())
		_sky_vp.add_child(_sky_item)
		WorldView.early().add_child(_sky_vp)
		_sky_key = ""
	var key := "%.2f|%.3f|%.2f|%s|%d|%s|%.3f" % [cam_x, z, k, _variant(mod), Gfx.level, weather, dawn]
	var tick := int(now / _cloud_step())
	var drawn := Engine.get_frames_drawn()
	# For the clouds alone it waits a few frames, however slow they are.
	# And once more a few frames after a change: composed in the frame
	# that paints the layers (a new window scale) it would stay black.
	var due := _sky_due > 0 and drawn >= _sky_due
	if key != _sky_key:
		_sky_due = drawn + 4
	elif due:
		_sky_due = 0
	if key != _sky_key or due or (tick != _sky_tick and drawn - _sky_drawn >= 8):
		_sky_key = key
		_sky_tick = tick
		_sky_drawn = drawn
		_sky_vp.size = Vector2i((size * k).ceil())
		_sky_item.scale = Vector2(k, k)
		var pad := Transform2D(0.0, Vector2(SKY_PAD, SKY_PAD)) * still
		var up := dawn   # drawn later, when it may have moved on
		_sky_draw = func() -> void:
			# The page colour behind the pads and the zoomed-out edges.
			_sky_item.draw_rect(Rect2(Vector2.ZERO, size), Color("#02040a"))
			_draw_skyline(_sky_item, pad, cam_x, now, mod, up)
		_sky_item.queue_redraw()
		_sky_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	ci.draw_set_transform_matrix(Transform2D(0.0, shake - Vector2(SKY_PAD, SKY_PAD)))
	ci.draw_texture_rect(_sky_vp.get_texture(), Rect2(Vector2.ZERO, Vector2(_sky_vp.size) / k), false)


# ── Drawing ────────────────────────────────────────────────────────

## dBg: the whole backdrop in world space. view = world -> canvas item.
## cached = false paints the skyline straight into `ci`: for a caller that
## keeps the whole backdrop in a texture of its own, where a cache inside
## the cache would show a camera move late.
static func d_bg(ci: CanvasItem, view: Transform2D, cam_x: float, now: float, mod: Variant = null, cached: bool = true) -> void:
	if ci.material == null:
		ci.material = Scenery.premult()
		ci.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	MissionBack.forget()
	if cached:
		_d_skyline(ci, view, cam_x, now, mod)
	else:
		_draw_skyline(ci, view, cam_x, now, mod, dawn)
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x * (1 - CITY_FIRE_PARALLAX), 0)))
	d_plumes(ci, now, cam_x * CITY_FIRE_PARALLAX)
	ci.draw_set_transform_matrix(view)
	if Gfx.level == Gfx.HIGH:
		d_mist(ci, now, cam_x, HORIZON - 34.0, 46.0, Color(0.42, 0.40, 0.46, 0.42))
	_d_ground(ci, cam_x, view)
	if weather == "rain":
		d_wet(ci, now, cam_x)
	d_street_fires(ci, now, cam_x)
	d_lamps(ci, now, cam_x)
	if Gfx.level == Gfx.HIGH or mod == "fog":
		d_mist(ci, now * 1.3 + 9e4, cam_x, HORIZON - 4.0, 34.0, Color(0.50, 0.54, 0.62, 0.20 if mod != "fog" else 0.42))
	if Gfx.level == Gfx.HIGH:
		d_embers(ci, view, now, cam_x)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Smoke, flames and glow of the city fires, kind by kind so that each
## kind is one draw call. `off` = how far the layer has moved (what is
## off screen is not drawn).
static func d_plumes(ci: CanvasItem, now: float, off: float) -> void:
	var seen: Array[int] = []
	for k in CITY_FIRES.size():
		var x: float = CITY_FIRES[k]["x"]
		if x - off > -190 and x - off < World.CW + 120:
			seen.append(k)
	for k in seen:
		var x: float = CITY_FIRES[k]["x"]
		var y: float = CITY_FIRES[k]["y"]
		var s: float = CITY_FIRES[k]["s"]
		var climb := 250.0 * s if Gfx.level == Gfx.HIGH else 170.0 * s
		Scenery.smoke(ci, Vector2(x, y + 2), Vector2(x + 10, y - climb), 46 * s, 0.6 * climb, 0.36 * climb, now, k * 1.7 + 0.4, Color(0.44, 0.20, 0.10, 0.85), Color(0.10, 0.11, 0.15, 0.80))
	for k in seen:
		var s: float = CITY_FIRES[k]["s"]
		var fl := 0.82 + 0.18 * sin(now / 90 + k * 2) * sin(now / 53 + k)
		Scenery.light(ci, Vector2(CITY_FIRES[k]["x"], float(CITY_FIRES[k]["y"]) - 10 * s), 110 * s, 84 * s, Color(1.0, 0.38, 0.10, 0.42 * fl))
	var bed := Scenery.FlameBed.new()
	for k in seen:
		var s: float = CITY_FIRES[k]["s"]
		var x: float = float(CITY_FIRES[k]["x"]) - 34.0 * s
		var y: float = float(CITY_FIRES[k]["y"]) + 9.0 * s
		# Tongues of every size, close together or with a gap, tallest
		# somewhere off the middle.
		var peak := 0.25 + 0.5 * _rnd(k, 90)
		for j in 6:
			var r := _rnd(k, j)
			var t := j / 5.0
			var big := (0.45 + 0.75 * r) * (1.0 - 0.55 * absf(t - peak))
			bed.add(Vector2(x, y + 5.0 * s * _rnd(k, j + 40)), (17.0 + 24.0 * big) * s, (16.0 + 52.0 * big) * s, now, k * 1.7 + j * 0.61)
			x += (7.0 + 15.0 * _rnd(k, j + 20)) * s
	bed.draw(ci)


static func _rnd(a: int, b: int) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)


## Burning wrecks and barrels behind the last lane.
static func d_street_fires(ci: CanvasItem, now: float, cam_x: float) -> void:
	var seen: Array[int] = []
	for i in STREET_FIRES.size():
		var x: float = STREET_FIRES[i]["x"]
		if x > cam_x - 120 and x < cam_x + World.CW + 120:
			seen.append(i)
	if Gfx.level == Gfx.HIGH:
		for i in seen:
			if STREET_FIRES[i]["wreck"]:
				var q := Vector2(STREET_FIRES[i]["x"], STREET_FIRES[i]["y"])
				Scenery.smoke(ci, q + Vector2(0, -8), q + Vector2(18, -150), 20, 74, 44, now, i * 0.9, Color(0.34, 0.17, 0.10, 0.62), Color(0.11, 0.12, 0.15, 0.55))
	for i in seen:
		var f: Dictionary = STREET_FIRES[i]
		var q := Vector2(f["x"], f["y"])
		var w: float = f["w"]
		var h: float = f["h"]
		if f["wreck"]:
			Scenery.flames(ci, q + Vector2(-8, -2), w * 0.7, h, now, i * 0.4)
			Scenery.flames(ci, q + Vector2(7, 0), w * 0.6, h * 0.72, now, i * 0.4 + 0.45)
		else:
			Scenery.flames(ci, q + Vector2(0, -1), w * 1.25, h * 1.1, now, i * 0.7)
	for i in seen:
		var q := Vector2(STREET_FIRES[i]["x"], STREET_FIRES[i]["y"])
		var w: float = STREET_FIRES[i]["w"]
		var fl := 0.80 + 0.20 * sin(now / 83 + i * 2) * sin(now / 47 + i)
		Scenery.light(ci, q + Vector2(0, -8), w * 2.6, w * 2.2, Color(1.0, 0.42, 0.12, 0.40 * fl))
		if Gfx.level == Gfx.HIGH:
			# In the wet asphalt below.
			Scenery.light(ci, q + Vector2(0, 34), w * 1.5, 18, Color(1.0, 0.40, 0.12, 0.16 * fl))


## The street lamp that still works, on and off.
static func d_lamps(ci: CanvasItem, now: float, cam_x: float) -> void:
	var x := 754.0
	if x < cam_x - 80 or x > cam_x + World.CW + 80:
		return
	var on := lamp_level(now)
	Scenery.light(ci, Vector2(x, HORIZON - 112), 30, 26, Color(1.0, 0.86, 0.60, 0.75 * on))
	var c := Color(1.0 * 0.15 * on, 0.86 * 0.15 * on, 0.6 * 0.15 * on, 0.0)
	var z := Color(0, 0, 0, 0)
	ci.draw_polygon(PackedVector2Array([Vector2(x - 5, HORIZON - 111), Vector2(x + 5, HORIZON - 111), Vector2(x + 46, HORIZON + 10), Vector2(x - 46, HORIZON + 10)]), PackedColorArray([c, c, z, z]))


static func lamp_level(now: float) -> float:
	var s := sin(now / 340.0) * sin(now / 97.0)
	return 0.25 if s > 0.62 else 1.0 if fposmod(now, 9000.0) > 700.0 else 0.4 + 0.6 * float(int(now / 60.0) % 2)


## A bank of low mist drifting along the street.
static func d_mist(ci: CanvasItem, now: float, cam_x: float, y: float, h: float, col: Color) -> void:
	var u := fposmod(cam_x / 700.0 + now / 90000.0, 1.0) * 256.0
	ci.draw_texture_rect_region(Scenery.live_tex(Scenery.MIST), Rect2(cam_x - 10, y, World.CW + 20, h), Rect2(u, 0, (World.CW + 20) / 700.0 * 256.0, 64), Color(col.r * col.a, col.g * col.a, col.b * col.a, col.a))


static func d_embers(ci: CanvasItem, view: Transform2D, now: float, cam_x: float) -> void:
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x, 0)))
	for i in ceili(46 * Gfx.particles()):
		var seed := i * 97.13
		var t := fmod(now / (7000 + (i % 7) * 900) + fmod(seed, 1.0), 1.0)
		var x := (World.CW + 40) * (1 - t) - 20 + sin(t * 9 + i) * 14
		var y := (i * 53) % (World.GY + 60) + sin(t * 5 + i * 0.7) * 20 - t * 60
		var ember := i % 5 == 0
		var a := 0.55 + 0.4 * sin(now / 120 + i) if ember else 0.30
		var col := Color(1.0 * a, (0.55 + (i % 3) * 0.12) * a, 0.22 * a, a * 0.4) if ember else Color(0.50 * a, 0.49 * a, 0.48 * a, a)
		var d := 1.6 if ember else 1.2
		ci.draw_rect(Rect2(x, y, d, d), col)
