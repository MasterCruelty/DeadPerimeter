class_name CineDefeat
## Game-over cinematic (story, timeline, texts and sounds of
## src/render/defeat.js): Fort Omega overrun in four beats on its own
## street, then Central Command calling an outpost that no longer
## answers.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)
const FIRE := Lighting.FIRE
const FLASH := Lighting.MUZZLE

const DEFEAT_DURATION := 36000.0

const PHASES := {breach = {start = 0.0, end = 5000.0}, overrun = {start = 5000.0, end = 12000.0}, lastStand = {start = 12000.0, end = 19000.0}, silence = {start = 19000.0, end = 23000.0}, command = {start = 23000.0, end = 36000.0}}

static func phase_at(t: Variant) -> Variant:
	for _t0: Variant in Js.entries(PHASES):
		var name_: Variant = _t0[0]
		var p: Variant = _t0[1]
		if (t >= Js.g(p, "start")) and (t < Js.g(p, "end")):
			return {"name": name_, "t": (t - Js.g(p, "start")) / (Js.g(p, "end") - Js.g(p, "start")), "local": t - Js.g(p, "start")}
	return {"name": "silence", "t": 1.0, "local": Js.g(Js.g(PHASES, "silence"), "end") - Js.g(Js.g(PHASES, "silence"), "start")}

# ── Scripted defenders ─────────────────────────────────────────
# In front of the wall across the three lanes. Charlie is the forward
# man and falls first; Alpha is dug in at the wall and fights to the very
# end. Times are ms from the start of the cinematic.
const DEFENDERS := [
	{name = "Alpha", x = WX + 26.0, lane = 0, weapon = "rifle", fallAt = 17500.0, hurtAt = 16800.0, line = "For Fort Omega!", urgent = true},
	{name = "Bravo", x = WX + 110.0, lane = 1, weapon = "rifle", fallAt = 9500.0, hurtAt = 8700.0, line = "Mag dry!"},
	{name = "Delta", x = WX + 80.0, lane = 2, weapon = "sniper", fallAt = 14000.0, hurtAt = 13300.0, line = "They're everywhere!", urgent = true},
	{name = "Charlie", x = WX + 220.0, lane = 0, weapon = "shotgun", fallAt = 6500.0, hurtAt = 5700.0, line = "I'm hit!"},
]
## Alpha's rifle is empty here: the knife.
const DRY_AT := 16000.0

## Who gets to each of them: the side it comes from, how fast.
const KILLERS := [
	{on = 3, type = "runner", dir = -1.0, id = 4}, {on = 1, type = "walker", dir = -1.0, id = 7}, {on = 2, type = "runner", dir = -1.0, id = 9},
	{on = 0, type = "runner", dir = -1.0, id = 23}, {on = 0, type = "walker", dir = 1.0, id = 14},
]
## The wall opens here, and when.
const BREACH_X := WX - 30.0
const BREACH_AT := 5500.0
## Through it: when each one is on its feet inside. Alpha turns on them;
## the last but one meets the knife.
const INSIDE := [6900.0, 8200.0, 9600.0, 11000.0, 12600.0]
const CUT_AT := 16350.0


const HITS := [400.0, 1200.0, 2200.0, 3100.0, 3900.0, 4500.0, BREACH_AT]


# The rest of the battle, off screen: [ms, event].
const SOUNDS := [
	[50.0, {t = "loopStart", n = "fire", level = 1.0, tc = 0.6}], [900.0, {t = "hshout", deep = 0.8, x = 250.0}], [2000.0, {t = "groan", zt = "brute", x = 760.0}], [2700.0, {t = "hshout", deep = 0.2, x = 180.0}],
	[4900.0, {t = "roar", x = 700.0}], [5500.0, {t = "explosion", x = 200.0, level = 0.9}], [5050.0, {t = "loopStart", n = "crowd", level = 0.35, tc = 0.6}], [6300.0, {t = "groan", zt = "runner", x = 650.0}],
	[8800.0, {t = "grenade", x = 780.0, level = 0.7}], [10300.0, {t = "groan", zt = "runner", x = 500.0}], 
	[12000.0, {t = "loopStop", n = "crowd", tc = 0.8}], [16000.0, {t = "swap", x = 200.0}], [14600.0, {t = "groan", zt = "walker", x = 640.0}], 
	[19300.0, {t = "loopStart", n = "fire", level = 0.7, tc = 1.0}], [19500.0, {t = "loopStart", n = "night", level = 1.6, tc = 1.5}], [23800.0, {t = "staticStart", level = 1.0}], [34600.0, {t = "staticStop"}],
]

# Audio schedule for the cinematic.
static func schedule_defeat_audio(defeat: Dictionary, elapsed: float) -> void:
	if not (Js.g(defeat, "_fired")):
		defeat["_fired"] = {}
	if not (Js.g(defeat, "soundQ")):
		defeat["soundQ"] = []
	var fire := func(k: Variant, cond: Variant, ev: Variant) -> void:
		if not (cond) or Js.g(defeat, "_fired").has(k):
			return
		Js.g(defeat, "_fired")[k] = true
		Js.g(defeat, "soundQ").append(ev)
	
	# Phase 1 — breach: rising base-hits, wind.
	fire.call("windOn", elapsed > 50.0, {t = "windStart", intensity = 0.6})
	var _t2: Array = [400.0, 1200.0, 2200.0, 3100.0, 3900.0, 4500.0]
	for i_i: int in len(_t2):
		var i: float = i_i
		var tm: Variant = _t2[i_i]
		fire.call("bhit" + Canvas2D.s(i), elapsed > tm, {t = "bhit"})
	# The fight brings its own.
	CineFight.sound(defeat, "defeat", battle(), elapsed)
	var i := 0.0
	# Phase 4 — silence: zombie groans drift in.
	var _t4: Array = [19500.0, 20800.0, 22200.0, 23300.0]
	for i_i: int in len(_t4):
		i = i_i
		var tm: Variant = _t4[i_i]
		fire.call("groan" + Canvas2D.s(i), elapsed > tm, {t = "groan", now = elapsed, zt = "walker"})
	for k in SOUNDS.size():
		fire.call("s%d" % k, elapsed > float(SOUNDS[k][0]), SOUNDS[k][1])
	# Final wind-down
	fire.call("windOff", elapsed > (DEFEAT_DURATION - 800.0), {t = "windStop"})

