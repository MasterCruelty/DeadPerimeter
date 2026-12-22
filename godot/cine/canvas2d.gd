class_name Canvas2D
extends RefCounted
## Immediate-mode work-alike of the browser's Canvas 2D context, drawing
## straight into canvas items through the RenderingServer, so the React
## cinematics (src/render/intro.js, defeat.js, ...) port line by line.
##
## VecCanvas (render/vec_canvas.gd) has the same method names but turns
## a drawing into an image; this one draws every frame as GPU geometry:
## paths are flattened and triangulated, strokes become polylines and
## text goes through the font atlas. Gradients are exact: a fill with a
## gradient carries per-vertex coordinates into a 1-pixel-high colour
## strip, and a small shader (canvas2d.gdshader) looks the colour up per
## pixel (linear: along the axis, radial: by distance).
##
## Supported: save/restore, translate/rotate/scale/set_transform,
## begin_path/move_to/line_to/quad_to/bezier_to/arc/ellipse/rect/
## close_path, fill/stroke, axis-aligned rect clip, fill_rect/
## stroke_rect/clear_rect, Color or VecCanvas.Grad styles, line_width/
## line_cap, set_line_dash/line_dash_offset, global_alpha, composite
## "source-over" / "multiply" / "lighter", shadow_blur on text and
## strokes, fill_text/measure_text with the font shorthand
## ("bold 14px monospace"), text_align, text_baseline, emoji drawn by
## CineIcons, cached frames (SpriteCache) and retained groups.
##
## Retained groups: group(key, painter) records a painter once into its
## own canvas item and reuses it every frame at the current transform:
## zero CPU per frame for static scenery (buildings, the fort, vehicle
## bodies). Groups are kept least-recently-used.

const SHADER := preload("res://cine/canvas2d.gdshader")
const SHADER_MUL := preload("res://cine/canvas2d_mul.gdshader")
const SHADER_ADD := preload("res://cine/canvas2d_add.gdshader")
const SHADER_PREMUL := preload("res://cine/canvas2d_premul.gdshader")
const STRIP_W := 128
const MAX_STRIPS := 384
const MAX_GROUPS := 160
const FONT_PATH := "res://fonts/DejaVuSansMono.ttf"
const FONT_BOLD_PATH := "res://fonts/DejaVuSansMono-Bold.ttf"

var fill_style: Variant = Color.BLACK
var stroke_style: Variant = Color.BLACK
var line_width: float = 1.0
var line_cap: String = "butt"
var line_join: String = "miter"
var line_dash_offset: float = 0.0
var global_alpha: float = 1.0
var text_align: String = "left"
var text_baseline: String = "alphabetic"
var shadow_blur: float = 0.0
var shadow_color: Color = Color(0, 0, 0, 0)
var global_composite_operation: String = "source-over"
var font: String = "10px monospace":
	set(v):
		if v == font:
			return
		font = v
		_parse_font(v)

## Extra space between letters, in user units (measure_text and fill_text).
var letter_spacing: float = 0.0

## Feathered fill edges (see _submit): on everything drawn into a
## retained group, and on curved shapes drawn every frame when the
## screen has under 1.75 pixels per logical pixel (above that the
## stair-steps don't show and the feather costs more than it gives).
var antialias: bool = true
## Draw calls issued since begin_frame (stats, tests).
var calls: int = 0

var _font_px: float = 10.0
var _font_bold: bool = false
var _dash: PackedFloat32Array = PackedFloat32Array()
var _ctm: Transform2D = Transform2D.IDENTITY
var _stack: Array[Array] = []
var _clip: Rect2 = Rect2()
var _has_clip: bool = false

# Path: subpaths in device space.
var _subs: Array[PackedVector2Array] = []
var _closed: Array[bool] = []
var _convex: Array[bool] = []
var _cur: PackedVector2Array = PackedVector2Array()
var _cur_convex: bool = false
var _cur_closed: bool = false

# Output: a sequence of segment items under the parent item.
var _parent: RID
var _pool: Array[RID] = []
var _used: int = 0
var _seg: RID
var _seg_mode: String = ""
var _seg_clip: Rect2 = Rect2()
var _seg_has_clip: bool = false
var _draw_index: int = 0
var _keep: Array = []   # textures referenced by this frame's draws
var _owner_groups: bool = true
var _shown: Array[RID] = []
# The path is one full ellipse: fill() can show a cached disk instead.
var _disk_xf: Transform2D
var _disk_at: int = -1
var _hair: float = 0.25

static var _materials: Dictionary[String, ShaderMaterial] = {}
static var _strips: Dictionary[int, ImageTexture] = {}
static var _fonts: Array[Font] = []
static var _groups: Dictionary[String, Dictionary] = {}
## The retained items that exist (a freed RID still says it is valid).
static var _live: Dictionary[RID, bool] = {}
static var _frame_id: int = 0
## Rehearsal: a dry canvas draws nothing and builds no path; the retained
## groups and baked layers it meets that do not exist yet go to `jobs`,
## so a cinematic can prepare its next shot a little at a time.
var dry: bool = false
static var jobs: Array[Callable] = []
static var _queued: Dictionary[String, bool] = {}
static var _scale_seen: float = 0.0


