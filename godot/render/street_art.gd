class_name StreetArt
## Things standing or lying in a street, painted into the scenery
## (Scenery.Pen) of the siege and the sorties: wrecks, lamp posts,
## rubble, barrels, barriers, puddles, craters, road wear. Origin: the
## point on the ground; `s` scales them. Scenery is kept darker and
## greyer than anything the player can use.

const INK := Color(0.035, 0.035, 0.045)


static func _c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


static func _pts(a: Array, s: float = 1.0) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(0, a.size(), 2):
		o.append(Vector2(float(a[i]) * s, float(a[i + 1]) * s))
	return o


# ── Vehicles ───────────────────────────────────────────────────────

## A wrecked car, side on. kind 0 saloon, 1 van, 2 pickup; `burnt`:
## stripped by fire.
static func wreck(p: Scenery.Pen, x: float, y: float, s: float, seed: int, kind: int = 0, burnt: bool = false, col: Color = Color(0, 0, 0, 0)) -> void:
	var r := Skyline.rng(seed)
	var paints := [_c(88, 48, 40), _c(52, 66, 82), _c(86, 84, 74), _c(58, 70, 54), _c(98, 78, 44)]
	var body: Color = paints[r.randi() % paints.size()] if col.a == 0.0 else col
	if burnt:
		body = _c(56, 42, 34)
	p.glow(x, y + 1, 44 * s, 5.5 * s, Color(0, 0, 0, 0.75), false)
	p.save()
	p.at(x, y, s * (1.0 if r.randf() < 0.5 else -1.0), s, rfn(r, 0.02))
	var hull: PackedVector2Array
	var glass: Array = []
	match kind:
		1:
			hull = _pts([-36, -5, -37, -31, -33, -36, 16, -36, 25, -23, 36, -19, 37, -5])
			glass = [_pts([14, -33, 22, -22, 9, -22, 9, -33])]
		2:
			hull = _pts([-37, -6, -38, -17, -8, -18, -6, -31, 9, -31, 17, -19, 36, -17, 37, -6])
			glass = [_pts([-3, -28, 7, -28, 13, -19, -3, -19])]
		_:
			hull = _pts([-36, -6, -37, -15, -30, -18, -19, -19, -11, -29, 9, -29, 19, -19, 34, -16, 37, -12, 36, -6])
			glass = [_pts([-9, -27, -1, -27, -1, -19, -16, -19]), _pts([1, -27, 8, -27, 15, -19, 1, -19])]
	# Contour, then the panel work.
	var ring := hull.duplicate()
	ring.append(hull[0])
	p.path(ring, 2.4, INK)
	p.surf_poly(Scenery.STEEL, hull, body, Vector2(seed % 97, 0))
	p.vgrad(-37, -18, 74, 5, Color(1, 1, 1, 0.10), Color(1, 1, 1, 0))
	p.vgrad(-37, -12, 74, 7, Color(0, 0, 0, 0), Color(0, 0, 0, 0.55))
	for g: PackedVector2Array in glass:
		p.poly(g, _c(12, 16, 22))
		if not burnt:
			var c0 := g[0]
			p.poly(PackedVector2Array([c0 + Vector2(1, 1), c0 + Vector2(5, 1), c0 + Vector2(1, 7)]), _c(120, 140, 165, 0.30), false)
			for k in 3:
				p.line(g[2].x - 3, g[2].y - 3, g[2].x - 3 + rfn(r, 7), g[2].y - 3 + rfn(r, 6), 0.4, _c(170, 185, 200, 0.5))
	for dx: float in [-12.0, 2.0] if kind == 0 else [-4.0]:
		p.line(dx, -18, dx + 0.5, -7, 0.6, Color(INK, 0.9))
	p.rect(-34, -8, 68, 1.0, Color(INK, 0.8))
	p.rect(4, -15, 4, 0.9, _c(20, 20, 20, 0.8))
	p.rect(33.5, -14, 2.6, 3.0, _c(150, 140, 110) if not burnt else INK)
	p.rect(-36.6, -14, 2.0, 3.4, _c(110, 26, 20) if not burnt else INK)
	for wx: float in [-22.0, 22.0]:
		p.ell(wx, -6, 8.4, 8.0, INK)
		var flat := r.randf() < 0.5
		p.ell(wx, -3.6 if flat else -4.6, 6.6, 3.8 if flat else 5.6, _c(20, 20, 22))
		p.circ(wx, -4.4, 2.6, _c(70, 70, 72))
		p.circ(wx, -4.4, 1.1, INK)
	if burnt:
		p.vgrad(-30, -40, 50, 30, Color(0, 0, 0, 0), Color(0, 0, 0, 0.35))
		for k in 5:
			p.glow(-24 + k * 11, -14 + rfn(r, 3), 7, 5, _c(150, 74, 30, 0.35), false)
	elif r.randf() < 0.6:
		# A door hanging open or the hood up.
		p.poly(_pts([19, -19, 30, -27, 32, -25, 23, -17]), Color(body * 0.7, 1.0))
	for k in 3:
		var bx := rfn(r, 26)
		p.circ(bx, -10 + rfn(r, 3), 0.7, INK)
	p.restore()


