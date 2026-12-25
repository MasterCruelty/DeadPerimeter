class_name CineIntroFall
## Shots 6-10 of the intro: a policeman firing beside his car, the
## containment line, the line breaking, the last soldier in the street,
## the street afterwards. The shooting is CineFight's: every round fired
## is heard and has somebody at the end of it.

const FIRE := Lighting.FIRE
const FLASH := Lighting.MUZZLE
const RED := Vector3(1.0, 0.16, 0.10)
const BLUE := Vector3(0.22, 0.42, 1.0)


## The light of a muzzle flash `age` ms old.
static func flash_k(age: float) -> float:
	return clampf(1.0 - age / 95.0, 0.0, 1.0) if age >= 0.0 else 0.0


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

const COP_SHOTS := [200.0, 520.0, 800.0, 1120.0, 1400.0, 1700.0, 2000.0, 2350.0]
## Dry; and the one that comes out of the smoke while he reloads.
const COP_DRY := 2560.0


static func cop_fight() -> CineFight:
	return CineFight.plan("cop", func() -> CineFight:
		var F := CineFight.new()
		F.gun({x = 330.0, y = 430.0, sc = 4.3, w = "pistol", name = "0451", who = {id = 5, police = true}, times = COP_SHOTS, dry = COP_DRY})
		for i in CineAir.few(12):
			F.foe({id = CineCast.crowd(60 + i), x = 600.0 + i * 36.0 + 20.0 * CineAir.rnd(i, 2), y = 412.0 + fposmod(i * 17.0, 30.0), sc = 1.35, v = 0.030 + 0.012 * CineAir.rnd(i, 4), hp = 1 if i % 3 else 2})
		return F.solve())


static func cop(st: CineStage, t: float, ms: float, now: float) -> void:
	var F := cop_fight()
	var age := F.since_shot(ms)
	st.camera(Vector2(lerpf(430, 468, CineAir.ease(t)), lerpf(272, 264, t)), lerpf(1.02, 1.14, t))
	st.handheld(now, 1.7)
	st.jolt(age, 3.4, 170.0)
	_dark_city(st, "cop", 396, now, [[250, 120, 40], [640, 140, 44], [1010, 120, 40]], 90, 0.7)
	st.plate("cop|street", Rect2(-60, 230, 1040, 340), func(p: Scenery.Pen) -> void:
		CineSets.road(p, -60, 980, 398, 570, [[230, Color(1.0, 0.24, 0.2), 110.0], [420, Color(0.3, 0.45, 1.0), 110.0], [830, Color(1.0, 0.45, 0.16), 90.0]], 1.0, 51)
		StreetArt.litter(p, -40, 960, 412, 540, 60, 7)
		StreetArt.lamp(p, 726, 396, 146, 1.0, false), 1.0)
	var s := CineVehicles.strobe_state(now)
	var man := F.man(F.guns[0], ms, now)
	var mz := CineCast.muzzle(man, 330, 512, 4.3, now)
	# From the layer of the dead to his.
	var far := st.view(1.0).affine_inverse() * st.view(0.85)
	# What he is firing at: shapes in the smoke, closer every second.
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineFight.play(ci, v, F.cast(ms, now, false)), 0.85, 1.4)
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
		if age < 260.0:
			CineFight.tracer(ci, v, mz, far * (CineFight.last_round(F.guns[0], ms)["to"] as Vector2), age - 12.0)
		if ms > COP_DRY - 260.0:
			var run := (ms - COP_DRY + 260.0) * 0.33
			CineCast.zombie(ci, v, 9, "runner", 960.0 - run, 520, 3.7, now, {facing = -1.0, dist = run}), 1.0, 4.3)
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

## Two cars across the road, a third nearer: they fire from behind them.
const OFFICERS := [
	{x = 222.0, y = 416.0, w = "pistol", swat = false, id = 5}, {x = 418.0, y = 418.0, w = "shotgun", swat = true, id = 2},
	{x = 128.0, y = 474.0, w = "rifle", swat = true, id = 7}, {x = 330.0, y = 470.0, w = "pistol", swat = false, id = 9, kneel = true},
	{x = 452.0, y = 478.0, w = "rifle", swat = true, id = 4, kneel = true}, {x = 552.0, y = 440.0, w = "shotgun", swat = false, id = 11},
]


static func _line_sc(y: float) -> float:
	return lerpf(0.98, 1.36, (y - 406.0) / 92.0)


