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
	return SpriteCache.frame("bar|%d" % stage, BOX_BAR, func(g: VecCanvas) -> void: _paint_barricade(g, stage), 1.8, true)


## A weathered plank from a to b, h thick: grain, a lit top edge, nails.
static func _plank(g: VecCanvas, a: Vector2, b: Vector2, h: float, col: Color, seed: int, broken: bool = false) -> void:
	var u := (b - a).normalized()
	var n := Vector2(-u.y, u.x) * h / 2.0
	var pts: Array = [a - n, b - n, b + n, a + n]
	if broken:
		var m := a.lerp(b, 0.62)
		pts = [a - n, m - n + u * 1.4, m - n * 0.2 - u * 0.8, m + n * 0.3 + u * 2.2, m + n - u * 1.6, a + n]
	Paint.shape(g, pts, col, false, true)
	Paint.detail(g, func(c: VecCanvas) -> void:
		c.stroke_style = Color(Paint.shade(col, -0.45), 0.55)
		c.line_width = 0.45
		var l := a.distance_to(b) * (0.55 if broken else 0.92)
		for i in 2:
			var o := n * (-0.35 + i * 0.65)
			var s0 := a + u * (1.0 + (seed * 3 + i * 5) % 5) + o
			c.begin_path()
			c.move_to(s0.x, s0.y)
			var q := a + u * l * 0.5 + o * 1.4
			var e := a + u * l + o * 0.7
			c.quad_to(q.x, q.y, e.x, e.y)
			c.stroke()
		c.stroke_style = Color(Paint.shade(col, 0.4), 0.5)
		Humanoid._seg(c, a - n * 0.75 + u, a - n * 0.75 + u * l)
		c.fill_style = Color("#1a1714")
		for t: float in [1.8, l - 0.8]:
			var k := a + u * t
			c.begin_path()
			c.arc(k.x, k.y, 0.55, 0.0, TAU)
			c.fill())


static func _paint_barricade(g: VecCanvas, stage: int) -> void:
	var GY := float(World.GY)
	var ly := func(l: int) -> float: return World.lane_y(l) - GY
	# Beams running into the depth between the three sections.
	for i in 2:
		var y0: float = ly.call(2 - i)
		var k0 := World.lane_sc(2 - i)
		var y1: float = ly.call(1 - i)
		var k1 := World.lane_sc(1 - i)
		for side: float in [-14.0, 13.0]:
			for h: float in [18.0, 8.0]:
				Paint.limb(g, side * k0, y0 - h * k0, 1.5 * k0, side * k1, y1 - h * k1, 1.8 * k1, Color("#3e2c18"))
	for lane: int in [2, 1, 0]:
		var sc := World.lane_sc(lane)
		g.save()
		g.translate(0, ly.call(lane))
		g.scale(sc, sc)
		var seed := lane * 7 + 3
		var tone := [Color("#5e4526"), Color("#4e3a22"), Color("#6a5030"), Color("#574026")]
		# Sharpened stakes leaning at the street.
		for i in 2:
			var bx := -6.0 + i * 13.0
			Paint.limb(g, bx - 6.0, -1.0, 1.7, bx + 7.0, -21.0 - i * 2.0, 1.2, Color("#4a3620"))
			Paint.shape(g, [Vector2(bx + 6.2, -21.6 - i * 2.0), Vector2(bx + 10.4, -27.4 - i * 2.0), Vector2(bx + 8.2, -20.2 - i * 2.0)], Color("#8a7048"))
		# Posts and planks; the damage takes planks away.
		for px: float in [-14.0, 14.0]:
			_plank(g, Vector2(px, -24.0), Vector2(px + 0.4, 0.5), 3.6, Color("#40301c"), seed)
		var rows := [[-19.4, 0.8, 0], [-14.0, -0.6, 1], [-8.4, 0.5, 2], [-3.0, -0.3, 3]]
		for r: Array in rows:
			var i: int = r[2]
			var y: float = r[0]
			if stage == 2 and i == (lane + 1) % 4:
				continue
			_plank(g, Vector2(-16.6, y + float(r[1])), Vector2(16.6, y - float(r[1])), 4.7, tone[(i + lane) % 4], seed + i, stage >= 1 and i == (lane + 2) % 4)
		_plank(g, Vector2(-13.0, -2.0), Vector2(12.0, -20.6), 3.4, Color("#6e5434"), seed + 5, stage == 2 and lane != 1)
		if stage >= 1:
			# Claw marks and old blood.
			Paint.detail(g, func(c: VecCanvas) -> void:
				c.stroke_style = Paint.rgba(214, 180, 130, 0.45)
				c.line_width = 0.6
				for i in 3:
					Humanoid._seg(c, Vector2(4.0 + i * 1.8, -17.0), Vector2(1.6 + i * 1.8, -8.0 - i))
				Zombies._stain(c, Vector2(7.0, -11.0), 5.0 + stage * 1.5, 0.75))
		if lane == 0:
			for b: Array in [[-11, 0, 9.5, 4.4, 0.02, "#574a34"], [6, 0.6, 10.5, 4.6, -0.03, "#4e432e"], [18, -0.4, 7.5, 4.0, 0.06, "#5c4f38"]]:
				People.sandbag(g, float(b[0]), float(b[1]), float(b[2]), float(b[3]), float(b[4]), Color(b[5]))
			# Coiled wire along the top.
			g.stroke_style = Paint.rgba(20, 20, 18, 0.9)
			for w: Array in [[1.5, Paint.rgba(14, 14, 12, 0.85)], [0.6, Color("#8a8c88")]]:
				g.line_width = w[0]
				g.stroke_style = w[1]
				g.begin_path()
				for i in 5:
					var cx := -13.0 + i * 6.4
					g.move_to(cx + 4.0, -25.0)
					g.ellipse(cx, -25.0, 4.0, 3.4, 0.0, 0.0, TAU)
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