static func rfn(r: RandomNumberGenerator, a: float) -> float:
	return (r.randf() * 2.0 - 1.0) * a


# ── Street furniture ───────────────────────────────────────────────

static func lamp(p: Scenery.Pen, x: float, y: float, h: float, s: float, lit: bool, lean: float = 0.0, col: Color = Color(0.09, 0.09, 0.10)) -> void:
	p.glow(x, y, 9 * s, 2.5 * s, Color(0, 0, 0, 0.6), false)
	p.save()
	p.at(x, y, s, s, lean)
	p.rect(-2.4, -9, 4.8, 9, col)
	p.rect(-1.3, -h, 2.6, h, col)
	p.rect(-1.3, -h, 0.7, h, Color(0.42, 0.48, 0.60, 0.45))
	p.path(PackedVector2Array([Vector2(0, -h + 1), Vector2(3, -h - 5), Vector2(10, -h - 7), Vector2(20, -h - 7)]), 2.0, col)
	p.poly(_pts([17, -h - 9, 30, -h - 8, 31, -h - 4, 17, -h - 5]), col)
	if lit:
		p.rect(19, -h - 5, 11, 1.8, Color(1.0, 0.92, 0.72))
	else:
		p.rect(19, -h - 5, 11, 1.4, Color(0.18, 0.19, 0.21))
	p.restore()


static func rubble(p: Scenery.Pen, x: float, y: float, s: float, seed: int, w: float = 44.0, col: Color = Color(0.25, 0.25, 0.27)) -> void:
	var r := Skyline.rng(seed)
	p.glow(x, y, w * 0.72 * s, 4.5 * s, Color(0, 0, 0, 0.7), false)
	p.save()
	p.at(x, y, s, s)
	for k in 4:
		var x0 := rfn(r, w * 0.3)
		p.path(PackedVector2Array([Vector2(x0, -5), Vector2(x0 + rfn(r, 5), -14 - r.randf() * 8), Vector2(x0 + rfn(r, 9), -20 - r.randf() * 9)]), 0.7, _c(96, 62, 44))
	for row in 3:
		var n := 7 - row * 2
		for i in n:
			var cx := lerpf(-w / 2, w / 2, (i + 0.5) / n) * (1.0 - row * 0.22) + rfn(r, 3)
			var cy := -row * 5.2 - 1.0
			var a := 3.5 + r.randf() * 4.0
			var pts := PackedVector2Array()
			var m := 5 + r.randi() % 3
			var ph := r.randf() * TAU
			for j in m:
				var t := ph + TAU * j / m
				pts.append(Vector2(cx + cos(t) * a * (0.8 + r.randf() * 0.4), cy - 2 + sin(t) * a * 0.66 * (0.8 + r.randf() * 0.4)))
			var c := Color(col * (0.62 + r.randf() * 0.55), 1.0)
			if r.randf() < 0.25:
				c = _c(82, 46, 36)
			var ring := pts.duplicate()
			ring.append(pts[0])
			p.path(ring, 1.2, INK)
			p.poly(pts, c)
			# Lit from above.
			var up := PackedVector2Array()
			for q in pts:
				if q.y < cy - 2:
					up.append(q)
			if up.size() >= 2:
				p.path(up, 0.7, Color(0.62, 0.66, 0.74, 0.35))
	p.restore()


