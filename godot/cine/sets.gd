class_name CineSets
## Places of the cinematics, painted once through Scenery's pen (stage
## plates): the city alive and burning, streets, highway, rooftop, the
## cafe, the operations room. Built from the game's own scenery painters
## (Skyline, StreetArt, Furniture) and in their proportions: the ground
## line is around y = 400 of a 900 x 530 picture.

const INK := Color(0.030, 0.030, 0.038)


static func c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


## Sky from y0 to y1 through a list of colours, top to bottom.
static func sky(p: Scenery.Pen, r: Rect2, cols: Array) -> void:
	var h := r.size.y / (cols.size() - 1)
	for i in cols.size() - 1:
		p.vgrad(r.position.x, r.position.y + i * h, r.size.x, h + 0.5, cols[i], cols[i + 1])


static func stars(p: Scenery.Pen, r: Rect2, n: int, seed: int, a: float = 1.0) -> void:
	var g := Skyline.rng(seed)
	for i in n:
		var y := r.position.y + pow(g.randf(), 1.5) * r.size.y
		var s := g.randf()
		var d := 1.5 if s > 0.95 else 0.8
		p.rect(r.position.x + g.randf() * r.size.x, y, d, d, Color(0.85, 0.9, 1.0, a * (0.15 + 0.6 * s) * (1.0 - (y - r.position.y) / r.size.y)))


static func moon(p: Scenery.Pen, x: float, y: float, r: float, col: Color, halo: Color) -> void:
	p.glow(x, y, r * 7.0, r * 6.0, halo)
	p.glow(x, y, r * 2.6, r * 2.6, Color(halo, halo.a * 1.3))
	p.circ(x, y, r, col)
	p.glow(x - r * 0.3, y - r * 0.3, r, r, Color(1, 1, 0.96, 0.28))
	for m: Array in [[-0.32, -0.23, 0.27, 0.23], [0.23, 0.18, 0.23, 0.18], [0.09, -0.45, 0.18, 0.12], [-0.23, 0.41, 0.18, 0.14], [0.5, -0.23, 0.14, 0.18], [-0.59, 0.18, 0.12, 0.14], [0.41, 0.55, 0.14, 0.09], [0.1, 0.02, 0.1, 0.08]]:
		p.ell(x + r * float(m[0]), y + r * float(m[1]), r * float(m[2]), r * float(m[3]), Color(col.r * 0.55, col.g * 0.57, col.b * 0.6, 0.34))
	p.glow(x + r * 0.6, y + r * 0.55, r * 0.95, r * 0.95, Color(0.10, 0.13, 0.22, 0.5), false)


## Buildings in one piece, with people in them.
static func living_row(p: Scenery.Pen, seed: int, x0: float, x1: float, base: float, pal: Dictionary, w0: float, w1: float, h0: float, h1: float, gap: float) -> void:
	var r := Skyline.rng(seed)
	var x := x0
	var i := 0
	while x < x1:
		var w := lerpf(w0, w1, r.randf())
		var h := lerpf(h0, h1, clampf(0.5 + 0.5 * sin(x * 0.012 + seed) * 0.8 + (r.randf() - 0.5) * 0.5, 0.0, 1.0))
		Skyline.building(p, Skyline.rng(r.randi()), x, w, h, base, pal, ["slab", "setback", "slab", "gable"][r.randi() % (4 if h < 110.0 else 3)], i)
		x += w + r.randf() * gap
		i += 1


static func pal(wall: Color, side: Color, rim: Color, lit_k: float, detail: int, lit: Array = Background.WARM) -> Dictionary:
	return {wall = wall, side = side, rim = rim, dark = Color(side.r * 0.55, side.g * 0.55, side.b * 0.6), lit = lit, lit_k = lit_k, detail = detail}


