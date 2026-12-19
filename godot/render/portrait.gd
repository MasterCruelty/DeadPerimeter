class_name Portrait
## Radio portraits (port of src/render/portrait.js): a head-and-shoulders
## crop of the rigged humanoid, painted once per speaker and size into a
## cached frame. Soldiers get the look of their body on the field; the
## fort's survivors, Voss and Command have their own. The CRT noise on
## top is drawn live by d_portrait().

## Actor-local box around head and shoulders (feet at the origin).
const CROP := Rect2(-12.5, -66.5, 29, 29)
## The phosphor wash (multiply #d6e8cc in the React canvas).
const WASH := Color(214 / 255.0, 232 / 255.0, 204 / 255.0)


## Face of the women on the net: lashes, a finer brow, lips.
static func fem_face(lip: Color) -> Callable:
	return func(g: VecCanvas, R: float, _expr: Dictionary) -> void:
		g.fill_style = Color("#f0e8dc")
		g.begin_path()
		g.ellipse(R * 0.52, -1.6, 1.45, 1.1, 0, 0, TAU)
		g.fill()
		g.fill_style = Color("#1a1410")
		g.begin_path()
		g.arc(R * 0.63, -1.5, 0.75, 0, TAU)
		g.fill()
		g.stroke_style = Color("#120c08")
		g.line_width = 0.7
		g.begin_path()
		g.move_to(R * 0.3, -2.6)
		g.quad_to(R * 0.6, -3.1, R * 0.82, -2.4)
		g.line_to(R * 0.95, -2.9)
		g.stroke()
		g.stroke_style = Paint.rgba(30, 18, 10, 0.85)
		g.line_width = 0.75
		g.begin_path()
		g.move_to(R * 0.25, -4)
		g.quad_to(R * 0.55, -4.7, R * 0.88, -3.7)
		g.stroke()
		g.fill_style = lip
		g.begin_path()
		g.ellipse(R * 0.8, 3.5, 1.35, 0.7, -0.1, 0, TAU)
		g.fill()


## Headset with a boom mic, for the voices on the fort's radio.
static func headset(T: VecCanvas, _G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.translate(hx, hy)
		g.rotate(a)
		g.stroke_style = Color("#1a1a1c")
		g.line_width = 1.3
		g.begin_path()
		g.arc(-1, -0.5, R + 1.2, -PI * 0.95, -PI * 0.35)
		g.stroke()
		g.fill_style = Color("#26282a")
		g.begin_path()
		g.ellipse(-1.5, 0.5, 2.4, 3.1, 0, 0, TAU)
		g.fill()
		g.stroke_style = Color("#2e3032")
		g.line_width = 0.9
		g.begin_path()
		g.move_to(-0.5, 2)
		g.quad_to(R * 0.4, 5.5, R * 0.9, 4.4)
		g.stroke()
		g.fill_style = Color("#111111")
		g.begin_path()
		g.arc(R * 0.92, 4.3, 0.9, 0, TAU)
		g.fill())


static func both(a: Callable, b: Callable) -> Callable:
	return func(T: VecCanvas, G: Humanoid.Rig, hx: float, hy: float, R: float, ang: float) -> void:
		a.call(T, G, hx, hy, R, ang)
		b.call(T, G, hx, hy, R, ang)


