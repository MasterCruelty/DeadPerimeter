class_name Background
## The siege backdrop (port of src/render/background.js): a layered
## parallax night city. The static layers (sky, far city, mid city,
## ground with decor) are painted once with VecCanvas into textures at
## the screen's resolution; smoke plumes, flames, ground mist and embers
## are drawn live on top.
##
##   layer        parallax   content
##   sky          0.00       gradient, stars, moon, cloud streaks
##   far city     0.22       hazy blue silhouettes, sparse windows
##   mid city     0.50       detailed blocks, rooftop props, lit windows
##   fire plumes  0.50       animated smoke columns over burning blocks
##   ground       1.00       lanes, asphalt, decor (world space)
##
## d_bg() draws in world space (the caller's transform includes the
## camera); each layer counter-moves by camX * (1 - parallax).

const HORIZON := World.GY - 66
const CITY_FIRE_PARALLAX := 0.5
const CITY_FIRES := [
	{x = 330.0, y = HORIZON - 70.0, s = 1.0},
	{x = 760.0, y = HORIZON - 40.0, s = 1.3},
	{x = 1180.0, y = HORIZON - 90.0, s = 0.8},
]
## Largest texel density of the ground layer (WORLD_W wide): keeps the
## texture within 4096 px, which every WebGL 2 device supports.
const MAX_K := 2.0

static var _layers: Dictionary[String, Texture2D] = {}
static var _k: float = 0.0


