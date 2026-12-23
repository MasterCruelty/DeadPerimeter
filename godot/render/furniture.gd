class_name Furniture
## Furnishings of the sortie interiors, painted into the scenery
## (Scenery.Pen) against a back wall. A person is 64 units tall. Origin:
## the foot of the piece, left edge. `h` is the room's height, so a rack
## fits under a low ceiling. Colours stay below those of the containers
## the player can search.

const INK := Color(0.030, 0.030, 0.038)


static func c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


## A box with an outline, a material, light on top and shade below.
static func box(p: Scenery.Pen, x: float, y: float, w: float, h: float, col: Color, kind: int = Scenery.STEEL) -> void:
	if p.out(Rect2(x - 1, y - 1, w + 2, h + 2)):
		return
	p.rect(x - 0.9, y - 0.9, w + 1.8, h + 1.8, INK)
	p.surf(kind, x, y, w, h, col, Vector2(fmod(x * 3.7, 500.0), 0))
	p.rect(x, y, w, 0.9, Color(1, 1, 1, 0.16))
	p.vgrad(x, y + h * 0.45, w, h * 0.55, Color(0, 0, 0, 0), Color(0, 0, 0, 0.38))


static func shadow(p: Scenery.Pen, x: float, y: float, w: float) -> void:
	p.glow(x + w / 2, y, w * 0.62, 4.5, Color(0, 0, 0, 0.62), false)


## How wide each piece is (what the layout needs to know).
const WIDTH := {
	shelf = 58, meds = 58, rack = 62, freezer = 60, counter = 66, till = 40, booth = 58, stools = 52, table = 50, bed = 74, bunk = 70, sofa = 58,
	tv = 40, kitchen = 72, fridge = 24, desk = 52, desks = 78, lockers = 64, board = 78, cabinet = 36, plant = 20, hospital_bed = 74, curtain = 44,
	sink = 34, bars = 84, map = 54, crates = 56, tools = 66, guns = 64, bench = 56, tyres = 44, vending = 28, lift = 92, radio = 48,
	barrels = 40, boxes = 44, books = 48, chairs = 56, washer = 46, forklift = 66, mannequin = 40, pallet = 58, generator = 50, cooler = 30, xray = 50, pew = 60, clothes = 54,
}


