class_name GapArt
## What lines a sortie street between the buildings the party can enter:
## shuttered shops, houses, alleys, lots, sheds, yards, the highway's
## guard rail. In the shade and quieter than the open buildings. Pieces
## come from Places.plan_of: {t, x, w, h, seed}.

const MGY := Depth.MGY
const INK := Color(0.030, 0.030, 0.038)
const SHOPS := ["LAUNDRY", "BAKERY", "HOTEL", "PAWN", "TAILOR", "BOOKS", "LIQUOR", "CAFE", "BARBER", "SHOES", "RADIO", "KEYS"]


static func _c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


static func piece(p: Scenery.Pen, g: Dictionary) -> void:
	var x := float(g["x"])
	var w := float(g["w"])
	if p.out(Rect2(x - 30, 60, w + 60, 420)):
		return
	var r := Skyline.rng(int(g["seed"]))
	match g["t"]:
		"shop":
			_shop(p, x, w, float(g["h"]), r, g.get("names", SHOPS))
		"house":
			_house(p, x, w, float(g["h"]) + 30, r)
		"alley":
			_alley(p, x, w, r)
		"lot":
			_lot(p, x, w, r)
		"wall":
			_wall(p, x, w, r)
		"shed":
			_shed(p, x, w, float(g["h"]), r)
		"yard":
			_yard(p, x, w, r)
		"tanks":
			_tanks(p, x, w, r)
		"rail":
			_rail(p, x, w, r)
		"billboard":
			_rail(p, x, w, r)
			_billboard(p, x + w / 2, r)


static func _front(p: Scenery.Pen, x: float, w: float, h: float, kind: int, col: Color, r: RandomNumberGenerator) -> void:
	var y := MGY - h
	p.surf(kind, x, y, w, h, col, Vector2(r.randi() % 900, r.randi() % 300))
	p.vgrad(x, y, w, h * 0.5, Color(0.45, 0.56, 0.85, 0.12), Color(0.45, 0.56, 0.85, 0))
	p.vgrad(x, MGY - 70, w, 70, Color(0, 0, 0, 0), Color(0, 0, 0, 0.55))
	p.rect(x - 2, y - 5, w + 4, 8, INK)
	p.surf(Scenery.CONCRETE, x - 1, y - 4, w + 2, 6, BuildingArt.dim(col, 1.1))
	p.rect(x - 1, y - 4, w + 2, 0.9, _c(180, 204, 255, 0.45))
	p.rect(x, y, 1.0, h, INK)
	p.rect(x + w - 1, y, 1.0, h, INK)


