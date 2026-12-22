class_name CineAir
## The air of a shot: smoke, mist, rain, embers, ash, beams of light,
## flames. Functions of the clock and a seed, no particle nodes. All but
## puffs() draw on a `back` layer of the stage (premultiplied colours).


## Repeatable noise 0..1 for the i-th of something.
static func rnd(i: int, k: int = 0) -> float:
	return fposmod(sin(i * 127.1 + k * 311.7) * 43758.5453, 1.0)


## Ease in and out.
static func ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func ease_out(t: float, p: float = 2.2) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), p)


## 0 → 1 → 0 between a and b with ramps of `r`.
static func window(x: float, a: float, b: float, r: float) -> float:
	return clampf(minf((x - a) / r, (b - x) / r), 0.0, 1.0)


## How many of a crowd to draw.
static func few(n: int) -> int:
	return n if Gfx.level > Gfx.LOW else ceili(n * 0.62)


## A column of smoke in front of the distance (not on low).
static func smoke(ci: CanvasItem, from: Vector2, to: Vector2, w0: float, w1: float, bend: float, now: float, seed: float, foot: Color, top: Color) -> void:
	if Gfx.level > Gfx.LOW:
		Scenery.smoke(ci, from, to, w0, w1, bend, now, seed, foot, top)


static func pre(c: Color, a: float) -> Color:
	return Color(c.r * a, c.g * a, c.b * a, a)


## A bank of mist or smoke drifting across r. `kind`: Scenery.MIST or
## CLOUDS; `w` = the width one repeat covers; speed in units per second.
static func bank(ci: CanvasItem, r: Rect2, now: float, w: float, speed: float, col: Color, a: float, kind: int = Scenery.MIST) -> void:
	if Gfx.level == Gfx.LOW and kind == Scenery.MIST:
		return
	var size: Vector2i = Scenery.LIVE_SIZE[kind]
	var u := fposmod(now * speed / 1000.0 / w, 1.0) * size.x
	ci.draw_texture_rect_region(Scenery.live_tex(kind), r, Rect2(u, 0, r.size.x / w * size.x, size.y), pre(col, a))


## Rain: streaks falling with a slant, in one draw. depth 0..1 far to near.
static func rain(ci: CanvasItem, now: float, n: int, slant: float, col: Color, a: float, depth: float = 0.5) -> void:
	var pts := PackedVector2Array()
	var l := lerpf(9.0, 34.0, depth)
	var sp := lerpf(700.0, 1500.0, depth)
	for i in ceili(n * Gfx.particles()):
		var ph := rnd(i, 1)
		var cyc := now / 1000.0 * sp / 620.0 * (0.85 + 0.3 * rnd(i, 2)) + ph
		var y := fposmod(cyc, 1.0) * 620.0 - 40.0
		var x := fposmod(rnd(i, 3) + floorf(cyc) * 0.377, 1.0) * 1040.0 - 60.0 - slant * y
		pts.append(Vector2(x, y))
		pts.append(Vector2(x - slant * l, y + l))
	if pts.size() > 1:
		ci.draw_multiline(pts, pre(col, a), lerpf(0.6, 1.5, depth))


## Rings where the drops land, on ground between y0 and y1.
static func splashes(ci: CanvasItem, now: float, n: int, y0: float, y1: float, col: Color, a: float) -> void:
	for i in ceili(n * Gfx.particles()):
		var c := now / 340.0 + rnd(i, 5) * 9.0
		var t := fposmod(c, 1.0)
		var j := int(c) * 7 + i * 13
		var p := Vector2(rnd(j, 1) * 960.0 - 30.0, lerpf(y0, y1, rnd(j, 2)))
		var w := (1.5 + 4.5 * t) * lerpf(0.6, 1.3, (p.y - y0) / maxf(1.0, y1 - y0))
		ci.draw_rect(Rect2(p.x - w, p.y, w * 2.0, 0.8), pre(col, a * (1.0 - t)))
		if t < 0.4:
			ci.draw_rect(Rect2(p.x - 0.4, p.y - 5.0 * t / 0.4, 0.8, 2.2), pre(col, a))


