class_name CineIntroCity
## The intro's first five shots: a cafe at 03:17 when the alert comes and
## something walks up to the glass, a wet street with somebody under a
## failing lamp, the first bite, a mother and child running, the street
## falling apart. t = 0..1 through the shot, ms = since it began.

const CW := float(World.CW)
const CH := float(World.CH)
const COLD := Vector3(0.55, 0.72, 1.0)
const LAMP := Vector3(1.0, 0.74, 0.42)
const FIRE := Lighting.FIRE


# ── 1.1 The cafe ───────────────────────────────────────────────────

const TABLE_Y := 416.0
## Two hands on the window.
const GLASS_AT := 3000.0


static func _cafe_out(p: Scenery.Pen) -> void:
	CineSets.sky(p, Rect2(-60, 20, 1040, 400), [Color("#0a1122"), Color("#16203a"), Color("#33304a")])
	CineSets.living_row(p, 8, -60, 980, 372, CineSets.pal(Color("#1d2740"), Color("#141c30"), Color(0.6, 0.7, 1, 0.12), 0.5, 1), 60, 120, 120, 280, 20)
	p.rect(-60, 370, 1040, 60, Color("#14161f"))
	# Out of focus: every lamp of the street is a disc.
	var r := Skyline.rng(4)
	for i in 46:
		var x := -40 + r.randf() * 1000
		var y := 200 + r.randf() * 190
		var a := 12 + r.randf() * 20
		var col: Color = [Color(1.0, 0.70, 0.32), Color(1.0, 0.52, 0.24), Color(0.55, 0.75, 1.0), Color(1.0, 0.24, 0.18), Color(1.0, 0.86, 0.6)][r.randi() % 5]
		p.circ(x, y, a, Color(col, 0.13))
		p.ring(x, y, a - 0.6, 1.2, Color(col, 0.17))
	p.vgrad(-60, 330, 1040, 80, Color(1.0, 0.6, 0.3, 0.0), Color(1.0, 0.6, 0.3, 0.16))


