class_name Props
## The objects of a sortie the player meets: containers and obstacles,
## the van, the alarm car, the cache, the barricades' sandbags, the
## median, the APC. Painted once each with a normal map (SpriteCache,
## lit), so they catch the lamps, the flashlight and the muzzle flashes
## like the actors do, with the same dark outline. Origin: the foot at
## (0, 0).

const INK := Color(0.035, 0.035, 0.042)


static func _c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


static func _pts(a: Array) -> Array:
	var o: Array = []
	for i in range(0, a.size(), 2):
		o.append(Vector2(float(a[i]), float(a[i + 1])))
	return o


## A solid part: outline, light from above, a step in the relief.
static func part(g: VecCanvas, pts: Array, col: Color, z: float = 2.0, out: float = 1.1) -> void:
	Paint.path(g, pts)
	g.relief_flat(z)
	g.stroke_style = INK
	g.line_width = out * 2.0
	g.line_join = "round"
	g.stroke()
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p: Variant in pts:
		var e: Vector2 = Vector2((p as Vector4).z, (p as Vector4).w) if p is Vector4 else p
		lo = lo.min(e)
		hi = hi.max(e)
	g.fill_style = g.linear_gradient(hi.x, lo.y, lo.x + (hi.x - lo.x) * 0.3, hi.y).add_stop(0.0, Paint.shade(col, 0.24)).add_stop(0.35, col).add_stop(1.0, Paint.shade(col, -0.46))
	g.fill()


static func box(g: VecCanvas, x: float, y: float, w: float, h: float, col: Color, z: float = 2.0, out: float = 1.1) -> void:
	part(g, _pts([x, y, x + w, y, x + w, y + h, x, y + h]), col, z, out)
	g.fill_style = Color(1, 1, 1, 0.22)
	g.fill_rect(x, y, w, 0.8)


static func flat(g: VecCanvas, x: float, y: float, w: float, h: float, col: Color) -> void:
	g.fill_style = col
	g.fill_rect(x, y, w, h)


static func seg(g: VecCanvas, x0: float, y0: float, x1: float, y1: float, w: float, col: Color) -> void:
	g.stroke_style = col
	g.line_width = w
	g.line_cap = "round"
	g.begin_path()
	g.move_to(x0, y0)
	g.line_to(x1, y1)
	g.stroke()


static func dot(g: VecCanvas, x: float, y: float, r: float, col: Color) -> void:
	g.fill_style = col
	g.begin_path()
	g.arc(x, y, r, 0, TAU)
	g.fill()


static func wheel(g: VecCanvas, x: float, y: float, r: float, rim: Color = Color(0.42, 0.42, 0.44)) -> void:
	dot(g, x, y, r + 1.0, INK)
	g.begin_path()
	g.arc(x, y, r, 0, TAU)
	g.relief_volume(Vector2(x, y), Vector2(x, y), r)
	g.fill_style = _c(34, 34, 37)
	g.fill()
	dot(g, x, y, r * 0.52, rim)
	dot(g, x, y, r * 0.36, Paint.shade(rim, -0.4))
	dot(g, x, y, r * 0.14, rim)
	g.stroke_style = Color(1, 1, 1, 0.16)
	g.line_width = 0.8
	g.begin_path()
	g.arc(x, y, r * 0.86, -PI * 0.8, -PI * 0.25)
	g.stroke()


static func grime(g: VecCanvas, x: float, y: float, w: float, h: float, seed: int) -> void:
	var r := Skyline.rng(seed)
	for i in 6:
		g.fill_style = Color(0.16, 0.08, 0.04, 0.20 + r.randf() * 0.2)
		var px := x + r.randf() * w * 0.9
		var py := y + r.randf() * h * 0.6
		g.fill_rect(px, py, 0.7 + r.randf() * 1.6, 2 + r.randf() * h * 0.35)
	for i in 4:
		g.fill_style = Color(1, 1, 1, 0.10)
		g.fill_rect(x + r.randf() * w * 0.9, y + r.randf() * h * 0.9, 2 + r.randf() * 3, 0.5)


static func plank(g: VecCanvas, x: float, y: float, w: float, h: float, col: Color, seed: int) -> void:
	SiegeFx._plank(g, Vector2(x, y + h / 2), Vector2(x + w, y + h / 2), h, col, seed)


static func bag(g: VecCanvas, x: float, y: float, a: float, b: float, rot: float, col: Color) -> void:
	People.sandbag(g, x, y, a, b, rot, col)


