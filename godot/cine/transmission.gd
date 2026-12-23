class_name CineTransmission
## Transmission cinematic, waves 10 / 20 / 25 (story, timeline and sounds
## of src/render/transmission.js; lines and drops in
## data/transmissions.gd). Fort Omega at night, each time in worse
## weather; the field radio in front of it with the officer of Central
## Command on its screen; then a Black Hawk crosses the sky and a crate
## comes down in front of the wall.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)

const DROP_X := WX + 330.0
## The weather of the siege behind each call: clear, fog, the dark.
const WEATHER := {10: null, 20: "fog", 25: "night"}


## What the noise of the drop brings, and the watch: from the landing on.
static func watch() -> CineFight:
	return CineFight.plan("tx", func() -> CineFight:
		var F := CineFight.new()
		F.level = 0.6
		F.gun({x = WX + 236.0, y = World.lane_y(0), sc = World.lane_sc(0), w = "shotgun", name = "Bravo", who = {id = 2}, times = [-1100.0, 900.0]})
		F.gun({x = WX + 120.0, y = World.lane_y(1), sc = World.lane_sc(1), w = "rifle", name = "Delta", who = {id = 3}, times = [-560.0, -430.0, -300.0]})
		for i in 3:
			F.foe({id = [7, 21, 5][i], x = [700.0, 780.0, 850.0][i], y = World.lane_y([1, 0, 0][i]), sc = World.lane_sc([1, 0, 0][i]), v = 0.036, at = -3600.0, hp = [3, 3, 3][i]})
		return F.solve())


## The line on the air at `off` ms, or {}.
static func current_line(t: Dictionary, off: float) -> Dictionary:
	var cur: Dictionary = {}
	for l: Dictionary in t["data"]["lines"]:
		if off >= float(l["at"]):
			cur = l
	return cur


static func schedule_tx_audio(t: Dictionary, off: float) -> void:
	var data: Dictionary = t["data"]
	if not (Js.g(t, "_fired")):
		t["_fired"] = {}
	if not (Js.g(t, "soundQ")):
		t["soundQ"] = []
	var fire := func(k: Variant, cond: Variant, ev: Variant) -> void:
		if cond and not (Js.g(t, "_fired").has(k)):
			Js.g(t, "_fired")[k] = true
			Js.g(t, "soundQ").append(ev)
	
	fire.call("static", off > 0.0, {t = "staticStart", level = 0.8})
	var _t0: Array = Js.g(data, "lines")
	for i_i: int in len(_t0):
		var i: float = i_i
		var l: Variant = _t0[i_i]
		fire.call("sq" + Canvas2D.s(i), off >= (Js.g(l, "at") - 60.0), {t = "squelch"})
	if Js.type_of(Js.g(data, "dropAt")) == "number":
		fire.call("heliIn", off > (Js.g(data, "dropAt") - 1800.0), {t = "heliStart", intensity = 0.7})
		fire.call("heliOut", off > (Js.g(data, "dropAt") + 2600.0), {t = "heliStop"})
		fire.call("thud", off > (Js.nz(Js.g(data, "landAt"), Js.g(data, "dropAt") + 4000.0)), {t = "thud"})
		CineFight.sound(t, "tx", watch(), off - float(data["landAt"]))
	fire.call("staticOff", off > (Js.g(data, "durMs") - 600.0), {t = "staticStop"})