## A front along the street: brick, two floors of windows, a shop.
static func shop_front(p: Scenery.Pen, x: float, w: float, h: float, y: float, wall: Color, kind: int, lit: Color, seed: int, open: bool = true) -> void:
	var r := Skyline.rng(seed)
	p.surf(kind, x, y - h, w, h, wall, Vector2(seed * 37, 0))
	p.vgrad(x, y - h, w, 26, Color(0, 0, 0, 0.35), Color(0, 0, 0, 0))
	p.rect(x - 2, y - h - 4, w + 4, 5, Color(wall * 0.7, 1))
	p.rect(x - 2, y - h - 4, w + 4, 1.0, Color(0.62, 0.72, 1.0, 0.35))
	var n := maxi(2, int(w / 34.0))
	var fy := y - 118.0
	while fy > y - h + 16.0:
		for i in n:
			var wx := x + (i + 0.5) * w / n - 9.0
			p.rect(wx - 2, fy - 2, 22, 32, Color(wall * 0.55, 1))
			var on := r.randf() < 0.4
			if on:
				p.vgrad(wx, fy, 18, 28, Color(lit.r, lit.g, lit.b), Color(lit.r * 0.72, lit.g * 0.60, lit.b * 0.45))
				p.glow(wx + 9, fy + 14, 34, 34, Color(lit, 0.16))
				if r.randf() < 0.5:
					p.rect(wx, fy, 6, 28, Color(wall * 0.45, 0.85))
				if r.randf() < 0.3:
					p.ell(wx + 11, fy + 15, 3.4, 4, Color(0.05, 0.04, 0.05, 0.9))
					p.rect(wx + 6.5, fy + 18, 9, 10, Color(0.05, 0.04, 0.05, 0.9))
			else:
				p.vgrad(wx, fy, 18, 28, c(16, 21, 32), c(28, 36, 52))
			p.rect(wx + 8.4, fy, 1.2, 28, Color(wall * 0.5, 1))
			p.rect(wx - 3, fy + 30, 24, 2.4, Color(wall * 1.25, 1))
		fy -= 52.0
	# The shop: glass, stall riser, sign board, awning.
	p.rect(x + 6, y - 72, w - 12, 68, INK)
	if open:
		p.vgrad(x + 8, y - 66, w - 16, 52, Color(lit.r, lit.g * 0.95, lit.b * 0.85), Color(lit.r * 0.85, lit.g * 0.62, lit.b * 0.42))
		for i in 7:
			var gx := x + 14 + i * (w - 34) / 7.0
			p.rect(gx, y - 34 - r.randf() * 12, 8, 20 + r.randf() * 4, Color(0.14 + r.randf() * 0.2, 0.08, 0.06, 0.8))
		p.rect(x + 8, y - 46, w - 16, 1.4, Color(0.2, 0.12, 0.08, 0.8))
	else:
		p.surf(Scenery.STEEL, x + 8, y - 66, w - 16, 60, c(66, 68, 74), Vector2(seed * 11, 0))
		for i in 9:
			p.rect(x + 8, y - 64 + i * 6.6, w - 16, 0.9, Color(0, 0, 0, 0.45))
	p.rect(x + 6, y - 14, w - 12, 12, Color(wall * 0.6, 1))
	var dx := x + w * 0.68
	p.rect(dx, y - 62, 24, 60, c(26, 20, 18))
	if open:
		p.vgrad(dx + 3, y - 58, 18, 34, Color(lit, 1), Color(lit.r * 0.8, lit.g * 0.6, lit.b * 0.4))
	var aw: Color = [c(122, 38, 32), c(34, 74, 62), c(120, 92, 40), c(44, 56, 92)][seed % 4]
	for i in int((w - 8) / 11.0):
		var ax := x + 4 + i * 11.0
		p.poly(PackedVector2Array([Vector2(ax + 3, y - 82), Vector2(ax + 14, y - 82), Vector2(ax + 11, y - 66), Vector2(ax, y - 66)]), aw if i % 2 else Color(aw.lerp(Color(0.85, 0.82, 0.74), 0.7), 1), false)
	p.vgrad(x + 3, y - 82, w - 4, 16, Color(1, 1, 1, 0.07), Color(0, 0, 0, 0.4))