static func obstacle(g: VecCanvas, type: String) -> void:
	match type:
		"car":
			_car(g, _c(96, 54, 40), true)
		"crate":
			_crate(g, -14, -21, 28, 21, _c(134, 98, 54), 3)
		"sandbag":
			bag(g, -10, -4.2, 11, 5, 0.03, Color("#6e5c40"))
			bag(g, 10, -4.4, 11.5, 5, -0.04, Color("#64533a"))
			bag(g, -1, -11.6, 11.5, 5, 0.05, Color("#786446"))
			bag(g, 2, -18.4, 9.5, 4.6, -0.06, Color("#6c5a3e"))
		"ammo-crate":
			box(g, -16, -20, 32, 20, Color("#5c6238"))
			box(g, -17, -23, 34, 5, Color("#6a7042"), 3.0)
			for x: float in [-11.0, 8.6]:
				flat(g, x, -23, 2.4, 23, Color(0, 0, 0, 0.45))
				box(g, x - 0.4, -19, 3.4, 5, _c(150, 142, 110), 3.4, 0.6)
			grime(g, -15, -17, 30, 16, 4)
		"container":
			box(g, -28, -40, 56, 40, Color("#56683e"))
			for i in 11:
				flat(g, -26 + i * 4.9, -36, 2.2, 32, Color(0, 0, 0, 0.30))
				flat(g, -23.8 + i * 4.9, -36, 0.8, 32, Color(1, 1, 1, 0.12))
			flat(g, -28, -37.4, 56, 1.2, INK)
			flat(g, -28, -4, 56, 1.2, INK)
			for x: float in [2.0, 8.0]:
				box(g, x, -37, 2, 34, _c(140, 144, 130), 3.4, 0.6)
			box(g, 0.6, -18, 11, 3.4, _c(126, 128, 116), 3.6, 0.6)
			flat(g, -25, -24, 23, 9, Color(0.05, 0.06, 0.03, 0.55))
			grime(g, -27, -36, 54, 32, 8)
		"stretcher":
			for x: float in [-14.0, 12.0]:
				seg(g, x, -14, x + 3, -4, 2.6, INK)
				seg(g, x, -14, x + 3, -4, 1.4, _c(150, 156, 162))
				seg(g, x + 5, -14, x, -4, 2.6, INK)
				seg(g, x + 5, -14, x, -4, 1.4, _c(130, 136, 142))
				wheel(g, x + 1, -2.6, 2.4)
			box(g, -21, -17, 42, 3, _c(140, 148, 152))
			part(g, _pts([-20, -17, -20, -22, -10, -23.4, 20, -21.4, 20, -17]), _c(186, 192, 184), 3.0)
			part(g, _pts([-20, -22, -19, -26, -10, -26.4, -9, -22]), _c(206, 208, 198), 3.6, 0.8)
			part(g, _pts([0, -21.6, 20, -21.4, 21, -12, 6, -11, 2, -14]), _c(96, 132, 140), 3.4, 0.8)
			g.fill_style = _c(130, 20, 18, 0.8)
			g.begin_path()
			g.ellipse(-3, -20.6, 5, 1.8, 0.1, 0, TAU)
			g.fill()
		"iv":
			for d: float in [-6.0, 0.0, 6.0]:
				seg(g, 0, -4, d, -1, 2.4, INK)
				seg(g, 0, -4, d, -1, 1.2, _c(150, 156, 160))
				dot(g, d, -1, 1.5, INK)
			seg(g, 0, -4, 0, -44, 2.8, INK)
			seg(g, 0, -4, 0, -44, 1.5, _c(182, 188, 192))
			seg(g, -7, -43, 7, -43, 2.4, INK)
			seg(g, -7, -43, 7, -43, 1.2, _c(182, 188, 192))
			part(g, [Vector2(-9, -42), Vector2(-2, -42), Vector2(-2.4, -29), Vector4(-5.5, -26, -8.6, -29)], _c(170, 206, 214), 3.0, 0.8)
			flat(g, -8.2, -35, 5.4, 6, _c(120, 178, 196, 0.8))
			part(g, [Vector2(3, -42), Vector2(9, -42), Vector2(8.6, -31), Vector4(6, -28.4, 3.4, -31)], _c(150, 34, 30), 3.0, 0.8)
			g.stroke_style = _c(200, 216, 220, 0.8)
			g.line_width = 0.7
			g.begin_path()
			g.move_to(-5.5, -27)
			g.quad_to(-9, -12, 3, -10)
			g.stroke()
		"wheelchair":
			seg(g, 9, -31, 7, -14, 2.8, INK)
			seg(g, 9, -31, 7, -14, 1.5, _c(160, 166, 172))
			part(g, _pts([4, -31, 9, -31, 8, -15, 3, -15]), _c(48, 66, 86), 3.0, 0.8)
			box(g, -9, -17, 16, 4, _c(56, 76, 98), 3.0, 0.9)
			seg(g, -8, -14, -12, -4, 2.4, INK)
			seg(g, -8, -14, -12, -4, 1.3, _c(160, 166, 172))
			seg(g, -15, -3, -9, -4, 2.2, INK)
			dot(g, -8, -2.6, 2.8, INK)
			dot(g, -8, -2.6, 1.2, _c(150, 150, 150))
			g.stroke_style = INK
			g.line_width = 3.4
			g.begin_path()
			g.arc(4, -9.4, 8.6, 0, TAU)
			g.stroke()
			g.stroke_style = _c(150, 156, 162)
			g.line_width = 1.2
			g.begin_path()
			g.arc(4, -9.4, 8.6, 0, TAU)
			g.stroke()
			for i in 6:
				seg(g, 4, -9.4, 4 + cos(i * PI / 3) * 8, -9.4 + sin(i * PI / 3) * 8, 0.4, _c(150, 156, 162))
		"medkit":
			box(g, -11, -15, 22, 15, _c(214, 216, 206))
			flat(g, -11, -8.6, 22, 0.9, INK)
			seg(g, -4, -15, -4, -18, 2.6, INK)
			seg(g, 4, -15, 4, -18, 2.6, INK)
			seg(g, -4, -18, 4, -18, 2.6, INK)
			seg(g, -4, -18, 4, -18, 1.2, _c(120, 124, 124))
			flat(g, -2, -13, 4, 11, _c(200, 36, 32))
			flat(g, -5.5, -9.5, 11, 4, _c(200, 36, 32))
			grime(g, -10, -14, 20, 13, 6)
		"trash-bin":
			part(g, _pts([-10, -22, 10, -22, 8.6, 0, -8.6, 0]), Color("#4c5a50"))
			for i in 5:
				flat(g, -7.6 + i * 3.4, -20, 1.2, 18, Color(0, 0, 0, 0.32))
			part(g, _pts([-12, -26, 11, -27, 11.4, -23, -11.6, -22]), Color("#5a6a5e"), 3.2)
			seg(g, -2, -27.4, 3, -27.6, 2.6, INK)
			part(g, _pts([-7, -26, -3, -32, 2, -30, 5, -27]), _c(46, 48, 54), 2.6, 0.8)
			grime(g, -9, -20, 18, 18, 9)
		"traffic-cone":
			box(g, -9, -3, 18, 3, _c(188, 78, 30), 1.6)
			part(g, _pts([-2, -23, 2, -23, 6.6, -3, -6.6, -3]), _c(224, 96, 34), 3.0)
			part(g, _pts([-3.2, -17.4, 3.2, -17.4, 4.4, -12, -4.4, -12]), _c(226, 222, 208), 3.2, 0.2)
			part(g, _pts([-5, -9, 5, -9, 5.8, -5.6, -5.8, -5.6]), _c(226, 222, 208), 3.2, 0.2)
		"sign":
			box(g, -1.6, -40, 3.2, 40, _c(120, 124, 128), 1.6, 0.9)
			var oct: Array = []
			for i in 8:
				oct.append(Vector2(cos(PI / 8 + i * PI / 4) * 14.5, -32 + sin(PI / 8 + i * PI / 4) * 12.5))
			part(g, oct, _c(190, 36, 30), 3.0)
			g.stroke_style = _c(230, 222, 208, 0.9)
			g.line_width = 1.0
			g.begin_path()
			for i in 8:
				var q := Vector2(cos(PI / 8 + i * PI / 4) * 12.6, -32 + sin(PI / 8 + i * PI / 4) * 10.8)
				if i == 0:
					g.move_to(q.x, q.y)
				else:
					g.line_to(q.x, q.y)
			g.close_path()
			g.stroke()
			dot(g, 8, -26, 1.1, INK)
			dot(g, -7, -37, 0.9, INK)
		"desk":
			box(g, -23, -19, 14, 19, _c(118, 92, 60))
			box(g, 11, -19, 12, 19, _c(108, 84, 56))
			for i in 2:
				flat(g, -22, -13 + i * 6, 12, 0.8, INK)
				flat(g, -18, -16.4 + i * 6, 4, 1.4, _c(196, 176, 120))
			box(g, -25, -23, 50, 4.4, _c(146, 114, 74), 3.0)
			_screen(g, -2, -23)
			for i in 3:
				box(g, 12 - i * 0.6, -25 - i * 1.6, 9, 1.8, _c(196, 190, 170), 3.4, 0.4)
			box(g, -20, -28, 4, 5, _c(150, 60, 44), 3.4, 0.7)
		"locker":
			box(g, -14, -48, 28, 48, _c(84, 108, 126))
			flat(g, -0.8, -47, 1.6, 46, INK)
			for s: float in [-11.5, 2.5]:
				for i in 4:
					flat(g, s, -43 + i * 2.8, 9, 1.2, Color(0.03, 0.04, 0.05, 0.75))
				box(g, s + (6.4 if s < 0 else 0.8), -26, 2, 6, _c(196, 200, 200), 3.4, 0.6)
				flat(g, s, -6, 9, 1.0, Color(0, 0, 0, 0.4))
			grime(g, -13, -44, 26, 42, 2)
		"filing-cabinet":
			box(g, -12.5, -38, 25, 38, _c(122, 124, 108))
			for i in 3:
				var y := -36.0 + i * 12.2
				box(g, -11, y, 22, 10.6, _c(136, 138, 120), 3.0, 0.5)
				box(g, -4, y + 5.6, 8, 1.8, _c(206, 206, 192), 3.6, 0.5)
				flat(g, -4, y + 1.8, 8, 2.4, _c(214, 206, 176))
			part(g, _pts([-9, -39, -7, -43, 6, -42, 8, -38.6]), _c(190, 182, 156), 3.0, 0.6)
			grime(g, -12, -36, 24, 34, 5)
		"evidence-box":
			part(g, _pts([-15, -17, 15, -17, 14.4, 0, -14.4, 0]), _c(168, 134, 86))
			part(g, _pts([-17, -21, 17, -21, 16.4, -15, -16.4, -15]), _c(182, 148, 98), 3.0)
			flat(g, -16.6, -19.6, 33.2, 2.6, _c(204, 60, 40, 0.85))
			for i in 6:
				flat(g, -15 + i * 5.6, -19.6, 2.6, 2.6, _c(226, 216, 190, 0.9))
			flat(g, -11, -11.6, 22, 8, _c(214, 206, 180, 0.9))
		"gun-rack":
			box(g, -18, -45, 36, 45, _c(104, 74, 46))
			flat(g, -15.4, -42.4, 30.8, 36, _c(38, 28, 22))
			for i in 4:
				var x := -11.6 + i * 7.4
				if i == 2:
					continue
				seg(g, x, -39, x + 0.6, -20, 3.0, INK)
				seg(g, x, -39, x + 0.6, -20, 1.6, _c(120, 124, 130))
				part(g, _pts([x - 1.6, -21, x + 2.6, -21, x + 3.6, -9, x - 2.2, -9]), _c(132, 84, 48), 3.0, 0.7)
				box(g, x + 1.4, -25, 2.2, 5, _c(70, 72, 76), 3.2, 0.5)
			box(g, -17, -30, 34, 2.6, _c(126, 92, 58), 3.4, 0.6)
			box(g, -17, -7, 34, 6, _c(120, 86, 54), 3.0, 0.6)
			flat(g, -4, -5, 8, 1.6, _c(206, 180, 110))
		"glass-case":
			box(g, -20, -14, 40, 14, _c(110, 80, 52))
			flat(g, -17, -11, 34, 8, Color(0, 0, 0, 0.25))
			g.fill_style = _c(30, 40, 46, 0.9)
			g.fill_rect(-19, -30, 38, 16)
			flat(g, -17, -16, 34, 2, _c(126, 40, 44))
			seg(g, -11, -20, 6, -20, 3.4, INK)
			seg(g, -11, -20, 6, -20, 2.0, _c(150, 154, 160))
			part(g, _pts([-13, -21, -8, -21, -9, -16.4, -13, -16.4]), _c(140, 90, 52), 2.6, 0.5)
			box(g, 9, -21, 6, 4, _c(188, 156, 74), 2.6, 0.5)
			g.fill_style = g.linear_gradient(-19, -30, 19, -14).add_stop(0, _c(200, 230, 246, 0.42)).add_stop(0.4, _c(200, 230, 246, 0.08)).add_stop(1, _c(200, 230, 246, 0.24))
			g.fill_rect(-19, -30, 38, 16)
			g.stroke_style = INK
			g.line_width = 2.6
			g.stroke_rect(-19, -30, 38, 16)
			g.stroke_style = _c(196, 190, 176)
			g.line_width = 1.2
			g.stroke_rect(-19, -30, 38, 16)
			seg(g, 4, -29, 10, -22, 0.5, _c(230, 244, 255, 0.8))
			seg(g, 10, -22, 8, -15, 0.5, _c(230, 244, 255, 0.8))
			seg(g, 10, -22, 17, -24, 0.5, _c(230, 244, 255, 0.8))
		"workbench":
			for x: float in [-22.0, 18.0]:
				box(g, x, -17, 4, 17, _c(98, 74, 48), 1.6)
			box(g, -20, -7, 40, 3, _c(92, 70, 46), 1.8, 0.8)
			_crate(g, -14, -16, 13, 9, _c(112, 84, 50), 12)
			plank(g, -26, -22, 52, 5, _c(152, 114, 70), 3)
			box(g, 8, -29, 12, 4, _c(96, 116, 126), 3.4, 0.8)
			box(g, 11, -33, 4, 5, _c(126, 144, 152), 3.6, 0.8)
			box(g, 6, -27, 3, 5, _c(126, 144, 152), 3.6, 0.8)
			box(g, -21, -28, 13, 6, _c(176, 52, 38), 3.4, 0.8)
			seg(g, -19, -29.6, -10, -29.6, 1.6, INK)
			seg(g, -4, -23.6, 3, -24.6, 1.8, _c(190, 194, 198))
		"cubicle":
			box(g, -26, -42, 52, 42, _c(96, 112, 132), 1.4)
			flat(g, -24, -39, 48, 20, Color(0, 0, 0, 0.12))
			flat(g, -21, -36, 7, 9, _c(214, 206, 170))
			flat(g, -12, -37, 6, 7, _c(190, 210, 214))
			flat(g, 14, -36, 8, 8, _c(206, 176, 104))
			box(g, -23, -19, 46, 4, _c(160, 128, 88), 3.0)
			box(g, 12, -15, 10, 15, _c(130, 136, 142), 2.4, 0.8)
			flat(g, 13, -10, 8, 0.8, INK)
			_screen(g, -2, -19)
			for x: float in [-26.0, 23.6]:
				box(g, x, -44, 2.6, 44, _c(140, 152, 166), 3.0, 0.7)
		"photocopier":
			box(g, -17, -26, 34, 26, _c(168, 172, 168))
			box(g, -19, -33, 38, 7.4, _c(188, 192, 186), 3.0)
			flat(g, -15, -31, 20, 2.4, _c(30, 36, 42))
			box(g, 8, -36, 9, 3.4, _c(74, 82, 88), 3.6, 0.6)
			flat(g, 9.4, -35.2, 3, 1.4, _c(80, 220, 110))
			for i in 2:
				flat(g, -14, -18 + i * 8, 28, 0.9, INK)
				flat(g, -4, -15.4 + i * 8, 8, 1.6, _c(90, 94, 94))
			part(g, _pts([-19, -23, -28, -20, -28, -18.4, -19, -20]), _c(214, 212, 198), 2.6, 0.6)
			grime(g, -16, -24, 32, 22, 7)
		"water-cooler":
			box(g, -9, -27, 18, 27, _c(176, 186, 190))
			flat(g, -6, -22, 12, 7, _c(40, 50, 58))
			dot(g, -2.6, -20.4, 1.4, _c(190, 50, 44))
			dot(g, 2.6, -20.4, 1.4, _c(70, 120, 200))
			part(g, [Vector2(-4, -27), Vector2(-4, -29), Vector4(-9, -31, -8.6, -36), Vector2(-8.6, -46), Vector4(-8, -49, -4, -49), Vector2(4, -49), Vector4(8, -49, 8.6, -46), Vector2(8.6, -36), Vector4(9, -31, 4, -29), Vector2(4, -27)], _c(98, 152, 186), 3.4)
			flat(g, -6.4, -46, 2, 14, _c(214, 238, 250, 0.55))
			flat(g, -8, -38, 16, 0.8, _c(200, 230, 246, 0.6))
		"office-chair":
			for d: float in [-9.0, -4.0, 4.0, 9.0]:
				seg(g, 0, -6, d, -2.4, 2.8, INK)
				seg(g, 0, -6, d, -2.4, 1.4, _c(118, 122, 128))
				dot(g, d, -1.6, 1.8, INK)
			seg(g, 0, -6, 0, -15, 3.2, INK)
			seg(g, 0, -6, 0, -15, 1.8, _c(130, 134, 140))
			part(g, [Vector2(-10, -15), Vector2(10, -15), Vector4(11, -19, 8, -19.4), Vector2(-8, -19.4), Vector4(-11, -19, -10, -15)], _c(70, 82, 98), 3.0)
			part(g, [Vector2(-9, -22), Vector2(-7.6, -37), Vector4(0, -41, 7.6, -37), Vector2(9, -22), Vector4(0, -19.6, -9, -22)], _c(78, 92, 110), 3.2)
			seg(g, 0, -35, 0, -24, 0.8, Color(0, 0, 0, 0.4))
		_:
			_crate(g, -14, -21, 28, 21, _c(134, 98, 54), 3)


