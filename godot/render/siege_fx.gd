class_name SiegeFx
## The rest of the siege world (ports of src/render/effects.js,
## turret.js, siegeEvents.js, weather.js and the squad marker of hud.js):
## barricades, turrets, bullets, hit effects and floating numbers, the
## running survivor and the supply crate, wave-condition overlays.
## Everything here is in world space: callers pass the world -> canvas
## item transform `view`.

const BOX_BAR := Rect2(-22, -84, 44, 94)


static func _font(bold: bool = true) -> Font:
	return Style.bold() if bold else Style.regular()


static func _text_c(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, bold: bool = true) -> void:
	RichLine.draw(ci, _font(bold), p, s, size, col, 0)


static func _css(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


# ── Barricade (dBarricade): perspective wall across the three lanes ─

static func barricade_frame(stage: int) -> SpriteCache.Frame:
	return SpriteCache.frame("bar|%d" % stage, BOX_BAR, func(g: VecCanvas) -> void: _paint_barricade(g, stage), 1.6)


static func _paint_barricade(g: VecCanvas, stage: int) -> void:
	var GY := float(World.GY)
	var ly := func(l: int) -> float: return World.lane_y(l) - GY
	for i in 2:
		var ly0: float = ly.call(2 - i)
		var sc0 := World.lane_sc(2 - i)
		var ly1: float = ly.call(1 - i)
		var sc1 := World.lane_sc(1 - i)
		g.fill_style = Color("#3a2810")
		for side: Array in [[-16, -13], [13, 16]]:
			g.begin_path()
			g.move_to(float(side[0]) * sc0, ly0)
			g.line_to(float(side[0]) * sc1, ly1)
			g.line_to(float(side[1]) * sc1, ly1)
			g.line_to(float(side[1]) * sc0, ly0)
			g.close_path()
			g.fill()
		for rail: Array in [[22, "#281c08"], [13, "#4a3210"]]:
			var h: float = rail[0]
			g.fill_style = Color(rail[1])
			g.begin_path()
			g.move_to(-16 * sc0, ly0 - h * sc0)
			g.line_to(-16 * sc1, ly1 - h * sc1)
			g.line_to(16 * sc1, ly1 - h * sc1)
			g.line_to(16 * sc0, ly0 - h * sc0)
			g.close_path()
			g.fill()
	for lane: int in [2, 1, 0]:
		var sc := World.lane_sc(lane)
		g.save()
		g.translate(0, ly.call(lane))
		g.scale(sc, sc)
		g.fill_style = Color("#5a3e18")
		g.fill_rect(-16, -22, 32, 22)
		g.fill_style = Color("#4a3210")
		g.fill_rect(-15, -21, 10, 20)
		g.fill_rect(-4, -21, 9, 20)
		g.fill_rect(6, -21, 9, 20)
		g.fill_style = Color("#6a4820")
		g.fill_rect(-16, -14, 32, 3)
		g.fill_rect(-16, -7, 32, 2)
		g.fill_style = Color("#3a2810")
		g.fill_rect(-17, -22, 3, 22)
		g.fill_rect(14, -22, 3, 22)
		g.fill_style = Color(0, 0, 0, 0.12)
		var gy := -18
		while gy < 0:
			g.fill_rect(-14, gy, 28, 1)
			gy += 5
		g.stroke_style = Color(0, 0, 0, 0.45)
		g.line_width = 1.5
		if stage >= 1:
			g.begin_path()
			g.move_to(-3, -20)
			g.line_to(4, -9)
			g.line_to(0, -5)
			g.stroke()
		if stage >= 2:
			g.begin_path()
			g.move_to(6, -19)
			g.line_to(12, -7)
			g.stroke()
		if lane == 0:
			for b: Array in [[-10, 1, 10, 6, 0.0, "#584030"], [5, 2, 11, 5, 0.2, "#4a3228"], [17, 1, 8, 5, -0.1, "#503a2e"]]:
				g.fill_style = Color(b[5])
				g.begin_path()
				g.ellipse(b[0], b[1], b[2], b[3], b[4], 0, TAU)
				g.fill()
			g.stroke_style = Color("#484840")
			g.line_width = 1.5
			g.begin_path()
			var wx := -12
			while wx < 12:
				g.move_to(wx + 3.5, -23)
				g.arc(wx, -23, 3.5, 0, TAU)
				wx += 7
			g.stroke()
		g.restore()


static func d_barricade(ci: CanvasItem, view: Transform2D, b: Dictionary, alpha: float = 1.0) -> void:
	var pct := float(b["hp"]) / float(b["maxHp"])
	var stage := 2 if pct < 0.33 else 1 if pct < 0.66 else 0
	var x := float(b["x"])
	LivePaint.blit(ci, barricade_frame(stage), view * Transform2D(0.0, Vector2(x, World.GY)), 0.0, Color(1, 1, 1, alpha))
	ci.draw_set_transform_matrix(view)
	var fy := World.lane_y(0)
	ci.draw_rect(Rect2(x - 20, fy - 34, 40, 5), Color("#1a1a1a"))
	ci.draw_rect(Rect2(x - 20, fy - 34, 40 * maxf(0.0, pct), 5), C.wrn if pct > 0.5 else C.dng)
	_text_c(ci, Vector2(x, fy - 37), "%d/%d" % [roundi(float(b["hp"])), roundi(float(b["maxHp"]))], 8, C.txt, false)


# ── Turret (dTurret) ───────────────────────────────────────────────

static func d_turret(ci: CanvasItem, view: Transform2D, t: Dictionary, now: float, alpha: float = 1.0) -> void:
	var x := float(t["x"])
	var y := float(t.get("y", World.GY - 50))
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(x, y)))
	var a := Color(1, 1, 1, alpha)
	LivePaint.ellipse(ci, -10, 6, 12, 4, 0, Color("#483c28") * a)
	LivePaint.ellipse(ci, 8, 6, 12, 4, 0.1, Color("#3c3020") * a)
	var leg := Color("#222018") * a
	ci.draw_line(Vector2(-6, 6), Vector2(-2, -4), leg, 1.6, true)
	ci.draw_line(Vector2(6, 6), Vector2(2, -4), leg, 1.6, true)
	ci.draw_line(Vector2(0, 6), Vector2(0, -6), leg, 1.6, true)
	ci.draw_rect(Rect2(-7, -10, 14, 6), Color("#1a1816") * a)
	ci.draw_rect(Rect2(-6, -9, 12, 3), Color("#2c2a26") * a)
	ci.draw_rect(Rect2(-12, -8, 5, 6), Color("#36321e") * a)
	ci.draw_rect(Rect2(-11, -7, 3, 4), Color("#1a1814") * a)
	var bx := -6.0
	while bx < -2:
		ci.draw_rect(Rect2(bx, -8, 1, 1), Color("#cc9900") * a)
		bx += 1.5
	var last := float(t.get("lastShot", 0.0))
	var recoil := sin(now / 28.0) * 1.6 if now - last < 100 else 0.0
	ci.draw_rect(Rect2(6 - recoil, -8, 26, 3), Color("#0e0c0a") * a)
	var px := 9.0
	while px < 29:
		ci.draw_rect(Rect2(px - recoil, -8, 2, 3), Color("#1a1816") * a)
		px += 4
	ci.draw_rect(Rect2(32 - recoil, -9, 4, 5), Color("#171514") * a)
	if now - last < 90:
		Fx.round_flash(ci, Vector2(38 - recoil, -7), 14, 3, 1.0 - (now - last) / 90.0)
	ci.draw_set_transform_matrix(view)
	_text_c(ci, Vector2(x, y + 17), "MG", 7, C.acc * a)


