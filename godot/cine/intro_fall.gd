class_name CineIntroFall
## Shots 6-10 of the intro: a policeman firing beside his car, the
## containment line, the line breaking, the last soldier in the street,
## the street afterwards. Every shot that is heard is fired: the times
## are those of CineIntro.schedule_intro_audio, from the shot's start.

const FIRE := Lighting.FIRE
const FLASH := Lighting.MUZZLE
const RED := Vector3(1.0, 0.16, 0.10)
const BLUE := Vector3(0.22, 0.42, 1.0)


## ms of the last of `times` that has passed, or -1e9.
static func last_of(times: Array, ms: float) -> float:
	var o := -1e9
	for q: float in times:
		if ms >= q:
			o = q
	return o


## The light of a muzzle flash `age` ms old.
static func flash_k(age: float) -> float:
	return clampf(1.0 - age / 95.0, 0.0, 1.0) if age >= 0.0 else 0.0


## A round's streak on its way.
static func tracer(ci: CanvasItem, v: Transform2D, from: Vector2, to: Vector2, age: float, col: Color = Color(1.0, 0.86, 0.5)) -> void:
	var d := (to - from).length()
	var a := age * 6.5
	if age < 0.0 or a > d + 90.0:
		return
	var u := (to - from) / d
	ci.draw_set_transform_matrix(v)
	var p0 := from + u * clampf(a - 90.0, 0.0, d)
	var p1 := from + u * clampf(a, 0.0, d)
	ci.draw_line(p0, p1, Color(col, 0.35), 3.4)
	ci.draw_line(p0.lerp(p1, 0.4), p1, col, 1.3)


## Night behind the police: dark towers, two of them burning.
static func _night_sky(p: Scenery.Pen, base: float) -> void:
	CineSets.sky(p, Rect2(-40, -30, 980, base + 40), [Color("#05070d"), Color("#0d1424"), Color("#25223a"), Color("#6a3430")])
	for i in 4:
		p.glow(120 + i * 230, base, 200, 110, Color(1.0, 0.36, 0.12, 0.24))


static func _dark_city(st: CineStage, key: String, base: float, now: float, fires: Array, scroll: float, smoke: float) -> void:
	st.far(key)
	st.plate(key + "|sky", Rect2(-40, -30, 980, base + 40), func(p: Scenery.Pen) -> void: _night_sky(p, base), 0.06, 0.6)
	st.plate(key + "|far", Rect2(-80, base - 240, 1300, 242), func(p: Scenery.Pen) -> void:
		CineSets.living_row(p, 31, -90, 1220, base, CineSets.pal(Color("#2c3350"), Color("#1f2540"), Color(0.6, 0.6, 0.9, 0.16), 0.10, 0), 28, 66, 90, 232, 10)
		p.vgrad(-80, base - 140, 1300, 142, Color(0.44, 0.24, 0.22, 0), Color(0.46, 0.25, 0.22, 0.62)), 0.18, 0.8, Vector2(-scroll * 0.18, 0))
	CineSets.smoke_sky(st, now, base, smoke)
	CineSets.roof_fires(st, now, base, fires, scroll)
	st.plate(key + "|near", Rect2(-80, base - 230, 1500, 232), func(p: Scenery.Pen) -> void:
		CineSets.burning_row(p, 74, -90, 1420, base, Color("#241f28"), 80, 200)
		p.vgrad(-80, base - 90, 1500, 92, Color(0.24, 0.14, 0.16, 0), Color(0.26, 0.15, 0.16, 0.6)), 0.45, 0.9, Vector2(-scroll * 0.45, 0))
	st.near()


# ── 3.1 The policeman ──────────────────────────────────────────────

const COP_SHOTS := [200.0, 500.0, 800.0, 1100.0, 1400.0, 1700.0, 2000.0, 2400.0]


