class_name RoomArt
## The two sortie worlds that are not a street: a room behind a door
## (one screen, Rooms.ROOM_W wide) and the rooftop of the finale.

const MGY := Depth.MGY
const INK := Color(0.030, 0.030, 0.038)
## The back wall of a room hangs from this height; above it the ceiling
## comes towards the viewer.
const WALL_TOP := 176.0
const SIDE := 34.0


static func _c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


static func room(p: Scenery.Pen, plan: Dictionary) -> void:
	var it: Dictionary = Places.INTERIORS[plan["interior"]]
	var W := float(plan["W"])
	var wall := Color(it["wall"][1])
	var dado := Color(it["dado"])
	var r := Skyline.rng(int(plan["seed"]))
	var off := Vector2(int(plan["seed"]) % 700, 0)
	var x0 := SIDE
	var x1 := W - SIDE
	# Ceiling: joists running to the back wall.
	p.surf_poly(Scenery.PLASTER, PackedVector2Array([Vector2(-10, 20), Vector2(W + 10, 20), Vector2(x1, WALL_TOP), Vector2(x0, WALL_TOP)]), BuildingArt.dim(wall, 0.30), off)
	for i in 15:
		var t := i / 14.0
		var a := Vector2(lerpf(-120, W + 120, t), 20)
		var b := Vector2(lerpf(x0, x1, t), WALL_TOP)
		p.line(a.x, a.y, b.x, b.y, 7.0, INK)
		p.line(a.x + 2, a.y, b.x + 1, b.y, 3.4, BuildingArt.dim(wall, 0.40))
	for y: float in [58.0, 98.0, 132.0, 158.0]:
		p.rect(0, y, W, 1.6 + (y - 50) * 0.02, Color(0, 0, 0, 0.35))
	p.vgrad(0, 20, W, WALL_TOP - 20, Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.10))
	# A duct or pipes under it.
	p.rect(x0, WALL_TOP + 6, x1 - x0, 13, INK)
	p.surf(Scenery.STEEL, x0, WALL_TOP + 7, x1 - x0, 11, _c(104, 106, 104), off)
	p.rect(x0, WALL_TOP + 7, x1 - x0, 1.0, Color(1, 1, 1, 0.25))
	for i in 9:
		p.rect(x0 + 40 + i * 100, WALL_TOP + 4, 5, 17, _c(70, 70, 68))
	# Back wall and its lower part.
	p.surf(it["wall"][0], x0, WALL_TOP + 19, x1 - x0, MGY - WALL_TOP - 19, BuildingArt.dim(wall, 0.86), off)
	p.surf(Scenery.PLASTER, x0, MGY - 54, x1 - x0, 54, BuildingArt.dim(dado, 0.95), off)
	p.rect(x0, MGY - 56, x1 - x0, 2.4, BuildingArt.dim(dado, 1.6))
	p.rect(x0, MGY - 53.6, x1 - x0, 1.6, Color(0, 0, 0, 0.4))
	p.rect(x0, MGY - 6, x1 - x0, 6, BuildingArt.dim(dado, 0.5))
	p.vgrad(x0, WALL_TOP + 19, x1 - x0, 46, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
	# Side walls, coming forward.
	for s: Array in [[x0, -14.0, 1.0], [x1, W + 14.0, -1.0]]:
		var pts := PackedVector2Array([Vector2(float(s[0]), WALL_TOP), Vector2(float(s[0]), MGY), Vector2(float(s[1]), MGY + 74), Vector2(float(s[1]), 0)])
		p.surf_poly(it["wall"][0], pts, BuildingArt.dim(wall, 0.42), off)
		p.shade(pts, PackedColorArray([Color(0, 0, 0, 0.10), Color(0, 0, 0, 0.10), Color(0, 0, 0, 0.7), Color(0, 0, 0, 0.7)]))
		p.line(float(s[0]), WALL_TOP, float(s[0]), MGY, 1.4, INK)
	for l: Dictionary in plan["lamps"]:
		var ll := l.duplicate()
		ll["col"] = Color(it["lamp"])
		BuildingArt.light_pool(p, ll)
	# What hangs on the wall, then the furniture, clear of the way out.
	BuildingArt.hang(p, r, it, 128, W - 70, WALL_TOP + 38, WALL_TOP + 64, [], 0.8, 1.22)
	BuildingArt.furnish(p, r, it["ground"], 124, W - 48, MGY - 1, 88.0, [], 1.28)
	p.vgrad(x0, MGY - 100, x1 - x0, 100, Color(0.02, 0.02, 0.035, 0.10), Color(0.02, 0.02, 0.035, 0.34))
	exit_door(p, Rooms.ROOM_EXIT_X, plan)
	_floor(p, it, 0, W, Depth.ROOM_BAND, plan["lamps"], Color(it["lamp"]), int(plan["seed"]), x0, x1)
	for l: Dictionary in plan["lamps"]:
		var ll := l.duplicate()
		ll["col"] = Color(it["lamp"])
		p.save()
		p.at(float(l["x"]), float(l["y"]), 1.35, 1.35)
		ll["x"] = 0.0
		ll["y"] = 0.0
		BuildingArt.hanging_lamp(p, ll, 24.0)
		p.restore()


static func exit_door(p: Scenery.Pen, x: float, plan: Dictionary) -> void:
	var K: Dictionary = Rooms.ROOM_KINDS[plan["door"]["kind"]]
	var top := MGY - 66.0
	var col := Color(K["door"])
	p.glow(x, top + 24, 60, 62, _c(70, 220, 130, 0.30))
	p.rect(x - 23, top - 6, 46, 72, INK)
	p.surf(Scenery.STEEL, x - 21.4, top - 4.4, 42.8, 70.4, _c(140, 128, 108), Vector2(4, 4))
	p.rect(x - 18, top - 1, 36, 67, INK)
	p.vgrad(x - 17, top, 34, 66, _c(30, 44, 74), _c(66, 60, 72))
	p.rect(x - 17, top + 40, 14, 26, _c(16, 20, 32))
	p.rect(x + 1, top + 30, 16, 36, _c(12, 16, 26))
	p.rect(x + 6, top + 36, 3, 4, _c(255, 184, 96))
	p.poly(PackedVector2Array([Vector2(x - 17, top), Vector2(x - 6, top + 5), Vector2(x - 6, MGY + 3), Vector2(x - 17, MGY)]), col)
	p.line(x - 6, top + 5, x - 6, MGY + 3, 1.4, INK)
	p.circ(x - 8.4, MGY - 30, 1.5, _c(236, 200, 100))
	p.rect(x - 21, top - 26, 42, 15, INK)
	p.rect(x - 20, top - 25, 40, 13, _c(16, 92, 50))
	p.text(x, top - 15, I18n.t("EXIT"), 9, _c(214, 255, 226))
	p.glow(x, MGY + 6, 40, 9, _c(90, 200, 150, 0.30))


static func _floor(p: Scenery.Pen, it: Dictionary, x0: float, x1: float, band: float, lamps: Array, lamp_col: Color, seed: int, wx0: float, wx1: float) -> void:
	var front := MGY + band + 8
	var col := Color(it["floor"][1])
	p.surf(it["floor"][0], x0, MGY, x1 - x0, front - MGY, BuildingArt.dim(col, 0.82), Vector2(seed % 400, 0))
	p.vgrad(wx0, MGY, wx1 - wx0, 12, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0))
	for l: Dictionary in lamps:
		if float(l["on"]) > 0.0 and float(l["x"]) > x0 and float(l["x"]) < x1:
			p.glow(l["x"], MGY + band * 0.45, 120, 32, Color(lamp_col, 0.13 if not l["flick"] else 0.07))
	var r := Skyline.rng(seed + 5)
	StreetArt.litter(p, x0 + 40, x1 - 20, MGY + 5, front - 4, int((x1 - x0) / 15.0), seed + 2)
	if r.randf() < 0.75:
		StreetArt.blood(p, x0 + 120 + r.randf() * (x1 - x0 - 200), MGY + 8 + r.randf() * band * 0.7, 26, seed)
	p.rect(x0, front, x1 - x0, 1.4, BuildingArt.dim(col, 1.3))
	p.surf(Scenery.CONCRETE, x0, front + 1.4, x1 - x0, 9, BuildingArt.dim(col, 0.42))
	p.vgrad(x0, front + 6, x1 - x0, 530 - front, _c(9, 9, 12), _c(4, 4, 6))