static func piece(p: Scenery.Pen, id: String, x: float, y: float, h: float, r: RandomNumberGenerator) -> void:
	var w := float(WIDTH.get(id, 50))
	if p.out(Rect2(x - 10, y - h, w + 20, h + 6)):
		return
	shadow(p, x, y, w)
	match id:
		"shelf":
			_shelves(p, x, y, w, minf(h * 0.84, 62.0), r, [c(120, 66, 44), c(150, 120, 60), c(64, 88, 104), c(98, 104, 62), c(130, 122, 106)], c(74, 76, 80))
		"meds":
			_shelves(p, x, y, w, minf(h * 0.84, 62.0), r, [c(176, 184, 180), c(110, 150, 146), c(150, 74, 70), c(188, 180, 150), c(96, 122, 150)], c(124, 132, 130))
		"books":
			_shelves(p, x, y, w, minf(h * 0.86, 64.0), r, [c(92, 44, 38), c(48, 66, 84), c(92, 82, 52), c(56, 76, 56), c(80, 58, 82)], c(84, 60, 40), true)
		"rack":
			_shelves(p, x, y, w, minf(h * 0.90, 66.0), r, [c(110, 84, 50), c(96, 74, 46), c(80, 84, 60), c(118, 96, 62)], c(70, 60, 54), false, 3)
		"freezer":
			box(p, x, y - 58, w, 58, c(120, 132, 138))
			p.rect(x + 2, y - 50, w - 4, 44, c(12, 20, 26))
			for i in 3:
				p.rect(x + 3, y - 38 + i * 13, w - 6, 1.2, c(84, 98, 106))
				for k in 7:
					if r.randf() < 0.5:
						p.rect(x + 5 + k * 7.4, y - 45 + i * 13, 5.4, 7, Color([c(110, 60, 50), c(76, 100, 116), c(130, 124, 96)][r.randi() % 3] * 0.8, 1.0))
			p.vgrad(x + 2, y - 50, w - 4, 44, c(130, 200, 230, 0.16), c(130, 200, 230, 0.03), true)
			p.rect(x + w / 2 - 1.2, y - 51, 2.4, 47, c(96, 106, 110))
			p.poly(PackedVector2Array([Vector2(x + 5, y - 48), Vector2(x + 13, y - 48), Vector2(x + 7, y - 20), Vector2(x + 4, y - 20)]), Color(1, 1, 1, 0.09), false)
			p.rect(x + 2, y - 57, w - 4, 5, c(70, 118, 140))
		"counter", "till":
			box(p, x, y - 28, w, 28, c(92, 70, 52), Scenery.PLANKS)
			box(p, x - 2, y - 31, w + 4, 4, c(126, 124, 118))
			if id == "till" or r.randf() < 0.6:
				box(p, x + 6, y - 42, 15, 11, c(60, 62, 66))
				p.rect(x + 8, y - 48, 10, 6, INK)
				p.rect(x + 9, y - 47, 8, 4, c(50, 78, 70))
			if id == "counter":
				for k in 4:
					if r.randf() < 0.7:
						p.rect(x + 28 + k * 9, y - 36, 4, 5, Color([c(160, 150, 130), c(120, 60, 50), c(80, 104, 112)][r.randi() % 3], 1.0))
		"stools":
			for i in 3:
				var sx := x + 9 + i * 17
				p.rect(sx - 1, y - 17, 2, 17, c(140, 144, 150))
				p.ell(sx, y - 1, 5, 1.4, c(110, 114, 120))
				p.rect(sx - 6, y - 21, 12, 4.4, INK)
				p.rect(sx - 5.4, y - 20.4, 10.8, 3.2, c(126, 40, 36))
		"booth":
			for s: Array in [[0.0, 1.0], [w - 13.0, -1.0]]:
				box(p, x + float(s[0]), y - 38, 13, 38, c(112, 38, 36))
				p.rect(x + float(s[0]) + 3, y - 36, 1, 30, Color(0, 0, 0, 0.35))
				p.rect(x + float(s[0]) + 8, y - 36, 1, 30, Color(0, 0, 0, 0.35))
			p.rect(x + w / 2 - 1.5, y - 22, 3, 22, c(110, 112, 116))
			box(p, x + 14, y - 25, w - 28, 3.4, c(150, 146, 136))
			p.rect(x + 24, y - 31, 4, 6, c(150, 40, 34))
			p.rect(x + 30, y - 30, 4, 5, c(196, 160, 70))
		"table":
			for lx: float in [4.0, w - 6.0]:
				p.rect(x + lx, y - 23, 2.4, 23, c(62, 46, 34))
			box(p, x, y - 26, w, 4, c(110, 80, 54), Scenery.PLANKS)
			_chair(p, x - 9, y, 1, c(86, 62, 44))
			if r.randf() < 0.6:
				_chair(p, x + w + 9, y, -1, c(86, 62, 44))
			p.rect(x + w * 0.3, y - 31, 4, 5, c(150, 148, 140))
			p.ell(x + w * 0.6, y - 26.6, 6, 1.4, c(170, 168, 158))
		"bed":
			box(p, x, y - 34, 5, 34, c(78, 54, 38), Scenery.PLANKS)
			box(p, x + w - 4, y - 22, 4, 22, c(78, 54, 38), Scenery.PLANKS)
			box(p, x + 5, y - 13, w - 9, 7, c(64, 46, 34), Scenery.PLANKS)
			var bl: Color = [c(74, 86, 104), c(104, 62, 56), c(88, 92, 66)][r.randi() % 3]
			p.poly(PackedVector2Array([Vector2(x + 5, y - 13), Vector2(x + 5, y - 21), Vector2(x + 30, y - 22), Vector2(x + 50, y - 25), Vector2(x + w - 4, y - 21), Vector2(x + w - 4, y - 13)]), c(150, 144, 130))
			p.poly(PackedVector2Array([Vector2(x + 24, y - 11), Vector2(x + 26, y - 23), Vector2(x + 40, y - 25), Vector2(x + 54, y - 26), Vector2(x + w - 4, y - 22), Vector2(x + w - 6, y - 7), Vector2(x + 40, y - 9)]), bl)
			for i in 3:
				p.line(x + 34 + i * 11, y - 23, x + 30 + i * 13, y - 10, 0.7, Color(0, 0, 0, 0.35))
			p.ell(x + 14, y - 23, 9, 4, c(178, 172, 158), -0.1)
		"bunk":
			for bx: float in [x, x + w - 3]:
				p.rect(bx - 0.6, y - 60, 4.2, 60, INK)
				p.rect(bx, y - 59, 3, 59, c(84, 90, 82))
			for i in 2:
				var by := y - 14 - i * 28
				p.rect(x, by, w, 3.4, c(66, 72, 66))
				p.poly(PackedVector2Array([Vector2(x + 3, by), Vector2(x + 3, by - 6), Vector2(x + w - 3, by - 6.5), Vector2(x + w - 3, by)]), c(94, 100, 74))
				p.ell(x + 11, by - 7, 7, 2.8, c(164, 160, 146))
				p.rect(x + 26, by - 7.4, w - 30, 7.4, c(74, 82, 58))
		"sofa":
			var sc: Color = [c(82, 78, 58), c(70, 80, 92), c(98, 60, 50)][r.randi() % 3]
			p.poly(PackedVector2Array([Vector2(x + 1, y - 6), Vector2(x + 3, y - 32), Vector2(x + w - 3, y - 32), Vector2(x + w - 1, y - 6)]), INK)
			p.surf(Scenery.WALLPAPER, x + 4, y - 31, w - 8, 18, sc, Vector2(x, 0))
			for i in 2:
				p.rect(x + 7 + i * (w / 2 - 7), y - 18, w / 2 - 8, 9, Color(sc * 1.15, 1.0))
				p.rect(x + 7 + i * (w / 2 - 7), y - 18, w / 2 - 8, 1.0, Color(1, 1, 1, 0.14))
			for ax: float in [x, x + w - 9]:
				p.rect(ax - 0.8, y - 24.8, 10.6, 21, INK)
				p.rect(ax, y - 24, 9, 19, Color(sc * 0.9, 1.0))
			p.rect(x + 1, y - 9, w - 2, 5, Color(sc * 0.6, 1.0))
			if r.randf() < 0.6:
				p.ell(x + w * 0.7, y - 15, 4, 2.4, c(150, 140, 110))
		"tv":
			box(p, x, y - 18, w, 18, c(72, 52, 38), Scenery.PLANKS)
			box(p, x + 6, y - 40, 28, 21, c(34, 34, 38))
			p.rect(x + 8, y - 38, 20, 16, c(20, 26, 32))
			p.poly(PackedVector2Array([Vector2(x + 9, y - 37), Vector2(x + 18, y - 37), Vector2(x + 11, y - 27), Vector2(x + 9, y - 27)]), Color(0.6, 0.7, 0.9, 0.14), false)
			for k in 4:
				p.line(x + 21, y - 30, x + 21 + StreetArt.rfn(r, 7), y - 30 + StreetArt.rfn(r, 7), 0.4, Color(0.7, 0.8, 0.9, 0.5))
			p.line(x + 18, y - 40, x + 11, y - 52, 0.7, c(120, 124, 130))
			p.line(x + 20, y - 40, x + 28, y - 51, 0.7, c(120, 124, 130))
		"kitchen":
			box(p, x, y - 27, w, 27, c(108, 106, 92), Scenery.STEEL)
			for i in 4:
				p.rect(x + 1.5 + i * w / 4, y - 24, w / 4 - 3, 21, Color(0, 0, 0, 0.16))
				p.rect(x + w / 4 * (i + 1) - 5, y - 16, 1.4, 5, c(160, 160, 156))
			box(p, x - 1, y - 30, w + 2, 3.4, c(132, 130, 122))
			box(p, x + w - 25, y - 31, 24, 31, c(140, 140, 134))
			p.rect(x + w - 21, y - 20, 16, 12, c(20, 20, 22))
			for k in 3:
				p.circ(x + w - 20 + k * 6, y - 26, 1.0, c(50, 50, 52))
			p.path(PackedVector2Array([Vector2(x + 18, y - 30), Vector2(x + 18, y - 38), Vector2(x + 23, y - 38), Vector2(x + 23, y - 35)]), 1.2, c(160, 166, 172))
			if h > 74.0:
				box(p, x, y - 66, w * 0.6, 20, c(108, 106, 92))
				p.rect(x + w * 0.3, y - 65, 0.9, 18, INK)
		"fridge":
			box(p, x, y - 56, w, 56, c(146, 148, 142))
			p.rect(x, y - 38, w, 1.2, INK)
			p.rect(x + w - 5, y - 52, 1.6, 10, c(90, 92, 92))
			p.rect(x + w - 5, y - 34, 1.6, 14, c(90, 92, 92))
			p.rect(x + 4, y - 50, 6, 5, c(150, 140, 90))
		"desk":
			box(p, x, y - 25, w, 4, c(116, 96, 72), Scenery.PLANKS)
			box(p, x + w - 17, y - 21, 16, 21, c(88, 92, 96))
			p.rect(x + w - 15, y - 14, 12, 0.9, INK)
			p.rect(x + w - 15, y - 7, 12, 0.9, INK)
			p.rect(x + 2, y - 21, 2.4, 21, c(80, 82, 86))
			_monitor(p, x + 15, y - 25, r.randf() < 0.18)
			for k in 3:
				p.rect(x + 30 + k * 2.0, y - 27 - k * 1.3, 9, 1.6, c(166, 162, 148))
		"desks":
			# School desks in a row.
			for i in 3:
				var dx := x + i * 27.0
				p.rect(dx + 2, y - 18, 1.6, 18, c(96, 100, 106))
				p.rect(dx + 16, y - 18, 1.6, 18, c(96, 100, 106))
				box(p, dx, y - 21, 19, 3.4, c(140, 108, 70), Scenery.PLANKS)
				if r.randf() < 0.4:
					p.rect(dx + 5, y - 23, 8, 1.8, c(150, 70, 60))
		"lockers":
			var n := 5
			var lh := minf(58.0, h * 0.86)
			var col: Color = [c(70, 92, 104), c(96, 76, 60), c(76, 88, 74)][r.randi() % 3]
			for i in n:
				var lx := x + i * w / n
				var open := r.randf() < 0.25
				box(p, lx, y - lh, w / n - 0.8, lh, Color(col * (0.88 + r.randf() * 0.2), 1.0))
				if open:
					p.rect(lx + 1, y - lh + 2, w / n - 3, lh - 4, c(12, 13, 15))
					p.poly(PackedVector2Array([Vector2(lx, y - lh), Vector2(lx - 5, y - lh + 3), Vector2(lx - 5, y + 1), Vector2(lx, y)]), Color(col * 0.7, 1.0))
				else:
					for k in 3:
						p.rect(lx + 3, y - lh + 6 + k * 3, w / n - 7, 1.0, Color(0, 0, 0, 0.55))
					p.rect(lx + w / n - 4, y - lh * 0.52, 1.3, 5, c(166, 170, 172))
		"board":
			pass   # a wall item too: see wall_item
		"cabinet":
			box(p, x, y - 46, 17, 46, c(98, 100, 92))
			box(p, x + 18, y - 34, 17, 34, c(88, 92, 86))
			for i in 4:
				p.rect(x, y - 46 + (i + 1) * 11.4, 17, 0.9, INK)
				p.rect(x + 6, y - 41 + i * 11.4, 5, 1.4, c(160, 160, 150))
			for i in 2:
				p.rect(x + 18, y - 34 + (i + 1) * 11.4, 17, 0.9, INK)
				p.rect(x + 24, y - 29 + i * 11.4, 5, 1.4, c(160, 160, 150))
		"plant":
			p.poly(PackedVector2Array([Vector2(x + 3, y - 13), Vector2(x + 17, y - 13), Vector2(x + 15, y), Vector2(x + 5, y)]), c(110, 66, 46))
			for k in 11:
				var a := -PI / 2 + StreetArt.rfn(r, 1.2)
				var l := 12 + r.randf() * 20
				p.path(PackedVector2Array([Vector2(x + 10, y - 13), Vector2(x + 10 + cos(a) * l * 0.6, y - 13 + sin(a) * l * 0.8), Vector2(x + 10 + cos(a) * l * 1.15, y - 13 + sin(a) * l * 0.62)]), 2.0, c(62 + r.randf() * 24, 72, 38))
		"hospital_bed":
			for lx: float in [6.0, w - 10.0]:
				p.rect(x + lx, y - 18, 2, 15, c(150, 158, 160))
				p.circ(x + lx + 1, y - 2.4, 2.4, INK)
			p.rect(x + 2, y - 20, w - 4, 3, c(140, 150, 152))
			p.poly(PackedVector2Array([Vector2(x + 3, y - 20), Vector2(x + 2, y - 36), Vector2(x + 8, y - 36), Vector2(x + 26, y - 27), Vector2(x + w - 4, y - 27), Vector2(x + w - 4, y - 20)]), c(176, 184, 180))
			p.ell(x + 11, y - 34, 7, 3, c(196, 200, 194), 0.45)
			p.poly(PackedVector2Array([Vector2(x + 30, y - 28), Vector2(x + w - 3, y - 28), Vector2(x + w - 6, y - 12), Vector2(x + 40, y - 17)]), c(108, 142, 148))
			p.ell(x + 34, y - 25, 6, 2.2, c(110, 22, 20, 0.7))
			p.rect(x + w + 1, y - 52, 1.6, 52, c(160, 166, 168))
			p.poly(PackedVector2Array([Vector2(x + w - 3, y - 51), Vector2(x + w + 6, y - 51), Vector2(x + w + 5, y - 39), Vector2(x + w - 2, y - 39)]), c(170, 196, 200, 0.75))
			p.cable(x + w + 1, y - 39, x + 30, y - 27, 7, 0.5, c(190, 210, 214, 0.7))
		"curtain":
			p.rect(x - 2, y - h + 7, w + 4, 1.6, c(150, 156, 158))
			for i in 9:
				var t := 0.82 + 0.22 * sin(i * 2.1)
				p.vgrad(x + i * w / 9.0, y - h + 8, w / 9.0 + 0.4, h - 16 + (i % 3) * 2, Color(c(120, 158, 156) * t, 1.0), Color(c(82, 112, 112) * t, 1.0))
			if r.randf() < 0.5:
				p.ell(x + w * 0.5, y - h * 0.4, 5, 9, c(96, 18, 16, 0.6))
		"sink":
			box(p, x, y - 27, w, 8, c(176, 180, 176), Scenery.TILES)
			p.rect(x + w / 2 - 3, y - 19, 6, 19, c(150, 156, 154))
			p.path(PackedVector2Array([Vector2(x + 14, y - 27), Vector2(x + 14, y - 34), Vector2(x + 19, y - 34)]), 1.4, c(170, 176, 182))
			box(p, x + 5, y - 62, w - 10, 22, c(70, 88, 98))
			p.line(x + 9, y - 60, x + 20, y - 42, 0.6, Color(1, 1, 1, 0.5))
			p.line(x + 14, y - 51, x + 25, y - 58, 0.6, Color(1, 1, 1, 0.4))
		"bars":
			p.rect(x, y - h + 6, w, h - 6, c(14, 14, 18))
			box(p, x + 8, y - 16, 34, 5, c(80, 80, 80))
			p.vgrad(x, y - h + 6, w, h * 0.5, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0))
			for i in 13:
				var bx := x + 2 + i * (w - 4) / 12.0
				p.rect(bx - 0.4, y - h + 6, 2.8, h - 6, INK)
				p.rect(bx, y - h + 6, 1.8, h - 6, c(120, 124, 130))
				p.rect(bx, y - h + 6, 0.6, h - 6, c(200, 206, 214, 0.6))
			for by: float in [y - h + 6, y - h * 0.5, y - 5]:
				p.rect(x, by, w, 3.4, c(92, 96, 102))
			box(p, x + w * 0.54, y - h * 0.5 - 3, 9, 9, c(130, 126, 110))
		"crates":
			_crate(p, x, y, 26, 22, c(110, 84, 52))
			_crate(p, x + 28, y, 24, 18, c(98, 76, 48))
			if h > 60:
				_crate(p, x + 9, y - 23, 25, 19, c(104, 80, 50))
		"boxes":
			for i in 4:
				var bx := x + (i % 2) * 22 + StreetArt.rfn(r, 2)
				var by := y - (i / 2) * 15
				box(p, bx, by - 15, 20, 14, c(122, 96, 64), Scenery.PLASTER)
				p.rect(bx + 8, by - 15, 3, 14, c(160, 140, 96, 0.6))
		"pallet":
			for i in 3:
				p.rect(x, y - 3 - i * 4.0, w, 2.6, c(110, 86, 56))
			for i in 3:
				for k in 2:
					box(p, x + 3 + i * 18, y - 27 - k * 14, 17, 13, c(116, 110, 96), Scenery.PLASTER)
			p.quad(x + 2, y - 42, w - 4, 30, Color(0.8, 0.9, 1, 0.10), Color(0.8, 0.9, 1, 0.03), Color(0.8, 0.9, 1, 0.08), Color(0.8, 0.9, 1, 0.02))
		"tools", "guns":
			box(p, x, y - 62, w, 34, c(104, 84, 58), Scenery.PLANKS)
			for i in 14:
				for k in 4:
					p.rect(x + 4 + i * 4.4, y - 58 + k * 7.4, 0.8, 0.8, Color(0, 0, 0, 0.5))
			if id == "guns":
				for k in 3:
					if r.randf() < 0.3:
						continue
					var gy := y - 56 + k * 10.0
					p.rect(x + 8, gy, 30, 2.6, c(30, 30, 32))
					p.rect(x + 34, gy + 0.6, 16, 1.2, c(56, 58, 62))
					p.poly(PackedVector2Array([Vector2(x + 6, gy), Vector2(x + 16, gy), Vector2(x + 13, gy + 5), Vector2(x + 5, gy + 6)]), c(76, 50, 32))
					p.rect(x + 24, gy + 2, 3, 5, c(30, 30, 32))
			else:
				for k in 6:
					var tx := x + 7 + k * 9.6
					if r.randf() < 0.2:
						continue
					match k % 3:
						0:
							p.rect(tx, y - 56, 1.8, 18, c(120, 84, 50))
							p.rect(tx - 3, y - 58, 8, 4, c(130, 134, 140))
						1:
							p.line(tx, y - 56, tx + 3, y - 38, 2.0, c(140, 144, 150))
							p.ring(tx, y - 56, 2.2, 1.4, c(140, 144, 150))
						2:
							p.poly(PackedVector2Array([Vector2(tx - 3, y - 56), Vector2(tx + 5, y - 56), Vector2(tx + 3, y - 38), Vector2(tx, y - 38)]), c(126, 130, 136))
			box(p, x, y - 25, w, 4, c(110, 82, 56), Scenery.PLANKS)
			for lx: float in [2.0, w - 5.0]:
				p.rect(x + lx, y - 21, 3, 21, c(72, 56, 40))
			box(p, x + w - 22, y - 32, 13, 7, c(90, 40, 32))
			p.rect(x + 7, y - 28, 9, 3, c(110, 114, 118))
		"bench":
			box(p, x, y - 16, w, 3.4, c(116, 88, 58), Scenery.PLANKS)
			for lx: float in [5.0, w - 8.0]:
				p.rect(x + lx, y - 13, 3, 13, c(70, 74, 78))
			p.poly(PackedVector2Array([Vector2(x + 12, y - 16), Vector2(x + 14, y - 22), Vector2(x + 24, y - 23), Vector2(x + 28, y - 16)]), c(74, 80, 60))
		"tyres":
			for i in 2:
				for k in (4 if i == 0 else 2):
					p.rect(x + i * 22 - 0.8, y - 7 - k * 6.4, 21.6, 6.2, INK)
					p.rect(x + i * 22, y - 6.6 - k * 6.4, 20, 4.6, c(40, 40, 43))
					p.rect(x + i * 22 + 2, y - 6 - k * 6.4, 16, 0.8, c(100, 104, 112, 0.5))
		"vending":
			var vc: Color = [c(122, 42, 38), c(44, 76, 110)][r.randi() % 2]
			box(p, x, y - 60, w, 60, vc)
			p.rect(x + 3, y - 55, w - 11, 38, c(16, 20, 24))
			for i in 4:
				for k in 3:
					if r.randf() < 0.45:
						p.rect(x + 5 + k * 5, y - 52 + i * 9, 3, 6, Color([c(150, 120, 60), c(110, 130, 130), c(140, 70, 50)][r.randi() % 3] * 0.8, 1.0))
			p.rect(x + w - 6, y - 48, 4, 10, c(30, 30, 32))
			p.rect(x + 4, y - 13, w - 12, 7, c(14, 14, 16))
			p.line(x + 6, y - 50, x + 18, y - 28, 0.6, Color(1, 1, 1, 0.3))
		"lift":
			for lx: float in [2.0, w - 8.0]:
				box(p, x + lx, y - h + 8, 6, h - 8, c(150, 112, 40))
			p.rect(x + 6, y - 31, w - 12, 4, c(94, 96, 100))
			StreetArt.wreck(p, x + w / 2, y - 31, 0.95, int(x), 0, false, c(66, 78, 88))
			p.ell(x + w / 2, y - 1, 24, 2.6, c(8, 8, 9, 0.8))
		"radio":
			box(p, x, y - 24, w, 4, c(92, 76, 54), Scenery.PLANKS)
			p.rect(x + 3, y - 20, 2.4, 20, c(70, 60, 48))
			p.rect(x + w - 6, y - 20, 2.4, 20, c(70, 60, 48))
			box(p, x + 5, y - 44, 24, 20, c(74, 82, 62))
			p.circ(x + 12, y - 37, 4, c(20, 22, 20))
			for k in 3:
				p.circ(x + 20 + (k % 2) * 5, y - 40 + k * 5, 1.2, c(170, 150, 90))
			p.rect(x + 8, y - 28, 6, 1.6, c(230, 80, 40))
			p.line(x + 26, y - 44, x + 33, y - 66, 0.8, c(140, 144, 150))
			p.rect(x + 34, y - 28, 9, 4, c(40, 42, 40))
		"barrels":
			StreetArt.barrel(p, x + 9, y, 1.15, c(66, 86, 96))
			StreetArt.barrel(p, x + 27, y, 1.15, c(110, 64, 40))
		"chairs":
			for i in 4:
				_chair(p, x + 6 + i * 14, y, 1, c(64, 84, 100))
		"washer":
			for i in 2:
				box(p, x + i * 23, y - 28, 22, 28, c(150, 152, 150))
				p.circ(x + i * 23 + 11, y - 13, 7.4, c(70, 74, 78))
				p.circ(x + i * 23 + 11, y - 13, 5.6, c(18, 24, 30))
		"forklift":
			p.rect(x + 50, y - 58, 3, 56, c(60, 62, 66))
			p.rect(x + 53, y - 6, 16, 2.6, c(96, 100, 104))
			p.poly(PackedVector2Array([Vector2(x, y - 8), Vector2(x, y - 26), Vector2(x + 16, y - 29), Vector2(x + 20, y - 20), Vector2(x + 48, y - 20), Vector2(x + 50, y - 7)]), c(156, 112, 36))
			p.line(x + 6, y - 27, x + 12, y - 54, 2.2, c(44, 44, 48))
			p.line(x + 12, y - 54, x + 40, y - 54, 2.2, c(44, 44, 48))
			p.line(x + 40, y - 54, x + 44, y - 20, 2.2, c(44, 44, 48))
			for wx: float in [11.0, 41.0]:
				p.circ(x + wx, y - 6.5, 6.8, INK)
				p.circ(x + wx, y - 6.5, 2.6, c(110, 110, 108))
		"mannequin", "clothes":
			p.rect(x, y - 44, w, 1.8, c(150, 154, 160))
			for lx: float in [1.0, w - 3.0]:
				p.rect(x + lx, y - 44, 1.8, 44, c(130, 134, 140))
			for i in 8:
				if r.randf() < 0.75:
					var gc: Color = [c(92, 58, 52), c(58, 72, 92), c(96, 92, 72), c(56, 62, 56)][r.randi() % 4]
					var gx := x + 4 + i * (w - 12) / 8.0
					p.poly(PackedVector2Array([Vector2(gx, y - 42), Vector2(gx + 7, y - 41), Vector2(gx + 8, y - 16 - r.randf() * 7), Vector2(gx - 1, y - 17)]), gc)
					p.line(gx + 3, y - 40, gx + 2.6, y - 19, 0.6, Color(0, 0, 0, 0.35))
		"generator":
			box(p, x, y - 26, w, 24, c(126, 96, 40))
			for k in 6:
				p.rect(x + 5 + k * 3.6, y - 21, 1.8, 13, INK)
			p.circ(x + 38, y - 15, 6, c(48, 48, 50))
			p.rect(x + 42, y - 36, 3, 10, c(80, 70, 62))
			p.cable(x + 4, y - 4, x - 24, y, 3, 1.2, INK)
		"cooler":
			box(p, x, y - 40, w, 40, c(150, 156, 156))
			p.rect(x + 4, y - 35, w - 8, 14, c(24, 34, 40))
			p.rect(x + 7, y - 17, w - 14, 2, c(120, 60, 50))
		"xray":
			box(p, x, y - 60, w, 30, c(180, 196, 196))
			for i in 2:
				p.rect(x + 3 + i * 23, y - 57, 21, 24, c(18, 28, 34))
				for k in 4:
					p.ring(x + 13.5 + i * 23, y - 50 + k * 4.4, 7 - k, 0.9, c(190, 214, 220, 0.75), PI, TAU)
				p.rect(x + 13 + i * 23, y - 55, 1.2, 20, c(190, 214, 220, 0.7))
			p.glow(x + w / 2, y - 45, 38, 26, c(150, 210, 220, 0.22))
			box(p, x + 4, y - 20, w - 8, 20, c(130, 138, 138))
		"pew":
			box(p, x, y - 18, w, 4, c(100, 72, 46), Scenery.PLANKS)
			box(p, x, y - 36, w, 9, c(100, 72, 46), Scenery.PLANKS)
			for lx: float in [2.0, w - 6.0]:
				p.rect(x + lx, y - 36, 4, 36, c(78, 56, 38))