const BOX_TURRET := Rect2(-26, -18, 66, 32)


## The mount (sandbags, tripod, ammunition box) and the gun that recoils
## on it.
static func turret_frame(gun: bool) -> SpriteCache.Frame:
	return SpriteCache.frame("tur|%d" % int(gun), BOX_TURRET, func(g: VecCanvas) -> void:
		if gun:
			g.save()
			var M := Weapons.METAL
			var P := Weapons.POLY
			g.scale(0.6, 0.6)
			g.translate(0.0, -9.0)
			Weapons._part(g, [Vector2(-22, -3), Vector2(-12, -5), Vector2(-12, 4), Vector2(-22, 5)], P, -5.0, 5.0)
			Weapons._part(g, [Vector2(-12, -8), Vector2(16, -8), Vector2(16, 5), Vector2(-12, 5)], M, -8.0, 5.0)
			Weapons._part(g, [Vector2(-9, -11), Vector2(12, -11), Vector2(14, -8), Vector2(-10, -8)], M, -11.0, -8.0)
			Weapons._part(g, [Vector2(16, -7), Vector2(40, -7), Vector2(40, 2), Vector2(16, 2)], P, -7.0, 2.0)
			g.fill_style = Color(0, 0, 0, 0.7)
			for i in 7:
				g.fill_rect(18 + i * 3.1, -5.0, 1.5, 5.0)
			Weapons._part(g, [Vector2(40, -4.6), Vector2(56, -4.6), Vector2(56, -0.6), Vector2(40, -0.6)], M, -4.6, -0.6)
			Weapons._part(g, [Vector2(55, -6), Vector2(61, -6), Vector2(61, 0.8), Vector2(55, 0.8)], P, -6.0, 0.8)
			Weapons._part(g, [Vector2(38, -11), Vector2(40, -11), Vector2(40.6, -7), Vector2(37.4, -7)], M, -11.0, -7.0)
			Weapons._spec(g, -11.0, -7.4, 15.0, 0.4)
			g.restore()
			return
		for l: Array in [[-9.0, 7.0], [10.0, 7.0], [1.0, 8.0]]:
			Paint.tube(g, [Vector3(0.0, -3.0, 1.1), Vector3(l[0], l[1], 0.8)] as Array[Vector3], Color("#33342e"), false, 0.6)
		Paint.shape(g, [Vector2(-3, -4), Vector2(4, -4), Vector2(3, 1), Vector2(-2, 1)], Color("#2e302a"))
		# Ammunition box and the belt climbing to the feed.
		Paint.shape(g, [Vector2(-15, -5), Vector2(-7, -5), Vector2(-7, 3), Vector2(-15, 3)], Color("#48502f"))
		Paint.line(g, [Vector2(-14.4, -2.6), Vector2(-7.6, -2.6)] as Array[Vector2], Paint.INNER, 0.6)
		Paint.detail(g, func(c: VecCanvas) -> void:
			for i in 7:
				var t := i / 6.0
				var q := Vector2(-10.0, -5.4).lerp(Vector2(-1.6, -7.0), t) + Vector2(0, -2.4 * sin(t * PI))
				c.fill_style = Color("#4a3610")
				c.fill_rect(q.x - 0.75, q.y - 1.5, 1.5, 3.0)
				c.fill_style = Color("#c89a38")
				c.fill_rect(q.x - 0.4, q.y - 1.3, 0.8, 2.4))
		People.sandbag(g, -13.0, 7.0, 10.5, 4.4, 0.03, Color("#574a34"))
		People.sandbag(g, 8.0, 7.4, 11.5, 4.4, -0.03, Color("#4e432e"))
		People.sandbag(g, 21.0, 6.8, 7.0, 3.8, 0.05, Color("#5a4d36")), 2.0, true)