static func _cafe_room(p: Scenery.Pen) -> void:
	var wood := Color("#4a2f1f")
	# Ceiling, wall to the right with the counter's shelves, window posts.
	p.rect(-40, -10, 980, 72, Color("#1b1210"))
	p.vgrad(-40, 52, 980, 12, Color("#3a251a"), Color("#20140f"))
	p.surf(Scenery.WALLPAPER, 662, 62, 290, 270, Color("#5c4334"), Vector2(20, 0))
	p.hgrad(662, 62, 90, 270, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
	p.surf(Scenery.PLANKS, 662, 300, 290, 130, wood)
	for x: float in [-30.0, 214.0, 446.0, 654.0]:
		p.rect(x - 1, 58, 15, 330, INK)
		p.surf(Scenery.PLANKS, x, 58, 13, 330, wood * Color(0.8, 0.8, 0.8), Vector2(x, 0))
		p.rect(x, 58, 1.2, 330, Color(0.75, 0.8, 1.0, 0.30))
	p.rect(-40, 150, 700, 5, INK)
	p.rect(-40, 151, 700, 3, wood)
	p.surf(Scenery.PLANKS, -40, 372, 700, 60, wood, Vector2(60, 0))
	p.rect(-40, 368, 700, 6, Color("#6b4730"))
	p.rect(-40, 368, 700, 1.2, Color(1, 0.86, 0.66, 0.4))
	# The day's letters on the glass, seen from behind.
	p.save()
	p.at(552, 132, -1, 1)
	p.text(0, 0, "CAFFÈ  24H" if Settings.lang == "it" else "CAFE  24H", 26, Color(0.96, 0.78, 0.44, 0.40), 0, true, 1.1)
	p.restore()
	# Shelves with bottles and cups.
	var r := Skyline.rng(12)
	for y: float in [226.0, 278.0]:
		p.rect(690, y, 240, 5, INK)
		p.rect(690, y, 240, 3.4, wood * Color(1.2, 1.2, 1.2))
		var x := 696.0
		while x < 920:
			var h := 12 + r.randf() * 22
			var w := 7 + r.randf() * 7
			var col: Color = [Color("#7a3a22"), Color("#31564a"), Color("#8c7a52"), Color("#38465e"), Color("#a9a18e")][r.randi() % 5]
			p.rect(x - 0.8, y - h - 0.8, w + 1.6, h + 0.8, INK)
			p.rect(x, y - h, w, h, col)
			p.rect(x + 1, y - h, 1.4, h, Color(1, 1, 1, 0.28))
			if h > 24:
				p.rect(x + w * 0.3, y - h - 7, w * 0.4, 7, col * Color(0.8, 0.8, 0.8))
			x += w + 3 + r.randf() * 8
	# Television set on its arm.
	p.rect(748, 84, 142, 92, INK)
	p.rect(752, 88, 134, 84, Color("#191a1e"))
	p.vgrad(760, 95, 118, 70, Color("#5a2020"), Color("#2a0c10"))


const INK := Color(0.030, 0.026, 0.028)


static func _cafe_table(p: Scenery.Pen) -> void:
	var y := TABLE_Y
	p.surf(Scenery.PLANKS, -80, y, 1060, 150, Color("#6e452b"), Vector2(0, 40))
	p.rect(-80, y - 5, 1060, 7, Color("#8a5a38"))
	p.rect(-80, y - 5, 1060, 1.4, Color(1, 0.88, 0.68, 0.55))
	p.rect(-80, y + 2, 1060, 3, Color(0, 0, 0, 0.5))
	p.vgrad(-80, y + 20, 1060, 130, Color(0, 0, 0, 0), Color(0, 0, 0, 0.72))
	# Mug on a saucer, a spoon, the ring it left.
	p.ring(520, y + 62, 24, 1.6, Color(0.12, 0.06, 0.03, 0.3))
	p.glow(612, y + 42, 76, 13, Color(0, 0, 0, 0.75), false)
	p.ell(610, y + 38, 58, 11, INK)
	p.ell(610, y + 36, 56, 10, Color("#d9d2c2"))
	p.ell(610, y + 35, 40, 6, Color("#b5ac9b"))
	p.line(664, y + 42, 726, y + 50, 3.4, INK)
	p.line(664, y + 42, 724, y + 49.6, 2.0, Color("#aeb2b6"))
	p.ell(660, y + 41, 9, 3.6, Color("#aeb2b6"), 0.1)
	p.path(PackedVector2Array([Vector2(638, y - 16), Vector2(656, y - 18), Vector2(664, y - 6), Vector2(658, y + 10), Vector2(640, y + 14)]), 11, INK)
	p.path(PackedVector2Array([Vector2(638, y - 16), Vector2(656, y - 18), Vector2(664, y - 6), Vector2(658, y + 10), Vector2(640, y + 14)]), 7.4, Color("#cfc7b5"))
	p.poly(PackedVector2Array([Vector2(576, y - 29), Vector2(644, y - 29), Vector2(640, y + 24), Vector2(630, y + 35), Vector2(590, y + 35), Vector2(580, y + 24)]), INK)
	p.hgrad(579, y - 27, 24, 56, Color("#a59b89"), Color("#e8e1d0"))
	p.hgrad(603, y - 27, 38, 56, Color("#e8e1d0"), Color("#8f8574"))
	p.poly(PackedVector2Array([Vector2(582, y + 26), Vector2(638, y + 26), Vector2(630, y + 33), Vector2(590, y + 33)]), Color("#a89e8c"))
	p.ell(610, y - 28, 34, 6.4, INK)
	p.ell(610, y - 28, 32, 5.2, Color("#efe9da"))
	p.ell(610, y - 27.2, 28.6, 3.8, Color("#2a150b"))
	p.ell(602, y - 28, 10, 1.4, Color(1, 0.8, 0.55, 0.4))
	# The morning paper, folded.
	p.save()
	p.at(800, y + 52, 1, 1, -0.10)
	p.glow(0, 4, 120, 32, Color(0, 0, 0, 0.7), false)
	p.poly(PackedVector2Array([Vector2(-92, -26), Vector2(94, -30), Vector2(104, 30), Vector2(-98, 34)]), Color("#cfc8b2"))
	p.poly(PackedVector2Array([Vector2(-92, -26), Vector2(94, -30), Vector2(95, -26), Vector2(-92, -22)]), Color("#a29a84"))
	p.text(0, -10, "NEW HAVEN HERALD", 12, Color("#221d18"))
	p.rect(-84, -5, 170, 0.9, Color("#221d18"))
	p.text(-84, 11, I18n.t("QUARANTINE"), 15, Color("#1a1512"), -1)
	p.text(-84, 26, I18n.t("EXTENDED"), 15, Color("#1a1512"), -1)
	p.rect(28, 0, 60, 27, Color("#7c7564"))
	p.rect(32, 10, 14, 17, Color("#3a352c"))
	p.rect(50, 5, 16, 22, Color("#48423a"))
	p.rect(70, 13, 12, 14, Color("#3a352c"))
	p.restore()


## A phone held upright, its screen towards -x.
static func _phone(ci: CanvasItem, hand: Transform2D, col: Color) -> void:
	var f := SpriteCache.frame("cine|phone", Rect2(-6, -13, 12, 20), func(g: VecCanvas) -> void:
		Props.part(g, Props._pts([-1.9, -11, 1.5, -11.4, 2.3, 4.6, -1.1, 5]), Color("#24262c"), 4.0, 0.55)
		Props.dot(g, 0.6, -9.2, 0.6, Color("#5a6068"))
		Props.dot(g, 0.8, -7.4, 0.6, Color("#5a6068")), 3.0, true)
	LivePaint.blit(ci, f, hand)
	ci.draw_set_transform_matrix(hand)
	ci.draw_line(Vector2(-2.0, -10.4), Vector2(-1.2, 4.4), col, 0.8)
	Fx.glow(ci, Vector2(-5, -3), 15, [[0.0, Color(col, 0.55)], [1.0, Color(col, 0.0)]])


static func cafe(st: CineStage, t: float, ms: float, now: float) -> void:
	st.camera(Vector2(lerpf(452, 402, CineAir.ease(t)), lerpf(264, 262, CineAir.ease(t))), lerpf(1.03, 1.14, CineAir.ease(t)))
	st.handheld(now, 0.7)
	st.jolt(ms - GLASS_AT, 7.0, 380.0)
	# The alert: the phone goes red, he understands, sirens pass outside.
	var alert := ms > 1500.0
	var since := ms - 1500.0
	var blink := (0.55 + 0.45 * sin(since / 88.0)) if alert else 0.0
	st.plate("cafe|out|", Rect2(-60, 20, 1040, 420), _cafe_out, 0.35, 0.7)
	var strobe := CineVehicles.strobe_state(now) if ms > 2100.0 else Vector2.ZERO
	var sx := lerpf(-300, 1200, (ms - 2100.0) / 1700.0)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		# People going by behind the glass; at the end they run.
		for i in 5:
			var run := ms > 1900.0 and i > 1
			var x := fposmod(CineAir.rnd(i, 3) * 900.0 + now * 0.02 * (1.0 if i % 2 else -1.0), 900.0)
			if run:
				x = 980.0 - (ms - 1900.0) * (0.42 + 0.12 * CineAir.rnd(i, 1)) - i * 50.0
			var by := absf(sin(now / (90.0 if run else 210.0) + i)) * (7.0 if run else 2.5)
			for l: Array in [[0.0, 306.0, 11.0, 14.0], [0.0, 346.0, 19.0, 34.0], [-7.0, 384.0, 8.0, 26.0], [7.0, 384.0, 8.0, 26.0]]:
				ci.draw_texture_rect(Scenery.soft(), Rect2(x + float(l[0]) - float(l[2]) * 1.4, float(l[1]) - by - float(l[3]) * 1.4, float(l[2]) * 2.8, float(l[3]) * 2.8), false, Color(0.02, 0.02, 0.04, 0.95))
		# A car's lights sliding past, then the sirens.
		var cx := 1100.0 - fposmod(now * 0.30, 1900.0)
		Scenery.light(ci, Vector2(cx, 352), 90, 60, Color(1.0, 0.85, 0.6, 0.55))
		Scenery.light(ci, Vector2(sx, 330), 260, 200, Color(1.0, 0.12, 0.08, 0.95 * strobe.x))
		Scenery.light(ci, Vector2(sx + 60, 330), 260, 200, Color(0.15, 0.32, 1.0, 0.95 * strobe.y))
		# Rain running down the panes.
		CineAir.rain(ci, now, 60, 0.12, Color(0.7, 0.8, 1.0), 0.20, 0.7)
		for i in 26:
			var x2 := CineAir.rnd(i, 1) * 940.0 - 20.0
			var y2 := 60.0 + fposmod(CineAir.rnd(i, 2) * 320.0 + now * 0.012 * (0.4 + CineAir.rnd(i, 4)), 320.0)
			var l2 := 10.0 + 30.0 * CineAir.rnd(i, 5)
			ci.draw_line(Vector2(x2, y2 - l2), Vector2(x2 + sin(y2 * 0.1), y2), Color(0.16, 0.19, 0.25, 0.10), 1.2)
			ci.draw_circle(Vector2(x2, y2), 1.7, Color(0.42, 0.48, 0.60, 0.35)), 0.6)
	# One of those outside comes straight for the light and hits the pane.
	var came := CineAir.ease((ms - 2100.0) / 900.0)
	var slam := ms - GLASS_AT
	if ms > 2150.0:
		st.act(func(ci: CanvasItem, v: Transform2D) -> void:
			var x := lerpf(730.0, 566.0, came) + (3.0 * sin(slam / 9.0) * maxf(0.0, 1.0 - slam / 240.0) if slam > 0.0 else 0.0)
			CineCast.zombie(ci, v, 9, "walker", x, 498.0, 3.7, 260.0 * (TAU * 0.25 + 0.12 * sin(now / 90.0)) if slam > 0.0 else now, {state = "attack" if slam > 0.0 else "walk", walkPhase = 0.0, facing = -1.0, dist = 164.0 * came} if slam <= 0.0 else {state = "attack", walkPhase = 0.0, facing = -1.0}), 0.62, 3.5)
		st.back(func(ci: CanvasItem, v: Transform2D) -> void:
			ci.draw_set_transform_matrix(v)
			# Wet glass in front of it: it is a shape before it is a face.
			var a := lerpf(0.60, 0.10, came) * CineAir.ease((ms - 2150.0) / 350.0)
			ci.draw_rect(Rect2(452, 60, 240, 320), Color(0.05 * a, 0.06 * a, 0.10 * a, a))
			if slam > 0.0:
				# What its hands leave.
				for i in 3:
					var q := Vector2(500 + i * 19, 226 + (i * 29) % 44)
					ci.draw_line(q, q + Vector2(5, 26 + 10 * minf(1.0, slam / 400.0)), Color(0.34, 0.03, 0.02, 0.7), 5.0 - i, true), 0.66)
	st.plate("cafe|room|" + Settings.lang, Rect2(-40, -10, 980, 442), _cafe_room, 0.8, 1.1)
	var live := ms > 1500.0
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		_tv(ci, now, live)
		for x: float in [120.0, 372.0, 624.0]:
			var sw := sin(now / 1900.0 + x) * 1.5
			ci.draw_line(Vector2(x, 0), Vector2(x + sw, 84), Color(0.03, 0.02, 0.02), 1.6)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x + sw - 6, 82), Vector2(x + sw + 6, 82), Vector2(x + sw + 25, 108), Vector2(x + sw - 25, 108)]), Color(0.10, 0.045, 0.03))
			ci.draw_line(Vector2(x + sw - 6, 82), Vector2(x + sw - 25, 108), Color(0.42, 0.20, 0.10), 1.2)
			ci.draw_rect(Rect2(x + sw - 20, 106, 40, 4), Color(1.0, 0.86, 0.60))
			Scenery.light(ci, Vector2(x + sw, 112), 60, 42, Color(1.0, 0.70, 0.36, 0.75))
			CineAir.beam(ci, Vector2(x + sw, 110), PI / 2.0, 0.5, 300, Color(1.0, 0.70, 0.38, 0.10), 20.0), 0.8)
	var lk := CineCast.look("civilian", 11, "cafe", {headgear = Humanoid.hair_cut(Color("#3a2416"), "short"), hair = Color("#3a2416"), beard = Color("#3a2416"), beardStyle = 1, shirt = Color("#3c4f6e"), sleeve = Color("#3c4f6e"), sleeves = "long",
		torsoDetail = Humanoid._civ_torso(Color("#3c4f6e"), 0), eyewear = null, vest = null, pack = null, nape = false, browShade = false, plaster = false, grime = 0, scarKind = 0, placket = true, collar = true})
	# He reads, freezes, then his head comes up towards the window.
	var up := CineAir.ease((ms - 2250.0) / 620.0)
	var jerk := CineAir.ease((ms - 1500.0) / 200.0)
	var buzz := sin(now / 13.0) * 0.35 * (1.0 if alert and fposmod(since, 640.0) < 300.0 else 0.0)
	var mood := "blink" if (ms > 620.0 and ms < 740.0) or (ms > 1420.0 and ms < 1500.0) else "aim" if up > 0.3 else "calm"
	if ms > GLASS_AT:
		mood = "shout"
	var pc := Color(1.0, 0.25, 0.18).lerp(Color(1.0, 0.7, 0.62), blink) if alert else Color(0.62, 0.80, 1.0)
	var o := {lean = lerpf(0.20, 0.05, up) - 0.05 * jerk * (1.0 - up) - 0.20 * CineAir.ease_out((ms - GLASS_AT) / 170.0), turn = lerpf(0.26, -0.13, up), mood = mood, breath = sin(now / (820.0 if not alert else 330.0)),
		near = Vector2(17.2 - 3.0 * up + buzz, 5.0 + 5.0 * up), near_ang = -1.15 + 0.35 * up, near_hand = "cup",
		far = Vector2(17.0, 15.5), far_hand = "fist", far_ang = 0.2,
		held = func(ci: CanvasItem, h: Transform2D) -> void: _phone(ci, h * Transform2D(1.15, Vector2(1.6, -1.6)), pc)}
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		# The chair he sits on.
		ci.draw_set_transform_matrix(v)
		ci.draw_rect(Rect2(196, 316, 13, 130), Color(0.06, 0.04, 0.035))
		ci.draw_rect(Rect2(199, 318, 6, 130), Color(0.30, 0.18, 0.11))
		ci.draw_rect(Rect2(188, 312, 60, 12), Color(0.06, 0.04, 0.035))
		ci.draw_rect(Rect2(190, 314, 56, 7), Color(0.36, 0.22, 0.13))
		CineCast.puppet(ci, CineCast.at(v, 262, 438.0 - 7.0 * up, 6.0), lk, o), 1.0, 5.5)
	st.plate("cafe|table|" + Settings.lang, Rect2(-80, 380, 1060, 190), _cafe_table, 1.12, 1.15)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for i in 5:
			var s := fposmod(now / 2600.0 + i / 5.0, 1.0)
			var q := Vector2(606 + i * 3 + sin(now / 700.0 + i * 2.0 + s * 5.0) * (3.0 + 9.0 * s), TABLE_Y - 30.0 - s * 92.0)
			var a := 0.16 * minf(1.0, s * 5.0) * (1.0 - s)
			ci.draw_texture_rect(Scenery.soft(), Rect2(q.x - 7 - 15 * s, q.y - 17, 14 + 30 * s, 34), false, Color(0.9 * a, 0.85 * a, 0.8 * a, a * 0.5)), 1.12)
	if alert and since < 1150.0:
		_alert_card(st, since)
	st.grade({ambient = 0.50, tint = Vector3(0.84, 0.76, 0.86), moon = 0.0, scatter = 0.34, vignette = 0.62, bloom = 0.8, sat = 1.02})
	for x: float in [120.0, 372.0, 624.0]:
		st.light(Vector2(x, 122), 310, 0.85 + 0.02 * sin(now / 70.0 + x), LAMP, 0.8)
	st.light(Vector2(820, 132), 150, 0.55, Vector3(1.0, 0.4, 0.34) if live else COLD, 0.8)
	# The phone lights his face.
	var pl := Vector3(pc.r, pc.g * 0.8, pc.b * 0.8) if alert else COLD
	st.light(Vector2(396 - 14 * up, 322 + 24 * up), 210, 0.95 + 0.5 * blink, pl)
	st.light(Vector2(sx, 330), 420, 0.9 * strobe.x, Vector3(1.0, 0.18, 0.12), 0.35)
	st.light(Vector2(sx + 60, 330), 420, 0.9 * strobe.y, Vector3(0.2, 0.4, 1.0), 0.35)