# Per-defender scripted voice lines.
static func schedule_defender_voices(defeat: Dictionary, elapsed: float, now: float) -> void:
	if not (Js.g(defeat, "_vfired")):
		defeat["_vfired"] = {}
	var _t5: Array = DEFENDERS
	for i_i: int in len(_t5):
		var i: float = i_i
		var d: Variant = _t5[i_i]
		var k: String = "voice" + Canvas2D.s(i)
		if Js.g(defeat, "_vfired").has(k):
			continue
		if elapsed < Js.g(d, "hurtAt"):
			continue
		Js.g(defeat, "_vfired")[k] = true
		CineRadio.push_radio(defeat, "defeat", {line = Js.g(d, "line"), urgent = Js.truthy(Js.g(d, "urgent")), pitch = Ent.pick_voice_pitch(Js.g(d, "name"), "recruit"), cooldown = 50.0}, now)

# ── The fight ──────────────────────────────────────────────────

static func battle() -> CineFight:
	return CineFight.plan("defeat", func() -> CineFight:
		var F := CineFight.new()
		F.level = 0.7
		F.reach = 860.0
		for i in DEFENDERS.size():
			var d: Dictionary = DEFENDERS[i]
			F.gun({x = d["x"], y = World.lane_y(d["lane"]), sc = World.lane_sc(d["lane"]), w = d["weapon"], name = d["name"], who = {id = i + 1}, both = i < 2,
				burst = [140.0, 3, 760.0] if d["weapon"] == "rifle" else [1500.0, 1, 0.0] if d["weapon"] == "sniper" else [1050.0, 1, 0.0],
				from = 250.0, dry = DRY_AT if i == 0 else INF, blade = i == 0})
		for k: Dictionary in KILLERS:
			var d: Dictionary = DEFENDERS[k["on"]]
			var sc := World.lane_sc(d["lane"])
			var v := 0.105 if k["type"] == "runner" else 0.036
			# There as he cries out; from the street, or from the breach.
			var due := float(d["hurtAt"]) - 120.0
			var from: float = 940.0 if float(k["dir"]) < 0.0 else BREACH_X
			var rise := 0.0 if float(k["dir"]) < 0.0 else 900.0
			var way := absf(from - float(d["x"])) - 25.0 * sc
			var at := due - way / v - rise
			if at < 0.0:
				from += at * v
				at = 0.0
			F.foe({id = k["id"], type = k["type"], x = from, y = World.lane_y(d["lane"]) + (8.0 if int(d["lane"]) == 2 else 1.0), sc = sc, dir = k["dir"], v = v, at = at, rise = rise, prey = k["on"], lag = float(d["fallAt"]) - due})
		for i in INSIDE.size():
			F.foe({id = CineCast.crowd(20 + i), x = BREACH_X - 6.0, y = World.lane_y(0) - 2.0, sc = World.lane_sc(0), dir = 1.0, v = 0.010, at = float(INSIDE[i]) - 900.0, rise = 900.0, hp = 2})
		F.foe({id = 5, x = 420.0, y = World.lane_y(0), sc = World.lane_sc(0), v = 0.05, at = 12600.0, stop = float(DEFENDERS[0]["x"]) + 32.0, then = "attack", cut = CUT_AT})
		# The rest of the horde: more than they have rounds for.
		for i in CineAir.few(42):
			var lane := i % 3
			var type := "tank" if i % 13 == 9 else "runner" if i % 6 == 4 else "walker"
			F.foe({id = CineCast.crowd(i), type = type, x = 600.0 + i * 27.0 if i < 12 else 950.0, y = World.lane_y(lane) + (8.0 if lane == 2 else (i % 2) * 3.0), sc = World.lane_sc(lane), at = 0.0 if i < 12 else (i - 11) * 480.0,
				v = 0.026 if type == "tank" else 0.060 if type == "runner" else 0.026 + 0.010 * CineAir.rnd(i, 3), hp = 9 if type == "tank" else 3, stop = WX + 170.0 + i * 11.0})
		return F.solve())


## Fires that spread inside the perimeter, and the breach itself.
static func _breach(ci: CanvasItem, v: Transform2D, at: float, now: float) -> void:
	ci.draw_set_transform_matrix(v)
	if at > BREACH_AT:
		var k := CineAir.ease_out((at - BREACH_AT) / 300.0)
		var x := BREACH_X
		var hole := PackedVector2Array()
		for i in 15:
			var a := -PI + PI * i / 14.0
			var r := (30.0 + 8.0 * CineAir.rnd(i, 9)) * k
			hole.append(Vector2(x + cos(a) * r, GY - 34.0 * k + sin(a) * r * 1.35))
		hole.append(Vector2(x + 34 * k, GY + 2))
		hole.append(Vector2(x - 34 * k, GY + 2))
		ci.draw_colored_polygon(hole, Color(0.03, 0.015, 0.012))
		var ring := hole.slice(0, 15)
		ci.draw_polyline(ring, Color(0.80, 0.30, 0.10, 0.6), 2.2, true)
		Scenery.light(ci, Vector2(x, GY - 26), 60 * k, 56 * k, Color(1.0, 0.36, 0.10, 0.55 * CineAir.flick(now)))
		CineAir.fire_row(ci, x - 24, x + 26, GY - 2, 40 * k, now, 3.0, 3)
	var grow := clampf((at - 6000.0) / 6000.0, 0.0, 1.0)
	for i in 5:
		if grow <= i / 5.0:
			continue
		var fx: float = [WX - 50.0, WX - 10.0, WX + 44.0, WX + 112.0, WX + 184.0][i]
		var h := (34.0 + 12.0 * (i % 2)) * minf(1.0, (grow - i / 5.0) * 5.0)
		CineAir.fire_glow(ci, Vector2(fx, GY - 20), 60, 46, now + i * 500, 0.5)
		CineAir.fire_row(ci, fx - 11, fx + 11, GY - 70, h, now, i * 1.9, 2)
		Scenery.smoke(ci, Vector2(fx, GY - 80), Vector2(fx + 40, GY - 330), 18, 90, 60, now, i, Color(0.42, 0.18, 0.08, 0.6), Color(0.07, 0.05, 0.05, 0.7))