static func cop(st: CineStage, t: float, ms: float, now: float) -> void:
	var shot := last_of(COP_SHOTS, ms)
	var age := ms - shot
	st.camera(Vector2(lerpf(430, 468, CineAir.ease(t)), lerpf(272, 264, t)), lerpf(1.02, 1.14, t))
	st.handheld(now, 1.7)
	st.jolt(age, 3.4, 170.0)
	_dark_city(st, "cop", 396, now, [[250, 120, 40], [640, 140, 44], [1010, 120, 40]], 90, 0.7)
	st.plate("cop|street", Rect2(-60, 230, 1040, 340), func(p: Scenery.Pen) -> void:
		CineSets.road(p, -60, 980, 398, 570, [[230, Color(1.0, 0.24, 0.2), 110.0], [420, Color(0.3, 0.45, 1.0), 110.0], [830, Color(1.0, 0.45, 0.16), 90.0]], 1.0, 51)
		StreetArt.litter(p, -40, 960, 412, 540, 60, 7)
		StreetArt.lamp(p, 726, 396, 146, 1.0, false), 1.0)
	var s := CineVehicles.strobe_state(now)
	var man := CineCast.who("0451", {id = 5, police = true, weapon = "pistol", state = "shoot" if age < 260.0 else "idle", shootAt = now - age if age < 1e6 else 0.0})
	if ms > 2620.0:
		# Dry: he drops the magazine and looks at what is coming.
		man.merge({state = "reload", reloadStart = now - (ms - 2620.0)}, true)
	var mz := CineCast.muzzle(man, 330, 512, 4.3, now)
	# What he is firing at: shapes in the smoke, closer every second.
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		for i in CineAir.few(11):
			var x := 640.0 + fposmod(i * 53.0, 330.0) - ms * (0.018 + 0.006 * (i % 3))
			CineCast.zombie(ci, v, CineCast.crowd(60 + i), "walker", x, 412 + fposmod(i * 17.0, 30.0), 1.35, now, {walkPhase = (60 + i) * 0.7, facing = -1.0}), 0.85, 1.4)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.bank(ci, Rect2(-60, 300, 1100, 130), now, 520, -26, Color(0.36, 0.24, 0.26), 0.62)
		if Gfx.level > Gfx.LOW:
			CineAir.bank(ci, Rect2(420, 250, 620, 190), now + 4e4, 400, -20, Color(0.42, 0.26, 0.24), 0.5, Scenery.CLOUDS)
		# Fire far down the road, the shapes stand out against it.
		CineAir.fire_glow(ci, Vector2(850, 380), 260, 130, now, 0.42), 0.85)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.police(ci, v, 214, 446, 2.35, 1.0, now, false)
		CineCast.soldier(ci, v, man, 330, 512, 4.3, now)
		tracer(ci, v, mz, Vector2(980, mz.y + 14), age - 12.0), 1.0, 4.3)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		# Brass on the asphalt.
		ci.draw_set_transform_matrix(v)
		for i in COP_SHOTS.size():
			if ms > float(COP_SHOTS[i]) + 620.0:
				ci.draw_rect(Rect2(250.0 + CineAir.rnd(i, 1) * 90.0, 506.0 + CineAir.rnd(i, 2) * 20.0, 8, 2.6), Color("#c9a044")))
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.rain(ci, now, 80, 0.22, Color(0.74, 0.78, 1.0), 0.22, 0.35)
		CineAir.rain(ci, now + 5e3, 30, 0.26, Color(0.80, 0.86, 1.0), 0.24, 1.0)
		CineAir.embers(ci, Rect2(300, 30, 640, 500), now, 26, -1.0, 0.8), 0.0)
	st.grade({ambient = 0.40, tint = Vector3(0.70, 0.76, 1.0), moon = 0.4, scatter = 0.46, vignette = 0.62, bloom = 0.8, sat = 1.02})
	st.light(Vector2(190, 320), 460, 1.7 * s.x, RED)
	st.light(Vector2(236, 320), 460, 1.7 * s.y, BLUE)
	st.light(mz + Vector2(24, 0), 420, 2.0 * flash_k(age), FLASH)
	st.light(Vector2(850, 370), 420, 0.9 * CineAir.flick(now), FIRE, 0.85)
	st.cone(Vector2(392, 398), 0.06, 0.16, 620, 0.9, Lighting.FLOOD)


# ── 3.2 The line ───────────────────────────────────────────────────

const LINE_SHOTS := [200.0, 600.0, 1000.0, 1400.0, 1800.0, 2200.0, 2600.0, 3000.0, 3400.0, 3800.0]
const OFFICERS := [
	{x = 236.0, y = 414.0, w = "pistol", swat = false, id = 5}, {x = 410.0, y = 412.0, w = "shotgun", swat = true, id = 2},
	{x = 150.0, y = 462.0, w = "rifle", swat = true, id = 7}, {x = 330.0, y = 470.0, w = "pistol", swat = false, id = 9},
	{x = 452.0, y = 476.0, w = "rifle", swat = true, id = 4}, {x = 546.0, y = 438.0, w = "shotgun", swat = false, id = 11},
]