static func barrel(p: Scenery.Pen, x: float, y: float, s: float, col: Color) -> void:
	p.glow(x, y, 11 * s, 3 * s, Color(0, 0, 0, 0.7), false)
	p.save()
	p.at(x, y, s, s)
	p.rect(-7.6, -21, 15.2, 21, INK)
	p.surf(Scenery.STEEL, -6.6, -20, 13.2, 19, col, Vector2(x, 0))
	p.hgrad(-6.6, -20, 13.2, 19, Color(0, 0, 0, 0.10), Color(0, 0, 0, 0.55))
	p.rect(-6.6, -14, 13.2, 1.0, INK)
	p.rect(-6.6, -7.4, 13.2, 1.0, INK)
	p.ell(0, -20, 6.8, 1.8, _c(14, 12, 12))
	for k in 4:
		p.circ(-4 + k * 2.7, -10.5 + (k % 2) * 5.5, 0.9, _c(230, 110, 30, 0.8))
	p.restore()


## Concrete traffic barrier.
static func barrier(p: Scenery.Pen, x: float, y: float, w: float, s: float, seed: int) -> void:
	p.glow(x, y, w * 0.62 * s, 4 * s, Color(0, 0, 0, 0.65), false)
	p.save()
	p.at(x, y, s, s)
	var h := w / 2
	var pts := _pts([-h, 0, -h + 2, -5, -h + 5, -9, -h + 6, -20, h - 6, -20, h - 5, -9, h - 2, -5, h, 0])
	var ring := pts.duplicate()
	ring.append(pts[0])
	p.path(ring, 1.8, INK)
	p.surf_poly(Scenery.CONCRETE, pts, _c(112, 110, 104), Vector2(seed * 13 % 400, seed * 7 % 300))
	p.rect(-h + 6, -20, w - 12, 1.0, Color(0.75, 0.80, 0.9, 0.35))
	p.vgrad(-h + 1, -9, w - 2, 9, Color(0, 0, 0, 0), Color(0, 0, 0, 0.45))
	p.rect(-h + 9, -15.5, w - 18, 3.0, _c(170, 120, 40, 0.42))
	p.restore()


static func sign_post(p: Scenery.Pen, x: float, y: float, s: float, seed: int, bg: Color, txt: String, fg: Color) -> void:
	var r := Skyline.rng(seed)
	p.glow(x, y, 7 * s, 2 * s, Color(0, 0, 0, 0.6), false)
	p.save()
	p.at(x, y, s, s, rfn(r, 0.09))
	p.rect(-1.2, -44, 2.4, 44, _c(62, 62, 64))
	p.rect(-1.2, -44, 0.7, 44, _c(150, 155, 165, 0.5))
	var w := maxf(24.0, p.text_w(txt, 7.0) + 8)
	p.rect(-w / 2 - 1.2, -45, w + 2.4, 15.4, INK)
	p.surf(Scenery.STEEL, -w / 2, -44, w, 13, bg, Vector2(seed % 200, 0))
	p.text(0, -34.8, txt, 7.0, fg)
	p.circ(-w / 2 + 4, -40, 0.9, INK)
	p.restore()


## Chain-link fence from x0 to x1, posts every 34, wire on top.
static func fence(p: Scenery.Pen, x0: float, x1: float, y: float, h: float, seed: int, torn: bool = true) -> void:
	var r := Skyline.rng(seed)
	var x := x0
	while x < x1:
		var w := minf(34.0, x1 - x)
		var gap := torn and r.randf() < 0.16
		if not gap and not p.out(Rect2(x, y - h - 8, w, h + 8)):
			var n := int(w / 5.5)
			for i in range(-int(h / 5.5), n):
				var a := x + i * 5.5
				var t0 := maxf(0.0, (x - a) / h)
				var t1 := minf(1.0, (x + w - a) / h)
				if t1 > t0:
					p.line(a + t0 * h, y - t0 * h, a + t1 * h, y - t1 * h, 0.35, _c(150, 156, 165, 0.32))
					p.line(a + t0 * h, y - h + t0 * h, a + t1 * h, y - h + t1 * h, 0.35, _c(150, 156, 165, 0.26))
			p.line(x, y - h, x + w, y - h, 0.9, _c(96, 98, 104))
		p.rect(x - 0.9, y - h - 7, 1.8, h + 7, _c(58, 60, 66))
		p.rect(x - 0.9, y - h - 7, 0.6, h + 7, _c(150, 156, 168, 0.45))
		x += 34.0
	wire(p, x0, x1, y - h - 5, 3.4)


