class_name CineIntroFort
## Shots 11-14 of the intro: the convoy on the highway, the gunner on its
## first vehicle, the marksman on the wall, Fort Omega and the title.

const FIRE := Lighting.FIRE
const MOONLIGHT := Vector3(0.62, 0.74, 1.0)


static func _road_sky(st: CineStage, key: String, base: float, now: float) -> void:
	st.plate(key + "|sky", Rect2(-40, -30, 980, base + 40), func(p: Scenery.Pen) -> void:
		CineSets.sky(p, Rect2(-40, -30, 980, base + 40), [Color("#060a14"), Color("#0f1a30"), Color("#2a3148"), Color("#9a5236")])
		CineSets.stars(p, Rect2(-40, -30, 980, 260), 170, 21)
		for i in 4:
			p.glow(90 + i * 250, base, 210, 96, Color(1.0, 0.42, 0.14, 0.30)), 0.05, 0.6)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.bank(ci, Rect2(-40, 10, 980, 170), now, 760, 10, Color(0.30, 0.34, 0.48), 0.75, Scenery.CLOUDS)
		CineAir.bank(ci, Rect2(-40, 150, 980, 150), now + 3e4, 560, 16, Color(0.46, 0.28, 0.24), 0.5, Scenery.CLOUDS), 0.07)


## The dead city falling behind the road, in two rows.
static func _road_city(st: CineStage, key: String, base: float, scroll: float) -> void:
	st.plate(key + "|far", Rect2(-200, base - 220, 1500, 222), func(p: Scenery.Pen) -> void:
		Skyline.row(p, 12, -210, 1300, base, CineSets.pal(Color("#2a3450"), Color("#1f2840"), Color(0.7, 0.72, 0.95, 0.2), 0.03, 0), {w0 = 26.0, w1 = 60.0, h0 = 60.0, h1 = 200.0, gap = 24.0, wave = 0.012})
		p.vgrad(-200, base - 120, 1500, 122, Color(0.62, 0.34, 0.24, 0), Color(0.64, 0.35, 0.24, 0.6)), 0.12, 0.8, Vector2(-scroll * 0.06, 0))


# ── C.1 The convoy ─────────────────────────────────────────────────

static func _highway(p: Scenery.Pen) -> void:
	var y := 398.0
	p.surf(Scenery.EARTH, -200, y - 14, 3000, 30, Color("#3a322c"))
	# Guard rail, posts, signs, wrecks pushed to the side.
	var x := -200.0
	while x < 2800:
		p.rect(x, y - 24, 5, 26, INK)
		p.rect(x + 0.8, y - 24, 3, 26, Color("#4c4f55"))
		x += 62.0
	p.rect(-200, y - 24, 3000, 10, INK)
	p.surf(Scenery.STEEL, -200, y - 23, 3000, 8, Color("#70757c"))
	p.rect(-200, y - 23, 3000, 1.4, Color(0.8, 0.86, 1.0, 0.4))
	for i in 8:
		var wx := 40.0 + i * 340.0
		StreetArt.wreck(p, wx, y - 2, 1.2, 20 + i, i % 3, i % 2 == 0)
		StreetArt.rubble(p, wx + 130, y - 2, 1.0, 30 + i)
		if i % 2:
			StreetArt.lamp(p, wx + 190, y - 6, 170, 1.05, false, 0.04 * (i % 3) - 0.04)
	# The gantry with the last sign left.
	for gx: float in [760.0, 1960.0]:
		p.rect(gx, 150, 11, y - 160, INK)
		p.surf(Scenery.STEEL, gx + 1, 150, 9, y - 160, Color("#4a4e56"))
		p.rect(gx - 20, 150, 330, 8, INK)
		p.surf(Scenery.STEEL, gx + 20, 134, 230, 66, Color("#23513c"))
		p.rect(gx + 20, 134, 230, 66, Color(0, 0, 0, 0.18))
		for q: Array in [[24, 138, 222, 1.6], [24, 195, 222, 1.6]]:
			p.rect(gx + float(q[0]), q[1], q[2], q[3], Color(0.86, 0.88, 0.82, 0.8))
		p.text(gx + 44, 163, "NEW HAVEN", 17, Color(0.88, 0.90, 0.84, 0.85), -1)
		p.text(gx + 44, 186, "FORT OMEGA  ↑", 15, Color(0.95, 0.80, 0.40, 0.95), -1)
	p.surf(Scenery.ASPHALT, -200, y + 8, 3000, 170, Color("#38373c"))
	p.rect(-200, y + 8, 3000, 2, Color(0.66, 0.66, 0.68, 0.6))
	p.vgrad(-200, y + 8, 3000, 14, Color(0, 0, 0, 0.5), Color(0, 0, 0, 0))
	x = -200.0
	while x < 2800:
		p.poly(PackedVector2Array([Vector2(x, 474), Vector2(x + 74, 474), Vector2(x + 68, 480), Vector2(x - 7, 480)]), Color(0.86, 0.72, 0.36, 0.5), false)
		x += 150.0
	StreetArt.litter(p, -180, 2780, y + 14, 540, 200, 55)
	p.vgrad(-200, 480, 3000, 90, Color(0, 0, 0, 0), Color(0, 0, 0, 0.6))


