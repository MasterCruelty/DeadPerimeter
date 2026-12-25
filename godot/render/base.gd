class_name Base
## Fort Omega: a concrete wall with steel cladding, a gate, firing
## slits, sandbags, razor wire, floodlights and a watchtower, on a
## concrete apron. Four states of repair as the wall loses HP: worn;
## cracked and patched (below 70%); breached and scorched (below 45%);
## open to the rooms behind, with fires on it (below 25%). The wall is one baked texture per state
## (Scenery); beams, fires, lamps and the HP bar are live.

const BOX := Rect2(-20, World.GY - 290, World.WX + 140, 312)
## Floodlight heads, and how their beams point (radians below the
## horizon, half width).
const LAMPS := [30.0, 80.0, 130.0]
const LAMP_Y := World.GY - 185.0
const BEAM := 0.62
const BEAM_HALF := 0.34
const TOWER_X := World.WX - 22.0
const FIRES := [Vector2(World.WX - 28, World.GY - 156), Vector2(50, World.GY - 156)]


static func stage_of(pct: float) -> int:
	return 3 if pct < 0.25 else 2 if pct < 0.45 else 1 if pct < 0.7 else 0


## `fit`: what was bought and built, and snow (FortKit.fit_of).
static func texture(stage: int, fit: int = 0) -> Texture2D:
	var sc := SpriteCache.screen_scale()
	return Scenery.bake("fort|%.2f|%d|%d" % [sc, stage, fit], BOX, minf(sc, Scenery.max_k()), func(p: Scenery.Pen) -> void: paint(p, stage, fit))


static func _c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


## Where a floodlight's beam points now: they sweep slowly.
static func beam_angle(i: int, now: float) -> float:
	return BEAM + 0.10 * sin(now / (5200.0 + i * 900.0) + i * 2.1) - (i - 1) * 0.10


# ── Painting ───────────────────────────────────────────────────────

const INK := Color(0.030, 0.030, 0.038)


static func paint(p: Scenery.Pen, stage: int, fit: int = 0) -> void:
	var GY := float(World.GY)
	var WX := float(World.WX)
	var top := GY - 160.0
	_tower(p, top)
	FortKit.roof(p, top, fit)
	# The wall, its top bitten when breached.
	var edge := PackedVector2Array([Vector2(-20, top)])
	if stage >= 2:
		edge.append_array([Vector2(37, top), Vector2(41, top + 9), Vector2(48, top + 7), Vector2(54, top + 14), Vector2(60, top + 5), Vector2(66, top)])
		edge.append_array([Vector2(118, top), Vector2(123, top + 8), Vector2(130, top + 6), Vector2(136, top + 19), Vector2(146, top + 16), Vector2(152, top + 7), Vector2(158, top)])
	edge.append(Vector2(WX + 12, top))
	var wall := edge.duplicate()
	wall.append_array([Vector2(WX + 12, GY + 6), Vector2(-20, GY + 6)])
	p.surf_poly(Scenery.CONCRETE, wall, Color("#67645c"))
	p.vgrad(-20, top, WX + 32, 60, Color(0.60, 0.70, 0.95, 0.10), Color(0.6, 0.7, 0.95, 0))
	p.vgrad(-20, GY - 70, WX + 32, 76, Color(0, 0, 0, 0), Color(0, 0, 0, 0.55))
	p.hgrad(-20, top, 70, 170, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0))
	# Cast panels: joints, tie holes, a course line.
	for x: float in [40.0, 84.0, 128.0]:
		p.rect(x, top + 8, 1.5, 158, Color(0, 0, 0, 0.55))
		p.rect(x + 1.5, top + 8, 0.7, 158, Color(1, 1, 1, 0.10))
	p.rect(-20, top + 84, WX + 32, 1.3, Color(0, 0, 0, 0.45))
	p.rect(-20, top + 85.3, WX + 32, 0.6, Color(1, 1, 1, 0.08))
	for x: float in [10.0, 30.0, 52.0, 74.0, 96.0, 118.0]:
		for y: float in [top + 62, top + 98, top + 142]:
			p.circ(x, y, 1.3, Color(0, 0, 0, 0.6))
			p.circ(x + 0.4, y + 0.5, 0.6, Color(1, 1, 1, 0.12))
	_buttress(p, WX - 3, top, GY)
	_buttress(p, -6, top, GY)
	_cladding(p, top, stage)
	_slits(p, GY)
	_plating(p, GY, top, stage, fit & 3)
	_gate(p, WX / 2 + 30, GY)
	_emblem(p, GY)
	_name_board(p, GY)
	_drains(p, top, GY)
	if stage >= 1:
		_damage_1(p, GY, WX, stage)
	if stage >= 2:
		_damage_2(p, GY, WX, top)
	if stage >= 3:
		FortKit.breach(p, top, GY)
	_parapet(p, top, WX, stage)
	FortKit.foot(p, GY, fit)
	_sandbags(p, GY, WX)
	if fit & 256:
		FortKit.snow(p, top, GY, WX, stage)