## A coil of razor wire.
static func wire(p: Scenery.Pen, x0: float, x1: float, y: float, r: float) -> void:
	var pts := PackedVector2Array()
	var n := int((x1 - x0) / (r * 0.30))
	for i in n:
		var a := i * 0.62
		var q := Vector2(x0 + i * r * 0.30 + cos(a) * r, y + sin(a) * r)
		if q.x > p.view.position.x - 12 and q.x < p.view.end.x + 12:
			pts.append(q)
	if pts.size() > 1:
		p.path(pts, 0.55, _c(150, 156, 166, 0.75))
		for i in range(0, pts.size(), 5):
			p.line(pts[i].x - 1.3, pts[i].y - 1, pts[i].x + 1.3, pts[i].y + 1, 0.45, _c(205, 210, 220, 0.8))


static func bags(p: Scenery.Pen, x: float, y: float, s: float, seed: int, n: int = 3) -> void:
	var r := Skyline.rng(seed)
	p.glow(x, y, 9 * n * s * 0.6, 3 * s, Color(0, 0, 0, 0.6), false)
	for i in n:
		var c := _c(26, 28, 32) if r.randf() < 0.7 else _c(44, 50, 46)
		var cx := x + (i - (n - 1) / 2.0) * 8.5 * s
		var h := (8.0 + r.randf() * 5.0) * s
		p.poly(PackedVector2Array([Vector2(cx - 6 * s, y), Vector2(cx - 6.5 * s, y - h * 0.5), Vector2(cx - 2 * s, y - h), Vector2(cx, y - h - 3 * s), Vector2(cx + 2 * s, y - h), Vector2(cx + 6.5 * s, y - h * 0.5), Vector2(cx + 6 * s, y)]), c)
		p.line(cx - 3 * s, y - h * 0.8, cx - 5 * s, y - h * 0.3, 0.8 * s, _c(150, 160, 180, 0.28))


# ── On the ground ──────────────────────────────────────────────────

## Standing water: the sky in it, a wet rim, and what shines above.
static func puddle(p: Scenery.Pen, x: float, y: float, rx: float, ry: float, seed: int, sky: Color, warm: float = 0.0) -> void:
	var r := Skyline.rng(seed)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var n := 22
	var a1 := r.randf() * TAU
	for i in n:
		var t := TAU * i / n
		var k := 0.74 + 0.16 * sin(t * 2 + a1) + 0.10 * sin(t * 3 + a1 * 2.0) + rfn(r, 0.04)
		var q := Vector2(x + cos(t) * rx * k, y + sin(t) * ry * k)
		pts.append(q)
		cols.append(Color(sky.lerp(_c(6, 8, 14), 0.5 + 0.5 * sin(t)), 0.80))
	var rim := pts.duplicate()
	rim.append(pts[0])
	p.path(rim, 2.4, Color(0, 0, 0, 0.35))
	p.shade(pts, cols)
	p.path(pts.slice(n / 2, n), 0.6, Color(0.62, 0.72, 0.95, 0.38))
	if warm > 0.0:
		p.glow(x + rfn(r, rx * 0.3), y, rx * 0.36, ry * 0.7, Color(1.0, 0.45, 0.14, 0.34 * warm))


