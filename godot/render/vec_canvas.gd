class_name VecCanvas
extends RefCounted
## A small work-alike of the browser's Canvas 2D context, so the React
## painters (src/render) port line by line. Drawing is recorded as SVG
## and rasterised once by the engine (Image.load_svg_from_string), which
## gives anti-aliased paths, linear and two-circle radial gradients,
## clipping and strokes with the same semantics as Canvas 2D. The result
## is an Image; SpriteCache turns it into a texture and keeps it.
##
## Supported: save/restore, translate/rotate/scale/set_transform,
## begin_path/move_to/line_to/quad_to/bezier_to/arc/ellipse/rect/
## close_path, fill/stroke/clip, fill_rect/stroke_rect, Color or Grad
## fill and stroke styles, line_width/line_cap/line_join, global_alpha.
## Not supported (yet): text, images, composite operations.
##
## Paths are transformed into device space as they are built (as in
## Canvas 2D); gradients use the transform current at fill time.

## A canvas gradient (create with linear_gradient / radial_gradient).
class Grad:
	extends RefCounted
	var radial: bool = false
	## linear: x0, y0, x1, y1; radial: x0, y0, r0, x1, y1, r1
	var p: PackedFloat64Array
	var stops: Array[Array] = []

	func add_stop(offset: float, color: Color) -> Grad:
		stops.append([offset, color])
		return self


## Kept for painters that test it: true only on a canvas that records no
## colour. Surface normals come from the relief (below), not from a
## second run of the painter.
var normal: bool = false
var flip: bool = false

## Relief: while `relief_on`, the shaded primitives of Paint also record
## a height map of the actor (white = towards the viewer, REL_UNITS
## logical units deep), from which SpriteCache derives the normal map of
## the light pass. `z` is the height the part being painted starts at,
## in logical units: a painter raises it for parts lying over others.
const REL_UNITS := 20.0
var relief_on: bool = false
var z: float = 0.0
var _rel: PackedStringArray = PackedStringArray()
var _rdefs: PackedStringArray = PackedStringArray()

var fill_style: Variant = Color.BLACK
var stroke_style: Variant = Color.BLACK
var line_width: float = 1.0
var line_cap: String = "butt"
var line_join: String = "miter"
var global_alpha: float = 1.0

var _ctm: Transform2D = Transform2D.IDENTITY
var _stack: Array[Dictionary] = []
var _path: PackedStringArray = PackedStringArray()
var _has_cur: bool = false
var _start: Vector2 = Vector2.ZERO
var _defs: PackedStringArray = PackedStringArray()
var _body: PackedStringArray = PackedStringArray()
var _ids: int = 0
var _groups: int = 0   # clip groups opened since the last save()


# ── State ──────────────────────────────────────────────────────────

func save() -> void:
	_stack.append({
		ctm = _ctm, fill = fill_style, stroke = stroke_style, lw = line_width,
		cap = line_cap, join = line_join, alpha = global_alpha, groups = _groups,
	})
	_groups = 0


func restore() -> void:
	if _stack.is_empty():
		return
	for i in _groups:
		_body.append("</g>")
	var s: Dictionary = _stack.pop_back()
	_ctm = s["ctm"]
	fill_style = s["fill"]
	stroke_style = s["stroke"]
	line_width = s["lw"]
	line_cap = s["cap"]
	line_join = s["join"]
	global_alpha = s["alpha"]
	_groups = s["groups"]


func translate(x: float, y: float) -> void:
	_ctm = _ctm * Transform2D(0.0, Vector2(x, y))


func rotate(a: float) -> void:
	_ctm = _ctm * Transform2D(a, Vector2.ZERO)


func scale(sx: float, sy: float) -> void:
	_ctm = _ctm * Transform2D(Vector2(sx, 0.0), Vector2(0.0, sy), Vector2.ZERO)


## Canvas setTransform(a, b, c, d, e, f).
func set_transform(a: float, b: float, c: float, d: float, e: float, f: float) -> void:
	_ctm = Transform2D(Vector2(a, b), Vector2(c, d), Vector2(e, f))


func get_transform() -> Transform2D:
	return _ctm


# ── Paths ──────────────────────────────────────────────────────────

func begin_path() -> void:
	_path = PackedStringArray()
	_has_cur = false


func move_to(x: float, y: float) -> void:
	_dev_move(_ctm * Vector2(x, y))


func line_to(x: float, y: float) -> void:
	if not _has_cur:
		move_to(x, y)
		return
	var p := _ctm * Vector2(x, y)
	_path.append("L%s %s" % [_n(p.x), _n(p.y)])


func quad_to(cx: float, cy: float, x: float, y: float) -> void:
	if not _has_cur:
		move_to(cx, cy)
	var c := _ctm * Vector2(cx, cy)
	var p := _ctm * Vector2(x, y)
	_path.append("Q%s %s %s %s" % [_n(c.x), _n(c.y), _n(p.x), _n(p.y)])