static func _screen(g: VecCanvas, x: float, y: float) -> void:
	box(g, x - 4, y - 3, 8, 3, _c(70, 74, 78), 3.0, 0.7)
	box(g, x - 10, y - 18, 20, 15, _c(92, 96, 98), 3.4)
	flat(g, x - 8, y - 16, 16, 11, _c(22, 34, 42))
	g.fill_style = _c(130, 170, 190, 0.28)
	g.begin_path()
	g.move_to(x - 7, y - 15)
	g.line_to(x + 1, y - 15)
	g.line_to(x - 4, y - 6)
	g.line_to(x - 7, y - 6)
	g.close_path()
	g.fill()
	seg(g, x + 1, y - 15, x + 6, y - 9, 0.4, _c(200, 220, 230, 0.7))


static func _crate(g: VecCanvas, x: float, y: float, w: float, h: float, col: Color, seed: int) -> void:
	box(g, x, y, w, h, Paint.shade(col, -0.25), 1.6)
	var n := maxi(2, int(h / 6.0))
	for i in n:
		plank(g, x + 1.4, y + 0.8 + i * (h - 1.6) / n, w - 2.8, (h - 1.6) / n - 0.5, Paint.shade(col, -0.06 + 0.08 * (i % 2)), seed + i * 3)
	for px: float in [x + 0.4, x + w - 3.8]:
		box(g, px, y, 3.4, h, Paint.shade(col, 0.05), 3.2, 0.7)
	for q: Vector2 in [Vector2(x + 2, y + 2), Vector2(x + w - 2, y + 2), Vector2(x + 2, y + h - 2), Vector2(x + w - 2, y + h - 2)]:
		dot(g, q.x, q.y, 0.6, INK)