const INK := Color(0.030, 0.030, 0.038)


## Springs of a vehicle on a bad road: rise and pitch.
static func _bob(now: float, seed: float) -> Vector2:
	return Vector2(sin(now / 92.0 + seed) * 1.0 + sin(now / 151.0 + seed * 2.0) * 1.3, sin(now / 171.0 + seed) * 0.010 + sin(now / 97.0 + seed) * 0.004)


## The first vehicle does not brake for the one in the road.
const RAM_AT := 1500.0


static func _rammed(ci: CanvasItem, v: Transform2D, front: float, ms: float, now: float) -> void:
	var u := ms - RAM_AT
	if u < 0.0:
		CineCast.zombie(ci, v, 5, "walker", front - u * 0.34, 438, 1.36, now, {facing = -1.0, state = "walk", dist = ms * 0.03})
		return
	# Off the bumper, over, and left behind on the road.
	var air := minf(1.0, u / 620.0)
	var x := front + 0.06 * minf(u, 620.0) - 0.34 * maxf(0.0, u - 620.0)
	CineCast.zombie(ci, v, 5, "walker", x, 438.0 - 16.0 * air - 74.0 * sin(PI * air), 1.36, now, {facing = -1.0, state = "dead", deadAt = now - u, way = 0, rot = 0.9 * sin(PI * air)})
	CineCast.spurt(ci, v, Vector2(front, 392), -0.9, 1.5, u, 2)


static func convoy(st: CineStage, t: float, ms: float, now: float) -> void:
	var scroll := ms * 0.34
	st.camera(Vector2(lerpf(500, 436, CineAir.ease(t)), 262), lerpf(1.16, 1.02, CineAir.ease(t)))
	st.handheld(now, 1.0)
	st.jolt(ms - RAM_AT, 6.0, 300.0)
	st.far("conv")
	_road_sky(st, "conv", 392, now)
	_road_city(st, "conv", 392, scroll)
	st.plate("conv|mid", Rect2(-200, 200, 1900, 194), func(p: Scenery.Pen) -> void:
		Skyline.row(p, 44, -210, 1700, 392, CineSets.pal(Color("#232838"), Color("#141824"), Color(0.75, 0.72, 0.9, 0.34), 0.02, 2), {w0 = 60.0, w1 = 110.0, h0 = 40.0, h1 = 150.0, gap = 90.0, wave = 0.01})
		p.vgrad(-200, 330, 1900, 64, Color(0.34, 0.22, 0.20, 0), Color(0.36, 0.23, 0.20, 0.6)), 0.4, 0.9, Vector2(-scroll * 0.3, 0))
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for i in 3:
			var x := 220.0 + i * 420.0 - scroll * 0.3
			Scenery.smoke(ci, Vector2(x, 350), Vector2(x + 90, -20), 30, 150, 90, now, i * 1.4, Color(0.40, 0.18, 0.09, 0.7), Color(0.10, 0.10, 0.13, 0.75))
			CineAir.fire_glow(ci, Vector2(x, 372), 90, 50, now + i * 300, 0.55), 0.4)
	st.near()
	st.plate("conv|road", Rect2(-60, 120, 2240, 450), _highway, 1.0, 0.65, Vector2(-scroll, 0))
	var roll := scroll
	var lead := 575.0 + 26.0 * sin(now / 1900.0)
	# Dust boiling up behind the wheels.
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		for c: float in [lead, lead - 262.0, lead - 540.0]:
			CineAir.puffs(ci, v, now + c * 31.0, 6, c - 60.0, c - 330.0, 424, 446, 34, 1500, Color(0.44, 0.35, 0.29, 0.42)))
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		if ms < RAM_AT or ms > RAM_AT + 620.0:
			_rammed(ci, v, lead + 104.0, ms, now)
		CineVehicles.humvee(ci, v, lead - 540.0, 440, 1.36, roll, _bob(now, 5.0), CineCast.who("Rook", {id = 21}), now)
		CineVehicles.truck(ci, v, lead - 262.0, 442, 1.24, roll, _bob(now, 3.0))
		CineVehicles.humvee(ci, v, lead, 440, 1.36, roll, _bob(now, 1.0), CineCast.who("Sgt", {id = 14}), now)
		if ms >= RAM_AT and ms <= RAM_AT + 620.0:
			_rammed(ci, v, lead + 104.0, ms, now), 1.0, 1.5)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for c: Array in [[lead + 92.0, 400.0], [lead - 134.0, 402.0], [lead - 448.0, 400.0]]:
			var b := sin(now / 92.0 + float(c[0])) * 0.006
			CineAir.beam(ci, Vector2(c[0], c[1]), 0.055 + b, 0.15, 330, Color(1.0, 0.90, 0.66, 0.42), 6.0)
			Scenery.light(ci, Vector2(c[0], c[1]), 34, 26, Color(1.0, 0.94, 0.76, 0.9))
			Scenery.light(ci, Vector2(float(c[0]) + 90, 456), 150, 16, Color(1.0, 0.86, 0.6, 0.30))
		CineAir.bank(ci, Rect2(-60, 380, 1060, 110), now, 520, 120, Color(0.46, 0.36, 0.32), 0.34))
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 8, 1100, -200, 500, 570, 80, 1900, Color(0.26, 0.20, 0.18, 0.5)), 1.35)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.embers(ci, Rect2(-20, 100, 1000, 420), now, 24, -2.0, 0.7), 0.0)
	st.grade({ambient = 0.56, tint = Vector3(0.80, 0.80, 0.98), moon = 0.7, scatter = 0.44, vignette = 0.56})
	for c: float in [lead + 92.0, lead - 134.0, lead - 448.0]:
		st.cone(Vector2(c, 400), 0.06, 0.20, 420, 0.95, Lighting.FLOOD)
	st.light(Vector2(200, 380), 520, 0.40, FIRE, 0.4)