## What the television shows: a newsreader at her desk; then the red
## banner and pictures from the street.
static func _tv(ci: CanvasItem, now: float, live: bool) -> void:
	var r := Rect2(760, 95, 118, 70)
	var base := Color(0.10, 0.20, 0.36) if not live else Color(0.40, 0.08, 0.08)
	ci.draw_rect(r, base)
	for i in 5:
		ci.draw_rect(Rect2(764 + i * 23, 100, 19, 34), base * Color(1.5, 1.4, 1.3))
	# Newsreader: shoulders, neck, head, hair, desk.
	var hx := 792.0 + sin(now / 900.0) * 0.8
	ci.draw_colored_polygon(PackedVector2Array([Vector2(774, 152), Vector2(779, 136), Vector2(787, 131), Vector2(798, 131), Vector2(806, 136), Vector2(811, 152)]), Color(0.16, 0.16, 0.24))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(788, 131), Vector2(797, 131), Vector2(792.5, 145)]), Color(0.82, 0.80, 0.78))
	ci.draw_circle(Vector2(hx, 118), 9.6, Color(0.20, 0.11, 0.07))
	ci.draw_circle(Vector2(hx + 0.6, 119.6), 7.0, Color(0.80, 0.58, 0.46))
	ci.draw_rect(Rect2(hx - 2.0, 122.6, 4.6, 0.8 + 1.4 * absf(sin(now / 95.0))), Color(0.40, 0.10, 0.10))
	ci.draw_rect(Rect2(760, 149, 118, 16), Color(0.09, 0.10, 0.14))
	# The picture beside her: the street burning, once it is live.
	ci.draw_rect(Rect2(824, 101, 48, 36), Color(0.03, 0.03, 0.05))
	if live:
		ci.draw_rect(Rect2(826, 103, 44, 32), Color(0.45, 0.16, 0.06))
		Scenery.flames(ci, Vector2(840, 135), 20, 26, now, 0.4)
		Scenery.flames(ci, Vector2(858, 135), 16, 20, now, 1.4)
	else:
		for i in 5:
			ci.draw_rect(Rect2(829 + i * 8, 128 - i * 4, 5, 6 + i * 4), Color(0.35, 0.6, 0.8))
	var on := fposmod(now, 700.0) < 460.0
	ci.draw_rect(Rect2(760, 152, 118, 9), Color(0.86, 0.10, 0.08) if live else Color(0.16, 0.34, 0.60))
	for i in 9:
		var x := 764.0 + fposmod(i * 27.0 - now * 0.03, 122.0)
		ci.draw_rect(Rect2(x, 155, minf(17.0, 876.0 - x), 2.6), Color(0.95, 0.93, 0.9, 0.9 if on or not live else 0.5))
	for i in 18:
		ci.draw_rect(Rect2(760, 95 + i * 4, 118, 1), Color(0, 0, 0, 0.16))
	Scenery.light(ci, Vector2(819, 130), 110, 80, Color(1.0, 0.3, 0.24, 0.22) if live else Color(0.4, 0.6, 1.0, 0.20))


