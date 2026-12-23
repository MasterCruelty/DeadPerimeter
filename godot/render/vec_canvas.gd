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
	## Stops already written out (VecCanvas.stops_svg), shared by the many
	## parts painted in the same colour.
	var written: String = ""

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
var _joined: String = ""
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
	_joined = ""
	_has_cur = false


func move_to(x: float, y: float) -> void:
	_dev_move(_ctm * Vector2(x, y))


func line_to(x: float, y: float) -> void:
	if not _has_cur:
		move_to(x, y)
		return
	var p := _ctm * Vector2(x, y)
	_line(p)


func quad_to(cx: float, cy: float, x: float, y: float) -> void:
	if not _has_cur:
		move_to(cx, cy)
	var c := _ctm * Vector2(cx, cy)
	var p := _ctm * Vector2(x, y)
	_path.append("Q%.2f %.2f %.2f %.2f" % [c.x, c.y, p.x, p.y])
	_joined = ""


func bezier_to(c1x: float, c1y: float, c2x: float, c2y: float, x: float, y: float) -> void:
	if not _has_cur:
		move_to(c1x, c1y)
	_dev_cubic(_ctm * Vector2(c1x, c1y), _ctm * Vector2(c2x, c2y), _ctm * Vector2(x, y))


func close_path() -> void:
	# After Z the current point is the subpath's start, in SVG as in Canvas.
	if _has_cur:
		_path.append("Z")
		_joined = ""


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
	# Points and tangents go through one matrix: unit circle -> device.
	var m := _ctm * Transform2D(rot, Vector2(cx, cy)) * Transform2D(Vector2(rx, 0.0), Vector2(0.0, ry), Vector2.ZERO)
	var u := Vector2(cos(a0), sin(a0))
	if _has_cur:
		_line(m * u)
	else:
		_dev_move(m * u)
	if is_zero_approx(sweep):
		return
	var segs := int(ceil(absf(sweep) / (PI / 2.0) - 1e-9))
	var step := sweep / segs
	var k := 4.0 / 3.0 * tan(step / 4.0)
	var t := a0
	for i in segs:
		t += step
		var v := Vector2(cos(t), sin(t))
		_dev_cubic(m * (u + Vector2(-u.y, u.x) * k), m * (v - Vector2(-v.y, v.x) * k), m * v)
		u = v


# ── Painting ───────────────────────────────────────────────────────

func fill() -> void:
	if _path.is_empty():
		return
	_body.append('<path d="%s" %s/>' % [_d(), _paint("fill", fill_style)])


func stroke() -> void:
	if _path.is_empty():
		return
	_body.append('<path d="%s" fill="none" %s/>' % [_d(), _stroke_attrs()])


## Records the current path in the relief as a volume `r` units deep:
## round across the line a -> b (a limb), or a dome of radius `rad`
## around a when b == a.
func relief_volume(a: Vector2, b: Vector2, r: float, rad: float = 0.0) -> void:
	if not relief_on or _path.is_empty():
		return
	# Written straight out: every shaded part of every frame comes here.
	_ids += 1
	var m := _ctm
	var top := clampf((z + r) / REL_UNITS, 0.0, 1.0) * 255.0
	var low := clampf(z / REL_UNITS, 0.0, 1.0) * 255.0
	if a != b:
		var p := m * a
		var q := m * b
		var side := int(lerpf(low, top, 0.72))
		_rdefs.append('<linearGradient id="g%d" gradientUnits="userSpaceOnUse" x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f"><stop offset="0" stop-color="#%02x0000"/><stop offset=".15" stop-color="#%02x0000"/><stop offset=".5" stop-color="#%02x0000"/><stop offset=".85" stop-color="#%02x0000"/><stop offset="1" stop-color="#%02x0000"/></linearGradient>' % [
			_ids, p.x, p.y, q.x, q.y, int(low), side, int(top), side, int(low)])
	else:
		_rdefs.append('<radialGradient id="g%d" gradientUnits="userSpaceOnUse" gradientTransform="matrix(%.3f %.3f %.3f %.3f %.2f %.2f)" cx="%.2f" cy="%.2f" r="%.2f"><stop offset="0" stop-color="#%02x0000"/><stop offset=".5" stop-color="#%02x0000"/><stop offset=".8" stop-color="#%02x0000"/><stop offset="1" stop-color="#%02x0000"/></radialGradient>' % [
			_ids, m.x.x, m.x.y, m.y.x, m.y.y, m.origin.x, m.origin.y, a.x, a.y, rad, int(top), int(lerpf(low, top, 0.866)), int(lerpf(low, top, 0.6)), int(low)])
	_rel.append('<path d="%s" fill="url(#g%d)"/>' % [_d(), _ids])


## Records the current path in the relief as a flat step `h` units above
## `z` (plates, straps, buckles).
func relief_flat(h: float) -> void:
	if relief_on and not _path.is_empty():
		_rel.append('<path d="%s" fill="#%02x0000"/>' % [_d(), int(clampf((z + h) / REL_UNITS, 0.0, 1.0) * 255.0)])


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
	_defs.append('<clipPath id="c%d"><path d="%s"/></clipPath>' % [_ids, _d()])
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
	_joined = ""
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
	_joined = ""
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


# ── Stamps ─────────────────────────────────────────────────────────

## A recorded piece of drawing (a head, a forearm) that many frames use
## unchanged but for its place: recording takes longer than rasterising,
## so it is done once.
class Stamp:
	extends RefCounted
	var body: String
	var defs: String
	var rel: String
	var rdefs: String
	var k: float