# ── C.2 The gunner ─────────────────────────────────────────────────

static func gunner(st: CineStage, t: float, ms: float, now: float) -> void:
	var scroll := ms * 0.40
	st.camera(Vector2(lerpf(430, 470, CineAir.ease(t)), lerpf(268, 258, t)), lerpf(1.02, 1.12, CineAir.ease(t)))
	st.handheld(now, 1.5)
	var bob := _bob(now, 1.0) * Vector2(3.0, 1.6)
	st.far("gun")
	_road_sky(st, "gun", 398, now)
	_road_city(st, "gun", 398, scroll)
	# Fort Omega ahead, its floodlights searching: nearer every second.
	var near := CineAir.ease(t)
	var fs := lerpf(0.36, 0.52, near)
	var fx := lerpf(800, 712, near)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		var f := v * Transform2D(0.0, Vector2(fs, fs), 0.0, Vector2(fx, 408.0 - 400.0 * fs))
		ci.draw_set_transform_matrix(f)
		Scenery.light(ci, Vector2(80, 300), 330, 240, Color(1.0, 0.72, 0.40, 0.30))
		ci.draw_texture_rect(Base.texture(0), Base.BOX, false)
		for i in 3:
			var a := -0.5 - i * 0.35 + 0.25 * sin(now / 1300.0 + i * 2.0)
			CineAir.beam(ci, Vector2(30 + i * 50, 214), a, 0.07, 620, Color(1.0, 0.94, 0.78, 0.40), 5.0)
			Scenery.light(ci, Vector2(30 + i * 50, 214), 34, 34, Color(1.0, 0.95, 0.8, 0.9)), 0.3)
	st.near()
	st.plate("gun|road", Rect2(-60, 120, 2260, 450), _highway, 0.72, 0.65, Vector2(-scroll, 0))
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 9, 1080, -200, 420, 500, 66, 1700, Color(0.34, 0.27, 0.24, 0.42)), 0.9)
	var lk := CineCast.look("veteran", 9, "gunner", {eyewear = null, scarf = Color("#7a6a48"), mask = null, headgear = Humanoid.helmet(Color("#4a5234"), false, true, 2), browShade = true, pack = null})
	# He looks back at what follows, then ahead; his jaw sets.
	var back := CineAir.window(ms, 250.0, 1250.0, 260.0)
	var mood := "blink" if (ms > 1250.0 and ms < 1370.0) or (ms > 2400.0 and ms < 2500.0) else "aim" if ms > 1450.0 else "calm"
	var o := {lean = 0.06 + bob.y * 1.4 + 0.05 * near, turn = -0.10 * back + 0.02 * sin(now / 600.0) - 0.04, mood = mood, breath = sin(now / 640.0),
		near_hand = "trigger", near_ang = 0.06, far_hand = "palm", far_ang = 0.06}
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		var ride := v * Transform2D(bob.y, Vector2(0, bob.x))
		# Both hands on the spade grips, the near one in front of the gun.
		var body := CineCast.at(ride, 372, 434, 5.2)
		o["near"] = CineCast.near_to(body, o, ride * _mount_xf(now) * Vector2(-75.0, 1.0))
		o["far"] = o["near"] + Vector2(3.0, 0.4)
		o["over"] = func(c: CanvasItem, xf: Transform2D, G: Humanoid.Rig) -> void:
			_scarf(c, xf, G, now)
			_mount(c, ride, now)
		CineCast.puppet(ci, body, lk, o)
		# The roof he stands in, seen from beside it.
		LivePaint.blit(ci, _roof_frame(), ride * Transform2D(0.0, Vector2(1.0, 1.0), 0.0, Vector2(360, 500))), 1.0, 5.0)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 6, 1140, -240, 520, 580, 90, 1300, Color(0.24, 0.19, 0.17, 0.5)), 1.3)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.embers(ci, Rect2(-20, 100, 1000, 420), now, 22, -2.6, 0.7), 0.0)
	st.grade({ambient = 0.52, tint = Vector3(0.80, 0.82, 1.0), moon = 0.9, scatter = 0.44, vignette = 0.62})
	st.light(Vector2(fx, 330), lerpf(380, 520, near), lerpf(0.8, 1.3, near), Lighting.FLOOD, 0.5)
	# Lights of the road sliding over him.
	var sl := fposmod(ms, 900.0) / 900.0
	st.light(Vector2(lerpf(980, -80, sl), 220), 330, 0.75 * sin(sl * PI), FIRE)
	st.light(Vector2(120, 260), 360, 0.45, MOONLIGHT)