## parent: the canvas item everything is drawn under (a Control's
## get_canvas_item()).
func _init(parent: RID = RID()) -> void:
	_parent = parent
	_parse_font(font)


# ── Frame ──────────────────────────────────────────────────────────

## Starts a new frame: everything drawn in the previous one goes.
func begin_frame() -> void:
	if _owner_groups:
		_frame_id += 1
	if SpriteCache.screen_scale() != _scale_seen:
		# Text and groups are rasterised for a screen scale.
		_scale_seen = SpriteCache.screen_scale()
		clear_groups()
	for r in _pool:
		RenderingServer.canvas_item_clear(r)
	_used = 0
	_seg = RID()
	_seg_mode = ""
	_draw_index = 0
	_keep.clear()
	for r in _shown:
		# A resize or a full cache may have freed the group since.
		if _live.has(r):
			RenderingServer.canvas_item_set_visible(r, false)
	_shown.clear()
	calls = 0
	_ctm = Transform2D.IDENTITY
	_stack.clear()
	_has_clip = false
	global_alpha = 1.0
	global_composite_operation = "source-over"
	shadow_blur = 0.0
	_dash = PackedFloat32Array()
	_hair = 1.0 / maxf(SpriteCache.screen_scale(), 0.25)
	begin_path()


## Hides the items left over from a bigger previous frame.
func end_frame() -> void:
	for i in range(_used, _pool.size()):
		RenderingServer.canvas_item_clear(_pool[i])


## Frees the items (call when the host goes away).
func free_items() -> void:
	for r in _pool:
		RenderingServer.free_rid(r)
	_pool.clear()
	_used = 0


static func clear_groups() -> void:
	for k: String in _groups:
		_free_group(_groups[k])
	_groups.clear()
	for k: String in _bakes:
		var b: Dictionary = _bakes[k]
		(b["ctx"] as Canvas2D).free_items()
		(b["vp"] as Node).queue_free()
	_bakes.clear()


static func _free_group(g: Dictionary) -> void:
	for c: Canvas2D in g["ctxs"]:
		c.free_items()
	for r: RID in g["rids"]:
		_live.erase(r)
		RenderingServer.free_rid(r)


# ── State ──────────────────────────────────────────────────────────

func save() -> void:
	_stack.append([_ctm, fill_style, stroke_style, line_width, line_cap, global_alpha, font, text_align, text_baseline,
		shadow_blur, shadow_color, global_composite_operation, _dash, line_dash_offset, _clip, _has_clip])


func restore() -> void:
	if _stack.is_empty():
		return
	var s: Array = _stack.pop_back()
	_ctm = s[0]
	fill_style = s[1]
	stroke_style = s[2]
	line_width = s[3]
	line_cap = s[4]
	global_alpha = s[5]
	font = s[6]
	text_align = s[7]
	text_baseline = s[8]
	shadow_blur = s[9]
	shadow_color = s[10]
	global_composite_operation = s[11]
	_dash = s[12]
	line_dash_offset = s[13]
	_clip = s[14]
	_has_clip = s[15]


func translate(x: float, y: float) -> void:
	_ctm = _ctm * Transform2D(0.0, Vector2(x, y))


func rotate(a: float) -> void:
	_ctm = _ctm * Transform2D(a, Vector2.ZERO)


func scale(sx: float, sy: float) -> void:
	_ctm = _ctm * Transform2D(Vector2(sx, 0.0), Vector2(0.0, sy), Vector2.ZERO)


func set_transform(a: float, b: float, c: float, d: float, e: float, f: float) -> void:
	_ctm = Transform2D(Vector2(a, b), Vector2(c, d), Vector2(e, f))


func get_transform() -> Transform2D:
	return _ctm


func set_transform_matrix(m: Transform2D) -> void:
	_ctm = m


func set_line_dash(a: Array) -> void:
	_dash = PackedFloat32Array(a)