static func d_turret(ci: CanvasItem, view: Transform2D, t: Dictionary, now: float, alpha: float = 1.0) -> void:
	var x := float(t["x"])
	var y := float(t.get("y", World.GY - 50))
	var xf := view * Transform2D(0.0, Vector2(x, y))
	var a := Color(1, 1, 1, alpha)
	var last := float(t.get("lastShot", 0.0))
	var recoil := absf(sin(now / 28.0)) * 1.8 if now - last < 100 else 0.0
	LivePaint.blit(ci, turret_frame(true), xf * Transform2D(0.0, Vector2(-recoil, 0.0)), 0.0, a)
	LivePaint.blit(ci, turret_frame(false), xf, 0.0, a)
	ci.draw_set_transform_matrix(xf)
	if last > 0.0 and now - last < 800.0 and now >= last:
		Fx.barrel_smoke(ci, Vector2(37, -7), now - last, "mg", last)
		if now - last < 90:
			Fx.muzzle_flash(ci, 37 - recoil, -7, 14, 1.0 - (now - last) / 90.0, "mg", last)
	ci.draw_set_transform_matrix(view)
	_text_c(ci, Vector2(x, y + 17), "MG", 7, C.acc * a)


# ── Bullets and effects (dBlt, dFx) ────────────────────────────────

const TRACER := [[0.0, Color(1, 200 / 255.0, 0, 0)], [1.0, Color("#ffee44")]]
const TRACER_H := [[0.0, Color(1, 200 / 255.0, 0, 0)], [1.0, Color("#ff7733")]]
const SPIT := [[0.0, Color(120 / 255.0, 200 / 255.0, 40 / 255.0, 0)], [1.0, Color(160 / 255.0, 240 / 255.0, 80 / 255.0, 0.85)]]