## Wet road: `y0` the kerb, `y1` the bottom. lamps: [x, colour, width],
## mirrored in the wet as long streaks.
static func road(p: Scenery.Pen, x0: float, x1: float, y0: float, y1: float, lamps: Array, wet: float, seed: int, col: Color = Color("#34343a")) -> void:
	var w := x1 - x0
	p.surf(Scenery.CONCRETE, x0, y0 - 16, w, 17, Color(col * 1.35, 1.0))
	p.vgrad(x0, y0 - 16, w, 8, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0))
	var x := x0
	while x < x1:
		p.line(x, y0 - 16, x - 8, y0, 0.7, Color(0, 0, 0, 0.4))
		x += 36.0
	p.rect(x0, y0, w, 1.4, Color(0.62, 0.62, 0.66))
	p.rect(x0, y0 + 1.4, w, 5, Color(col * 0.55, 1.0))
	p.surf(Scenery.ASPHALT, x0, y0 + 6.4, w, y1 - y0 - 6.4, col)
	p.vgrad(x0, y0 + 6, w, 12, Color(0, 0, 0, 0.5), Color(0, 0, 0, 0))
	var r := Skyline.rng(seed)
	x = x0
	while x < x1:
		var my := lerpf(y0, y1, 0.42)
		p.poly(PackedVector2Array([Vector2(x, my), Vector2(x + 52, my), Vector2(x + 47, my + 4), Vector2(x - 6, my + 4)]), Color(0.86, 0.80, 0.62, 0.20 + 0.18 * r.randf()), false)
		x += 104.0
	for l: Array in lamps:
		var lc: Color = l[1]
		var lw: float = l[2]
		p.glow(l[0], lerpf(y0, y1, 0.34), lw * 1.2, (y1 - y0) * 0.72, Color(lc, 0.30 * wet))
		p.glow(l[0], lerpf(y0, y1, 0.22), lw * 0.32, (y1 - y0) * 0.6, Color(lc, 0.50 * wet))
	for i in int(w / 110.0):
		var py := lerpf(y0 + 18, y1 - 10, r.randf())
		StreetArt.puddle(p, x0 + r.randf() * w, py, 26 + r.randf() * 50, 3 + (py - y0) / (y1 - y0) * 7, seed + i * 7, Color("#33415e"), 0.4 * wet)
	p.vgrad(x0, lerpf(y0, y1, 0.5), w, (y1 - y0) * 0.5, Color(0, 0, 0, 0), Color(0, 0, 0, 0.6))


## A stretch of city on fire: silhouettes with burning floors. Flames go
## on top live, at the points of fires().
static func burning_row(p: Scenery.Pen, seed: int, x0: float, x1: float, base: float, wall: Color, h0: float, h1: float, k: float = 1.0) -> void:
	var pl := pal(wall, Color(wall * 0.6, 1), Color(1.0, 0.46, 0.18, 0.55), 0.0, 2)
	var r := Skyline.rng(seed)
	var x := x0
	var i := 0
	while x < x1:
		var w := lerpf(56, 112, r.randf()) * k
		var h := lerpf(h0, h1, r.randf())
		p.glow(x + w / 2, base - h * 0.7, w * 1.3, h * 0.8, Color(1.0, 0.30, 0.06, 0.20))
		Skyline.building(p, Skyline.rng(r.randi()), x, w, h, base, pl, "broken" if r.randf() < 0.7 else "slab", i)
		var n := int((h - 30) / 20.0)
		for f in n:
			if r.randf() < 0.42:
				Skyline.burning_floor(p, x + 8, base - h + 26 + f * 20.0, maxi(2, int(w / 17.0) - 1), 16, 8.5, 11.0, seed + i * 9 + f)
		x += w + r.randf() * 26.0 * k
		i += 1


## Rows for a shot of the city by night, far to near: plates `key`|far
## and |mid of the stage.
static func night_city(st: CineStage, key: String, base: float, haze: Color, lit_k: float, scroll: float = 0.0) -> void:
	st.plate(key + "|far", Rect2(-80, base - 250, 1300, 252), func(p: Scenery.Pen) -> void:
		living_row(p, 5, -90, 1220, base, pal(c(38, 50, 78), c(28, 38, 62), Color(0.6, 0.7, 1, 0.2), lit_k, 0), 26, 60, 90, 236, 10)
		p.vgrad(-80, base - 170, 1300, 172, Color(haze, 0), Color(haze, 0.7)), 0.16, 0.8, Vector2(-scroll * 0.16, 0))
	st.plate(key + "|mid", Rect2(-80, base - 220, 1400, 222), func(p: Scenery.Pen) -> void:
		living_row(p, 17, -90, 1320, base, pal(c(28, 36, 56), c(18, 24, 40), Color(0.6, 0.7, 1, 0.32), lit_k, 1), 46, 92, 70, 190, 16)
		p.vgrad(-80, base - 130, 1400, 132, Color(haze, 0), Color(haze, 0.62)), 0.36, 0.9, Vector2(-scroll * 0.36, 0))