# ── Bullets and effects (dBlt, dFx) ────────────────────────────────

const TRACER := [[0.0, Color(1, 200 / 255.0, 0, 0)], [1.0, Color("#ffee44")]]
const TRACER_H := [[0.0, Color(1, 200 / 255.0, 0, 0)], [1.0, Color("#ff7733")]]
const SPIT := [[0.0, Color(120 / 255.0, 200 / 255.0, 40 / 255.0, 0)], [1.0, Color(160 / 255.0, 240 / 255.0, 80 / 255.0, 0.85)]]


static func d_blt(ci: CanvasItem, view: Transform2D, b: Dictionary) -> void:
	ci.draw_set_transform_matrix(view * Transform2D(atan2(float(b["dy"]), float(b["dx"])), Vector2(b["x"], b["y"])))
	if b.get("spit", false):
		ci.draw_texture_rect(Fx.linear(SPIT), Rect2(-10, -1.5, 10, 3), false)
		ci.draw_circle(Vector2.ZERO, 3, Color("#a8e060"))
		ci.draw_circle(Vector2(-1, 0), 1.2, Color("#cfff8a"))
		return
	ci.draw_texture_rect(Fx.linear(TRACER_H if b.get("hostile", false) else TRACER), Rect2(-14, -1, 14, 2), false)
	ci.draw_rect(Rect2(-2, -1.5, 5, 3), Color.WHITE)