static func line(st: CineStage, t: float, ms: float, now: float) -> void:
	st.camera(Vector2(lerpf(392, 508, CineAir.ease(t)), 272), lerpf(1.18, 1.08, t))
	st.handheld(now, 1.5)
	_dark_city(st, "line", 380, now, [[330, 120, 40], [560, 130, 40], [800, 150, 46], [1090, 110, 40]], 330, 0.7)
	st.plate("line|street", Rect2(-60, 220, 1140, 350), func(p: Scenery.Pen) -> void:
		var refl := []
		for i in 3:
			refl.append([170 + i * 190, Color(1.0, 0.24, 0.2) if i % 2 else Color(0.3, 0.45, 1.0), 90.0])
		refl.append([880, Color(1.0, 0.45, 0.16), 120.0])
		CineSets.road(p, -60, 1080, 382, 570, refl, 1.0, 63)
		StreetArt.litter(p, -40, 1060, 398, 540, 90, 17)
		for x: float in [30.0, 960.0]:
			StreetArt.lamp(p, x, 380, 138, 1.0, false)
		for x: float in [470.0, 548.0, 626.0]:
			StreetArt.barrier(p, x, 396, 52, 1.1, int(x))
		StreetArt.wreck(p, 900, 388, 1.05, 12, 0, true)
		for i in 6:
			StreetArt.blood(p, 560 + i * 70, 430 + (i * 43) % 70, 30, 80 + i), 1.0)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.fire_glow(ci, Vector2(900, 350), 190, 120, now, 0.55)
		CineAir.fire_row(ci, 866, 934, 366, 82, now, 3.0, 4)
		CineAir.smoke(ci, Vector2(900, 340), Vector2(1000, -40), 50, 190, 100, now, 1.0, Color(0.44, 0.18, 0.08, 0.8), Color(0.08, 0.06, 0.08, 0.8))
		CineAir.bank(ci, Rect2(-60, 300, 1160, 110), now, 560, -22, Color(0.36, 0.26, 0.30), 0.5))
	var n := LINE_SHOTS.size()
	# Who fires which of the shots heard; everybody also fires unheard.
	var guns: Array = []
	for i in OFFICERS.size():
		var o: Dictionary = OFFICERS[i]
		var base := CineCast.last_shot(now, 420.0 if o["w"] == "pistol" else 170.0 if o["w"] == "rifle" else 900.0, 3 if o["w"] == "rifle" else 1, 520.0 if o["w"] == "rifle" else 60.0, i * 0.37)
		var mine := last_of(LINE_SHOTS.filter(func(q: float) -> bool: return LINE_SHOTS.find(q) % OFFICERS.size() == i), ms)
		if ms - mine < now - base:
			base = now - (ms - mine)
		guns.append(base)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		# People still getting out behind the cars.
		for i in 5:
			CineCast.runner(ci, v, People.look_of("civilian", [3, 5, 13, 24, 36][i]), 330.0 + i * 74.0 - ms * (0.105 + 0.02 * (i % 2)), 398.0, 0.94, -1.0, ms / 520.0 + i * 0.3)
		CineVehicles.police(ci, v, 196, 428, 1.12, 1.0, now)
		CineVehicles.police(ci, v, 392, 432, 1.12, 1.0, now + 250.0)
		var all: Array = []
		for i in OFFICERS.size():
			all.append([float(OFFICERS[i]["y"]), 0, i])
		for i in CineAir.few(17):
			all.append([406.0 + fposmod(i * 29.0, 92.0), 1, i])
		all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for q: Array in all:
			var y: float = q[0]
			var i: int = q[2]
			var sc := lerpf(0.98, 1.36, (y - 406.0) / 92.0)
			if q[1] == 0:
				var o: Dictionary = OFFICERS[i]
				var s := CineCast.who("off", {id = o["id"], police = true, swat = o["swat"], weapon = o["w"], state = "shoot" if now - float(guns[i]) < 230.0 else "idle", shootAt = guns[i]})
				# One of them is reached before the end.
				if i == 5 and ms > 2900.0:
					s.merge({state = "dead", deadAt = now - (ms - 2900.0)}, true)
				CineCast.soldier(ci, v, s, o["x"], y, sc, now)
				if s["state"] != "dead":
					var m := CineCast.muzzle(s, o["x"], y, sc, now)
					tracer(ci, v, m, m + Vector2(420, 6.0 - i * 3.0), now - float(guns[i]))
			else:
				var x := 660.0 + CineAir.rnd(i, 1) * 430.0 - ms * (0.030 if i % 4 else 0.062)
				var dies := 500.0 + i * 330.0
				if i % 3 == 1 and ms > dies:
					CineCast.zombie(ci, v, CineCast.crowd(40 + i), "walker", x + (ms - dies) * 0.030, y, sc, now, {walkPhase = (40 + i) * 0.7, state = "dead", deadAt = now - (ms - dies), facing = -1.0})
				else:
					CineCast.zombie(ci, v, CineCast.crowd(40 + i), "runner" if i % 4 == 0 else "walker", maxf(x, 566.0 + i * 3.0), y, sc, now, {walkPhase = (40 + i) * 0.7, facing = -1.0, state = "attack" if x < 566.0 + i * 3.0 else "walk"})
		CineVehicles.police(ci, v, 66, 500, 1.5, 1.0, now + 420.0), 1.0)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 7, 1100, -140, 505, 570, 90, 5200, Color(0.15, 0.10, 0.12, 0.55)), 1.3)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.rain(ci, now, 80, 0.22, Color(0.74, 0.78, 1.0), 0.20, 0.35)
		CineAir.embers(ci, Rect2(380, 30, 560, 500), now, 36, -1.2, 0.9), 0.0)
	st.grade({ambient = 0.46, tint = Vector3(0.74, 0.76, 1.0), moon = 0.3, scatter = 0.46, vignette = 0.58, bloom = 0.8})
	for q: Array in [[196.0, 372.0, 0.0], [392.0, 376.0, 250.0], [66.0, 424.0, 420.0]]:
		var s2 := CineVehicles.strobe_state(now + float(q[2]))
		st.light(Vector2(float(q[0]) - 12, q[1]), 260, 1.3 * s2.x, RED)
		st.light(Vector2(float(q[0]) + 12, q[1]), 260, 1.3 * s2.y, BLUE)
	for i in OFFICERS.size():
		var o: Dictionary = OFFICERS[i]
		if i != 5 or ms < 2900.0:
			st.light(Vector2(float(o["x"]) + 50, float(o["y"]) - 50), 200, 1.2 * flash_k(now - float(guns[i])), FLASH)
	st.light(Vector2(900, 350), 380, 1.15 * CineAir.flick(now), FIRE)
	st.jolt(ms - last_of(LINE_SHOTS, ms), 1.6, 160.0)