static func _car(g: VecCanvas, col: Color, wrecked: bool, blink: bool = false) -> void:
	part(g, _pts([-38, -7, -39, -16, -32, -20, -20, -21, -11, -33, 11, -33, 21, -21, 36, -18, 39, -13, 38, -7]), col, 4.0, 1.3)
	# Glass.
	for q: Array in [[-9, -30.6, -1.4, -30.6, -1.4, -21.4, -16.4, -21.4], [1.2, -30.6, 9.6, -30.6, 17, -21.4, 1.2, -21.4]]:
		part(g, _pts(q), _c(38, 52, 64), 3.0, 0.7)
	g.fill_style = _c(190, 220, 240, 0.30)
	for q: Array in [[-7, -29.6, -3, -29.6, -10, -22.4, -13, -22.4], [3, -29.6, 6, -29.6, 5, -22.4, 2.4, -22.4]]:
		g.begin_path()
		g.move_to(q[0], q[1])
		for i in 3:
			g.line_to(q[2 + i * 2], q[3 + i * 2])
		g.close_path()
		g.fill()
	seg(g, -0.4, -21, 0, -8, 0.7, INK)
	seg(g, -18, -20, -17, -8, 0.7, INK)
	seg(g, 18, -20, 17, -8, 0.7, INK)
	flat(g, 3, -17.6, 4, 1.0, INK)
	flat(g, -15, -17.6, 4, 1.0, INK)
	flat(g, -38, -10.6, 76, 1.0, Color(0, 0, 0, 0.5))
	box(g, 34, -16, 4, 4, _c(255, 206, 110) if blink else _c(170, 160, 130), 4.6, 0.7)
	box(g, -39.4, -17, 3.4, 4.4, _c(255, 120, 50) if blink else _c(150, 34, 26), 4.6, 0.7)
	for x: float in [-23.0, 24.0]:
		dot(g, x, -7, 9.4, INK)
		wheel(g, x, -5.6, 6.6)
	if wrecked:
		for i in 3:
			dot(g, -28 + i * 19.0, -13.6 + i % 2 * 3, 1.0, INK)
		seg(g, 4, -30, 14, -22, 0.6, _c(210, 230, 240, 0.8))
		seg(g, 8, -28, 5, -22, 0.6, _c(210, 230, 240, 0.8))
		grime(g, -36, -20, 70, 13, 11)
		g.fill_style = _c(110, 58, 26, 0.45)
		for q: Array in [[-31, -12, 7, 3], [12, -11, 5, 2.4], [29, -15, 5, 2]]:
			g.begin_path()
			g.ellipse(q[0], q[1], q[2], q[3], 0, 0, TAU)
			g.fill()


