class_name CineVehicles
## The machines of the cinematics: Black Hawk, Humvee, troop truck,
## patrol car, bus, ambulance, burnt APC. Hulls are painted once as lit
## frames (SpriteCache, with normal maps), so lamps, fires and strobes
## shape them like the figures; wheels, rotors, beacons and dust are
## placed live. Origin: the ground under the middle (the Black Hawk: the
## middle of the cabin), facing +x, in the units of a figure 62 tall.
## Runs inside a stage `act` layer.

const OLIVE := Color("#4d5a38")
const INK := Color(0.030, 0.032, 0.036)
const GLASS := Color("#1d2c36")


static func _p(a: Array) -> Array:
	return Props._pts(a)


static func _glass(g: VecCanvas, pts: Array, col: Color = GLASS) -> void:
	Props.part(g, pts, col, 3.0, 0.8)
	Paint.detail(g, func(t: VecCanvas) -> void:
		Paint.path(t, pts)
		t.clip()
		var a: Vector2 = pts[0]
		t.fill_style = Color(0.66, 0.80, 0.92, 0.26)
		t.begin_path()
		t.move_to(a.x + 2.0, a.y - 6.0)
		t.line_to(a.x + 9.0, a.y - 6.0)
		t.line_to(a.x - 2.0, a.y + 26.0)
		t.line_to(a.x - 9.0, a.y + 26.0)
		t.fill())


static func _rivets(g: VecCanvas, x0: float, x1: float, y: float, step: float) -> void:
	var x := x0
	while x <= x1:
		Props.dot(g, x, y, 0.7, Color(0, 0, 0, 0.55))
		Props.dot(g, x - 0.2, y - 0.3, 0.35, Color(1, 1, 1, 0.3))
		x += step


static func _seam(g: VecCanvas, pts: Array, a: float = 0.6) -> void:
	for i in pts.size() - 1:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		Props.seg(g, p.x, p.y, q.x, q.y, 0.8, Color(0, 0, 0, a))
		Props.seg(g, p.x + 0.7, p.y + 0.7, q.x + 0.7, q.y + 0.7, 0.5, Color(1, 1, 1, 0.10))


static func star(g: VecCanvas, c: Vector2, r: float, col: Color) -> void:
	g.fill_style = col
	g.begin_path()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.42
		g.line_to(c.x + cos(a) * rr, c.y + sin(a) * rr)
	g.fill()


static func wheel_frame(r: float, rim: Color, lugs: int = 6) -> SpriteCache.Frame:
	return SpriteCache.frame("veh|wheel|%.1f|%x" % [r, rim.to_rgba32()], Rect2(-r - 3, -r - 3, r * 2 + 6, r * 2 + 6), func(g: VecCanvas) -> void:
		Props.dot(g, 0, 0, r + 1.0, INK)
		# Tread blocks round the edge, so the turning shows.
		for i in 18:
			var a := TAU * i / 18.0
			Props.seg(g, cos(a) * (r - 1.6), sin(a) * (r - 1.6), cos(a) * (r + 0.7), sin(a) * (r + 0.7), 1.5, Color("#26272a"))
		g.begin_path()
		g.arc(0, 0, r - 1.2, 0, TAU)
		g.relief_volume(Vector2.ZERO, Vector2.ZERO, r)
		g.fill_style = Color("#1c1d20")
		g.fill()
		Props.dot(g, 0, 0, r * 0.62, INK)
		Props.dot(g, 0, 0, r * 0.56, rim)
		Props.dot(g, 0, 0, r * 0.40, Paint.shade(rim, -0.38))
		for i in lugs:
			var a := TAU * i / lugs
			Props.dot(g, cos(a) * r * 0.47, sin(a) * r * 0.47, r * 0.055, Paint.shade(rim, -0.6))
		Props.dot(g, 0, 0, r * 0.17, Paint.shade(rim, 0.2)), 1.6, true)


static func wheel(ci: CanvasItem, xf: Transform2D, x: float, y: float, r: float, turn: float, rim: Color = Color("#5c6048")) -> void:
	LivePaint.blit(ci, wheel_frame(r, rim), xf * Transform2D(turn, Vector2(x, y)))


static func _shadow(ci: CanvasItem, xf: Transform2D, w: float, a: float = 1.0) -> void:
	ci.draw_set_transform_matrix(xf)
	Fx.glow_ellipse(ci, Vector2(0, 1), w, w * 0.075, Fx.SHADOW, Color(1, 1, 1, a))
	Fx.glow_ellipse(ci, Vector2(0, 2), w * 0.8, w * 0.045, Fx.SHADOW, Color(1, 1, 1, a))