## The message on his screen, next to the phone.
static func _alert_card(st: CineStage, t: float) -> void:
	var g := st.hud
	var k := CineAir.ease_out(t / 260.0, 3.0) * clampf((1150.0 - t) / 200.0, 0.0, 1.0)
	var shake := sin(t / 14.0) * 1.6 * maxf(0.0, 1.0 - fposmod(t, 640.0) / 300.0)
	var p := st.view(1.0) * Vector2(452, 218) + Vector2(shake, 12.0 * (1.0 - k))
	g.save()
	g.global_alpha = k
	g.fill_style = Color(0.05, 0.02, 0.02, 0.88)
	g.fill_rect(p.x, p.y, 178, 66)
	g.fill_style = Color("#d8271c") if fposmod(t, 640.0) < 420.0 else Color("#8c1812")
	g.fill_rect(p.x, p.y, 178, 21)
	g.fill_style = Color(1, 1, 1, 0.16)
	g.fill_rect(p.x, p.y + 65, 178, 1)
	g.stroke_style = Color("#d8271c", 0.8)
	g.line_width = 1.0
	g.begin_path()
	g.move_to(p.x, p.y + 48)
	g.line_to(p.x - 26, p.y + 62)
	g.stroke()
	CineTitles.text(g, I18n.t("CITY ALERT"), p.x + 10, p.y + 15, 11, Color.WHITE, 1.0, "left", 1.2)
	CineTitles.text(g, I18n.t("SHELTER IN"), p.x + 10, p.y + 39, 14, Color("#ffe2da"), 1.0, "left", 0.6)
	CineTitles.text(g, I18n.t("PLACE NOW"), p.x + 10, p.y + 57, 14, Color("#ffe2da"), 1.0, "left", 0.6)
	g.restore()


# ── 1.2 The quiet street ───────────────────────────────────────────

const LAMPS := [92.0, 372.0, 652.0, 932.0, 1212.0]


static func _street(p: Scenery.Pen) -> void:
	var y := 384.0
	var x := -60.0
	var i := 0
	var walls := [Color("#5a3a30"), Color("#4a4640"), Color("#43404c"), Color("#5e4434"), Color("#3e4846"), Color("#56443e")]
	while x < 1320:
		var w: float = [172.0, 138.0, 196.0, 150.0, 164.0, 184.0][i % 6]
		CineSets.shop_front(p, x, w, [252.0, 292.0, 236.0, 306.0, 262.0, 284.0][i % 6], y, walls[i % 6], Scenery.BRICK if i % 3 != 1 else Scenery.PLASTER, [Color(1.0, 0.76, 0.42), Color(1.0, 0.66, 0.34), Color(0.86, 0.90, 1.0)][i % 3], 40 + i, i % 4 != 2)
		x += w + 1
		i += 1
	var refl := []
	for l: float in LAMPS:
		refl.append([l + 22, Color(1.0, 0.66, 0.32), 46.0])
	for q: Array in [[40, Color(1.0, 0.7, 0.4), 60.0], [250, Color(1.0, 0.6, 0.35), 50.0], [780, Color(1.0, 0.7, 0.4), 66.0], [1050, Color(0.6, 0.74, 1.0), 54.0]]:
		refl.append(q)
	CineSets.road(p, -60, 1320, y + 16, 570, refl, 1.0, 9)
	for l: float in LAMPS:
		StreetArt.lamp(p, l, y + 12, 150, 1.05, true)
	# Hydrant, bins, a mailbox.
	p.rect(498, y - 16, 12, 28, INK)
	p.rect(499, y - 15, 10, 26, Color("#7a2620"))
	p.rect(496, y - 5, 16, 5, Color("#7a2620"))
	for bx: float in [206.0, 1000.0]:
		p.rect(bx, y - 26, 24, 38, INK)
		p.surf(Scenery.STEEL, bx + 1, y - 25, 22, 36, Color("#3d4a42"))
		p.rect(bx - 1, y - 29, 26, 5, Color("#2a332e"))
	StreetArt.manhole(p, 560, 470)


static func street(st: CineStage, t: float, ms: float, now: float) -> void:
	# Along the pavement, then in on the man coming home.
	var close := CineAir.ease((ms - 1700.0) / 1300.0)
	st.camera(Vector2(lerpf(400, 800, CineAir.ease(ms / 2700.0)), lerpf(262, 338, close)), lerpf(1.10, 1.95, close))
	st.handheld(now, 0.6)
	# Near the end the power dips, twice, then half the street stays off.
	var pw := 1.0
	if ms > 2500.0:
		var u := ms - 2500.0
		pw = 0.12 if u < 90.0 or (u > 190.0 and u < 300.0) else 0.9 if u < 480.0 else 0.42 + 0.06 * sin(now / 40.0)
	st.far("st")
	st.plate("st|sky", Rect2(-30, -30, 960, 420), func(p: Scenery.Pen) -> void:
		CineSets.sky(p, Rect2(-30, -30, 960, 420), [Color("#060a16"), Color("#0e1830"), Color("#26304c"), Color("#5a4648")])
		CineSets.stars(p, Rect2(-30, -30, 960, 260), 150, 3)
		CineSets.moon(p, 640, 92, 21, Color("#cdd0ca"), Color(0.42, 0.54, 0.88, 0.32)), 0.06, 0.7)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.bank(ci, Rect2(-30, 30, 960, 150), now, 700, 8, Color(0.30, 0.34, 0.48), 0.75, Scenery.CLOUDS), 0.08)
	CineSets.night_city(st, "st", 392, Color(0.42, 0.34, 0.36), 0.34)
	st.near()
	st.plate("st|street", Rect2(-60, 60, 1380, 510), _street, 1.0)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for l: float in LAMPS:
			var k := pw if l != 652.0 else pw * (1.0 if sin(now / 47.0) * sin(now / 210.0) > -0.2 else 0.25)
			Scenery.light(ci, Vector2(l + 26, 240), 34, 26, Color(1.0, 0.78, 0.46, 0.9 * k))
			CineAir.beam(ci, Vector2(l + 26, 242), PI / 2.0, 0.42, 170, Color(1.0, 0.70, 0.36, 0.20 * k), 6.0)
		CineAir.bank(ci, Rect2(-60, 330, 1380, 70), now, 640, 12, Color(0.55, 0.50, 0.52), 0.24)
		# Steam from the manhole.
		for i in 7:
			var s := fposmod(now / 2300.0 + i / 7.0, 1.0)
			var a := 0.24 * minf(1.0, s * 4.0) * (1.0 - s)
			var r := 12.0 + 40.0 * s
			ci.draw_texture_rect(Scenery.soft(), Rect2(560 - r + sin(now / 800.0 + i) * 9 + 26 * s, 468 - r - s * 96, r * 2, r * 2), false, Color(0.9 * a, 0.78 * a, 0.66 * a, a)))
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.car(ci, v, 262, 416, 0.98, -1.0, Color("#38485e"))
		CineVehicles.car(ci, v, 1000, 416, 0.98, 1.0, Color("#6a2c26"))
		_couple(ci, v, 330.0, 404, ms, now)
		CineCast.soldier(ci, v, CineCast.who("night", {id = 12, civilian = true, unarmed = true, state = "walk", facing = 1.0, dist = ms * 0.034}), 470.0 + ms * 0.034, 400, 1.02, now)
		_late(ci, v, ms, now)
		_cat(ci, v, 900.0 - ms * 0.16, 452, now))
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.splashes(ci, now, 60, 404, 520, Color(0.75, 0.82, 1.0), 0.5))
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.rain(ci, now, 90, 0.16, Color(0.72, 0.80, 1.0), 0.20, 0.3)
		CineAir.rain(ci, now + 5e3, 34, 0.19, Color(0.80, 0.86, 1.0), 0.20, 1.0), 0.0)
	st.grade({ambient = 0.62 if pw > 0.5 else 0.46, tint = Vector3(0.70, 0.78, 1.0), moon = 0.8, scatter = 0.34, vignette = 0.5})
	for l: float in LAMPS:
		st.light(Vector2(l + 26, 246), 200, 1.0 * pw, LAMP)
	for x: float in [40.0, 250.0, 780.0, 1050.0]:
		st.light(Vector2(x, 350), 130, 0.55 * pw, LAMP)


## Under the lamp that fails somebody stands with his back turned. A man
## comes home late, looking at his feet.
const TURNS_AT := 1900.0
const GRABS_AT := 3020.0