## Canvas rgba() with float channels (CSS rounds them, so do we).
static func rgba(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color8(clampi(roundi(r), 0, 255), clampi(roundi(g), 0, 255), clampi(roundi(b), 0, 255), clampi(roundi(clampf(a, 0.0, 1.0) * 255.0), 0, 255))


## JS number → string as a template literal prints it (12, not 12.0).
static func s(v: Variant) -> String:
	if v is float:
		var f: float = v
		if f == floorf(f) and absf(f) < 1e15:
			return str(int(f))
		return str(snappedf(f, 0.0001))
	return str(v)


func linear_gradient(x0: float, y0: float, x1: float, y1: float) -> VecCanvas.Grad:
	var g := VecCanvas.Grad.new()
	g.radial = false
	g.p = PackedFloat64Array([x0, y0, x1, y1])
	return g


func radial_gradient(x0: float, y0: float, r0: float, x1: float, y1: float, r1: float) -> VecCanvas.Grad:
	var g := VecCanvas.Grad.new()
	g.radial = true
	g.p = PackedFloat64Array([x0, y0, r0, x1, y1, r1])
	return g


# ── Paths ──────────────────────────────────────────────────────────

func begin_path() -> void:
	_disk_at = -1
	_subs.clear()
	_closed.clear()
	_convex.clear()
	_cur = PackedVector2Array()
	_cur_convex = false
	_cur_closed = false


func _flush_sub() -> void:
	if _cur.size() > 0:
		_subs.append(_cur)
		_closed.append(_cur_closed)
		_convex.append(_cur_convex)
	_cur = PackedVector2Array()
	_cur_convex = false
	_cur_closed = false


func move_to(x: float, y: float) -> void:
	if dry:
		return
	_flush_sub()
	_cur.append(_ctm * Vector2(x, y))


func line_to(x: float, y: float) -> void:
	if dry:
		return
	var p := _ctm * Vector2(x, y)
	if _cur.is_empty():
		_cur.append(p)
		return
	if _cur_closed:
		var st := _cur[0]
		_flush_sub()
		_cur.append(st)
	_cur_convex = false
	_cur.append(p)


func _last() -> Vector2:
	return _cur[_cur.size() - 1]


func _steps(len_dev: float) -> int:
	return clampi(int(len_dev * SpriteCache.screen_scale() / 5.0), 3, 48)


func quad_to(cx: float, cy: float, x: float, y: float) -> void:
	if dry:
		return
	if _cur.is_empty():
		move_to(cx, cy)
	_quad_dev(_last(), _ctm * Vector2(cx, cy), _ctm * Vector2(x, y))


## Flattens a quadratic in device space with one native transform:
## P(t) = p0 + 2(c - p0) t + (p0 - 2c + p) t^2 applied to cached (t, t^2).
func _quad_dev(p0: Vector2, c: Vector2, p: Vector2) -> void:
	var n := _steps(p0.distance_to(c) + c.distance_to(p))
	_cur.append_array(Transform2D(2.0 * (c - p0), p0 - 2.0 * c + p, p0) * _quad_basis(n))
	_cur_convex = false


static var _qb: Dictionary[int, PackedVector2Array] = {}


static func _quad_basis(n: int) -> PackedVector2Array:
	if _qb.has(n):
		return _qb[n]
	var b := PackedVector2Array()
	b.resize(n)
	for i in n:
		var t := float(i + 1) / n
		b[i] = Vector2(t, t * t)
	_qb[n] = b
	return b


## Cubic: split in two at t = 0.5, each half drawn as the quadratic
## that best matches it (an error well under a pixel for the curves
## the cinematics draw).
func bezier_to(c1x: float, c1y: float, c2x: float, c2y: float, x: float, y: float) -> void:
	if dry:
		return
	if _cur.is_empty():
		move_to(c1x, c1y)
	var p0 := _last()
	var c1 := _ctm * Vector2(c1x, c1y)
	var c2 := _ctm * Vector2(c2x, c2y)
	var p := _ctm * Vector2(x, y)
	var m01 := (p0 + c1) * 0.5
	var m12 := (c1 + c2) * 0.5
	var m23 := (c2 + p) * 0.5
	var a := (m01 + m12) * 0.5
	var b := (m12 + m23) * 0.5
	var mid := (a + b) * 0.5
	_quad_dev(p0, (3.0 * (m01 + a) - p0 - mid) * 0.25, mid)
	_quad_dev(mid, (3.0 * (b + m23) - mid - p) * 0.25, p)


func close_path() -> void:
	if dry:
		return
	if _cur.size() > 0:
		_cur_closed = true


func rect(x: float, y: float, w: float, h: float) -> void:
	if dry:
		return
	_flush_sub()
	_cur.append(_ctm * Vector2(x, y))
	_cur.append(_ctm * Vector2(x + w, y))
	_cur.append(_ctm * Vector2(x + w, y + h))
	_cur.append(_ctm * Vector2(x, y + h))
	_cur_closed = true
	_cur_convex = true
	_flush_sub()


func arc(x: float, y: float, r: float, a0: float, a1: float, ccw: bool = false) -> void:
	ellipse(x, y, r, r, 0.0, a0, a1, ccw)


func ellipse(cx: float, cy: float, rx: float, ry: float, rot: float, a0: float, a1: float, ccw: bool = false) -> void:
	if dry:
		return
	rx = absf(rx)
	ry = absf(ry)
	var sweep := a1 - a0
	if not ccw:
		if sweep >= TAU:
			sweep = TAU
		elif sweep < 0.0:
			sweep = fposmod(sweep, TAU)
	else:
		if sweep <= -TAU:
			sweep = -TAU
		elif sweep > 0.0:
			sweep = fposmod(sweep, TAU) - TAU
	var full := absf(sweep) >= TAU - 0.0001
	var dev_r := maxf(rx, ry) * _scale_of(_ctm)
	var n := clampi(int(absf(sweep) * sqrt(dev_r * SpriteCache.screen_scale()) * 1.6), 6, 72)
	var fresh := _cur.is_empty()
	# Points come from a cached unit circle (or arc), placed by one
	# native transform: no per-point script work.
	var xf := _ctm * Transform2D(rot, Vector2(rx, ry), 0.0, Vector2(cx, cy))
	if full:
		n = (n + 3) & ~3   # a few shared circle sizes
		var unit := _unit_circle(n, a0)
		if fresh:
			_flush_sub()
			_cur = xf * unit
			_cur_closed = true
			_cur_convex = true
			_flush_sub()
			_disk_xf = xf
			_disk_at = _subs.size()
		else:
			_cur.append_array(xf * unit)
			_cur.append(xf * Vector2(cos(a0), sin(a0)))
			_cur_convex = false
		return
	var arc_pts := PackedVector2Array()
	arc_pts.resize(n + 1)
	for i in range(n + 1):
		var a := a0 + sweep * float(i) / n
		arc_pts[i] = Vector2(cos(a), sin(a))
	_cur.append_array(xf * arc_pts)
	_cur_convex = fresh and absf(sweep) <= PI + 0.001


static var _circles: Dictionary[String, PackedVector2Array] = {}


static func _unit_circle(n: int, a0: float) -> PackedVector2Array:
	var key := "%d|%.4f" % [n, a0]
	var c: PackedVector2Array = _circles.get(key, PackedVector2Array())
	if c.is_empty():
		c.resize(n)
		for i in n:
			var a := a0 + TAU * float(i) / n
			c[i] = Vector2(cos(a), sin(a))
		_circles[key] = c
	return c


static func _scale_of(m: Transform2D) -> float:
	return sqrt(absf(m.determinant()))


# ── Output segments ────────────────────────────────────────────────

func _material(mode: String) -> ShaderMaterial:
	var m: ShaderMaterial = _materials.get(mode)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SHADER_MUL if mode == "multiply" else SHADER_ADD if mode == "lighter" else SHADER_PREMUL if mode == "premul" else SHADER
		_materials[mode] = m
	return m


## The item the next draw goes to: a new segment when the blend mode or
## the clip changed.
func _item() -> RID:
	var mode := global_composite_operation
	if mode != "multiply" and mode != "lighter" and mode != "premul":
		mode = "source-over"
	if _seg.is_valid() and mode == _seg_mode and _has_clip == _seg_has_clip and (not _has_clip or _clip == _seg_clip):
		return _seg
	if _used >= _pool.size():
		var r := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(r, _parent)
		_pool.append(r)
	_seg = _pool[_used]
	_used += 1
	RenderingServer.canvas_item_set_draw_index(_seg, _draw_index)
	_draw_index += 1
	RenderingServer.canvas_item_set_material(_seg, _material(mode).get_rid())
	RenderingServer.canvas_item_set_clip(_seg, _has_clip)
	RenderingServer.canvas_item_set_custom_rect(_seg, _has_clip, _clip)
	_seg_mode = mode
	_seg_has_clip = _has_clip
	_seg_clip = _clip
	return _seg


## Clips to the current path's bounds (only rectangles are used by the
## cinematics: the radio console's waveform box).
func clip() -> void:
	if dry:
		return
	_flush_sub()
	if _subs.is_empty():
		return
	var r := Rect2(_subs[0][0], Vector2.ZERO)
	for sp in _subs:
		for p in sp:
			r = r.expand(p)
	_clip = r.intersection(_clip) if _has_clip else r
	_has_clip = true


# ── Fill ───────────────────────────────────────────────────────────

func fill() -> void:
	if dry:
		return
	_flush_sub()
	if _disk_at == 1 and _subs.size() == 1 and fill_style is Color and _owner_groups and not _has_clip \
			and global_composite_operation == "source-over":
		# A solid circle or ellipse: one retained, anti-aliased disk,
		# placed and tinted (no geometry built per frame).
		var m := _ctm
		_ctm = _disk_xf * Transform2D(0.0, Vector2(1.0 / DISK_R, 1.0 / DISK_R), 0.0, Vector2.ZERO)
		group("disk", _paint_disk, fill_style)
		_ctm = m
		return
	for i in _subs.size():
		var pts := _subs[i]
		if pts.size() < 3:
			continue
		_fill_poly(pts, _convex[i])


func fill_rect(x: float, y: float, w: float, h: float) -> void:
	if dry:
		return
	if w == 0.0 or h == 0.0:
		return
	var pts := PackedVector2Array([_ctm * Vector2(x, y), _ctm * Vector2(x + w, y), _ctm * Vector2(x + w, y + h), _ctm * Vector2(x, y + h)])
	_fill_poly(pts, true)


## Transparent rectangle: the cinematics clear the whole frame first,
## and the overlay paints its own black backdrop, so this paints black.
func clear_rect(x: float, y: float, w: float, h: float) -> void:
	save()
	fill_style = Color.BLACK
	global_alpha = 1.0
	global_composite_operation = "source-over"
	fill_rect(x, y, w, h)
	restore()


static var _fans: Dictionary[int, PackedInt32Array] = {}


static func _fan(n: int) -> PackedInt32Array:
	if _fans.has(n):
		return _fans[n]
	var idx := PackedInt32Array()
	idx.resize((n - 2) * 3)
	for i in range(1, n - 1):
		var j := (i - 1) * 3
		idx[j] = 0
		idx[j + 1] = i
		idx[j + 2] = i + 1
	_fans[n] = idx
	return idx


static func _dedupe(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var prev := Vector2(INF, INF)
	for p in pts:
		if p.distance_squared_to(prev) > 1e-6:
			out.append(p)
			prev = p
	if out.size() > 1 and out[0].distance_squared_to(out[out.size() - 1]) <= 1e-6:
		out.remove_at(out.size() - 1)
	return out


func _fill_poly(pts: PackedVector2Array, convex: bool) -> void:
	var col := Color.WHITE
	var grad: VecCanvas.Grad = null
	if fill_style is VecCanvas.Grad:
		grad = fill_style
	else:
		col = fill_style
	col.a *= global_alpha
	if col.a <= 0.0 and grad == null:
		return
	var idx: PackedInt32Array
	if convex:
		idx = _fan(pts.size())
	else:
		idx = Geometry2D.triangulate_polygon(pts)
		if idx.is_empty():
			pts = _dedupe(pts)
			if pts.size() < 3:
				return
			idx = Geometry2D.triangulate_polygon(pts)
		if idx.is_empty():
			# Self-intersecting outline: let the clipper untangle it.
			var parts := Geometry2D.merge_polygons(pts, PackedVector2Array())
			for part in parts:
				if part.size() < 3 or Geometry2D.is_polygon_clockwise(part) != Geometry2D.is_polygon_clockwise(parts[0]):
					continue   # a hole
				var pi := Geometry2D.triangulate_polygon(part)
				if not pi.is_empty():
					_submit(part, pi, col, grad)
			return
	_submit(pts, idx, col, grad)


func _submit(pts: PackedVector2Array, idx: PackedInt32Array, col: Color, grad: VecCanvas.Grad) -> void:
	var rid := _item()
	calls += 1
	if grad == null:
		RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, PackedColorArray([col]))
		if col.a >= 0.45 and antialias and (not _owner_groups or (pts.size() > 4 and _hair > 1.0 / 1.75)):
			# The compatibility renderer has no 2D MSAA: feather the edge
			# with a hair-thin anti-aliased outline (what Polygon2D does).
			var ring := pts.duplicate()
			ring.append(pts[0])
			RenderingServer.canvas_item_add_polyline(rid, ring, PackedColorArray([col]), _hair, true)
		return
	var strip := _strip(grad)
	var uvs := _grad_uvs(grad, pts)
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(Color(1, 1, 1, global_alpha))
	_keep.append(strip)
	RenderingServer.canvas_item_add_triangle_array(rid, idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), strip.get_rid())