static func line_fight() -> CineFight:
	return CineFight.plan("line", func() -> CineFight:
		var F := CineFight.new()
		F.level = 0.75
		for i in OFFICERS.size():
			var o: Dictionary = OFFICERS[i]
			F.gun({x = o["x"], y = o["y"], sc = _line_sc(o["y"]), w = o["w"], name = "off", who = {id = o["id"], police = true, swat = o["swat"], kneel = o.get("kneel", false)},
				burst = [130.0, 3, 780.0] if o["w"] == "rifle" else [620.0, 1, 180.0] if o["w"] == "pistol" else [1150.0, 1, 0.0], from = 150.0, to = 4000.0})
		# One of them is reached before the end.
		F.foe({id = 23, type = "runner", x = 1010.0, y = 441.0, sc = _line_sc(441.0), v = 0.160, prey = 5, lag = 560.0})
		for i in CineAir.few(17):
			var y := 406.0 + fposmod(i * 29.0, 92.0)
			var fast := i % 4 == 0
			F.foe({id = CineCast.crowd(40 + i), type = "runner" if fast else "walker", x = (780.0 if fast else 640.0) + CineAir.rnd(i, 1) * 400.0, y = y, sc = _line_sc(y), v = 0.110 if fast else 0.030 + 0.012 * CineAir.rnd(i, 3)})
		return F.solve())


static func line(st: CineStage, t: float, ms: float, now: float) -> void:
	st.camera(Vector2(lerpf(400, 520, CineAir.ease(t)), 306), lerpf(1.38, 1.24, t))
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
	var F := line_fight()
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		# People still getting out behind the cars.
		for i in 5:
			CineCast.runner(ci, v, People.look_of("civilian", [3, 5, 13, 24, 36][i]), 330.0 + i * 74.0 - ms * (0.105 + 0.02 * (i % 2)), 398.0, 0.94, -1.0, ms * (0.105 + 0.02 * (i % 2)) / (CineCast.RUN_STEP * 0.94) + i * 0.3)
		var all := F.cast(ms, now)
		all.append([428.0, func(c: CanvasItem, w: Transform2D) -> void: CineVehicles.police(c, w, 196, 428, 1.12, 1.0, now)])
		all.append([432.0, func(c: CanvasItem, w: Transform2D) -> void: CineVehicles.police(c, w, 392, 432, 1.12, 1.0, now + 250.0)])
		all.append([500.0, func(c: CanvasItem, w: Transform2D) -> void: CineVehicles.police(c, w, 66, 500, 1.5, 1.0, now + 420.0)])
		CineFight.play(ci, v, all), 1.0)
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
	F.lights(st, ms, 1.2)
	st.light(Vector2(900, 350), 380, 1.15 * CineAir.flick(now), FIRE)
	st.jolt(F.since_shot(ms), 1.6, 160.0)


# ── 3.3 0451 ───────────────────────────────────────────────────────

## Held from behind, he drops the one in front with three; the rest go
## into the sky as he is pulled down.
const DRAG_SHOTS := [260.0, 560.0, 900.0, 1500.0, 1800.0, 2200.0]
const DRAG_KILL := 900.0
const DRAG_DOWN := 1350.0