# ── 3.3 0451 ───────────────────────────────────────────────────────

const DRAG_SHOTS := [200.0, 600.0, 1000.0, 1400.0, 1800.0, 2200.0, 2600.0]


static func dragged(st: CineStage, t: float, ms: float, now: float) -> void:
	var age := ms - last_of(DRAG_SHOTS, ms)
	st.camera(Vector2(456, lerpf(284, 306, CineAir.ease(t))), lerpf(1.06, 1.24, CineAir.ease(t)), lerpf(0.0, -0.035, t))
	st.handheld(now, 2.4)
	st.jolt(age, 4.0, 170.0)
	_dark_city(st, "drag", 378, now, [[420, 120, 40], [700, 140, 40], [980, 120, 44], [1160, 150, 40]], 520, 0.8)
	st.plate("drag|street", Rect2(-60, 360, 1040, 210), func(p: Scenery.Pen) -> void:
		CineSets.road(p, -60, 980, 380, 570, [[170, Color(0.9, 0.86, 0.7), 150.0], [760, Color(1.0, 0.45, 0.16), 110.0]], 1.0, 71)
		StreetArt.blood(p, 470, 500, 120, 5)
		StreetArt.blood(p, 380, 516, 80, 6)
		StreetArt.litter(p, -40, 960, 400, 540, 70, 27), 1.0)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.police(ci, v, 142, 430, 2.1, 1.0, now, false)
		for i in 5:
			CineCast.zombie(ci, v, CineCast.crowd(70 + i), "walker", 700.0 + i * 62.0 - ms * 0.020, 420 + (i * 13) % 26, 1.6, now, {walkPhase = (70 + i) * 0.7, facing = -1.0}), 0.86, 2.0)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		# His own headlights behind them, through the smoke.
		if Gfx.level > Gfx.LOW:
			CineAir.bank(ci, Rect2(-60, 280, 1100, 150), now, 480, 20, Color(0.42, 0.34, 0.32), 0.6)
		CineAir.beam(ci, Vector2(292, 384), 0.02, 0.17, 760, Color(1.0, 0.92, 0.72, 0.50), 12.0)
		Scenery.light(ci, Vector2(292, 384), 64, 44, Color(1.0, 0.94, 0.78, 0.95)), 0.86)
	var lk := People.look_of("police", Humanoid.hash_of("0451|5"))
	# Pulled down between two of them, firing at the sky.
	var pull := CineAir.ease(t)
	var hx := 446.0 + sin(now / 170.0) * 5.0 - 18.0 * pull
	var hy := 482.0 + 14.0 * pull + sin(now / 120.0) * 3.0
	var kick := maxf(0.0, 1.0 - age / 160.0)
	var aim := -1.15 - 0.5 * pull + 0.20 * sin(now / 210.0)
	var o := {lean = -0.34 - 0.36 * pull + 0.04 * sin(now / 95.0), turn = -0.22 + 0.10 * sin(now / 160.0), mood = "shout" if age > 120.0 else "shut", legs = "kick" if fposmod(now, 620.0) < 310.0 else "sprawl", breath = sin(now / 120.0),
		near = Vector2(cos(aim), sin(aim)) * (19.0 - 2.5 * kick), near_ang = aim - 0.10 * kick, near_hand = "wrap",
		far = Vector2(11.0 + 3.0 * sin(now / 130.0), 6.0), far_hand = "open",
		held = func(ci: CanvasItem, h: Transform2D) -> void:
			var g := h * Transform2D(0.0, -Weapons.wpt("pistol", "grip"))
			LivePaint.blit(ci, People.gun_frame("pistol"), g)
			LivePaint.blit(ci, People.gun_part_frame("pistol"), g * Transform2D(0.0, Vector2(-Weapons.action("pistol", age) * float(Weapons.TRAVEL["pistol"]), 0.0)))
			if age < 90.0:
				var m := Weapons.wpt("pistol", "muzzle")
				ci.draw_set_transform_matrix(g)
				Fx.muzzle_flash(ci, m.x, m.y, 14.0, 1.0 - age / 90.0, "pistol", floorf(now - age))}
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		var z1 := now * 0.8
		CineCast.zombie(ci, v, 2, "walker", hx - 176.0 + 26.0 * pull, 500, 3.8, z1, {state = "attack", facing = 1.0, rot = 0.10})
		CineCast.puppet(ci, CineCast.at(v, hx, hy, 4.2), lk, o)
		CineCast.zombie(ci, v, 14, "walker", hx + 214.0 - 34.0 * pull, 516, 4.0, z1 + 500.0, {state = "attack", facing = -1.0, rot = -0.24})
		for i in 5:
			CineCast.spurt(ci, v, Vector2(hx - 34 + 12 * CineAir.rnd(i, 1), hy - 76), -2.4 + 1.2 * CineAir.rnd(i, 3), 1.5 + CineAir.rnd(i, 4), fposmod(ms - 700.0 - i * 210.0, 1050.0) if ms > 700.0 + i * 210.0 else -1.0, i), 1.0, 4.2)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 7, -160, 1060, 520, 580, 100, 4600, Color(0.16, 0.12, 0.12, 0.6)), 1.3)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.rain(ci, now, 90, 0.2, Color(0.80, 0.80, 0.95), 0.24, 0.5), 0.0)
	var s := CineVehicles.strobe_state(now)
	st.grade({ambient = 0.34, tint = Vector3(0.78, 0.76, 0.98), moon = 0.2, scatter = 0.55, vignette = 0.72, bloom = 0.9})
	st.light(Vector2(300, 370), 560, 1.25, Lighting.FLOOD)
	st.light(Vector2(130, 330), 420, 1.0 * s.x, RED)
	st.light(Vector2(170, 330), 420, 1.0 * s.y, BLUE)
	st.light(Vector2(hx + 40, hy - 190), 420, 2.0 * flash_k(age), FLASH)
	st.light(Vector2(820, 340), 380, 0.9 * CineAir.flick(now), FIRE)
	CineTitles.black(st.hud, 0.55 * CineAir.ease((ms - 2350.0) / 650.0), Color("#1a0403"))