static func d_blt(ci: CanvasItem, view: Transform2D, b: Dictionary) -> void:
	ci.draw_set_transform_matrix(view * Transform2D(atan2(float(b["dy"]), float(b["dx"])), Vector2(b["x"], b["y"])))
	if b.get("spit", false):
		# A stretched gob trailing drops.
		Fx.glow(ci, Vector2.ZERO, 9.0, SPIT_GLOW)
		ci.draw_texture_rect(Fx.linear(SPIT), Rect2(-15, -1.8, 15, 3.6), false)
		LivePaint.ellipse(ci, 0, 0, 3.8, 2.6, 0.0, Color("#7fb63a"))
		LivePaint.ellipse(ci, 0.8, -0.6, 1.9, 1.1, 0.0, Color("#d8ff9a"))
		ci.draw_circle(Vector2(-7.5, 1.0), 1.3, Color("#8cc444"))
		ci.draw_circle(Vector2(-11.5, -0.8), 0.9, Color("#8cc444"))
		return
	var hot: bool = b.get("hostile", false)
	ci.draw_texture_rect(Fx.linear(TRACER_H if hot else TRACER), Rect2(-30, -1.5, 31, 3), false, Color(1, 1, 1, 0.5))
	ci.draw_texture_rect(Fx.linear(TRACER_H if hot else TRACER), Rect2(-22, -0.7, 24, 1.4), false)
	ci.draw_rect(Rect2(-5, -0.5, 7, 1.0), Color("#fff8e0"))


const SPIT_GLOW := [[0.0, Color(0.6, 1.0, 0.3, 0.5)], [1.0, Color(0.4, 0.9, 0.2, 0.0)]]
const BLAST_CORE := [[0.0, Color(1.0, 0.97, 0.85, 1.0)], [0.3, Color(1.0, 0.8, 0.35, 0.9)], [0.65, Color(1.0, 0.42, 0.1, 0.55)], [1.0, Color(0.8, 0.2, 0.05, 0.0)]]
const BLAST_MS := 720.0