static func _shop(p: Scenery.Pen, x: float, w: float, h: float, r: RandomNumberGenerator, names: Array) -> void:
	var col: Color = [_c(82, 58, 50), _c(74, 78, 76), _c(86, 74, 56), _c(62, 70, 84)][r.randi() % 4]
	_front(p, x, w, h, [Scenery.BRICK, Scenery.PLASTER, Scenery.PLASTER][r.randi() % 3], col, r)
	_upper_windows(p, x, w, MGY - h, MGY - 92, col, r)
	# The shop front: a sign band, a roller shutter, a door.
	var sx := x + 10
	var sw := w - 44
	var bc := Color.from_hsv(r.randf(), 0.42, 0.34)
	p.rect(sx - 3, MGY - 84, w - 14, 17, INK)
	p.surf(Scenery.STEEL, sx - 2, MGY - 83, w - 16, 15, bc, Vector2(x, 0))
	p.rect(sx - 2, MGY - 83, w - 16, 1.0, Color(1, 1, 1, 0.22))
	p.text(sx + (w - 20) / 2, MGY - 71.5, names[r.randi() % names.size()], 10.5, _c(206, 194, 162, 0.85))
	p.rect(sx - 1, MGY - 64, sw + 2, 64, INK)
	var up := 0.0 if r.randf() < 0.6 else 14 + r.randf() * 20
	p.rect(sx, MGY - 63, sw, 63, _c(11, 11, 15))
	if up > 0:
		for k in 4:
			Furniture.box(p, sx + 6 + k * sw / 4.4, MGY - 9, sw / 6, 9, _c(52, 46, 42), Scenery.PLANKS)
	var yy := MGY - 63.0
	while yy < MGY - 1 - up:
		p.rect(sx, yy, sw, 3.4, _c(86, 88, 90))
		p.rect(sx, yy, sw, 0.8, _c(140, 144, 150, 0.7))
		p.rect(sx, yy + 3.4, sw, 0.9, INK)
		yy += 4.3
	p.vgrad(sx, MGY - 63, sw, 60 - up, Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.12))
	if up == 0.0:
		Furniture.wall_item(p, "graffiti", sx + 6, MGY - 58, Skyline.rng(r.randi()), col)
	var dx := x + w - 28
	p.rect(dx - 1, MGY - 59, 22, 59, INK)
	p.surf(Scenery.PLASTER, dx, MGY - 58, 20, 58, BuildingArt.dim(bc, 1.2), Vector2(x, 30))
	p.rect(dx + 4, MGY - 53, 12, 22, _c(16, 20, 28))
	p.line(dx + 5, MGY - 50, dx + 14, MGY - 34, 0.6, _c(160, 180, 210, 0.5))
	if r.randf() < 0.6:
		_awning(p, sx - 4, MGY - 67, sw + 8, bc, r)


static func _awning(p: Scenery.Pen, x: float, y: float, w: float, col: Color, r: RandomNumberGenerator) -> void:
	var n := maxi(4, int(w / 11.0))
	for i in n:
		if r.randf() < 0.12:
			continue
		var a := x + i * w / n
		var b := a + w / n
		var c := BuildingArt.dim(col, 1.5) if i % 2 == 0 else _c(140, 134, 116)
		p.poly(PackedVector2Array([Vector2(a, y), Vector2(b, y), Vector2(b, y + 11), Vector2((a + b) / 2, y + 14 + r.randf() * 3), Vector2(a, y + 11)]), BuildingArt.dim(c, 0.8))
	p.vgrad(x, y, w, 4, Color(1, 1, 1, 0.16), Color(1, 1, 1, 0))
	p.vgrad(x, y + 12, w, 16, Color(0, 0, 0, 0.5), Color(0, 0, 0, 0))


static func _upper_windows(p: Scenery.Pen, x: float, w: float, top: float, bottom: float, col: Color, r: RandomNumberGenerator) -> void:
	var n := maxi(1, int((w - 16) / 38.0))
	var mx := (w - (n - 1) * 38.0 - 18) / 2
	var y := bottom - 36
	while y > top + 8:
		for i in n:
			var wx := x + mx + i * 38.0
			var v := r.randf()
			p.rect(wx - 2.4, y - 3, 22.8, 32, BuildingArt.dim(col, 0.62))
			p.rect(wx - 0.8, y - 0.8, 19.6, 27.6, INK)
			if v < 0.10:
				p.vgrad(wx, y, 18, 26, _c(224, 160, 90), _c(130, 74, 40))
				p.glow(wx + 9, y + 13, 24, 26, _c(255, 160, 70, 0.22))
			else:
				p.vgrad(wx, y, 18, 26, _c(26, 34, 50), _c(10, 13, 20))
				if v > 0.7:
					p.line(wx + 2, y + 5, wx + 15, y + 20, 3.4, _c(74, 58, 42))
					p.line(wx + 1, y + 19, wx + 17, y + 9, 3.0, _c(66, 52, 38))
			p.rect(wx + 8.4, y, 1.2, 26, BuildingArt.dim(col, 0.8))
			p.rect(wx - 3, y + 28, 24, 2.2, BuildingArt.dim(col, 1.25))
		y -= 48.0