## Stamps kept: enough for the few looks being painted at a time.
const MAX_STAMPS := 96
static var _stamps: Dictionary[String, Stamp] = {}
static var _stamp_ids: int = 1000000


## Draws what `painter` paints, in its own space, at the current
## transform; `key` names the painting.
func stamp(key: String, painter: Callable) -> void:
	var k := sqrt(absf(_ctm.determinant()))
	var full := "%s|%.3f|%d" % [key, k, int(relief_on)]
	var st: Stamp = _stamps.get(full)
	if st == null:
		var c := VecCanvas.new()
		c.relief_on = relief_on
		# Ids no other canvas or stamp uses.
		c._ids = _stamp_ids
		c.set_transform(k, 0.0, 0.0, k, 0.0, 0.0)
		painter.call(c)
		_stamp_ids = c._ids + 1
		st = Stamp.new()
		st.k = k
		st.body = "".join(c._body)
		st.defs = "".join(c._defs)
		st.rel = "".join(c._rel)
		st.rdefs = "".join(c._rdefs)
		if _stamps.size() >= MAX_STAMPS:
			_stamps.erase(_stamps.keys()[0])
		_stamps[full] = st
	var m := _ctm
	var open := '<g transform="matrix(%.4f %.4f %.4f %.4f %.2f %.2f)">' % [m.x.x / k, m.x.y / k, m.y.x / k, m.y.y / k, m.origin.x, m.origin.y]
	_defs.append(st.defs)
	_body.append(open + st.body + "</g>")
	if relief_on:
		_rdefs.append(st.rdefs)
		_rel.append(open + st.rel + "</g>")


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

func _line(p: Vector2) -> void:
	_path.append("L%.2f %.2f" % [p.x, p.y])
	_joined = ""


## The current path's data, joined once however many times it is painted
## (outline, fill, relief).
func _d() -> String:
	if _joined == "":
		_joined = "".join(_path)
	return _joined


func _dev_move(p: Vector2) -> void:
	_path.append("M%.2f %.2f" % [p.x, p.y])
	_joined = ""
	_has_cur = true
	_start = p


func _dev_cubic(c1: Vector2, c2: Vector2, p: Vector2) -> void:
	_path.append("C%.2f %.2f %.2f %.2f %.2f %.2f" % [c1.x, c1.y, c2.x, c2.y, p.x, p.y])
	_joined = ""


func _stroke_attrs() -> String:
	if _ctm.x != _det_x or _ctm.y != _det_y:
		_det_x = _ctm.x
		_det_y = _ctm.y
		_det_k = sqrt(absf(_ctm.determinant()))
	var w := line_width * _det_k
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
	var key := c if global_alpha == 1.0 else Color(c, a)
	var memo := _fills if kind == "fill" else _strokes
	var known: String = memo.get(key, "")
	if known != "":
		return known
	var out := '%s="#%s"' % [kind, c.to_html(false)] if a >= 1.0 else '%s="#%s" %s-opacity="%.3f"' % [kind, c.to_html(false), kind, a]
	if memo.size() > 4000:
		memo.clear()
	memo[key] = out
	return out


static var _fills: Dictionary[Color, String] = {}
static var _strokes: Dictionary[Color, String] = {}


## The current path's data, and a way to paint it again without building
## it again (a limb is outlined first and filled later).
func path_data() -> String:
	return _d()


func use_path(d: String) -> void:
	_path = PackedStringArray([d])
	_joined = d
	_has_cur = true


func _gradient(g: Grad) -> int:
	_ids += 1
	var m := _ctm
	var xf := 'gradientUnits="userSpaceOnUse" gradientTransform="matrix(%.3f %.3f %.3f %.3f %.2f %.2f)"' % [
		m.x.x, m.x.y, m.y.x, m.y.y, m.origin.x, m.origin.y]
	var head: String
	if g.radial:
		head = '<radialGradient id="g%d" %s fx="%.2f" fy="%.2f" fr="%.2f" cx="%.2f" cy="%.2f" r="%.2f">' % [
			_ids, xf, g.p[0], g.p[1], g.p[2], g.p[3], g.p[4], g.p[5]]
	else:
		head = '<linearGradient id="g%d" %s x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f">' % [
			_ids, xf, g.p[0], g.p[1], g.p[2], g.p[3]]
	var end := "</radialGradient>" if g.radial else "</linearGradient>"
	if g.written != "":
		_defs.append(head + g.written + end)
		return _ids
	_defs.append(head + stops_svg(g.stops) + end)
	return _ids


## Gradient stops [[offset, Color], ...] as SVG, for Grad.written.
static func stops_svg(list: Array) -> String:
	var stops := PackedStringArray()
	for s: Array in list:
		var c: Color = s[1]
		stops.append('<stop offset="%.3f" stop-color="#%s" stop-opacity="%.3f"/>' % [
			clampf(s[0], 0.0, 1.0), c.to_html(false), c.a] if c.a < 1.0 else '<stop offset="%.3f" stop-color="#%s"/>' % [clampf(s[0], 0.0, 1.0), c.to_html(false)])
	return "".join(stops)


var _det_x: Vector2 = Vector2.ZERO
var _det_y: Vector2 = Vector2.ZERO
var _det_k: float = 0.0


static func _n(v: float) -> String:
	return String.num(v, 2)