static func draw(st: CineStage, t: Dictionary, now: float) -> void:
	var data: Dictionary = t["data"]
	var off: float = maxf(0.0, now - float(t["startedAt"]))
	schedule_tx_audio(t, off)
	var wave := int(t["wave"])
	var mod: Variant = WEATHER.get(wave)
	var has_drop := data.get("dropAt") != null
	var drop := float(data["dropAt"]) if has_drop else 1e9
	var land := float(data["landAt"]) if data.get("landAt") != null else drop + 4000.0
	# The picture drifts along the wall, then lifts to follow the drop.
	var look := CineAir.ease((off - drop + 2000.0) / 1900.0) * (1.0 - CineAir.ease((off - land + 1500.0) / 1300.0))
	var end := CineAir.ease((off - land + 1500.0) / 1500.0)
	st.camera(Vector2(lerpf(lerpf(380, 404, off / float(data["durMs"])), 470, maxf(look, end)), lerpf(lerpf(306, 246, look), 322, end)), lerpf(1.16, 1.08, look) + 0.06 * end)
	st.handheld(now, 0.7)
	st.siege("tx%d" % wave, now, 1.0, mod)
	var hx := lerpf(-240.0, CW + 260.0, (off - (drop - 1800.0)) / 4400.0)
	var hy := 128.0 - 18.0 * sin(clampf((off - (drop - 1800.0)) / 4400.0, 0.0, 1.0) * PI)
	var flying := has_drop and off > drop - 1800.0 and off < drop + 2600.0
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		# The night watch in front of the wall, listening; what the drop
		# brings out of the dark is theirs.
		var F := watch()
		var all := F.cast(off - land, now)
		all.append([World.lane_y(0) - 1.0, func(c: CanvasItem, w: Transform2D) -> void:
			var s := CineCast.who("Alpha", {id = 1, weapon = "rifle"})
			var go := clampf(off - land - 1100.0, 0.0, 130.0 / 0.045) * 0.045
			if has_drop and go > 0.0:
				# One goes for the crate.
				s.merge({state = "walk" if go < 130.0 else "idle", dist = go}, true)
			CineCast.soldier(c, w, s, DROP_X - 170.0 + go, World.lane_y(0) - 1.0, 1.0, now)])
		CineFight.play(ci, v, all)
		if flying:
			CineVehicles.hawk(ci, v, hx, hy, 0.62, 0.10, now, off > drop - 700.0 and off < drop + 700.0))
	if has_drop and off >= drop:
		var p := clampf((off - drop) / maxf(800.0, land - drop), 0.0, 1.0)
		var from := Vector2(lerpf(-240.0, CW + 260.0, 1800.0 / 4400.0), 146.0)
		var q := Vector2(lerpf(from.x, DROP_X, CineAir.ease(minf(1.0, p * 1.3))) + sin(now / 520.0) * 5.0 * (1.0 - p), lerpf(from.y, GY - 9.0, 1.0 - pow(1.0 - p, 1.5)))
		var lay := clampf((off - land) / 900.0, 0.0, 1.0)
		st.act(func(ci: CanvasItem, v: Transform2D) -> void:
			ci.draw_set_transform_matrix(v)
			Fx.contact_shadow(ci, q.x, GY + 2.0, 1.0, 10.0 + 12.0 * p)
			# The canopy opens with a jerk and folds over on the ground.
			var open := CineAir.ease_out(p * 9.0) * (1.0 - lay)
			var xf := CineCast.at(v, q.x, q.y, 1.35)
			if lay < 1.0:
				LivePaint.blit(ci, SiegeFx.chute_frame(), xf * Transform2D(sin(now / 420.0) * 0.09 + lay * 1.1, Vector2(0.4 + 0.6 * open, maxf(0.1, open)), 0.0, Vector2(0, -8)), 0.0, Color(1, 1, 1, 1.0 - lay * 0.7))
			LivePaint.blit(ci, SiegeFx.crate_frame(), xf)
			CineVehicles._label(ci, xf, Vector2(0, 5), "US ARMY", 6, Color("#d8b040")))
		if off > land:
			st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
				var d := (off - land) / 1000.0
				if d < 1.0:
					for i in 8:
						Fx.stamp(ci, Fx.smoke_frame(i % 4), v, Vector2(DROP_X + (i - 3.5) * 17.0 * (0.5 + d), GY - 3.0 - 6.0 * d), 10.0 + 24.0 * d, i + d, Color(0.62, 0.54, 0.42, 0.5 * (1.0 - d)))
				# Green smoke: come and get it.
				for i in 9:
					var u := fposmod(now / 2300.0 + i / 9.0, 1.0)
					if u * 2300.0 < off - land:
						Fx.stamp(ci, Fx.smoke_frame(i % 4), v, Vector2(DROP_X + 32.0 + 40.0 * u * u + sin(u * 7.0 + i) * 6.0, GY - 8.0 - 150.0 * u), 8.0 + 40.0 * u, u * 2.0 + i, Color(0.34, 0.86, 0.36, 0.62 * (1.0 - u) * minf(1.0, u * 8.0))))
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		if wave == 20:
			CineAir.bank(ci, Rect2(-20, 220, 940, 220), now, 620, 16, Color(0.50, 0.56, 0.60), 0.42, Scenery.CLOUDS)
			CineAir.rain(ci, now, 70, 0.08, Color(0.80, 0.86, 0.92), 0.20, 0.3)
		elif wave == 25:
			CineAir.rain(ci, now, 130, 0.24, Color(0.70, 0.78, 1.0), 0.26, 0.35)
			CineAir.rain(ci, now + 5e3, 46, 0.28, Color(0.80, 0.86, 1.0), 0.26, 1.0)
		else:
			CineAir.ash(ci, now, 40, Color(0.66, 0.68, 0.72), 0.4), 0.0)
	var L := Lighting.siege_lights({cameraX = 0.0, baseHp = 200.0, baseMaxHp = 200.0, waveMod = mod, soldiers = [], turrets = [], humans = [], bullets = [], effects = []}, now)
	st.grade({ambient = float(L["ambient"]) * 0.80, tint = L["tint"], scatter = L["scatter"], sat = L["sat"], moon = L.get("moon", 1.0), vignette = 0.60})
	for l: Array in L["lights"]:
		st.light(Vector2(l[0], l[1]), l[2], l[3], l[4])
	for c: Array in L["cones"]:
		st.cone(Vector2(c[0], c[1]), c[2], c[3], c[4], c[5], c[6])
	if has_drop:
		watch().lights(st, off - land, 1.0, 170.0)
	if flying:
		st.cone(Vector2(hx + 30, hy + 24), 1.25 + 0.2 * sin(now / 500.0), 0.15, 420, 0.9, Lighting.FLOOD)
	if has_drop and off > land:
		st.light(Vector2(DROP_X + 34, GY - 24), 130, 0.6, Vector3(0.3, 1.0, 0.4))
	_console(st, t, off, now)


