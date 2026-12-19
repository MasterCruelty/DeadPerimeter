class_name Paint
## Actor painter (port of src/render/actors/paint.js): shaded, outlined
## primitives the rigs build characters from. Coordinates are actor-local:
## origin at the feet, +x = facing direction, y down.
##
## A painter draws into a VecCanvas `T`. T.normal selects the surface
## normal pass for the lighting layer; that pass is not ported yet, so
## painters only record colour for now (the flag is kept so the port of
## the lighting stage slots in without touching the rigs).

const OUTLINE := Color(8.0 / 255.0, 8.0 / 255.0, 6.0 / 255.0, 0.92)
const OUT_W := 1.0


## Colour from Canvas rgba() numbers: Paint.rgba(0, 0, 0, 0.55).
static func rgba(r: int, g: int, b: int, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


## shade(c, 0.3) -> lighter, shade(c, -0.4) -> darker (8-bit rounded as
## in the browser, so shades of shades match).
static func shade(c: Color, k: float) -> Color:
	var f := func(v: float) -> float:
		var x := v * 255.0
		return roundf(x + (255.0 - x) * k if k >= 0.0 else x * (1.0 + k)) / 255.0
	return Color(f.call(c.r), f.call(c.g), f.call(c.b), 1.0)


static func mix(a: Color, b: Color, t: float) -> Color:
	var r := a.lerp(b, t)
	return Color(roundf(r.r * 255.0) / 255.0, roundf(r.g * 255.0) / 255.0, roundf(r.b * 255.0) / 255.0, 1.0)


# ── Primitives ─────────────────────────────────────────────────────

## Tapered limb from (x1,y1,r1) to (x2,y2,r2) with rounded ends.
static func limb(T: VecCanvas, x1: float, y1: float, r1: float, x2: float, y2: float, r2: float, col: Color, outline: bool = true) -> void:
	var dx := x2 - x1
	var dy := y2 - y1
	var l := maxf(sqrt(dx * dx + dy * dy), 0.001)
	var ux := dx / l
	var uy := dy / l
	var a := atan2(uy, ux)
	T.begin_path()
	T.arc(x2, y2, r2, a - PI / 2.0, a + PI / 2.0)
	T.arc(x1, y1, r1, a + PI / 2.0, a + PI * 1.5)
	T.close_path()
	# Perpendicular pointing "up-ish" so the lit side is consistent.
	var px := -uy
	var py := ux
	if py > 0.0:
		px = -px
		py = -py
	var cx := (x1 + x2) / 2.0
	var cy := (y1 + y2) / 2.0
	var w := maxf(r1, r2)
	if T.normal:
		return
	if outline:
		T.stroke_style = OUTLINE
		T.line_width = OUT_W * 2.0
		T.line_join = "round"
		T.stroke()
	T.fill_style = T.linear_gradient(cx - px * w, cy - py * w, cx + px * w, cy + py * w) \
		.add_stop(0.0, shade(col, 0.28)).add_stop(0.32, col) \
		.add_stop(0.78, shade(col, -0.35)).add_stop(1.0, shade(col, -0.55))
	T.fill()


## Rounded body (torso / head / belly). rot in radians.
static func blob(T: VecCanvas, cx: float, cy: float, rx: float, ry: float, rot: float, col: Color, flat: bool = false, outline: bool = true) -> void:
	T.begin_path()
	T.ellipse(cx, cy, rx, ry, rot, 0.0, TAU)
	_fill_shape(T, cx, cy, maxf(rx, ry), col, flat, outline)


## Closed outline shaded like a rounded volume. pts: Vector2 = line to,
## Vector4(cx, cy, x, y) = quadratic curve to.
static func shape(T: VecCanvas, pts: Array, col: Color, flat: bool = false, outline: bool = true) -> void:
	path(T, pts)
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p: Variant in pts:
		var e: Vector2 = Vector2((p as Vector4).z, (p as Vector4).w) if p is Vector4 else p
		lo = lo.min(e)
		hi = hi.max(e)
	_fill_shape(T, (lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, maxf(hi.x - lo.x, hi.y - lo.y) / 2.0, col, flat, outline)


## Builds the closed path of `pts` (same point format as shape()).
static func path(T: VecCanvas, pts: Array) -> void:
	T.begin_path()
	var p0: Vector2 = pts[0]
	T.move_to(p0.x, p0.y)
	for i in range(1, pts.size()):
		var p: Variant = pts[i]
		if p is Vector4:
			var q: Vector4 = p
			T.quad_to(q.x, q.y, q.z, q.w)
		else:
			var v: Vector2 = p
			T.line_to(v.x, v.y)
	T.close_path()


static func _fill_shape(T: VecCanvas, cx: float, cy: float, r: float, col: Color, flat: bool, outline: bool) -> void:
	if T.normal:
		return
	if outline:
		T.stroke_style = OUTLINE
		T.line_width = OUT_W * 2.0
		T.line_join = "round"
		T.stroke()
	if flat:
		T.fill_style = col
		T.fill()
		return
	# Soft volume: light from above-front, core shadow low-back.
	var lx := cx + r * 0.25
	var ly := cy - r * 0.45
	T.fill_style = T.radial_gradient(lx, ly, r * 0.1, cx, cy, r * 1.25) \
		.add_stop(0.0, shade(col, 0.22)).add_stop(0.45, col).add_stop(1.0, shade(col, -0.5))
	T.fill()


## Unshaded detail (stripes, straps, stains, eyes), drawn inside
## save/restore. Skipped in the normal pass unless `in_normal`.
static func detail(T: VecCanvas, draw: Callable, in_normal: bool = false) -> void:
	if T.normal and not in_normal:
		return
	T.save()
	draw.call(T)
	T.restore()


## Open polyline (re-applied outlines, straps).
static func line(T: VecCanvas, pts: Array[Vector2], col: Color, w: float = 1.0) -> void:
	if T.normal:
		return
	T.stroke_style = col
	T.line_width = w
	T.line_cap = "round"
	T.begin_path()
	T.move_to(pts[0].x, pts[0].y)
	for i in range(1, pts.size()):
		T.line_to(pts[i].x, pts[i].y)
	T.stroke()