static func d_fx(ci: CanvasItem, view: Transform2D, e: Dictionary, now: float) -> void:
	var life := (now - float(e["at"])) / float(e["dur"])
	if life >= 1.0 or life < 0.0:
		return
	var a := 1.0 - life
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(e["x"], e["y"])))
	match e["type"]:
		"blood":
			for d: Dictionary in e["drops"]:
				var gv := life * life * 22
				ci.draw_circle(Vector2(float(d["x"]) + float(d["vx"]) * life * 18, float(d["y"]) + float(d["vy"]) * life * 14 + gv), float(d["r"]) * (1 - life * 0.4), Color(C.bld, a))
		"shell":
			ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(e["x"], e["y"])) * Transform2D(life * 9, Vector2(float(e["vx"]) * life * 30, life * life * 25)))
			ci.draw_rect(Rect2(-2, -5, 4, 10), Color("#ccaa22", a))
		"txt":
			_text_c(ci, Vector2(0, -life * 34), str(e["v"]), roundi(13 - life * 3), Color(Color(e.get("col", "#fff")), a))
		"slash":
			ci.draw_line(Vector2(-14, -10), Vector2(14, 10), Color(1, 220 / 255.0, 100 / 255.0, a * a * 0.9), 2.5 - life * 1.5, true)
			ci.draw_line(Vector2(-10, 10), Vector2(10, -10), Color(1, 220 / 255.0, 100 / 255.0, a * a * 0.9), 2.5 - life * 1.5, true)
			ci.draw_line(Vector2(-7, -5), Vector2(7, 5), Color(1, 1, 200 / 255.0, a * a * 0.5), 1.0, true)
		"hit":
			ci.draw_circle(Vector2.ZERO, 10 * (1 - life), Color(1, 160 / 255.0, 0, 0.7 * a))


# ── Siege events (render/siegeEvents.js) ───────────────────────────

static func _marker(ci: CanvasItem, x: float, y: float, label: String, col: Color, now: float) -> void:
	var b := sin(now / 160.0) * 3
	_text_c(ci, Vector2(x, y - 14 + b), label, 9, col)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 5, y - 9 + b), Vector2(x + 5, y - 9 + b), Vector2(x, y - 3 + b)]), col)


static func crate_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("crate", Rect2(-14, -12, 28, 22), func(g: VecCanvas) -> void:
		g.fill_style = Paint.rgba(6, 6, 4, 0.9)
		g.fill_rect(-13, -11, 26, 20)
		g.fill_style = g.linear_gradient(0, -10, 0, 8).add_stop(0, Color("#6a5228")).add_stop(1, Color("#3a2a10"))
		g.fill_rect(-12, -10, 24, 18)
		g.fill_style = Color(0, 0, 0, 0.35)
		g.fill_rect(-12, -3, 24, 2)
		g.fill_rect(-1, -10, 2, 18), 2.5)


