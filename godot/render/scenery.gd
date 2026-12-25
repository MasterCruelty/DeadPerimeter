class_name Scenery
## Static scenery painted once by the GPU into textures.
##
## A layer (a piece of skyline, a stretch of street, the fort wall) is
## drawn by a painter through a Pen, into a viewport that renders one
## frame and is then only a texture: bake(key, rect, k, painter). Walls
## and floors get their material from surface.gdshader at bake time
## (Pen.surf), so a brick wall costs one quad to paint and nothing to
## show. Layers with a transparent background hold premultiplied colour:
## draw them on an item with premult(), or with Canvas2D's "premul".
##
## release(prefix, keep) frees the layers of a world that went out of
## reach; memory() reports what is held.

const CONCRETE := 1
const BRICK := 2
const PLASTER := 3
const TILES := 4
const ASPHALT := 5
const PLANKS := 6
const SHEET := 7
const WALLPAPER := 8
const FLOOR_TILES := 9
const CHECKER := 10
const FLOORBOARDS := 11
const EARTH := 12
const STEEL := 13
const FAR_WALL := 14

const FIRE_FRAMES := 16
const FIRE_CELL := Vector2(64, 96)
## Widest side of a baked texture (WebGL 2 devices take at least this).
const MAX_PX := 4096.0


class Bake:
	extends RefCounted
	var vp: SubViewport
	var root: RID
	var items: Array[RID] = []
	var keep: Array = []
	var rect: Rect2
	var k: float
	var frame: int
	var tex: Texture2D

	func bytes() -> int:
		return vp.size.x * vp.size.y * 4 if vp != null else 0