static func alarm_car(g: VecCanvas, blink: bool) -> void:
	_car(g, _c(150, 48, 38), false, blink)
	seg(g, -36, -14, 34, -14.6, 0.7, _c(226, 220, 206, 0.6))


static func cache(g: VecCanvas, open: bool) -> void:
	box(g, -28, -27, 56, 27, Color("#5f6a40"))
	flat(g, -27, -15, 54, 1.4, Color(0, 0, 0, 0.4))
	for x: float in [-22.0, 18.0]:
		box(g, x, -27, 4, 27, Color("#717c4e"), 3.0, 0.6)
	g.save()
	g.translate(-28, -27)
	g.rotate(-0.95 if open else 0.0)
	box(g, -1, -7, 58, 7.4, Color("#6c774a"), 3.4)
	g.restore()
	if open:
		flat(g, -26, -26, 52, 5, _c(16, 18, 12))
	else:
		box(g, -5, -29, 10, 8.4, _c(212, 172, 64), 4.0, 0.8)
		g.stroke_style = INK
		g.line_width = 3.2
		g.begin_path()
		g.arc(0, -29, 3.4, PI, TAU)
		g.stroke()
		g.stroke_style = _c(220, 224, 224)
		g.line_width = 1.5
		g.begin_path()
		g.arc(0, -29, 3.4, PI, TAU)
		g.stroke()
	grime(g, -26, -24, 52, 22, 13)