## A repeatable 0..1 number for particle i of the effect e.
static func _r(e: Dictionary, i: int, k: int) -> float:
	return fposmod(sin(float(e["at"]) * 0.0137 + float(e["x"]) * 1.7 + i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


## Where a casing is `t` seconds after leaving the gun: it arcs, bounces
## twice and lies still.
static func _casing_at(e: Dictionary, t: float, ground: float) -> Vector3:
	var y0 := float(e["y"])
	var vx := float(e["vx"]) * (28.0 + 20.0 * _r(e, 0, 1))
	var vy := -(44.0 + 30.0 * _r(e, 0, 2))
	var g := 420.0
	var x := float(e["x"])
	var gy := ground + 1.0 + 4.0 * _r(e, 0, 3)
	for hop in 3:
		var c := gy - y0
		var land := (-vy + sqrt(maxf(0.0, vy * vy + 2.0 * g * c))) / g
		if t < land or hop == 2:
			var q := minf(t, land)
			return Vector3(x + vx * q, y0 + vy * q + 0.5 * g * q * q, t * 16.0 if t < land else 0.0)
		t -= land
		x += vx * land
		y0 = gy
		vy = -(vy + g * land) * 0.34
		vx *= 0.5
	return Vector3(x, gy, 0.0)


## Marks an effect leaves behind (blood, casings), added once.
static func leave_mark(e: Dictionary, now: float, ground: float) -> void:
	var kind: String = e["type"]
	if kind != "blood" and kind != "shell" and kind != "blast":
		return
	if now - float(e["at"]) < float(e["dur"]) * 0.7 or not Decals.first_seen(e):
		return
	var seed := int(_r(e, 1, 4) * 4096.0)
	match kind:
		"blood": Decals.blood(float(e["x"]) + 14.0 * (_r(e, 2, 1) - 0.4), ground + 1.0 + 5.0 * _r(e, 2, 2), 13.0 + 14.0 * _r(e, 2, 3), seed)
		"shell":
			var q := _casing_at(e, 2.0, ground)
			Decals.casing(q.x, q.y, seed)
		"blast":
			for i in 3:
				Decals.blood(float(e["x"]) + 60.0 * (_r(e, i, 5) - 0.5), ground + 4.0 * _r(e, i, 6), 20.0 + 16.0 * _r(e, i, 7), seed + i)


## Effects in world space. `ground`: the ground line under the effect
## (drops and casings land there).
static func d_fx(ci: CanvasItem, view: Transform2D, e: Dictionary, now: float, ground: float = INF) -> void:
	var life := (now - float(e["at"])) / float(e["dur"])
	if life >= 1.0 or life < 0.0:
		return
	var a := 1.0 - life
	var x := float(e["x"])
	var y := float(e["y"])
	if ground == INF:
		ground = y + 28.0
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(x, y)))
	match e["type"]:
		"blood":
			# A burst torn open along the shot, a mist that hangs, then drops
			# drawn out along their flight.
			var base := view * Transform2D(0.0, Vector2(x, y))
			var dir0 := Vector2.ZERO
			for d: Dictionary in e["drops"]:
				dir0 += Vector2(float(d["vx"]), float(d["vy"]) * 0.8)
			var mist := minf(1.0, life * 2.0)
			if mist < 1.0:
				Fx.puff(ci, int(x), Vector2(signf(dir0.x) * 7.0 * mist, -2.0 + 3.0 * mist), 5.0 + 9.0 * mist, Color(0.46, 0.05, 0.04, 0.62 * (1.0 - mist)))
			var burst := life * 3.2
			if burst < 1.0:
				var k := 0.35 + 0.55 * sqrt(burst)
				ci.draw_set_transform_matrix(base * Transform2D(dir0.angle() + 0.5 * burst * signf(dir0.x), Vector2(k, k * (1.0 - 0.25 * burst)), 0.0, Vector2.ZERO))
				var f := Fx.splat_frame(int(_r(e, 3, 1) * 3.0))
				ci.draw_texture_rect(f.tex, f.rect(), false, Color(1, 1, 1, minf(1.0, (1.0 - burst) * 2.0)))
				ci.draw_set_transform_matrix(base)
			var fall := life * life * 30
			for d: Dictionary in e["drops"]:
				var v := Vector2(float(d["vx"]) * 24, float(d["vy"]) * 17)
				var p := Vector2(float(d["x"]), float(d["y"])) + v * life + Vector2(0, fall)
				if y + p.y > ground + 3.0:
					continue
				var dir := (v + Vector2(0, life * 60)).limit_length(30.0) * 0.13
				var r := 0.5 + float(d["r"]) * (0.42 - life * 0.2)
				var al := minf(1.0, a * 1.7)
				ci.draw_line(p - dir, p + dir * 0.5, Color(0.36, 0.02, 0.02, al), r * 1.7, true)
				ci.draw_line(p - dir * 0.2, p + dir * 0.35, Color(0.7, 0.1, 0.07, al), r * 0.8, true)
		"shell":
			var q := _casing_at(e, life * float(e["dur"]) / 1000.0, ground)
			ci.draw_set_transform_matrix(view * Transform2D(q.z, Vector2(q.x, q.y)))
			ci.draw_rect(Rect2(-2.1, -1.0, 4.2, 2.0), Color("#3a2a0e"))
			ci.draw_rect(Rect2(-1.8, -0.75, 3.2, 1.0), Color("#d0a048"))
		"txt":
			var p := Vector2(0, -34.0 * (1.0 - a * a))
			var size := roundi(13 - life * 3)
			var al := minf(1.0, a * 1.8)
			_text_c(ci, p + Vector2(0.8, 1.0), str(e["v"]), size, Color(0, 0, 0, al * 0.75))
			_text_c(ci, p, str(e["v"]), size, Color(Color(e.get("col", "#fff")), al))
		"slash":
			# The arc of the blade, thinning as it passes.
			var t0 := -1.9 + life * 1.5
			var pts := PackedVector2Array()
			var inner := PackedVector2Array()
			for i in 11:
				var t := t0 + i / 10.0 * 1.7
				var w := sin(i / 10.0 * PI) * 4.4 * a
				pts.append(Vector2(cos(t) * 17.0, sin(t) * 15.0))
				inner.append(Vector2(cos(t) * (17.0 - w), sin(t) * (15.0 - w)))
			inner.reverse()
			inner.remove_at(inner.size() - 1)
			inner.remove_at(0)
			pts.append_array(inner)
			if a > 0.06:
				ci.draw_colored_polygon(pts, Color(1.0, 0.95, 0.82, a * 0.85))
		"hit":
			# Sparks thrown back from the point of impact, a wisp of smoke.
			Fx.glow(ci, Vector2.ZERO, 11.0 * (0.6 + 0.4 * a), Fx.HALO, Color(1, 1, 1, a))
			for i in 6:
				var t := _r(e, i, 8) * TAU
				var u := Vector2(cos(t), sin(t) * 0.8 - 0.25)
				var l := 7.0 + 17.0 * _r(e, i, 9) * _r(e, i, 9)
				var o := u * l * (1.0 - a * a) + Vector2(0, 9.0 * life * life)
				ci.draw_line(o, o + u * (3.0 + l * 0.3) * a, Color(1.0, 0.78 - 0.3 * life, 0.36 * a, a), 0.9, true)
			if a > 0.5:
				ci.draw_circle(Vector2.ZERO, 2.6 * a, Color(1, 0.96, 0.85, a))
			Fx.puff(ci, int(y), Vector2(0, -6.0 * life), 4.0 + 6.0 * life, Color(0.55, 0.53, 0.5, 0.3 * a))
		"blast":
			_d_blast(ci, view, e, now, x, y)