static func _buttress(p: Scenery.Pen, x: float, top: float, GY: float) -> void:
	var pts := PackedVector2Array([Vector2(x, top - 3), Vector2(x + 15, top - 3), Vector2(x + 15, GY - 30), Vector2(x + 21, GY + 6), Vector2(x - 4, GY + 6), Vector2(x, GY - 30)])
	var ring := pts.duplicate()
	ring.append(pts[0])
	p.path(ring, 1.8, INK)
	p.surf_poly(Scenery.CONCRETE, pts, Color("#716d64"), Vector2(400 + x, 40))
	p.hgrad(x, top - 3, 5, 164, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0))
	p.rect(x + 14, top - 3, 1.0, 132, Color(0.66, 0.76, 1.0, 0.42))
	p.vgrad(x - 4, GY - 50, 25, 56, Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
	for i in 5:
		var y := GY - 26 + i * 7.0
		p.poly(PackedVector2Array([Vector2(x + 1, y + 4), Vector2(x + 15, y - 3), Vector2(x + 15, y + 0.5), Vector2(x + 1, y + 7.5)]), Color(0.74, 0.56, 0.14, 0.55), false)


## Steel sheets bolted over the upper wall.
static func _cladding(p: Scenery.Pen, top: float, stage: int) -> void:
	var cols := [Color("#4d5550"), Color("#58524a"), Color("#465058")]
	for i in 4:
		var x := 15.0 + i * 33.5
		if stage >= 2 and i == 1:
			continue
		var h := 40.0 if i != 2 else 34.0
		p.save()
		p.at(x, top + 9, 1, 1, 0.035 if stage >= 1 and i == 3 else 0.0)
		p.rect(-0.8, -0.8, 33.6, h + 1.6, INK)
		p.surf(Scenery.STEEL, 0, 0, 32, h, cols[i % 3], Vector2(i * 73, 0))
		p.rect(0, 0, 32, 0.9, Color(0.75, 0.82, 1.0, 0.32))
		for bx: float in [2.6, 16.0, 29.4]:
			for by: float in [3.0, h - 3.0]:
				p.circ(bx, by, 1.0, _c(20, 20, 22))
				p.circ(bx - 0.3, by - 0.3, 0.5, _c(150, 150, 150))
		p.restore()


## The plating bought at the command center: a band of thick plates under
## the slits, one between slits and cladding, then girders over both.
static func _plating(p: Scenery.Pen, GY: float, top: float, stage: int, plates: int) -> void:
	var rows := [[GY - 58.0, 38.0], [top + 52.0, 28.0]]
	for r in mini(plates, 2):
		var y: float = rows[r][0]
		var h: float = rows[r][1]
		for i in 3:
			var x := 8.0 + i * 31.5
			if stage >= 2 and i == 1 + r:
				continue
			p.save()
			p.at(x, y, 1, 1, 0.03 if stage >= 1 and i == 2 - r else 0.0)
			p.rect(-1, -1, 32, h + 2, INK)
			p.surf(Scenery.STEEL, 0, 0, 30, h, Color("#6a7076") if i % 2 else Color("#5f666e"), Vector2(i * 91 + r * 40, 60))
			p.rect(0, 0, 30, 1.2, Color(0.80, 0.88, 1.0, 0.42))
			p.rect(0, h - 1.4, 30, 1.4, Color(0, 0, 0, 0.45))
			for bx: float in [3.0, 27.0]:
				for by: float in [3.6, h * 0.5, h - 3.6]:
					p.circ(bx, by, 1.5, _c(16, 16, 18))
					p.circ(bx - 0.4, by - 0.4, 0.8, _c(175, 178, 182))
			p.restore()
	if plates >= 3:
		for x: float in [36.0, 68.0, 99.0]:
			p.rect(x - 3.2, top + 49, 8.4, 112, INK)
			p.surf(Scenery.STEEL, x - 2.4, top + 50, 6.8, 110, Color("#7a4a36"), Vector2(x * 7, 200))
			p.rect(x - 2.4, top + 50, 1.0, 110, Color(1.0, 0.85, 0.7, 0.35))
			p.rect(x + 2.8, top + 50, 1.6, 110, Color(0, 0, 0, 0.4))


static func _slits(p: Scenery.Pen, GY: float) -> void:
	for x: float in [14.0, 48.0, 78.0]:
		var y := GY - 74.0
		p.rect(x - 2.5, y - 4, 24, 13, INK)
		p.surf(Scenery.STEEL, x - 1.5, y - 3, 22, 11, Color("#565650"), Vector2(x * 3, 0))
		p.rect(x + 1, y, 17, 4.4, _c(6, 5, 5))
		p.rect(x + 1, y + 1, 17, 2.2, Color(1.0, 0.58, 0.22, 0.32))
		p.rect(x + 1, y + 4.4, 17, 0.7, _c(140, 145, 155, 0.6))
		p.vgrad(x + 2, y + 9, 16, 26, Color(0.03, 0.025, 0.02, 0.5), Color(0, 0, 0, 0))


static func _gate(p: Scenery.Pen, gx: float, GY: float) -> void:
	var y := GY - 92.0
	p.rect(gx - 6, y - 7, 50, 99, INK)
	p.surf(Scenery.CONCRETE, gx - 5, y - 6, 48, 97, Color("#5c584f"), Vector2(90, 300))
	p.rect(gx - 1, y - 1, 40, 92, INK)
	p.surf(Scenery.STEEL, gx, y, 38, 90, Color("#4a4c44"), Vector2(500, 120))
	# Two leaves with ribs, straps and a wicket.
	p.rect(gx + 18.4, y, 1.4, 90, INK)
	for side in 2:
		var x := gx + side * 19.4
		p.rect(x + 2, y + 3, 14.6, 84, Color(0, 0, 0, 0.22))
		p.line(x + 3, y + 5, x + 15.5, y + 42, 2.2, _c(58, 60, 54))
		p.line(x + 15.5, y + 48, x + 3, y + 85, 2.2, _c(58, 60, 54))
		for ry: float in [y + 3, y + 43, y + 84]:
			p.rect(x + 1, ry, 16.8, 3.4, _c(70, 72, 64))
			p.rect(x + 1, ry, 16.8, 0.7, _c(170, 176, 180, 0.5))
			for b: float in [3.0, 9.0, 15.0]:
				p.circ(x + b, ry + 1.8, 0.7, _c(22, 22, 22))
	for i in 7:
		p.poly(PackedVector2Array([Vector2(gx + 1 + i * 5.4, y + 80), Vector2(gx + 4 + i * 5.4, y + 80), Vector2(gx + 1.5 + i * 5.4, y + 88), Vector2(gx - 1.5 + i * 5.4, y + 88)]).duplicate(), Color(0.78, 0.60, 0.16, 0.65), false)
	p.rect(gx + 14.5, y + 42, 9, 11, INK)
	p.rect(gx + 15.5, y + 43, 7, 9, _c(196, 158, 58))
	p.ring(gx + 19, y + 43, 3.0, 1.3, _c(180, 180, 176), PI, TAU)
	# The lamp over the gate and what it lights.
	p.rect(gx + 13, y - 15, 12, 3, INK)
	p.poly(PackedVector2Array([Vector2(gx + 12, y - 9), Vector2(gx + 15, y - 13), Vector2(gx + 23, y - 13), Vector2(gx + 26, y - 9)]), _c(40, 42, 40))
	p.rect(gx + 14, y - 9, 10, 1.6, Color(1.0, 0.86, 0.58))
	p.glow(gx + 19, y - 6, 24, 16, Color(1.0, 0.70, 0.34, 0.50))
	p.shade(PackedVector2Array([Vector2(gx + 14, y - 8), Vector2(gx + 24, y - 8), Vector2(gx + 44, y + 74), Vector2(gx - 6, y + 74)]),
		PackedColorArray([Color(0.34, 0.24, 0.11), Color(0.34, 0.24, 0.11), Color(0, 0, 0), Color(0, 0, 0)]), true)


static func _emblem(p: Scenery.Pen, GY: float) -> void:
	# Stencilled in worn white, in a ring.
	var col := Color(0.86, 0.86, 0.80, 0.50)
	p.ring(48, GY - 98, 13, 2.0, col, 0.25, PI - 0.25)
	p.ring(48, GY - 98, 13, 2.0, col, PI + 0.25, TAU - 0.25)
	p.text(48, GY - 92.5, "Ω", 16, col)


static func _name_board(p: Scenery.Pen, GY: float) -> void:
	p.rect(11, GY - 138, 132, 28, INK)
	p.surf(Scenery.STEEL, 12, GY - 137, 130, 26, Color("#26302a"), Vector2(33, 71))
	p.rect(14, GY - 135, 126, 22, Color(0.03, 0.05, 0.035, 0.75))
	for x: float in [15.5, 138.5]:
		for y: float in [GY - 133.5, GY - 114.5]:
			p.circ(x, y, 1.0, _c(130, 134, 130))
	var c := C.acc
	p.glow(77, GY - 124, 74, 20, Color(c.r, c.g, c.b, 0.16))
	p.text(77, GY - 120, "✦ FORT OMEGA ✦", 11, c)
	# Bullet marks through the plate.
	for q: Vector2 in [Vector2(33, GY - 116), Vector2(122, GY - 131), Vector2(128, GY - 119)]:
		p.circ(q.x, q.y, 1.5, _c(130, 130, 124, 0.7))
		p.circ(q.x, q.y, 0.8, INK)


static func _drains(p: Scenery.Pen, top: float, GY: float) -> void:
	p.rect(6, top + 6, 3.4, 148, INK)
	p.rect(6.6, top + 6, 2.2, 148, _c(84, 84, 80))
	p.rect(6.6, top + 6, 0.7, 148, _c(170, 180, 200, 0.4))
	for y: float in [top + 50, top + 104]:
		p.rect(5, y, 5.4, 2.4, _c(48, 48, 46))
	p.cable(-20, top + 54, 150, top + 52, 4, 0.9, INK)
	p.vgrad(100, GY - 60, 5, 60, _c(60, 36, 20, 0.30), _c(60, 36, 20, 0))


static func _damage_1(p: Scenery.Pen, GY: float, WX: float, stage: int) -> void:
	for pts: Array in [
		[WX - 6, GY - 150, WX - 18, GY - 128, WX - 12, GY - 110, WX - 27, GY - 92, WX - 22, GY - 80],
		[60, GY - 26, 72, GY - 46, 66, GY - 58, 76, GY - 66], [WX - 30, GY - 12, WX - 44, GY - 24, WX - 40, GY - 40],
		[24, GY - 152, 30, GY - 140]]:
		var v := StreetArt._pts(pts)
		p.path(v, 1.6, Color(0.02, 0.02, 0.02, 0.9))
		var hi := Transform2D(0.0, Vector2(1.0, 0.7)) * v
		p.path(hi, 0.5, Color(0.8, 0.82, 0.86, 0.28))
		for i in v.size() - 1:
			var m := v[i].lerp(v[i + 1], 0.5)
			p.line(m.x, m.y, m.x + (6 if i % 2 else -6), m.y - 5, 0.8, Color(0.02, 0.02, 0.02, 0.7))
	_hole(p, 24, GY - 34, 13, 3)
	# Boards over a hole.
	for i in 3:
		p.save()
		p.at(70, GY - 48 + i * 7.5, 1, 1, [-0.10, 0.06, -0.03][i])
		p.rect(-20, -3.4, 40, 6.8, INK)
		p.surf(Scenery.PLANKS, -19, -2.6, 38, 5.2, Color("#7a5a38"), Vector2(i * 50, i * 7 + 1))
		p.circ(-16, 0, 0.8, INK)
		p.circ(16, 0, 0.8, INK)
		p.restore()
	if stage == 1:
		_scorch(p, 130, GY - 132, 22)


static func _damage_2(p: Scenery.Pen, GY: float, WX: float, top: float) -> void:
	_scorch(p, 52, top + 22, 34)
	_scorch(p, 138, top + 30, 38)
	_scorch(p, 24, GY - 40, 30)
	# Rebar out of the broken top.
	var r := Skyline.rng(8)
	for x: float in [42.0, 47.0, 53.0, 59.0, 124.0, 130.0, 137.0, 144.0, 150.0]:
		p.path(PackedVector2Array([Vector2(x, top + 12), Vector2(x + StreetArt.rfn(r, 2), top + 2), Vector2(x + StreetArt.rfn(r, 6), top - 6 - r.randf() * 5)]), 0.9, _c(110, 66, 44))
	_hole(p, 62, GY - 142, 16, 7)
	_hole(p, 98, GY - 22, 11, 11)
	StreetArt.rubble(p, WX + 6, GY + 8, 0.72, 77, 60, Color(0.36, 0.35, 0.33))
	StreetArt.rubble(p, 30, GY + 10, 0.55, 78, 50, Color(0.36, 0.35, 0.33))


static func _scorch(p: Scenery.Pen, x: float, y: float, r: float) -> void:
	p.glow(x, y, r * 1.3, r * 1.5, Color(0.015, 0.012, 0.012, 0.95), false)
	p.glow(x, y - r * 0.7, r * 0.9, r * 1.4, Color(0.015, 0.012, 0.012, 0.6), false)


## A shell hole: spalled concrete, dark core, bent bars.
static func _hole(p: Scenery.Pen, x: float, y: float, a: float, seed: int) -> void:
	var r := Skyline.rng(seed)
	p.glow(x, y, a * 1.9, a * 1.8, Color(0.02, 0.018, 0.018, 0.62), false)
	for ring: Array in [[1.0, _c(98, 94, 86)], [0.84, _c(66, 62, 57)], [0.66, _c(32, 29, 27)], [0.5, _c(9, 8, 9)]]:
		var pts := PackedVector2Array()
		for i in 24:
			var t := TAU * i / 24.0
			pts.append(Vector2(x, y + (1.0 - float(ring[0])) * 1.2) + Vector2(cos(t), sin(t) * 0.86) * a * float(ring[0]) * (0.74 + r.randf() * 0.36 + (0.16 if i % 5 == 0 else 0.0)))
		p.poly(pts, ring[1])
	for i in 5:
		var t := r.randf() * TAU
		p.path(PackedVector2Array([Vector2(x + cos(t) * a * 0.9, y + sin(t) * a * 0.8), Vector2(x + cos(t + 0.2) * a * 1.3, y + sin(t + 0.2) * a * 1.15), Vector2(x + cos(t) * a * 1.75, y + sin(t) * a * 1.5)]), 0.8, Color(0.02, 0.02, 0.02, 0.75))
	for i in 3:
		p.path(PackedVector2Array([Vector2(x - a * 0.55, y - a * 0.35 + i * a * 0.34), Vector2(x - a * 0.1, y - a * 0.30 + i * a * 0.34), Vector2(x + a * (0.05 + r.randf() * 0.4), y - a * 0.35 + i * a * 0.36 + StreetArt.rfn(r, 3))]), 0.9, _c(118, 74, 48))


## Coping, sandbags, wire and floodlights along the top.
static func _parapet(p: Scenery.Pen, top: float, WX: float, stage: int) -> void:
	for seg: Array in ([[-20, 38], [65, 119], [157, WX + 16]] if stage >= 2 else [[-20, WX + 16]]):
		var x0 := float(seg[0])
		var w := float(seg[1]) - x0
		p.rect(x0, top - 4, w, 8, INK)
		p.surf(Scenery.CONCRETE, x0, top - 3, w, 6, Color("#7c786e"), Vector2(200, 9))
		p.rect(x0, top - 3, w, 0.9, Color(0.72, 0.80, 1.0, 0.45))
	var r := Skyline.rng(31)
	var x := -14.0
	while x < WX + 10:
		var gone := stage >= 2 and ((x > 34 and x < 66) or (x > 118 and x < 158))
		if not gone:
			bag(p, x, top - 4, 8.6, r.randf())
			if x < 106.0:
				bag(p, x + 7.5, top - 10, 8.4, r.randf())
		x += 15.0
	StreetArt.wire(p, -14, 108 if stage < 2 else 36, top - 20, 4.6)
	StreetArt.wire(p, 60 if stage < 2 else 68, 112, top - 20, 4.6)
	for i in LAMPS.size():
		var lx: float = LAMPS[i]
		p.rect(lx - 1.4, LAMP_Y, 2.8, top - LAMP_Y - 2, INK)
		p.rect(lx - 0.9, LAMP_Y, 0.8, top - LAMP_Y - 2, _c(120, 126, 136))
		p.save()
		p.at(lx, LAMP_Y, 1, 1, BEAM)
		p.poly(PackedVector2Array([Vector2(-8, -3), Vector2(-4, -5.6), Vector2(5, -6.4), Vector2(5, 6.4), Vector2(-4, 5.6), Vector2(-8, 3)]), INK)
		p.poly(PackedVector2Array([Vector2(-7, -2.4), Vector2(-3.6, -4.6), Vector2(3.4, -5.2), Vector2(3.4, 5.2), Vector2(-3.6, 4.6), Vector2(-7, 2.4)]), _c(70, 72, 70))
		p.rect(3.4, -5, 1.8, 10, _c(120, 122, 116))
		p.restore()


## One sandbag lying on `y`, half width `a`.
static func bag(p: Scenery.Pen, x: float, y: float, a: float, v: float) -> void:
	var h := a * 0.74
	var pts := PackedVector2Array([Vector2(x - a, y - h * 0.35), Vector2(x - a * 0.86, y - h * 0.86), Vector2(x - a * 0.3, y - h), Vector2(x + a * 0.4, y - h * 0.97), Vector2(x + a * 0.9, y - h * 0.80), Vector2(x + a, y - h * 0.3), Vector2(x + a * 0.8, y), Vector2(x - a * 0.8, y)])
	var ring := pts.duplicate()
	ring.append(pts[0])
	p.path(ring, 1.6, INK)
	p.poly(pts, Color(_c(122, 104, 72) * (0.72 + v * 0.36), 1.0), false)
	p.path(PackedVector2Array([Vector2(x - a * 0.8, y - h * 0.78), Vector2(x - a * 0.2, y - h * 0.92), Vector2(x + a * 0.7, y - h * 0.80)]), 1.0, _c(206, 190, 150, 0.45))
	p.vgrad(x - a * 0.8, y - h * 0.42, a * 1.6, h * 0.42, Color(0, 0, 0, 0), Color(0, 0, 0, 0.42))
	p.line(x - a * 0.5, y - h * 0.45, x + a * 0.4, y - h * 0.40, 0.5, _c(50, 40, 26, 0.7))
	p.line(x + a * 0.82, y - h * 0.62, x + a * 1.02, y - h * 0.66, 1.4, _c(96, 82, 56))


static func _sandbags(p: Scenery.Pen, GY: float, WX: float) -> void:
	p.vgrad(-20, GY + 2, WX + 118, 18, Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.45))
	var r := Skyline.rng(12)
	for row in 2:
		var x := -16.0 + row * 10
		while x < WX + (98 if row == 1 else 92):
			bag(p, x, GY + 9 + row * 8.5, 11.4, r.randf())
			x += 20.5