# ── 4.1 The last one in the street ─────────────────────────────────

const LAST_SHOTS := [200.0, 500.0, 800.0, 1100.0, 1400.0, 1700.0, 2000.0, 2300.0, 2600.0, 2900.0]


static func defender(st: CineStage, t: float, ms: float, now: float) -> void:
	var age := ms - last_of(LAST_SHOTS, ms)
	st.camera(Vector2(lerpf(478, 428, CineAir.ease(t)), 264), lerpf(1.16, 1.04, t))
	st.handheld(now, 1.8)
	st.jolt(age, 3.0, 150.0)
	CineSets.burning_city(st, "last", 394, now, [[300, 130, 44], [560, 150, 44], [820, 120, 44], [1100, 150, 40]], 430, 1.0)
	st.plate("last|street", Rect2(-60, 230, 1040, 340), func(p: Scenery.Pen) -> void:
		CineSets.road(p, -60, 980, 396, 570, [[170, Color(1.0, 0.45, 0.16), 130.0], [520, Color(1.0, 0.36, 0.12), 80.0], [820, Color(1.0, 0.45, 0.16), 120.0]], 0.9, 81, Color("#362d2f"))
		StreetArt.litter(p, -40, 960, 412, 540, 200, 31)
		StreetArt.rubble(p, 560, 404, 1.5, 7)
		StreetArt.rubble(p, 20, 406, 1.4, 8)
		StreetArt.bags(p, 640, 430, 1.4, 4, 4)
		StreetArt.crater(p, 700, 470, 60, 3), 1.0)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.humvee(ci, v, 168, 424, 1.75, 1.0, Vector2(2.0, -0.02))
		for i in CineAir.few(13):
			var x := 640.0 + fposmod(i * 47.0, 360.0) - ms * (0.022 + 0.008 * (i % 3))
			CineCast.zombie(ci, v, CineCast.crowd(80 + i), "tank" if i == 6 else "walker", x, 414 + fposmod(i * 19.0, 34.0), 1.5, now, {walkPhase = (80 + i) * 0.7, facing = -1.0}), 0.86, 1.8)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		if Gfx.level > Gfx.LOW:
			CineAir.fire_glow(ci, Vector2(150, 330), 300, 190, now, 0.6)
		CineAir.fire_row(ci, 70, 250, 348, 150, now, 1.0, 6)
		CineAir.smoke(ci, Vector2(160, 300), Vector2(260, -80), 90, 280, 120, now, 1.0, Color(0.50, 0.20, 0.08, 0.85), Color(0.07, 0.05, 0.06, 0.9))
		if Gfx.level > Gfx.LOW:
			CineAir.bank(ci, Rect2(420, 290, 640, 140), now, 420, -30, Color(0.60, 0.28, 0.16), 0.62), 0.86)
	# He gives ground a step at a time.
	var x0 := 386.0 - 30.0 * t
	var man := CineCast.who("Last", {id = 7, weapon = "rifle", state = "shoot" if age < 230.0 else "idle", shootAt = now - age if age < 1e6 else 0.0})
	var mz := CineCast.muzzle(man, x0, 514, 3.9, now)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineCast.soldier(ci, v, CineCast.who("Mate", {id = 12, state = "dead", facing = 1.0, weapon = "rifle"}), 240, 476, 2.4, now)
		CineCast.zombie(ci, v, 9, "walker", 640, 500, 2.8, now, {state = "dead", facing = -1.0})
		CineCast.soldier(ci, v, man, x0, 514, 3.9, now)
		tracer(ci, v, mz, Vector2(990, mz.y + 22), age - 10.0), 1.0, 3.9)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 8, 1080, -160, 510, 575, 95, 4800, Color(0.20, 0.10, 0.08, 0.55)), 1.3)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.embers(ci, Rect2(-20, 20, 940, 530), now, 90, 1.4, 1.0), 0.0)
	st.grade({ambient = 0.44, tint = Vector3(1.0, 0.72, 0.66), moon = 0.0, scatter = 0.55, vignette = 0.62, bloom = 0.8, sat = 1.02})
	st.light(Vector2(150, 320), 560, 1.6 * CineAir.flick(now), FIRE)
	st.light(mz + Vector2(24, 0), 440, 1.9 * flash_k(age), FLASH)
	st.light(Vector2(840, 320), 420, 0.9 * CineAir.flick(now, 3.0), FIRE)