## Two ends of a scarf in the wind of the ride.
static func _scarf(ci: CanvasItem, xf: Transform2D, G: Humanoid.Rig, now: float) -> void:
	ci.draw_set_transform_matrix(xf)
	var o := G.neck + Vector2(-3.4, 1.6)
	for k in 2:
		var top := PackedVector2Array()
		var low := PackedVector2Array()
		for i in 8:
			var s := i / 7.0
			var y := sin(now / 92.0 - s * 5.4 + k * 1.7) * 2.7 * s + s * s * (2.0 + k * 2.6)
			var p := o + Vector2(-s * (17.0 - k * 4.0), y + k * 0.8)
			top.append(p + Vector2(0, -1.3 + 0.3 * s))
			low.append(p + Vector2(0, 1.4 + 0.4 * s))
		low.reverse()
		top.append_array(low)
		ci.draw_colored_polygon(top, Color("#5d5036") if k == 0 else Color("#7a6a48"))
		top.append(top[0])
		ci.draw_polyline(top, LivePaint.OUTLINE, 0.75, true)


## The machine gun and its shield in front of the gunner.
static func _mount_xf(now: float) -> Transform2D:
	return Transform2D(-0.02 + 0.012 * sin(now / 760.0), Vector2(506, 338))


static func _mount(ci: CanvasItem, v: Transform2D, now: float) -> void:
	var f := SpriteCache.frame("cine|mount", Rect2(-92, -90, 352, 190), func(g: VecCanvas) -> void:
		var c := CineVehicles.OLIVE
		Props.box(g, -6, 6, 20, 70, Color("#2a2c28"), 3.0, 2.0)
		# Receiver, spade grips, feed tray, barrel in its jacket.
		for y: float in [-19.0, 17.0]:
			Props.box(g, -78, y, 24, 5, Color("#34383a"), 4.0, 1.6)
		Props.box(g, -79, -17, 9, 37, Color("#1a1b1c"), 5.0, 1.8)
		for i in 5:
			Props.flat(g, -78, -10.0 + i * 5.6, 7, 1.2, Color(1, 1, 1, 0.12))
		Props.box(g, -58, -14, 14, 28, Color("#1e2022"), 5.0, 1.8)
		Props.box(g, -44, -16, 92, 28, Color("#3a3e40"), 5.0, 2.2)
		Props.box(g, -36, -24, 54, 9, Color("#2c3032"), 6.0, 1.8)
		Props.box(g, 48, -9, 150, 11, Color("#2b2e31"), 5.0, 1.8)
		for i in 12:
			Props.dot(g, 62 + i * 9.4, -3.4, 2.2, Color(0, 0, 0, 0.85))
		Props.box(g, 198, -11, 18, 15, Color("#222427"), 6.0, 1.8)
		Props.box(g, 34, -30, 5, 15, Color("#222427"), 6.0, 1.4)
		# Ammunition: the box and its belt.
		Props.box(g, -34, 14, 42, 34, Paint.shade(c, -0.12), 7.0, 2.0)
		for i in 7:
			Props.box(g, -30 + i * 5.2, 5 + absf(i - 3.0) * 1.2, 3.4, 12, Color("#c49a3e"), 8.0, 0.7)
		# Shield, scarred.
		Props.part(g, Props._pts([64, 66, 58, -66, 96, -74, 108, -58, 112, 66]), c, 8.0, 2.6)
		Props.box(g, 68, -44, 32, 14, Color("#10130f"), 3.0, 1.4)
		CineVehicles._rivets(g, 70, 104, 54, 8.0)
		CineVehicles._rivets(g, 70, 100, -60, 8.0)
		for q: Array in [[80, 10], [94, 30], [76, 40]]:
			Props.dot(g, q[0], q[1], 3.4, Paint.shade(c, 0.4))
			Props.dot(g, q[0], q[1], 2.0, INK)
		Props.grime(g, 62, -40, 46, 90, 3), 1.2, true)
	LivePaint.blit(ci, f, v * _mount_xf(now))