static func _fight(st: CineStage, at: float, ms: float, now: float) -> void:
	for h: float in HITS:
		st.jolt(at - h, 7.0, 460.0)
	var hp := maxf(0.01, 1.0 - at / 12000.0)
	st.siege("defeat", now, hp, null, func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		# The whole horizon burns.
		for i in 5:
			Scenery.light(ci, Vector2(120 + i * 200, World.GY - 70), 210, 90, Color(1.0, 0.24, 0.06, 0.22 * CineAir.flick(now, i)))
		CineAir.bank(ci, Rect2(-30, 40, 960, 230), now, 620, 26, Color(0.34, 0.09, 0.05), 0.55, Scenery.CLOUDS))
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		_breach(ci, v, at, now)
		# Dust shaken out of the wall by every blow.
		for h: float in HITS:
			var a := (at - h) / 1100.0
			if a > 0.0 and a < 1.0:
				for i in 5:
					var r := 14.0 + 46.0 * a
					var k := 0.40 * (1.0 - a)
					ci.draw_texture_rect(Scenery.soft(), Rect2(WX - 10 + i * 4 + 30 * a - r, GY - 150 + i * 34 + 24 * a - r, r * 2, r * 2), false, Color(0.55 * k, 0.40 * k, 0.32 * k, k)))
	st.act(func(ci: CanvasItem, v: Transform2D) -> void: CineFight.play(ci, v, battle().cast(at, now)), 1.0, -2.0)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.embers(ci, Rect2(-20, 20, 940, 520), now, 30 + int(50 * minf(1.0, at / 12000.0)), 1.6, 1.0), 0.0)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 7, 1080, -160, 500, 565, 90, 5200, Color(0.17, 0.07, 0.06, 0.55)), 1.3)
	var war := minf(1.0, at / 9000.0)
	st.grade({ambient = lerpf(0.60, 0.44, war), tint = Vector3(1.0, 0.68, 0.64), moon = 0.35, scatter = 0.26, vignette = 0.62, sat = 1.04, bloom = 0.65,
		flash = 0.06 * maxf(0.0, 1.0 - fposmod(ms, 1900.0) / 90.0)})
	for f: Dictionary in Background.CITY_FIRES:
		st.light(Vector2(f["x"], f["y"]), 240, 0.5 * CineAir.flick(now, float(f["x"])), FIRE)
	for f: Dictionary in Background.STREET_FIRES:
		st.light(Vector2(f["x"], float(f["y"]) - 8), 170, 0.6 * CineAir.flick(now, float(f["x"])), FIRE)
	if at > BREACH_AT:
		st.light(Vector2(WX - 30, GY - 40), 260, 1.2 * CineAir.flick(now, 1.0), FIRE)
	for i in 5:
		if clampf((at - 6000.0) / 6000.0, 0.0, 1.0) > i / 5.0:
			st.light(Vector2([WX - 50.0, WX - 10.0, WX + 44.0, WX + 112.0, WX + 184.0][i], GY - 84), 150, 0.75 * CineAir.flick(now, i), FIRE)
	battle().lights(st, at, 1.0, 170.0)


# ── The beats ──────────────────────────────────────────────────

static func _shot(st: CineStage, at: float, now: float) -> void:
	# The wall under the blows; along the line; in on Alpha; back.
	var a := CineAir.ease(at / 5000.0)
	var b := CineAir.ease((at - 5000.0) / 2600.0)
	var c := CineAir.ease((at - 11800.0) / 3400.0)
	var centre := Vector2(lerpf(356, 414, a), lerpf(300, 282, a)).lerp(Vector2(392, 300), b).lerp(Vector2(246, 352), c)
	st.camera(centre, lerpf(lerpf(lerpf(1.26, 1.10, a), 1.22, b), 2.05 + 0.10 * clampf((at - 15200.0) / 3800.0, 0.0, 1.0), c))
	st.handheld(now, lerpf(1.3, 2.0, b))
	if c > 0.4 and at < DRY_AT:
		st.jolt(at - float(CineFight.last_round(battle().guns[0], at).get("t", -1e9)), 2.6, 160.0)


static func _aftermath(st: CineStage, ms: float, now: float) -> void:
	# The fires are low, the moon is out, the dead have the street.
	st.camera(Vector2(lerpf(300, 420, CineAir.ease(ms / 4000.0)), lerpf(326, 292, CineAir.ease(ms / 4000.0))), lerpf(1.62, 1.16, CineAir.ease(ms / 4000.0)))
	st.handheld(now, 0.5)
	st.siege("defeat", now, 0.01, "night")
	st.back(func(ci: CanvasItem, v: Transform2D) -> void: _breach(ci, v, 9000.0, now))
	# The same street, the same bodies, the same dead.
	st.act(func(ci: CanvasItem, v: Transform2D) -> void: CineFight.play(ci, v, battle().cast(19000.0 + ms, now)), 1.0, -2.0)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.bank(ci, Rect2(-20, 330, 940, 170), now, 620, 14, Color(0.34, 0.30, 0.34), 0.42)
		CineAir.ash(ci, now, 90, Color(0.58, 0.54, 0.54), 0.6, 20.0)
		CineAir.embers(ci, Rect2(60, 200, 400, 300), now, 16, 0.6, 0.8), 0.0)
	var k := CineAir.ease(ms / 1500.0)
	st.grade({ambient = lerpf(0.50, 0.30, k), tint = Vector3(0.70, 0.70, 0.95), moon = 0.9, scatter = 0.36, vignette = 0.74, sat = 0.74})
	st.light(Vector2(WX - 30, GY - 40), 260, 0.9 * CineAir.flick(now, 1.0), FIRE)
	st.light(Vector2(WX + 112, GY - 84), 150, 0.4 * CineAir.flick(now, 3.0), FIRE)
	st.light(Vector2(520, 60), 620, 0.30, Lighting.MOON)
	var g := st.hud
	var sh := g.linear_gradient(0.0, 0.0, 0.0, 320.0)
	sh.add_stop(0.0, Color(0, 0, 0, 0.78 * k))
	sh.add_stop(0.72, Color(0, 0, 0, 0.55 * k))
	sh.add_stop(1.0, Color(0, 0, 0, 0.0))
	g.fill_style = sh
	g.fill_rect(0.0, 0.0, CW, 320.0)
	CineTitles.card(g, I18n.t("FORT OMEGA HAS FALLEN"), 138.0, 40.0, Color("#ead7ae"), Color("#c8281c"), ms - 500.0, [
		[I18n.t("THEY HELD UNTIL THE LAST ROUND"), 13.0, Color("#d8d2bc"), 1400.0, 190.0],
		[I18n.t("— no relief ever came —"), 11.0, Color("#d79c86"), 2500.0, 214.0]])