static func _late(ci: CanvasItem, v: Transform2D, ms: float, now: float) -> void:
	var stop := 838.0
	var walked := minf(ms, 2420.0) * 0.046
	var x := stop + 2420.0 * 0.046 - walked
	var zx := 742.0 + clampf(ms - TURNS_AT, 0.0, GRABS_AT - TURNS_AT) * 0.066
	var on := ms > GRABS_AT
	var lk := People.look_of("civilian", 31)
	if ms < 2420.0:
		CineCast.stroller(ci, v, lk, x, 400, 1.02, -1.0, walked, {turn = 0.24, near = Vector2(4, 13), far = Vector2(5, 13)})
	else:
		# He sees it; a step back; hands up.
		var k := CineAir.ease_out((ms - 2420.0) / 260.0)
		var g := CineAir.ease((ms - GRABS_AT) / 300.0)
		ci.draw_set_transform_matrix(v)
		Fx.contact_shadow(ci, x + 6.0 * k, 401, 1.02, 14.0)
		CineCast.puppet(ci, CineCast.at(v, x + 6.0 * k, 400.0 - 23.0 * 1.02, 1.02, -1.0), lk, {lean = -0.16 * k - 0.16 * g, turn = -0.1, mood = "shout", legs = "brace",
			near = Vector2(4, 13).lerp(Vector2(15, -5), k), far = Vector2(5, 13).lerp(Vector2(14, -9), k), near_hand = "open", far_hand = "open"})
	CineCast.zombie(ci, v, 3, "walker", zx, 401, 1.02, now, {state = "attack" if on else "walk" if ms > TURNS_AT + 160.0 else "idle", facing = 1.0 if ms > TURNS_AT else -1.0, dist = zx - 742.0})


## Two people under one umbrella, until they look behind them.
static func _couple(ci: CanvasItem, v: Transform2D, x0: float, y: float, ms: float, now: float) -> void:
	const HEARD := 2700.0
	const V := 0.034
	var d := minf(ms, HEARD) * V
	var x := x0 + d
	var her := People.look_of("civilian", 24)
	var him := People.look_of("civilian", 8)
	var flee := ms - HEARD - 330.0
	var shade := func(c: CanvasItem, h: Transform2D) -> void: LivePaint.blit(c, _umbrella(), h * Transform2D(PI / 2.0 + 0.05 * sin(now / 420.0) - 0.10, Vector2(0, 0)) * Transform2D(0.0, Vector2(-2, -28)))
	if flee < 0.0:
		var look := CineAir.ease((ms - HEARD) / 180.0)
		CineCast.stroller(ci, v, her, x - 15, y - 2, 1.0, 1.0, d + 11.0, {turn = 0.10 * look, mood = "shout" if look > 0.5 else "calm", near = Vector2(9, 11)})
		CineCast.stroller(ci, v, him, x + 9, y, 1.04, 1.0, d, {near = Vector2(4, 6), near_ang = -PI / 2.0, near_hand = "fist", held = shade, mood = "shout" if look > 0.5 else "calm"})
		return
	# They let it fall and run back the way they came.
	var r := flee * 0.17
	CineCast.runner(ci, v, her, x - 15 - r * 1.04, y - 2, 1.0, -1.0, r / CineCast.RUN_STEP)
	CineCast.runner(ci, v, him, x + 9 - r, y, 1.04, -1.0, r / CineCast.RUN_STEP + 0.4)
	var u := minf(1.0, flee / 380.0)
	LivePaint.blit(ci, _umbrella(), v * Transform2D(2.2 * u, Vector2(x + 22 + 16 * u, lerpf(y - 62, y - 10, u * u))))


static func _umbrella() -> SpriteCache.Frame:
	return SpriteCache.frame("cine|umbrella", Rect2(-36, -30, 72, 62), func(g: VecCanvas) -> void:
		Props.seg(g, 0, -22, 0, 26, 2.4, INK)
		Props.seg(g, 0, -22, 0, 26, 1.2, Color("#8a8f96"))
		Paint.shape(g, [Vector2(-32, -2), Vector4(-28, -25, 0, -26), Vector4(28, -25, 32, -2), Vector4(24, -8, 16, -2), Vector4(8, -8, 0, -2), Vector4(-8, -8, -16, -2), Vector4(-24, -8, -32, -2)], Color("#7a2420"))
		for q: float in [-16.0, 0.0, 16.0]:
			Humanoid._curve(g, Vector2(0, -26), Vector2(q * 0.8, -18), Vector2(q, -3), Color(0, 0, 0, 0.35), 0.8), 1.8, true)


static func _cat(ci: CanvasItem, v: Transform2D, x: float, y: float, now: float) -> void:
	var k := sin(now / 55.0)
	ci.draw_set_transform_matrix(v * Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(x, y)))
	var col := Color(0.035, 0.035, 0.045)
	Fx.glow_ellipse(ci, Vector2(0, 1), 16, 3, Fx.SHADOW)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-11, -11), Vector2(-3, -13), Vector2(8, -12), Vector2(12, -9), Vector2(9, -6), Vector2(-10, -5), Vector2(-13, -8)]), col)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(9, -14), Vector2(10, -19), Vector2(13, -16), Vector2(16, -19), Vector2(18, -13), Vector2(16, -9), Vector2(10, -9)]), col)
	for q: Array in [[-9.0, k], [-6.0, -k], [7.0, -k], [10.0, k]]:
		ci.draw_line(Vector2(q[0], -7), Vector2(float(q[0]) + 5.0 * float(q[1]), 0), col, 2.0)
	ci.draw_polyline(PackedVector2Array([Vector2(-11, -9), Vector2(-18, -13), Vector2(-23, -11 + k)]), col, 2.0)
	ci.draw_rect(Rect2(14.5, -14.5, 1.4, 1.2), Color(0.95, 0.90, 0.4))
	ci.draw_set_transform_matrix(v)


# ── 2.1 The bite ───────────────────────────────────────────────────

static func woman() -> Dictionary:
	return CineCast.look("civilian", 40, "woman", {skin = Color("#d8a486"), hair = Color("#4a2a18"), beard = null, stubble = false, soft = true, jaw = 0.86, nose = 0.74, age = 0, bulk = -0.4, limbK = 0.92, headgear = Humanoid.hair_cut(Color("#4a2a18"), "long"), lip = Color("#8a3a34"),
		shirt = Color("#a0764a"), sleeve = Color("#a0764a"), sleeves = "long", torsoDetail = Humanoid._civ_torso(Color("#a0764a"), 0), pants = Color("#26262e"), belt = Color("#5a3a20"), eyewear = null, pack = null, vest = null, placket = true, collar = true, nape = false, browShade = false, scarKind = 0, plaster = false, grime = 0, watch = false, eyeCol = Color("#4a6a7a")})


## He reaches her; he bites; her knees go; they hit the ground.
const BITE_AT := 900.0
const DOWN_AT := 1750.0
const GROUND_AT := 2450.0


