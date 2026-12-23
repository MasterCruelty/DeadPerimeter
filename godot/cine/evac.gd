class_name CineEvac
## Helicopter evacuation (story, timeline, texts and sounds of
## src/render/evac.js): the Black Hawk comes in low over Fort Omega, the
## civilians are lifted aboard one by one and it leaves over the city.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)

const EVAC_DURATION := 5400.0
# 0 - 1500 ms it arrives, to 4000 they board, then it leaves.
const PHASE_ARRIVE := 1500.0
const PHASE_BOARD := 4000.0

## Where it hovers: over the apron, clear of the wall.
const HOVER := Vector2(WX + 190.0, GY - 176.0)
const HAWK_SC := 0.92


static func schedule_evac_audio(evac: Dictionary, elapsed: float, now: float) -> void:
	if not evac.has("_fired"):
		evac["_fired"] = {}
	if not evac.has("soundQ"):
		evac["soundQ"] = []
	var fired: Dictionary = evac["_fired"]
	var fire := func(k: String, cond: bool, ev: Dictionary) -> void:
		if cond and not fired.has(k):
			fired[k] = true
			(evac["soundQ"] as Array).append(ev)
	# Distant rotor as it comes in from off-screen, the near one on
	# station, silence when it is gone.
	fire.call("heliFar", elapsed > 50.0, {t = "heliStart", intensity = 0.55})
	fire.call("heliNear", elapsed > 1450.0, {t = "heliStart", intensity = 1.0})
	fire.call("wind", elapsed > 50.0, {t = "windStart", intensity = 0.6})
	for i in 7:
		fire.call("step%d" % i, elapsed > 1900.0 + i * 260.0, {t = "step", floor = "metal" if i > 3 else "street", level = 1.4})
	fire.call("door", elapsed > 4050.0, {t = "door"})
	fire.call("heliOff", elapsed >= EVAC_DURATION - 200.0, {t = "heliStop"})
	# Pilot and ground, one call per phase.
	for c: Array in [["chatIn", 150.0, "evacIn", {cooldown = 100.0, pitch = "mid"}], ["chatBoard", 1900.0, "evacBoard", {cooldown = 100.0, urgent = true, pitch = "high"}], ["chatOut", 4200.0, "evacOut", {cooldown = 100.0, pitch = "low"}]]:
		if elapsed > float(c[1]) and not fired.has(c[0]):
			fired[c[0]] = true
			CineRadio.push_radio(evac, c[2], c[3], now)


## The machine at `t` ms: position, tilt (nose down positive), door.
static func flight(t: float) -> Dictionary:
	var bob := Vector2(sin(t / 320.0) * 2.4, sin(t / 240.0) * 2.6)
	if t < PHASE_ARRIVE:
		var k := CineAir.ease_out(t / PHASE_ARRIVE, 2.4)
		# Nose up as it brakes.
		var flare := sin(clampf((t - 300.0) / 1200.0, 0.0, 1.0) * PI)
		return {p = Vector2(lerpf(-330.0, HOVER.x, k), lerpf(96.0, HOVER.y, CineAir.ease(t / PHASE_ARRIVE))) + bob * k, tilt = lerpf(0.10, 0.0, k) - 0.17 * flare, door = t > 900.0}
	if t < PHASE_BOARD:
		return {p = HOVER + bob, tilt = 0.012 * sin(t / 410.0), door = true}
	var u := minf(1.0, (t - PHASE_BOARD) / (EVAC_DURATION - PHASE_BOARD))
	return {p = HOVER + bob * (1.0 - u) + Vector2((CW + 330.0 - HOVER.x) * u * u, -120.0 * u - 40.0 * u * u), tilt = 0.20 * CineAir.ease(u * 2.2), door = u < 0.35}