static func _crate(p: Scenery.Pen, x: float, y: float, w: float, h: float, col: Color) -> void:
	box(p, x, y - h, w, h, col, Scenery.PLANKS)
	p.rect(x, y - h, 2.6, h, Color(col * 0.72, 1.0))
	p.rect(x + w - 2.6, y - h, 2.6, h, Color(col * 0.72, 1.0))
	p.line(x + 3, y - 2, x + w - 3, y - h + 2, 2.2, Color(col * 0.78, 1.0))


static func _chair(p: Scenery.Pen, x: float, y: float, d: float, col: Color) -> void:
	p.line(x - 5 * d, y, x - 5 * d, y - 34, 1.8, col)
	p.line(x + 5 * d, y, x + 5 * d, y - 16, 1.8, Color(col * 0.8, 1.0))
	p.rect(x - 6, y - 18, 12, 2.6, col)
	p.rect(x - 5 * d - 1.6, y - 34, 3.2, 10, col)


static func _monitor(p: Scenery.Pen, x: float, y: float, on: bool) -> void:
	p.rect(x - 1, y - 4, 4, 4, INK)
	box(p, x - 8, y - 17, 18, 13, c(48, 50, 54))
	p.rect(x - 6.4, y - 15.6, 14.8, 10, c(70, 150, 140) if on else c(18, 24, 28))
	if on:
		p.glow(x + 1, y - 10, 20, 16, c(80, 200, 180, 0.3))
	else:
		p.line(x - 4, y - 14, x + 4, y - 7, 0.4, Color(0.8, 0.9, 1, 0.35))