## An explosion: one white frame, a fireball that tears into lobes and
## sinks into its own smoke, a shock ring along the ground, thrown earth
## and sparks, then the column rolling up.
static func _d_blast(ci: CanvasItem, view: Transform2D, e: Dictionary, now: float, x: float, y: float) -> void:
	var base := view * Transform2D(0.0, Vector2(x, y))
	var age := now - float(e["at"])
	var t := age / float(e["dur"])
	var R := float(e.get("r", 90.0)) * 0.55
	var s := age / 1000.0
	# Dust running outwards.
	var ring := minf(1.0, t * 1.8)
	if ring < 1.0:
		var rk := 1.0 - (1.0 - ring) * (1.0 - ring)
		Fx.glow_ellipse(ci, Vector2(0, 2), R * (0.5 + 1.6 * rk), R * 0.2 * (0.6 + rk), DUST_RING, Color(1, 1, 1, 1.0 - ring))
	# Smoke, the lower billows still lit by the fire.
	var n := ceili(9 * Gfx.particles())
	var heat := maxf(0.0, 1.0 - t * 1.7)
	for i in n:
		var k := smoothstep(0.0, 1.0, t)
		var h := (i + 0.5) / n
		var a := i * 2.4 + _r(e, i, 1)
		var c := Vector2(cos(a) * R * (0.2 + 0.42 * sqrt(t)) * (1.15 - 0.6 * h), -8.0 - R * h * (0.3 + 1.15 * k) + sin(a) * 4.0)
		var dark := 0.34 + 0.2 * _r(e, i, 3)
		var warm := heat * (1.0 - h * 0.6)
		Fx.stamp(ci, Fx.smoke_frame(i % 3), base, c, R * (0.26 + 0.36 * sqrt(t)) * (0.85 + 0.3 * _r(e, i, 2)), a + t * (0.9 if i % 2 else -0.9),
			Color(dark + 0.55 * warm, dark * 0.95 + 0.2 * warm, dark * 0.9, 0.9 * (1.0 - t * t) * minf(1.0, t * 7.0)))
	# Fire.
	var f := 1.0 - minf(1.0, t * 1.75)
	if f > 0.0:
		var grow := 1.0 - f * f
		ci.draw_set_transform_matrix(base)
		Fx.glow(ci, Vector2(0, -12), R * (1.1 + 0.5 * grow), BLAST_CORE, Color(1, 1, 1, f * f * 0.75))
		for i in 5:
			var a := i / 5.0 * TAU + _r(e, i, 4) * 1.4
			var c := Vector2(cos(a) * R * 0.44 * grow, -12.0 + sin(a) * R * 0.24 * grow - 20.0 * grow * (0.5 + _r(e, i, 7)))
			var left := clampf(f * 2.2 - 0.3 * _r(e, i, 6), 0.0, 1.0)
			Fx.stamp(ci, Fx.fire_frame(i % 3), base, c, R * (0.3 + 0.3 * grow) * (0.6 + 0.4 * left), a + 1.4 * grow, Color(1.0, 0.5 + 0.5 * f, 0.4 + 0.6 * f, left))
		ci.draw_set_transform_matrix(base)
		if t < 0.09:
			# The flash itself.
			Fx.glow(ci, Vector2(0, -10), R * 0.95, BLAST_CORE)
			Fx.glow_ellipse(ci, Vector2(0, -10), R * 1.25, R * 0.14, BLAST_CORE)
	ci.draw_set_transform_matrix(base)
	# Clods and sparks on their arcs.
	for i in ceili(18 * Gfx.particles()):
		var a := -PI * (0.1 + 0.8 * _r(e, i, 5))
		var v := 80.0 + 150.0 * _r(e, i, 6)
		var p := Vector2(cos(a) * v * s, -8.0 + sin(a) * v * s + 250.0 * s * s)
		if p.y > 3.0:
			continue
		var vel := Vector2(cos(a) * v, sin(a) * v + 500.0 * s)
		if i % 3:
			ci.draw_line(p, p - vel * 0.045 * (1.0 - t * 0.6), Color(1.0, 0.78 - 0.5 * t, 0.34 * (1.0 - t), 1.0 - t), 1.3 - 0.6 * t, true)
		else:
			var q := vel.normalized() * (1.2 + 1.6 * _r(e, i, 8))
			ci.draw_line(p - q, p + q, Color(0.1, 0.08, 0.06, 1.0 - t * t), 2.0 + 1.4 * _r(e, i, 9))