static func _label(ci: CanvasItem, xf: Transform2D, p: Vector2, s: String, size: int, col: Color) -> void:
	# Drawn large and scaled down: crisp in close shots too.
	ci.draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(0.25, 0.25), 0.0, p))
	var f := Style.bold()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size * 4).x
	ci.draw_string(f, Vector2(-w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size * 4, col)


# ── Patrol car ─────────────────────────────────────────────────────

static func _police_frame(open: bool) -> SpriteCache.Frame:
	return SpriteCache.frame("veh|police|%d" % int(open), Rect2(-80, -58, 160, 60), func(g: VecCanvas) -> void:
		var dark := Color("#23262d")
		var white := Color("#c9ccd0")
		Props.part(g, _p([-72, -9, -74, -22, -70, -28, -42, -32, -26, -46, -20, -48, 14, -48, 20, -46, 36, -32, 64, -27, 72, -21, 73, -9]), dark, 5.0, 1.5)
		# White doors between the pillars.
		Props.part(g, _p([-38, -10, -40, -30, -36, -32, 32, -32, 34, -28, 32, -10]), white, 5.6, 0.7)
		_glass(g, _p([-36, -33, -23, -44, -6, -45, -6, -33]))
		_glass(g, _p([-2, -45, 12, -45, 17, -43, 28, -33, -2, -33]))
		_seam(g, [Vector2(-4, -46), Vector2(-4, -10)])
		_seam(g, [Vector2(-70, -20), Vector2(71, -19)], 0.4)
		Props.flat(g, -9, -27, 5, 1.4, INK)
		Props.flat(g, 24, -27, 5, 1.4, INK)
		Props.part(g, _p([64, -25, 71, -20, 71, -16, 63, -17]), Color("#e8e2c4"), 6.0, 0.7)
		Props.box(g, -74, -25, 4, 7, Color("#8a1c18"), 6.0, 0.7)
		Props.box(g, 66, -13, 9, 4, Color("#6a6e74"), 6.4, 0.8)
		Props.box(g, -76, -13, 9, 4, Color("#6a6e74"), 6.4, 0.8)
		Props.box(g, 71, -19, 4, 11, Color("#33363c"), 7.0, 0.9)
		# The light bar's housing.
		Props.box(g, -19, -52, 32, 4, Color("#3a3d44"), 6.0, 0.8)
		for wx: float in [-46.0, 47.0]:
			g.fill_style = INK
			g.begin_path()
			g.arc(wx, -9, 13.0, PI, TAU)
			g.fill()
		if open:
			# The near door swung out, somebody's cover.
			Props.part(g, _p([-2, -33, 6, -46, 18, -46, 24, -34, 24, -4, 0, -6]), white, 8.0, 1.3)
			_glass(g, _p([2, -33, 8, -43, 16, -43, 20, -33]))
			Props.flat(g, 4, -24, 16, 1.2, Color(0, 0, 0, 0.4))
		Props.grime(g, -60, -24, 120, 12, 5), 1.6, true)


static func _car_frame(col: Color) -> SpriteCache.Frame:
	return SpriteCache.frame("veh|car|%x" % col.to_rgba32(), Rect2(-80, -56, 160, 58), func(g: VecCanvas) -> void:
		Props.part(g, _p([-70, -9, -73, -22, -68, -30, -44, -33, -26, -48, 14, -49, 36, -33, 62, -28, 71, -21, 72, -9]), col, 5.0, 1.5)
		_glass(g, _p([-38, -34, -23, -45, -6, -46, -6, -34]))
		_glass(g, _p([-2, -46, 12, -46, 28, -34, -2, -34]))
		_seam(g, [Vector2(-4, -46), Vector2(-4, -11)])
		_seam(g, [Vector2(-68, -21), Vector2(70, -20)], 0.4)
		Props.flat(g, -10, -28, 5, 1.4, INK)
		Props.flat(g, 24, -28, 5, 1.4, INK)
		Props.box(g, 65, -26, 6, 6, Color("#d8d2b4"), 6.0, 0.7)
		Props.box(g, -73, -27, 4, 7, Color("#9a1e18"), 6.0, 0.7)
		Props.box(g, -75, -13, 150, 4, Paint.shade(col, -0.45), 6.4, 0.7)
		for wx: float in [-46.0, 46.0]:
			g.fill_style = INK
			g.begin_path()
			g.arc(wx, -9, 13.0, PI, TAU)
			g.fill()
			Props.wheel(g, wx, -10, 9.4), 1.5, true)


## A parked saloon.
static func car(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float, facing: float, col: Color) -> void:
	var xf := CineCast.at(v, x, y, sc, facing)
	_shadow(ci, xf, 80.0)
	LivePaint.blit(ci, _car_frame(col), xf)
	ci.draw_set_transform_matrix(v)


## Patrol car. strobe: the clock its light bar runs on, or < 0 for dead.
static func police(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float, facing: float, strobe: float, open: bool = false) -> void:
	var xf := CineCast.at(v, x, y, sc, facing)
	_shadow(ci, xf, 84.0)
	LivePaint.blit(ci, _police_frame(open), xf)
	wheel(ci, xf, -46, -10, 9.6, 0.4, Color("#8a8e94"))
	wheel(ci, xf, 47, -10, 9.6, 1.1, Color("#8a8e94"))
	_label(ci, xf * Transform2D(Vector2(facing, 0), Vector2(0, 1), Vector2.ZERO), Vector2((14.0 if open else 12.0) * facing if open else -4.0 * facing, -15), "POLICE", 7, Color("#1b2a55"))
	if strobe >= 0.0:
		var s := strobe_state(strobe)
		ci.draw_set_transform_matrix(xf)
		ci.draw_rect(Rect2(-18, -53, 14, 4), Color("#ff2a1c") if s.x > 0.3 else Color("#5a100c"))
		ci.draw_rect(Rect2(-2, -53, 14, 4), Color("#3a6cff") if s.y > 0.3 else Color("#101c56"))
		Fx.glow(ci, Vector2(-11, -51), 26, [[0.0, Color(1, 0.35, 0.25, 0.9)], [1.0, Color(1, 0.1, 0.05, 0)]], Color(1, 1, 1, s.x))
		Fx.glow(ci, Vector2(5, -51), 26, [[0.0, Color(0.4, 0.6, 1, 0.9)], [1.0, Color(0.1, 0.25, 1, 0)]], Color(1, 1, 1, s.y))
	ci.draw_set_transform_matrix(v)


## How bright the red (x) and the blue (y) of a light bar are: two quick
## flashes of one, then of the other.
static func strobe_state(t: float) -> Vector2:
	var u := fposmod(t, 760.0)
	var pulse := func(a: float) -> float: return clampf(1.0 - absf(u - a) / 75.0, 0.0, 1.0)
	return Vector2(maxf(pulse.call(80.0), pulse.call(240.0)), maxf(pulse.call(460.0), pulse.call(620.0)))


# ── Army trucks ────────────────────────────────────────────────────

static func _humvee_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("veh|humvee", Rect2(-78, -72, 156, 74), func(g: VecCanvas) -> void:
		var c := OLIVE
		# Undercarriage.
		Props.box(g, -58, -16, 116, 6, Color("#22241d"), 1.0, 0.9)
		Props.part(g, _p([-68, -14, -70, -34, -66, -40, -52, -42, -40, -58, 12, -59, 26, -40, 62, -36, 68, -30, 68, -14]), c, 5.0, 1.5)
		# Slab sides, armour plate on the doors.
		Props.part(g, _p([-37, -14, -37, -39, -8, -39, -8, -14]), Paint.shade(c, 0.05), 6.2, 0.9)
		Props.part(g, _p([-5, -14, -5, -39, 22, -39, 24, -14]), Paint.shade(c, 0.05), 6.2, 0.9)
		_glass(g, _p([-34, -41, -34, -55, -9, -55, -9, -41]))
		_glass(g, _p([-5, -41, -5, -55, 10, -55, 20, -41]))
		_rivets(g, -34, -11, -36, 5.5)
		_rivets(g, -2, 21, -36, 5.5)
		Props.flat(g, -14, -30, 5, 1.6, INK)
		Props.flat(g, 15, -30, 5, 1.6, INK)
		# Hood vents, tow hook, lamp cage, grille.
		for i in 5:
			Props.seg(g, 34 + i * 4.4, -36.4 + i * 0.5, 36 + i * 4.4, -33 + i * 0.5, 1.0, Color(0, 0, 0, 0.55))
		Props.box(g, 62, -32, 6, 7, Color("#fff0c4"), 6.4, 0.9)
		Props.box(g, 67, -22, 6, 8, Color("#2c2f26"), 7.0, 1.0)
		Props.box(g, -73, -24, 6, 9, Color("#2c2f26"), 7.0, 1.0)
		Props.box(g, -70, -32, 3, 5, Color("#8a1a14"), 6.4, 0.6)
		# Stowage: jerry cans, rolled camouflage, spare wheel behind.
		Props.box(g, -66, -50, 11, 13, Paint.shade(c, -0.18), 7.0, 1.0)
		Props.seg(g, -63, -48, -58, -39, 0.8, Color(0, 0, 0, 0.5))
		Paint.blob(g, -46, -61, 11, 4.2, 0.04, Color("#5d5a3c"))
		Paint.blob(g, -22, -62.5, 9, 3.6, -0.05, Color("#6a6244"))
		# Camouflage patches.
		Paint.detail(g, func(t: VecCanvas) -> void:
			for q: Array in [[-24, -22, 10, 5, "#2f3a24"], [12, -20, 9, 4, "#2f3a24"], [46, -26, 11, 4, "#6a6a42"], [-54, -26, 9, 5, "#6a6a42"], [-2, -32, 6, 3, "#6a6a42"]]:
				t.fill_style = Color(Color(q[4]), 0.55)
				t.begin_path()
				t.ellipse(q[0], q[1], q[2], q[3], 0.2, 0, TAU)
				t.fill())
		star(g, Vector2(8, -25), 6.0, Color("#b9bda6"))
		for wx: float in [-44.0, 45.0]:
			g.fill_style = INK
			g.begin_path()
			g.arc(wx, -13, 16.5, PI, TAU)
			g.fill()
		Props.grime(g, -60, -30, 118, 16, 11), 1.6, true)


static func _turret_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("veh|turret", Rect2(-22, -22, 74, 26), func(g: VecCanvas) -> void:
		Props.box(g, 2, -15.5, 22, 5.5, Color("#33372e"), 5.0, 0.9)
		Props.box(g, 24, -14.2, 24, 2.2, Color("#26282a"), 5.0, 0.7)
		for i in 5:
			Props.flat(g, 27 + i * 3.4, -13.8, 1.4, 1.4, Color(0, 0, 0, 0.8))
		Props.box(g, 4, -10, 9, 7, Color("#4a4c34"), 6.0, 0.8)
		Props.part(g, _p([14, 0, 12, -19, 17, -20, 20, 0]), Paint.shade(OLIVE, 0.06), 7.0, 1.0)
		Props.box(g, -18, -4, 38, 5, Paint.shade(OLIVE, -0.12), 6.0, 1.0), 1.6, true)


## Humvee on the move: `roll` = distance driven, `bob` = its springs.
static func humvee(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float, roll: float, bob: Vector2, gunner: Dictionary = {}, now: float = 0.0) -> void:
	var xf := CineCast.at(v, x, y, sc)
	_shadow(ci, xf, 84.0)
	var body := xf * Transform2D(bob.y, Vector2(0, bob.x))
	if not gunner.is_empty():
		var gx := body * Transform2D(0.0, Vector2(0.86, 0.86), 0.0, Vector2(-24, -42))
		CineCast.puppet(ci, gx, People.soldier_look(gunner), {lean = 0.1, turn = 0.04 * sin(now / 700.0), near = Vector2(12, 7), far = Vector2(14, 8), mood = "aim"})
		LivePaint.blit(ci, _turret_frame(), body * Transform2D(0.0, Vector2(-14, -58)))
	LivePaint.blit(ci, _humvee_frame(), body)
	wheel(ci, xf, -44, -12.4, 12.4, roll / 12.4)
	wheel(ci, xf, 45, -12.4, 12.4, roll / 12.4)
	ci.draw_set_transform_matrix(v)


static func _truck_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("veh|truck", Rect2(-106, -96, 212, 98), func(g: VecCanvas) -> void:
		var c := OLIVE
		Props.box(g, -94, -22, 182, 8, Color("#22241d"), 1.0, 1.0)
		# Canvas over hoops, laced to the bed.
		Paint.shape(g, [Vector2(-98, -34), Vector2(-99, -80), Vector4(-97, -90, -86, -90), Vector2(24, -90), Vector4(34, -89, 34, -80), Vector2(34, -34)], Color("#5d5b3e"))
		Paint.detail(g, func(t: VecCanvas) -> void:
			for i in 6:
				var hx := -94.0 + i * 24.0
				Humanoid._curve(t, Vector2(hx, -36), Vector2(hx - 2.0, -66), Vector2(hx + 2.0, -88), Color(0, 0, 0, 0.42), 1.6)
				Humanoid._curve(t, Vector2(hx + 1.6, -36), Vector2(hx - 0.4, -66), Vector2(hx + 3.6, -88), Color(1, 1, 1, 0.14), 0.8)
				if i < 5:
					Humanoid._curve(t, Vector2(hx + 4, -80), Vector2(hx + 12, -70 - (i % 2) * 6), Vector2(hx + 21, -79), Color(0, 0, 0, 0.24), 1.2)
					Humanoid._curve(t, Vector2(hx + 4, -48), Vector2(hx + 12, -42), Vector2(hx + 21, -50), Color(0, 0, 0, 0.20), 1.0))
		# Bed with slats.
		Props.part(g, _p([-100, -20, -100, -38, 36, -38, 36, -20]), c, 6.0, 1.3)
		for i in 9:
			_seam(g, [Vector2(-94 + i * 15, -37), Vector2(-94 + i * 15, -21)], 0.5)
		Props.flat(g, -99, -30, 134, 1.0, Color(0, 0, 0, 0.45))
		star(g, Vector2(-32, -59), 11.0, Color("#b9bda6"))
		# Cab and hood.
		Props.part(g, _p([40, -18, 40, -72, 46, -76, 66, -76, 74, -52, 96, -47, 101, -40, 101, -18]), c, 5.6, 1.5)
		_glass(g, _p([46, -54, 46, -70, 58, -70, 58, -54]))
		_glass(g, _p([61, -54, 61, -71, 65, -71, 71, -54]))
		_seam(g, [Vector2(44, -52), Vector2(44, -22), Vector2(64, -22), Vector2(66, -52)])
		Props.flat(g, 47, -44, 5, 1.6, INK)
		for i in 5:
			Props.seg(g, 79 + i * 3.6, -48, 79 + i * 3.6, -38, 1.1, Color(0, 0, 0, 0.55))
		Props.box(g, 95, -36, 6, 8, Color("#fff0c4"), 6.4, 0.9)
		Props.box(g, 99, -26, 6, 9, Color("#2c2f26"), 7.0, 1.0)
		Props.box(g, 36, -84, 4, 34, Color("#2a2c28"), 6.0, 0.9)
		Props.box(g, -104, -32, 4, 5, Color("#8a1a14"), 6.4, 0.6)
		for wx: float in [-74.0, -42.0, 78.0]:
			g.fill_style = INK
			g.begin_path()
			g.arc(wx, -14, 17.5, PI, TAU)
			g.fill()
		Props.grime(g, -96, -36, 130, 14, 23)
		Props.grime(g, 42, -46, 56, 22, 29), 1.6, true)


static func truck(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float, roll: float, bob: Vector2) -> void:
	var xf := CineCast.at(v, x, y, sc)
	_shadow(ci, xf, 112.0)
	LivePaint.blit(ci, _truck_frame(), xf * Transform2D(bob.y, Vector2(0, bob.x)))
	for wx: float in [-74.0, -42.0, 78.0]:
		wheel(ci, xf, wx, -13.4, 13.4, roll / 13.4)
	ci.draw_set_transform_matrix(v)


# ── Black Hawk ─────────────────────────────────────────────────────

const HULL := Color("#3b4634")
## The open door, where people climb in, in the hull's units.
const DOOR := Vector2(-8, 22)


static func _hawk_frame(door: bool) -> SpriteCache.Frame:
	return SpriteCache.frame("veh|hawk|%d" % int(door), Rect2(-178, -62, 268, 112), func(g: VecCanvas) -> void:
		var c := HULL
		# Tail: boom, swept fin, stabiliser.
		Props.part(g, _p([-40, -20, -140, -14, -162, -48, -174, -50, -160, -8, -150, 0, -44, 14]), c, 4.0, 1.5)
		Props.part(g, _p([-150, -12, -128, -13, -122, -7, -152, -6]), Paint.shade(c, 0.12), 6.0, 0.9)
		_seam(g, [Vector2(-138, -13), Vector2(-134, 1)])
		_seam(g, [Vector2(-96, -17), Vector2(-94, 7)])
		Props.flat(g, -134, -3, 90, 0.9, Color(0, 0, 0, 0.35))
		# Wheels and struts.
		for q: Array in [[30.0, 30.0, 40.0, 42.0], [-128.0, 0.0, -132.0, 14.0]]:
			Props.seg(g, q[0], q[1], q[2], q[3], 4.2, INK)
			Props.seg(g, q[0], q[1], q[2], q[3], 2.4, Color("#565a52"))
			Props.wheel(g, float(q[2]), float(q[3]) + 1.0, 6.2 if q[0] > 0.0 else 4.2)
		# Cabin and nose.
		Props.part(g, [Vector2(-56, -18), Vector2(-40, -27), Vector2(38, -28), Vector4(62, -20, 72, 0), Vector4(80, 8, 76, 17), Vector4(66, 28, 44, 30), Vector2(-42, 31), Vector4(-60, 20, -56, -18)], c, 6.0, 1.7)
		# Engine housings and exhausts.
		Props.part(g, [Vector2(-54, -24), Vector4(-52, -42, -36, -43), Vector2(22, -44), Vector4(38, -40, 40, -28), Vector2(-40, -26)], Paint.shade(c, -0.08), 7.0, 1.3)
		Props.part(g, _p([-60, -38, -44, -41, -42, -29, -60, -28]), Color("#23261f"), 7.6, 1.0)
		Props.box(g, 24, -40, 8, 9, Color("#14160f"), 7.6, 0.8)
		for i in 5:
			Props.seg(g, -30 + i * 9, -41, -30 + i * 9, -30, 0.9, Color(0, 0, 0, 0.4))
		# Mast and swashplate.
		Props.box(g, -7, -52, 12, 10, Color("#2a2d28"), 6.0, 1.0)
		Props.box(g, -11, -56, 20, 5, Color("#4a4d46"), 7.0, 0.9)
		# Glass: windscreen, chin window, pilot's door.
		_glass(g, [Vector2(50, -19), Vector4(62, -12, 68, 0), Vector2(56, 2), Vector2(46, -2), Vector2(44, -20)])
		_glass(g, _p([26, -20, 40, -20, 42, 0, 26, 1]))
		_glass(g, _p([60, 12, 72, 9, 72, 17, 62, 22]))
		_seam(g, [Vector2(24, -24), Vector2(24, 26), Vector2(44, 26), Vector2(45, -2)])
		if door:
			Props.part(g, _p([-34, -17, 14, -17, 14, 25, -34, 25]), Color("#0b0d0a"), 1.0, 1.0)
			Paint.detail(g, func(t: VecCanvas) -> void:
				t.fill_style = t.linear_gradient(0, -16, 0, 24).add_stop(0, Color(0.92, 0.42, 0.20, 0.70)).add_stop(0.6, Color(0.62, 0.24, 0.10, 0.45)).add_stop(1, Color(0.25, 0.08, 0.04, 0.4))
				t.fill_rect(-33, -16, 46, 40)
				# Bench, straps, the far window.
				t.fill_style = Color(0.05, 0.05, 0.04, 0.9)
				t.fill_rect(-33, 8, 46, 4)
				for i in 4:
					t.fill_rect(-28 + i * 12, -16, 1.4, 24)
				t.fill_style = Color(0.36, 0.44, 0.56, 0.6)
				t.fill_rect(-22, -9, 11, 9)
				t.fill_rect(-2, -9, 11, 9))
			# The door slid back along the tail.
			Props.part(g, _p([-60, -16, -37, -17, -37, 25, -56, 22]), Paint.shade(c, 0.08), 8.0, 1.0)
			_glass(g, _p([-55, -11, -42, -11, -42, 1, -55, 1]))
		else:
			Props.part(g, _p([-34, -17, 14, -17, 14, 25, -34, 25]), Paint.shade(c, 0.04), 7.0, 0.9)
			_glass(g, _p([-29, -11, -13, -11, -13, 2, -29, 2]))
			_glass(g, _p([-7, -11, 9, -11, 9, 2, -7, 2]))
		_rivets(g, -52, 40, 28, 7.0)
		star(g, Vector2(-74, -5), 6.0, Color("#aeb3a0"))
		# Oil and soot trailing from the exhausts.
		Paint.detail(g, func(t: VecCanvas) -> void:
			t.fill_style = t.linear_gradient(-60, 0, -120, 0).add_stop(0, Color(0, 0, 0, 0.4)).add_stop(1, Color(0, 0, 0, 0))
			t.fill_rect(-122, -18, 62, 9)), 1.5, true)


static func _blade_tex() -> Texture2D:
	return Fx.linear([[0.0, Color(0.03, 0.03, 0.03, 0.0)], [0.08, Color(0.05, 0.05, 0.05, 0.75)], [0.9, Color(0.09, 0.09, 0.08, 0.8)], [0.93, Color(0.62, 0.58, 0.32, 0.8)], [1.0, Color(0.62, 0.58, 0.32, 0.0)]])


## Black Hawk with its cabin at (x, y). tilt: nose down when positive.
## rotor 0..1 = how fast it turns (1 = a blur).
static func hawk(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float, tilt: float, now: float, door: bool, facing: float = 1.0, crew: Array = []) -> void:
	var xf := CineCast.at(v, x, y, sc, facing, tilt * facing)
	# Tail rotor, seen flat on.
	ci.draw_set_transform_matrix(xf * Transform2D(now / 23.0, Vector2(-166, -42)))
	for i in 2:
		ci.draw_rect(Rect2(-17, -1.3, 34, 2.6) if i == 0 else Rect2(-1.3, -17, 2.6, 34), Color(0.05, 0.05, 0.05, 0.55))
	ci.draw_set_transform_matrix(xf)
	Fx.glow(ci, Vector2(-166, -42), 19, [[0.0, Color(0.1, 0.1, 0.1, 0.3)], [0.9, Color(0.16, 0.16, 0.16, 0.24)], [1.0, Color(0, 0, 0, 0)]])
	LivePaint.blit(ci, _hawk_frame(door), xf)
	if door:
		for i in mini(crew.size(), 3):
			CineCast.puppet(ci, xf * Transform2D(0.0, Vector2(0.56, 0.56), 0.0, Vector2(-26 + i * 14, 6)), People.soldier_look(crew[i]), {lean = 0.02, near = Vector2(8, 10), far = Vector2(9, 11), turn = 0.05 * sin(now / 600.0 + i)})
	_label(ci, xf * Transform2D(Vector2(facing, 0), Vector2(0, 1), Vector2.ZERO), Vector2(-104.0 * facing, -4), "OMEGA-1", 7, Color("#aeb3a0"))
	# Main rotor: a disc seen nearly edge on, with two blades caught in it.
	var hub := Vector2(-1, -57)
	ci.draw_set_transform_matrix(xf)
	Fx.glow_ellipse(ci, hub, 172, 9, [[0.0, Color(0.10, 0.10, 0.10, 0.55)], [0.8, Color(0.14, 0.14, 0.13, 0.34)], [0.97, Color(0.30, 0.30, 0.24, 0.30)], [1.0, Color(0, 0, 0, 0)]])
	var bt := _blade_tex()
	for i in 4:
		var a := now / 41.0 + i * PI / 2.0
		var l := cos(a) * 170.0
		var h := 4.6 - 2.0 * absf(sin(a))
		ci.draw_set_transform_matrix(xf * Transform2D(sin(a) * 0.035, hub))
		ci.draw_texture_rect(bt, Rect2(0, -h / 2.0, l, h), false, Color(1, 1, 1, 0.35 + 0.6 * absf(cos(a))))
	ci.draw_set_transform_matrix(xf)
	ci.draw_rect(Rect2(hub.x - 7, hub.y - 3, 14, 6), Color("#1b1d19"))
	# Position lights.
	var on := 1.0 if fposmod(now, 1000.0) < 130.0 else 0.0
	Fx.glow(ci, Vector2(-170, -51), 16, [[0.0, Color(1, 0.4, 0.3, 1)], [1.0, Color(1, 0.05, 0.02, 0)]], Color(1, 1, 1, 0.25 + 0.75 * on))
	Fx.glow(ci, Vector2(70, 22), 11, [[0.0, Color(0.5, 1, 0.6, 1)], [1.0, Color(0.1, 1, 0.3, 0)]], Color(1, 1, 1, 0.75))
	ci.draw_set_transform_matrix(v)


# ── Civilian and burnt ─────────────────────────────────────────────

static func _bus_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("veh|bus", Rect2(-140, -88, 280, 92), func(g: VecCanvas) -> void:
		var c := Color("#a8822c")
		Props.part(g, _p([-134, -14, -134, -76, -128, -82, 124, -82, 132, -74, 134, -44, 134, -14]), c, 5.0, 1.6)
		for i in 8:
			var bx := -126.0 + i * 28.0
			_glass(g, _p([bx, -72, bx + 23, -72, bx + 23, -48, bx, -48]), Color("#1a1512") if i % 3 == 1 else GLASS)
			if i % 3 == 1:
				Props.seg(g, bx + 3, -70, bx + 14, -52, 0.7, Color(1, 1, 1, 0.4))
				Props.seg(g, bx + 14, -52, bx + 20, -66, 0.6, Color(1, 1, 1, 0.35))
		_glass(g, _p([104, -72, 128, -72, 131, -40, 104, -40]))
		Props.flat(g, -133, -44, 236, 2.4, INK)
		Props.flat(g, -133, -28, 266, 2.0, INK)
		_rivets(g, -128, 100, -36, 9.0)
		Props.box(g, 128, -26, 7, 8, Color("#d8d0a8"), 6.0, 0.8)
		Paint.detail(g, func(t: VecCanvas) -> void:
			t.fill_style = t.linear_gradient(-60, 0, 40, 0).add_stop(0, Color(0, 0, 0, 0)).add_stop(0.5, Color(0, 0, 0, 0.6)).add_stop(1, Color(0, 0, 0, 0))
			t.fill_rect(-60, -81, 100, 60)
			t.stroke_style = Color("#5a0d0a", 0.8)
			t.line_width = 3.0
			for k in 4:
				Humanoid._seg(t, Vector2(62 + k * 4, -47), Vector2(64 + k * 4.4, -31 + k * 2)))
		for wx: float in [-88.0, 84.0]:
			g.fill_style = INK
			g.begin_path()
			g.arc(wx, -13, 18, PI, TAU)
			g.fill()
			Props.wheel(g, wx, -10, 13)
		Props.grime(g, -130, -40, 260, 22, 41), 1.3, true)


static func bus(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float, rot: float = 0.0) -> void:
	var xf := CineCast.at(v, x, y, sc, 1.0, rot)
	_shadow(ci, xf, 150.0)
	LivePaint.blit(ci, _bus_frame(), xf)
	ci.draw_set_transform_matrix(v)


## The convoy's APC after the ambush: hull open to the fire.
static func _wreck_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("veh|apcwreck", Rect2(-130, -96, 262, 104), func(g: VecCanvas) -> void:
		var c := Color("#4a3a2c")
		# Barrel bent across the roof.
		Paint.tube(g, [Vector3(-6, -72, 4.2), Vector3(44, -84, 3.6), Vector3(82, -70, 3.0)] as Array[Vector3], Color("#2c2a28"))
		Props.part(g, _p([-34, -64, -26, -80, 22, -80, 32, -64]), Paint.shade(c, -0.1), 6.0, 1.4)
		Props.part(g, _p([-116, -8, -118, -38, -104, -62, 52, -66, 104, -42, 112, -20, 104, -6]), c, 5.0, 1.8)
		# Torn side: the fire inside shows.
		Props.part(g, _p([-72, -52, -44, -58, -30, -50, -10, -56, 4, -44, -4, -30, -28, -24, -56, -28, -76, -38]), Color("#100805"), 1.0, 1.3)
		Paint.detail(g, func(t: VecCanvas) -> void:
			t.fill_style = t.radial_gradient(-36, -34, 2, -36, -38, 34).add_stop(0, Color(1.0, 0.78, 0.30, 1)).add_stop(0.4, Color(1.0, 0.42, 0.10, 0.9)).add_stop(1, Color(0.5, 0.08, 0.02, 0))
			t.begin_path()
			for q: Vector2 in [Vector2(-70, -50), Vector2(-44, -56), Vector2(-30, -48), Vector2(-10, -54), Vector2(2, -43), Vector2(-6, -31), Vector2(-28, -26), Vector2(-56, -30)]:
				t.line_to(q.x, q.y)
			t.fill()
			# Scorching, bubbled paint, rust.
			for i in 16:
				t.fill_style = Color(0.02, 0.015, 0.012, 0.35)
				t.begin_path()
				t.ellipse(-100 + CineAir.rnd(i, 1) * 200, -58 + CineAir.rnd(i, 2) * 48, 5 + 14 * CineAir.rnd(i, 3), 3 + 6 * CineAir.rnd(i, 4), CineAir.rnd(i, 5), 0, TAU)
				t.fill()
			for i in 26:
				t.fill_style = Color(0.62, 0.30, 0.12, 0.35)
				t.fill_rect(-104 + CineAir.rnd(i, 6) * 206, -58 + CineAir.rnd(i, 7) * 48, 1.5 + 4 * CineAir.rnd(i, 8), 1.0))
		Props.box(g, 60, -44, 22, 5, Color("#0c0a08"), 6.0, 0.8)
		Props.box(g, 20, -40, 10, 14, Color("#33291f"), 6.4, 0.8)
		star(g, Vector2(46, -24), 9.0, Color("#8f8a78"))
		_rivets(g, -106, 98, -12, 10.0)
		# Tyres burnt to the rims, the hull sitting low.
		for wx: float in [-88.0, -46.0, 4.0, 52.0, 88.0]:
			Props.dot(g, wx, -4, 13, INK)
			Props.dot(g, wx, -5, 10, Color("#2a201a"))
			Props.dot(g, wx, -5, 6.5, Color("#544234"))
			Props.dot(g, wx, -5, 2.4, INK), 1.5, true)


static func wreck(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float, rot: float = 0.0) -> void:
	var xf := CineCast.at(v, x, y, sc, 1.0, rot)
	_shadow(ci, xf, 134.0)
	LivePaint.blit(ci, _wreck_frame(), xf)
	ci.draw_set_transform_matrix(v)