static func _house(p: Scenery.Pen, x: float, w: float, h: float, r: RandomNumberGenerator) -> void:
	var col: Color = [_c(88, 56, 46), _c(76, 64, 54), _c(70, 74, 72), _c(92, 80, 58)][r.randi() % 4]
	_front(p, x, w, h, Scenery.BRICK, col, r)
	_upper_windows(p, x, w, MGY - h, MGY - 66, col, r)
	# Steps and a door, a window beside it.
	var dx := x + 16 + r.randf() * (w - 60)
	p.rect(dx - 4, MGY - 72, 32, 72, INK)
	p.surf(Scenery.CONCRETE, dx - 3, MGY - 71, 30, 71, BuildingArt.dim(col, 1.25))
	p.rect(dx, MGY - 64, 24, 64, INK)
	p.surf(Scenery.PLASTER, dx + 1, MGY - 63, 22, 58, Color.from_hsv(r.randf(), 0.35, 0.30), Vector2(x, 0))
	for k in 2:
		p.rect(dx + 4, MGY - 58 + k * 26, 16, 21, Color(0, 0, 0, 0.28))
	p.circ(dx + 19, MGY - 32, 1.3, _c(170, 150, 100))
	for k in 3:
		p.rect(dx - 5 - k * 3, MGY - 6 + k * 3, 34 + k * 6, 3.4, _c(96 - k * 6, 92 - k * 6, 88 - k * 6))
	for wx: float in [dx - 52, dx + 44]:
		if wx > x + 4 and wx + 34 < x + w - 4:
			p.rect(wx - 2, MGY - 58, 36, 38, INK)
			p.rect(wx, MGY - 56, 32, 34, _c(12, 15, 22))
			for k in 4:
				p.save()
				p.at(wx + 16, MGY - 51 + k * 9, 1, 1, StreetArt.rfn(r, 0.1))
				p.surf(Scenery.PLANKS, -19, -3, 38, 6, _c(98, 76, 52), Vector2(k * 40, 0))
				p.restore()
	if r.randf() < 0.6:
		StreetArt.bags(p, x + w - 22, MGY + 1, 1.0, r.randi() % 99)


static func _alley(p: Scenery.Pen, x: float, w: float, r: RandomNumberGenerator) -> void:
	p.vgrad(x, MGY - 130, w, 130, _c(20, 24, 34, 0), _c(20, 22, 30, 0.82))
	StreetArt.fence(p, x + 2, x + w - 2, MGY - 6, 44, r.randi() % 99)
	# A dumpster and what spilled from it.
	var dx := x + w * 0.5 - 24
	p.glow(dx + 24, MGY, 38, 5, Color(0, 0, 0, 0.7), false)
	p.poly(PackedVector2Array([Vector2(dx - 1, MGY - 31), Vector2(dx + 49, MGY - 31), Vector2(dx + 46, MGY + 1), Vector2(dx + 2, MGY + 1)]), INK)
	p.surf_poly(Scenery.STEEL, PackedVector2Array([Vector2(dx, MGY - 30), Vector2(dx + 48, MGY - 30), Vector2(dx + 45, MGY), Vector2(dx + 3, MGY)]), _c(48, 76, 62), Vector2(x, 0))
	p.poly(PackedVector2Array([Vector2(dx - 2, MGY - 31), Vector2(dx + 4, MGY - 44), Vector2(dx + 30, MGY - 40), Vector2(dx + 26, MGY - 31)]), _c(34, 52, 44))
	for k in 3:
		p.rect(dx + 10 + k * 13, MGY - 27, 2, 25, Color(0, 0, 0, 0.35))
	StreetArt.bags(p, dx + 62, MGY + 1, 0.9, r.randi() % 99, 2)