## Per-vertex gradient coordinates. Linear: (t along the axis, 1000) —
## the shader reads x when y is that marker. Radial: offset from the
## centre in radii — the shader takes its length.
func _grad_uvs(g: VecCanvas.Grad, pts: PackedVector2Array) -> PackedVector2Array:
	var inv := _ctm.affine_inverse()
	if not g.radial:
		var p0 := Vector2(g.p[0], g.p[1])
		var d := Vector2(g.p[2], g.p[3]) - p0
		var l2 := maxf(d.length_squared(), 1e-9)
		# u = (p - p0) . d / |d|^2, v = 1000 (the shader's marker)
		var m := Transform2D(Vector2(d.x / l2, 0.0), Vector2(d.y / l2, 0.0), Vector2(-p0.dot(d) / l2, 1000.0))
		return (m * inv) * pts
	var c := Vector2(g.p[3], g.p[4])
	var r := maxf(g.p[5], 1e-6)
	var mr := Transform2D(0.0, Vector2(1.0 / r, 1.0 / r), 0.0, -c / r)
	return (mr * inv) * pts


## The colour strip of a gradient (cached by its stops). Radial
## gradients with an inner radius are remapped so strip x = distance /
## outer radius.
func _strip(g: VecCanvas.Grad) -> ImageTexture:
	var q := 0.0
	if g.radial and g.p[5] > 0.0:
		q = clampf(g.p[2] / g.p[5], 0.0, 0.999)
	var key := hash([q, g.stops])
	var tex: ImageTexture = _strips.get(key)
	if tex != null:
		return tex
	var stops := g.stops.duplicate()
	stops.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var data := PackedByteArray()
	data.resize(STRIP_W * 4)
	for i in STRIP_W:
		var x := float(i) / (STRIP_W - 1)
		var t := clampf((x - q) / (1.0 - q), 0.0, 1.0) if q > 0.0 else x
		var c := _sample(stops, t)
		# Premultiplied interpolation, as browsers do.
		data[i * 4] = clampi(roundi(c.r * 255.0), 0, 255)
		data[i * 4 + 1] = clampi(roundi(c.g * 255.0), 0, 255)
		data[i * 4 + 2] = clampi(roundi(c.b * 255.0), 0, 255)
		data[i * 4 + 3] = clampi(roundi(c.a * 255.0), 0, 255)
	var img := Image.create_from_data(STRIP_W, 1, false, Image.FORMAT_RGBA8, data)
	tex = ImageTexture.create_from_image(img)
	if _strips.size() >= MAX_STRIPS:
		_strips.erase(_strips.keys()[0])
	_strips[key] = tex
	return tex