## mulberry32, as rng32() of the React file, so the city is the same.
class Rng32:
	extends RefCounted
	var a: int

	func _init(seed: int) -> void:
		a = seed & 0xFFFFFFFF

	static func _imul(x: int, y: int) -> int:
		return (x * y) & 0xFFFFFFFF

	func next() -> float:
		a = (a + 0x6D2B79F5) & 0xFFFFFFFF
		var t := a
		t = _imul(t ^ (t >> 15), t | 1)
		t = (t ^ ((t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0


static func layer_w(f: float) -> float:
	return ceilf(World.CW + (World.WORLD_W - World.CW) * f) + 40.0


static func _rgba(r: float, g: float, b: float, a: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


static func draw_sky(g: VecCanvas) -> void:
	var CW := float(World.CW)
	g.fill_style = g.linear_gradient(0, 0, 0, HORIZON).add_stop(0, Color("#02040a")).add_stop(0.55, Color("#081120")).add_stop(1, Color("#16182a"))
	g.fill_rect(0, 0, CW, HORIZON + 2)
	g.fill_style = g.linear_gradient(0, HORIZON - 120, 0, HORIZON).add_stop(0, _rgba(120, 40, 10, 0)).add_stop(1, _rgba(150, 60, 20, 0.32))
	g.fill_rect(0, HORIZON - 120, CW, 122)
	var r := Rng32.new(7)
	for i in 140:
		var x := r.next() * CW
		var y := r.next() * (HORIZON - 90)
		var s := r.next()
		g.fill_style = _rgba(200 + s * 55, 210 + s * 45, 255, 0.15 + s * 0.6 * (1 - y / HORIZON))
		var d := 1.6 if s > 0.92 else 0.9
		g.fill_rect(x, y, d, d)
	var mx := CW * 0.56
	var my := 112.0
	g.fill_style = g.radial_gradient(mx, my, 10, mx, my, 120).add_stop(0, _rgba(190, 205, 255, 0.20)).add_stop(1, _rgba(190, 205, 255, 0))
	g.fill_rect(mx - 120, my - 120, 240, 240)
	g.fill_style = g.radial_gradient(mx - 6, my - 6, 2, mx, my, 22).add_stop(0, Color("#d8d6ca")).add_stop(1, Color("#a4a79e"))
	g.begin_path()
	g.arc(mx, my, 22, 0, TAU)
	g.fill()
	g.fill_style = _rgba(120, 124, 118, 0.35)
	for m: Array in [[-7, -4, 6], [6, 5, 4], [3, -9, 3], [-4, 9, 3.5]]:
		g.begin_path()
		g.arc(mx + float(m[0]), my + float(m[1]), m[2], 0, TAU)
		g.fill()
	for i in 7:
		var cx := r.next() * CW
		var cy := 40 + r.next() * 140
		var cw := 120 + r.next() * 260
		g.fill_style = g.linear_gradient(cx - cw / 2, 0, cx + cw / 2, 0) \
			.add_stop(0, _rgba(60, 70, 100, 0)).add_stop(0.5, _rgba(70, 80, 110, 0.10 + r.next() * 0.12)).add_stop(1, _rgba(60, 70, 100, 0))
		g.begin_path()
		g.ellipse(cx, cy, cw / 2, 3 + r.next() * 5, 0, 0, TAU)
		g.fill()


static func draw_city(g: VecCanvas, w: float, seed: int, o: Dictionary) -> void:
	var r := Rng32.new(seed)
	var x := -10.0
	var body: Color = o["body"]
	while x < w:
		var bw: float = o["minW"] + r.next() * (o["maxW"] - o["minW"])
		var bh: float = o["minH"] + r.next() * (o["maxH"] - o["minH"])
		var top := HORIZON - bh
		g.fill_style = body
		g.fill_rect(x, top, bw, bh + 2)
		if r.next() < 0.4:
			var sw := bw * (0.4 + r.next() * 0.3)
			g.fill_rect(x + (bw - sw) / 2, top - 10 - r.next() * 18, sw, 30)
		if r.next() < float(o["broken"]):
			g.fill_style = o["sky"]
			g.begin_path()
			g.move_to(x + bw * 0.3, top - 1)
			for k in 7:
				g.line_to(x + bw * (0.3 + k * 0.1), top + (6 + r.next() * 14 if k % 2 else r.next() * 4))
			g.line_to(x + bw, top - 1)
			g.close_path()
			g.fill()
			g.fill_style = body
		if r.next() < 0.35:
			var tx := x + 6 + r.next() * (bw - 20)
			g.fill_rect(tx, top - 16, 1.5, 16)
			g.fill_rect(tx + 10, top - 16, 1.5, 16)
			g.begin_path()
			g.ellipse(tx + 6, top - 20, 8, 7, 0, 0, TAU)
			g.fill()
			g.begin_path()
			g.move_to(tx - 3, top - 24)
			g.line_to(tx + 6, top - 32)
			g.line_to(tx + 15, top - 24)
			g.fill()
		if r.next() < 0.45:
			var ax := x + r.next() * bw
			g.fill_rect(ax, top - 22 - r.next() * 26, 1.2, 40)
		g.fill_style = o["rim"]
		g.fill_rect(x + bw - 1.5, top, 1.5, bh)
		var cols := int(floor((bw - 8) / float(o["winDX"])))
		var rows := int(floor((bh - 10) / float(o["winDY"])))
		for cx in cols:
			for ry in rows:
				var v := r.next()
				var wx: float = x + 5 + cx * float(o["winDX"])
				var wy: float = top + 8 + ry * float(o["winDY"])
				if v < float(o["lit"]):
					var warm := r.next()
					g.fill_style = _rgba(255, 170 + warm * 60, 90 + warm * 60, 0.45 + r.next() * 0.4) if warm < 0.7 else _rgba(170, 200, 255, 0.5)
				elif v < float(o["lit"]) + 0.35:
					g.fill_style = o["winDark"]
				else:
					continue
				g.fill_rect(wx, wy, o["winW"], o["winH"])
		x += bw + r.next() * float(o["gap"])
	g.fill_style = g.linear_gradient(0, HORIZON - float(o["maxH"]), 0, HORIZON).add_stop(0, Color(0, 0, 0, 0)).add_stop(1, o["haze"])
	g.fill_rect(0, HORIZON - float(o["maxH"]) - 40, w, float(o["maxH"]) + 42)


static func draw_ground(g: VecCanvas) -> void:
	var W := float(World.WORLD_W)
	var GY := float(World.GY)
	var CH := float(World.CH)
	var WX := float(World.WX)
	var L: Array[Dictionary] = World.LANES
	g.fill_style = Color("#0d0c08")
	g.fill_rect(0, HORIZON - 2, W, 8)
	g.fill_style = L[2]["gshade"]
	g.fill_rect(WX, GY + float(L[2]["dy"]) - 4, W - WX, 38)
	g.fill_style = L[1]["gshade"]
	g.fill_rect(WX, GY + float(L[1]["dy"]) - 4, W - WX, 38)
	g.fill_style = g.linear_gradient(0, GY, 0, CH).add_stop(0, C.g1).add_stop(1, C.g2)
	g.fill_rect(0, GY, W, CH - GY)
	g.stroke_style = _rgba(120, 110, 80, 0.18)
	g.line_width = 1
	for y: float in [GY + float(L[2]["dy"]), GY + float(L[1]["dy"])]:
		g.begin_path()
		g.move_to(WX, y + 0.5)
		g.line_to(W, y + 0.5)
		g.stroke()
	g.stroke_style = Color("#2a2716")
	g.line_width = 2
	g.begin_path()
	g.move_to(0, GY)
	g.line_to(W, GY)
	g.stroke()
	var r := Rng32.new(99)
	for i in 5200:
		var x := WX + r.next() * (W - WX)
		var y := HORIZON + r.next() * (CH - HORIZON)
		var v := r.next()
		g.fill_style = Color(0, 0, 0, 0.12 + v * 0.2) if v < 0.5 else _rgba(140, 130, 100, (v - 0.5) * 0.10)
		g.fill_rect(x, y, 1 + r.next() * 1.5, 1)
	g.stroke_style = Color(0, 0, 0, 0.45)
	g.line_width = 0.8
	for i in 46:
		var x := WX + r.next() * (W - WX)
		var y := GY + 6 + r.next() * (CH - GY - 12)
		g.begin_path()
		g.move_to(x, y)
		for k in 5:
			x += (r.next() - 0.3) * 22
			y += (r.next() - 0.5) * 8
			g.line_to(x, y)
		g.stroke()
	for i in 14:
		g.fill_style = _rgba(10, 10, 8, 0.35) if r.next() < 0.5 else _rgba(40, 38, 30, 0.35)
		g.fill_rect(WX + r.next() * (W - WX), GY + 10 + r.next() * 90, 30 + r.next() * 60, 6 + r.next() * 10)
	g.fill_style = _rgba(190, 170, 90, 0.10)
	var dx := WX + 30
	while dx < W:
		g.fill_rect(dx, GY + 64, 34, 3)
		dx += 70
	for i in 9:
		var px := WX + 120 + r.next() * (W - WX - 200)
		var py := GY + 20 + r.next() * 90
		var pw := 30 + r.next() * 50
		g.fill_style = g.linear_gradient(0, py - 4, 0, py + 4).add_stop(0, _rgba(60, 75, 110, 0.35)).add_stop(1, _rgba(20, 25, 40, 0.25))
		g.begin_path()
		g.ellipse(px, py, pw, 4 + r.next() * 3, 0, 0, TAU)
		g.fill()
	# Decor sits on the ground: craters and blood first, then scenery
	# (outside the wall only: the fort's interior stays clean).
	var decor: Array = DExpeditions.SIEGE_DECOR
	for d: Dictionary in decor:
		if float(d["x"]) > WX and (d["type"] == "crater" or d["type"] == "blood"):
			d_decor(g, d)
	for d: Dictionary in decor:
		if float(d["x"]) > WX and d["type"] != "crater" and d["type"] != "blood":
			d_decor(g, d)


## A piece of siege scenery (dDecor). The sign's "!" is drawn live.
static func d_decor(g: VecCanvas, d: Dictionary) -> void:
	var x := float(d["x"])
	var lane := int(d.get("lane", 0))
	var y := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	g.save()
	g.translate(x, y)
	match d["type"]:
		"wreck":
			g.scale(sc, sc)
			g.fill_style = Color("#3a1f12")
			g.fill_rect(-26, -16, 52, 14)
			g.fill_style = Color("#1a0f08")
			g.fill_rect(-22, -26, 40, 12)
			g.fill_style = Color("#0a0604")
			g.begin_path()
			g.move_to(-22, -26)
			g.line_to(-10, -22)
			g.line_to(8, -28)
			g.line_to(18, -22)
			g.line_to(-22, -22)
			g.close_path()
			g.fill()
			g.fill_style = Color("#1a2a28")
			g.fill_rect(2, -24, 14, 8)
			g.fill_style = Color.BLACK
			for wx: float in [-14.0, 14.0]:
				g.begin_path()
				g.arc(wx, -2, 5, PI, TAU)
				g.fill()
			g.fill_style = _rgba(120, 60, 20, 0.6)
			g.fill_rect(-20, -12, 3, 8)
			g.fill_rect(10, -10, 2, 6)
			g.fill_style = Color.BLACK
			g.fill_rect(-6, -22, 2, 2)
			g.fill_rect(0, -18, 2, 2)
			g.fill_rect(-12, -16, 2, 2)
		"lamppost":
			g.scale(sc, sc)
			g.fill_style = Color("#1a1612")
			g.fill_rect(-2, -68, 3, 68)
			g.fill_rect(-2, -68, 18, 3)
			g.fill_style = Color("#0a0806")
			g.fill_rect(14, -72, 8, 8)
			g.fill_style = _rgba(180, 160, 100, 0.05)
			g.begin_path()
			g.arc(18, -68, 14, 0, TAU)
			g.fill()
		"rubble":
			g.scale(sc, sc)
			g.fill_style = Color("#3a3a32")
			g.begin_path()
			g.move_to(-20, 0)
			for p: Vector2 in [Vector2(-14, -10), Vector2(-4, -18), Vector2(8, -14), Vector2(16, -8), Vector2(20, 0)]:
				g.line_to(p.x, p.y)
			g.close_path()
			g.fill()
			g.fill_style = Color("#1a1a14")
			g.fill_rect(-12, -8, 6, 4)
			g.fill_rect(2, -12, 5, 3)
			g.fill_rect(10, -6, 4, 3)
			g.stroke_style = Color("#5a4a30")
			g.line_width = 1
			for seg: Array in [[-4, -18, -2, -28], [8, -14, 12, -22]]:
				g.begin_path()
				g.move_to(seg[0], seg[1])
				g.line_to(seg[2], seg[3])
				g.stroke()
		"sign":
			g.scale(sc, sc)
			g.fill_style = Color("#1a1612")
			g.fill_rect(-1, -32, 2, 32)
			g.fill_style = Color("#5a1818")
			g.begin_path()
			g.move_to(-12, -34)
			g.line_to(12, -38)
			g.line_to(14, -22)
			g.line_to(-10, -18)
			g.close_path()
			g.fill()
			g.stroke_style = Color("#3a0a0a")
			g.line_width = 1
			g.stroke()
			# "!" painted as two strokes (no text in the vector layer).
			g.fill_style = Color("#ccaaaa")
			g.fill_rect(0.2, -32.5, 1.6, 4.5)
			g.fill_rect(0.2, -27, 1.6, 1.5)
		"crater":
			g.fill_style = Color(0, 0, 0, 0.55)
			g.begin_path()
			g.ellipse(0, 2, 28, 8, 0, 0, TAU)
			g.fill()
			g.fill_style = _rgba(40, 30, 20, 0.6)
			g.begin_path()
			g.ellipse(0, 2, 22, 6, 0, 0, TAU)
			g.fill()
			g.stroke_style = _rgba(60, 30, 10, 0.4)
			g.line_width = 1
			g.begin_path()
			g.ellipse(0, 2, 32, 10, 0, 0, TAU)
			g.stroke()
		"blood":
			g.fill_style = _rgba(70, 10, 10, 0.55)
			g.begin_path()
			g.ellipse(-2, 3, 14, 4, 0.1, 0, TAU)
			g.fill()
			g.fill_style = _rgba(50, 5, 5, 0.7)
			g.begin_path()
			g.ellipse(2, 5, 9, 3, 0, 0, TAU)
			g.fill()
			g.fill_style = _rgba(70, 10, 10, 0.30)
			g.begin_path()
			g.ellipse(14, 4, 12, 2, 0, 0, TAU)
			g.fill()
	g.restore()


static func _far(g: VecCanvas) -> void:
	draw_city(g, layer_w(0.22), 11, {
		minW = 30.0, maxW = 70.0, minH = 90.0, maxH = 210.0, gap = 6.0, broken = 0.25,
		body = Color("#121a2b"), rim = _rgba(120, 140, 190, 0.10), sky = Color("#0d1424"),
		winDX = 7.0, winDY = 9.0, winW = 3.0, winH = 4.0, lit = 0.05, winDark = _rgba(30, 40, 60, 0.6),
		haze = _rgba(40, 40, 60, 0.55)})


static func _mid(g: VecCanvas) -> void:
	draw_city(g, layer_w(CITY_FIRE_PARALLAX), 23, {
		minW = 46.0, maxW = 120.0, minH = 70.0, maxH = 200.0, gap = 18.0, broken = 0.35,
		body = Color("#090c13"), rim = _rgba(140, 160, 210, 0.16), sky = Color("#111a2c"),
		winDX = 11.0, winDY = 13.0, winW = 5.0, winH = 7.0, lit = 0.07, winDark = _rgba(16, 24, 40, 0.9),
		haze = _rgba(60, 30, 20, 0.40)})


## The static layers as textures (painted on first use and whenever the
## screen scale changes). Painting all four takes a moment: screens call
## warm() behind a loading frame.
static func layers() -> Dictionary[String, Texture2D]:
	var k := minf(SpriteCache.screen_scale(), MAX_K)
	if k != _k or _layers.is_empty():
		_k = k
		_layers.clear()
	return _layers


static func layer(id: String) -> Texture2D:
	var L := layers()
	var t: Texture2D = L.get(id)
	if t != null:
		return t
	var size: Vector2
	var painter: Callable
	match id:
		"sky":
			size = Vector2(World.CW, HORIZON + 2)
			painter = draw_sky
		"far":
			size = Vector2(layer_w(0.22), HORIZON + 2)
			painter = _far
		"mid":
			size = Vector2(layer_w(CITY_FIRE_PARALLAX), HORIZON + 2)
			painter = _mid
		_:
			size = Vector2(World.WORLD_W, World.CH)
			painter = draw_ground
	var img := SpriteCache.render(Rect2(Vector2.ZERO, size), painter, _k)
	t = ImageTexture.create_from_image(img)
	L[id] = t
	return t


## Paints the four layers now (one per call, so a loading screen can
## spread them over frames). Returns true when all are ready.
static func warm_step() -> bool:
	for id: String in ["sky", "far", "mid", "ground"]:
		if not layers().has(id):
			layer(id)
			return false
	return true


static func _blit(ci: CanvasItem, id: String, x: float) -> void:
	var t := layer(id)
	var w := float(World.WORLD_W) if id == "ground" else (float(World.CW) if id == "sky" else layer_w(0.22 if id == "far" else CITY_FIRE_PARALLAX))
	var h := float(World.CH) if id == "ground" else float(HORIZON + 2)
	if id == "ground":
		# Its upper part is empty but for the street's tall props.
		if _ground_top < 0.0 or t != _ground_tex:
			_ground_tex = t
			_ground_top = floorf(t.get_image().get_used_rect().position.y / float(t.get_height()) * h)
		var k := t.get_height() / h
		ci.draw_texture_rect_region(t, Rect2(x, _ground_top, w, h - _ground_top), Rect2(0, _ground_top * k, t.get_width(), (h - _ground_top) * k))
		return
	ci.draw_texture_rect(t, Rect2(x, 0, w, h), false)


static var _ground_top: float = -1.0
static var _ground_tex: Texture2D

# The sky and the two rows of buildings only change when the camera
# moves: they are composed into one texture then, and every frame draws
# that single opaque layer instead of three blended ones.
const SKY_PAD := 8.0
static var _sky_vp: SubViewport
static var _sky_item: Node2D
static var _sky_key: String = ""
static var _sky_draw: Callable


static func _draw_skyline(ci: CanvasItem, view: Transform2D, cam_x: float) -> void:
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x, 0)))
	_blit(ci, "sky", 0)
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x * (1 - 0.22), 0)))
	_blit(ci, "far", -20)
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x * (1 - CITY_FIRE_PARALLAX), 0)))
	_blit(ci, "mid", -20)