static func _coat(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
	g.stroke_style = Paint.rgba(0, 0, 0, 0.3)
	g.line_width = 0.8
	Humanoid._seg(g, P.call(5.0, 4.0), P.call(1.0, 21.0))
	g.fill_style = Color("#4a8a8a")
	var n: Vector2 = P.call(2.0, 21.0)
	g.begin_path()
	g.move_to(n.x - 2, n.y)
	g.line_to(n.x + 4, n.y)
	g.line_to(n.x + 1, n.y + 5)
	g.fill()
	g.stroke_style = Color("#2a2a30")
	g.line_width = 0.9
	var s1: Vector2 = P.call(-2.0, 20.0)
	var s2: Vector2 = P.call(4.0, 12.0)
	var s3: Vector2 = P.call(6.0, 19.0)
	g.begin_path()
	g.move_to(s1.x, s1.y)
	g.quad_to(s2.x, s2.y, s3.x, s3.y)
	g.stroke()
	g.fill_style = Color("#9aa0a8")
	g.begin_path()
	g.arc(s2.x + 1, s2.y + 1, 1, 0, TAU)
	g.fill()


static func _overalls(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
	g.fill_style = Color("#2e4a6a")
	Humanoid._rect_pp(g, P.call(-7.0, 0.0), P.call(9.0, 14.0))
	g.stroke_style = Color("#2e4a6a")
	g.line_width = 1.6
	Humanoid._seg(g, P.call(-3.0, 21.0), P.call(-2.0, 13.0))
	Humanoid._seg(g, P.call(5.0, 21.0), P.call(6.0, 13.0))
	g.fill_style = Color("#c8b040")
	for p: Vector2 in [P.call(-2.0, 13.5), P.call(6.0, 13.5)]:
		g.fill_rect(p.x - 0.8, p.y - 0.8, 1.6, 1.6)
	g.fill_style = Paint.rgba(10, 8, 6, 0.35)
	var o: Vector2 = P.call(3.0, 9.0)
	g.begin_path()
	g.ellipse(o.x, o.y, 2.4, 1.4, 0.4, 0, TAU)
	g.fill()


static func _uniform(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
	g.fill_style = Color("#d8c070")
	for p: Vector2 in [P.call(-7.0, 20.0), P.call(6.0, 20.0)]:
		g.fill_rect(p.x - 2, p.y - 0.8, 4, 1.6)
	var r: Vector2 = P.call(4.0, 15.0)
	g.fill_style = Color("#b02a20")
	g.fill_rect(r.x - 1.5, r.y - 1, 3, 1)
	g.fill_style = Color("#3a6ab0")
	g.fill_rect(r.x - 1.5, r.y, 3, 1)


static func _over(base: Dictionary, o: Dictionary) -> Dictionary:
	var l := base.duplicate()
	l.merge(o, true)
	return l


## NPC looks, built on the shared look table.
static func npc_look(id: String) -> Dictionary:
	match id:
		"reyes":
			return _over(Humanoid.human_look("civilian", 11), {skin = Color("#c48b6a"), hair = Color("#1e140c"), beard = null, shirt = Color("#e4e6e2"), sleeve = Color("#e4e6e2"), sleeves = "long", vest = null,
				torsoDetail = _coat, eyewear = "glasses", face = fem_face(Color("#8a4a46")), headgear = Humanoid.hair_cut(Color("#1e140c"), "long")})
		"hale":
			return _over(Humanoid.human_look("veteran", 4), {skin = Color("#a8724f"), hair = Color("#6a665e"), beard = Color("#8a867c"), eyewear = null,
				headgear = both(Humanoid.cap(Color("#3c4430"), Color("#1e2218"), true), headset)})
		"jun":
			return _over(Humanoid.human_look("civilian", 2), {skin = Color("#e0b296"), hair = Color("#141414"), beard = null, shirt = Color("#5a6a7a"), sleeve = Color("#5a6a7a"), sleeves = "short", vest = null,
				torsoDetail = _overalls, eyewear = null, headgear = Humanoid.beanie(Color("#a04020"))})
		"voss":
			return _over(Humanoid.human_look("guard", 1, {officer = true}), {skin = Color("#6e4630"), hair = Color("#141010"), beard = null, mask = null, eyewear = null,
				face = fem_face(Color("#5a2a26")), headgear = both(Humanoid.hair_cut(Color("#141010"), "long"), Humanoid.cap(Color("#4a4430"), Color("#1a1a14"), true))})
		"command":
			return _over(Humanoid.human_look("police", 3), {skin = Color("#d6a283"), hair = Color("#9a968c"), beard = null, shirt = Color("#24304a"), sleeve = Color("#24304a"), patch = Color("#d8c070"),
				torsoDetail = _uniform, headgear = both(Humanoid.cap(Color("#1a2236"), Color("#0a0a0a"), true), headset)})
	return _over(Humanoid.human_look("recruit", 7), {mask = null, eyewear = null, headgear = both(Humanoid.helmet(Color("#3a4628")), headset)})


## Cache key + look painter for a radio "who" ({soldier} | {npc} | null).
static func look_for(who: Variant) -> Array:
	if who is Dictionary and (who as Dictionary).get("soldier") is Dictionary:
		var s: Dictionary = who["soldier"]
		return ["s|%s|%d|%s|%s" % [s.get("name", ""), People.look_id(s), People.actor_kind(s), str(s.get("jacket", ""))], func() -> Dictionary:
			return Humanoid.human_look(People.actor_kind(s), People.look_seed(s), People._extra_of(s))]
	var id: String = "unknown"
	if who is Dictionary and ["reyes", "hale", "jun", "voss", "command"].has((who as Dictionary).get("npc", "")):
		id = who["npc"]
	return ["n|" + id, npc_look.bind(id)]


## The portrait as a cached frame laid out at `size` logical pixels.
static func frame(who: Variant, size: float) -> SpriteCache.Frame:
	var lf := look_for(who)
	var mk: Callable = lf[1]
	var k := size / CROP.size.x
	return SpriteCache.frame("p|%s|%d" % [lf[0], roundi(size)], Rect2(0, 0, size, size), func(g: VecCanvas) -> void:
		g.fill_style = g.radial_gradient(size * 0.55, size * 0.35, size * 0.1, size * 0.5, size * 0.5, size * 0.75) \
			.add_stop(0, Color("#1c2c18")).add_stop(1, Color("#060a06"))
		g.fill_rect(0, 0, size, size)
		g.scale(k, k)
		g.translate(-CROP.position.x, -CROP.position.y)
		var look: Dictionary = mk.call()
		var G := Humanoid.rig(Humanoid.stand_pose(0.0, {lean = 0.03, head = -0.03}))
		Humanoid.paint_arm(g, G, Humanoid.fk_arm(G, -0.12, 0.2), look, true)
		Humanoid.paint_torso(g, G, look)
		Humanoid.paint_head(g, G, look)
		Humanoid.paint_arm(g, G, Humanoid.fk_arm(G, 0.08, 0.25), look, false), 1.0)


## dPortrait: the portrait with live static (scanlines, snow, and a
## horizontal tear while the channel opens). age = ms since the line
## started (INF for a still frame).
static func d_portrait(ci: CanvasItem, who: Variant, x: float, y: float, size: float, age: float = INF, alpha: float = 1.0) -> void:
	var f := frame(who, size)
	var tear := age < 260
	var jx := (randf() - 0.5) * 4.0 if tear else 0.0
	var wash := Color(WASH.r, WASH.g, WASH.b, alpha)
	ci.draw_texture_rect_region(f.tex, Rect2(x + maxf(0.0, jx), y, size - absf(jx), size), Rect2(Vector2(maxf(0.0, -jx), 0) * f.k, Vector2(size - absf(jx), size) * f.k), wash)
	if tear:
		var ty := randf() * size
		var th := minf(3.0 + randf() * 6.0, size - ty)
		var dx := clampf((randf() - 0.5) * 10.0, -x, size)
		var w := size - absf(dx)
		ci.draw_texture_rect_region(f.tex, Rect2(x + maxf(0.0, dx), y + ty, w, th), Rect2(maxf(0.0, -dx) * f.k, ty * f.k, w * f.k, th * f.k), wash)
	var sy := 0.0
	while sy < size:
		ci.draw_rect(Rect2(x, y + sy, size, 1), Color(0, 0, 0, 0.22 * alpha))
		sy += 2
	for i in (60 if tear else 14):
		var v := (randf() * 200 + 55) / 255.0
		ci.draw_rect(Rect2(x + randf() * (size - 1), y + randf() * (size - 1), 1, 1), Color(v, v, v, (0.18 + randf() * 0.3) * alpha))
	var by := fmod(Time.get_ticks_msec() / 18.0, size + 10) - 10
	var top := maxf(by, 0.0)
	var bot := minf(by + 6, size)
	if bot > top:
		ci.draw_rect(Rect2(x, y + top, size, bot - top), Color(180 / 255.0, 230 / 255.0, 160 / 255.0, 0.06 * alpha))