static func chute_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("chute", Rect2(-28, -66, 56, 60), func(g: VecCanvas) -> void:
		g.fill_style = g.linear_gradient(0, -58, 0, -36).add_stop(0, Color("#e6e2d4")).add_stop(1, Color("#9a968a"))
		g.begin_path()
		g.move_to(-26, -36)
		g.quad_to(-24, -62, 0, -64)
		g.quad_to(24, -62, 26, -36)
		g.quad_to(13, -42, 0, -38)
		g.quad_to(-13, -42, -26, -36)
		g.fill()
		g.stroke_style = Color(0, 0, 0, 0.5)
		g.line_width = 1
		g.stroke()
		g.stroke_style = Paint.rgba(200, 200, 190, 0.7)
		g.line_width = 0.7
		for p: Vector2 in [Vector2(-26, -36), Vector2(-9, -39), Vector2(9, -39), Vector2(26, -36)]:
			g.begin_path()
			g.move_to(p.x, p.y)
			g.line_to(p.x * 0.25, -8)
			g.stroke(), 2.0)


## dCrate: the supply crate, under its parachute while it falls.
static func d_crate(ci: CanvasItem, xf: Transform2D, chute: float, now: float) -> void:
	if chute > 0:
		LivePaint.blit(ci, chute_frame(), xf * Transform2D(sin(now / 420.0) * 0.08, Vector2.ZERO), 0.0, Color(1, 1, 1, chute))
	LivePaint.blit(ci, crate_frame(), xf)
	ci.draw_set_transform_matrix(xf)
	_text_c(ci, Vector2(0, 5), "US ARMY", 6, Color("#d8b040"))


static func d_siege_event(ci: CanvasItem, view: Transform2D, gs: Dictionary, now: float) -> void:
	var ev: Variant = gs.get("waveEvent")
	if not (ev is Dictionary) or ev["state"] != "active":
		return
	var lane: int = ev["lane"]
	var ly := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	var x := float(ev["x"])
	if ev["type"] == "survivor":
		ci.draw_set_transform_matrix(view)
		Fx.contact_shadow(ci, x, ly + 1, sc, 15)
		var hurt := 200.0 if ev.get("hurtAt") != null and now - float(ev["hurtAt"]) < 200 else 0.0
		var name: String = ev["name"]
		People.draw_soldier_body(ci, {name = name, id = 7000 + name.length(), civilian = true, unarmed = true, npc = true,
			state = "walk", facing = -1, hurtTimer = hurt}, now * 1.6, view * Transform2D(Vector2(-sc, 0), Vector2(0, sc), Vector2(x, ly)))
		ci.draw_set_transform_matrix(view)
		var top := ly - 70 * sc
		ci.draw_rect(Rect2(x - 16, top, 32, 4), Color("#1a1a1a"))
		ci.draw_rect(Rect2(x - 16, top, 32 * maxf(0.0, float(ev["hp"]) / float(ev["maxHp"])), 4), Color("#66dd77") if float(ev["hp"]) > 20 else Color("#ee5544"))
		_marker(ci, x, top - 4, name.to_upper(), Color("#88ee99"), now)
		return
	var y := ly - 9 * sc + float(ev["dropY"])
	ci.draw_set_transform_matrix(view)
	if ev.get("landed", false):
		for i in 6:
			var ph := fmod(now / 1600.0 + i / 6.0, 1.0)
			ci.draw_circle(Vector2(x + 6 + ph * 22, y - 12 - ph * 70), 5 + ph * 14, Color(110 / 255.0, 220 / 255.0, 120 / 255.0, 0.32 * (1 - ph)))
	d_crate(ci, view * Transform2D(Vector2(sc, 0), Vector2(0, sc), Vector2(x, y)), 0.0 if ev.get("landed", false) else 1.0, now)
	if ev.get("landed", false):
		ci.draw_set_transform_matrix(view)
		_marker(ci, x, y - 14 * sc, I18n.t("SUPPLIES"), Color("#ffd54a"), now)