## Embers rising from the bottom of r and carried by the wind.
static func embers(ci: CanvasItem, r: Rect2, now: float, n: int, wind: float, a: float = 1.0) -> void:
	for i in ceili(n * Gfx.particles()):
		var life := 2600.0 + 2800.0 * rnd(i, 1)
		var c := now / life + rnd(i, 2)
		var t := fposmod(c, 1.0)
		var j := i * 31 + int(c) * 17
		var x := r.position.x + rnd(j, 3) * r.size.x + wind * t * t * 160.0 + sin(t * 9.0 + i) * 9.0
		var y := r.end.y - t * r.size.y * (0.6 + 0.5 * rnd(j, 4))
		var k := a * minf(1.0, t * 6.0) * (1.0 - t) * (0.7 + 0.3 * sin(now / 60.0 + i * 1.7))
		var d := 1.1 + 1.6 * rnd(j, 6)
		ci.draw_rect(Rect2(x, y, d, d), Color(1.0 * k, (0.42 + 0.3 * rnd(i, 7)) * k, 0.14 * k, k * 0.5))


## Ash or snow sinking slowly.
static func ash(ci: CanvasItem, now: float, n: int, col: Color, a: float, wind: float = 14.0) -> void:
	for i in ceili(n * Gfx.particles()):
		var v := 15.0 + 28.0 * rnd(i, 1)
		var y := fposmod(rnd(i, 2) * 600.0 + now / 1000.0 * v, 600.0) - 30.0
		var x := fposmod(rnd(i, 3) * 1000.0 - now / 1000.0 * wind * (0.5 + rnd(i, 4)) + sin(now / 900.0 + i) * 9.0, 1000.0) - 50.0
		var d := 0.9 + 1.7 * rnd(i, 5)
		ci.draw_rect(Rect2(x, y, d, d * 0.8), pre(col, a * (0.4 + 0.6 * rnd(i, 6))))


## A beam of light in dusty air: bright at its source and along its axis.
static func beam(ci: CanvasItem, o: Vector2, ang: float, spread: float, reach: float, col: Color, w0: float = 4.0) -> void:
	var u := Vector2(cos(ang), sin(ang))
	var n := Vector2(-u.y, u.x)
	var z := Color(0, 0, 0, 0)
	for l: Array in ([[1.0, 0.55], [0.45, 0.6]] if Gfx.level == Gfx.HIGH else [[0.8, 0.9]]):
		var s: float = spread * float(l[0])
		var k := col.a * float(l[1])
		var c := Color(col.r * k, col.g * k, col.b * k, 0.0)
		var m := Color(c.r * 0.42, c.g * 0.42, c.b * 0.42, 0.0)
		var mid := o + u * reach * 0.4
		var end := o + u * reach
		for q: float in [-1.0, 1.0]:
			ci.draw_polygon(PackedVector2Array([o, o + n * w0 * q, mid + n * (w0 + reach * 0.4 * s) * q, mid]), PackedColorArray([c, z, z, m]))
			ci.draw_polygon(PackedVector2Array([mid, mid + n * (w0 + reach * 0.4 * s) * q, end + n * (w0 + reach * s) * q, end]), PackedColorArray([m, z, z, z]))


## Shafts of sun through dust, fanning out from o.
static func shafts(ci: CanvasItem, o: Vector2, reach: float, now: float, col: Color, n: int = 7) -> void:
	for i in n:
		var a := PI * 0.52 + (i - n / 2.0) * 0.3 + sin(now / 5200.0 + i * 1.7) * 0.03
		beam(ci, o, a, 0.05 + 0.04 * rnd(i, 1), reach * (0.7 + 0.5 * rnd(i, 2)), Color(col, col.a * (0.5 + 0.5 * sin(now / 2100.0 + i * 2.3))), 8.0)


