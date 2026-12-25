class_name TrapsArt
## The traps laid in front of the wall (sim/traps.gd), a piece per lane so
## the dead walk behind and in front of them.

const BOX := Rect2(-34, -30, 68, 42)
const BOX_LIGHT := Rect2(-22, -78, 48, 86)


static func frame(kind: String, stage: int) -> SpriteCache.Frame:
	return SpriteCache.frame("trap|%s|%d" % [kind, stage], BOX_LIGHT if kind == "light" else BOX, func(g: VecCanvas) -> void:
		match kind:
			"wire": _wire(g, stage)
			"spikes": _spikes(g, stage)
			"mine": _mine(g)
			_: _light(g)
		, 1.8, true)


static func stage_of(t: Dictionary) -> int:
	var p := float(t["hp"]) / float(DTraps.of(t["kind"])["hp"])
	return 2 if p < 0.34 else 1 if p < 0.67 else 0


## Concertina wire: overlapping coils between two stakes, trodden down
## as it wears.
static func _wire(g: VecCanvas, stage: int) -> void:
	var flat: float = [1.0, 0.7, 0.42][stage]
	for px: float in [-27.0, 27.0]:
		var lean := (0.0 if stage == 0 else 3.0 * stage) * signf(px)
		Paint.limb(g, px, 1.0, 1.5, px + lean, -19.0 * lerpf(1.0, flat, 0.4), 1.2, Color("#4a3620"))
	for w: Array in [[1.7, Color("#14140f", 0.85)], [0.75, Color("#8c8f8a")]]:
		g.stroke_style = w[1]
		g.line_width = w[0]
		g.begin_path()
		for i in 9:
			var cx := -25.0 + i * 6.2
			var ry := (8.6 + 1.2 * ((i * 5) % 3)) * flat * (0.72 if stage == 2 and i in [3, 4, 5] else 1.0)
			g.move_to(cx + 6.6, -ry)
			g.ellipse(cx, -ry, 6.6, ry, 0.12 * ((i % 3) - 1), 0.0, TAU)
		g.stroke()
	Paint.detail(g, func(c: VecCanvas) -> void:
		c.stroke_style = Color("#c9ccc4")
		c.line_width = 0.6
		for i in 22:
			var a := i * 2.4
			var p := Vector2(-26.0 + i * 2.5, -9.0 * flat + sin(a) * 7.6 * flat)
			Humanoid._seg(c, p + Vector2(-1.3, -1.1), p + Vector2(1.3, 1.1))
			Humanoid._seg(c, p + Vector2(-1.2, 1.1), p + Vector2(1.2, -1.1))
		if stage > 0:
			# Rags and blood left on it.
			c.fill_style = Color("#4a3a34")
			c.fill_rect(-9.0, -10.0 * flat, 3.6, 6.0)
			c.fill_rect(12.0, -12.0 * flat, 2.6, 5.0)
			Zombies._stain(c, Vector2(2.0, -6.0 * flat), 5.0, 0.8))


## A pit cut in the asphalt, its stakes pointing up; bodies fill it.
static func _spikes(g: VecCanvas, stage: int) -> void:
	for e: Array in [[21.0, 7.0, Color("#3a3632")], [18.6, 5.6, Color("#0c0a09")]]:
		g.fill_style = e[2]
		g.begin_path()
		g.ellipse(0.0, 1.0, e[0], e[1], 0.0, 0.0, TAU)
		g.fill()
	Paint.detail(g, func(c: VecCanvas) -> void:
		c.stroke_style = Color("#6a645c", 0.8)
		c.line_width = 0.8
		for i in 9:
			var a := PI + i * PI / 8.0
			var p := Vector2(cos(a) * 19.0, 1.0 + sin(a) * 5.8)
			Humanoid._seg(c, p, p + Vector2(cos(a) * 3.0, -1.6 - (i % 3))))
	for i in 7:
		if stage == 2 and i % 3 == 1:
			continue
		var x := -14.0 + i * 4.7
		var y := 3.6 - absf(i - 3.0) * 0.5 - (2.4 if i % 2 else 0.0)
		var h := 13.0 + (i * 7) % 5
		Paint.limb(g, x, y, 1.5, x + 1.2, y - h + 3.0, 1.1, Color("#5a4326"))
		Paint.shape(g, [Vector2(x - 0.3, y - h + 3.4), Vector2(x + 1.5, y - h - 3.0), Vector2(x + 2.5, y - h + 3.2)], Color("#c0a878"))
	if stage > 0:
		Paint.detail(g, func(c: VecCanvas) -> void:
			Zombies._stain(c, Vector2(-4.0, -4.0), 7.0, 0.85)
			Zombies._stain(c, Vector2(8.0, -2.0), 4.0 + stage * 2.0, 0.8))


static func _mine(g: VecCanvas) -> void:
	g.fill_style = Color("#17130f", 0.7)
	g.begin_path()
	g.ellipse(0.0, 1.4, 13.0, 4.0, 0.0, 0.0, TAU)
	g.fill()
	Paint.shape(g, [Vector2(-8.6, -2.6), Vector2(8.6, -2.6), Vector2(9.4, 1.0), Vector2(-9.4, 1.0)], Color("#4a5230"))
	g.fill_style = Color("#5e683c")
	g.begin_path()
	g.ellipse(0.0, -2.8, 8.6, 2.7, 0.0, 0.0, TAU)
	g.fill()
	g.fill_style = Color("#2a2e1c")
	g.begin_path()
	g.ellipse(0.0, -3.6, 3.4, 1.2, 0.0, 0.0, TAU)
	g.fill()
	Paint.detail(g, func(c: VecCanvas) -> void:
		c.stroke_style = Color("#b8bfa0", 0.7)
		c.line_width = 0.7
		for i in 3:
			Humanoid._seg(c, Vector2(-1.6 + i * 1.6, -4.0), Vector2(-2.6 + i * 2.6, -8.0)))


