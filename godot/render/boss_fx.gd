class_name BossFx
## The signs of a boss's move (sim/bosses.gd): the lane about to be hit,
## the hook and its chain, the shield, the belly to shoot at, the stars
## of a stunned one.


## Painted on the road, under everybody.
static func d_ground(ci: CanvasItem, view: Transform2D, z: Dictionary, now: float) -> void:
	var g := Bosses.danger(z)
	if g.is_empty():
		return
	var ly := World.lane_y(g["lane"])
	var h := 9.0 * World.lane_sc(g["lane"])
	var x0 := float(g["x0"])
	var x1 := float(g["x1"])
	var k := float(g["k"])
	var beat := 1.0 if Motion.reduced() else 0.75 + 0.25 * sin(now / 70.0)
	ci.draw_set_transform_matrix(view)
	ci.draw_rect(Rect2(x0, ly - h, x1 - x0, h * 1.7), Color(0.9, 0.16, 0.08, 0.16 + 0.12 * k))
	ci.draw_rect(Rect2(x1 - (x1 - x0) * k, ly - h, (x1 - x0) * k, h * 1.7), Color(1.0, 0.3, 0.1, 0.26 * beat))
	for y: float in [ly - h, ly + h * 0.7]:
		ci.draw_line(Vector2(x0, y), Vector2(x1, y), Color(1.0, 0.36, 0.2, 0.8 * beat), 1.6, true)
	var x := x1 - 26.0
	while x > x0 + 12.0:
		ci.draw_polyline(PackedVector2Array([Vector2(x + 7, ly - h * 0.7), Vector2(x - 5, ly - h * 0.15), Vector2(x + 7, ly + h * 0.4)]), Color(1.0, 0.72, 0.4, 0.85 * beat), 2.4, true)
		x -= 44.0


## Over the boss itself.
static func d_over(ci: CanvasItem, view: Transform2D, gs: Dictionary, z: Dictionary, now: float) -> void:
	if z["state"] == "dead" or not (z.get("trick") is Dictionary):
		return
	var sc := World.lane_sc(z["lane"]) * 1.95
	var x := float(z["x"])
	var ly := World.lane_y(z["lane"])
	var st := Bosses.state(z)
	var f := float(z["facing"])
	ci.draw_set_transform_matrix(view)
	if float(z.get("shield", 0.0)) > 0.0:
		var k := float(z["shield"]) / float(z["shieldMax"])
		var fr := shield_frame(0 if k > 0.66 else 1 if k > 0.33 else 2)
		LivePaint.blit(ci, fr, view * Transform2D(Vector2(-f * sc, 0), Vector2(0, sc), Vector2(x + f * 21.0 * sc, ly)), 0.0)
		ci.draw_set_transform_matrix(view)
	var id: String = DBosses.of(z)["id"]
	if id == "hook" and st == "go":
		var s := Siege._soldier(gs, z["trick"].get("prey"))
		if not s.is_empty():
			var a := Vector2(x + f * 15.0 * sc, ly - 34.0 * sc)
			var b := Vector2(float(s["x"]) + 5.0, World.lane_y(s["lane"]) - 34.0 * World.lane_sc(s["lane"]))
			_chain(ci, a, b)
	if id == "call" and st == "wind":
		var p := Vector2(x + f * 9.0 * sc, ly - 27.0 * sc)
		var need := float(z["maxHp"]) * float(DBosses.of(z)["need"])
		var pulse := 0.0 if Motion.reduced() else sin(now / 90.0)
		Fx.glow(ci, p, (20.0 + 3.0 * pulse) * sc * 0.6, Fx.HALO, Color(1.0, 0.75, 0.3, 0.9))
		ci.draw_arc(p, 9.0 * sc, 0.0, TAU, 28, Color(0, 0, 0, 0.6), 4.0, true)
		ci.draw_arc(p, 9.0 * sc, -PI / 2.0, -PI / 2.0 + TAU * clampf(float(z["trick"]["hurt"]) / need, 0.02, 1.0), 28, Color("#ffd54a"), 2.6, true)
		for i in 3:
			var u := fposmod(now / 900.0 + i / 3.0, 1.0)
			SiegeView._ellipse_line(ci, Vector2(x, ly - 58.0 * sc), 18.0 + 90.0 * u, 8.0 + 34.0 * u, Color(0.86, 1.0, 0.5, 0.5 * (1.0 - u)), 1.8)
	if st == "stun":
		for i in 4:
			var a2 := i * TAU / 4.0 + (0.0 if Motion.reduced() else now / 260.0)
			var q := Vector2(x + f * 14.0 * sc + cos(a2) * 17.0, ly - 47.0 * sc + sin(a2) * 5.0)
			_star(ci, q, 4.2 if sin(a2) > 0.0 else 3.2)


