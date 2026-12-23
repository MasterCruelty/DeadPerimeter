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


## The small portraits (radio log) crop closer, so the face still reads.
const CROP_SMALL := Rect2(-9.5, -65.0, 23.5, 23.5)


## Headset with a boom mic, for the voices on the fort's radio.
static func headset(T: VecCanvas, _G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
	var L := Humanoid._head_space(hx, hy, a)
	var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
	Paint.detail(T, func(g: VecCanvas) -> void:
		for q: Array in [[Paint.OUTLINE, 2.0], [Color("#34383a"), 1.1]]:
			Humanoid._curve(g, P.call(-0.22, -0.2), P.call(-0.46, -0.9), P.call(-0.3, -1.44), q[0], q[1])
		for q: Array in [[Paint.OUTLINE, 1.5], [Color("#4a4e50"), 0.7]]:
			Humanoid._curve(g, P.call(-0.1, 0.4), P.call(0.36, 0.98), P.call(0.98, 0.78), q[0], q[1]))
	Paint.plate(T, [P.call(-0.56, -0.24), Humanoid._q(P.call(-0.2, -0.5), P.call(0.1, -0.26)), P.call(0.1, 0.36), Humanoid._q(P.call(-0.2, 0.6), P.call(-0.56, 0.36))], Color("#1c1e1f"), 8.0, 0.6)
	Paint.plate(T, [P.call(-0.42, -0.14), P.call(-0.04, -0.16), P.call(-0.04, 0.26), P.call(-0.42, 0.28)], Color("#3c4244"), 8.6, 0.35)
	Paint.blob(T, (P.call(1.0, 0.76) as Vector2).x, (P.call(1.0, 0.76) as Vector2).y, 1.0, 0.8, a, Color("#1a1a1a"))
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.fill_style = Color("#7ad060")
		var c: Vector2 = P.call(-0.12, -0.06)
		g.fill_rect(c.x, c.y, 0.6, 0.6))