static func _tree(p: Scenery.Pen, x: float, y: float, h: float, r: RandomNumberGenerator) -> void:
	var c := _c(24, 22, 24)
	p.line(x, y, x + 2, y - h * 0.5, 5.0, c)
	for i in 7:
		var a := -PI / 2 + (i - 3) * 0.34 + StreetArt.rfn(r, 0.12)
		var o := Vector2(x + 2, y - h * (0.36 + r.randf() * 0.18))
		var e := o + Vector2(cos(a), sin(a)) * h * (0.34 + r.randf() * 0.2)
		p.path(PackedVector2Array([o, o.lerp(e, 0.5) + Vector2(StreetArt.rfn(r, 4), 0), e]), 2.0, c)
		for k in 2:
			var m := o.lerp(e, 0.45 + 0.3 * k)
			p.line(m.x, m.y, m.x + StreetArt.rfn(r, 14), m.y - 6 - r.randf() * 11, 0.9, c)


static func _lot(p: Scenery.Pen, x: float, w: float, r: RandomNumberGenerator) -> void:
	p.vgrad(x, MGY - 90, w, 90, _c(20, 24, 34, 0), _c(20, 22, 30, 0.80))
	_tree(p, x + w * 0.24, MGY - 4, 110 + r.randf() * 30, r)
	StreetArt.fence(p, x + 2, x + w - 2, MGY - 8, 40, r.randi() % 99)
	StreetArt.rubble(p, x + w * 0.3, MGY, 1.0, r.randi() % 999, 54)
	StreetArt.wreck(p, x + w * 0.68, MGY + 1, 1.0, r.randi() % 9999, r.randi() % 3, r.randf() < 0.4)