static func crater(p: Scenery.Pen, x: float, y: float, rx: float, seed: int) -> void:
	var r := Skyline.rng(seed)
	p.glow(x, y, rx * 1.9, rx * 0.55, Color(0, 0, 0, 0.55), false)
	for i in 12:
		var t := TAU * i / 12.0 + rfn(r, 0.2)
		p.line(x + cos(t) * rx * 0.8, y + sin(t) * rx * 0.22, x + cos(t) * rx * (1.3 + r.randf() * 0.5), y + sin(t) * rx * 0.36, 0.7, Color(0, 0, 0, 0.55))
	p.ell(x, y, rx, rx * 0.27, _c(16, 14, 13))
	p.ell(x, y + rx * 0.05, rx * 0.82, rx * 0.19, _c(7, 7, 8))
	for i in 16:
		var t := PI * 0.05 + PI * 0.9 * i / 15.0
		var q := Vector2(x + cos(t) * rx * 1.02, y + sin(t) * rx * 0.28)
		var a := 1.6 + r.randf() * 2.6
		p.poly(PackedVector2Array([q + Vector2(-a, 0.6), q + Vector2(-a * 0.4, -a * 0.8), q + Vector2(a * 0.7, -a * 0.6), q + Vector2(a, 0.7)]), Color(_c(78, 76, 74) * (0.6 + r.randf() * 0.5), 1.0))


static func blood(p: Scenery.Pen, x: float, y: float, w: float, seed: int) -> void:
	var r := Skyline.rng(seed)
	for i in 7:
		var k := 1.0 - i * 0.11
		p.ell(x + rfn(r, w * 0.5), y + rfn(r, w * 0.09), w * 0.42 * k, w * 0.11 * k, _c(62, 9, 9, 0.42), rfn(r, 0.2))
	for i in 9:
		p.ell(x + rfn(r, w * 1.2), y + rfn(r, w * 0.2), 0.8 + r.randf() * 1.6, 0.5 + r.randf() * 0.6, _c(66, 10, 10, 0.6))


static func manhole(p: Scenery.Pen, x: float, y: float) -> void:
	p.ell(x, y, 13, 4, _c(12, 12, 13))
	p.ell(x, y - 0.4, 11.6, 3.3, _c(52, 52, 54))
	for i in 5:
		p.line(x - 8 + i * 4, y - 2.6, x - 8 + i * 4, y + 1.8, 0.7, _c(18, 18, 20))
	p.ring(x, y - 0.4, 0.1, 0.1, _c(0, 0, 0, 0))


static func tyre_marks(p: Scenery.Pen, x: float, y: float, w: float, bend: float) -> void:
	for k in 2:
		var pts := PackedVector2Array()
		for i in 17:
			var t := i / 16.0
			pts.append(Vector2(x + w * t, y + k * 6.5 + bend * t * t))
		p.path(pts, 2.6, Color(0, 0, 0, 0.30))
		p.path(pts, 1.2, Color(0, 0, 0, 0.22))


## Paper, glass, bricks, cans over a band of ground.
static func litter(p: Scenery.Pen, x0: float, x1: float, y0: float, y1: float, n: int, seed: int) -> void:
	var r := Skyline.rng(seed)
	for i in n:
		var x := lerpf(x0, x1, r.randf())
		var y := lerpf(y0, y1, r.randf())
		var v := r.randf()
		var a := r.randf() * TAU
		if v < 0.30:
			var c := _c(150, 148, 138, 0.42)
			var d := Vector2(cos(a) * 3.4, sin(a) * 1.0)
			var e := Vector2(-sin(a) * 2.2, cos(a) * 0.8)
			p.poly(PackedVector2Array([Vector2(x, y) - d - e, Vector2(x, y) + d - e, Vector2(x, y) + d + e, Vector2(x, y) - d + e]), c, false)
		elif v < 0.62:
			var s := 1.0 + r.randf() * 2.4
			p.ell(x + 0.6, y + s * 0.5, s * 1.3, s * 0.45, Color(0, 0, 0, 0.4))
			p.poly(PackedVector2Array([Vector2(x - s, y + s * 0.4), Vector2(x - s * 0.4, y - s * 0.6), Vector2(x + s * 0.7, y - s * 0.4), Vector2(x + s, y + s * 0.4)]), Color(_c(96, 94, 92) * (0.5 + r.randf() * 0.6), 1.0), false)
		elif v < 0.86:
			for k in 4:
				p.rect(x + rfn(r, 7), y + rfn(r, 2), 0.9, 0.5, _c(170, 195, 225, 0.55))
		else:
			p.line(x - 6, y, x + 6, y + rfn(r, 3), 1.2, _c(66, 48, 32))