# ── Coda: the operations room ──────────────────────────────────
const COMMAND_LINES := [{at = 1200.0, speaker = "Command", pitch = "low", text = "Fort Omega, this is Central Command. Report your status."}, {at = 5000.0, speaker = "Command", pitch = "low", text = "Fort Omega, do you copy. Over."}, {at = 8500.0, speaker = "Command", pitch = "low", text = "All callsigns be advised — Fort Omega has gone dark."}, {at = 12000.0, speaker = "Command", pitch = "low", text = "God help them."}]


## Two big screens on the far wall: the sector and the radio desk.
const MAP := Rect2(286, 74, 330, 216)
const COMMS := Rect2(640, 74, 214, 216)
const LOST_AT := 8500.0


static func _room(p: Scenery.Pen) -> void:
	p.surf(Scenery.CONCRETE, -60, -20, 1020, 400, Color("#2b322f"), Vector2(0, 30))
	p.vgrad(-60, -20, 1020, 120, Color(0, 0, 0, 0.75), Color(0, 0, 0, 0))
	# Pipes, a cable tray, ribs of the vault.
	for x: float in [-20.0, 250.0, 626.0, 872.0]:
		p.rect(x - 1, -20, 22, 400, Color(0.02, 0.025, 0.025))
		p.surf(Scenery.STEEL, x, -20, 20, 400, Color("#39423f"), Vector2(x, 0))
		p.rect(x, -20, 1.2, 400, Color(0.6, 0.9, 0.75, 0.22))
	for y: float in [48.0, 58.0]:
		p.rect(-60, y - 1, 1020, 6, Color(0.02, 0.025, 0.025))
		p.rect(-60, y, 1020, 4, Color("#4a4f46"))
	p.surf(Scenery.STEEL, -60, 326, 1020, 60, Color("#29302e"))
	p.rect(-60, 326, 1020, 1.4, Color(0.6, 0.9, 0.75, 0.25))
	# Left: a board with the shifts, a clock, a lamp that is off.
	p.rect(36, 96, 176, 128, Color(0.02, 0.025, 0.025))
	p.surf(Scenery.PLASTER, 39, 99, 170, 122, Color("#6b6a58"))
	for i in 9:
		var q := Vector2(48 + (i % 3) * 54, 108 + int(i / 3.0) * 38)
		p.save()
		p.at(q.x, q.y, 1, 1, (CineAir.rnd(i, 3) - 0.5) * 0.12)
		p.rect(0, 0, 42, 30, Color("#b9b49c"))
		p.rect(4, 4, 24, 2, Color(0.1, 0.1, 0.1, 0.7))
		p.rect(4, 10, 34, 1.4, Color(0.1, 0.1, 0.1, 0.45))
		p.rect(4, 15, 30, 1.4, Color(0.1, 0.1, 0.1, 0.45))
		p.circ(21, 2, 2, Color("#a83024"))
		p.restore()
	# The screens' frames.
	for r: Rect2 in [MAP, COMMS]:
		p.glow(r.get_center().x, r.get_center().y, r.size.x * 0.75, r.size.y * 0.85, Color(0.16, 0.70, 0.36, 0.30))
		p.rect(r.position.x - 11, r.position.y - 11, r.size.x + 22, r.size.y + 22, Color(0.015, 0.02, 0.02))
		p.surf(Scenery.STEEL, r.position.x - 9, r.position.y - 9, r.size.x + 18, r.size.y + 18, Color("#343b38"))
		p.rect(r.position.x - 2, r.position.y - 2, r.size.x + 4, r.size.y + 4, Color(0.01, 0.015, 0.012))
		p.vgrad(r.position.x, r.position.y, r.size.x, r.size.y, Color("#0b2016"), Color("#071610"))
	_map(p, MAP)


static func _map(p: Scenery.Pen, r: Rect2) -> void:
	var ink := Color(0.22, 0.82, 0.44)
	p.save()
	p.at(r.position.x, r.position.y)
	for x in range(30, 330, 30):
		p.rect(x, 0, 0.8, 216, Color(ink, 0.12))
	for y in range(24, 216, 24):
		p.rect(0, y, 330, 0.8, Color(ink, 0.12))
	# Hills, the river, the ring road, blocks of the city.
	for c: Array in [[262, 168, 58], [70, 44, 40]]:
		for k in 4:
			var pts := PackedVector2Array()
			for i in 25:
				var a := TAU * i / 24.0
				var rr := float(c[2]) * (1.0 - k * 0.22) * (1.0 + 0.16 * sin(a * 3.0 + k) + 0.08 * sin(a * 7.0))
				pts.append(Vector2(clampf(float(c[0]) + cos(a) * rr * 1.25, 1, 329), clampf(float(c[1]) + sin(a) * rr * 0.8, 1, 215)))
			p.path(pts, 0.8, Color(ink, 0.26))
	var river := PackedVector2Array()
	for i in 34:
		river.append(Vector2(i * 10.0, 128 + sin(i * 0.34) * 26 + sin(i * 0.9) * 5))
	p.path(river, 5.0, Color(0.10, 0.42, 0.40, 0.45))
	p.path(PackedVector2Array([Vector2(0, 180), Vector2(60, 150), Vector2(142, 108), Vector2(232, 74), Vector2(330, 60)]), 2.0, Color(ink, 0.42))
	p.path(PackedVector2Array([Vector2(120, 216), Vector2(142, 108), Vector2(160, 0)]), 1.4, Color(ink, 0.34))
	var g := Skyline.rng(6)
	for i in 74:
		var a := g.randf() * TAU
		var d := pow(g.randf(), 0.7) * 72
		var q := Vector2(176 + cos(a) * d * 1.2, 92 + sin(a) * d * 0.8)
		if q.x > 4 and q.y > 14 and q.x < 316 and q.y < 206:
			p.rect(q.x, q.y, 4 + g.randf() * 9, 3 + g.randf() * 7, Color(ink, 0.10 + g.randf() * 0.16))
	p.text(8, 14, I18n.t("SECTOR 7-W  /  TACTICAL OVERLAY"), 9, Color(ink, 0.95), -1)
	for q: Array in [["SITE BRAVO — LOST", 212, 42], ["SITE ECHO — LOST", 226, 116], ["SITE NOVA — LOST", 176, 190]]:
		p.line(float(q[1]) - 13, float(q[2]) - 7, float(q[1]) - 5, float(q[2]) + 1, 1.6, Color(0.85, 0.20, 0.14, 0.75))
		p.line(float(q[1]) - 13, float(q[2]) + 1, float(q[1]) - 5, float(q[2]) - 7, 1.6, Color(0.85, 0.20, 0.14, 0.75))
		p.text(q[1], q[2], I18n.t(q[0]), 7.5, Color(0.85, 0.36, 0.28, 0.85), -1)
	p.restore()