static func bite(st: CineStage, t: float, ms: float, now: float) -> void:
	var age := ms - BITE_AT
	var punch := CineAir.ease_out(age / 260.0)
	var sink := CineAir.ease((ms - DOWN_AT) / (GROUND_AT - DOWN_AT))
	st.camera(Vector2(lerpf(456, 420, sink), lerpf(lerpf(262, 236, punch), 318, sink)), 1.04 + 0.12 * punch + 0.04 * t + 0.05 * sink)
	st.handheld(now, 2.4 if age > 0.0 else 1.6)
	st.jolt(age, 9.0)
	st.jolt(ms - GROUND_AT, 9.0, 360.0)
	CineSets.burning_city(st, "bite", 400, now, [[180, 120, 44], [470, 150, 40], [760, 104, 50], [980, 140, 40]], 120, 1.0)
	st.plate("bite|street", Rect2(-60, 380, 1040, 190), func(p: Scenery.Pen) -> void:
		CineSets.road(p, -60, 980, 400, 570, [[150, Color(1.0, 0.45, 0.16), 90.0], [470, Color(1.0, 0.40, 0.14), 80.0], [760, Color(1.0, 0.45, 0.16), 100.0]], 1.0, 21, Color("#3a3032"))
		StreetArt.litter(p, -40, 960, 420, 540, 90, 4)
		StreetArt.blood(p, 520, 480, 60, 6), 1.0)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.car(ci, v, 786, 424, 1.7, -1.0, Color("#5a5e62"))
		CineCast.zombie(ci, v, 21, "walker", 130.0 + ms * 0.030, 428, 1.7, now, {facing = 1.0, dist = ms * 0.030})
		CineCast.zombie(ci, v, 14, "walker", 40.0 + ms * 0.036, 436, 1.8, now, {facing = 1.0, dist = ms * 0.036}), 0.8, 1.7)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.fire_glow(ci, Vector2(760, 370), 190, 130, now, 0.55)
		CineAir.fire_row(ci, 716, 838, 372, 96, now, 2.0, 5)
		CineAir.bank(ci, Rect2(-60, 330, 1040, 120), now, 420, 40, Color(0.42, 0.20, 0.14), 0.5)
		# Smoke lit from behind them: a pale field their dark shapes cut.
		Scenery.light(ci, Vector2(500, 250), 330, 230, Color(1.0, 0.52, 0.24, 0.34))
		ci.draw_texture_rect(Scenery.soft(), Rect2(170, 60, 640, 440), false, Color(0.30, 0.13, 0.08, 0.42))
		# The blow: the street goes red behind them, not over them.
		if age > 0.0 and age < 420.0:
			var a := 0.62 * (1.0 - age / 420.0)
			ci.draw_rect(Rect2(-80, -60, 1060, 680), Color(0.40 * a, 0.03 * a, 0.02 * a, a)), 0.8)
	# She holds him off with both hands; then his weight wins.
	var lk := woman()
	var sway := (sin(now / 86.0) * 0.022 + sin(now / 37.0) * 0.010) * (1.0 - sink)
	var push := CineAir.ease(ms / BITE_AT)
	var weak := CineAir.ease((ms - DOWN_AT + 350.0) / 700.0)
	var step := int(sink * 3.99)
	var o := {lean = -0.10 - 0.10 * push - 0.10 * punch + sway, turn = lerpf(-0.10, -0.34, punch) + sway * 2.0, mood = "shout" if ms < GROUND_AT + 250.0 else "shut", breath = sin(now / 130.0),
		legs = "brace" if step == 0 else "sink%d" % step, legs_at = [Vector2(0.52, 0.66).lerp(Vector2(1.15, 1.30), step / 3.0), Vector2(-0.42, 0.3).lerp(Vector2(0.75, 1.15), step / 3.0)],
		near = Vector2(15.0 - 4.0 * punch + sin(now / 61.0) * (1.0 - weak), -5.0 + 4.0 * punch).lerp(Vector2(7.0, 15.0), weak), near_ang = lerpf(-0.5, 0.9, weak), near_hand = "open",
		far = Vector2(12.0 + 4.0 * sin(now / 120.0) * punch * (1.0 - weak), -11.0 - 5.0 * punch * absf(sin(now / 150.0)) * (1.0 - weak)).lerp(Vector2(2.0, -17.0), sink), far_ang = -1.1, far_hand = "open"}
	var hip := Vector2(392, 508 - 23.6 * 4.6).lerp(Vector2(356, 478), sink)
	var lies := -1.32 * sink
	var zx := lerpf(655, 545, push) - 38.0 * punch
	# The head comes down on the shoulder and stays there, tearing.
	var znow := 260.0 * (TAU * (0.21 + 0.018 * sin(now / 55.0))) if age > -110.0 else 260.0 * TAU * (0.02 + 0.10 * push)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		Fx.contact_shadow(ci, lerpf(392, 330, sink), 508, 4.4, lerpf(17.0, 34.0, sink))
		CineCast.puppet(ci, CineCast.at(v, hip.x, hip.y, 4.6, 1.0, lies), lk, o)
		if sink < 0.62:
			CineCast.zombie(ci, v, 7, "walker", zx - 60.0 * sink, 486 + 70.0 * sink, 4.7, znow, {state = "attack", walkPhase = 0.0, facing = -1.0, rot = -0.10 * punch - 0.62 * sink})
		else:
			# On his knees beside her, his head at her neck.
			var j := CineAir.ease((sink - 0.62) / 0.38)
			CineCast.zombie(ci, v, 7, "walker", lerpf(500, 446, j), 514, 4.7, now if ms > GROUND_AT else 0.0, {state = "feed", walkPhase = 0.0, facing = -1.0, rot = -0.12 * j})
		if age > 0.0:
			var neck := Vector2(424, 292).lerp(Vector2(250, 474), sink)
			for i in 6:
				CineCast.spurt(ci, v, neck + Vector2(CineAir.rnd(i, 1) * 14, CineAir.rnd(i, 2) * 14), -2.2 + 1.9 * CineAir.rnd(i, 3), (1.7 + 1.2 * CineAir.rnd(i, 4)) * (1.0 - 0.45 * sink), fposmod(age - i * 160.0, 1150.0) if age > i * 160.0 else -1.0, i), 1.0, 4.5)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 5, -160, 1060, 500, 570, 80, 5200, Color(0.07, 0.03, 0.03, 0.6)), 1.3)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.embers(ci, Rect2(-20, 30, 940, 520), now, 60, 1.0, 1.0), 0.0)
	st.grade({ambient = 0.50, tint = Vector3(0.96, 0.82, 0.82), moon = 0.0, scatter = 0.14, vignette = 0.6, bloom = 0.55, threshold = 0.74, sat = 1.04, flash = 0.12 * maxf(0.0, 1.0 - age / 160.0) if age > 0.0 else 0.0})
	st.light(Vector2(760, 300), 420, 1.25 * CineAir.flick(now, 1.0), FIRE)
	st.light(Vector2(150, 250), 300, 0.8 * CineAir.flick(now, 4.0), FIRE)
	# A lamp over the street, cold, on the faces and the hands.
	st.light(Vector2(452, 150), 270, 0.75, Vector3(0.86, 0.90, 1.0))


# ── 2.2 Mother and child ───────────────────────────────────────────

const TEDDY_AT := 1620.0


## The boy's bear. Seen again where the street is quiet.
static func teddy(ci: CanvasItem, v: Transform2D, p: Vector2, sc: float, rot: float) -> void:
	var f := SpriteCache.frame("cine|teddy", Rect2(-12, -14, 24, 28), func(g: VecCanvas) -> void:
		var c := Color("#a8743e")
		for q: Array in [[-5.0, 8.5, 3.4], [5.0, 8.5, 3.4], [-7.2, 0.6, 2.8], [7.2, 0.6, 2.8], [-4.4, -10.6, 2.3], [4.4, -10.6, 2.3]]:
			Paint.blob(g, q[0], q[1], q[2], q[2], 0.0, Paint.shade(c, -0.10))
		Paint.blob(g, 0, 3, 6.4, 7.0, 0.0, c)
		Paint.blob(g, 0, 3.6, 3.8, 4.4, 0.0, Paint.shade(c, 0.22))
		Paint.blob(g, 0, -6.4, 6.0, 5.4, 0.0, c)
		Paint.blob(g, 0, -4.6, 2.7, 2.1, 0.0, Paint.shade(c, 0.30))
		for q: Array in [[-2.4, -7.4, 0.9], [2.4, -7.4, 0.9], [0.0, -5.5, 0.9]]:
			Props.dot(g, q[0], q[1], q[2], INK)
		Props.box(g, -4.6, -1.8, 9.2, 2.0, Color("#b8302a"), 5.0, 0.6), 2.4, true)
	ci.draw_set_transform_matrix(v)
	Fx.contact_shadow(ci, p.x, p.y + 7.0 * sc, sc * 0.6, 14.0)
	LivePaint.blit(ci, f, v * Transform2D(rot, p) * Transform2D(0.0, Vector2(sc, sc), 0.0, Vector2.ZERO))
	ci.draw_set_transform_matrix(v)