static func _wall(p: Scenery.Pen, x: float, w: float, r: RandomNumberGenerator) -> void:
	var h := 84.0
	p.surf(Scenery.CONCRETE, x, MGY - h, w, h, _c(84, 84, 82), Vector2(r.randi() % 900, 0))
	p.vgrad(x, MGY - 50, w, 50, Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
	var jx := x
	while jx < x + w:
		p.rect(jx, MGY - h, 1.4, h, Color(0, 0, 0, 0.5))
		jx += 46.0
	p.rect(x, MGY - h - 3, w, 5, _c(98, 98, 96))
	p.rect(x, MGY - h - 3, w, 0.9, _c(180, 204, 255, 0.5))
	StreetArt.wire(p, x, x + w, MGY - h - 9, 5)
	Furniture.wall_item(p, "graffiti", x + 14 + r.randf() * 20, MGY - 66, Skyline.rng(r.randi()), _c(90, 90, 90))
	Furniture.wall_item(p, "posters", x + w * 0.62, MGY - 62, Skyline.rng(r.randi()), _c(90, 90, 90))
	StreetArt.barrier(p, x + w * 0.4, MGY + 1, 44, 1.0, r.randi() % 99)


static func _shed(p: Scenery.Pen, x: float, w: float, h: float, r: RandomNumberGenerator) -> void:
	var col: Color = [_c(70, 78, 82), _c(88, 74, 54), _c(66, 76, 62)][r.randi() % 3]
	var y := MGY - h
	var roof := PackedVector2Array([Vector2(x - 4, y + 2), Vector2(x + w * 0.5, y - 26), Vector2(x + w + 4, y + 2)])
	p.poly(PackedVector2Array([Vector2(x - 6, y + 4), Vector2(x + w * 0.5, y - 29), Vector2(x + w + 6, y + 4)]), INK)
	p.surf_poly(Scenery.SHEET, roof, BuildingArt.dim(col, 0.8), Vector2(x, 0))
	p.surf(Scenery.SHEET, x, y, w, h, col, Vector2(r.randi() % 500, 0))
	p.line(x - 4, y + 1, x + w * 0.5, y - 27, 1.2, _c(180, 204, 255, 0.5))
	p.line(x + w * 0.5, y - 27, x + w + 4, y + 1, 1.0, _c(180, 204, 255, 0.35))
	p.vgrad(x, MGY - 70, w, 70, Color(0, 0, 0, 0), Color(0, 0, 0, 0.55))
	var dx := x + w * 0.2
	var dw := w * 0.6
	p.rect(dx - 3, MGY - 82, dw + 6, 82, INK)
	var yy := MGY - 80.0
	while yy < MGY - 2:
		p.rect(dx, yy, dw, 5.4, BuildingArt.dim(col, 1.15))
		p.rect(dx, yy, dw, 0.8, Color(1, 1, 1, 0.22))
		yy += 6.4
	p.text(dx + dw / 2, MGY - 42, "B%d" % (1 + r.randi() % 9), 26, Color(0.85, 0.8, 0.62, 0.30))
	for k in 5:
		p.poly(PackedVector2Array([Vector2(dx + k * dw / 5, MGY - 3), Vector2(dx + (k + 0.5) * dw / 5, MGY - 3), Vector2(dx + (k + 0.8) * dw / 5, MGY - 9), Vector2(dx + (k + 0.3) * dw / 5, MGY - 9)]), _c(190, 150, 40, 0.55), false)
	p.rect(dx + dw / 2 - 12, MGY - 92, 24, 4, INK)


static func _yard(p: Scenery.Pen, x: float, w: float, r: RandomNumberGenerator) -> void:
	p.vgrad(x, MGY - 100, w, 100, _c(24, 26, 26, 0), _c(20, 22, 22, 0.85))
	# Containers, one on another.
	var cols := [_c(94, 54, 42), _c(54, 74, 88), _c(74, 82, 54), _c(108, 86, 44)]
	for i in 3:
		var cw := minf(92.0, w * 0.62)
		var cx := x + w * 0.5 - cw / 2 + float([-w * 0.16, w * 0.18, -w * 0.05][i])
		var cy := MGY - 8 - (44.0 if i == 2 else 0.0)
		p.rect(cx - 1, cy - 44, cw + 2, 44, INK)
		p.surf(Scenery.SHEET, cx, cy - 43, cw, 42, BuildingArt.dim(cols[r.randi() % 4], 0.85), Vector2(cx, i * 90))
		p.rect(cx, cy - 43, cw, 1.4, _c(180, 200, 230, 0.35))
		p.rect(cx, cy - 4, cw, 3, Color(0, 0, 0, 0.45))
	StreetArt.fence(p, x + 2, x + w - 2, MGY - 2, 52, r.randi() % 99)


static func _tanks(p: Scenery.Pen, x: float, w: float, r: RandomNumberGenerator) -> void:
	p.vgrad(x, MGY - 100, w, 100, _c(24, 26, 26, 0), _c(20, 22, 22, 0.85))
	var n := maxi(1, int(w / 86.0))
	for i in n:
		var cx := x + (i + 0.5) * w / n
		var h := 96.0 + r.randf() * 34
		p.rect(cx - 35, MGY - h - 1, 70, h, INK)
		p.surf(Scenery.STEEL, cx - 34, MGY - h, 68, h, _c(104, 104, 96), Vector2(cx, 0))
		p.hgrad(cx - 34, MGY - h, 34, h, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0))
		p.hgrad(cx, MGY - h, 34, h, Color(0, 0, 0, 0), Color(0, 0, 0, 0.62))
		p.ell(cx, MGY - h, 35, 6, INK)
		p.ell(cx, MGY - h, 34, 5, _c(124, 126, 122))
		for k in 3:
			p.rect(cx - 34, MGY - h * (0.25 + 0.25 * k), 68, 1.2, Color(0, 0, 0, 0.4))
		p.rect(cx + 14, MGY - h, 1.4, h, _c(50, 50, 50))
		p.rect(cx + 21, MGY - h, 1.4, h, _c(50, 50, 50))
		for k in int(h / 7):
			p.rect(cx + 14, MGY - h + k * 7, 8, 1, _c(50, 50, 50))
	p.rect(x, MGY - 22, w, 5, INK)
	p.rect(x, MGY - 21, w, 3, _c(120, 84, 40))
	StreetArt.fence(p, x + 2, x + w - 2, MGY - 1, 36, r.randi() % 99)