## The desks in front of the screens, seen from behind the operators.
static func _desks(p: Scenery.Pen) -> void:
	p.rect(-80, 420, 1080, 160, Color(0.015, 0.02, 0.02))
	p.surf(Scenery.STEEL, -80, 424, 1080, 150, Color("#1d2422"))
	p.rect(-80, 424, 1080, 1.8, Color(0.4, 0.95, 0.6, 0.35))
	for i in 4:
		var x := 300.0 + i * 158.0
		p.poly(PackedVector2Array([Vector2(x, 368), Vector2(x + 78, 368), Vector2(x + 82, 424), Vector2(x - 4, 424)]), Color(0.015, 0.02, 0.02))
		p.surf(Scenery.STEEL, x + 2, 371, 74, 48, Color("#2a322f"))
		p.vgrad(x + 6, 374, 66, 40, Color("#0f3a22"), Color("#0a2416"))
		for k in 6:
			p.rect(x + 10, 379 + k * 5.6, 14 + 40 * CineAir.rnd(i * 7 + k, 2), 1.6, Color(0.30, 0.95, 0.52, 0.55))
		p.glow(x + 39, 392, 74, 52, Color(0.15, 0.8, 0.4, 0.22))
	for x: float in [262.0, 408.0, 720.0]:
		p.rect(x, 404, 20, 20, Color(0.015, 0.02, 0.02))
		p.rect(x + 2, 406, 16, 18, Color("#5b5448"))


static func _operations(st: CineStage, local: float, now: float) -> void:
	var lost := local > LOST_AT
	var since := local - LOST_AT
	var dim := CineAir.ease(since / 1500.0) if lost else 0.0
	st.camera(Vector2(lerpf(480, 446, CineAir.ease(local / 12000.0)), lerpf(258, 262, CineAir.ease(local / 12000.0))), lerpf(1.02, 1.12, CineAir.ease(local / 12000.0)))
	st.handheld(now, 0.6)
	st.plate("ops|room|" + Settings.lang, Rect2(-60, -20, 1020, 410), _room, 0.85, 1.25)
	var speaking := false
	for l: Dictionary in COMMAND_LINES:
		if local >= float(l["at"]) and local < float(l["at"]) + 4000.0:
			speaking = true
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		_screens(ci, local, now, speaking, lost)
		# Light of the screens in the smoke of the room.
		Scenery.light(ci, MAP.get_center(), 280, 190, Color(0.14, 0.62, 0.32, 0.30 * (1.0 - 0.6 * dim)))
		if lost:
			Scenery.light(ci, MAP.position + Vector2(74, 142), 150, 110, Color(1.0, 0.14, 0.08, 0.55 * maxf(0.0, 1.0 - since / 1400.0) + 0.10))
		CineAir.bank(ci, Rect2(-60, 240, 1020, 130), now, 560, 8, Color(0.20, 0.30, 0.26), 0.30), 0.85)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		_screen_text(ci, local, lost), 0.85)
	# The officer: he calls, listens, and at the end takes the news.
	var lk := Portrait.npc_look("command")
	lk["key"] = "cine|command"
	var bow := CineAir.ease((local - 9800.0) / 1500.0)
	var talk := speaking and fposmod(now, 300.0) < 150.0
	var mood := "blink" if fposmod(now, 3300.0) < 120.0 or bow > 0.75 else "aim" if lost else "calm"
	var o := {lean = 0.05 + 0.13 * bow, turn = 0.03 * sin(now / 900.0) + 0.42 * bow, mood = "shout" if talk and bow < 0.5 else mood, breath = sin(now / 900.0),
		near = Vector2(lerpf(8.0, 12.0, bow), lerpf(-7.0, 13.0, bow)), near_ang = lerpf(-1.5, 0.3, bow), near_hand = "cup",
		far = Vector2(13.0, 14.0), far_hand = "fist", far_ang = 0.2,
		held = func(ci: CanvasItem, h: Transform2D) -> void:
			var f := SpriteCache.frame("cine|handset", Rect2(-8, -5, 16, 10), func(g: VecCanvas) -> void:
				Paint.shape(g, [Vector2(-6.2, -2.4), Vector4(-3.6, -3.2, -2.8, -1.0), Vector2(2.8, -1.0), Vector4(3.6, -3.2, 6.2, -2.4), Vector4(6.8, 1.2, 4.2, 1.4), Vector2(-4.2, 1.4), Vector4(-6.8, 1.2, -6.2, -2.4)], Color("#23272a")), 3.0, true)
			LivePaint.blit(ci, f, h * Transform2D(0.2, Vector2(1.4, -0.8)))}
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineCast.puppet(ci, CineCast.at(v, 158, 446, 5.2), lk, o), 1.0, 5.0)
	st.plate("ops|desks", Rect2(-80, 360, 1080, 215), _desks, 1.1, 1.0)
	st.act(func(ci: CanvasItem, v: Transform2D) -> void: _operators(ci, v, local, now, lost), 1.1, 1.8)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void: _operator_rims(ci, v, local, now, lost, dim), 1.1)
	st.grade({ambient = 0.52 - 0.16 * dim, tint = Vector3(0.70, 0.96, 0.84), moon = 0.0, scatter = 0.36, vignette = 0.66, sat = 0.96, bloom = 0.7})
	st.light(MAP.get_center(), 460, (1.05 + 0.05 * sin(now / 60.0)) * (1.0 - 0.45 * dim), Vector3(0.35, 1.0, 0.58), 0.85)
	st.light(COMMS.get_center(), 280, 0.6 * (1.0 - 0.45 * dim), Vector3(0.35, 1.0, 0.58), 0.85)
	st.light(Vector2(60, 60), 260, 0.5, Vector3(1.0, 0.80, 0.55))
	# Their own screens, in front of the operators.
	for x: float in [340.0, 500.0, 816.0]:
		st.light(Vector2(x, 372), 120, 0.75 * (1.0 - 0.3 * dim), Vector3(0.40, 1.0, 0.62), 1.1)
	if lost:
		st.light(Vector2(330, 230), 380, 0.9 * maxf(0.15, 1.0 - since / 1600.0), Vector3(1.0, 0.20, 0.12), 0.85)