static func van(g: VecCanvas, beacon: bool) -> void:
	var col := Color("#6a7050")
	part(g, _pts([-55, -9, -55, -43, -51, -48, 23, -48, 41, -30, 56, -25, 58, -9]), col, 5.0, 1.4)
	flat(g, -54, -20, 111, 1.2, Color(0, 0, 0, 0.45))
	flat(g, -54, -21.2, 111, 0.6, Color(1, 1, 1, 0.16))
	part(g, _pts([24, -45, 38, -30, 24, -30]), _c(44, 60, 72), 4.0, 0.8)
	part(g, _pts([4, -44, 20, -44, 20, -30, 4, -30]), _c(44, 60, 72), 4.0, 0.8)
	g.fill_style = _c(190, 220, 240, 0.32)
	g.fill_rect(5.4, -43, 4, 12)
	for x: float in [-1.0, 22.0]:
		seg(g, x, -46, x, -10, 0.8, INK)
	flat(g, 15, -26, 5, 1.4, INK)
	# Red cross, painted by hand; a rack with jerry cans on the roof.
	box(g, -39, -39, 21, 21, _c(222, 218, 202), 5.4, 0.5)
	flat(g, -31.6, -37, 6.4, 17, _c(186, 32, 28))
	flat(g, -37, -31.8, 17, 6.4, _c(186, 32, 28))
	for x: float in [-46.0, -30.0, -14.0]:
		box(g, x, -54, 12, 6, [Color("#7a5a34"), Color("#4e5c38"), Color("#6a4a34")][int(x + 46) / 16], 4.0, 0.8)
	seg(g, -52, -49.6, 4, -49.6, 1.6, INK)
	box(g, 8, -52, 9, 4, _c(255, 176, 60) if beacon else _c(120, 74, 26), 5.0, 0.8)
	box(g, 53, -21, 5, 6, _c(255, 240, 196), 5.4, 0.8)
	box(g, -56.4, -24, 3.4, 7, _c(160, 34, 28), 5.4, 0.7)
	box(g, 48, -13, 12, 5, _c(92, 94, 90), 5.6, 0.9)
	for x: float in [-35.0, 36.0]:
		dot(g, x, -9, 12, INK)
		wheel(g, x, -7.4, 8.6)
	grime(g, -53, -44, 74, 34, 17)