## Highway shoulder: a dark bank with pines, the rail, the lost convoy.
static func _rail(p: Scenery.Pen, x: float, w: float, r: RandomNumberGenerator) -> void:
	var bank := PackedVector2Array([Vector2(x - 1, MGY), Vector2(x - 1, MGY - 46)])
	var n := int(w / 16)
	for i in n + 1:
		var wx := x + i * w / n
		bank.append(Vector2(wx, MGY - 46 - 7 * sin(wx * 0.021) - 4 * sin(wx * 0.07)))
	bank.append(Vector2(x + w + 1, MGY))
	p.surf_poly(Scenery.EARTH, bank, _c(52, 52, 44), Vector2.ZERO)
	for i in int(w / 26):
		var tx := x + r.randf() * w
		var ty := MGY - 40 - 7 * sin(tx * 0.021)
		var h := 34 + r.randf() * 52
		var tc := _c(17, 24, 26)
		p.rect(tx - 1, ty - 8, 2, 10, tc)
		for k in 4:
			var yy := ty - 6 - k * h * 0.22
			var tw := h * 0.24 * (1.0 - k * 0.2)
			p.poly(PackedVector2Array([Vector2(tx - tw, yy), Vector2(tx, yy - h * 0.34), Vector2(tx + tw, yy)]), tc)
	p.vgrad(x, MGY - 40, w, 40, Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
	if r.randf() < 0.7:
		StreetArt.wreck(p, x + w * (0.3 + r.randf() * 0.4), MGY - 5, 1.02, r.randi() % 9999, r.randi() % 3, r.randf() < 0.45)
	# W-beam rail on posts, bent in places.
	var px := x
	while px < x + w:
		p.rect(px, MGY - 21, 3, 21, INK)
		p.rect(px + 0.5, MGY - 20, 1.8, 20, _c(92, 92, 90))
		px += 32.0
	p.rect(x, MGY - 23, w, 10, INK)
	p.vgrad(x, MGY - 22, w, 4, _c(168, 172, 176), _c(96, 100, 104))
	p.vgrad(x, MGY - 18, w, 4, _c(140, 144, 148), _c(70, 72, 76))
	px = x + 16
	while px < x + w:
		p.rect(px, MGY - 20, 3, 3, _c(230, 130, 40))
		px += 64.0


static func _billboard(p: Scenery.Pen, x: float, r: RandomNumberGenerator) -> void:
	for dx: float in [-44.0, 0.0, 44.0]:
		p.rect(x + dx - 2.6, MGY - 180, 5.2, 176, INK)
		p.rect(x + dx - 1.6, MGY - 180, 3.2, 176, _c(74, 72, 70))
	p.rect(x - 74, MGY - 262, 148, 84, INK)
	p.surf(Scenery.STEEL, x - 72, MGY - 260, 144, 80, _c(30, 74, 58), Vector2(r.randi() % 500, 0))
	p.ring(x - 50, MGY - 236, 11, 2.0, _c(220, 216, 200))
	p.text(x - 50, MGY - 231.5, "17", 12, _c(230, 226, 210))
	p.text(x + 12, MGY - 230, "CITY CENTRE", 12, _c(226, 222, 206))
	p.text(x + 12, MGY - 211, "4 KM", 12, _c(226, 222, 206))
	p.save()
	p.at(x - 60, MGY - 187, 1, 1, -0.05)
	p.text(0, 0, "DO NOT ENTER" if r.randf() < 0.5 else "ROAD CLOSED", 14, _c(196, 44, 34, 0.85), -1)
	p.restore()
	p.rect(x - 74, MGY - 178, 148, 3, _c(60, 60, 60))
