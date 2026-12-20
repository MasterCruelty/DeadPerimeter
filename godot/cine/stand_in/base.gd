class_name CineBase
## STAND-IN for the cinematics until the siege stage lands its port:
## Fort Omega's wall, src/render/base.js dBase (same name and inputs in
## snake_case). The wall is baked once into a texture, its damage stage
## (cracks, missing chunks) another; the fires and the HP bar are drawn
## every frame.

const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)


# Fort Omega — the player's fortified position. Designed to read as
# a hand-built military strongpoint: stacked sandbag base, brick/
# concrete wall body, concertina-wire-topped parapet, a corner
# watchtower with a swinging searchlight, mounted floodlights, a
# reinforced gate panel, and weathering/battle damage.
static func d_base(ctx: Canvas2D, hp: float, mhp: float, now: float = 0.0) -> void:
	ctx.baked("base|wall", Rect2(-24.0, GY - 272.0, 300.0, 272.0 + CH - GY), _wall)
	# ── Progressive battle damage: the wall visibly cracks below 70 %,
	# loses chunks below 45 % and burns below 25 %. Positions are fixed
	# so the damage reads as persistent, not as flicker.
	var dmg_pct: float = maxf(0.0, minf(1.0, hp / (mhp if mhp != 0.0 else 1.0)))
	var tier := 0 if dmg_pct >= 0.7 else 1 if dmg_pct >= 0.45 else 2
	if tier > 0:
		ctx.group("base|damage|%d" % tier, func(g: Canvas2D) -> void: _damage(g, 0.69 if tier == 1 else 0.44))
	if dmg_pct < 0.25:
		# Fires on the rampart with flickering glow + smoke
		var _t10: Array = [[WX - 30.0, GY - 160.0], [52.0, GY - 162.0]]
		for i_i: int in len(_t10):
			var i: float = i_i
			var fx: Variant = _t10[i_i][0]
			var fy: Variant = _t10[i_i][1]
			var fl: float = 0.75 + ((0.25 * sin((now / 70.0) + (i * 2.1))) * sin((now / 37.0) + i))
			var glow: VecCanvas.Grad = ctx.radial_gradient(fx, fy, 2.0, fx, fy, 34.0)
			glow.add_stop(0.0, Canvas2D.rgba(255, 140, 40, 0.35 * fl))
			glow.add_stop(1.0, Canvas2D.rgba(255, 80, 0, 0))
			ctx.fill_style = glow
			ctx.begin_path()
			ctx.arc(fx, fy, 34.0, 0.0, PI * 2.0)
			ctx.fill()
			ctx.fill_style = Canvas2D.rgba(255, 120.0 + roundf(60.0 * fl), 30, 0.9)
			ctx.begin_path()
			ctx.move_to(fx - 7.0, fy)
			ctx.quad_to(fx - 4.0, fy - (14.0 * fl), fx, fy - (20.0 * fl))
			ctx.quad_to(fx + 4.0, fy - (12.0 * fl), fx + 7.0, fy)
			ctx.close_path()
			ctx.fill()
			ctx.fill_style = Canvas2D.rgba(255, 230, 140, 0.85)
			ctx.begin_path()
			ctx.move_to(fx - 3.0, fy)
			ctx.quad_to(fx, fy - (9.0 * fl), fx + 3.0, fy)
			ctx.close_path()
			ctx.fill()
			var k: float = 0.0
			while k < 3.0:
				var t: float = fmod(((now / 1600.0) + (k / 3.0)) + (i * 0.37), 1.0)
				ctx.fill_style = Canvas2D.rgba(40, 36, 32, 0.35 * (1.0 - t))
				ctx.begin_path()
				ctx.arc((fx + (sin((t * 5.0) + k) * 6.0)) + (t * 10.0), (fy - 22.0) - (t * 60.0), 6.0 + (t * 12.0), 0.0, PI * 2.0)
				ctx.fill()
				k += 1.0
	# ── HP bar on top of the parapet
	var bw: float = WX + 12.0
	var pct: float = hp / mhp
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(0.0, GY - 195.0, bw, 5.0)
	ctx.fill_style = (C.acc if pct > 0.6 else (C.wrn if pct > 0.3 else C.dng))
	ctx.fill_rect(0.0, GY - 195.0, bw * pct, 5.0)