static func _shelves(p: Scenery.Pen, x: float, y: float, w: float, h: float, r: RandomNumberGenerator, cols: Array, frame: Color, tall: bool = false, rows: int = 4) -> void:
	p.rect(x - 1, y - h - 1, w + 2, h + 1, INK)
	p.rect(x, y - h, w, h, Color(frame * 0.34, 1.0))
	var step := h / rows
	for i in rows:
		var by := y - h + step * (i + 1) - 2.0
		var bx := x + 3
		var empty := r.randf() < 0.22
		while bx < x + w - 7:
			var bw := (1.8 + r.randf() * 2.2) if tall else (4.0 + r.randf() * 6.0)
			var bh := (step - 4.0) * (0.45 + r.randf() * 0.5)
			var col: Color = cols[r.randi() % cols.size()]
			if r.randf() < (0.75 if empty else 0.2):
				bx += bw + 2
				continue
			bw = minf(bw, x + w - 4 - bx)
			p.rect(bx, by - bh, bw, bh, Color(col * (0.62 + r.randf() * 0.34), 1.0))
			p.rect(bx, by - bh, bw, 0.7, Color(1, 1, 1, 0.16))
			if not tall and bw > 6 and r.randf() < 0.5:
				p.rect(bx + 1, by - bh * 0.6, bw - 2, bh * 0.25, Color(0.85, 0.82, 0.74, 0.4))
			bx += bw + (0.3 if tall else 0.8)
		p.rect(x, by, w, 2.2, frame)
		p.rect(x, by, w, 0.7, Color(1, 1, 1, 0.20))
		p.vgrad(x + 1, by + 2.2, w - 2, 5, Color(0, 0, 0, 0.5), Color(0, 0, 0, 0))
	for sx: float in [x, x + w - 2.4]:
		p.rect(sx, y - h, 2.4, h, frame)
	if r.randf() < 0.4:
		for k in 5:
			p.rect(x + r.randf() * w, y - 2 + r.randf() * 3, 4, 2.4, Color(cols[r.randi() % cols.size()] * 0.7, 1.0))