## What moves on the screens: the sweep, Fort Omega's mark, the trace of
## the voice, the log.
static func _screens(ci: CanvasItem, local: float, now: float, speaking: bool, lost: bool) -> void:
	var ink := Color(0.32, 1.0, 0.55)
	var m := MAP.position + Vector2(74, 142)
	# Range rings and the sweep around the city.
	var c := MAP.position + Vector2(176, 92)
	var a := fposmod(now / 1300.0, TAU)
	for i in 10:
		var q := a - i * 0.045
		var e := c + Vector2(cos(q) * 150.0, sin(q) * 150.0)
		var t := 1.0
		for lim: Array in [[e.x - c.x, MAP.end.x - c.x], [c.x - e.x, c.x - MAP.position.x], [e.y - c.y, MAP.end.y - c.y], [c.y - e.y, c.y - MAP.position.y]]:
			if float(lim[0]) > float(lim[1]):
				t = minf(t, float(lim[1]) / float(lim[0]))
		ci.draw_line(c, c.lerp(e, t), Color(ink.r * 0.3, ink.g * 0.3, ink.b * 0.3, 0.0) * (1.0 - i / 10.0), 2.0)
	if not lost:
		var p := fposmod(now / 1100.0, 1.0)
		ci.draw_arc(m, 5.0 + 24.0 * p, 0, TAU, 28, Color(1.0, 0.45, 0.25, 0.9) * (1.0 - p), 1.4, true)
		ci.draw_circle(m, 5.0, Color(1.0, 0.36, 0.18))
		Scenery.light(ci, m, 26, 26, Color(1.0, 0.36, 0.16, 0.7))
	else:
		var u := minf(1.0, (local - LOST_AT) / 260.0)
		for s: float in [-1.0, 1.0]:
			ci.draw_line(m + Vector2(-9, -9 * s) * (1.6 - 0.6 * u), m + Vector2(9, 9 * s) * (1.6 - 0.6 * u), Color(0.95, 0.18, 0.12), 3.2, true)	# Radio desk.
	var o := COMMS.position
	if speaking and fposmod(now, 600.0) < 380.0:
		ci.draw_circle(o + Vector2(COMMS.size.x - 14, 13), 3.4, Color(1.0, 0.30, 0.20))
	var pts := PackedVector2Array()
	var x := 8.0
	while x <= COMMS.size.x - 8.0:
		var amp := (sin(x * 0.09 + now * 0.012) * 11.0 + sin(x * 0.23 + now * 0.021) * 7.0) * (0.55 + 0.45 * sin(now / 130.0)) if speaking else sin(x * 0.05 + now * 0.002) * 1.2 + (CineAir.rnd(int(x), int(now / 60.0)) - 0.5) * 1.6
		pts.append(o + Vector2(x, 46.0 + amp * sin(PI * x / COMMS.size.x)))
		x += 3.0
	ci.draw_polyline(pts, Color(ink, 0.30), 4.0, true)
	ci.draw_polyline(pts, ink if speaking else Color(ink * 0.45, 1.0), 1.4, true)
	for r: Rect2 in [MAP, COMMS]:
		var yy := r.position.y
		while yy < r.end.y:
			ci.draw_rect(Rect2(r.position.x, yy, r.size.x, 1), Color(0, 0, 0, 0.16))
			yy += 3.0