# ── The radio ──────────────────────────────────────────────────────

const SET := Rect2(26, 58, 356, 118)


## The field radio: a steel face with a screen for the officer, a tube
## for the trace, a dial, knobs.
static func _set_frame(p: Scenery.Pen) -> void:
	var r := SET
	p.glow(r.get_center().x, r.get_center().y + 8, r.size.x * 0.62, r.size.y * 0.72, Color(0, 0, 0, 0.6), false)
	p.rect(r.position.x - 2, r.position.y - 2, r.size.x + 4, r.size.y + 4, Color(0.02, 0.022, 0.018))
	p.surf(Scenery.STEEL, r.position.x, r.position.y, r.size.x, r.size.y, Color("#3d4634"), Vector2(20, 40))
	p.rect(r.position.x, r.position.y, r.size.x, 1.6, Color(0.86, 0.95, 0.72, 0.35))
	p.vgrad(r.position.x, r.position.y + r.size.y - 26, r.size.x, 26, Color(0, 0, 0, 0), Color(0, 0, 0, 0.45))
	for q: Vector2 in [Vector2(6, 6), Vector2(r.size.x - 6, 6), Vector2(6, r.size.y - 6), Vector2(r.size.x - 6, r.size.y - 6)]:
		p.circ(r.position.x + q.x, r.position.y + q.y, 2.6, Color(0.05, 0.05, 0.04))
		p.circ(r.position.x + q.x, r.position.y + q.y, 1.9, Color("#8a8f7c"))
		p.line(r.position.x + q.x - 1.4, r.position.y + q.y - 1, r.position.x + q.x + 1.4, r.position.y + q.y + 1, 0.6, Color(0.1, 0.1, 0.08))
	for b: Rect2 in [Rect2(38, 70, 94, 94), Rect2(144, 88, 164, 62)]:
		p.rect(b.position.x - 4, b.position.y - 4, b.size.x + 8, b.size.y + 8, Color(0.03, 0.035, 0.028))
		p.rect(b.position.x - 3, b.position.y - 3, b.size.x + 6, 1, Color(0, 0, 0, 0.7))
		p.vgrad(b.position.x, b.position.y, b.size.x, b.size.y, Color("#0c2214"), Color("#06140c"))
	for x in range(144, 309, 20):
		p.rect(x, 88, 0.7, 62, Color(0.2, 0.7, 0.35, 0.20))
	for y in range(88, 151, 15):
		p.rect(144, y, 164, 0.7, Color(0.2, 0.7, 0.35, 0.20))
	p.text(144, 78, "CH 7 · 148.250 MHz", 9, Color("#b9c79a"), -1, false)
	p.text(144, 167, "AN/PRC  OMEGA NET", 7, Color(0.70, 0.76, 0.58, 0.7), -1, false)
	for y: float in [96.0, 136.0]:
		p.circ(344, y, 14, Color(0.03, 0.03, 0.025))
		p.circ(344, y, 12.4, Color("#23271e"))
		p.ring(344, y, 11.4, 1.0, Color(0.8, 0.86, 0.66, 0.3), PI, TAU)
		for i in 9:
			var a := PI * 0.75 + i * PI * 1.5 / 8.0
			p.line(344 + cos(a) * 16, y + sin(a) * 16, 344 + cos(a) * 18.6, y + sin(a) * 18.6, 0.9, Color(0.8, 0.86, 0.66, 0.6))