# ── The rooftop ────────────────────────────────────────────────────

## Behind the parapet the city (drawn by MissionBack at its parallax);
## the raised landing pad is the upper floor the mission gives.
static func rooftop(p: Scenery.Pen, m: Dictionary, plan: Dictionary) -> void:
	var W := float(plan["W"])
	var seed := int(plan["seed"])
	var r := Skyline.rng(seed)
	# Parapet.
	p.surf(Scenery.BRICK, -20, MGY - 34, W + 40, 34, _c(96, 74, 66), Vector2(50, 0))
	p.vgrad(-20, MGY - 34, W + 40, 34, Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
	p.rect(-20, MGY - 39, W + 40, 7, INK)
	p.surf(Scenery.CONCRETE, -20, MGY - 38, W + 40, 5, _c(126, 124, 122))
	p.rect(-20, MGY - 38, W + 40, 1.0, _c(190, 212, 255, 0.65))
	var x := 90.0
	while x < W - 40:
		match r.randi() % 5:
			0:
				_stairhead(p, x)
				x += 96
			1:
				_tank(p, x + 30)
				x += 90
			2:
				_vents(p, x, r)
				x += 80
			3:
				Skyline._mast(p, x + 12, MGY - 36, 118, _c(40, 44, 54), true)
				_dish(p, x + 46, MGY - 38)
				x += 74
			4:
				_skylight(p, x)
				x += 90
		x += 30 + r.randf() * 70
	for q: Dictionary in m.get("platforms", []):
		if q["type"] == "floor":
			_pad(p, float(q["x"]), float(q["y"]), float(q["w"]))
	for l: Dictionary in m.get("ladders", []):
		if l["type"] == "stairs":
			BuildingArt.stairs(p, l)
		else:
			BuildingArt.ladder(p, l)
	for l: Dictionary in plan["lamps"]:
		_flood(p, l)
	var front := MGY + Depth.BAND + 6
	p.surf(Scenery.EARTH, -20, MGY, W + 40, front - MGY, _c(82, 84, 90), Vector2(seed % 300, 0))
	p.vgrad(-20, MGY, W + 40, 10, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
	# Tar seams, puddles, a painted H half worn off.
	x = 0.0
	while x < W:
		p.line(x, MGY + 1, x - 4, front, 2.0, Color(0, 0, 0, 0.30))
		x += 118.0
	p.rect(-20, MGY + 30, W + 40, 1.8, Color(0, 0, 0, 0.26))
	x = 160.0
	while x < W:
		StreetArt.puddle(p, x, MGY + 16 + r.randf() * 44, 26 + r.randf() * 36, 4 + r.randf() * 3, int(x), _c(50, 70, 104), 0.3)
		x += 190 + r.randf() * 160
	var hx := float(m.get("defendAnchor", W * 0.5)) + 210
	p.ring(hx, MGY + 38, 0.1, 0.1, Color(0, 0, 0, 0))
	var circle := PackedVector2Array()
	for i in 41:
		circle.append(Vector2(hx + cos(TAU * i / 40.0) * 112, MGY + 38 + sin(TAU * i / 40.0) * 27))
	p.path(circle, 3.4, _c(214, 176, 60, 0.50))
	for q: Array in [[-30, 24, -34, 52], [30, 24, 34, 52], [-32, 38, 32, 38]]:
		p.line(hx + float(q[0]), MGY + float(q[1]), hx + float(q[2]), MGY + float(q[3]), 6.0, _c(212, 212, 204, 0.42))
	StreetArt.litter(p, 0, W, MGY + 4, front - 3, int(W / 12), seed)
	StreetArt.blood(p, W * 0.4, MGY + 30, 30, 5)
	# The edge of the roof, the street far below.
	p.rect(-20, front, W + 40, 9, INK)
	p.surf(Scenery.CONCRETE, -20, front + 1, W + 40, 7, _c(120, 120, 122))
	p.rect(-20, front + 1, W + 40, 1.0, _c(190, 212, 255, 0.5))
	p.vgrad(-20, front + 9, W + 40, 530 - front - 9, _c(12, 14, 20), _c(4, 5, 8))


static func _stairhead(p: Scenery.Pen, x: float) -> void:
	p.rect(x - 1, MGY - 87, 74, 87, INK)
	p.surf(Scenery.BRICK, x, MGY - 86, 72, 86, _c(104, 80, 70), Vector2(x, 0))
	p.rect(x - 5, MGY - 92, 82, 7, INK)
	p.surf(Scenery.CONCRETE, x - 4, MGY - 91, 80, 5, _c(120, 120, 120))
	p.rect(x - 4, MGY - 91, 80, 0.9, _c(190, 212, 255, 0.6))
	p.rect(x + 22, MGY - 61, 28, 61, INK)
	p.surf(Scenery.STEEL, x + 23, MGY - 60, 26, 60, _c(80, 92, 104), Vector2(x, 40))
	p.rect(x + 30, MGY - 52, 12, 14, _c(16, 20, 26))
	p.rect(x + 30, MGY - 74, 12, 6, _c(255, 208, 130))
	p.glow(x + 36, MGY - 64, 40, 34, _c(255, 190, 100, 0.30))
	p.vgrad(x, MGY - 40, 72, 40, Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))


static func _tank(p: Scenery.Pen, x: float) -> void:
	for lx: float in [-20.0, -7.0, 7.0, 20.0]:
		p.line(x + lx, MGY - 2, x + lx * 0.85, MGY - 78, 3.6, INK)
		p.line(x + lx, MGY - 2, x + lx * 0.85, MGY - 78, 2.0, _c(86, 74, 64))
	p.line(x - 20, MGY - 6, x + 17, MGY - 70, 1.4, _c(76, 66, 58))
	p.line(x + 20, MGY - 6, x - 17, MGY - 70, 1.4, _c(76, 66, 58))
	p.rect(x - 28, MGY - 134, 56, 57, INK)
	p.surf(Scenery.PLANKS, x - 27, MGY - 133, 54, 55, _c(118, 90, 66), Vector2(x, 0))
	p.hgrad(x - 27, MGY - 133, 27, 55, Color(0, 0, 0, 0.35), Color(0, 0, 0, 0))
	p.hgrad(x, MGY - 133, 27, 55, Color(0, 0, 0, 0), Color(0, 0, 0, 0.55))
	for k in 3:
		p.rect(x - 27, MGY - 124 + k * 17, 54, 1.8, INK)
	p.poly(PackedVector2Array([Vector2(x - 32, MGY - 133), Vector2(x, MGY - 156), Vector2(x + 32, MGY - 133)]), INK)
	p.surf_poly(Scenery.SHEET, PackedVector2Array([Vector2(x - 30, MGY - 134), Vector2(x, MGY - 154), Vector2(x + 30, MGY - 134)]), _c(92, 96, 102))
	p.line(x, MGY - 154.6, x + 31, MGY - 133.6, 1.0, _c(190, 212, 255, 0.6))


static func _vents(p: Scenery.Pen, x: float, r: RandomNumberGenerator) -> void:
	Furniture.box(p, x, MGY - 42, 42, 42, _c(112, 116, 118))
	p.circ(x + 21, MGY - 22, 14, _c(28, 30, 34))
	for k in 5:
		p.line(x + 21, MGY - 22, x + 21 + cos(k * TAU / 5 + 0.4) * 12, MGY - 22 + sin(k * TAU / 5 + 0.4) * 12, 3.4, _c(82, 86, 90))
	p.circ(x + 21, MGY - 22, 3, _c(120, 122, 124))
	for k in 2:
		var px := x + 52 + k * 13
		var h := 26 + r.randf() * 22
		p.rect(px - 1, MGY - h, 9, h, INK)
		p.rect(px, MGY - h, 7, h, _c(104, 108, 112))
		p.rect(px, MGY - h, 1.4, h, _c(190, 212, 255, 0.4))
		p.poly(PackedVector2Array([Vector2(px - 3, MGY - h), Vector2(px + 3.5, MGY - h - 7), Vector2(px + 10, MGY - h)]), _c(84, 88, 92))


static func _dish(p: Scenery.Pen, x: float, y: float) -> void:
	p.rect(x - 1.4, y - 16, 2.8, 16, _c(60, 62, 66))
	p.ell(x + 2, y - 24, 15, 12, INK, -0.5)
	p.ell(x + 2, y - 24, 13.6, 10.6, _c(140, 144, 148), -0.5)
	p.ell(x + 4, y - 23, 10, 7.4, _c(96, 100, 106), -0.5)
	p.line(x + 3, y - 23, x + 14, y - 31, 1.2, INK)


static func _skylight(p: Scenery.Pen, x: float) -> void:
	p.poly(PackedVector2Array([Vector2(x, MGY), Vector2(x + 10, MGY - 27), Vector2(x + 72, MGY - 27), Vector2(x + 82, MGY)]), INK)
	for k in 4:
		var a := x + 12 + k * 15.4
		p.shade(PackedVector2Array([Vector2(a, MGY - 25), Vector2(a + 13, MGY - 25), Vector2(a + 15, MGY - 3), Vector2(a - 1.6, MGY - 3)]),
			PackedColorArray([_c(200, 150, 80), _c(200, 150, 80), _c(110, 74, 44), _c(110, 74, 44)]) if k != 2 else PackedColorArray([_c(20, 24, 32), _c(20, 24, 32), _c(12, 14, 20), _c(12, 14, 20)]))
	p.glow(x + 41, MGY - 20, 60, 34, _c(255, 180, 90, 0.28))


static func _pad(p: Scenery.Pen, x: float, y: float, w: float) -> void:
	# Steel deck on trusses.
	var px := x + 8
	while px < x + w - 4:
		p.rect(px - 1, y + 5, 8, MGY - y - 5, INK)
		p.surf(Scenery.STEEL, px, y + 6, 6, MGY - y - 6, _c(100, 104, 110), Vector2(px, 0))
		p.rect(px, y + 6, 1.2, MGY - y - 6, _c(200, 216, 240, 0.4))
		if px + 116 < x + w:
			p.line(px + 5, MGY - 6, px + 114, y + 10, 2.6, INK)
			p.line(px + 5, MGY - 6, px + 114, y + 10, 1.4, _c(88, 92, 98))
			p.line(px + 5, y + 10, px + 114, MGY - 6, 2.6, INK)
			p.line(px + 5, y + 10, px + 114, MGY - 6, 1.4, _c(88, 92, 98))
		px += 116.0
	p.rect(x - 1, y - 3, w + 2, 12, INK)
	p.surf(Scenery.STEEL, x, y - 2, w, 10, _c(116, 120, 126), Vector2(7, 0))
	p.rect(x, y - 2, w, 1.0, _c(226, 234, 250, 0.8))
	var k := 0
	var sx := x + 2
	while sx < x + w - 8:
		p.poly(PackedVector2Array([Vector2(sx, y + 7.4), Vector2(sx + 5, y + 2), Vector2(sx + 10, y + 2), Vector2(sx + 5, y + 7.4)]), _c(214, 170, 44, 0.85) if k % 2 == 0 else _c(26, 26, 28), false)
		sx += 10.0
		k += 1
	p.vgrad(x, y + 9, w, 18, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
	for lx: float in [x + 6, x + w - 9]:
		p.rect(lx, y - 7, 3, 5, INK)
		p.glow(lx + 1.5, y - 7, 14, 12, _c(255, 60, 40, 0.6))
		p.circ(lx + 1.5, y - 7.6, 1.8, _c(255, 110, 80))


static func _flood(p: Scenery.Pen, l: Dictionary) -> void:
	var x := float(l["x"])
	var y := float(l["y"])
	p.rect(x - 2, y, 4, MGY - y, INK)
	p.rect(x - 1, y, 2, MGY - y, _c(110, 116, 124))
	p.rect(x - 13, y - 1, 26, 3, INK)
	for s: float in [-11.0, 1.0]:
		p.rect(x + s, y - 8, 10, 8, INK)
		p.rect(x + s + 1, y - 2.4, 8, 2.6, _c(240, 246, 255))
	p.glow(x, y, 34, 24, _c(200, 222, 255, 0.5))
	p.shade(PackedVector2Array([Vector2(x - 10, y + 1), Vector2(x + 10, y + 1), Vector2(x + 74, MGY), Vector2(x - 74, MGY)]),
		PackedColorArray([_c(46, 52, 62), _c(46, 52, 62), Color(0, 0, 0), Color(0, 0, 0)]), true)