# ── On the wall ────────────────────────────────────────────────────

const WALL_WIDTH := {window = 54, boarded = 50, poster = 20, posters = 48, clock = 16, board = 78, menu = 60, notice = 46, map = 54, picture = 30, vent = 34, pipes = 60, flag = 34, sign_x = 30,
	kids = 52, blackboard = 80, cabinet_w = 34, neon = 56, mirror = 30, shelf_w = 48, wanted = 50, exit = 26, graffiti = 70, cross = 26, chart = 30, duct = 80, panel = 28, hole = 40}


## A thing hung on the wall, `y` = its top.
static func wall_item(p: Scenery.Pen, id: String, x: float, y: float, r: RandomNumberGenerator, tint: Color) -> void:
	var w := float(WALL_WIDTH.get(id, 30))
	if p.out(Rect2(x - 20, y - 10, w + 40, 90)):
		return
	match id:
		"window":
			night_window(p, x, y, w, 44, r, r.randf() < 0.4)
		"boarded":
			p.rect(x - 3, y - 3, w + 6, 46, Color(tint * 0.5, 1.0))
			p.rect(x, y, w, 40, c(10, 13, 20))
			for i in 4:
				p.save()
				p.at(x + w / 2, y + 6 + i * 10, 1, 1, StreetArt.rfn(r, 0.13))
				box(p, -w / 2 - 5, -3.6, w + 10, 7.4, c(112, 84, 54), Scenery.PLANKS)
				p.circ(-w / 2, 0, 0.8, INK)
				p.circ(w / 2, 0, 0.8, INK)
				p.restore()
		"poster", "posters", "wanted":
			for i in (1 if id == "poster" else 3):
				var px := x + i * 16.0
				var py := y + 6 + StreetArt.rfn(r, 3)
				var pc: Color = [c(150, 142, 120), c(126, 134, 130), c(146, 110, 76), c(108, 120, 134)][r.randi() % 4]
				p.save()
				p.at(px, py, 1, 1, StreetArt.rfn(r, 0.06))
				p.rect(0.8, 1, 13.5, 19, Color(0, 0, 0, 0.4))
				p.rect(0, 0, 13.5, 19, pc)
				if id == "wanted":
					p.text(6.8, 4.8, "WANTED", 3.6, c(50, 34, 26))
					p.circ(6.8, 9.6, 2.6, c(60, 46, 38))
					p.rect(3.4, 12, 6.8, 3.4, c(60, 46, 38))
				else:
					p.rect(1.6, 1.8, 10.3, 7.4, Color([c(120, 50, 40), c(54, 80, 100), c(80, 92, 56)][r.randi() % 3], 0.85))
					for k in 3:
						p.rect(1.6, 11 + k * 2.4, 10.3 - k * 2, 0.9, Color(0, 0, 0, 0.45))
				p.poly(PackedVector2Array([Vector2(13.5, 14), Vector2(13.5, 19), Vector2(9, 19)]), Color(pc * 0.66, 1.0), false)
				p.restore()
		"clock":
			p.circ(x + 8, y + 9, 8.2, INK)
			p.circ(x + 8, y + 9, 7, c(176, 172, 158))
			p.line(x + 8, y + 9, x + 8, y + 4, 0.9, INK)
			p.line(x + 8, y + 9, x + 11.6, y + 11, 0.9, INK)
		"board", "blackboard":
			box(p, x, y, w, 36, c(96, 70, 46), Scenery.PLANKS)
			p.rect(x + 2.4, y + 2.4, w - 4.8, 31, c(30, 52, 44))
			p.glow(x + w * 0.4, y + 18, 30, 12, Color(0.8, 0.9, 0.85, 0.07))
			var chalk := c(200, 206, 196, 0.62)
			p.text(x + 7, y + 13, "STAY INSIDE" if r.randf() < 0.5 else "EVAC 06:00", 7, chalk, -1, false)
			p.line(x + 7, y + 16, x + 48, y + 16.6, 0.7, chalk)
			for k in 3:
				p.line(x + 8, y + 21 + k * 4, x + 26 + r.randf() * 34, y + 21 + k * 4, 0.7, Color(chalk, 0.4))
			p.rect(x + 2, y + 36, w - 4, 2.4, c(82, 58, 38))
		"menu":
			box(p, x, y, w, 26, c(40, 36, 34))
			p.rect(x + 2, y + 2, w - 4, 6, c(130, 44, 34))
			p.text(x + w / 2, y + 7, "MENU", 5.4, c(220, 206, 170))
			for k in 4:
				p.rect(x + 5, y + 11 + k * 3.4, 20 + r.randf() * 10, 1.2, c(196, 186, 156, 0.6))
				p.rect(x + w - 13, y + 11 + k * 3.4, 7, 1.2, c(210, 170, 80, 0.7))
		"notice":
			box(p, x, y, w, 30, c(120, 92, 60), Scenery.PLASTER)
			for k in 7:
				var nx := x + 3 + r.randf() * (w - 14)
				var ny := y + 3 + r.randf() * 15
				p.rect(nx, ny, 8, 9, Color([c(180, 176, 160), c(176, 164, 110), c(150, 170, 176)][r.randi() % 3] * 0.9, 1.0))
				p.circ(nx + 4, ny + 1, 0.8, c(150, 40, 34))
		"map":
			box(p, x, y, w, 36, c(140, 132, 106), Scenery.PLASTER)
			for k in 6:
				p.path(PackedVector2Array([Vector2(x + r.randf() * w, y + 2), Vector2(x + r.randf() * w, y + 18), Vector2(x + r.randf() * w, y + 34)]), 0.8, c(80, 84, 78, 0.7))
			p.ring(x + w * 0.62, y + 16, 7, 1.2, c(160, 36, 30, 0.9))
			p.line(x + 9, y + 28, x + w * 0.55, y + 19, 1.0, c(160, 36, 30, 0.8))
		"picture":
			box(p, x, y + 4, w, 22, c(84, 60, 40), Scenery.PLANKS)
			p.vgrad(x + 2.4, y + 6.4, w - 4.8, 17, Color.from_hsv(r.randf(), 0.25, 0.42), Color.from_hsv(r.randf(), 0.3, 0.2))
			p.poly(PackedVector2Array([Vector2(x + 2.4, y + 23.4), Vector2(x + 11, y + 13), Vector2(x + 17, y + 19), Vector2(x + 22, y + 15), Vector2(x + w - 2.4, y + 23.4)]), Color(0, 0, 0, 0.35), false)
		"vent":
			box(p, x, y, w, 15, c(120, 122, 118))
			for k in 5:
				p.rect(x + 3, y + 2.6 + k * 2.4, w - 6, 1.2, INK)
		"pipes":
			for k in 2:
				p.rect(x + k * 9, y - 12, 5, 96, INK)
				p.rect(x + 0.8 + k * 9, y - 12, 3.4, 96, c(104, 92, 78) if k == 0 else c(92, 102, 104))
				p.rect(x + 1.2 + k * 9, y - 12, 0.9, 96, Color(1, 1, 1, 0.22))
				p.rect(x - 0.8 + k * 9, y + 14 + k * 20, 6.6, 3, c(70, 66, 60))
			p.ring(x + 2.5, y + 30, 4.4, 1.4, c(150, 50, 36))
		"duct":
			box(p, x, y - 4, w, 13, c(118, 122, 126))
			for k in 5:
				p.rect(x + k * w / 5.0, y - 4, 1.0, 13, INK)
			p.rect(x + 12, y - 12, 1, 8, INK)
			p.rect(x + w - 14, y - 12, 1, 8, INK)
		"flag":
			p.rect(x - 2, y, w + 4, 2, c(90, 70, 46))
			p.poly(PackedVector2Array([Vector2(x, y + 2), Vector2(x + w, y + 2), Vector2(x + w, y + 34), Vector2(x + w * 0.76, y + 30), Vector2(x + w * 0.5, y + 37), Vector2(x + w * 0.3, y + 31), Vector2(x, y + 35)]), tint)
			for k in 3:
				p.vgrad(x + 4 + k * 10, y + 2, 4, 28, Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.05))
			p.text(x + w / 2, y + 23, "★", 15, c(206, 168, 72))
		"kids":
			for k in 5:
				var kx := x + k * 10.0
				var ky := y + 4 + r.randf() * 12
				p.rect(kx, ky, 9, 11, c(190, 188, 176))
				p.circ(kx + 4.5, ky + 4, 2, Color.from_hsv(r.randf(), 0.6, 0.6))
				p.line(kx + 1.4, ky + 9, kx + 7.6, ky + 8.6, 0.8, Color.from_hsv(r.randf(), 0.6, 0.5))
		"cabinet_w":
			box(p, x, y, w, 24, c(170, 176, 172))
			p.rect(x + w / 2, y, 0.9, 24, INK)
			p.rect(x + w / 2 + 6, y + 6, 4, 12, c(160, 34, 30))
			p.rect(x + w / 2 + 2, y + 10, 12, 4, c(160, 34, 30))
		"cross":
			box(p, x, y, w, w, c(180, 186, 182))
			p.rect(x + w / 2 - 3, y + 4, 6, w - 8, c(168, 36, 32))
			p.rect(x + 4, y + w / 2 - 3, w - 8, 6, c(168, 36, 32))
		"mirror":
			box(p, x, y, w, 30, c(84, 102, 112))
			p.poly(PackedVector2Array([Vector2(x + 4, y + 2), Vector2(x + 13, y + 2), Vector2(x + 6, y + 27), Vector2(x + 2, y + 27)]), Color(1, 1, 1, 0.10), false)
		"shelf_w":
			p.rect(x, y + 22, w, 2.6, c(96, 70, 46))
			p.rect(x, y + 24.6, w, 3, Color(0, 0, 0, 0.3))
			var bx := x + 2
			while bx < x + w - 6:
				var bw := 3 + r.randf() * 5
				if r.randf() < 0.7:
					var bh := 7 + r.randf() * 10
					p.rect(bx, y + 22 - bh, bw, bh, Color([c(120, 70, 50), c(70, 90, 104), c(130, 120, 90), c(80, 96, 64)][r.randi() % 4] * 0.85, 1.0))
				bx += bw + 1
		"chart":
			box(p, x, y, w, 32, c(168, 170, 160), Scenery.PLASTER)
			p.path(PackedVector2Array([Vector2(x + 4, y + 26), Vector2(x + 10, y + 20), Vector2(x + 16, y + 22), Vector2(x + 25, y + 7)]), 1.0, c(150, 40, 34))
			p.line(x + 4, y + 4, x + 4, y + 28, 0.7, INK)
			p.line(x + 4, y + 28, x + 26, y + 28, 0.7, INK)
		"panel":
			box(p, x, y, w, 34, c(110, 114, 108))
			for k in 6:
				p.rect(x + 5 + (k % 2) * 10, y + 6 + (k / 2) * 8, 6, 4, c(40, 42, 42))
			p.circ(x + w - 5, y + 5, 1.2, c(220, 70, 40))
		"graffiti":
			var gc := Color.from_hsv(r.randf(), 0.65, 0.62, 0.55)
			var words := ["NO WAY OUT", "THEY LIED", "RUN", "ALONE", "DAY 9", "GOD IS LATE", "STILL HERE"]
			p.save()
			p.at(x, y + 22, 1, 1, StreetArt.rfn(r, 0.08))
			p.text(0, 0, words[r.randi() % words.size()], 11, gc, -1)
			p.restore()
			for k in 3:
				p.vgrad(x + 6 + r.randf() * 44, y + 22, 1.0, 8 + r.randf() * 10, gc, Color(gc, 0))
		"hole":
			# Plaster gone down to the brick.
			var pts := PackedVector2Array()
			for i in 11:
				var t := TAU * i / 11.0
				pts.append(Vector2(x + w / 2 + cos(t) * w * 0.5 * (0.7 + r.randf() * 0.4), y + 20 + sin(t) * 17 * (0.7 + r.randf() * 0.4)))
			p.surf_poly(Scenery.BRICK, pts, c(110, 64, 50))
			var ring := pts.duplicate()
			ring.append(pts[0])
			p.path(ring, 1.4, Color(0, 0, 0, 0.45))
		"exit":
			p.rect(x, y, w, 10, INK)
			p.rect(x + 1, y + 1, w - 2, 8, c(20, 96, 52))
			p.text(x + w / 2, y + 8, "EXIT", 6.4, c(210, 255, 220))
			p.glow(x + w / 2, y + 5, 28, 16, c(60, 220, 120, 0.22))