static func _console(st: CineStage, t: Dictionary, off: float, now: float) -> void:
	var data: Dictionary = t["data"]
	var g := st.hud
	var line := current_line(t, off)
	var since: float = off - float(line["at"]) if not line.is_empty() else 1e9
	var speaking := not line.is_empty() and since < minf(4200.0, 600.0 + str(line["text"]).length() * 55.0)
	var tex := st.texture("txset", Rect2(0, 30, 410, 176), _set_frame, 1.0)
	var who := {npc = "command"}
	var opened := clampf((off - 250.0) / 500.0, 0.0, 1.0)
	st.top(func(ci: CanvasItem, _v: Transform2D) -> void:
		if tex != null:
			ci.draw_texture_rect(tex, Rect2(0, 30, 410, 176), false), true)
	st.top(func(ci: CanvasItem, _v: Transform2D) -> void:
		if speaking:
			Portrait.d_portrait(ci, who, 38, 70, 94, since)
		else:
			# Between the calls: snow on the tube.
			ci.draw_rect(Rect2(38, 70, 94, 94), Color(0.05, 0.12, 0.07))
			for i in 90:
				var s := CineAir.rnd(i, int(now / 50.0))
				ci.draw_rect(Rect2(38 + CineAir.rnd(i, int(now / 50.0) + 7) * 90, 70 + CineAir.rnd(i, int(now / 50.0) + 9) * 92, 2.5, 1), Color(0.5, 0.9, 0.6, 0.35 * s))
		ci.draw_rect(Rect2(38, 70, 94, 94), Color(0.6, 1.0, 0.7, 0.05))
		var ink := Color(0.35, 1.0, 0.52)
		var pts := PackedVector2Array()
		var x := 146.0
		while x <= 306.0:
			var amp := (sin(x * 0.11 + now * 0.012) * 13.0 + sin(x * 0.27 + now * 0.023) * 8.0) * (0.45 + 0.55 * absf(sin(now / 117.0))) if speaking else (CineAir.rnd(int(x), int(now / 60.0)) - 0.5) * 3.0
			pts.append(Vector2(x, 119.0 + amp * sin(PI * (x - 146.0) / 160.0)))
			x += 3.0
		ci.draw_polyline(pts, Color(ink, 0.25 * opened), 4.4, true)
		ci.draw_polyline(pts, Color(ink, opened), 1.4, true)
		for i in 5:
			var on := i < (3 + int((sin(now / 90.0) + 1.0) * 1.1) if speaking else 2)
			ci.draw_rect(Rect2(270 + i * 7, 78 - i * 2 - 3, 5, i * 2 + 3), Color("#4ce070") if on else Color(0.10, 0.16, 0.09))
		# Needles of the two dials.
		for k in 2:
			var a := -PI * 0.75 + (0.9 + 0.5 * sin(now / (150.0 + k * 70.0)) if speaking else 0.25) * PI * 0.8
			ci.draw_line(Vector2(344, 96 + k * 40), Vector2(344, 96 + k * 40) + Vector2(cos(a), sin(a)) * 10.0, Color("#ff8a4c"), 1.6, true))
	CineTitles.letterbox(g, off + 200.0, 42.0)
	var k := clampf(off / 500.0, 0.0, 1.0)
	CineTitles.text(g, I18n.t(data["title"]), CW / 2.0, 19.0, 15.0, Color("#3fe06a"), k, "center", 2.6)
	CineTitles.text(g, I18n.t("{sender} · DAY {n} · ENCRYPTED", {sender = I18n.t(data["sender"]), n = t["wave"]}), CW / 2.0, 35.0, 10.0, Color("#93eaa2"), k, "center", 0.8, false)
	if int(off / 500.0) % 2 == 0:
		g.fill_style = Color("#e02a22")
		g.begin_path()
		g.arc(CW - 58.0, 20.0, 4.6, 0.0, TAU)
		g.fill()
		CineTitles.text(g, "REC", CW - 48.0, 24.0, 10.0, Color("#ff5a4c"), 1.0)
	CineTitles.text(g, "◉ RX" if speaking else "○ STBY", 330.0, 78.0, 8.0, Color("#8df0a0") if speaking else Color("#7d8a68"), 1.0, "left", 0.0, false)
	if data.get("dropAt") != null and off > float(data["dropAt"]) - 1.0:
		var landed := off > (float(data["landAt"]) if data.get("landAt") != null else float(data["dropAt"]) + 4000.0)
		var blink := 1.0 if landed or fposmod(off, 700.0) < 460.0 else 0.45
		g.fill_style = Color(0.02, 0.04, 0.03, 0.72)
		g.fill_rect(24.0, 181.0, 236.0, 22.0)
		g.fill_style = Color("#8df0a0") if landed else Color("#ffd05c")
		g.fill_rect(24.0, 181.0, 2.0, 22.0)
		CineTitles.text(g, I18n.t("◆ CRATE ON THE GROUND") if landed else I18n.t("◇ SUPPLY DROP INBOUND"), 38.0, 196.0, 11.0, Color("#8df0a0") if landed else Color("#ffd05c"), blink, "left", 1.0)
	if not line.is_empty():
		CineTitles.radio_line(g, "◯ " + I18n.t(line["speaker"]).to_upper(), I18n.t(line["text"]), Color("#ff9a70"), since, minf(1.0, since / 160.0), CH - 62.0)
	CineTitles.progress(g, off / float(data["durMs"]), Color("#34d060", 0.8))
	CineTitles.text(g, I18n.t("[SPACE / TAP] to skip"), CW / 2.0, CH - 22.0, 10.0, Color("#93a593"), 1.0, "center", 0.0, false)
	CineTitles.glitch(g, 1.0 - off / 420.0, now)
	CineTitles.glitch(g, (off - float(data["durMs"]) + 300.0) / 300.0, now)