static func _d_skyline(ci: CanvasItem, view: Transform2D, cam_x: float) -> void:
	var z := view.x.x
	var still := Transform2D(Vector2(z, 0), Vector2(0, z), Vector2(-cam_x * z, World.ZOOM_FY * (1.0 - z)))
	var shake := view.origin - still.origin
	var size := Vector2(World.CW + SKY_PAD * 2.0, HORIZON + 2 + SKY_PAD)
	var k := SpriteCache.screen_scale()
	if _sky_vp == null or not is_instance_valid(_sky_vp):
		_sky_vp = SubViewport.new()
		_sky_vp.name = "Skyline"
		_sky_vp.disable_3d = true
		_sky_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_sky_item = Node2D.new()
		_sky_item.draw.connect(func() -> void:
			if _sky_draw.is_valid():
				_sky_draw.call())
		_sky_vp.add_child(_sky_item)
		(Engine.get_main_loop() as SceneTree).root.add_child(_sky_vp)
		_sky_key = ""
	var key := "%.2f|%.3f|%.2f|%d" % [cam_x, z, k, layer("mid").get_instance_id()]
	if key != _sky_key:
		_sky_key = key
		_sky_vp.size = Vector2i((size * k).ceil())
		_sky_item.scale = Vector2(k, k)
		var pad := Transform2D(0.0, Vector2(SKY_PAD, SKY_PAD)) * still
		_sky_draw = func() -> void:
			# The page colour behind the pads and the zoomed-out edges.
			_sky_item.draw_rect(Rect2(Vector2.ZERO, size), Color("#02040a"))
			_draw_skyline(_sky_item, pad, cam_x)
		_sky_item.queue_redraw()
		_sky_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	ci.draw_set_transform_matrix(Transform2D(0.0, shake - Vector2(SKY_PAD, SKY_PAD)))
	ci.draw_texture_rect(_sky_vp.get_texture(), Rect2(Vector2.ZERO, Vector2(_sky_vp.size) / k), false)