static func family(st: CineStage, t: float, ms: float, now: float) -> void:
	var scroll := -ms * 0.42 + 900.0
	st.camera(Vector2(450, 262), 1.06 + 0.05 * t)
	st.handheld(now, 2.0)
	CineSets.burning_city(st, "fam", 396, now, [[120, 150, 40], [420, 120, 46], [700, 170, 36], [1010, 130, 44], [1300, 150, 40]], scroll * 0.5 + 100, 0.85)
	st.plate("fam|street", Rect2(-1000, 250, 2300, 320), func(p: Scenery.Pen) -> void:
		var refl := []
		for i in 10:
			refl.append([-920 + i * 240, Color(1.0, 0.42, 0.14), 90.0])
		CineSets.road(p, -1000, 1300, 398, 570, refl, 0.9, 33, Color("#383033"))
		StreetArt.litter(p, -980, 1280, 412, 540, 220, 14)
		for i in 7:
			var x := -940.0 + i * 330.0
			if i % 2 == 0:
				StreetArt.lamp(p, x + 60, 396, 138, 1.0, false, 0.05 - 0.04 * (i % 3))
			StreetArt.wreck(p, x + 170, 400, 1.15, 5 + i, i % 3, i % 2 == 0)
			StreetArt.rubble(p, x + 30, 402, 1.0, 60 + i)
		StreetArt.barrier(p, -300, 404, 44, 1.0, 3)
		StreetArt.barrier(p, 520, 404, 44, 1.0, 6), 1.0, 0.8, Vector2(-scroll + 520, 0))
	var off := -scroll + 520.0
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for i in 7:
			var x := -770.0 + i * 330.0 + off
			if i % 2 == 0 and x > -200 and x < 1100:
				CineAir.fire_glow(ci, Vector2(x, 360), 150, 100, now + i * 300, 0.55)
				CineAir.fire_row(ci, x - 30, x + 34, 378, 76, now, i * 1.3, 3)
				CineAir.smoke(ci, Vector2(x, 350), Vector2(x + 60, 60), 34, 130, 90, now, i, Color(0.46, 0.18, 0.08, 0.7), Color(0.08, 0.05, 0.06, 0.7))
		CineAir.bank(ci, Rect2(-60, 330, 1040, 110), now, 460, -60, Color(0.46, 0.22, 0.14), 0.45))
	# The child stumbles; she hauls him up without stopping.
	var fall := CineAir.window(ms, 1500.0, 2150.0, 220.0)
	var run := ms * 0.42
	var ph := run / (CineCast.RUN_STEP * 3.05)
	var mx := 372.0 - 16.0 * fall + 8.0 * sin(now / 500.0)
	var kx := mx + 74.0 + 16.0 * fall
	var lk := CineCast.look("civilian", 52, "mother", {skin = Color("#b98262"), hair = Color("#1e1410"), beard = null, stubble = false, soft = true, jaw = 0.86, nose = 0.74, bulk = -0.4, limbK = 0.92, headgear = Humanoid.hair_cut(Color("#1e1410"), "pony"), shirt = Color("#6e2f38"), sleeve = Color("#6e2f38"), sleeves = "long",
		torsoDetail = Humanoid._civ_torso(Color("#6e2f38"), 0), pants = Color("#2c3444"), eyewear = null, pack = "bag", packCol = Color("#4e4434"), vest = null, nape = false, browShade = false, scarKind = 0, plaster = false})
	var kid := CineCast.look("civilian", 61, "kid", {skin = Color("#c08a6a"), hair = Color("#2a1a12"), beard = null, stubble = false, soft = true, jaw = 0.8, nose = 0.55, bulk = -1.2, limbK = 0.86, headgear = Humanoid.hair_cut(Color("#2a1a12"), "short"), shirt = Color("#c99a34"), sleeve = Color("#c99a34"), sleeves = "long",
		torsoDetail = Humanoid._civ_torso(Color("#c99a34"), 0), pants = Color("#3a4c6a"), boots = Color("#a03a30"), eyewear = null, pack = "assault", packCol = Color("#3c6a8a"), vest = null, nape = false, browShade = false, scarKind = 0, plaster = false, belt = null})
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		# They keep up with her, and gain.
		for q: Array in [[4, 850.0, 0.052, 2.2, 440.0], [9, 940.0, 0.036, 2.15, 430.0], [23, 1030.0, 0.080, 2.3, 446.0]]:
			CineCast.zombie(ci, v, q[0], "runner", float(q[1]) - ms * float(q[2]), q[4], q[3], now, {facing = -1.0, dist = run + ms * float(q[2])})
		# What he drops when he stumbles stays behind.
		if ms > TEDDY_AT:
			var u := (ms - TEDDY_AT) / 1000.0
			var h := maxf(0.0, 46.0 + 70.0 * u - 420.0 * u * u)
			teddy(ci, v, Vector2(kx + 22.0 + (ms - TEDDY_AT) * 0.42 * minf(1.0, 0.4 + u), 474.0 - h), 1.7, 1.45 + (9.0 * u if h > 0.0 else 3.4)), 1.0, 2.5)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineCast.runner(ci, v, kid, kx, 470.0, 1.95, -1.0, run / (CineCast.RUN_STEP * 1.95) + 0.3, {head_k = 1.22, lean = 0.34 + 0.55 * fall, near = Vector2(12, -13), near_hand = "open", bend = -1.0, turn = -0.3 - 0.3 * fall})
		CineCast.runner(ci, v, lk, mx, 472.0, 3.05, -1.0, ph, {turn = 0.14 * fall - 0.24, far = Vector2(-12.0 - 2.0 * fall, 15.0), far_hand = "fist", far_bend = -1.0}), 1.0, 3.0)
	# Things of the street tear past the lens.
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		var x := ms * 2.6 - 2700.0
		var soft := Fx.linear([[0.0, Color(0.02, 0.01, 0.01, 0.0)], [0.4, Color(0.02, 0.01, 0.01, 0.94)], [0.6, Color(0.02, 0.01, 0.01, 0.94)], [1.0, Color(0.02, 0.01, 0.01, 0.0)]])
		ci.draw_texture_rect(soft, Rect2(x, -40, 90, 640), false)
		ci.draw_texture_rect(soft, Rect2(x + 1500, 420, 420, 180), false)
		CineAir.puffs(ci, v, now, 6, 1080, -180, 500, 570, 84, 1900, Color(0.20, 0.10, 0.08, 0.5)), 1.35)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.embers(ci, Rect2(-20, 30, 1000, 520), now, 60, -2.2, 1.0), 0.0)
	st.grade({ambient = 0.44, tint = Vector3(1.0, 0.72, 0.66), moon = 0.0, scatter = 0.5, vignette = 0.6, bloom = 0.8, sat = 1.02})
	for i in 7:
		if i % 2 == 0:
			st.light(Vector2(-770.0 + i * 330.0 + off, 350), 430, 1.35 * CineAir.flick(now, i), FIRE)
	st.light(Vector2(820, 300), 420, 0.8, FIRE)
	st.light(Vector2(300, 240), 330, 0.35, Vector3(0.8, 0.6, 0.55))


# ── 2.3 The street falls apart ─────────────────────────────────────

const BOOM_AT := 1250.0
## Who is running (x, depth 0..1, speed, look), and who is after them.
## caught = the ms somebody is reached; thrown = by the bus.
const RUNNERS := [
	{x = 95.0, d = 0.10, v = 0.150, id = 3}, {x = 210.0, d = 0.75, v = 0.165, id = 5}, {x = 318.0, d = 0.35, v = 0.150, id = 24}, {x = 420.0, d = 0.95, v = 0.170, id = 13},
	{x = 575.0, d = 0.22, v = 0.028, id = 33, thrown = true}, {x = 640.0, d = 0.62, v = 0.155, id = 36}, {x = 700.0, d = 0.05, v = 0.150, id = 8}, {x = 742.0, d = 0.86, v = 0.110, id = 31, caught = 900.0},
	{x = 850.0, d = 0.45, v = 0.165, id = 12}, {x = 930.0, d = 0.70, v = 0.170, id = 24}, {x = 1010.0, d = 0.30, v = 0.175, id = 5},
]
const HUNTERS := [
	{x = 812.0, d = 0.88, v = 0.150, id = 4, on = 7}, {x = 905.0, d = 0.15, v = 0.130, id = 9}, {x = 780.0, d = 0.52, v = 0.034, id = 2}, {x = 676.0, d = 0.28, v = 0.040, id = 14, thrown = true},
	{x = 880.0, d = 0.95, v = 0.040, id = 5}, {x = 960.0, d = 0.60, v = 0.036, id = 21}, {x = 990.0, d = 0.05, v = 0.140, id = 23}, {x = 1040.0, d = 0.80, v = 0.150, id = 4},
]