## Their lettering (glyphs need the plain material).
static func _screen_text(ci: CanvasItem, local: float, lost: bool) -> void:
	var ink := Color(0.32, 1.0, 0.55)
	var f := Style.regular()
	var o := COMMS.position
	ci.draw_string(Style.bold(), MAP.position + Vector2(88, 146), "FORT OMEGA", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.94, 0.88) if not lost else Color(0.80, 0.42, 0.36))
	ci.draw_string(Style.bold(), o + Vector2(10, 17), I18n.t("COMMS"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)
	var y := 86.0
	for l: Dictionary in COMMAND_LINES:
		var t2 := local - float(l["at"])
		if t2 < 0.0:
			break
		var shown := ("> " + I18n.t(l["text"])).substr(0, int(t2 / 32.0) + 2)
		for ln: String in _wrap(shown, 32):
			ci.draw_string(f, o + Vector2(10, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.60, 1.0, 0.70))
			y += 12.0
		y += 5.0


static func _wrap(s: String, n: int) -> PackedStringArray:
	var out := PackedStringArray()
	while s.length() > n:
		var cut := s.rfind(" ", n)
		if cut <= 0:
			cut = n
		out.append(s.substr(0, cut))
		s = "  " + s.substr(cut).strip_edges(true, false)
	out.append(s)
	return out


## The operators' colours: their own light comes from the screens.
const CLOTH := [Color("#2c3a34"), Color("#343a30"), Color("#2a363c")]
const HAIR := [Color("#2a211b"), Color("#17181a"), Color("#4a3a28")]


## An operator from behind, painted once: chair, shirt with its yoke and
## epaulettes, neck. Origin at the collar.
static func _op_body(i: int) -> SpriteCache.Frame:
	return SpriteCache.frame("cine|op|%d" % i, Rect2(-60, -44, 120, 116), func(g: VecCanvas) -> void:
		var cloth: Color = CLOTH[i]
		var sh := 40.0 if i != 1 else 36.0
		# Neck and ears' shadow under the hair.
		Paint.shape(g, [Vector2(-9, -30), Vector2(9, -30), Vector4(9, -12, 14, -6), Vector2(-14, -6), Vector4(-9, -12, -9, -30)], Color("#8a6448"))
		# Shirt: the slope of the shoulders, the arms going to the desk.
		Paint.shape(g, [Vector2(-13, -11), Vector4(-17, -3, -sh + 6, 3), Vector4(-sh - 5, 7, -sh - 6, 22), Vector4(-sh - 12, 44, -sh - 5, 70), Vector2(sh + 5, 70), Vector4(sh + 12, 44, sh + 6, 22), Vector4(sh + 5, 7, sh - 6, 3), Vector4(17, -3, 13, -11), Vector4(0, -5, -13, -11)], cloth)
		# Sleeves, yoke, the crease of the spine.
		for s: float in [-1.0, 1.0]:
			Humanoid._curve(g, Vector2(s * (sh - 3), 9), Vector2(s * (sh - 9), 30), Vector2(s * (sh - 5), 70), Color(0, 0, 0, 0.45), 1.6)
			Humanoid._curve(g, Vector2(s * 4, 13), Vector2(s * 20, 17), Vector2(s * (sh - 5), 10), Color(0, 0, 0, 0.35), 1.1)
			Humanoid._curve(g, Vector2(s * 17, 34), Vector2(s * 10, 46), Vector2(s * 19, 60), Color(0, 0, 0, 0.28), 1.3)
			Paint.shape(g, [Vector2(s * 18, -2.5), Vector2(s * (sh - 7), 2.5), Vector2(s * (sh - 8), 7.5), Vector2(s * 18, 3)], cloth.lightened(0.14))
		Humanoid._curve(g, Vector2(0, 12), Vector2(1.5, 34), Vector2(0, 70), Color(0, 0, 0, 0.30), 1.2)
		# Collar.
		Paint.shape(g, [Vector2(-14, -13), Vector4(0, -5, 14, -13), Vector2(15, -7), Vector4(0, 2, -15, -7)], cloth.lightened(0.08))
		# The chair's back.
		Paint.shape(g, [Vector2(-25, 34), Vector4(0, 28, 25, 34), Vector2(28, 72), Vector2(-28, 72)], Color("#1b2020")), 2.0, true)


## His head from behind, `on` = the headset is worn.
static func _op_head(i: int, on: bool) -> SpriteCache.Frame:
	return SpriteCache.frame("cine|ophead|%d|%s" % [i, on], Rect2(-30, -36, 60, 64), func(g: VecCanvas) -> void:
		for s: float in [-1.0, 1.0]:
			Paint.shape(g, [Vector2(s * 14, -4), Vector4(s * 20, -7, s * 19, 1), Vector4(s * 18, 8, s * 14, 7)], Color("#a87a58"))
		Paint.shape(g, [Vector2(-10, 20), Vector4(-15, 10, -15.5, -4), Vector4(-16, -23, 0, -24), Vector4(16, -23, 15.5, -4), Vector4(15, 10, 10, 20), Vector4(0, 24, -10, 20)], Color("#a87a58"))
		var hair: Color = HAIR[i]
		var nape: float = [9.0, 13.0, 17.0][i]
		Paint.shape(g, [Vector2(-12.5, nape), Vector4(-17, 3, -16.6, -6), Vector4(-16.5, -25.5, 0, -25.5), Vector4(16.5, -25.5, 16.6, -6), Vector4(17, 3, 12.5, nape), Vector4(0, nape + 5, -12.5, nape)], hair)
		for k in 5:
			var x := -10.0 + k * 5.0
			Humanoid._curve(g, Vector2(x * 0.5, -23), Vector2(x * 1.35, -8), Vector2(x, nape), hair.lightened(0.16), 0.9)
		if on:
			g.stroke_style = Color("#0c0f0f")
			g.line_width = 5.0
			g.begin_path()
			g.move_to(-18, -3)
			g.bezier_to(-19, -31, 19, -31, 18, -3)
			g.stroke()
			g.stroke_style = Color("#59625e")
			g.line_width = 2.0
			g.begin_path()
			g.move_to(-17.5, -5)
			g.bezier_to(-18.5, -31, 18.5, -31, 17.5, -5)
			g.stroke()
			for s: float in [-1.0, 1.0]:
				Paint.shape(g, [Vector2(s * 15, -9), Vector4(s * 24, -10, s * 24, 0), Vector4(s * 24, 10, s * 15, 9)], Color("#39423f"))
				Humanoid._curve(g, Vector2(s * 21, -5), Vector2(s * 22.5, 0), Vector2(s * 21, 5), Color(0.45, 0.95, 0.65, 0.8), 1.1), 2.0, true)


## Three operators from behind, lit by their screens: a green edge on the
## side the light comes from.
static func _operators(ci: CanvasItem, v: Transform2D, local: float, now: float, lost: bool) -> void:
	for i in 3:
		var x: float = [352.0, 512.0, 806.0][i]
		var y := 414.0 + sin(now / 1100.0 + i * 2.0) * 0.8
		# One after the other they take the headset off when the name goes red.
		var off := CineAir.ease((local - LOST_AT - 700.0 - i * 350.0) / 700.0) if lost else 0.0
		var body := v * Transform2D(0.012 * sin(now / 1900.0 + i), Vector2(x, y))
		LivePaint.blit(ci, _op_body(i), body)
		var tilt := 0.13 * off * (1.0 if i % 2 else -1.0) + 0.03 * sin(now / 1500.0 + i * 1.7)
		LivePaint.blit(ci, _op_head(i, off < 0.5), v * Transform2D(tilt, Vector2(x, y - 38.0 + 6.0 * off)))


## The light of the screens along their outline (a `back` layer).
static func _operator_rims(ci: CanvasItem, v: Transform2D, local: float, now: float, lost: bool, dim: float) -> void:
	for i in 3:
		var x: float = [352.0, 512.0, 806.0][i]
		var y := 414.0 + sin(now / 1100.0 + i * 2.0) * 0.8
		var off := CineAir.ease((local - LOST_AT - 700.0 - i * 350.0) / 700.0) if lost else 0.0
		var sh := 40.0 if i != 1 else 36.0
		# The map is to the left of the last one, over the others.
		var side := [0.35, -0.1, -1.0][i] as float
		for s: float in [-1.0, 1.0]:
			var k := clampf(0.55 + 0.45 * s * side, 0.0, 1.0) * (1.0 - 0.5 * dim)
			var c := Color(0.30 * k, 0.95 * k, 0.52 * k, 0.0)
			ci.draw_set_transform_matrix(v * Transform2D(0.0, Vector2(x, y)))
			ci.draw_polyline_colors(PackedVector2Array([Vector2(s * 15, -5), Vector2(s * (sh - 8), 1.5), Vector2(s * (sh + 2), 8), Vector2(s * (sh + 6.5), 24), Vector2(s * (sh + 9), 46)]), PackedColorArray([Color(0, 0, 0, 0), c, c, c * 0.5, Color(0, 0, 0, 0)]), 1.7, true)
			var tilt := 0.13 * off * (1.0 if i % 2 else -1.0) + 0.03 * sin(now / 1500.0 + i * 1.7)
			ci.draw_set_transform_matrix(v * Transform2D(tilt, Vector2(x, y - 38.0 + 6.0 * off)))
			var arc := PackedVector2Array()
			var cols := PackedColorArray()
			for q in 9:
				var a := -PI / 2.0 + s * (0.15 + q * 0.17)
				arc.append(Vector2(cos(a) * 16.8, sin(a) * 18.5 - 6.8))
				cols.append(c * sin((q + 0.5) / 9.0 * PI))
			ci.draw_polyline_colors(arc, cols, 1.6, true)
	ci.draw_set_transform_matrix(v)


# TTS firing for the command coda — fires each line once when its
# at-offset becomes active.
static func schedule_command_voices(defeat: Dictionary, ph: Dictionary) -> void:
	if not (Js.g(defeat, "_cvfired")):
		defeat["_cvfired"] = {}
	if Js.g(ph, "name") != "command":
		return
	var local: Variant = Js.g(ph, "local")
	var _t23: Array = COMMAND_LINES
	for i_i: int in len(_t23):
		var i: float = i_i
		var l: Variant = _t23[i_i]
		if Js.g(defeat, "_cvfired").has(i):
			continue
		if local < Js.g(l, "at"):
			continue
		Js.g(defeat, "_cvfired")[i] = true
		if not Cine.rehearsing:
			Audio.speak(Js.g(l, "text"), {}, {npc = "command", pitch = Js.g(l, "pitch")})

# ── Public entry ───────────────────────────────────────────────

static func draw(st: CineStage, defeat: Dictionary, now: float) -> void:
	var elapsed: float = maxf(0.0, now - float(defeat["startedAt"]))
	schedule_defeat_audio(defeat, elapsed)
	schedule_defender_voices(defeat, elapsed, now)
	var ph: Dictionary = phase_at(minf(elapsed, DEFEAT_DURATION - 1.0))
	schedule_command_voices(defeat, ph)
	var local: float = ph["local"]
	var g := st.hud
	var red := Color("#ff5a44")
	match str(ph["name"]):
		"breach", "overrun", "lastStand":
			_shot(st, elapsed, now)
			_fight(st, elapsed, local, now)
			var dur := float(PHASES[ph["name"]]["end"]) - float(PHASES[ph["name"]]["start"])
			if ph["name"] == "breach":
				CineTitles.caption(g, I18n.t("THE WALL IS BREACHED"), I18n.t("— hostile contact at the gate —"), red, Color("#ffb49a"), local - 300.0, dur - 400.0)
			elif ph["name"] == "overrun":
				CineTitles.caption(g, I18n.t("PERIMETER OVERRUN"), I18n.t("— last positions, last bullets —"), red, Color("#ffb49a"), local - 200.0, dur - 400.0)
			else:
				CineTitles.caption(g, I18n.t("LAST STAND"), I18n.t("— one rifle, one mag, one wall —"), Color("#ffb04c"), Color("#ffd49a"), local - 200.0, dur - 500.0)
				# Blood in the eyes as he goes down.
				CineTitles.black(g, 0.5 * CineAir.ease((elapsed - 16800.0) / 900.0), Color("#5a0806"))
				CineTitles.black(g, CineAir.ease((elapsed - 18200.0) / 800.0))
		"silence":
			_aftermath(st, local, now)
			CineTitles.black(g, 1.0 - local / 900.0)
			CineTitles.glitch(g, clampf((local - 3780.0) / 220.0, 0.0, 1.0), now)
		_:
			_operations(st, local, now)
			CineTitles.glitch(g, 1.0 - local / 320.0, now)
			var a := CineAir.ease((local - 11500.0) / 700.0)
			CineTitles.black(g, 0.70 * a)
			CineTitles.card(g, I18n.t("SECTOR 7-W — DARK"), 268.0, 26.0, Color("#ead7ae"), Color("#c8281c"), local - 11500.0, [
				[I18n.t("all units, all callsigns, no contact"), 11.0, Color("#d08466"), 600.0, 300.0]], false)
	CineTitles.black(g, 1.0 - (DEFEAT_DURATION - elapsed) / 260.0)
	CineTitles.letterbox(g, elapsed)
	if ph["name"] == "command":
		CineTitles.text(g, I18n.t("CENTRAL COMMAND  /  OPERATIONS ROOM"), 24.0, 24.0, 11.0, Color("#34d060"), 1.0, "left", 1.4)
	CineTitles.progress(g, elapsed / DEFEAT_DURATION, Canvas2D.rgba(214, 92, 70, 0.6))
	CineTitles.skip_button(g, defeat)
	CineRadio.panel(st, defeat, now)