static func _sample(stops: Array, t: float) -> Color:
	if stops.is_empty():
		return Color(0, 0, 0, 0)
	if t <= float(stops[0][0]):
		return stops[0][1]
	for i in range(1, stops.size()):
		var o: float = stops[i][0]
		if t <= o:
			var o0: float = stops[i - 1][0]
			var a: Color = stops[i - 1][1]
			var b: Color = stops[i][1]
			var k := 0.0 if o <= o0 else (t - o0) / (o - o0)
			# Interpolate premultiplied colour so a fade to transparent
			# black keeps its hue, then un-premultiply.
			var pa := Color(a.r * a.a, a.g * a.a, a.b * a.a, a.a)
			var pb := Color(b.r * b.a, b.g * b.a, b.b * b.a, b.a)
			var m := pa.lerp(pb, k)
			if m.a <= 0.0001:
				return Color(m.r, m.g, m.b, 0.0)
			return Color(m.r / m.a, m.g / m.a, m.b / m.a, m.a)
	return stops[stops.size() - 1][1]


# ── Stroke ─────────────────────────────────────────────────────────

func stroke() -> void:
	if dry:
		return
	_flush_sub()
	var col := _stroke_color()
	if col.a <= 0.0:
		return
	var w := line_width * _scale_of(_ctm)
	for i in _subs.size():
		var pts := _subs[i]
		if pts.size() < 2:
			continue
		if _closed[i]:
			pts = pts.duplicate()
			pts.append(pts[0])
		_stroke_poly(pts, col, w, _closed[i])