# ── Wave conditions (weather.js), world space ──────────────────────

const FOG_EDGE := [[0.0, Color(100 / 255.0, 110 / 255.0, 118 / 255.0, 0)], [1.0, Color(100 / 255.0, 110 / 255.0, 118 / 255.0, 0.55)]]
const FOG_BANK := [[0.0, Color(120 / 255.0, 128 / 255.0, 134 / 255.0, 0.22)], [1.0, Color(120 / 255.0, 128 / 255.0, 134 / 255.0, 0)]]


static func d_wave_condition(ci: CanvasItem, view: Transform2D, gs: Dictionary, now: float) -> void:
	var cam := float(gs.get("cameraX", 0.0))
	var CW := float(World.CW)
	var CH := float(World.CH)
	var WX := float(World.WX)
	ci.draw_set_transform_matrix(view)
	match gs.get("waveMod"):
		"fog":
			# Linear gradient WX+200 -> WX+820, solid past it (what lies
			# left of the camera is off screen anyway).
			var x1 := maxf(WX, cam - 10) + CW + 20
			var g0 := WX + 200
			var g1 := WX + 820
			ci.draw_texture_rect(Fx.linear(FOG_EDGE), Rect2(g0, 0, g1 - g0, CH), false)
			if x1 > g1:
				ci.draw_rect(Rect2(g1, 0, x1 - g1, CH), Color(100 / 255.0, 110 / 255.0, 118 / 255.0, 0.55))
			for i in 9:
				var bx := fmod(i * 337 + now * 0.012 * (1 + (i % 3) * 0.4), CW + 600) + cam - 300
				var by := World.GY - 150 + (i % 4) * 46
				Fx.glow(ci, Vector2(bx, by), 190, FOG_BANK)
		"night":
			ci.draw_rect(Rect2(cam - 10, 0, CW + 20, CH), Color(2 / 255.0, 4 / 255.0, 14 / 255.0, 0.28))
		"acid":
			ci.draw_rect(Rect2(cam - 10, 0, CW + 20, CH), Color(60 / 255.0, 110 / 255.0, 30 / 255.0, 0.10))
			var lines := PackedVector2Array()
			for i in 90:
				var x := cam + fmod(i * 97 + now * 0.05, CW + 40) - 20
				var y := fmod(i * 53 + now * 0.6, CH)
				lines.append(Vector2(x, y))
				lines.append(Vector2(x - 3, y + 11))
			ci.draw_multiline(lines, Color(150 / 255.0, 220 / 255.0, 110 / 255.0, 0.35), 1.0)


## dSquadMarker: where the squad was sent.
static func d_squad_marker(ci: CanvasItem, view: Transform2D, target: Variant, lane: Variant, now: float) -> void:
	if target == null or lane == null:
		return
	var p := 0.55 + 0.45 * sin(now / 220.0)
	var ly := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	var t := float(target)
	ci.draw_set_transform_matrix(view)
	var acc := Color(114 / 255.0, 188 / 255.0, 64 / 255.0)
	ci.draw_line(Vector2(t - 10 * sc, ly - 2), Vector2(t + 10 * sc, ly - 2), Color(acc, p * 0.9), 2, true)
	ci.draw_line(Vector2(t, ly - 2), Vector2(t, ly - 16 * sc), Color(acc, p * 0.9), 2, true)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(t - 7 * sc, ly - 10 * sc), Vector2(t, ly - 2), Vector2(t + 7 * sc, ly - 10 * sc)]), Color(acc, p * 0.4))
	ci.draw_arc(Vector2(t, ly - 28 * sc), 6 * sc, 0, TAU, 20, Color(acc, p * 0.5), 1, true)
	_text_c(ci, Vector2(t, ly - 24 * sc), ["F", "M", "B"][lane], roundi(8 * sc), C.acc)