## The concrete in front of the wall, with stores lying on it (painted
## with the street: Background).
static func apron(p: Scenery.Pen) -> void:
	var GY := float(World.GY)
	p.surf(Scenery.CONCRETE, -20, GY + 4, 176, World.CH - GY, Color("#45433f"), Vector2(0, 700))
	p.poly(PackedVector2Array([Vector2(156, GY + 4), Vector2(170, GY + 4), Vector2(130, World.CH), Vector2(120, World.CH)]), Color("#343331"), false)
	p.vgrad(-20, GY + 4, 190, 34, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
	p.vgrad(-20, GY + 60, 190, 70, Color(0, 0, 0, 0), Color(0, 0, 0, 0.6))
	StreetArt.litter(p, -10, 140, GY + 26, GY + 96, 26, 3)
	# Tyres, a jerry can, an ammunition box.
	for i in 3:
		p.ell(22, GY + 62 - i * 6.4, 15, 5.6, INK)
		p.ell(22, GY + 60.6 - i * 6.4, 13.4, 4.4, _c(38, 38, 40))
		p.ell(22, GY + 60 - i * 6.4, 6.4, 2.0, _c(10, 10, 11))
	p.rect(50, GY + 44, 14, 19, INK)
	p.surf(Scenery.STEEL, 51, GY + 45, 12, 17, Color("#4c5638"))
	p.line(52, GY + 47, 62, GY + 60, 0.9, _c(30, 36, 22))
	p.line(62, GY + 47, 52, GY + 60, 0.9, _c(30, 36, 22))
	p.rect(74, GY + 50, 28, 14, INK)
	p.surf(Scenery.PLANKS, 75, GY + 51, 26, 12, Color("#5a5434"))
	p.text(88, GY + 60, "7.62", 5.5, _c(190, 180, 130, 0.8))


static func _tower(p: Scenery.Pen, top: float) -> void:
	var x := TOWER_X
	var dark := _c(28, 28, 32)
	for s: float in [-1.0, 1.0]:
		p.line(x + s * 13, top + 2, x + s * 10, top - 52, 3.6, INK)
		p.line(x + s * 13, top + 2, x + s * 10, top - 52, 2.4, _c(74, 70, 64))
	for i in 3:
		var y := top - 2 - i * 17.0
		p.line(x - 12.5, y, x + 11, y - 16, 1.3, _c(60, 56, 52))
		p.line(x + 12.5, y, x - 11, y - 16, 1.3, _c(60, 56, 52))
		p.rect(x - 12, y - 1, 24, 1.6, _c(66, 62, 56))
	var cy := top - 52.0
	p.rect(x - 23, cy - 1, 46, 4.6, INK)
	p.surf(Scenery.PLANKS, x - 22, cy, 44, 3, Color("#6a5236"))
	p.rect(x - 19, cy - 33, 38, 33, INK)
	p.surf(Scenery.SHEET, x - 18, cy - 12, 36, 12, Color("#4e5650"))
	p.rect(x - 18, cy - 32, 36, 20, _c(30, 20, 14))
	p.vgrad(x - 17, cy - 29, 34, 17, Color(1.0, 0.66, 0.30), Color(0.62, 0.32, 0.12))
	p.rect(x - 1, cy - 30, 1.8, 18, dark)
	p.rect(x - 18, cy - 31, 2.4, 20, dark)
	p.rect(x + 15.6, cy - 31, 2.4, 20, dark)
	# A lookout against the light.
	p.circ(x - 9, cy - 19, 3.2, _c(18, 14, 14))
	p.rect(x - 13, cy - 16, 8, 5, _c(18, 14, 14))
	p.poly(PackedVector2Array([Vector2(x - 25, cy - 31), Vector2(x - 2, cy - 43), Vector2(x + 25, cy - 31)]), INK)
	p.surf_poly(Scenery.SHEET, PackedVector2Array([Vector2(x - 23, cy - 32), Vector2(x - 2, cy - 42), Vector2(x + 23, cy - 32)]), Color("#5a5f60"))
	p.line(x - 24, cy - 32, x - 2, cy - 42.4, 0.9, Color(0.72, 0.80, 1.0, 0.55))
	p.glow(x, cy - 20, 40, 26, Color(1.0, 0.60, 0.26, 0.22))
	p.line(x + 8, cy - 36, x + 8, cy - 56, 1.0, dark)
	p.line(x + 5, cy - 50, x + 11, cy - 50, 0.7, dark)
	# Its own searchlight.
	p.rect(x + 18, cy - 14, 8, 2, dark)
	p.poly(PackedVector2Array([Vector2(x + 20, cy - 24), Vector2(x + 28, cy - 25), Vector2(x + 28, cy - 14), Vector2(x + 20, cy - 15)]), _c(52, 54, 54))


# ── Drawing ────────────────────────────────────────────────────────

## dBase: the wall in world space (view = world -> canvas item), on the
## backdrop's item (premultiplied colours). `lamps`: how bright the
## floodlights are.
static func d_base(ci: CanvasItem, view: Transform2D, hp: float, mhp: float, now: float, lamps: float = 1.0, bar: bool = true, fit: int = 0) -> void:
	var pct := clampf(hp / maxf(1.0, mhp), 0.0, 1.0)
	ci.draw_set_transform_matrix(view)
	ci.draw_texture_rect(texture(stage_of(pct), fit), BOX, false)
	if lamps > 0.0:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		for i in LAMPS.size():
			_beam(pts, cols, idx, Vector2(LAMPS[i], LAMP_Y), beam_angle(i, now), 330.0 + i * 30.0, lamps * (0.94 + 0.06 * sin(now / 60.0 + i * 9.0)))
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
		for i in LAMPS.size():
			Scenery.light(ci, Vector2(LAMPS[i], LAMP_Y) + Vector2.from_angle(beam_angle(i, now)) * 5.0, 17, 17, Color(1.0, 0.95, 0.80, 0.95 * lamps))
	var on := 1.0 if fposmod(now, 1600.0) < 800.0 else 0.12
	Scenery.light(ci, Vector2(TOWER_X + 8, World.GY - 268), 9, 9, Color(1.0, 0.16, 0.10, 0.9 * on))
	if pct < 0.25:
		for i in FIRES.size():
			var fp: Vector2 = FIRES[i]
			var fl := 0.78 + 0.22 * sin(now / 70 + i * 2.1) * sin(now / 37 + i)
			Scenery.smoke(ci, fp + Vector2(0, -8), fp + Vector2(10, -150), 24, 84, 40, now, i * 1.3 + 0.2, Color(0.36, 0.18, 0.10, 0.8), Color(0.10, 0.10, 0.13, 0.75))
			Scenery.light(ci, fp, 62, 54, Color(1.0, 0.40, 0.10, 0.5 * fl))
			for j in 3:
				Scenery.flames(ci, fp + Vector2((j - 1) * 11.0, 9), 22, 36 + 9 * (j % 2), now, i * 0.5 + j * 0.37)
	if not bar:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var bw := World.WX + 12.0
	var hp_pct := hp / maxf(1.0, mhp)
	var y := World.GY - 196.0
	ci.draw_rect(Rect2(0, y - 1, bw + 1, 7), Color(0.02, 0.02, 0.03, 0.9))
	ci.draw_rect(Rect2(0, y, bw * maxf(0.0, hp_pct), 5), C.acc if hp_pct > 0.6 else C.wrn if hp_pct > 0.3 else C.dng)
	ci.draw_rect(Rect2(0, y, bw * maxf(0.0, hp_pct), 1.4), Color(0.25, 0.25, 0.25, 0.0))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Adds a floodlight's beam in the smoke to a mesh: bright along its
## axis, nothing at its edges and end.
static func _beam(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, o: Vector2, a: float, reach: float, k: float) -> void:
	var u := Vector2(cos(a), sin(a))
	var n := Vector2(-u.y, u.x)
	var z := Color(0, 0, 0, 0)
	o += u * 5.0
	for layer: Array in ([[0.23, 0.15], [0.10, 0.16]] if Gfx.level == Gfx.HIGH else [[0.18, 0.24]]):
		var spread: float = layer[0]
		var b: float = float(layer[1]) * k
		var c := Color(b, b * 0.93, b * 0.76, 0.0)
		var cm := Color(c.r * 0.45, c.g * 0.45, c.b * 0.45, 0.0)
		var first := pts.size()
		# Three rows of edge, axis, edge: at the lamp, midway, at the end.
		for row: Array in [[0.0, 4.6, c], [0.42, reach * 0.42 * spread, cm], [1.0, reach * spread, z]]:
			var q := o + u * reach * float(row[0])
			pts.append_array([q - n * float(row[1]), q, q + n * float(row[1])])
			cols.append_array([z, row[2], z])
		for r: int in [0, 3]:
			for e: int in [0, 1]:
				var i := first + r + e
				idx.append_array([i, i + 1, i + 4, i, i + 4, i + 3])