static func draw(st: CineStage, evac: Dictionary, now: float) -> void:
	var t: float = maxf(0.0, now - float(evac["startedAt"]))
	schedule_evac_audio(evac, t, now)
	var hp := float(evac.get("baseHp", 200.0) if evac.get("baseHp") != null else 200.0) / maxf(1.0, float(evac.get("baseMaxHp", 200.0) if evac.get("baseMaxHp") != null else 200.0))
	var F := flight(t)
	var p: Vector2 = F["p"]
	var leave := CineAir.ease((t - PHASE_BOARD) / 1400.0)
	st.camera(Vector2(lerpf(lerpf(404, 388, CineAir.ease(t / 2000.0)), 470, leave), lerpf(286, 262, leave)), lerpf(lerpf(1.10, 1.17, CineAir.ease(t / 2400.0)), 1.02, leave))
	st.handheld(now, 1.4)
	var low := clampf(1.0 - (HOVER.y - p.y) / 200.0, 0.0, 1.0) * clampf(1.0 - absf(p.x - HOVER.x) / 420.0, 0.0, 1.0)
	st.siege("evac", now, hp)
	# The searchlight on the apron.
	var lamp := p + Vector2(34, 32) * HAWK_SC
	var aim := (Vector2(WX - 60.0 + 26.0 * sin(now / 700.0), GY) - lamp).angle()
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.beam(ci, lamp, aim, 0.13, 330, Color(1.0, 0.95, 0.80, 0.42 * low), 6.0)
		Scenery.light(ci, Vector2(WX - 40, GY + 6), 150, 26, Color(1.0, 0.93, 0.76, 0.42 * low)))
	var n := int(evac.get("civCount", 0) if evac.get("civCount") != null else 0)
	var slot := (PHASE_BOARD - PHASE_ARRIVE) / maxf(1.0, n)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		# Its shadow on the street.
		Fx.glow_ellipse(ci, Vector2(p.x, GY + 6), 150, 13, Fx.SHADOW, Color(1, 1, 1, 0.75 * low))
		# Two of the garrison keep the street while they climb.
		var cover := CineCast.last_shot(now, 150.0, 3, 700.0, 0.2)
		for i in 2:
			var s := CineCast.who(["Alpha", "Bravo"][i], {id = i + 1, state = "shoot" if i == 0 and now - cover < 230.0 else "idle", shootAt = cover if i == 0 else 0.0, facing = 1.0})
			CineCast.soldier(ci, v, s, WX + 300.0 + i * 74.0, World.lane_y(i), World.lane_sc(i), now)
		for i in range(n - 1, -1, -1):
			var x := 28.0 + i * (19.0 if n < 8 else 130.0 / n)
			var who := CineCast.who("evac%d" % i, {id = 9000 + i, civilian = true, unarmed = true, npc = true, walkPhase = i * 1.7})
			var start := PHASE_ARRIVE + i * slot
			var u := (t - start) / slot
			if u >= 0.94 or t >= PHASE_BOARD:
				continue
			if u <= 0.0:
				# Bent under the wind of the rotor, waving, then ready.
				CineCast.soldier(ci, v, who, x, GY + (i % 2) * 5.0 - 2.0, 0.96, now)
				continue
			var foot := p + CineVehicles.DOOR * HAWK_SC + Vector2(0, 118)
			if u < 0.38:
				who["state"] = "walk"
				CineCast.soldier(ci, v, who, lerpf(x, foot.x, u / 0.38), GY, 0.96, now * 2.1)
				continue
			# The hoist takes them up to the door.
			var k := CineAir.ease((u - 0.38) / 0.56)
			var door := p + CineVehicles.DOOR * HAWK_SC
			var q := Vector2(foot.x, GY).lerp(door + Vector2(0, 14), k) + Vector2(sin(now / 170.0) * 5.0 * (1.0 - k), 0)
			ci.draw_set_transform_matrix(v)
			ci.draw_line(door + Vector2(6, -26), q + Vector2(3, -52 * lerpf(0.96, 0.62, k)), Color(0.80, 0.80, 0.70, 0.9), 1.3, true)
			var lk := People.soldier_look(who)
			CineCast.puppet(ci, CineCast.at(v, q.x, q.y - 24.0 * lerpf(0.96, 0.62, k), lerpf(0.96, 0.62, k), 1.0, 0.10 * sin(now / 210.0)), lk, {lean = 0.04, turn = -0.3, legs = "sprawl", near = Vector2(4, -17), far = Vector2(5, -17), bend = -1.0, far_bend = -1.0, mood = "shut"}))
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.hawk(ci, v, p.x, p.y, HAWK_SC, F["tilt"], now, F["door"], 1.0, [CineCast.who("Dust", {id = 41})] if F["door"] else []))
	# The wind of the rotor: dust thrown out along the ground, litter.
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void: CineAir.downwash(ci, v, now, p.x, GY + 8.0, low, Color(0.52, 0.45, 0.38)))
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.embers(ci, Rect2(-20, 60, 940, 440), now, 22, 1.4 + 2.0 * low, 0.8), 0.0)
	var L := Lighting.siege_lights({cameraX = 0.0, baseHp = hp * 200.0, baseMaxHp = 200.0, soldiers = [], turrets = [], humans = [], bullets = [], effects = []}, now)
	st.grade({ambient = L["ambient"], tint = L["tint"], scatter = 0.32, vignette = 0.50})
	for l: Array in L["lights"]:
		st.light(Vector2(l[0], l[1]), l[2], l[3], l[4])
	for c: Array in L["cones"]:
		st.cone(Vector2(c[0], c[1]), c[2], c[3], c[4], c[5], c[6])
	st.cone(lamp, aim, 0.17, 420, 1.25 * low, Lighting.FLOOD)
	st.light(p + Vector2(-8, 4), 110, 0.8 if F["door"] else 0.0, Lighting.WARM)
	if fposmod(now, 1000.0) < 130.0:
		st.light(p + Vector2(-156, -46), 170, 0.9, Vector3(1.0, 0.15, 0.1))
	_words(st, evac, t, n)
	CineRadio.panel(st, evac, now)


static func _words(st: CineStage, evac: Dictionary, t: float, n: int) -> void:
	var g := st.hud
	CineTitles.letterbox(g, t + 260.0)
	var status := I18n.t("🚁 INBOUND — Stand clear of the LZ")
	if t >= PHASE_BOARD:
		status = I18n.t("🚁 DEPARTING — Safe transit confirmed")
	elif t >= PHASE_ARRIVE:
		status = I18n.t("🚁 BOARDING — {n} civilian extracting", {n = n}) if n == 1 else I18n.t("🚁 BOARDING — {n} civilians extracting", {n = n})
	CineTitles.text(g, status, 24.0, 24.0, 13.0, Color("#8edcff"), 1.0, "left", 0.6)
	# What the pilots leave behind.
	var r: Dictionary = evac.get("reward", {}) if evac.get("reward") is Dictionary else {}
	var s := ""
	for q: Array in [["food", "🥫"], ["medicine", "💊"], ["sniperAmmo", "🎯"], ["materials", "🔧"]]:
		s += "+%d %s  " % [roundi(float(r.get(q[0], 0) if r.get(q[0]) != null else 0)), q[1]]
	CineTitles.text(g, s.strip_edges(), CW - 24.0, 24.0, 11.0, Color("#cfe8ff"), 1.0, "right")
	CineTitles.progress(g, t / EVAC_DURATION, Canvas2D.rgba(142, 220, 255, 0.5))
	CineTitles.skip_button(g, evac, CineTitles.EVAC_SKIP)
	CineTitles.black(g, 1.0 - (EVAC_DURATION - t) / 240.0)