## Jun's welding goggles, pushed up on the beanie.
static func goggles_up(T: VecCanvas, _G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
	var L := Humanoid._head_space(hx, hy, a)
	var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
	Paint.line(T, [P.call(-1.14, -0.6), P.call(-0.1, -0.92), P.call(0.6, -1.0)] as Array[Vector2], Paint.OUTLINE, 1.9)
	Paint.line(T, [P.call(-1.14, -0.6), P.call(-0.1, -0.92), P.call(0.6, -1.0)] as Array[Vector2], Color("#4a3826"), 1.1)
	Paint.shape(T, [P.call(0.36, -1.24), P.call(0.98, -1.18), Humanoid._q(P.call(1.32, -0.9), P.call(1.1, -0.68)), P.call(0.46, -0.72)], Color("#5a4a34"))
	Paint.plate(T, [P.call(0.74, -1.1), Humanoid._q(P.call(1.18, -1.04), P.call(1.06, -0.76)), P.call(0.74, -0.8)], Color("#2e6a5a"), 9.0, 0.4)
	Paint.line(T, [P.call(0.82, -1.02), P.call(0.8, -0.88)] as Array[Vector2], Paint.rgba(200, 255, 230, 0.8), 0.6)


static func both(a: Callable, b: Callable) -> Callable:
	return func(T: VecCanvas, G: Humanoid.Rig, hx: float, hy: float, R: float, ang: float) -> void:
		a.call(T, G, hx, hy, R, ang)
		b.call(T, G, hx, hy, R, ang)


## Reyes: white coat over scrubs, stethoscope, pens.
static func _coat(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
	Humanoid._fill(g, [P.call(1.6, 22.4), P.call(6.0, 21.0), P.call(8.4, 12.0), P.call(5.0, 12.6)], Color("#3c7c7e"))
	Humanoid._fill(g, [P.call(-0.4, 22.0), P.call(1.8, 22.4), P.call(5.6, 12.0), P.call(2.8, 15.4)], Color("#c4c8c2"))
	Humanoid._curve(g, P.call(5.4, 12.6), P.call(6.0, 6.0), P.call(5.0, 0.0), Paint.rgba(40, 44, 44, 0.55), 0.6)
	for q: Array in [[Color("#101214"), 1.5], [Color("#4a5056"), 0.7]]:
		Humanoid._curve(g, P.call(-2.6, 21.6), P.call(1.4, 12.0), P.call(4.2, 12.4), q[0], q[1])
		Humanoid._curve(g, P.call(4.2, 12.4), P.call(7.4, 14.0), P.call(5.0, 20.6), q[0], q[1])
	var d: Vector2 = P.call(4.4, 11.6)
	g.fill_style = Color("#14161a")
	g.begin_path()
	g.arc(d.x, d.y, 1.5, 0.0, TAU)
	g.fill()
	g.fill_style = Color("#b4bac0")
	g.begin_path()
	g.arc(d.x, d.y, 1.0, 0.0, TAU)
	g.fill()
	g.line_width = 0.7
	for i in 2:
		g.stroke_style = Color("#2a4a8a") if i else Color("#a03028")
		Humanoid._seg(g, P.call(-1.0 + i * 1.0, 11.0), P.call(-1.0 + i * 1.0, 14.0))


## Jun: patched dungarees, oil, a wrench in the bib.
static func _overalls(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
	g.fill_style = Color("#2e4a6a")
	Humanoid._patch(g, P, -8.0, 0.0, 10.0, 8.0)
	Humanoid._patch(g, P, -1.0, 8.0, 10.0, 15.0)
	for q: Array in [[Color("#16243a"), 2.6], [Color("#38587c"), 1.7]]:
		Humanoid._curve(g, P.call(0.4, 14.6), P.call(-0.6, 18.0), P.call(-3.4, 22.4), q[0], q[1])
	Humanoid._curve(g, P.call(-0.8, 14.4), P.call(4.0, 13.8), P.call(9.0, 14.4), Color("#7a92ac", 0.6), 0.5)
	g.fill_style = Color("#d0a848")
	var b: Vector2 = P.call(0.5, 14.2)
	g.begin_path()
	g.arc(b.x, b.y, 0.9, 0.0, TAU)
	g.fill()
	g.stroke_style = Color("#8a9096")
	g.line_width = 1.0
	Humanoid._seg(g, P.call(3.6, 11.0), P.call(4.2, 17.4))
	Humanoid._fill(g, [P.call(3.4, 17.0), P.call(3.0, 18.8), P.call(4.0, 18.2), P.call(5.0, 19.0), P.call(5.0, 17.2)], Color("#8a9096"))
	Humanoid._fill(g, [P.call(1.4, 9.4), Humanoid._q(P.call(4.6, 11.6), P.call(6.4, 8.6)), Humanoid._q(P.call(4.0, 6.4), P.call(1.4, 9.4))], Paint.rgba(12, 10, 8, 0.45))


## Command: dress uniform, shoulder board, ribbons, tie.
static func _uniform(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
	Humanoid._fill(g, [P.call(2.0, 22.0), P.call(6.0, 21.0), P.call(8.0, 13.0), P.call(6.0, 12.0)], Color("#c8ccd0"))
	Humanoid._fill(g, [P.call(4.4, 21.0), P.call(5.8, 20.6), P.call(7.4, 13.0), P.call(6.2, 12.4)], Color("#14161c"))
	Humanoid._fill(g, [P.call(0.0, 22.2), P.call(2.2, 22.0), P.call(6.4, 12.0), P.call(3.0, 15.6)], Color("#1a2438"))
	Humanoid._fill(g, [P.call(-6.4, 21.2), P.call(-1.0, 22.6), P.call(-1.0, 21.0), P.call(-6.6, 19.4)], Color("#d0b060"))
	var cols := ["#b02a20", "#d8c070", "#3a6ab0", "#5a8a4a", "#d8d2c0", "#b02a20"]
	for i in 6:
		g.fill_style = Color(cols[i])
		Humanoid._patch(g, P, -1.6 + (i % 3) * 1.5, 12.6 + (i / 3) * 1.4, -0.2 + (i % 3) * 1.5, 13.7 + (i / 3) * 1.4)


## Voss: the Compact's long coat, red tabs on a high collar, a strap.
static func _greatcoat(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
	Humanoid._fill(g, [P.call(1.4, 22.4), P.call(4.6, 21.6), P.call(6.2, 17.0), P.call(3.2, 16.6)], Color("#8a2620"))
	Humanoid._curve(g, P.call(-6.0, 20.0), P.call(1.0, 13.0), P.call(8.0, 7.0), Color("#1c140c"), 2.2)
	Humanoid._curve(g, P.call(-6.0, 20.4), P.call(1.0, 13.6), P.call(8.0, 7.6), Color("#6a4c2c"), 0.6)
	g.fill_style = Color("#d0a850")
	for u: float in [15.6, 11.6, 7.6]:
		var c: Vector2 = P.call(6.4, u)
		g.begin_path()
		g.arc(c.x, c.y, 0.65, 0.0, TAU)
		g.fill()


static func _over(base: Dictionary, o: Dictionary) -> Dictionary:
	var l := base.duplicate()
	l.merge(o, true)
	return l


## NPC looks, built on the shared look table.
static func npc_look(id: String) -> Dictionary:
	match id:
		"reyes":
			return _over(Humanoid.human_look("civilian", 11), {skin = Color("#c48b6a"), hair = Color("#2a1a12"), beard = null, stubble = false, shirt = Color("#d8dcd8"), sleeve = Color("#d8dcd8"), sleeves = "long", vest = null, placket = false,
				torsoDetail = _coat, eyewear = "glasses", headgear = Humanoid.hair_cut(Color("#2a1a12"), "long"), browShade = false, soft = true, jaw = 0.86, nose = 0.78, age = 1, lip = Color("#9a4a42"), eyeCol = Color("#5a3a1c"), scarKind = 0, plaster = false, grime = 0, pack = null})
		"hale":
			return _over(Humanoid.human_look("veteran", 4), {skin = Color("#a8724f"), hair = Color("#6a665e"), beard = Color("#8f8b81"), beardStyle = 0, eyewear = null, age = 2, scarKind = 1, browK = 1.3, paint = "", plaster = false, grime = 0, eyeCol = Color("#4a6a7a"), nose = 1.15, pack = null,
				headgear = both(Humanoid.cap(Color("#3c4430"), Color("#1e2218"), true), headset)})
		"jun":
			return _over(Humanoid.human_look("civilian", 2), {skin = Color("#e0b296"), hair = Color("#141414"), beard = null, stubble = false, shirt = Color("#5a6a7a"), sleeve = Color("#5a6a7a"), sleeves = "short", vest = null, placket = false,
				torsoDetail = _overalls, eyewear = null, headgear = both(Humanoid.beanie(Color("#a04020")), goggles_up), nape = true, age = 0, scarKind = 0, plaster = true, grime = 1, jaw = 0.9, nose = 0.72, browK = 0.9, eyeCol = Color("#3a2412"), pack = null})
		"voss":
			return _over(Humanoid.human_look("guard", 1, {officer = true}), {skin = Color("#6e4630"), hair = Color("#141010"), beard = null, stubble = false, mask = null, eyewear = null, vest = null, armband = Color("#8a2620"), pack = null,
				shirt = Color("#5e5136"), sleeve = Color("#5e5136"), torsoDetail = _greatcoat, soft = true, age = 1, scarKind = 2, plaster = false, grime = 0, browK = 1.4, jaw = 0.95, nose = 0.95, lip = Color("#6a2620"), eyeCol = Color("#8a6a2a"),
				headgear = both(Humanoid.hair_cut(Color("#141010"), "bun"), Humanoid.peaked(Color("#4a4430"), Color("#8a2620")))})
		"command":
			return _over(Humanoid.human_look("police", 3), {skin = Color("#d6a283"), hair = Color("#9a968c"), beard = Color("#a09c92"), beardStyle = 2, stubble = false, shirt = Color("#24304a"), sleeve = Color("#24304a"), patch = Color("#8a6c2c"), placket = false, handset = false, age = 2, scarKind = 0, plaster = false, grime = 0, browK = 1.3, eyeCol = Color("#4a6a7a"), pack = null,
				torsoDetail = _uniform, headgear = both(Humanoid.peaked(Color("#1e2840"), Color("#0e1424")), headset)})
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
	var crop := CROP_SMALL if size <= 32.0 else CROP
	var k := size / crop.size.x
	return SpriteCache.frame("p|%s|%d" % [lf[0], roundi(size)], Rect2(0, 0, size, size), func(g: VecCanvas) -> void:
		g.fill_style = g.radial_gradient(size * 0.55, size * 0.35, size * 0.1, size * 0.5, size * 0.5, size * 0.75) \
			.add_stop(0, Color("#1c2c18")).add_stop(1, Color("#060a06"))
		g.fill_rect(0, 0, size, size)
		g.scale(k, k)
		g.translate(-crop.position.x, -crop.position.y)
		var look: Dictionary = mk.call()
		var G := Humanoid.rig(Humanoid.stand_pose(0.0, {lean = 0.03, head = -0.03}))
		Humanoid.paint_arm(g, G, Humanoid.fk_arm(G, -0.12, 0.2), look, true)
		Humanoid.paint_torso(g, G, look)
		Humanoid.paint_head(g, G, look)
		Humanoid.paint_arm(g, G, Humanoid.fk_arm(G, 0.08, 0.25), look, false), 1.4)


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