static func _wall(ctx: Canvas2D) -> void:
	# ── Wall body (back fill — the interior of the fort beyond
	# the rampart, mostly hidden but provides depth)
	var g: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, WX, 0.0)
	g.add_stop(0.0, Color("#141210"))
	g.add_stop(1.0, Color("#272219"))
	ctx.fill_style = g
	ctx.fill_rect(0.0, GY - 160.0, WX + 12.0, 160.0 + (CH - GY))
	# ── Brick/panel courses on the visible face of the wall
	var py: float = GY - 150.0
	while py < (GY + 15.0):
		ctx.fill_style = Color("#2d2720")
		ctx.fill_rect(5.0, py, WX, 24.0)
		ctx.stroke_style = Color("#181310")
		ctx.line_width = 1.0
		ctx.stroke_rect(5.0, py, WX, 24.0)
		# Half-brick offset on alternate courses
		var odd_course: float = (int((py - (GY - 150.0)) / 32.0) & int(1.0))
		ctx.stroke_style = Color("#1a1612")
		ctx.line_width = 0.5
		var bx: float = (5.0 if odd_course else 17.0)
		while bx < WX:
			ctx.begin_path()
			ctx.move_to(bx, py)
			ctx.line_to(bx, py + 24.0)
			ctx.stroke()
			bx += 24.0
		py += 32.0
	# ── Battle damage: scorch streaks dripping from the parapet
	ctx.fill_style = Canvas2D.rgba(20, 15, 10, 0.45)
	var _t1: Array = [22.0, 58.0, 96.0, 132.0]
	for _t0_i: int in len(_t1):
		var sx: Variant = _t1[_t0_i]
		ctx.begin_path()
		ctx.move_to(sx - 4.0, GY - 158.0)
		ctx.line_to(sx - 2.0, GY - 80.0)
		ctx.line_to(sx + 4.0, GY - 60.0)
		ctx.line_to(sx + 2.0, GY - 100.0)
		ctx.line_to(sx + 6.0, GY - 158.0)
		ctx.close_path()
		ctx.fill()
	# ── Loopholes (firing slits) in the lower wall — 4 horizontal slots
	ctx.fill_style = Color("#0a0806")
	var _t3: Array = [38.0, 70.0, 102.0, 134.0]
	for _t2_i: int in len(_t3):
		var sx: Variant = _t3[_t2_i]
		ctx.fill_rect(sx, GY - 78.0, 14.0, 5.0)
		ctx.fill_style = Color("#1a1612")
		ctx.fill_rect(sx, GY - 75.0, 14.0, 1.0)
		ctx.fill_style = Color("#0a0806")
	# ── Reinforced gate panel near the center
	var gx: float = (WX / 2.0) + 30.0
	var gy: float = GY - 90.0
	ctx.fill_style = Color("#1a1814")
	ctx.fill_rect(gx, gy, 38.0, 90.0)
	# Vertical metal bars on the gate
	ctx.fill_style = Color("#2a2620")
	var bx: float = gx + 3.0
	while bx < (gx + 38.0):
		ctx.fill_rect(bx, gy + 2.0, 4.0, 86.0)
		bx += 7.0
	# Cross-brace
	ctx.fill_style = Color("#3a342a")
	ctx.fill_rect(gx, gy + 26.0, 38.0, 3.0)
	ctx.fill_rect(gx, gy + 56.0, 38.0, 3.0)
	# Hinges
	ctx.fill_style = Color("#5a4030")
	ctx.fill_rect(gx - 2.0, gy + 6.0, 4.0, 6.0)
	ctx.fill_rect(gx - 2.0, gy + 72.0, 4.0, 6.0)
	# Padlock
	ctx.fill_style = Color("#d4af37")
	ctx.fill_rect(gx + 16.0, gy + 40.0, 6.0, 8.0)
	ctx.begin_path()
	ctx.arc(gx + 19.0, gy + 38.0, 3.0, PI, 0.0)
	ctx.stroke()
	# ── Sandbag base course at ground level (wider than before, two
	# staggered rows)
	ctx.fill_style = Color("#5a4828")
	var sx: float = -8.0
	while sx < (WX + 100.0):
		ctx.begin_path()
		ctx.ellipse(sx, GY + 4.0, 12.0, 7.0, 0.0, 0.0, PI * 2.0)
		ctx.fill()
		sx += 22.0
	ctx.fill_style = Color("#705836")
	sx = 0.0
	while sx < (WX + 100.0):
		ctx.begin_path()
		ctx.ellipse(sx + 11.0, GY + 12.0, 12.0, 7.0, 0.1, 0.0, PI * 2.0)
		ctx.fill()
		sx += 22.0
	# Sandbag top stripes (highlight)
	ctx.fill_style = Color("#8a6c44")
	sx = -8.0
	while sx < (WX + 100.0):
		ctx.fill_rect(sx - 7.0, GY + 1.0, 14.0, 2.0)
		sx += 22.0
	ctx.stroke_style = Color("#3a2c18")
	ctx.line_width = 0.6
	sx = -8.0
	while sx < (WX + 100.0):
		ctx.begin_path()
		ctx.move_to(sx - 6.0, GY + 6.0)
		ctx.line_to(sx + 6.0, GY + 6.0)
		ctx.stroke()
		sx += 22.0
	# ── Top beam (the rampart edge)
	ctx.fill_style = Color("#37312a")
	ctx.fill_rect(0.0, GY - 160.0, WX + 12.0, 8.0)
	ctx.fill_style = Color("#1a1714")
	ctx.fill_rect(0.0, GY - 153.0, WX + 12.0, 2.0)
	# ── Crenellations (parapet blocks)
	bx = 8.0
	while bx < WX:
		ctx.fill_style = Color("#1e1a15")
		ctx.fill_rect(bx, GY - 175.0, 13.0, 20.0)
		ctx.fill_style = Color("#2a241e")
		ctx.fill_rect(bx, GY - 175.0, 13.0, 4.0)  # top cap
		ctx.fill_style = Color("#0a0806")
		ctx.fill_rect(bx, GY - 158.0, 13.0, 3.0)
		bx += 22.0
	# shadow underneath
	# ── Concertina (razor) wire running along the parapet top
	ctx.stroke_style = Color("#a09e96")
	ctx.line_width = 1.4
	ctx.begin_path()
	var wx: float = 0.0
	while wx <= WX:
		var wy: float = (GY - 182.0) + (sin(wx * 0.18) * 4.0)
		if wx == 0.0:
			ctx.move_to(wx, wy)
		else:
			ctx.line_to(wx, wy)
		wx += 4.0
	ctx.stroke()
	# Barb spurs along the wire (every ~16 px)
	ctx.stroke_style = Color("#c4c0b4")
	ctx.line_width = 1.0
	wx = 6.0
	while wx < WX:
		var wy: float = (GY - 182.0) + (sin(wx * 0.18) * 4.0)
		ctx.begin_path()
		ctx.move_to(wx, wy - 3.0)
		ctx.line_to(wx, wy + 3.0)
		ctx.stroke()
		ctx.begin_path()
		ctx.move_to(wx - 3.0, wy)
		ctx.line_to(wx + 3.0, wy)
		ctx.stroke()
		wx += 16.0
	# ── Bullet holes scattered across the wall
	ctx.stroke_style = Color("#484840")
	ctx.line_width = 1.0
	wx = 5.0
	while wx < WX:
		ctx.begin_path()
		ctx.arc(wx, GY - 160.0, 5.0, 0.0, PI * 2.0)
		ctx.stroke()
		wx += 10.0
	# ── Floodlights mounted on the parapet (3 of them) shining downward
	# toward the killzone outside the wall.
	var li: float = 0.0
	while li < 3.0:
		var lx: float = 30.0 + (li * 50.0)
		var ly: float = GY - 185.0
		# Mount bracket
		ctx.fill_style = Color("#0a0806")
		ctx.fill_rect(lx - 1.0, ly, 2.0, 6.0)
		# Lamp housing (tilted)
		ctx.save()
		ctx.translate(lx, ly)
		ctx.rotate(0.7)
		ctx.fill_style = Color("#3a342a")
		ctx.fill_rect(-5.0, -3.0, 10.0, 6.0)
		ctx.fill_style = Color("#fff5c4")
		ctx.fill_rect(-4.0, -2.0, 8.0, 4.0)
		ctx.restore()
		# Light cone reaching out into the field
		var lgr: VecCanvas.Grad = ctx.linear_gradient(lx + 8.0, ly + 5.0, lx + 100.0, ly + 70.0)
		lgr.add_stop(0.0, Canvas2D.rgba(255, 250, 200, 0.22))
		lgr.add_stop(1.0, Canvas2D.rgba(255, 250, 200, 0))
		ctx.fill_style = lgr
		ctx.begin_path()
		ctx.move_to(lx + 6.0, ly + 3.0)
		ctx.line_to(lx + 10.0, ly + 8.0)
		ctx.line_to(lx + 130.0, ly + 80.0)
		ctx.line_to(lx + 116.0, ly + 60.0)
		ctx.close_path()
		ctx.fill()
		li += 1.0
	# ── Watchtower on the inner-right edge of the wall
	var tx: float = WX - 22.0
	# Vertical wooden posts
	ctx.fill_style = Color("#181410")
	ctx.fill_rect(tx - 14.0, GY - 230.0, 4.0, 70.0)
	ctx.fill_rect(tx + 8.0, GY - 230.0, 4.0, 70.0)
	# Tower cabin
	ctx.fill_style = Color("#2a2418")
	ctx.fill_rect(tx - 18.0, GY - 240.0, 36.0, 30.0)
	ctx.fill_style = Color("#3a3022")
	ctx.fill_rect(tx - 18.0, GY - 240.0, 36.0, 5.0)  # roof rim
	# Roof (pyramid)
	ctx.fill_style = Color("#1a1410")
	ctx.begin_path()
	ctx.move_to(tx - 20.0, GY - 240.0)
	ctx.line_to(tx, GY - 258.0)
	ctx.line_to(tx + 20.0, GY - 240.0)
	ctx.close_path()
	ctx.fill()
	# Window slit on the cabin (lit from inside)
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(tx - 12.0, GY - 232.0, 24.0, 8.0)
	ctx.fill_style = Canvas2D.rgba(255, 200, 120, 0.55)
	ctx.fill_rect(tx - 11.0, GY - 231.0, 22.0, 6.0)
	# Antenna on top
	ctx.fill_style = Color("#181410")
	ctx.fill_rect(tx - 0.5, GY - 268.0, 1.5, 12.0)
	# Red blinker
	ctx.fill_style = Color("#cc1818")
	ctx.begin_path()
	ctx.arc(tx + 0.5, GY - 268.0, 1.5, 0.0, PI * 2.0)
	ctx.fill()
	# Cross-braces between the posts
	ctx.stroke_style = Color("#181410")
	ctx.line_width = 1.5
	ctx.begin_path()
	ctx.move_to(tx - 12.0, GY - 220.0)
	ctx.line_to(tx + 12.0, GY - 180.0)
	ctx.stroke()
	ctx.begin_path()
	ctx.move_to(tx + 12.0, GY - 220.0)
	ctx.line_to(tx - 12.0, GY - 180.0)
	ctx.stroke()
	ctx.begin_path()
	ctx.move_to(tx - 12.0, GY - 200.0)
	ctx.line_to(tx + 12.0, GY - 200.0)
	ctx.stroke()
	# Searchlight on the tower side
	ctx.fill_style = Color("#1a1814")
	ctx.fill_rect(tx + 16.0, GY - 226.0, 6.0, 8.0)
	ctx.fill_style = Color("#fff5c4")
	ctx.fill_rect(tx + 18.0, GY - 225.0, 4.0, 6.0)
	# ── Faded unit insignia: a white outlined star + "Ω" symbol
	ctx.stroke_style = Canvas2D.rgba(220, 220, 210, 0.5)
	ctx.line_width = 2.0
	var ins_x: float = 50.0
	var ins_y: float = GY - 100.0
	ctx.save()
	ctx.translate(ins_x, ins_y)
	ctx.begin_path()
	var i: float = 0.0
	while i < 10.0:
		var ang: float = (-PI / 2.0) + ((i * PI) / 5.0)
		var rr: float = (14.0 if (fmod(i, 2.0)) == 0.0 else 6.0)
		var px: float = cos(ang) * rr
		py = sin(ang) * rr
		if i == 0.0:
			ctx.move_to(px, py)
		else:
			ctx.line_to(px, py)
		i += 1.0
	ctx.close_path()
	ctx.stroke()
	ctx.fill_style = Canvas2D.rgba(220, 220, 210, 0.40)
	ctx.font = "bold 14px monospace"
	ctx.text_align = "center"
	ctx.fill_text("Ω", 0.0, 5.0)
	ctx.text_align = "left"
	ctx.restore()
	# ── "FORT OMEGA" name plaque, with rivets at the corners
	ctx.fill_style = Color("#15120e")
	ctx.fill_rect(14.0, GY - 135.0, 126.0, 26.0)
	ctx.stroke_style = Color("#467822")
	ctx.line_width = 1.0
	ctx.stroke_rect(14.0, GY - 135.0, 126.0, 26.0)
	# Rivets
	ctx.fill_style = Color("#3a3022")
	ctx.begin_path()
	ctx.arc(20.0, GY - 130.0, 1.5, 0.0, PI * 2.0)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(134.0, GY - 130.0, 1.5, 0.0, PI * 2.0)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(20.0, GY - 113.0, 1.5, 0.0, PI * 2.0)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(134.0, GY - 113.0, 1.5, 0.0, PI * 2.0)
	ctx.fill()
	ctx.fill_style = C.acc
	ctx.font = "bold 11px monospace"
	ctx.fill_text("✦ FORT OMEGA ✦", 20.0, GY - 115.0)