func bezier_to(c1x: float, c1y: float, c2x: float, c2y: float, x: float, y: float) -> void:
	if not _has_cur:
		move_to(c1x, c1y)
	_dev_cubic(_ctm * Vector2(c1x, c1y), _ctm * Vector2(c2x, c2y), _ctm * Vector2(x, y))


func close_path() -> void:
	# After Z the current point is the subpath's start, in SVG as in Canvas.
	if _has_cur:
		_path.append("Z")


func rect(x: float, y: float, w: float, h: float) -> void:
	move_to(x, y)
	line_to(x + w, y)
	line_to(x + w, y + h)
	line_to(x, y + h)
	close_path()


func arc(x: float, y: float, r: float, a0: float, a1: float, ccw: bool = false) -> void:
	ellipse(x, y, r, r, 0.0, a0, a1, ccw)


## Canvas ellipse(): joins the current point with a line, as Canvas does.
func ellipse(cx: float, cy: float, rx: float, ry: float, rot: float, a0: float, a1: float, ccw: bool = false) -> void:
	var sweep: float
	if not ccw:
		sweep = TAU if a1 - a0 >= TAU else fposmod(a1 - a0, TAU)
	else:
		sweep = -TAU if a0 - a1 >= TAU else -fposmod(a0 - a1, TAU)
	var cr := cos(rot)
	var sr := sin(rot)
	var at := func(t: float) -> Vector2:
		var ex := rx * cos(t)
		var ey := ry * sin(t)
		return Vector2(cx + ex * cr - ey * sr, cy + ex * sr + ey * cr)
	var tangent := func(t: float) -> Vector2:
		var ex := -rx * sin(t)
		var ey := ry * cos(t)
		return Vector2(ex * cr - ey * sr, ex * sr + ey * cr)
	var p0: Vector2 = at.call(a0)
	if _has_cur:
		var d := _ctm * p0
		_path.append("L%s %s" % [_n(d.x), _n(d.y)])
	else:
		_dev_move(_ctm * p0)
	if is_zero_approx(sweep):
		return
	var segs := int(ceil(absf(sweep) / (PI / 2.0) - 1e-9))
	var step := sweep / segs
	var k := 4.0 / 3.0 * tan(step / 4.0)
	var t := a0
	for i in segs:
		var t1 := t + step
		var q0: Vector2 = at.call(t)
		var q1: Vector2 = at.call(t1)
		var c1: Vector2 = q0 + (tangent.call(t) as Vector2) * k
		var c2: Vector2 = q1 - (tangent.call(t1) as Vector2) * k
		_dev_cubic(_ctm * c1, _ctm * c2, _ctm * q1)
		t = t1


# ── Painting ───────────────────────────────────────────────────────

func fill() -> void:
	if _path.is_empty():
		return
	_body.append('<path d="%s" %s/>' % ["".join(_path), _paint("fill", fill_style)])


func stroke() -> void:
	if _path.is_empty():
		return
	_body.append('<path d="%s" fill="none" %s/>' % ["".join(_path), _stroke_attrs()])


## Records the current path in the relief as a volume `r` units deep:
## round across the line a -> b (a limb), or a dome of radius `rad`
## around a when b == a.
func relief_volume(a: Vector2, b: Vector2, r: float, rad: float = 0.0) -> void:
	if not relief_on or _path.is_empty():
		return
	var g := linear_gradient(a.x, a.y, b.x, b.y) if a != b else radial_gradient(a.x, a.y, 0.0, a.x, a.y, rad)
	if a != b:
		for i in 7:
			var t := i / 6.0
			g.add_stop(t, _height(r * sqrt(maxf(0.0, 1.0 - pow(2.0 * t - 1.0, 2.0)))))
	else:
		for i in 5:
			var t := i / 4.0
			g.add_stop(t, _height(r * sqrt(maxf(0.0, 1.0 - t * t))))
	_relief_fill(g)


## Records the current path in the relief as a flat step `h` units above
## `z` (plates, straps, buckles).
func relief_flat(h: float) -> void:
	if relief_on and not _path.is_empty():
		_relief_fill(_height(h))


func _height(h: float) -> Color:
	var v := clampf((z + h) / REL_UNITS, 0.0, 1.0)
	return Color(v, v, v)


func _relief_fill(style: Variant) -> void:
	var keep := _defs
	_defs = _rdefs
	var alpha := global_alpha
	global_alpha = 1.0
	var paint := _paint("fill", style)
	global_alpha = alpha
	_rdefs = _defs
	_defs = keep
	_rel.append('<path d="%s" %s/>' % ["".join(_path), paint])


## The relief at `scale` of the canvas resolution, as a normal map (red,
## green: x right, y up), or null when nothing was recorded.
func normal_map(width: int, height: int, k: float, scale_: float) -> Image:
	if _rel.is_empty():
		return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"><defs>%s</defs>%s</svg>' % [
		width, height, width, height, "".join(_rdefs), "".join(_rel)]
	var img := Image.new()
	if img.load_svg_from_string(svg, scale_) != OK:
		return null
	img.bump_map_to_normal_map(REL_UNITS * k * scale_)
	img.convert(Image.FORMAT_RG8)
	return img