static func _roof_frame() -> SpriteCache.Frame:
	return SpriteCache.frame("cine|roof", Rect2(-420, -70, 1000, 150), func(g: VecCanvas) -> void:
		var c := CineVehicles.OLIVE
		Props.part(g, Props._pts([-400, 80, -396, -26, -372, -36, 250, -40, 330, 20, 560, 34, 570, 80]), c, 4.0, 3.0)
		Props.part(g, [Vector2(-112, -30), Vector4(-110, -62, -60, -62), Vector2(96, -64), Vector4(150, -62, 152, -32)], Paint.shade(c, -0.10), 6.0, 2.4)
		Props.flat(g, -108, -40, 256, 2.4, Color(0, 0, 0, 0.5))
		CineVehicles._rivets(g, -380, 240, -18, 22.0)
		Props.box(g, -330, -62, 90, 26, Color("#5d5a3c"), 7.0, 2.0)
		for i in 3:
			Props.seg(g, -312 + i * 28, -60, -312 + i * 28, -38, 2.4, Color(0, 0, 0, 0.55))
		Props.box(g, -224, -54, 44, 17, Paint.shade(c, -0.25), 7.0, 1.8)
		CineVehicles.star(g, Vector2(-250, 8), 17, Color("#b9bda6"))
		Props.grime(g, -390, -20, 640, 40, 77), 1.2, true)


# ── 5.1 The marksman ───────────────────────────────────────────────

## He settles; through his scope; he fires; and lets his breath go.
const SCOPE_AT := 1750.0
const FIRE_AT := 2850.0
const SCOPE_END := 3300.0


static func _scope(st: CineStage, ms: float, now: float) -> void:
	var u := ms - SCOPE_AT
	var age := ms - FIRE_AT
	var hold := CineAir.ease((u - 300.0) / 500.0)
	# The sight wanders with his breath, then stays on the head.
	var on := Vector2(470.0 - (minf(ms, FIRE_AT) - SCOPE_AT) * 0.030 - 25.0, 336.0)
	var off := Vector2(sin(now / 330.0) * 9.0, sin(now / 210.0) * 13.0) * (1.0 - hold) + Vector2(26, -14) * (1.0 - CineAir.ease(u / 480.0))
	var kick := CineAir.ease_out(age / 60.0) * (1.0 - CineAir.ease((age - 60.0) / 330.0)) if age > 0.0 else 0.0
	st.camera(on + off + Vector2(4.0, -46.0) * kick + Vector2(0, 40.0 * CineAir.ease((age - 60.0) / 380.0)), 1.22)
	st.far("scope")
	st.plate("scope|sky", Rect2(-60, -60, 1040, 480), func(p: Scenery.Pen) -> void:
		CineSets.sky(p, Rect2(-60, -60, 1040, 480), [Color("#0a1222"), Color("#1a2a48"), Color("#3a4058"), Color("#8a5a48")])
		Skyline.row(p, 15, -70, 1040, 402, CineSets.pal(Color("#26304a"), Color("#182036"), Color(0.62, 0.74, 1.0, 0.36), 0.04, 1), {w0 = 90.0, w1 = 170.0, h0 = 120.0, h1 = 320.0, gap = 60.0, wave = 0.012})
		p.vgrad(-60, 290, 1040, 114, Color(0.56, 0.32, 0.24, 0), Color(0.62, 0.36, 0.26, 0.8)), 0.6, 0.8)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.fire_glow(ci, Vector2(660, 390), 240, 150, now, 0.7)
		CineAir.bank(ci, Rect2(-60, 300, 1040, 130), now, 520, -18, Color(0.46, 0.34, 0.34), 0.6), 0.6)
	st.near()
	st.plate("scope|road", Rect2(-60, 396, 1040, 200), func(p: Scenery.Pen) -> void:
		CineSets.road(p, -60, 980, 400, 596, [[640, Color(1.0, 0.45, 0.16), 120.0]], 0.7, 33)
		StreetArt.litter(p, -40, 960, 412, 560, 60, 12), 1.0)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		for q: Array in [[2, 250.0, 452.0, 2.3, 0.026], [21, 640.0, 446.0, 2.2, 0.030], [9, 760.0, 458.0, 2.4, 0.028]]:
			CineCast.zombie(ci, v, q[0], "walker", float(q[1]) - u * float(q[4]), q[2], q[3], now, {facing = -1.0, dist = u * float(q[4])})
		var x := 470.0 - minf(u, FIRE_AT - SCOPE_AT) * 0.030
		var hit := ms - FIRE_AT - 40.0
		CineCast.zombie(ci, v, 7, "walker", x + 26.0 * CineAir.ease_out(hit / 460.0) if hit > 0.0 else x, 480, 2.95, now, {facing = -1.0, dist = u * 0.030} if hit < 0.0 else {facing = -1.0, state = "dead", deadAt = now - hit, way = 0})
		if hit > 0.0:
			for i in 3:
				CineCast.spurt(ci, v, Vector2(x - 21.0, 334.0), -0.5 - i * 0.5, 2.4, hit - i * 20.0, i), 1.0, 2.9)
	st.grade({ambient = 0.74, tint = Vector3(0.78, 0.86, 1.0), moon = 0.8, scatter = 0.4, vignette = 0.2, sat = 0.9})
	st.light(Vector2(640, 330), 420, 0.9 * CineAir.flick(now), FIRE)
	st.light(Vector2(420, 250), 420, 0.7, MOONLIGHT)
	# The tube round the glass, the cross, the marks.
	var g := st.hud
	var c := Vector2(450, 265)
	const R := 214.0
	for i in 72:
		var a0 := TAU * i / 72.0
		var a1 := TAU * (i + 1.25) / 72.0
		g.fill_style = Color(0.004, 0.005, 0.007)
		g.begin_path()
		for q: Vector2 in [Vector2(cos(a0), sin(a0)) * R, Vector2(cos(a0), sin(a0)) * 700.0, Vector2(cos(a1), sin(a1)) * 700.0, Vector2(cos(a1), sin(a1)) * R]:
			g.line_to(c.x + q.x, c.y + q.y)
		g.fill()
	for k in 5:
		g.stroke_style = Color(0, 0, 0, 0.62 - 0.11 * k)
		g.line_width = 7.0
		g.begin_path()
		g.arc(c.x, c.y, R - 2.0 - k * 6.0, 0, TAU)
		g.stroke()
	g.stroke_style = Color(0.01, 0.01, 0.01, 0.92)
	for q: Array in [[-R, 0.0, -58.0, 0.0, 4.0], [58.0, 0.0, R, 0.0, 4.0], [0.0, 58.0, 0.0, R, 4.0], [-58.0, 0.0, 58.0, 0.0, 1.1], [0.0, -R, 0.0, 58.0, 1.1]]:
		g.line_width = q[4]
		g.begin_path()
		g.move_to(c.x + float(q[0]), c.y + float(q[1]))
		g.line_to(c.x + float(q[2]), c.y + float(q[3]))
		g.stroke()
	g.fill_style = Color(0.01, 0.01, 0.01, 0.92)
	for k: float in [-42.0, -28.0, -14.0, 14.0, 28.0, 42.0]:
		g.fill_rect(c.x + k - 1.3, c.y - 1.3, 2.6, 2.6)
		g.fill_rect(c.x - 1.3, c.y + k - 1.3, 2.6, 2.6)