static func _damage(ctx: Canvas2D, dmg_pct: float) -> void:
	if dmg_pct < 0.7:
		ctx.stroke_style = Canvas2D.rgba(8, 6, 4, 0.85)
		ctx.line_width = 1.2
		var cracks: Array = [[[WX - 6.0, GY - 150.0], [WX - 18.0, GY - 128.0], [WX - 12.0, GY - 110.0], [WX - 26.0, GY - 92.0]], [[60.0, GY - 40.0], [72.0, GY - 56.0], [66.0, GY - 70.0], [80.0, GY - 84.0]], [[WX - 30.0, GY - 20.0], [WX - 44.0, GY - 34.0], [WX - 38.0, GY - 52.0]]]
		var _t5: Array = Js.slice(cracks, 0.0, (3.0 if dmg_pct < 0.45 else 2.0))
		for _t4_i: int in len(_t5):
			var pts: Variant = _t5[_t4_i]
			ctx.begin_path()
			ctx.move_to(pts[0][0], pts[0][1])
			var _t7: Array = Js.slice(pts, 1.0)
			for _t6_i: int in len(_t7):
				var x: Variant = _t7[_t6_i][0]
				var y: Variant = _t7[_t6_i][1]
				ctx.line_to(x, y)
			ctx.stroke()
	if dmg_pct < 0.45:
		# Blown-out chunks of the parapet
		ctx.fill_style = Color("#0c0a08")
		var _t9: Array = [[WX - 20.0, GY - 162.0, 18.0, 12.0], [40.0, GY - 164.0, 14.0, 10.0]]
		for _t8_i: int in len(_t9):
			var x: Variant = _t9[_t8_i][0]
			var y: Variant = _t9[_t8_i][1]
			var w: Variant = _t9[_t8_i][2]
			var h: Variant = _t9[_t8_i][3]
			ctx.begin_path()
			ctx.move_to(x, y)
			ctx.line_to(x + w, y)
			ctx.line_to((x + w) - 4.0, y + h)
			ctx.line_to(x + 3.0, (y + h) - 3.0)
			ctx.close_path()
			ctx.fill()
		# Rubble at the foot of the wall
		ctx.fill_style = Color("#2a2520")
		var i := 0.0
		while i < 7.0:
			var rx: float = (WX - 4.0) + (fmod(i * 9.0, 30.0))
			var ry: float = (GY - 3.0) - ((fmod(i, 3.0)) * 2.0)
			ctx.fill_rect(rx, ry, 4.0 + ((fmod(i, 2.0)) * 3.0), 3.0)
			i += 1.0