# ── 4.2 Afterwards ─────────────────────────────────────────────────

static func dead(st: CineStage, t: float, ms: float, now: float) -> void:
	st.camera(Vector2(lerpf(420, 470, t), 272), lerpf(1.16, 1.04, CineAir.ease(t)))
	st.handheld(now, 0.5)
	st.far("dead")
	st.plate("dead|sky", Rect2(-40, -30, 980, 440), func(p: Scenery.Pen) -> void:
		CineSets.sky(p, Rect2(-40, -30, 980, 440), [Color("#1c1a22"), Color("#4a3336"), Color("#a86046"), Color("#f0ae74")])
		p.glow(690, 396, 330, 180, Color(1.0, 0.62, 0.32, 0.55))
		p.circ(712, 318, 26, Color(1.0, 0.80, 0.56))
		p.glow(712, 318, 110, 96, Color(1.0, 0.66, 0.36, 0.6)), 0.05, 0.6)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.bank(ci, Rect2(-40, -20, 980, 260), now, 820, 6, Color(0.26, 0.17, 0.17), 0.8, Scenery.CLOUDS)
		if Gfx.level > Gfx.LOW:
			CineAir.bank(ci, Rect2(-40, 150, 980, 150), now + 5e4, 560, 10, Color(0.62, 0.34, 0.24), 0.5, Scenery.CLOUDS), 0.08)
	st.plate("dead|far", Rect2(-80, 140, 1300, 246), func(p: Scenery.Pen) -> void:
		Skyline.row(p, 47, -90, 1220, 384, CineSets.pal(Color("#8a5648"), Color("#744438"), Color(1.0, 0.74, 0.52, 0.35), 0.0, 0), {w0 = 28.0, w1 = 62.0, h0 = 60.0, h1 = 210.0, gap = 34.0, wave = 0.013}, [[620, 800]])
		Skyline.crane(p, 560, 384, 210, 80, Color("#744438"), Color(1.0, 0.74, 0.52, 0.4))
		p.vgrad(-80, 250, 1300, 136, Color(0.94, 0.62, 0.42, 0), Color(0.96, 0.64, 0.44, 0.75)), 0.16, 0.8)
	st.plate("dead|near", Rect2(-80, 150, 1400, 236), func(p: Scenery.Pen) -> void:
		Skyline.row(p, 91, -90, 1320, 384, CineSets.pal(Color("#2c2426"), Color("#1a1518"), Color(1.0, 0.62, 0.40, 0.42), 0.0, 2), {w0 = 60.0, w1 = 120.0, h0 = 70.0, h1 = 200.0, gap = 60.0, wave = 0.011}, [[640, 800]])
		p.vgrad(-80, 290, 1400, 96, Color(0.40, 0.24, 0.20, 0), Color(0.44, 0.26, 0.21, 0.6)), 0.45, 0.9)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for i in (4 if Gfx.level > Gfx.LOW else 2):
			Scenery.smoke(ci, Vector2(90 + i * 250, 340), Vector2(170 + i * 250, -20), 26, 130, 90, now, i * 1.1, Color(0.18, 0.12, 0.12, 0.7), Color(0.16, 0.12, 0.13, 0.75)), 0.45)
	st.near()
	st.plate("dead|street", Rect2(-60, 210, 1040, 360), func(p: Scenery.Pen) -> void:
		CineSets.road(p, -60, 980, 386, 570, [[690, Color(1.0, 0.62, 0.36), 130.0]], 0.9, 91, Color("#3a3236"))
		StreetArt.litter(p, -40, 960, 400, 540, 260, 41)
		StreetArt.lamp(p, 130, 384, 140, 1.0, false, 0.12)
		StreetArt.lamp(p, 830, 384, 140, 1.0, false)
		StreetArt.wreck(p, 300, 392, 1.15, 5, 1, true)
		StreetArt.wreck(p, 520, 390, 1.1, 6, 0, false)
		StreetArt.barrier(p, 420, 398, 50, 1.1, 5)
		for i in 7:
			StreetArt.blood(p, 90 + i * 128, 416 + (i * 41) % 84, 44, 90 + i), 1.0)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.police(ci, v, 786, 420, 1.35, -1.0, -1.0)
		var bodies := [[0, 120, 414, 1.1], [1, 236, 430, 1.2], [2, 372, 422, 1.15], [1, 470, 446, 1.3], [0, 610, 428, 1.2], [3, 700, 452, 1.35], [1, 846, 470, 1.45], [2, 300, 480, 1.5], [0, 560, 496, 1.6], [3, 120, 492, 1.55]]
		for i in bodies.size():
			var b: Array = bodies[i]
			var f := 1.0 if i % 2 else -1.0
			match b[0]:
				0: CineCast.soldier(ci, v, CineCast.who("c", {id = [3, 24, 8, 31][i % 4], civilian = true, unarmed = true, state = "dead", facing = f}), b[1], b[2], b[3], now)
				1: CineCast.soldier(ci, v, CineCast.who("off", {id = 5 + i, police = true, weapon = "pistol", state = "dead", facing = f}), b[1], b[2], b[3], now)
				2: CineCast.soldier(ci, v, CineCast.who("s", {id = 7 + i, weapon = "rifle", state = "dead", facing = f}), b[1], b[2], b[3], now)
				_: CineCast.zombie(ci, v, CineCast.crowd(20 + i), "walker", b[1], b[2], b[3], now, {walkPhase = (20 + i) * 0.7, state = "dead", facing = f})
		# One of the dead is up already, going the other way.
		CineCast.zombie(ci, v, 14, "walker", 560.0 + ms * 0.012, 404, 1.0, now, {facing = 1.0})
		_crows(ci, v, ms, now), 1.0)
	var hx := lerpf(520, 700, CineAir.ease(t))
	var hy := lerpf(170, 196, t)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.hawk(ci, v, hx, hy, lerpf(0.42, 0.18, CineAir.ease(t)), 0.12, now, false, 1.0), 0.2)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		if Gfx.level > Gfx.LOW:
			CineAir.bank(ci, Rect2(-20, 360, 940, 130), now, 700, 14, Color(0.60, 0.42, 0.36), 0.26)
		CineAir.ash(ci, now, 110, Color(0.62, 0.56, 0.54), 0.6), 0.0)
	st.grade({ambient = 0.80, tint = Vector3(1.0, 0.86, 0.82), moon = 0.0, scatter = 0.42, vignette = 0.6, sat = 0.84})
	st.light(Vector2(712, 318), 620, 0.9, Vector3(1.0, 0.66, 0.40), 0.4)
	st.cone(Vector2(690, 380), PI / 2.0 + 0.5, 0.9, 520, 0.25, Vector3(1.0, 0.64, 0.4))