## The city on fire behind the shots of the fall: sky, far and near rows.
## fires: [[x, height, half width], ...] behind the near row, which they
## outline.
static func burning_city(st: CineStage, key: String, base: float, now: float, fires: Array, scroll: float = 0.0, smoke: float = 1.0) -> void:
	st.far(key)
	st.plate(key + "|sky", Rect2(-40, -30, 980, base + 40), func(p: Scenery.Pen) -> void:
		sky(p, Rect2(-40, -30, 980, base + 40), [c(13, 8, 12), c(38, 14, 16), c(92, 30, 20), c(190, 74, 30)])
		for i in 7:
			p.glow(60 + i * 140, base, 190, 130, Color(1.0, 0.40, 0.10, 0.26 + 0.1 * (i % 3))), 0.06, 0.7)
	st.plate(key + "|far", Rect2(-80, base - 230, 1300, 232), func(p: Scenery.Pen) -> void:
		burning_row(p, 23, -90, 1220, base, c(70, 34, 30), 80, 210, 0.7)
		p.vgrad(-80, base - 150, 1300, 152, c(190, 76, 34, 0), c(200, 82, 36, 0.62)), 0.18, 0.8, Vector2(-scroll * 0.18, 0))
	smoke_sky(st, now, base, smoke)
	roof_fires(st, now, base, fires, scroll)
	st.plate(key + "|near", Rect2(-80, base - 250, 1500, 252), func(p: Scenery.Pen) -> void:
		burning_row(p, 61, -90, 1420, base, c(36, 24, 26), 90, 220)
		p.vgrad(-80, base - 100, 1500, 102, c(110, 40, 22, 0), c(120, 44, 24, 0.55)), 0.45, 0.9, Vector2(-scroll * 0.45, 0))
	st.near()


## Smoke clouds across a burning sky and columns over the roofs.
static func smoke_sky(st: CineStage, now: float, base: float, k: float = 1.0) -> void:
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.bank(ci, Rect2(-40, -20, 980, 230), now, 760, 9, c(40, 18, 20), 0.9 * k, Scenery.CLOUDS)
		if Gfx.level > Gfx.LOW:
			CineAir.bank(ci, Rect2(-40, 80, 980, 190), now + 9e4, 520, 17, c(130, 50, 28), 0.5 * k, Scenery.CLOUDS)
		for i in 3:
			var x := 130.0 + i * 310.0
			Scenery.smoke(ci, Vector2(x, base - 90), Vector2(x + 60, -60), 50, 190, 120, now, i * 1.3, Color(0.50, 0.20, 0.09, 0.8), Color(0.09, 0.06, 0.07, 0.85)), 0.12)


## Fires in the streets behind the near row: tall, uneven, their feet
## hidden by the houses in front.
static func roof_fires(st: CineStage, now: float, base: float, fires: Array, scroll: float = 0.0) -> void:
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		var idx := PackedInt32Array()
		var tex := Scenery.live_tex(Scenery.FIRE)
		var full := Color(1, 1, 1, 1)
		var none := Color(0, 0, 0, 0)
		for i in fires.size():
			var q: Array = fires[i]
			var x: float = float(q[0]) - scroll * 0.45
			if x < -160 or x > 1060:
				continue
			var y := base - float(q[1]) + 52.0
			var w: float = float(q[2]) * 1.5
			CineAir.fire_glow(ci, Vector2(x, y - 30), 170, 130, now + i * 400, 0.62)
			for j in 5:
				var k := 1.0 - absf(j - 2.0) / 3.4
				var hh := (70.0 + 62.0 * CineAir.rnd(i, j)) * k
				# The feet fade: through a gap between houses they show.
				var src := Scenery.fire_src(now, i * 1.7 + j * 0.61)
				var fw := w * (0.7 + 0.3 * k)
				var r := Rect2(x + (j - 2) * w * 0.42 - fw / 2.0, y + 8.0 * CineAir.rnd(j, i) + 8.0 - hh, fw, hh)
				var n := pts.size()
				for row: Array in [[0.0, full], [0.62, full], [1.0, none]]:
					for side in 2:
						pts.append(r.position + r.size * Vector2(side, row[0]))
						uvs.append((src.position + src.size * Vector2(side, row[0])) / tex.get_size())
						cols.append(row[1])
				idx.append_array([n, n + 1, n + 3, n, n + 3, n + 2, n + 2, n + 3, n + 5, n + 2, n + 5, n + 4])
		if not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid()), 0.45)