## dBg: the whole backdrop in world space. view = world -> canvas item.
static func d_bg(ci: CanvasItem, view: Transform2D, cam_x: float, now: float) -> void:
	_d_skyline(ci, view, cam_x)
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x * (1 - CITY_FIRE_PARALLAX), 0)))
	d_plumes(ci, now)
	ci.draw_set_transform_matrix(view)
	_blit(ci, "ground", 0)
	d_fog(ci, now)
	d_embers(ci, view, now, cam_x)
	ci.draw_set_transform_matrix(view)
	var f := Style.regular()
	var col := Color(80 / 255.0, 80 / 255.0, 60 / 255.0, 0.28)
	ci.draw_string(f, Vector2(World.WX + 6, World.GY + 12), I18n.t("FRONT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
	ci.draw_string(f, Vector2(World.WX + 6, World.GY + float(World.LANES[1]["dy"]) + 12), I18n.t("MID"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
	ci.draw_string(f, Vector2(World.WX + 6, World.GY + float(World.LANES[2]["dy"]) + 12), I18n.t("BACK"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func d_plumes(ci: CanvasItem, now: float) -> void:
	for k in CITY_FIRES.size():
		var f: Dictionary = CITY_FIRES[k]
		var fx0: float = f["x"]
		var fy: float = f["y"]
		var s: float = f["s"]
		var fl := 0.8 + 0.2 * sin(now / 90 + k * 2) * sin(now / 53 + k)
		Fx.glow(ci, Vector2(fx0, fy), 46 * s, [[0.0, Color(1, 170 / 255.0, 60 / 255.0, 0.75)], [0.4, Color(1, 90 / 255.0, 20 / 255.0, 0.35)], [1.0, Color(1, 60 / 255.0, 0, 0)]], Color(1, 1, 1, fl))
		for j in 7:
			var fx := fx0 + (j - 3) * 5 * s
			var h := (12 + 10 * sin(now / 70 + j * 1.7 + k) + (3 - absi(j - 3)) * 5) * s
			var lean := sin(now / 160 + j) * 3 * s + h * 0.15
			_flame(ci, Vector2(fx, fy), h, lean, s)
		for i in 14:
			var t := fmod(now / 5200.0 + i / 14.0 + k * 0.31, 1.0)
			var y := fy - 8 - t * 230 * s
			var x := fx0 + t * t * 90 + sin(t * 6 + k + i) * 6
			var rr := (8 + t * 34) * s
			ci.draw_circle(Vector2(x, y), rr, Color((28 + (1 - t) * 40) / 255.0, (24 + (1 - t) * 14) / 255.0, 26 / 255.0, (1 - t) * 0.32))


# One flame tongue: two quadratic sides, vertical gradient
# (bright base -> orange -> transparent tip) as vertex colours.
static func _flame(ci: CanvasItem, base: Vector2, h: float, lean: float, s: float) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var bot := Color(1, 230 / 255.0, 140 / 255.0, 0.95)
	var mid := Color(1, 130 / 255.0, 30 / 255.0, 0.85)
	var top := Color(200 / 255.0, 40 / 255.0, 10 / 255.0, 0.0)
	var grad := func(y: float) -> Color:
		var t := clampf((base.y - y) / maxf(h, 0.01), 0.0, 1.0)
		return bot.lerp(mid, t / 0.5) if t < 0.5 else mid.lerp(top, (t - 0.5) / 0.5)
	var p0 := base + Vector2(-4.5 * s, 0)
	var c0 := base + Vector2(-2 * s + lean * 0.4, -h * 0.6)
	var tip := base + Vector2(lean, -h)
	var c1 := base + Vector2(2 * s + lean * 0.4, -h * 0.5)
	var p1 := base + Vector2(4.5 * s, 0)
	for i in 6:
		var t := i / 5.0
		pts.append(p0.lerp(c0, t).lerp(c0.lerp(tip, t), t))
	for i in range(1, 6):
		var t := i / 5.0
		pts.append(tip.lerp(c1, t).lerp(c1.lerp(p1, t), t))
	for p in pts:
		cols.append(grad.call(p.y))
	ci.draw_polygon(pts, cols)


static func d_fog(ci: CanvasItem, now: float) -> void:
	var stops := [[0.0, Color(120 / 255.0, 130 / 255.0, 150 / 255.0, 0.10)], [1.0, Color(120 / 255.0, 130 / 255.0, 150 / 255.0, 0)]]
	for i in 9:
		var span := float(World.WORLD_W + 400)
		var x := fmod(i * 271 + now * (0.006 + i * 0.0015), span) - 200
		var y := HORIZON + 6 + (i % 3) * 14
		Fx.glow_ellipse(ci, Vector2(x, y), 170, 170 * 0.22, stops)


static func d_embers(ci: CanvasItem, view: Transform2D, now: float, cam_x: float) -> void:
	ci.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(cam_x, 0)))
	for i in 46:
		var seed := i * 97.13
		var t := fmod(now / (7000 + (i % 7) * 900) + fmod(seed, 1.0), 1.0)
		var x := (World.CW + 40) * (1 - t) - 20 + sin(t * 9 + i) * 14
		var y := (i * 53) % (World.GY + 60) + sin(t * 5 + i * 0.7) * 20 - t * 60
		var ember := i % 5 == 0
		var col := Color(1, (140 + (i % 3) * 30) / 255.0, 60 / 255.0, 0.55 + 0.4 * sin(now / 120 + i)) if ember else Color(150 / 255.0, 145 / 255.0, 140 / 255.0, 0.35)
		var d := 1.6 if ember else 1.2
		ci.draw_rect(Rect2(x, y, d, d), col)