static func chaos(st: CineStage, t: float, ms: float, now: float) -> void:
	st.camera(Vector2(lerpf(470, 436, t), 268), lerpf(1.20, 1.0, CineAir.ease(t)))
	st.handheld(now, 1.6)
	var boom := ms - BOOM_AT
	st.jolt(boom, 13.0, 700.0)
	CineSets.burning_city(st, "chaos", 372, now, [[190, 130, 40], [420, 160, 46], [640, 120, 40], [900, 150, 50], [1130, 120, 40]], 260, 1.0)
	st.plate("chaos|street", Rect2(-60, 220, 1040, 350), func(p: Scenery.Pen) -> void:
		CineSets.road(p, -60, 980, 374, 570, [[90, Color(1.0, 0.45, 0.16), 90.0], [300, Color(1.0, 0.42, 0.14), 70.0], [610, Color(1.0, 0.42, 0.14), 120.0], [900, Color(1.0, 0.45, 0.16), 90.0]], 1.0, 45, Color("#383034"))
		StreetArt.litter(p, -40, 960, 392, 540, 170, 24)
		StreetArt.lamp(p, 210, 372, 132, 1.0, false, 0.30)
		StreetArt.lamp(p, 770, 372, 132, 1.0, false)
		StreetArt.wreck(p, 96, 378, 1.0, 5, 0, true)
		StreetArt.wreck(p, 902, 380, 1.0, 9, 1, false)
		StreetArt.rubble(p, 330, 380, 1.2, 9)
		for i in 5:
			StreetArt.blood(p, 120 + i * 180, 420 + (i * 37) % 90, 34, 50 + i)
		for x: float in [130.0, 480.0, 830.0]:
			p.cable(x - 180, 236, x + 170, 240, 20, 0.9, Color(0.02, 0.015, 0.02)), 1.0)
	var hx := lerpf(990, 340, t)
	var sweep := PI / 2.0 + 0.30 * sin(now / 640.0)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.hawk(ci, v, hx, 118, 0.46, 0.10, now, false, -1.0), 0.5)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.beam(ci, Vector2(hx, 134), sweep, 0.15, 360, Color(0.86, 0.92, 1.0, 0.34), 5.0), 0.5)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.bus(ci, v, 596, 392, 1.0, -0.035))
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.fire_glow(ci, Vector2(596, 330), 230, 120, now, 0.5)
		CineAir.fire_row(ci, 500, 640, 322, 66, now, 1.0, 6)
		CineAir.fire_row(ci, 70, 126, 358, 60, now, 4.0, 3)
		CineAir.smoke(ci, Vector2(580, 300), Vector2(700, -60), 70, 240, 120, now, 2.0, Color(0.44, 0.18, 0.08, 0.8), Color(0.07, 0.05, 0.06, 0.85))
		# The bus's tank goes up.
		if boom > 0.0 and boom < 900.0:
			var k := boom / 900.0
			Scenery.light(ci, Vector2(520, 330), 420, 300, Color(1.0, 0.56, 0.2, 1.0 * (1.0 - k)))
			CineAir.fire_row(ci, 440 - 30 * k, 610 + 30 * k, 372, (90 + 220 * CineAir.ease_out(k)) * (1.0 - 0.5 * k), now, 9.0, 6))
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		var all: Array = []
		for i in RUNNERS.size():
			all.append([float(RUNNERS[i]["d"]) - (0.01 if RUNNERS[i].has("thrown") else 0.0), _flees.bind(i, ms, now)])
		for i in HUNTERS.size():
			all.append([HUNTERS[i]["d"], _hunts.bind(i, ms, now)])
		CineFight.play(ci, v, all))
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 8, -160, 1060, 500, 570, 100, 4200, Color(0.15, 0.08, 0.08, 0.6)), 1.3)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.embers(ci, Rect2(-20, 30, 940, 520), now, 70, 1.2, 1.0), 0.0)
	st.grade({ambient = 0.46, tint = Vector3(1.0, 0.72, 0.70), moon = 0.0, scatter = 0.5, vignette = 0.6, bloom = 0.8, flash = 0.30 * maxf(0.0, 1.0 - boom / 200.0) if boom > 0.0 else 0.0})
	st.light(Vector2(580, 320), 420, 1.3 * CineAir.flick(now, 1.0) + (1.6 * maxf(0.0, 1.0 - boom / 700.0) if boom > 0.0 else 0.0), FIRE)
	st.light(Vector2(98, 350), 260, 1.0 * CineAir.flick(now, 5.0), FIRE)
	st.light(Vector2(900, 330), 300, 0.7, FIRE)
	st.cone(Vector2(hx, 134), sweep, 0.17, 460, 0.9, Vector3(0.86, 0.92, 1.0), 0.5)


static func _depth(d: float) -> Vector2:
	return Vector2(404.0 + 100.0 * d, lerpf(0.88, 1.42, d))


static func _flees(ci: CanvasItem, v: Transform2D, i: int, ms: float, now: float) -> void:
	var r: Dictionary = RUNNERS[i]
	var q := _depth(r["d"])
	var lk := People.look_of("civilian", r["id"])
	var end: float = r.get("caught", BOOM_AT + 60.0 if r.has("thrown") else INF)
	var d := minf(ms, end) * float(r["v"])
	var x := float(r["x"]) - d
	if ms < end:
		CineCast.runner(ci, v, lk, x, q.x, q.y, -1.0, d / (CineCast.RUN_STEP * q.y) + CineAir.rnd(i, 3), {turn = -0.2 + 0.3 * CineAir.rnd(i, 5)})
		return
	# Reached from behind, or thrown by the blast: down, and there he stays.
	var u := (ms - end) / 480.0
	var k := CineAir.ease_out(u)
	var far := 58.0 if r.has("thrown") else 12.0
	CineCast.fallen(ci, v, lk, x + far * k, q.x - (sin(minf(1.0, u) * PI) * 16.0 if r.has("thrown") else 0.0), q.y, -1.0, u)
	if u < 1.2:
		CineCast.spurt(ci, v, Vector2(x, q.x - 46.0 * q.y), -1.0, q.y, u * 480.0, i)


static func _hunts(ci: CanvasItem, v: Transform2D, i: int, ms: float, now: float) -> void:
	var z: Dictionary = HUNTERS[i]
	var q := _depth(z["d"])
	var type := "runner" if float(z["v"]) > 0.1 else "walker"
	var o := {facing = -1.0, dist = ms * float(z["v"])}
	var x := float(z["x"]) - ms * float(z["v"])
	if z.has("on"):
		var prey: Dictionary = RUNNERS[z["on"]]
		var at := float(prey["caught"])
		var lies := float(prey["x"]) - at * float(prey["v"])
		if ms > at - 60.0:
			var k := CineAir.ease((ms - at + 60.0) / 620.0)
			x = lerpf(float(z["x"]) - (at - 60.0) * float(z["v"]), lies + 48.0 * q.y, k)
			o = {facing = -1.0, state = "attack" if k < 0.8 else "feed"}
	elif z.has("thrown") and ms > BOOM_AT + 40.0:
		var u := ms - BOOM_AT - 40.0
		x = float(z["x"]) - (BOOM_AT + 40.0) * float(z["v"]) + 62.0 * CineAir.ease_out(u / 480.0)
		o = {facing = -1.0, state = "dead", deadAt = now - u, way = 0}
	CineCast.zombie(ci, v, z["id"], type, x, q.x, q.y, now, o)