## Crows on the dead; two take off.
static func _crows(ci: CanvasItem, v: Transform2D, ms: float, now: float) -> void:
	var ink := Color(0.03, 0.03, 0.04)
	for i in 6:
		var p := Vector2([244, 382, 566, 612, 300, 130][i], [418, 410, 480, 416, 466, 478][i])
		var up := maxf(0.0, ms - 700.0 - i * 260.0) / 1000.0 if i < 3 else 0.0
		if up > 0.0:
			p += Vector2(120.0 * up * (1.0 if i % 2 else -1.0) + 30 * up, -170.0 * up)
			var w := sin(now / 48.0 + i) * 9.0
			ci.draw_set_transform_matrix(v * Transform2D(0.0, p))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-6, 0), Vector2(0, -2), Vector2(8, 0), Vector2(0, 2.6)]), ink)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-3, 0), Vector2(-9, -w), Vector2(3, 0)]), ink)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(9, -w), Vector2(5, 1)]), ink)
			continue
		var peck := maxf(0.0, sin(now / 210.0 + i * 2.0)) * 3.0
		var f := 1.0 if i % 2 else -1.0
		ci.draw_set_transform_matrix(v * Transform2D(Vector2(f, 0), Vector2(0, 1), p))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-11, -4), Vector2(-4, -8), Vector2(4, -8 + peck * 0.4), Vector2(6, -4), Vector2(0, -2)]), ink)
		ci.draw_circle(Vector2(6, -9 + peck * 1.6), 2.6, ink)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(8, -10 + peck * 1.6), Vector2(12.6, -8 + peck * 1.9), Vector2(8, -7.6 + peck * 1.6)]), Color(0.14, 0.12, 0.10))
		ci.draw_line(Vector2(-1, -3), Vector2(-1, 1), ink, 0.9)
		ci.draw_line(Vector2(2, -3), Vector2(2, 1), ink, 0.9)
	ci.draw_set_transform_matrix(v)