static func dragged(st: CineStage, t: float, ms: float, now: float) -> void:
	var age := 1e9
	for q: float in DRAG_SHOTS:
		if ms >= q:
			age = ms - q
	st.camera(Vector2(456, lerpf(284, 322, CineAir.ease(t))), lerpf(1.06, 1.24, CineAir.ease(t)), lerpf(0.0, -0.035, t))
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
			CineCast.zombie(ci, v, CineCast.crowd(70 + i), "walker", 700.0 + i * 62.0 - ms * 0.034, 420 + (i * 13) % 26, 1.6, now, {facing = -1.0, dist = ms * 0.034}), 0.86, 2.0)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		# His own headlights behind them, through the smoke.
		if Gfx.level > Gfx.LOW:
			CineAir.bank(ci, Rect2(-60, 280, 1100, 150), now, 480, 20, Color(0.42, 0.34, 0.32), 0.6)
		CineAir.beam(ci, Vector2(292, 384), 0.02, 0.17, 760, Color(1.0, 0.92, 0.72, 0.50), 12.0)
		Scenery.light(ci, Vector2(292, 384), 64, 44, Color(1.0, 0.94, 0.78, 0.95)), 0.86)
	var lk := People.look_of("police", Humanoid.hash_of("0451|5"))
	var pull := CineAir.ease((ms - DRAG_DOWN) / 750.0)
	var fight := (1.0 - pull)
	var hx := 446.0 + sin(now / 170.0) * 5.0 * fight - 54.0 * pull
	var hy := lerpf(508.0 - 22.0 * 4.2, 486.0, pull * pull) + sin(now / 120.0) * 3.0 * fight
	var lies := -1.22 * pull
	var kick := maxf(0.0, 1.0 - age / 160.0)
	# Level at the one in front, then wherever his arm is thrown.
	var aim := lerpf(-0.06, -1.0 + 0.30 * sin(now / 150.0), CineAir.ease((ms - DRAG_DOWN + 100.0) / 350.0)) - 0.12 * kick
	var bx := 760.0 - minf(ms, DRAG_KILL) * 0.085
	var o := {lean = -0.24 + 0.05 * sin(now / 95.0) * fight, turn = -0.22 + 0.10 * sin(now / 160.0), mood = "shout" if age > 120.0 else "shut", legs = "brace" if ms < DRAG_DOWN else "kick" if fposmod(now, 460.0) < 230.0 else "sprawl", breath = sin(now / 120.0),
		near = Vector2(cos(aim), sin(aim)) * (19.0 - 2.5 * kick), near_ang = aim - 0.10 * kick, near_hand = "trigger",
		far = Vector2(6.0 + 4.0 * sin(now / 130.0), -8.0).lerp(Vector2(12.0, 4.0 + 5.0 * sin(now / 110.0)), pull), far_hand = "open",
		held = func(ci: CanvasItem, h: Transform2D) -> void:
			var g := h * Transform2D(0.0, -Weapons.wpt("pistol", "grip"))
			LivePaint.blit(ci, People.gun_frame("pistol"), g)
			LivePaint.blit(ci, People.gun_part_frame("pistol"), g * Transform2D(0.0, Vector2(-Weapons.action("pistol", age) * float(Weapons.TRAVEL["pistol"]), 0.0)))
			if age < 90.0:
				var m := Weapons.wpt("pistol", "muzzle")
				ci.draw_set_transform_matrix(g)
				Fx.muzzle_flash(ci, m.x, m.y, 14.0, 1.0 - age / 90.0, "pistol", floorf(now - age))
			if age < 220.0:
				var w := st.view(1.0)
				var at := w.affine_inverse() * g * Weapons.wpt("pistol", "muzzle")
				CineFight.tracer(ci, w, at, Vector2(bx - 6.0, 340.0) if ms < DRAG_DOWN else at + Vector2(cos(aim + lies), sin(aim + lies)) * 900.0, age)}
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		# In front: three rounds, and down on its back.
		var zb := {facing = -1.0, dist = minf(ms, DRAG_KILL) * 0.085}
		if ms > DRAG_KILL + 30.0:
			zb = {facing = -1.0, state = "dead", deadAt = now - (ms - DRAG_KILL - 30.0), way = 0}
		elif age < 180.0:
			zb["hurtTimer"] = 180.0 - age
		CineCast.zombie(ci, v, 14, "walker", bx + 46.0 * CineAir.ease_out((ms - DRAG_KILL) / 460.0), 512, 4.0, now, zb)
		for i in 3:
			CineCast.spurt(ci, v, Vector2(760.0 - DRAG_SHOTS[i] * 0.085 - 8.0, 330.0 + i * 12.0), -0.5, 2.0, ms - float(DRAG_SHOTS[i]) - 30.0, i)
		# Behind: its arms round him, and its weight.
		var hold := Vector2(hx - 118.0 + 20.0 * CineAir.ease(ms / 500.0), 506.0)
		if pull < 0.7:
			CineCast.zombie(ci, v, 2, "walker", hold.x - 20.0 * pull, hold.y, 4.1, 260.0 * TAU * (0.20 + 0.02 * sin(now / 60.0)), {state = "attack", walkPhase = 0.0, facing = 1.0, rot = 0.06 - 0.10 * pull})
		CineCast.puppet(ci, CineCast.at(v, hx, hy, 4.2, 1.0, lies), lk, o)
		if pull >= 0.7:
			CineCast.zombie(ci, v, 2, "walker", hx - 196.0, 520, 4.1, now, {state = "feed", walkPhase = 0.0, facing = 1.0})
		for i in 5:
			var neck := Vector2(hx - 20.0, hy - 96.0).lerp(Vector2(hx - 128.0, hy - 34.0), pull)
			CineCast.spurt(ci, v, neck + Vector2(12 * CineAir.rnd(i, 1), 0), -2.4 + 1.2 * CineAir.rnd(i, 3), 1.5 + CineAir.rnd(i, 4), fposmod(ms - 1250.0 - i * 210.0, 1050.0) if ms > 1250.0 + i * 210.0 else -1.0, i), 1.0, 4.2)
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

## Threes, and a step back after each. The big one takes all of it.
const LAST_SHOTS := [200.0, 300.0, 400.0, 950.0, 1050.0, 1150.0, 1700.0, 1800.0, 1900.0, 2350.0, 2450.0, 2550.0]
const LAST_DRY := 2720.0