static func _star(ci: CanvasItem, c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, Color("#ffe27a"))


static func _chain(ci: CanvasItem, a: Vector2, b: Vector2) -> void:
	var n := maxi(2, int(a.distance_to(b) / 6.0))
	var sag := minf(14.0, a.distance_to(b) * 0.06)
	for i in n:
		var t := float(i) / n
		var p := a.lerp(b, t) + Vector2(0, sin(t * PI) * sag)
		var q := a.lerp(b, (i + 0.8) / n) + Vector2(0, sin((i + 0.8) / n * PI) * sag)
		ci.draw_line(p, q, Color("#15120f"), 3.4 if i % 2 else 2.4)
		ci.draw_line(p, q, Color("#9a9a94") if i % 2 else Color("#6a6a66"), 1.6 if i % 2 else 1.0)
	ci.draw_arc(b + Vector2(3, 0), 6.0, 0.4, 4.4, 14, Color("#15120f"), 4.4, true)
	ci.draw_arc(b + Vector2(3, 0), 6.0, 0.4, 4.4, 14, Color("#c8c4ba"), 2.2, true)


## THE WARDEN's riot shield, seen three quarters on; cracks as it goes.
static func shield_frame(stage: int) -> SpriteCache.Frame:
	return SpriteCache.frame("bossshield|%d" % stage, Rect2(-14, -56, 28, 60), func(g: VecCanvas) -> void:
		Paint.shape(g, [Vector2(-8, -50), Vector2(5, -53), Vector2(8, -46), Vector2(8, -6), Vector2(4, 0), Vector2(-8, -3)], Color("#20262e"))
		Paint.shape(g, [Vector2(-6, -47), Vector2(4.4, -49.6), Vector2(6, -44), Vector2(6, -30), Vector2(-6, -29)], Color("#6f8794"))
		Paint.shape(g, [Vector2(-6, -26), Vector2(6, -27), Vector2(6, -20), Vector2(-6, -19)], Color("#c8ccd0"))
		Paint.detail(g, func(c: VecCanvas) -> void:
			c.stroke_style = Color("#dfeef4", 0.6)
			c.line_width = 1.0
			Humanoid._seg(c, Vector2(-4, -44), Vector2(3, -35))
			Humanoid._seg(c, Vector2(-4, -39), Vector2(0, -34))
			c.fill_style = Color("#14181e")
			for i in 5:
				c.fill_rect(-4.6 + i * 2.0, -24.6, 1.2, 3.6)
			c.stroke_style = Color("#0a0c0e", 0.9)
			c.line_width = 0.9
			for i in stage * 4:
				var o := Vector2(-3.0 + (i * 5) % 9, -42.0 + (i * 11) % 34)
				Humanoid._seg(c, o, o + Vector2(4.0 - (i * 3) % 7, 4.0))
				Humanoid._seg(c, o, o + Vector2(-3.0 + (i * 2) % 5, 5.0))
				c.fill_rect(o.x - 0.8, o.y - 0.8, 1.6, 1.6)
			Zombies._stain(c, Vector2(1.0, -13.0), 4.5 + stage, 0.8)), 1.9, true)