static func stack(g: VecCanvas, k: int) -> void:
	bag(g, -10, -4.4, 11.5, 5.2, 0.03, Color("#7a6848"))
	bag(g, 9, -4.2, 11.5, 5.2, -0.03, Color("#6e5c40"))
	bag(g, -9, -13, 11, 5.2, -0.04, Color("#7e6c4a"))
	bag(g, 9, -13.2, 11, 5, 0.05, Color("#746244"))
	bag(g, 0, -21.6, 11, 5, 0.02, Color("#7a6848"))
	var h := 54.0 + (k % 2) * 8
	box(g, -3.4, -h, 6.8, h - 24, _c(112, 82, 50), 3.0)
	g.save()
	g.translate(0, -38)
	g.rotate(0.22 if k % 2 else -0.18)
	plank(g, -23, -3.6, 46, 7.2, _c(150, 110, 66), k * 3)
	g.restore()
	for w: Array in [[2.0, INK], [0.8, _c(168, 170, 166)]]:
		g.stroke_style = w[1]
		g.line_width = w[0]
		g.begin_path()
		for i in 5:
			var cx := -13.0 + i * 6.4
			g.move_to(cx + 4, -h - 2)
			g.ellipse(cx, -h - 2, 4, 3.4, 0, 0, TAU)
		g.stroke()