func _stroke_color() -> Color:
	var col: Color
	if stroke_style is VecCanvas.Grad:
		var g: VecCanvas.Grad = stroke_style
		col = _sample(g.stops, 0.5)
	else:
		col = stroke_style
	col.a *= global_alpha
	return col


func _stroke_poly(pts: PackedVector2Array, col: Color, w: float, closed: bool) -> void:
	var rid := _item()
	if shadow_blur > 0.0 and shadow_color.a > 0.0:
		# Canvas shadowBlur is a Gaussian of sigma blur / 2: two soft
		# wide strokes read the same at play size.
		for k: float in [1.2, 0.6]:
			var sc := shadow_color
			sc.a *= 0.11 * global_alpha
			RenderingServer.canvas_item_add_polyline(rid, pts, PackedColorArray([sc]), w + shadow_blur * k * _scale_of(_ctm), true)
	if not _dash.is_empty():
		_stroke_dashed(rid, pts, col, w)
		return
	calls += 1
	RenderingServer.canvas_item_add_polyline(rid, pts, PackedColorArray([col]), w, true)
	if line_cap == "round" and not closed and w > 1.2:
		var r := w * 0.5
		for p: Vector2 in [pts[0], pts[pts.size() - 1]]:
			RenderingServer.canvas_item_add_circle(rid, p, r, col, true)


func _stroke_dashed(rid: RID, pts: PackedVector2Array, col: Color, w: float) -> void:
	var sc := _scale_of(_ctm)
	var total := 0.0
	for d in _dash:
		total += d * sc
	if total <= 0.0:
		return
	var segs := PackedVector2Array()
	var pos := fposmod(line_dash_offset * sc, total)
	var di := 0
	# Find where the offset lands in the pattern.
	var acc := 0.0
	while true:
		var dl := _dash[di % _dash.size()] * sc
		if acc + dl > pos:
			break
		acc += dl
		di += 1
	var left := _dash[di % _dash.size()] * sc - (pos - acc)
	var on := di % 2 == 0
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var l := a.distance_to(b)
		var t := 0.0
		while t < l:
			var step := minf(left, l - t)
			if on:
				segs.append(a.lerp(b, t / l))
				segs.append(a.lerp(b, (t + step) / l))
			t += step
			left -= step
			if left <= 0.0001:
				di += 1
				left = _dash[di % _dash.size()] * sc
				on = di % 2 == 0
	if segs.size() >= 2:
		calls += 1
		RenderingServer.canvas_item_add_multiline(rid, segs, PackedColorArray([col]), w, true)


func stroke_rect(x: float, y: float, w: float, h: float) -> void:
	if dry:
		return
	begin_path()
	rect(x, y, w, h)
	stroke()
	begin_path()


# ── Text ───────────────────────────────────────────────────────────

func _parse_font(f: String) -> void:
	_font_bold = f.contains("bold")
	var m := RegEx.create_from_string("([0-9.]+)px").search(f)
	_font_px = float(m.get_string(1)) if m != null else 10.0


static func _font(bold: bool) -> Font:
	if _fonts.is_empty():
		for p: String in [FONT_PATH, FONT_BOLD_PATH]:
			var base: FontFile = load(p)
			var fv := FontVariation.new()
			fv.base_font = base
			var lib: FontFile = load(Style.BOLD_PATH if p == FONT_BOLD_PATH else Style.REGULAR_PATH)
			fv.fallbacks = [lib]
			_fonts.append(fv)
	return _fonts[1 if bold else 0]


## Text runs: plain text and emoji (drawn by CineIcons).
static func _runs(text: String) -> Array:
	var out: Array = []
	var buf := ""
	var i := 0
	while i < text.length():
		var c := text.unicode_at(i)
		if Icons._is_emoji(c):
			if buf != "":
				out.append(["t", buf])
				buf = ""
			var e := text.substr(i, 1)
			i += 1
			while i < text.length() and (text.unicode_at(i) == 0xFE0F or text.unicode_at(i) == 0x200D):
				i += 1
			out.append(["e", e])
			continue
		if c == 0xFE0F:
			i += 1
			continue
		buf += text.substr(i, 1)
		i += 1
	if buf != "":
		out.append(["t", buf])
	return out