## Intersects the clip region with the current path until restore().
func clip() -> void:
	if _path.is_empty():
		return
	_ids += 1
	_defs.append('<clipPath id="c%d"><path d="%s"/></clipPath>' % [_ids, "".join(_path)])
	_body.append('<g clip-path="url(#c%d)">' % _ids)
	_groups += 1


func fill_rect(x: float, y: float, w: float, h: float) -> void:
	var keep := _path
	var keep_cur := _has_cur
	var keep_start := _start
	begin_path()
	rect(x, y, w, h)
	fill()
	_path = keep
	_has_cur = keep_cur
	_start = keep_start


func stroke_rect(x: float, y: float, w: float, h: float) -> void:
	var keep := _path
	var keep_cur := _has_cur
	var keep_start := _start
	begin_path()
	rect(x, y, w, h)
	stroke()
	_path = keep
	_has_cur = keep_cur
	_start = keep_start


func linear_gradient(x0: float, y0: float, x1: float, y1: float) -> Grad:
	var g := Grad.new()
	g.p = PackedFloat64Array([x0, y0, x1, y1])
	return g


func radial_gradient(x0: float, y0: float, r0: float, x1: float, y1: float, r1: float) -> Grad:
	var g := Grad.new()
	g.radial = true
	g.p = PackedFloat64Array([x0, y0, r0, x1, y1, r1])
	return g


# ── Output ─────────────────────────────────────────────────────────

func is_empty() -> bool:
	return _body.is_empty()


func to_svg(width: int, height: int) -> String:
	var close := ""
	var open := _groups
	for s in _stack:
		open += int(s["groups"])
	for i in open:
		close += "</g>"
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"><defs>%s</defs>%s%s</svg>' % [
		width, height, width, height, "".join(_defs), "".join(_body), close]


## Rasterises what was drawn into a width x height image (device space).
func rasterize(width: int, height: int) -> Image:
	var img := Image.new()
	if _body.is_empty() or img.load_svg_from_string(to_svg(width, height), 1.0) != OK:
		img = Image.create_empty(maxi(1, width), maxi(1, height), false, Image.FORMAT_RGBA8)
	return img


# ── Internals ──────────────────────────────────────────────────────

func _dev_move(p: Vector2) -> void:
	_path.append("M%s %s" % [_n(p.x), _n(p.y)])
	_has_cur = true
	_start = p


func _dev_cubic(c1: Vector2, c2: Vector2, p: Vector2) -> void:
	_path.append("C%s %s %s %s %s %s" % [_n(c1.x), _n(c1.y), _n(c2.x), _n(c2.y), _n(p.x), _n(p.y)])


func _stroke_attrs() -> String:
	var w := line_width * sqrt(absf(_ctm.determinant()))
	return '%s stroke-width="%s" stroke-linecap="%s" stroke-linejoin="%s" stroke-miterlimit="10"' % [
		_paint("stroke", stroke_style), _n(w), line_cap, line_join]


func _paint(kind: String, style: Variant) -> String:
	if style is Grad:
		var id := _gradient(style as Grad)
		if global_alpha < 1.0:
			return '%s="url(#g%d)" %s-opacity="%s"' % [kind, id, kind, _n(global_alpha)]
		return '%s="url(#g%d)"' % [kind, id]
	var c: Color = style if style is Color else Color.BLACK
	var a := c.a * global_alpha
	if a >= 1.0:
		return '%s="#%s"' % [kind, c.to_html(false)]
	return '%s="#%s" %s-opacity="%s"' % [kind, c.to_html(false), kind, _n(a)]


func _gradient(g: Grad) -> int:
	_ids += 1
	var m := _ctm
	var xf := 'gradientUnits="userSpaceOnUse" gradientTransform="matrix(%s %s %s %s %s %s)"' % [
		_n(m.x.x), _n(m.x.y), _n(m.y.x), _n(m.y.y), _n(m.origin.x), _n(m.origin.y)]
	var head: String
	if g.radial:
		head = '<radialGradient id="g%d" %s fx="%s" fy="%s" fr="%s" cx="%s" cy="%s" r="%s">' % [
			_ids, xf, _n(g.p[0]), _n(g.p[1]), _n(g.p[2]), _n(g.p[3]), _n(g.p[4]), _n(g.p[5])]
	else:
		head = '<linearGradient id="g%d" %s x1="%s" y1="%s" x2="%s" y2="%s">' % [
			_ids, xf, _n(g.p[0]), _n(g.p[1]), _n(g.p[2]), _n(g.p[3])]
	var stops := PackedStringArray()
	for s in g.stops:
		var c: Color = s[1]
		stops.append('<stop offset="%s" stop-color="#%s" stop-opacity="%s"/>' % [
			_n(clampf(s[0], 0.0, 1.0)), c.to_html(false), _n(c.a)])
	_defs.append(head + "".join(stops) + ("</radialGradient>" if g.radial else "</linearGradient>"))
	return _ids


static func _n(v: float) -> String:
	return String.num(v, 2)