const DUST_RING := [[0.0, Color(0.6, 0.5, 0.36, 0.0)], [0.66, Color(0.6, 0.5, 0.36, 0.3)], [0.86, Color(0.78, 0.68, 0.5, 0.6)], [1.0, Color(0.5, 0.42, 0.3, 0.0)]]


## Embers from the burning city drifting over the street, and ash.
static func d_air(ci: CanvasItem, view: Transform2D, cam: float, now: float) -> void:
	ci.draw_set_transform_matrix(view)
	var W := float(World.CW) + 80.0
	for i in ceili(22 * Gfx.particles()):
		var sp := 0.010 + (i % 5) * 0.004
		var life := fposmod(now * sp * 0.011 + i * 0.377, 1.0)
		var x := cam - 40.0 + fposmod(i * 131.7 + now * sp - cam * 0.7, W)
		var y := World.GY - 20.0 - life * 260.0 + sin(now / 700.0 + i * 2.1) * 9.0
		var f := sin(life * PI) * (0.65 + 0.35 * sin(now / 90.0 + i))
		if i % 3 == 0:
			ci.draw_rect(Rect2(x, y, 1.3, 1.0), Color(0.5, 0.5, 0.52, 0.3 * f))
		else:
			ci.draw_rect(Rect2(x, y, 1.4, 1.4), Color(1.0, 0.5 + 0.2 * f, 0.18, 0.9 * f))


# ── Siege events (render/siegeEvents.js) ───────────────────────────

static func _marker(ci: CanvasItem, x: float, y: float, label: String, col: Color, now: float) -> void:
	var b := sin(now / 160.0) * 3
	_text_c(ci, Vector2(x, y - 14 + b), label, 9, col)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 5, y - 9 + b), Vector2(x + 5, y - 9 + b), Vector2(x, y - 3 + b)]), col)


static func crate_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("crate", Rect2(-15, -13, 30, 24), func(g: VecCanvas) -> void:
		Paint.shape(g, [Vector2(-12, -10), Vector2(12, -10), Vector2(12, 8), Vector2(-12, 8)], Color("#4c4a2c"))
		for y: float in [-7.4, -2.0, 3.6]:
			_plank(g, Vector2(-12, y), Vector2(12, y), 5.2, Color("#57532f"), int(y) + 9)
		for x: float in [-10.4, 10.4]:
			_plank(g, Vector2(x, -10.4), Vector2(x, 8.4), 3.2, Color("#454124"), 3)
		Paint.plate(g, [Vector2(-1.4, -10.6), Vector2(1.4, -10.6), Vector2(1.4, 8.6), Vector2(-1.4, 8.6)], Color("#23241c"), 6.0), 2.5, true)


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
