class_name Paint
## Actor painter (port of src/render/actors/paint.js): shaded, outlined
## primitives the rigs build characters from. Coordinates are actor-local:
## origin at the feet, +x = facing direction, y down.
##
## A painter draws into a VecCanvas `T`. The shaded primitives also record
## the volume they stand for (VecCanvas relief), from which SpriteCache
## makes the normal map of the light pass. The painted shading is soft
## and matt: strong light and shade come from the lights of the scene.
##
## A figure reads as one body at play size when only its outer contour is
## dark. So parts that belong together are drawn with tube() / group():
## one outline around all of them, then the fills; lines inside a figure
## use INNER, thinner and half transparent.

const OUTLINE := Color(8.0 / 255.0, 8.0 / 255.0, 6.0 / 255.0, 0.92)
const OUT_W := 0.85
const INNER := Color(8.0 / 255.0, 8.0 / 255.0, 6.0 / 255.0, 0.55)
const INNER_W := 0.55


## Colour from Canvas rgba() numbers: Paint.rgba(0, 0, 0, 0.55).
static func rgba(r: int, g: int, b: int, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


## shade(c, 0.3) -> lighter, shade(c, -0.4) -> darker (8-bit rounded as
## in the browser, so shades of shades match).
static func shade(c: Color, k: float) -> Color:
	var x := Vector3(c.r, c.g, c.b) * 255.0
	x = (x + (Vector3(255.0, 255.0, 255.0) - x) * k if k >= 0.0 else x * (1.0 + k)).round() / 255.0
	return Color(x.x, x.y, x.z, 1.0)


static func mix(a: Color, b: Color, t: float) -> Color:
	var r := a.lerp(b, t)
	return Color(roundf(r.r * 255.0) / 255.0, roundf(r.g * 255.0) / 255.0, roundf(r.b * 255.0) / 255.0, 1.0)


# ── Primitives ─────────────────────────────────────────────────────

## Tapered limb from (x1,y1,r1) to (x2,y2,r2) with rounded ends.
## `d`: the path when contour() has built it already.
static func limb(T: VecCanvas, x1: float, y1: float, r1: float, x2: float, y2: float, r2: float, col: Color, outline: bool = true, d: String = "") -> void:
	var dx := x2 - x1
	var dy := y2 - y1
	var l := maxf(sqrt(dx * dx + dy * dy), 0.001)
	var ux := dx / l
	var uy := dy / l
	if d != "":
		T.use_path(d)
	else:
		_capsule(T, x1, y1, r1, x2, y2, r2, atan2(uy, ux))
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
	T.relief_volume(Vector2(cx - px * w, cy - py * w), Vector2(cx + px * w, cy + py * w), w)
	if outline:
		T.stroke_style = OUTLINE
		T.line_width = OUT_W * 2.0
		T.line_join = "round"
		T.stroke()
	var g := T.linear_gradient(cx - px * w, cy - py * w, cx + px * w, cy + py * w)
	g.written = _tones(col, LIMB_TONES)
	T.fill_style = g
	T.fill()


const LIMB_TONES := [[0.0, 0.16], [0.3, 0.04], [0.6, -0.10], [1.0, -0.42]]
const PLATE_TONES := [[0.0, 0.16], [0.35, 0.0], [1.0, -0.34]]
const SHAPE_TONES := [[0.0, 0.16], [0.45, 0.0], [1.0, -0.42]]
static var _tone_memo: Dictionary[String, String] = {}


## The shades of `col` a primitive is filled with, as gradient stops. A
## frame paints dozens of parts in a handful of colours.
static func _tones(col: Color, tones: Array) -> String:
	var key := "%x|%d" % [col.to_rgba32(), tones.hash()]
	var out: String = _tone_memo.get(key, "")
	if out == "":
		if _tone_memo.size() > 3000:
			_tone_memo.clear()
		out = VecCanvas.stops_svg(tones.map(func(t: Array) -> Array: return [t[0], shade(col, t[1]) if t[1] != 0.0 else col]))
		_tone_memo[key] = out
	return out


static func _capsule(T: VecCanvas, x1: float, y1: float, r1: float, x2: float, y2: float, r2: float, a: float) -> void:
	T.begin_path()
	T.arc(x2, y2, r2, a - PI / 2.0, a + PI / 2.0)
	T.arc(x1, y1, r1, a + PI / 2.0, a + PI * 1.5)
	T.close_path()


## A chain of joints Vector3(x, y, r) as one form: a single outline
## around the whole chain, then the shaded segments. open_start leaves
## the first end without outline (a forearm growing out of an upper arm).
static func tube(T: VecCanvas, js: Array[Vector3], col: Color, open_start: bool = false, out_w: float = OUT_W) -> void:
	if T.normal:
		return
	var ds := contour(T, js, open_start, out_w)
	for i in js.size() - 1:
		limb(T, js[i].x, js[i].y, js[i].z, js[i + 1].x, js[i + 1].y, js[i + 1].z, col, false, ds[i])


## The outline of a chain of joints (tube), without the fills. Returns
## the paths of its segments, for limb() ("" where they differ).
static func contour(T: VecCanvas, js: Array[Vector3], open_start: bool = false, out_w: float = OUT_W) -> PackedStringArray:
	var ds := PackedStringArray()
	T.stroke_style = OUTLINE
	T.line_width = out_w * 2.0
	T.line_join = "round"
	T.line_cap = "butt"
	for i in js.size() - 1:
		var a := js[i]
		var b := js[i + 1]
		var ang := atan2(b.y - a.y, b.x - a.x)
		if open_start and i == 0:
			T.begin_path()
			T.arc(b.x, b.y, b.z, ang - PI / 2.0, ang + PI / 2.0)
			var n := Vector2(-sin(ang), cos(ang))
			var a2 := Vector2(a.x, a.y).lerp(Vector2(b.x, b.y), 0.25)
			T.line_to(a2.x + n.x * a.z, a2.y + n.y * a.z)
			T.move_to(b.x - n.x * b.z, b.y - n.y * b.z)
			T.line_to(a2.x - n.x * a.z, a2.y - n.y * a.z)
			ds.append("")
		else:
			_capsule(T, a.x, a.y, a.z, b.x, b.y, b.z, ang)
			ds.append(T.path_data())
		T.stroke()
	return ds


## Cloth folds across a limb around the point p: short curved creases,
## each with a lit lip. dir = along the limb, r = its half width.
static func folds(T: VecCanvas, p: Vector2, dir: Vector2, r: float, col: Color, n: int = 3, gap: float = 1.7) -> void:
	if T.normal:
		return
	var u := dir.normalized()
	var v := Vector2(-u.y, u.x)
	T.line_cap = "round"
	for i in n:
		var c := p + u * (i - (n - 1) / 2.0) * gap
		var a := c - v * r * (0.75 - 0.25 * (i % 2))
		var b := c + v * r * (0.35 + 0.3 * (i % 2))
		var m := c + u * (0.9 if i % 2 else -0.8)
		T.stroke_style = Color(shade(col, -0.5), 0.42)
		T.line_width = 0.55
		T.begin_path()
		T.move_to(a.x, a.y)
		T.quad_to(m.x, m.y, b.x, b.y)
		T.stroke()
		T.stroke_style = Color(shade(col, 0.3), 0.18)
		T.line_width = 0.4
		var o := u * 0.6
		T.begin_path()
		T.move_to(a.x + o.x, a.y + o.y)
		T.quad_to(m.x + o.x, m.y + o.y, b.x + o.x, b.y + o.y)
		T.stroke()


## A flat piece of kit lying on the body (plate, pouch, strap): thin
## inner line, a lit top edge, a small step in the relief.
static func plate(T: VecCanvas, pts: Array, col: Color, h: float = 1.0, line_w: float = INNER_W) -> void:
	if T.normal:
		return
	path(T, pts)
	T.relief_flat(h)
	T.stroke_style = Color(OUTLINE, 0.8)
	T.line_width = line_w * 2.0
	T.line_join = "round"
	T.stroke()
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p: Variant in pts:
		var e: Vector2 = Vector2((p as Vector4).z, (p as Vector4).w) if p is Vector4 else p
		lo = lo.min(e)
		hi = hi.max(e)
	var g := T.linear_gradient(hi.x, lo.y, lo.x, hi.y)
	g.written = _tones(col, PLATE_TONES)
	T.fill_style = g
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
	if flat:
		T.relief_flat(1.0)
	else:
		T.relief_volume(Vector2(cx, cy), Vector2(cx, cy), r * 0.8, r * 1.25)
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
	var g := T.radial_gradient(lx, ly, r * 0.1, cx, cy, r * 1.25)
	g.written = _tones(col, SHAPE_TONES)
	T.fill_style = g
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