static func last_fight() -> CineFight:
	return CineFight.plan("last", func() -> CineFight:
		var F := CineFight.new()
		F.gun({x = 400.0, y = 430.0, sc = 3.9, w = "rifle", name = "Last", who = {id = 7}, times = LAST_SHOTS, dry = LAST_DRY})
		for i in CineAir.few(13):
			var tank := i == 6
			F.foe({id = CineCast.crowd(80 + i), type = "tank" if tank else "walker", x = 700.0 if tank else 560.0 + i * 34.0 + 16.0 * CineAir.rnd(i, 2), y = 414.0 + fposmod(i * 19.0, 34.0), sc = 1.5, v = 0.040 if tank else 0.030 + 0.012 * CineAir.rnd(i, 4), hp = 40 if tank else 1 if i % 2 else 2})
		return F.solve())


static func defender(st: CineStage, t: float, ms: float, now: float) -> void:
	var F := last_fight()
	var age := F.since_shot(ms)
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
		CineFight.play(ci, v, F.cast(ms, now, false)), 0.86, 1.8)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		if Gfx.level > Gfx.LOW:
			CineAir.fire_glow(ci, Vector2(150, 330), 300, 190, now, 0.6)
		CineAir.fire_row(ci, 70, 250, 348, 150, now, 1.0, 6)
		CineAir.smoke(ci, Vector2(160, 300), Vector2(260, -80), 90, 280, 120, now, 1.0, Color(0.50, 0.20, 0.08, 0.85), Color(0.07, 0.05, 0.06, 0.9))
		if Gfx.level > Gfx.LOW:
			CineAir.bank(ci, Rect2(420, 290, 640, 140), now, 420, -30, Color(0.60, 0.28, 0.16), 0.62), 0.86)
	# He gives ground a step at a time.
	var man := F.man(F.guns[0], ms, now)
	var gone := 0.0
	for q: float in [480.0, 1230.0, 1980.0]:
		gone += 42.0 * CineAir.ease((ms - q) / 400.0)
		if ms > q and ms < q + 400.0:
			man["state"] = "walk"
	man["dist"] = -gone
	var x0 := 430.0 - gone
	var far := st.view(1.0).affine_inverse() * st.view(0.86)
	var mz := CineCast.muzzle(man, x0, 514, 3.9, now)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineCast.soldier(ci, v, CineCast.who("Mate", {id = 12, state = "dead", facing = 1.0, weapon = "rifle"}), 240, 476, 2.4, now)
		CineCast.zombie(ci, v, 9, "walker", 640, 500, 2.8, now, {state = "dead", facing = -1.0})
		CineCast.soldier(ci, v, man, x0, 514, 3.9, now)
		if age < 260.0:
			CineFight.tracer(ci, v, mz, far * (CineFight.last_round(F.guns[0], ms)["to"] as Vector2), age), 1.0, 3.9)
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

const RISES_AT := 700.0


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
		var bodies := [[0, 120, 414, 1.1], [1, 236, 430, 1.2], [2, 372, 422, 1.15], [1, 470, 446, 1.3], [0, 610, 428, 1.2], [3, 700, 452, 1.35], [1, 846, 470, 1.45], [2, 300, 480, 1.5], [3, 120, 492, 1.55]]
		for i in bodies.size():
			var b: Array = bodies[i]
			var f := 1.0 if i % 2 else -1.0
			match b[0]:
				0: CineCast.soldier(ci, v, CineCast.who("c", {id = [3, 24, 8, 31][i % 4], civilian = true, unarmed = true, state = "dead", facing = f}), b[1], b[2], b[3], now)
				1: CineCast.soldier(ci, v, CineCast.who("off", {id = 5 + i, police = true, weapon = "pistol", state = "dead", facing = f}), b[1], b[2], b[3], now)
				2: CineCast.soldier(ci, v, CineCast.who("s", {id = 7 + i, weapon = "rifle", state = "dead", facing = f}), b[1], b[2], b[3], now)
				_: CineCast.zombie(ci, v, CineCast.crowd(20 + i), "walker", b[1], b[2], b[3], now, {walkPhase = (20 + i) * 0.7, state = "dead", facing = f})
		# One of the dead is up already, going the other way.
		CineCast.zombie(ci, v, 14, "walker", 560.0 + ms * 0.018, 404, 1.0, now, {facing = 1.0, dist = ms * 0.018})
		CineIntroCity.teddy(ci, v, Vector2(652, 474), 1.15, 1.25)
		# And this one is getting up now.
		var up := (ms - RISES_AT) / 900.0
		var on := maxf(0.0, ms - RISES_AT - 1000.0) * 0.040
		CineCast.zombie(ci, v, 21, "walker", 540.0 + on, 474, 1.5, now, {facing = 1.0, rise = up, way = 0} if up < 1.0 else {facing = 1.0, dist = on, state = "walk" if on > 0.0 else "idle"})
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