static func median(g: VecCanvas) -> void:
	part(g, _pts([-23, 0, -20, -7, -15, -11, -14, -20, 14, -20, 15, -11, 20, -7, 23, 0]), _c(140, 138, 130), 3.4)
	flat(g, -13.6, -20, 27.2, 1.2, Color(1, 1, 1, 0.32))
	for i in 4:
		g.fill_style = _c(214, 160, 44, 0.9) if i % 2 == 0 else _c(30, 30, 30, 0.8)
		g.fill_rect(-13 + i * 6.6, -16.6, 6.6, 3.6)
	seg(g, -6, -11, -3, -5, 0.8, Color(0, 0, 0, 0.55))
	seg(g, -3, -5, -8, -1, 0.8, Color(0, 0, 0, 0.55))


static func apc(g: VecCanvas, boarding: bool) -> void:
	var col := Color("#56663e")
	part(g, _pts([-38, -8, -40, -20, -34, -36, 50, -36, 74, -24, 76, -10, 70, -4, -34, -4]), col, 5.0, 1.4)
	flat(g, -37, -20, 112, 1.2, Color(0, 0, 0, 0.45))
	part(g, _pts([-28, -36, -22, -47, 22, -47, 30, -36]), Paint.shade(col, 0.08), 5.4, 1.2)
	box(g, -20, -44, 36, 6, _c(30, 44, 50), 5.8, 0.7)
	box(g, 4, -54, 18, 7, Paint.shade(col, -0.1), 5.8, 1.0)
	box(g, 22, -52, 24, 3, _c(62, 66, 60), 5.8, 0.9)
	part(g, _pts([48, -33, 60, -27, 60, -21, 48, -21]), _c(40, 56, 64), 5.6, 0.8)
	box(g, 70, -20, 5, 4, _c(255, 240, 196), 5.8, 0.7)
	if boarding:
		flat(g, -34, -33, 26, 26, _c(12, 14, 10))
		flat(g, -30, -32, 18, 2, _c(255, 200, 110))
		part(g, _pts([-34, -33, -56, -30, -56, 0, -34, -5]), Paint.shade(col, -0.18), 5.0, 1.2)
	else:
		box(g, -32, -32, 23, 25, Paint.shade(col, -0.1), 5.4, 0.8)
		box(g, -13, -21, 2, 5, _c(170, 172, 160), 5.8, 0.6)
	for x in range(-2, 46, 9):
		dot(g, x, -17, 0.9, INK)
		dot(g, x, -33, 0.9, INK)
	for x: float in [-22.0, 14.0, 48.0]:
		dot(g, x, -4, 11, INK)
		wheel(g, x, -2.6, 8.4)
	grime(g, -36, -33, 100, 26, 19)