## A row of flames of uneven height between x0 and x1, standing on y.
static func fire_row(ci: CanvasItem, x0: float, x1: float, y: float, h: float, now: float, seed: float, n: int) -> void:
	for i in n:
		var t := (i + 0.5) / n
		var hh := h * (0.62 + 0.5 * rnd(i, int(seed) + 3)) * (0.9 + 0.1 * sin(now / 130.0 + i * 2.0))
		var w := (x1 - x0) / n * 1.9
		Scenery.flames(ci, Vector2(lerpf(x0, x1, t), y + 2.0 + h * 0.10 * rnd(i, int(seed) + 7)), w, hh, now, seed + i * 0.61)
	# The bed it burns on: the feet of the flames melt into it.
	var m := Vector2((x0 + x1) / 2.0, y + h * 0.03)
	var f := flick(now, seed)
	Scenery.light(ci, m, (x1 - x0) * 0.72, h * 0.30, Color(1.0, 0.40, 0.10, 0.55 * f))
	Scenery.light(ci, m, (x1 - x0) * 0.56, h * 0.11, Color(1.0, 0.78, 0.34, 0.80 * f))


## The warmth of a fire around it, breathing.
static func fire_glow(ci: CanvasItem, p: Vector2, rx: float, ry: float, now: float, a: float = 0.4) -> void:
	Scenery.light(ci, p, rx, ry, Color(1.0, 0.42, 0.12, a * flick(now, p.x)))


static func flick(now: float, seed: float = 0.0) -> float:
	return 0.84 + 0.10 * sin(now / 83.0 + seed) + 0.06 * sin(now / 41.0 + seed * 2.1)


## Rolling smoke or dust in front of the picture (straight colours: an
## `act` or `plain` layer). Puffs travel from x0 to x1.
static func puffs(ci: CanvasItem, v: Transform2D, now: float, n: int, x0: float, x1: float, y0: float, y1: float, r: float, period: float, col: Color) -> void:
	if Gfx.level == Gfx.LOW:
		return
	for i in ceili(n * Gfx.particles()):
		var t := fposmod(now / period + rnd(i, 1), 1.0)
		var p := Vector2(lerpf(x0, x1, t), lerpf(y0, y1, rnd(i, 2)) + sin(now / 1700.0 + i) * 6.0)
		var k := minf(1.0, minf(t, 1.0 - t) * 5.0)
		Fx.stamp(ci, Fx.smoke_frame(i % 4), v, p, r * (0.7 + 0.7 * rnd(i, 3)), now / 9000.0 * (1.0 if i % 2 else -1.0) + i, Color(col, col.a * k))
	ci.draw_set_transform_matrix(v)


## The wind of a rotor at (x, y): dust thrown out along the ground and
## the litter it picks up (`plain` layer). k = how close it is, 0..1.
static func downwash(ci: CanvasItem, v: Transform2D, now: float, x: float, y: float, k: float, col: Color) -> void:
	if k < 0.05:
		return
	for i in ceili(16 * Gfx.particles()):
		var u := fposmod(now / 760.0 + rnd(i, 1), 1.0)
		var side := 1.0 if i % 2 else -1.0
		var q := Vector2(x + side * (30.0 + 300.0 * ease_out(u, 1.6)), y + 26.0 * rnd(i, 2) - 26.0 * u * u)
		Fx.stamp(ci, Fx.smoke_frame(i % 4), v, q, 14.0 + 44.0 * u, now / 900.0 * side + i, Color(col, 0.40 * k * (1.0 - u) * minf(1.0, u * 7.0)))
	for i in ceili(14 * Gfx.particles()):
		var u := fposmod(now / 900.0 + rnd(i, 6), 1.0)
		var side := 1.0 if i % 2 else -1.0
		ci.draw_set_transform_matrix(v * Transform2D(now / 90.0 + i, Vector2(x + side * (40 + 420 * u), y - 70.0 * sin(u * PI) * rnd(i, 7))))
		ci.draw_rect(Rect2(-3, -2, 6, 4), Color(0.62, 0.60, 0.54, 0.7 * k))
	ci.draw_set_transform_matrix(v)