static func aiming(st: CineStage, t: float, ms: float, now: float) -> void:
	if ms >= SCOPE_AT and ms < SCOPE_END:
		_scope(st, ms, now)
		return
	st.camera(Vector2(lerpf(424, 486, CineAir.ease(t)), lerpf(270, 250, CineAir.ease(t))), lerpf(1.02, 1.16, CineAir.ease(t)))
	st.handheld(now, 0.5)
	st.far("aim")
	st.plate("aim|sky", Rect2(-40, -40, 980, 520), func(p: Scenery.Pen) -> void:
		CineSets.sky(p, Rect2(-40, -40, 980, 520), [Color("#050914"), Color("#0c1730"), Color("#223250"), Color("#5a4a56")])
		CineSets.stars(p, Rect2(-40, -40, 980, 360), 240, 31)
		CineSets.moon(p, 566, 214, 96, Color("#d4d8d2"), Color(0.42, 0.56, 0.92, 0.30)), 0.07, 0.8)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.bank(ci, Rect2(-40, 60, 980, 170), now, 700, 10, Color(0.36, 0.44, 0.64), 0.62, Scenery.CLOUDS)
		CineAir.bank(ci, Rect2(-40, 210, 980, 130), now + 6e4, 520, 15, Color(0.24, 0.28, 0.42), 0.8, Scenery.CLOUDS), 0.1)
	st.plate("aim|city", Rect2(-80, 250, 1200, 260), func(p: Scenery.Pen) -> void:
		Skyline.row(p, 61, -90, 1120, 505, CineSets.pal(Color("#1b2438"), Color("#121a2c"), Color(0.62, 0.74, 1.0, 0.36), 0.03, 1), {w0 = 40.0, w1 = 84.0, h0 = 60.0, h1 = 210.0, gap = 28.0, wave = 0.012})
		p.vgrad(-80, 400, 1200, 110, Color(0.46, 0.26, 0.20, 0), Color(0.50, 0.28, 0.20, 0.7)), 0.24, 0.9)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for i in 3:
			var x := 90.0 + i * 370.0
			CineAir.fire_glow(ci, Vector2(x, 470), 120, 70, now + i * 500, 0.5)
			Scenery.smoke(ci, Vector2(x, 450), Vector2(x + 90, 80), 28, 130, 70, now, i * 1.2, Color(0.36, 0.17, 0.09, 0.6), Color(0.13, 0.15, 0.21, 0.6))
		# Far below, the horde: hundreds of eyes that come and go.
		for i in 90:
			var ex := 500.0 + CineAir.rnd(i, 1) * 520.0 - ms * 0.006 * (0.5 + CineAir.rnd(i, 3))
			var ey := 462.0 + CineAir.rnd(i, 2) * 44.0
			var a := maxf(0.0, sin(now / 700.0 + i * 1.7)) * 0.9
			ci.draw_rect(Rect2(ex, ey, 1.7, 1.2), Color(1.0 * a, 0.20 * a, 0.10 * a, 0.0))
			ci.draw_rect(Rect2(ex + 3.4, ey, 1.7, 1.2), Color(1.0 * a, 0.20 * a, 0.10 * a, 0.0)), 0.4)
	st.near()
	# He settles behind the scope: head down, breath held, finger on it.
	var set_in := CineAir.ease((ms - 700.0) / 900.0)
	var hold := CineAir.ease((ms - 1300.0) / 400.0) if ms < SCOPE_AT else 0.0
	var br := sin(now / 780.0) * (1.0 - hold)
	var mood := "blink" if ms > 520.0 and ms < 640.0 else "aim" if set_in > 0.4 else "calm"
	# After the shot the barrel comes down again and he lifts his head.
	var after := ms - SCOPE_END
	var tilt := lerpf(0.26, 0.055, set_in) + br * 0.007 - (0.10 * (1.0 - CineAir.ease(after / 380.0)) if after > 0.0 else 0.0)
	var lk := CineCast.look("recruit", 26, "marksman", {eyewear = null, mask = null, scarf = Color("#4e4c3a"), headgear = Humanoid.boonie(Color("#565a3e")), hair = Color("#4a3220"), beard = Color("#4a3220"), beardStyle = 1, stubble = true, sleeves = "long", gloves = Color("#2c2c24"), pack = null})
	var gun := {w = "sniper", tilt = tilt, butt = Vector2(1.8, -2.6 + br * 0.3)}
	var o := {lean = lerpf(0.10, 0.24, set_in), turn = lerpf(-0.02, 0.17, set_in) - (0.16 * CineAir.ease((after - 250.0) / 300.0) if after > 0.0 else 0.0), mood = mood, breath = br, gun = gun}
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineCast.puppet(ci, CineCast.at(v, 318, 448, 5.0), lk, o)
		ci.draw_set_transform_matrix(v), 1.0, 5.0)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		var man := CineCast.at(Transform2D.IDENTITY, 318, 448, 5.0)
		var muzzle := CineCast.gun_point(man, o, Weapons.wpt("sniper", "muzzle"))
		var glass := CineCast.gun_point(man, o, Weapons.wpt("sniper", "glass"))
		# Breath in the cold; none once he holds it.
		for i in 4:
			var s := fposmod(now / 2450.0 + i * 0.09, 1.0)
			var a := 0.28 * minf(1.0, s * 9.0) * pow(1.0 - s, 2.0) * (1.0 - hold)
			var r := 7.0 + 40.0 * s
			ci.draw_texture_rect(Scenery.soft(), Rect2(424 + 62 * s + i * 5 - r, 262 - 20 * s - r * 0.7, r * 2, r * 1.4), false, Color(0.75 * a, 0.85 * a, a, a * 0.7))
		if after > 0.0:
			for i in 5:
				var s := fposmod(after / 1300.0 + i * 0.2, 1.0)
				var r := 5.0 + 20.0 * s
				var a := 0.22 * (1.0 - s) * minf(1.0, s * 6.0)
				ci.draw_texture_rect(Scenery.soft(), Rect2(muzzle.x + 14 * s - r, muzzle.y - 70 * s - r, r * 2, r * 2), false, Color(a, a, a, a * 0.6))
		# The moon in the glass of the scope.
		var gl := 0.4 + 0.6 * maxf(0.0, sin(now / 640.0))
		Scenery.light(ci, glass, 26 * gl, 5, Color(0.8, 0.9, 1.0, 0.7 * set_in * gl))
		Scenery.light(ci, glass, 6, 20 * gl, Color(0.8, 0.9, 1.0, 0.7 * set_in * gl)))
	st.plate("aim|wall", Rect2(-80, 384, 1100, 190), func(p: Scenery.Pen) -> void:
		p.surf(Scenery.CONCRETE, -80, 456, 1100, 130, Color("#57544d"))
		p.rect(-80, 454, 1100, 3, Color(0.72, 0.80, 1.0, 0.55))
		p.vgrad(-80, 470, 1100, 100, Color(0, 0, 0, 0), Color(0, 0, 0, 0.75))
		var r := Skyline.rng(4)
		for row in 2:
			var x := -90.0 + row * 34
			while x < 1010:
				if row == 0 or absf(x - 560) > 90:
					Base.bag(p, x, 452 - row * 25, 38, r.randf())
				x += 68.0
		StreetArt.wire(p, 620, 1010, 418, 15)
		for x: float in [640.0, 820.0, 990.0]:
			p.line(x, 456, x + 4, 392, 4.0, INK)
			p.line(x, 456, x + 4, 392, 2.2, Color("#5c6068")), 1.08, 1.2)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.bank(ci, Rect2(-20, 400, 940, 110), now, 640, 16, Color(0.42, 0.48, 0.62), 0.30)
		CineAir.ash(ci, now, 50, Color(0.70, 0.76, 0.90), 0.45, 22.0), 0.0)
	st.grade({ambient = 0.50, tint = Vector3(0.70, 0.80, 1.0), moon = 1.0, scatter = 0.34, vignette = 0.6, bloom = 0.55, threshold = 0.72})
	st.light(Vector2(640, 190), 480, 1.0, MOONLIGHT)
	st.light(Vector2(140, 480), 380, 0.55 * CineAir.flick(now), FIRE)