## A tripod with two lamp heads turned to the street.
static func _light(g: VecCanvas) -> void:
	for x: float in [-13.0, 1.5, 14.0]:
		Paint.limb(g, 0.0, -40.0, 1.6, x, 1.0, 1.3, Color("#3c4046"))
	Paint.limb(g, 0.0, -38.0, 1.5, 0.0, -62.0, 1.3, Color("#4a4e54"))
	Paint.limb(g, -7.0, -62.0, 1.2, 9.0, -62.0, 1.2, Color("#4a4e54"))
	for x: float in [-6.0, 7.0]:
		Paint.shape(g, [Vector2(x - 5.0, -72.0), Vector2(x + 4.6, -73.4), Vector2(x + 7.4, -61.0), Vector2(x - 3.8, -61.0)], Color("#c09a2c"))
		g.fill_style = Color("#fff4cf")
		g.begin_path()
		g.ellipse(x + 5.4, -67.0, 2.2, 5.4, -0.18, 0.0, TAU)
		g.fill()
	Paint.shape(g, [Vector2(-9.0, -7.0), Vector2(6.0, -7.0), Vector2(6.0, 1.0), Vector2(-9.0, 1.0)], Color("#3a4430"))
	Paint.detail(g, func(c: VecCanvas) -> void:
		c.stroke_style = Color("#0e0f10", 0.9)
		c.line_width = 0.9
		Humanoid._curve(c, Vector2(-4.0, -7.0), Vector2(-9.0, -30.0), Vector2(-1.0, -60.0), Color("#0e0f10", 0.9), 0.9))


## The piece of trap `t` in `lane`.
static func d_trap(ci: CanvasItem, view: Transform2D, t: Dictionary, lane: int, now: float, alpha: float = 1.0) -> void:
	var kind: String = t["kind"]
	if kind == "light" and lane != 2:
		return
	var sc := World.lane_sc(lane)
	var y := World.lane_y(lane) + (-6.0 if kind == "light" else 2.0)
	# Not in a ruler's line across the road.
	var x := float(t["x"]) + (0.0 if kind == "light" else float([5.0, -6.0, 3.0][lane]))
	var xf := view * Transform2D(Vector2(sc, 0), Vector2(0, sc), Vector2(x, y))
	LivePaint.blit(ci, frame(kind, stage_of(t)), xf, 0.0, Color(1, 1, 1, alpha))
	if kind == "mine" and fposmod(now + float(t.get("id", 0)) * 370.0 + lane * 200.0, 1400.0) < 160.0:
		ci.draw_set_transform_matrix(view)
		Fx.glow(ci, Vector2(x, y - 9.0 * sc), 9.0, Fx.HALO, Color(1, 0.3, 0.2, 0.9 * alpha))
		ci.draw_circle(Vector2(x, y - 8.0 * sc), 1.2, Color("#ff5040", alpha))
	elif kind == "light":
		ci.draw_set_transform_matrix(view)
		Fx.glow(ci, Vector2(x + 6.0, y - 67.0 * sc), 26.0, Fx.HALO, Color(1, 0.95, 0.8, 0.8 * alpha))


## What stays in sight while placing: the strip a trap covers.
static func d_reach(ci: CanvasItem, kind: String, x: float) -> void:
	var d := DTraps.of(kind)
	var x0 := x - float(d.get("back", d.get("blast", d["half"])))
	var x1 := x + float(d.get("ahead", d.get("blast", d["half"])))
	var y := World.lane_y(2) - 14.0
	ci.draw_rect(Rect2(x0, y, x1 - x0, World.lane_y(0) + 6.0 - y), Color("#ffe08a", 0.13))
	ci.draw_rect(Rect2(x0, y, x1 - x0, World.lane_y(0) + 6.0 - y), Color("#ffe08a", 0.5), false, 1.0)


## The floodlights' beams, in the smoke behind the actors.
static func d_beams(ci: CanvasItem, view: Transform2D, gs: Dictionary, _now: float, k: float) -> void:
	if k <= 0.0:
		return
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var heads := []
	for t: Dictionary in Traps.list(gs):
		if t["kind"] == "light":
			var o := Vector2(float(t["x"]) + 8.0, World.lane_y(2) - 62.0)
			Base._beam(pts, cols, idx, o, 0.24, 400.0, 1.15 * k)
			heads.append(o)
	if heads.is_empty():
		return
	ci.draw_set_transform_matrix(view)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
	for o: Vector2 in heads:
		Scenery.light(ci, o + Vector2(5, 1), 20, 20, Color(1.0, 0.95, 0.80, 0.95 * k))
		# Where it falls on the road.
		Scenery.light(ci, Vector2(o.x + 190, World.lane_y(1) + 4), 190, 42, Color(1.0, 0.94, 0.76, 0.30 * k))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