const EMOJI_EM := 1.2


## Width in user units of `text` in the current font.
func measure_text(text: String) -> float:
	var f := _font(_font_bold)
	var w := 0.0
	for r: Array in _runs(text):
		if r[0] == "e":
			w += _font_px * EMOJI_EM
		else:
			# Measured at a large size for sub-pixel precision.
			w += f.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * _font_px / 64.0
	return w + letter_spacing * maxi(0, text.length() - 1)


## The font with its letters `px` pixels further apart.
static var _spaced: Dictionary[int, FontVariation] = {}


static func _spaced_font(bold: bool, px: int) -> Font:
	if px == 0:
		return _font(bold)
	var key := px * 2 + int(bold)
	var fv: FontVariation = _spaced.get(key)
	if fv == null:
		fv = (_font(bold) as FontVariation).duplicate()
		fv.spacing_glyph = px
		_spaced[key] = fv
	return fv


func fill_text(text: String, x: float, y: float) -> void:
	if dry:
		return
	if text.is_empty():
		return
	var col: Color = fill_style if fill_style is Color else _sample((fill_style as VecCanvas.Grad).stops, 0.5)
	col.a *= global_alpha
	if col.a <= 0.0:
		return
	var w := measure_text(text)
	if text_align == "center":
		x -= w * 0.5
	elif text_align == "right" or text_align == "end":
		x -= w
	var f := _font(_font_bold)
	var k := _scale_of(_ctm) * SpriteCache.screen_scale()
	var fs := maxi(1, roundi(_font_px * k))
	var kk := float(fs) / _font_px    # actual texels per user unit
	f = _spaced_font(_font_bold, roundi(letter_spacing * kk))
	if text_baseline == "middle":
		y += (f.get_ascent(fs) - f.get_descent(fs)) * 0.5 / kk
	elif text_baseline == "top":
		y += f.get_ascent(fs) / kk
	elif text_baseline == "bottom":
		y -= f.get_descent(fs) / kk
	var rid := _item()
	calls += 1
	RenderingServer.canvas_item_add_set_transform(rid, _ctm * Transform2D(0.0, Vector2(1.0 / kk, 1.0 / kk), 0.0, Vector2.ZERO))
	var cx := x
	for r: Array in _runs(text):
		if r[0] == "e":
			var sz := _font_px * EMOJI_EM
			RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)
			CineIcons.draw(self, r[1], cx + _font_px * 0.1, y - _font_px * 0.88, _font_px)
			RenderingServer.canvas_item_add_set_transform(rid, _ctm * Transform2D(0.0, Vector2(1.0 / kk, 1.0 / kk), 0.0, Vector2.ZERO))
			cx += sz
			continue
		var s_txt: String = r[1]
		var pos := Vector2(cx * kk, y * kk)
		if shadow_blur > 0.0 and shadow_color.a > 0.0:
			var steps := 5
			for i in steps:
				var rad := shadow_blur * kk * (1.0 - float(i) / steps)
				var sc := shadow_color
				sc.a *= global_alpha * 0.45 / steps
				f.draw_string_outline(rid, pos, s_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(rad * 2.0), sc)
		f.draw_string(rid, pos, s_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		cx += _font(_font_bold).get_string_size(s_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * _font_px / 64.0 + letter_spacing * s_txt.length()
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)


# ── Images, cached frames, retained groups ─────────────────────────

## Draws a SpriteCache frame with its origin at the current transform's
## origin (blit() in src/render/actors/paint.js).
func blit(f: SpriteCache.Frame, alpha: float = 1.0) -> void:
	if dry:
		return
	var rid := _item()
	calls += 1
	_keep.append(f.tex)
	RenderingServer.canvas_item_add_set_transform(rid, _ctm)
	RenderingServer.canvas_item_add_texture_rect(rid, f.rect(), f.tex.get_rid(), false, Color(1, 1, 1, global_alpha * alpha))
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)


func draw_texture(tex: Texture2D, r: Rect2, modulate: Color = Color.WHITE) -> void:
	if dry:
		return
	var rid := _item()
	calls += 1
	_keep.append(tex)
	modulate.a *= global_alpha
	RenderingServer.canvas_item_add_set_transform(rid, _ctm)
	RenderingServer.canvas_item_add_texture_rect(rid, r, tex.get_rid(), false, modulate)
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)


func draw_texture_region(tex: Texture2D, r: Rect2, src: Rect2, modulate: Color = Color.WHITE) -> void:
	if dry:
		return
	var rid := _item()
	calls += 1
	_keep.append(tex)
	modulate.a *= global_alpha
	RenderingServer.canvas_item_add_set_transform(rid, _ctm)
	RenderingServer.canvas_item_add_texture_rect_region(rid, r, tex.get_rid(), src, modulate)
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)