## A window onto the night: moonlit sky, roofs, a fire far off.
static func night_window(p: Scenery.Pen, x: float, y: float, w: float, h: float, r: RandomNumberGenerator, curtains: bool) -> void:
	p.rect(x - 3.4, y - 3.4, w + 6.8, h + 6.8, INK)
	p.rect(x - 2.4, y - 2.4, w + 4.8, h + 4.8, c(92, 84, 74))
	p.vgrad(x, y, w, h, c(24, 40, 70), c(74, 62, 72))
	p.glow(x + w * 0.7, y + h, w * 0.5, h * 0.6, c(255, 110, 40, 0.30))
	var bx := x
	while bx < x + w:
		var bw := minf(5 + r.randf() * 8, x + w - bx)
		var bh := h * (0.18 + r.randf() * 0.36)
		p.rect(bx, y + h - bh, bw, bh, c(13, 17, 28))
		if r.randf() < 0.4:
			p.rect(bx + 1.6, y + h - bh + 4, 1.4, 1.8, c(255, 180, 90))
		bx += bw
	# Glass left in the frame.
	p.poly(PackedVector2Array([Vector2(x, y), Vector2(x + w * 0.42, y), Vector2(x + w * 0.24, y + h * 0.3), Vector2(x + w * 0.16, y + h * 0.7), Vector2(x, y + h * 0.8)]), c(170, 200, 240, 0.12), false)
	p.poly(PackedVector2Array([Vector2(x + w, y + h * 0.2), Vector2(x + w, y + h), Vector2(x + w * 0.6, y + h), Vector2(x + w * 0.84, y + h * 0.6)]), c(170, 200, 240, 0.10), false)
	p.rect(x + w / 2 - 1, y, 2, h, c(92, 84, 74))
	p.rect(x, y + h * 0.48, w, 1.8, c(92, 84, 74))
	p.rect(x - 4.4, y + h + 2, w + 8.8, 2.8, c(120, 110, 96))
	if curtains:
		var cc := Color.from_hsv(r.randf(), 0.3, 0.36)
		p.rect(x - 9, y - 7, w + 18, 2, c(100, 80, 54))
		for s: Array in [[x - 8, 15.0], [x + w - 7, 15.0]]:
			for k in 4:
				p.vgrad(float(s[0]) + k * 3.8, y - 5, 4, h + 10 - (k % 2) * 3, Color(cc * (0.8 + 0.3 * (k % 2)), 0.96), Color(cc * 0.6, 0.96))
	# The moon on the floor and the wall under it.
	p.shade(PackedVector2Array([Vector2(x + 2, y + h + 5), Vector2(x + w - 2, y + h + 5), Vector2(x + w + 14, y + h + 58), Vector2(x + 12, y + h + 58)]),
		PackedColorArray([c(110, 140, 210, 0.13), c(110, 140, 210, 0.13), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]), true)