# ── 5.2 Fort Omega ─────────────────────────────────────────────────

const WALL_X := float(World.WX)
## They hold until the dead are in the open.
const OPEN_FIRE := 1500.0
const TEAM := [
	{x = WALL_X + 60.0, w = "rifle", lane = 0}, {x = WALL_X + 180.0, w = "shotgun", lane = 0}, {x = WALL_X + 310.0, w = "rifle", lane = 0},
	{x = WALL_X + 110.0, w = "rifle", lane = 1}, {x = WALL_X + 260.0, w = "sniper", lane = 1}, {x = WALL_X + 160.0, w = "sniper", lane = 2},
	{x = WALL_X + 40.0, w = "rifle", lane = 2},
]


static func fort_fight() -> CineFight:
	return CineFight.plan("fort", func() -> CineFight:
		var F := CineFight.new()
		F.level = 0.42
		F.reach = 790.0
		for i in TEAM.size():
			var d: Dictionary = TEAM[i]
			F.gun({x = d["x"], y = World.lane_y(d["lane"]), sc = World.lane_sc(d["lane"]), w = d["w"], name = "R%d" % i, who = {id = i + 3},
				burst = [120.0, 3, 900.0 + i * 70.0] if d["w"] == "rifle" else [1700.0 + i * 90.0, 1, 0.0], from = OPEN_FIRE, to = 6900.0})
		for i in CineAir.few(34):
			var lane := i % 3
			var fast := i % 6 == 5
			var tank := i == 10
			F.foe({id = CineCast.crowd(i + int(i / 15.0)), type = "tank" if tank else "runner" if fast else "walker", x = 730.0 + i * 13.0 + 30.0 * CineAir.rnd(i, 1), y = World.lane_y(lane) + (8.0 if lane == 2 else 0.0), sc = World.lane_sc(lane),
				v = 0.024 if tank else 0.085 if fast else 0.027 + 0.014 * CineAir.rnd(i, 3), at = 1900.0 + i * 60.0 if fast else 0.0})
		return F.solve())