## Draws `painter` (a Callable taking a Canvas2D) once into a retained
## item and shows it at the current transform. `key` must name exactly
## what the painter draws. A group shown several times in a frame gets
## one retained copy per use. Global alpha (times `tint`) applies
## through the item's modulate; composite and clip inside the group's
## own drawing are kept.
func group(key: String, painter: Callable, tint: Color = Color.WHITE) -> void:
	if dry:
		if not _groups.has(key) and not _queued.has(key):
			_queued[key] = true
			jobs.append(_prepare_group.bind(key, painter))
		return
	var g: Dictionary = _groups.get(key, {})
	if g.is_empty():
		g = _new_group(key)
	elif g["frame"] != _frame_id:
		_groups.erase(key)   # LRU touch, once a frame
		_groups[key] = g
	if g["frame"] != _frame_id:
		g["frame"] = _frame_id
		g["used"] = 0
	var rids: Array[RID] = g["rids"]
	var used: int = g["used"]
	if used >= rids.size():
		_paint_copy(g, painter)
	var r: RID = rids[used]
	g["used"] = used + 1
	_seg = RID()   # what follows goes on top of the group
	RenderingServer.canvas_item_set_parent(r, _parent)
	RenderingServer.canvas_item_set_draw_index(r, _draw_index)
	_draw_index += 1
	RenderingServer.canvas_item_set_transform(r, _ctm)
	RenderingServer.canvas_item_set_modulate(r, Color(tint, tint.a * global_alpha))
	RenderingServer.canvas_item_set_visible(r, true)
	calls += 1
	_shown.append(r)


static func _new_group(key: String) -> Dictionary:
	var g := {rids = [] as Array[RID], ctxs = [] as Array[Canvas2D], frame = -1, used = 0}
	if _groups.size() >= MAX_GROUPS:
		var old: String = _groups.keys()[0]
		_free_group(_groups[old])
		_groups.erase(old)
	_groups[key] = g
	return g


## One more retained copy of a group (not shown until group() places it).
static func _paint_copy(g: Dictionary, painter: Callable) -> void:
	var nr := RenderingServer.canvas_item_create()
	_live[nr] = true
	var c := Canvas2D.new(nr)
	c._owner_groups = false
	c.begin_frame()
	painter.call(c)
	c.end_frame()
	(g["rids"] as Array[RID]).append(nr)
	(g["ctxs"] as Array[Canvas2D]).append(c)


static func _prepare_group(key: String, painter: Callable) -> void:
	_queued.erase(key)
	if not _groups.has(key):
		_paint_copy(_new_group(key), painter)


static func _prepare_bake(key: String, rect: Rect2, painter: Callable) -> void:
	_queued.erase(key)
	if not _bakes.has(key):
		_bake(key, rect, painter)


## Forgets the jobs not run yet (the cinematic is over).
static func drop_jobs() -> void:
	jobs.clear()
	_queued.clear()


const DISK_R := 64.0


static func _paint_disk(g: Canvas2D) -> void:
	g.fill_style = Color.WHITE
	g.begin_path()
	g.arc(0.0, 0.0, DISK_R, 0.0, TAU)
	g.fill()


## Where baked groups render (a node in the tree: the Cine autoload).
static var bake_host: Node
static var _bakes: Dictionary[String, Dictionary] = {}
const BAKE_MAX_PX := 4096


## Like group(), for big static layers (the sky, the city, the road):
## the painter renders once into an off-screen texture at screen
## resolution, which is then one textured quad per frame instead of
## thousands of retained shapes. `rect` bounds what the painter draws.
## Until the texture is ready (the frame after) it shows as a group.
func baked(key: String, rect: Rect2, painter: Callable) -> void:
	var can := bake_host != null and bake_host.is_inside_tree() and DisplayServer.get_name() != "headless"
	if dry:
		if can and not _bakes.has(key) and not _queued.has(key):
			_queued[key] = true
			jobs.append(_prepare_bake.bind(key, rect, painter))
		elif not can:
			group(key, painter)
		return
	var b: Dictionary = _bakes.get(key, {})
	if b.is_empty():
		if not can:
			group(key, painter)
			return
		b = _bake(key, rect, painter)
	if Engine.get_frames_drawn() <= int(b["frame"]) + 1:
		group(key, painter)
		return
	var vpn: SubViewport = b["vp"]
	var mode := global_composite_operation
	global_composite_operation = "premul"
	draw_texture(vpn.get_texture(), b["rect"])
	global_composite_operation = mode


static func _bake(key: String, rect: Rect2, painter: Callable) -> Dictionary:
	var k := minf(SpriteCache.screen_scale(), minf(BAKE_MAX_PX / rect.size.x, BAKE_MAX_PX / rect.size.y))
	var vp := SubViewport.new()
	vp.size = Vector2i(ceili(rect.size.x * k), ceili(rect.size.y * k))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	var holder := Node2D.new()
	holder.transform = Transform2D(0.0, Vector2(k, k), 0.0, -rect.position * k)
	vp.add_child(holder)
	bake_host.add_child(vp)
	var c := Canvas2D.new(holder.get_canvas_item())
	c._owner_groups = false
	c._hair = 1.0 / k
	c.begin_frame()
	c._hair = 1.0 / k
	painter.call(c)
	c.end_frame()
	var b := {vp = vp, ctx = c, frame = Engine.get_frames_drawn(), rect = rect}
	_bakes[key] = b
	return b
