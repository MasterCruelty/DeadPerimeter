class_name Base
## Fort Omega (port of src/render/base.js): sandbag course, brick wall,
## razor wire, floodlights, watchtower, gate, insignia and name plaque,
## with battle damage that grows as the wall loses HP (cracks below 70%,
## blown chunks below 45%, fires below 25%). The wall is a cached frame
## per damage stage; the fires, the HP bar and the lettering are live.

const BOX := Rect2(-20, World.GY - 272, World.WX + 140, 300)


static func stage_of(pct: float) -> int:
	return 2 if pct < 0.45 else 1 if pct < 0.7 else 0


static func frame(stage: int) -> SpriteCache.Frame:
	return SpriteCache.frame("base|%d" % stage, BOX, func(g: VecCanvas) -> void: paint_wall(g, stage), 1.0)


static func _rgba(r: float, g: float, b: float, a: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


static func paint_wall(g: VecCanvas, stage: int) -> void:
	var GY := float(World.GY)
	var WX := float(World.WX)
	var CH := float(World.CH)
	g.fill_style = g.linear_gradient(0, 0, WX, 0).add_stop(0, Color("#141210")).add_stop(1, Color("#272219"))
	g.fill_rect(0, GY - 160, WX + 12, 160 + (CH - GY))
	var py := GY - 150
	while py < GY + 15:
		g.fill_style = Color("#2d2720")
		g.fill_rect(5, py, WX, 24)
		g.stroke_style = Color("#181310")
		g.line_width = 1
		g.stroke_rect(5, py, WX, 24)
		var odd := int((py - (GY - 150)) / 32) & 1
		g.stroke_style = Color("#1a1612")
		g.line_width = 0.5
		var bx := 5.0 if odd else 17.0
		while bx < WX:
			g.begin_path()
			g.move_to(bx, py)
			g.line_to(bx, py + 24)
			g.stroke()
			bx += 24
		py += 32
	g.fill_style = _rgba(20, 15, 10, 0.45)
	for sx: float in [22.0, 58.0, 96.0, 132.0]:
		g.begin_path()
		g.move_to(sx - 4, GY - 158)
		g.line_to(sx - 2, GY - 80)
		g.line_to(sx + 4, GY - 60)
		g.line_to(sx + 2, GY - 100)
		g.line_to(sx + 6, GY - 158)
		g.close_path()
		g.fill()
	for sx: float in [38.0, 70.0, 102.0, 134.0]:
		g.fill_style = Color("#0a0806")
		g.fill_rect(sx, GY - 78, 14, 5)
		g.fill_style = Color("#1a1612")
		g.fill_rect(sx, GY - 75, 14, 1)
	var gx := WX / 2 + 30
	var gy := GY - 90
	g.fill_style = Color("#1a1814")
	g.fill_rect(gx, gy, 38, 90)
	g.fill_style = Color("#2a2620")
	var bar := gx + 3
	while bar < gx + 38:
		g.fill_rect(bar, gy + 2, 4, 86)
		bar += 7
	g.fill_style = Color("#3a342a")
	g.fill_rect(gx, gy + 26, 38, 3)
	g.fill_rect(gx, gy + 56, 38, 3)
	g.fill_style = Color("#5a4030")
	g.fill_rect(gx - 2, gy + 6, 4, 6)
	g.fill_rect(gx - 2, gy + 72, 4, 6)
	g.fill_style = Color("#d4af37")
	g.fill_rect(gx + 16, gy + 40, 6, 8)
	g.begin_path()
	g.arc(gx + 19, gy + 38, 3, PI, TAU)
	g.stroke()
	# Sandbag base course, two staggered rows.
	g.fill_style = Color("#5a4828")
	var sx2 := -8.0
	while sx2 < WX + 100:
		g.begin_path()
		g.ellipse(sx2, GY + 4, 12, 7, 0, 0, TAU)
		g.fill()
		sx2 += 22
	g.fill_style = Color("#705836")
	sx2 = 0.0
	while sx2 < WX + 100:
		g.begin_path()
		g.ellipse(sx2 + 11, GY + 12, 12, 7, 0.1, 0, TAU)
		g.fill()
		sx2 += 22
	g.fill_style = Color("#8a6c44")
	sx2 = -8.0
	while sx2 < WX + 100:
		g.fill_rect(sx2 - 7, GY + 1, 14, 2)
		sx2 += 22
	g.stroke_style = Color("#3a2c18")
	g.line_width = 0.6
	sx2 = -8.0
	while sx2 < WX + 100:
		g.begin_path()
		g.move_to(sx2 - 6, GY + 6)
		g.line_to(sx2 + 6, GY + 6)
		g.stroke()
		sx2 += 22
	g.fill_style = Color("#37312a")
	g.fill_rect(0, GY - 160, WX + 12, 8)
	g.fill_style = Color("#1a1714")
	g.fill_rect(0, GY - 153, WX + 12, 2)
	var cx := 8.0
	while cx < WX:
		g.fill_style = Color("#1e1a15")
		g.fill_rect(cx, GY - 175, 13, 20)
		g.fill_style = Color("#2a241e")
		g.fill_rect(cx, GY - 175, 13, 4)
		g.fill_style = Color("#0a0806")
		g.fill_rect(cx, GY - 158, 13, 3)
		cx += 22
	g.stroke_style = Color("#a09e96")
	g.line_width = 1.4
	g.begin_path()
	var wx := 0.0
	while wx <= WX:
		var wy := GY - 182 + sin(wx * 0.18) * 4
		if wx == 0:
			g.move_to(wx, wy)
		else:
			g.line_to(wx, wy)
		wx += 4
	g.stroke()
	g.stroke_style = Color("#c4c0b4")
	g.line_width = 1
	wx = 6.0
	while wx < WX:
		var wy2 := GY - 182 + sin(wx * 0.18) * 4
		g.begin_path()
		g.move_to(wx, wy2 - 3)
		g.line_to(wx, wy2 + 3)
		g.stroke()
		g.begin_path()
		g.move_to(wx - 3, wy2)
		g.line_to(wx + 3, wy2)
		g.stroke()
		wx += 16
	g.stroke_style = Color("#484840")
	g.line_width = 1
	wx = 5.0
	while wx < WX:
		g.begin_path()
		g.arc(wx, GY - 160, 5, 0, TAU)
		g.stroke()
		wx += 10
	for li in 3:
		var lx := 30.0 + li * 50
		var ly := GY - 185
		g.fill_style = Color("#0a0806")
		g.fill_rect(lx - 1, ly, 2, 6)
		g.save()
		g.translate(lx, ly)
		g.rotate(0.7)
		g.fill_style = Color("#3a342a")
		g.fill_rect(-5, -3, 10, 6)
		g.fill_style = Color("#fff5c4")
		g.fill_rect(-4, -2, 8, 4)
		g.restore()
		g.fill_style = g.linear_gradient(lx + 8, ly + 5, lx + 100, ly + 70).add_stop(0, _rgba(255, 250, 200, 0.22)).add_stop(1, _rgba(255, 250, 200, 0))
		g.begin_path()
		g.move_to(lx + 6, ly + 3)
		g.line_to(lx + 10, ly + 8)
		g.line_to(lx + 130, ly + 80)
		g.line_to(lx + 116, ly + 60)
		g.close_path()
		g.fill()
	var tx := WX - 22
	g.fill_style = Color("#181410")
	g.fill_rect(tx - 14, GY - 230, 4, 70)
	g.fill_rect(tx + 8, GY - 230, 4, 70)
	g.fill_style = Color("#2a2418")
	g.fill_rect(tx - 18, GY - 240, 36, 30)
	g.fill_style = Color("#3a3022")
	g.fill_rect(tx - 18, GY - 240, 36, 5)
	g.fill_style = Color("#1a1410")
	g.begin_path()
	g.move_to(tx - 20, GY - 240)
	g.line_to(tx, GY - 258)
	g.line_to(tx + 20, GY - 240)
	g.close_path()
	g.fill()
	g.fill_style = Color("#0a0a0a")
	g.fill_rect(tx - 12, GY - 232, 24, 8)
	g.fill_style = _rgba(255, 200, 120, 0.55)
	g.fill_rect(tx - 11, GY - 231, 22, 6)
	g.fill_style = Color("#181410")
	g.fill_rect(tx - 0.5, GY - 268, 1.5, 12)
	g.fill_style = Color("#cc1818")
	g.begin_path()
	g.arc(tx + 0.5, GY - 268, 1.5, 0, TAU)
	g.fill()
	g.stroke_style = Color("#181410")
	g.line_width = 1.5
	for seg: Array in [[-12, -220, 12, -180], [12, -220, -12, -180], [-12, -200, 12, -200]]:
		g.begin_path()
		g.move_to(tx + float(seg[0]), GY + float(seg[1]))
		g.line_to(tx + float(seg[2]), GY + float(seg[3]))
		g.stroke()
	g.fill_style = Color("#1a1814")
	g.fill_rect(tx + 16, GY - 226, 6, 8)
	g.fill_style = Color("#fff5c4")
	g.fill_rect(tx + 18, GY - 225, 4, 6)
	g.stroke_style = _rgba(220, 220, 210, 0.5)
	g.line_width = 2
	g.save()
	g.translate(50, GY - 100)
	g.begin_path()
	for i in 10:
		var ang := -PI / 2 + i * PI / 5
		var rr := 14.0 if i % 2 == 0 else 6.0
		if i == 0:
			g.move_to(cos(ang) * rr, sin(ang) * rr)
		else:
			g.line_to(cos(ang) * rr, sin(ang) * rr)
	g.close_path()
	g.stroke()
	g.restore()
	g.fill_style = Color("#15120e")
	g.fill_rect(14, GY - 135, 126, 26)
	g.stroke_style = Color("#467822")
	g.line_width = 1
	g.stroke_rect(14, GY - 135, 126, 26)
	g.fill_style = Color("#3a3022")
	for rv: Vector2 in [Vector2(20, -130), Vector2(134, -130), Vector2(20, -113), Vector2(134, -113)]:
		g.begin_path()
		g.arc(rv.x, GY + rv.y, 1.5, 0, TAU)
		g.fill()
	if stage >= 1:
		g.stroke_style = _rgba(8, 6, 4, 0.85)
		g.line_width = 1.2
		var cracks := [
			[Vector2(WX - 6, GY - 150), Vector2(WX - 18, GY - 128), Vector2(WX - 12, GY - 110), Vector2(WX - 26, GY - 92)],
			[Vector2(60, GY - 40), Vector2(72, GY - 56), Vector2(66, GY - 70), Vector2(80, GY - 84)],
			[Vector2(WX - 30, GY - 20), Vector2(WX - 44, GY - 34), Vector2(WX - 38, GY - 52)],
		]
		for ci in (3 if stage >= 2 else 2):
			var pts: Array = cracks[ci]
			g.begin_path()
			g.move_to(pts[0].x, pts[0].y)
			for p: Vector2 in pts.slice(1):
				g.line_to(p.x, p.y)
			g.stroke()
	if stage >= 2:
		g.fill_style = Color("#0c0a08")
		for c: Array in [[WX - 20, GY - 162, 18, 12], [40, GY - 164, 14, 10]]:
			var x: float = c[0]
			var y: float = c[1]
			var w: float = c[2]
			var h: float = c[3]
			g.begin_path()
			g.move_to(x, y)
			g.line_to(x + w, y)
			g.line_to(x + w - 4, y + h)
			g.line_to(x + 3, y + h - 3)
			g.close_path()
			g.fill()
		g.fill_style = Color("#2a2520")
		for i in 7:
			g.fill_rect(WX - 4 + (i * 9) % 30, GY - 3 - (i % 3) * 2, 4 + (i % 2) * 3, 3)


## dBase: the wall in world space (view = world -> canvas item).
static func d_base(ci: CanvasItem, view: Transform2D, hp: float, mhp: float, now: float) -> void:
	var pct := clampf(hp / maxf(1.0, mhp), 0.0, 1.0)
	LivePaint.blit(ci, frame(stage_of(pct)), view)
	ci.draw_set_transform_matrix(view)
	var GY := float(World.GY)
	var WX := float(World.WX)
	var f := Style.bold()
	ci.draw_string(f, Vector2(50 - 6, GY - 95), "Ω", HORIZONTAL_ALIGNMENT_CENTER, 12, 14, _rgba(220, 220, 210, 0.40))
	ci.draw_string(f, Vector2(20, GY - 115), "✦ FORT OMEGA ✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, C.acc)
	if pct < 0.25:
		for i in 2:
			var fp := Vector2(WX - 30, GY - 160) if i == 0 else Vector2(52, GY - 162)
			var fl := 0.75 + 0.25 * sin(now / 70 + i * 2.1) * sin(now / 37 + i)
			Fx.glow(ci, fp, 34, [[0.0, Color(1, 140 / 255.0, 40 / 255.0, 0.35)], [1.0, Color(1, 80 / 255.0, 0, 0)]], Color(1, 1, 1, fl))
			_tongue(ci, fp, 7, 20 * fl, Color(1, (120 + roundf(60 * fl)) / 255.0, 30 / 255.0, 0.9))
			_tongue(ci, fp, 3, 9 * fl, Color(1, 230 / 255.0, 140 / 255.0, 0.85))
			for k in 3:
				var t := fmod(now / 1600.0 + k / 3.0 + i * 0.37, 1.0)
				ci.draw_circle(Vector2(fp.x + sin(t * 5 + k) * 6 + t * 10, fp.y - 22 - t * 60), 6 + t * 12, Color(40 / 255.0, 36 / 255.0, 32 / 255.0, 0.35 * (1 - t)))
	var bw := WX + 12
	var hp_pct := hp / maxf(1.0, mhp)
	ci.draw_rect(Rect2(0, GY - 195, bw, 5), Color("#1a1a1a"))
	ci.draw_rect(Rect2(0, GY - 195, bw * maxf(0.0, hp_pct), 5), C.acc if hp_pct > 0.6 else C.wrn if hp_pct > 0.3 else C.dng)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _tongue(ci: CanvasItem, b: Vector2, w: float, h: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 7:
		var t := i / 6.0
		pts.append(Vector2(lerpf(b.x - w, b.x + w, t), b.y - h * sin(t * PI) * (1.0 - 0.15 * absf(t - 0.5))))
	ci.draw_colored_polygon(pts, col)