static func fort(st: CineStage, t: float, ms: float, now: float) -> void:
	st.camera(Vector2(lerpf(386, 450, CineAir.ease(t * 1.3)), lerpf(300, 262, CineAir.ease(t * 1.3))), lerpf(1.24, 1.02, CineAir.ease(t * 1.3)))
	st.handheld(now, 0.8)
	st.siege("fort", now, 1.0)
	var lights := Lighting.siege_lights({cameraX = 0.0, baseHp = 200.0, baseMaxHp = 200.0, soldiers = [], turrets = [], humans = [], bullets = [], effects = []}, now)
	var F := fort_fight()
	st.act(func(ci: CanvasItem, v: Transform2D) -> void: CineFight.play(ci, v, F.cast(ms, now)))
	st.grade({ambient = lights["ambient"], tint = lights["tint"], scatter = 0.32, vignette = 0.52, moon = 1.0})
	for l: Array in lights["lights"]:
		st.light(Vector2(l[0], l[1]), l[2], l[3], l[4])
	for c: Array in lights["cones"]:
		st.cone(Vector2(c[0], c[1]), c[2], c[3], c[4], c[5], c[6])
	F.lights(st, ms, 0.95, 170.0)
	# The searchlight of the tower over the killing ground.
	var a := 0.30 + 0.22 * sin(now / 1500.0)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.beam(ci, Vector2(WALL_X - 10, World.GY - 222), a, 0.10, 720, Color(1.0, 0.96, 0.80, 0.34), 5.0)
		CineAir.embers(ci, Rect2(-20, 60, 940, 420), now, 26, 1.0, 0.8))
	st.cone(Vector2(WALL_X - 10, World.GY - 222), a, 0.13, 760, 0.85, Lighting.FLOOD)
	# Behind the title the sky goes darker.
	var k := CineAir.ease((ms - 300.0) / 900.0)
	var g := st.hud
	var sh := g.linear_gradient(0.0, 0.0, 0.0, 330.0)
	sh.add_stop(0.0, Color(0, 0, 0, 0.62 * k))
	sh.add_stop(0.7, Color(0, 0, 0, 0.50 * k))
	sh.add_stop(1.0, Color(0, 0, 0, 0.0))
	g.fill_style = sh
	g.fill_rect(0.0, 0.0, World.CW, 330.0)