## Draws into a bake, in the layer's logical coordinates. Consecutive
## shapes of one material share a canvas item.
class Pen:
	extends RefCounted
	var bake: Bake
	## What the layer covers: shapes entirely outside are skipped.
	var view: Rect2
	## Shapes sent so far (budget tests).
	var count: int = 0
	## Tests: the rectangles drawn, in layer coordinates (null = not kept).
	var log: Variant = null
	var _cur: RID
	var _mode: int = -999
	var _xf: Transform2D = Transform2D.IDENTITY
	var _stack: Array[Transform2D] = []

	func save() -> void:
		_stack.append(_xf)

	func restore() -> void:
		_xf = _stack.pop_back()
		_apply()

	func at(x: float, y: float, sx: float = 1.0, sy: float = 1.0, a: float = 0.0) -> void:
		_xf = _xf * Transform2D(a, Vector2(sx, sy), 0.0, Vector2(x, y))
		_apply()

	func _apply() -> void:
		if _cur.is_valid():
			RenderingServer.canvas_item_add_set_transform(_cur, _xf)

	## The item for a mode: 0 plain, -1 additive, > 0 a surface material.
	func _item(mode: int) -> RID:
		count += 1
		if mode == _mode:
			return _cur
		_mode = mode
		_cur = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_cur, bake.root)
		RenderingServer.canvas_item_set_draw_index(_cur, bake.items.size())
		bake.items.append(_cur)
		if mode != 0:
			var mat := Scenery._material(mode)
			bake.keep.append(mat)
			RenderingServer.canvas_item_set_material(_cur, mat.get_rid())
		_apply()
		return _cur

	func out(r: Rect2) -> bool:
		return not view.intersects(_xf * r)

	func rect(x: float, y: float, w: float, h: float, col: Color) -> void:
		var r := Rect2(x, y, w, h)
		if out(r):
			return
		if log is Array:
			(log as Array).append(_xf * r)
		RenderingServer.canvas_item_add_rect(_item(0), r, col)

	## A material over a rectangle; `off` shifts its pattern.
	func surf(kind: int, x: float, y: float, w: float, h: float, col: Color, off: Vector2 = Vector2.ZERO) -> void:
		if out(Rect2(x, y, w, h)):
			return
		surf_poly(kind, PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), col, off)

	func surf_poly(kind: int, pts: PackedVector2Array, col: Color, off: Vector2 = Vector2.ZERO) -> void:
		var idx := Geometry2D.triangulate_polygon(pts)
		if idx.is_empty():
			return
		var uv := Transform2D(0.0, off) * pts
		RenderingServer.canvas_item_add_triangle_array(_item(kind), idx, pts, PackedColorArray([col]), uv)

	## Four corner colours: top left, top right, bottom right, bottom left.
	func quad(x: float, y: float, w: float, h: float, tl: Color, tr: Color, br: Color, bl: Color, add: bool = false) -> void:
		if out(Rect2(x, y, w, h)):
			return
		RenderingServer.canvas_item_add_polygon(_item(-1 if add else 0), PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), PackedColorArray([tl, tr, br, bl]))

	func vgrad(x: float, y: float, w: float, h: float, top: Color, bot: Color, add: bool = false) -> void:
		quad(x, y, w, h, top, top, bot, bot, add)

	func hgrad(x: float, y: float, w: float, h: float, left: Color, right: Color, add: bool = false) -> void:
		quad(x, y, w, h, left, right, right, left, add)

	## A filled outline with a feathered edge.
	func poly(pts: PackedVector2Array, col: Color, feather: bool = true) -> void:
		var idx := Geometry2D.triangulate_polygon(pts)
		if idx.is_empty():
			return
		var it := _item(0)
		RenderingServer.canvas_item_add_triangle_array(it, idx, pts, PackedColorArray([col]))
		if feather and col.a > 0.4:
			var ring := pts.duplicate()
			ring.append(pts[0])
			RenderingServer.canvas_item_add_polyline(it, ring, PackedColorArray([col]), 0.5, true)

	## A polygon with one colour per point.
	func shade(pts: PackedVector2Array, cols: PackedColorArray, add: bool = false) -> void:
		var idx := Geometry2D.triangulate_polygon(pts)
		if not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(_item(-1 if add else 0), idx, pts, cols)

	func line(x0: float, y0: float, x1: float, y1: float, w: float, col: Color) -> void:
		var a := Vector2(x0, y0)
		var b := Vector2(x1, y1)
		if out(Rect2(a, Vector2.ZERO).expand(b).grow(w)):
			return
		RenderingServer.canvas_item_add_line(_item(0), a, b, col, w, true)

	func path(pts: PackedVector2Array, w: float, col: Color) -> void:
		RenderingServer.canvas_item_add_polyline(_item(0), pts, PackedColorArray([col]), w, true)

	## A cable hanging between two points.
	func cable(x0: float, y0: float, x1: float, y1: float, sag: float, w: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			pts.append(Vector2(lerpf(x0, x1, t), lerpf(y0, y1, t) + sag * 4.0 * t * (1.0 - t)))
		path(pts, w, col)

	func ell(x: float, y: float, rx: float, ry: float, col: Color, a: float = 0.0) -> void:
		if out(Rect2(x - rx - ry, y - rx - ry, 2 * (rx + ry), 2 * (rx + ry))):
			return
		var pts := PackedVector2Array()
		var n := 14 if maxf(rx, ry) < 5.0 else 28
		for i in n:
			var t := TAU * i / n
			pts.append(Vector2(x, y) + Vector2(cos(t) * rx, sin(t) * ry).rotated(a))
		poly(pts, col)

	func circ(x: float, y: float, r: float, col: Color) -> void:
		ell(x, y, r, r, col)

	func ring(x: float, y: float, r: float, w: float, col: Color, a0: float = 0.0, a1: float = TAU) -> void:
		var pts := PackedVector2Array()
		for i in 25:
			var t := lerpf(a0, a1, i / 24.0)
			pts.append(Vector2(x + cos(t) * r, y + sin(t) * r))
		path(pts, w, col)

	## A soft spot: light when `add`, else a stain or shadow.
	func glow(x: float, y: float, rx: float, ry: float, col: Color, add: bool = true) -> void:
		var r := Rect2(x - rx, y - ry, rx * 2, ry * 2)
		if out(r):
			return
		var t := Fx.radial([[0.0, Color(1, 1, 1, 1)], [0.35, Color(1, 1, 1, 0.52)], [0.7, Color(1, 1, 1, 0.13)], [1.0, Color(1, 1, 1, 0)]])
		bake.keep.append(t)
		RenderingServer.canvas_item_add_texture_rect(_item(-1 if add else 0), r, t.get_rid(), false, col)

	## Text, `size` in logical units; align 0 centre, -1 left, 1 right.
	func text(x: float, y: float, s: String, size: float, col: Color, align: int = 0, bold: bool = true, sx: float = 1.0) -> void:
		var f := Style.bold() if bold else Style.regular()
		# Rasterised large and drawn small: the pen's scale is unknown to
		# the font.
		var px := clampi(roundi(size * bake.k), 8, 96)
		var u := size / px
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * u * sx
		save()
		at(x - (w / 2 if align == 0 else w if align > 0 else 0.0), y, u * sx, u)
		f.draw_string(_item(0), Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		restore()

	## Width of text() with the same arguments.
	func text_w(s: String, size: float, bold: bool = true) -> float:
		return (Style.bold() if bold else Style.regular()).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x * size / 32.0


static var _bakes: Dictionary[String, Bake] = {}
static var _mats: Dictionary[int, Material] = {}
static var _live: Dictionary[int, SubViewport] = {}
static var _host: Node
static var _premult: ShaderMaterial
## Layers painted so far (stats, tests).
static var painted: int = 0


static func _material(mode: int) -> Material:
	var m: Material = _mats.get(mode)
	if m == null:
		if mode < 0:
			var am := ShaderMaterial.new()
			am.shader = load("res://render/add_light.gdshader")
			m = am
		else:
			var sm := ShaderMaterial.new()
			sm.shader = load("res://render/surface.gdshader")
			sm.set_shader_parameter("kind", mode)
			m = sm
		_mats[mode] = m
	return m


static func premult() -> ShaderMaterial:
	if _premult == null:
		_premult = ShaderMaterial.new()
		_premult.shader = load("res://render/premult.gdshader")
	return _premult


static func _parent() -> Node:
	if _host == null or not is_instance_valid(_host):
		_host = Node.new()
		_host.name = "Scenery"
		WorldView.early().add_child(_host)
	return _host


static func _viewport(size: Vector2i, clear: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.transparent_bg = clear
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_parent().add_child(vp)
	return vp


## The densest a layer may be baked at the current graphics level.
static func max_k() -> float:
	return 2.0 if Gfx.level == Gfx.HIGH else 1.5 if Gfx.level == Gfx.MEDIUM else 1.25


static func has(key: String) -> bool:
	return _bakes.has(key)


## The texture of a layer: `rect` of logical space, painted by `painter`
## (a Callable taking a Pen) at `k` texels per unit the first time. The
## texture can be drawn in the same frame.
static func bake(key: String, rect: Rect2, k: float, painter: Callable, clear: bool = true) -> Texture2D:
	var b: Bake = _bakes.get(key)
	if b != null:
		if b.root.is_valid() and Engine.get_frames_drawn() > b.frame + 2:
			_drop_items(b)
		return b.tex
	k = minf(k, MAX_PX / maxf(rect.size.x, rect.size.y))
	b = Bake.new()
	b.rect = rect
	b.k = k
	b.frame = Engine.get_frames_drawn()
	b.vp = _viewport(Vector2i((rect.size * k).ceil()), clear)
	b.root = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(b.root, b.vp.find_world_2d().canvas)
	RenderingServer.canvas_item_set_transform(b.root, Transform2D(0.0, Vector2(k, k), 0.0, -rect.position * k))
	var pen := Pen.new()
	pen.bake = b
	pen.view = rect
	painter.call(pen)
	b.tex = b.vp.get_texture()
	_bakes[key] = b
	painted += 1
	return b.tex


## Runs a painter without keeping a texture and returns its pen: shape
## count and rectangles (tests).
static func dry_run(rect: Rect2, painter: Callable) -> Pen:
	var b := Bake.new()
	b.k = 1.0
	b.root = RenderingServer.canvas_item_create()
	var pen := Pen.new()
	pen.bake = b
	pen.view = rect
	pen.log = []
	painter.call(pen)
	_drop_items(b)
	return pen


static func _drop_items(b: Bake) -> void:
	for r in b.items:
		RenderingServer.free_rid(r)
	b.items.clear()
	b.keep.clear()
	if b.root.is_valid():
		RenderingServer.free_rid(b.root)
		b.root = RID()


## Frees the layers whose key starts with `prefix`, except those in
## `keep`.
static func release(prefix: String, keep: Array = []) -> void:
	for key: String in _bakes.keys():
		if not key.begins_with(prefix) or keep.has(key):
			continue
		var b := _bakes[key]
		_drop_items(b)
		b.vp.queue_free()
		_bakes.erase(key)


## Texture bytes of the baked layers.
static func memory(prefix: String = "") -> int:
	var sum := 0
	for key: String in _bakes:
		if key.begins_with(prefix):
			sum += _bakes[key].bytes()
	return sum


# ── Moving textures ────────────────────────────────────────────────

const FIRE := 0
const SMOKE := 1
const CLOUDS := 2
const MIST := 3
const LIVE_SIZE := [Vector2i(512, 192), Vector2i(128, 256), Vector2i(512, 128), Vector2i(256, 64)]


## A texture computed once by scenery_tex.gdshader (premultiplied).
static func live_tex(kind: int) -> Texture2D:
	var vp: SubViewport = _live.get(kind)
	if vp == null or not is_instance_valid(vp):
		vp = _viewport(LIVE_SIZE[kind], true)
		var r := ColorRect.new()
		r.size = Vector2(LIVE_SIZE[kind])
		var m := ShaderMaterial.new()
		m.shader = load("res://render/scenery_tex.gdshader")
		m.set_shader_parameter("kind", kind)
		r.material = m
		vp.add_child(r)
		_live[kind] = vp
	return vp.get_texture()


## The frame of the fire texture showing at `now`; `seed` offsets it.
static func fire_src(now: float, seed: float) -> Rect2:
	var f := posmod(int(now / 62.0 + seed * 5.3), FIRE_FRAMES)
	return Rect2(Vector2(f % 8, f / 8) * FIRE_CELL, FIRE_CELL)


## Flames standing on `base` (premult item): `w` wide, `h` tall.
static func flames(ci: CanvasItem, base: Vector2, w: float, h: float, now: float, seed: float = 0.0, a: float = 1.0) -> void:
	ci.draw_texture_rect_region(live_tex(FIRE), Rect2(base.x - w / 2, base.y - h, w, h), fire_src(now, seed), Color(a, a, a, a))


## Flames whose feet fade into what they stand on, all in one mesh
## (premult item).
class FlameBed:
	var _pts := PackedVector2Array()
	var _cols := PackedColorArray()
	var _uvs := PackedVector2Array()
	var _idx := PackedInt32Array()

	func add(base: Vector2, w: float, h: float, now: float, seed: float) -> void:
		var size: Vector2 = LIVE_SIZE[FIRE]
		var src := Scenery.fire_src(now, seed).grow(-1.0)
		var n := _pts.size()
		for row in 3:
			var t: float = [0.0, 0.58, 1.0][row]
			var a := 0.0 if row == 2 else 1.0
			for side in 2:
				_pts.append(Vector2(base.x + (side - 0.5) * w, base.y - h * (1.0 - t)))
				_uvs.append((src.position + src.size * Vector2(side, t)) / size)
				_cols.append(Color(a, a, a, a))
		_idx.append_array([n, n + 1, n + 3, n, n + 3, n + 2, n + 2, n + 3, n + 5, n + 2, n + 5, n + 4])

	func draw(ci: CanvasItem) -> void:
		if not _idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _idx, _pts, _cols, _uvs, PackedInt32Array(), PackedFloat32Array(), Scenery.live_tex(FIRE).get_rid())


static var _soft: Texture2D


## White soft spot with premultiplied falloff.
static func soft() -> Texture2D:
	if _soft == null:
		_soft = Fx.radial([[0.0, Color(1, 1, 1, 1)], [0.35, Color(0.52, 0.52, 0.52, 0.52)], [0.7, Color(0.13, 0.13, 0.13, 0.13)], [1.0, Color(0, 0, 0, 0)]])
	return _soft


## Light added around `c` (premult item).
static func light(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	ci.draw_texture_rect(soft(), Rect2(c.x - rx, c.y - ry, rx * 2, ry * 2), false, Color(col.r * col.a, col.g * col.a, col.b * col.a, 0.0))


## A stretch of smoke climbing from `from` to `to`, `w0` wide at the
## foot and `w1` at the top (premult item with texture repeat on).
static func smoke(ci: CanvasItem, from: Vector2, to: Vector2, w0: float, w1: float, bend: float, now: float, seed: float, foot: Color, top: Color) -> void:
	var n := 9
	var tex := live_tex(SMOKE)
	var L := PackedVector2Array()
	var R := PackedVector2Array()
	var len := maxf(1.0, (to - from).length())
	var scroll := fposmod(now / 15000.0 + seed * 0.37, 1.0)
	for i in n + 1:
		var t := i / float(n)
		var c := from.lerp(to, t) + Vector2(bend * t * t + sin(now / 2600.0 + t * 5.0 + seed) * 5.0 * t, 0)
		var w := lerpf(w0, w1, pow(t, 0.8)) / 2
		L.append(c - Vector2(w, 0))
		R.append(c + Vector2(w, 0))
	# One mesh a plume: a draw call each is what a browser feels most.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var u := fposmod(seed * 0.5, 1.0)
	for i in n + 1:
		var t := i / float(n)
		var c := _smoke_col(foot, top, t)
		var v := scroll - t * len / 300.0 + u
		pts.append(L[i])
		pts.append(R[i])
		cols.append(c)
		cols.append(c)
		uvs.append(Vector2(0, v))
		uvs.append(Vector2(1, v))
		if i < n:
			var k := i * 2
			idx.append_array([k, k + 1, k + 3, k, k + 3, k + 2])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


static func _smoke_col(foot: Color, top: Color, t: float) -> Color:
	var c := foot.lerp(top, minf(1.0, t * 1.6))
	var a := c.a * minf(1.0, t * 7.0 + 0.15) * (1.0 - t * t)
	return Color(c.r * a, c.g * a, c.b * a, a)
