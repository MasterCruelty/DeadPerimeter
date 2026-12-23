class_name CineIntro
## Opening cinematic (story, timeline, texts and sounds of
## src/render/intro.js): fourteen shots over 50 s, from a quiet night in
## New Haven through the outbreak, the police line and the collapse to
## the convoy and Fort Omega. The shots are in intro_city.gd (1-5),
## intro_fall.gd (6-10) and intro_fort.gd (11-14).

const CW := float(World.CW)
const CH := float(World.CH)

const INTRO_DURATION := 50000.0

# ── Timeline ───────────────────────────────────────────────────

# ── Sounds that belong to no shot fired on screen: [ms, event] ──
const SOUNDS := [
	# Quiet night: two hands on the glass; steps, a growl, a grab.
	[2150.0, {t = "siren", level = 0.25}], [3000.0, {t = "thud", x = 560.0, level = 1.2}], [3060.0, {t = "groan", zt = "walker", x = 560.0}],
	[3700.0, {t = "step", x = 330.0}], [4250.0, {t = "step", x = 350.0}], [4800.0, {t = "step", x = 370.0}], [5350.0, {t = "step", x = 390.0}], [5900.0, {t = "step", x = 410.0}],
	[5450.0, {t = "groan", zt = "walker", x = 560.0}], [6000.0, {t = "crackle"}], [6480.0, {t = "zatk", x = 450.0}], [6540.0, {t = "scream", level = 0.55}], [6750.0, {t = "step", level = 1.2}],
	# Outbreak.
	[7050.0, {t = "loopStart", n = "crowd", level = 1.0, tc = 0.5}], [7100.0, {t = "scream", level = 0.8}], [7300.0, {t = "loopStart", n = "fire", level = 1.3, tc = 0.8}],
	[7550.0, {t = "zatk", x = 450.0}], [7900.0, {t = "bite", x = 450.0}], [8000.0, {t = "scream", level = 0.9}], [9420.0, {t = "fall", x = 420.0, level = 1.3}], [9800.0, {t = "bite", x = 420.0, level = 0.7}],
	[10600.0, {t = "scream", level = 1.0}], [11300.0, {t = "groan", zt = "runner", x = 750.0}], [12100.0, {t = "scream", level = 0.7}], [12900.0, {t = "groan", zt = "runner", x = 700.0}],
	[10700.0, {t = "step", level = 1.5}], [10960.0, {t = "step", level = 1.5}], [11220.0, {t = "step", level = 1.5}], [11480.0, {t = "step", level = 1.5}], [11740.0, {t = "step", level = 1.5}], [12000.0, {t = "step", level = 1.5}],
	[12260.0, {t = "step", level = 1.5}], [12520.0, {t = "step", level = 1.5}], [12780.0, {t = "step", level = 1.5}], [13040.0, {t = "step", level = 1.5}],
	[13800.0, {t = "scream", level = 0.9}], [14300.0, {t = "groan", zt = "walker", x = 600.0}], [14420.0, {t = "zatk", x = 600.0}], [14750.0, {t = "explosion", x = 600.0, level = 0.7}], [15000.0, {t = "scream", level = 0.7}], [15260.0, {t = "fall", x = 540.0}], [15400.0, {t = "siren", level = 0.4}],
	# The police line.
	[16000.0, {t = "loopStart", n = "crowd", level = 0.45, tc = 0.8}], [16300.0, {t = "siren", level = 0.8}], [20200.0, {t = "siren", level = 0.7}],
	[18560.0, {t = "reload", w = "pistol", dur = 1100.0}], [18700.0, {t = "groan", zt = "runner", x = 800.0}],
	[19700.0, {t = "say", line = "\"Hold the perimeter. Civilians evacuate west.\"", who = {name = "NHPD", pitch = "mid", urgent = true}}],
	[21000.0, {t = "groan", zt = "runner", x = 700.0}], [22000.0, {t = "scream", level = 0.5}],
	[23600.0, {t = "say", line = "\"…command, this is 0451. We can't hold.\"", who = {name = "0451", pitch = "high", urgent = true}}],
	[23800.0, {t = "zatk", x = 400.0}], [24450.0, {t = "zdie", zt = "walker", x = 640.0}], [24850.0, {t = "fall", x = 680.0}], [24850.0, {t = "bite", x = 440.0}], [25450.0, {t = "fall", x = 420.0, level = 1.3}], [25700.0, {t = "hdie", deep = 0.3, x = 420.0}],
	# It falls.
	[26400.0, {t = "cityHumStop"}], [26400.0, {t = "loopStop", n = "crowd", tc = 0.3}], [26500.0, {t = "windStart", intensity = 1.0}],
	[27200.0, {t = "crackle"}], [27700.0, {t = "groan", zt = "brute", x = 760.0}], [28200.0, {t = "crackle"}], [29240.0, {t = "reload", w = "rifle", dur = 900.0}],
	[29700.0, {t = "crackle"}], [30300.0, {t = "groan", zt = "walker", x = 540.0}], [31200.0, {t = "crackle"}],
	# The convoy.
	[31900.0, {t = "loopStop", n = "fire", tc = 1.0}], [32000.0, {t = "heliStart", intensity = 0.35}], [32000.0, {t = "loopStart", n = "engine", level = 0.8, tc = 0.8}],
	[33500.0, {t = "thud", x = 740.0, level = 1.4}], [33520.0, {t = "bhit", x = 740.0}], [34140.0, {t = "fall", x = 700.0}],
	[35500.0, {t = "loopStart", n = "engine", level = 1.4, tc = 0.2}], [35700.0, {t = "say", line = "\"All we have left, this is it.\"", who = {name = "Omega-7", pitch = "low"}}],
	[38000.0, {t = "heliStop"}], [38200.0, {t = "loopStop", n = "engine", tc = 0.5}],
	# Fort Omega.
	[38600.0, {t = "loopStart", n = "night", level = 1.3, tc = 1.0}], [39300.0, {t = "swap"}],
	[41350.0, {t = "shot", w = "sniper", x = 450.0}], [41400.0, {t = "zdie", zt = "walker", x = 460.0}], [41800.0, {t = "fall", x = 480.0, level = 0.5}], [42050.0, {t = "shell", x = 400.0}],
	[43200.0, {t = "titleSting"}], [45600.0, {t = "groan", zt = "walker", x = 850.0}], [47500.0, {t = "windStop"}],
]

const SHOTS := [{"from": 0.0, "to": 3500.0, "draw": "cafeDrinker", "banner": "normal"}, {"from": 3500.0, "to": 7000.0, "draw": "quietStreet", "banner": "normal"}, {"from": 7000.0, "to": 10500.0, "draw": "zombieBite", "banner": "panic"}, {"from": 10500.0, "to": 13500.0, "draw": "familyFleeing", "banner": "panic"}, {"from": 13500.0, "to": 16000.0, "draw": "streetChaos", "banner": "panic"}, {"from": 16000.0, "to": 19500.0, "draw": "copFiring", "banner": "police"}, {"from": 19500.0, "to": 23500.0, "draw": "policeLine", "banner": "police"}, {"from": 23500.0, "to": 26500.0, "draw": "copDragged", "banner": "police"}, {"from": 26500.0, "to": 29500.0, "draw": "lastDefender", "banner": "collapse"}, {"from": 29500.0, "to": 32000.0, "draw": "streetDead", "banner": "collapse"}, {"from": 32000.0, "to": 35500.0, "draw": "convoyWide", "banner": "convoy"}, {"from": 35500.0, "to": 38500.0, "draw": "convoyClose", "banner": "convoy"}, {"from": 38500.0, "to": 42500.0, "draw": "soldierAiming", "banner": "fortOmega"}, {"from": 42500.0, "to": 50000.0, "draw": "fortWide", "banner": "fortOmega"}]

static func find_shot(t: Variant) -> Variant:
	for s: Variant in SHOTS:
		if (t >= Js.g(s, "from")) and (t < Js.g(s, "to")):
			return s
	return Js.at(SHOTS, len(SHOTS) - 1.0)

# ── Audio scheduling (the shots seen on screen, and SOUNDS) ─────────
static func fire_once(intro: Dictionary, key: Variant, condition: bool, evt: Dictionary) -> void:
	if not (condition):
		return
	if Js.g(intro, "_fired").has(key):
		return
	Js.g(intro, "_fired")[key] = true
	Js.g(intro, "soundQ").append(evt)

static func schedule_intro_audio(intro: Dictionary, elapsed: float) -> void:
	if not (Js.g(intro, "_fired")):
		intro["_fired"] = {}
	if not (Js.g(intro, "soundQ")):
		intro["soundQ"] = []
	for i in SOUNDS.size():
		fire_once(intro, "s%d" % i, elapsed > float(SOUNDS[i][0]), SOUNDS[i][1])
	# The fights bring their own.
	CineFight.sound(intro, "cop", CineIntroFall.cop_fight(), elapsed - 16000.0)
	CineFight.sound(intro, "line", CineIntroFall.line_fight(), elapsed - 19500.0)
	CineFight.sound(intro, "last", CineIntroFall.last_fight(), elapsed - 26500.0)
	CineFight.sound(intro, "fort", CineIntroFort.fort_fight(), elapsed - 42500.0)
	for i in CineIntroFall.DRAG_SHOTS.size():
		fire_once(intro, "drag%d" % i, elapsed > 23500.0 + float(CineIntroFall.DRAG_SHOTS[i]), {t = "shot", w = "pistol", x = 470.0})
	# Backstop: kill any lingering loop at the very end.
	if elapsed >= INTRO_DURATION:
		fire_once(intro, "finalHum", true, {t = "cityHumStop"})
		fire_once(intro, "finalWind", true, {t = "windStop"})
		fire_once(intro, "finalHeli", true, {t = "heliStop"})

# ── Public entry ───────────────────────────────────────────────

## Where the story jumps in time or place the picture goes through black;
## the other cuts are hard.
const SCENE_CUTS := [7000.0, 16000.0, 26500.0, 32000.0, 38500.0]


static func draw(st: CineStage, intro: Dictionary, now: float) -> void:
	var elapsed: float = now - float(intro["startedAt"])
	schedule_intro_audio(intro, elapsed)
	var t_now := clampf(elapsed, 0.0, INTRO_DURATION - 1.0)
	var shot: Dictionary = find_shot(t_now)
	var from: float = shot["from"]
	var ms := t_now - from
	var dur := float(shot["to"]) - from
	var t := ms / dur
	match str(shot["draw"]):
		"cafeDrinker": CineIntroCity.cafe(st, t, ms, now)
		"quietStreet": CineIntroCity.street(st, t, ms, now)
		"zombieBite": CineIntroCity.bite(st, t, ms, now)
		"familyFleeing": CineIntroCity.family(st, t, ms, now)
		"streetChaos": CineIntroCity.chaos(st, t, ms, now)
		"copFiring": CineIntroFall.cop(st, t, ms, now)
		"policeLine": CineIntroFall.line(st, t, ms, now)
		"copDragged": CineIntroFall.dragged(st, t, ms, now)
		"lastDefender": CineIntroFall.defender(st, t, ms, now)
		"streetDead": CineIntroFall.dead(st, t, ms, now)
		"convoyWide": CineIntroFort.convoy(st, t, ms, now)
		"convoyClose": CineIntroFort.gunner(st, t, ms, now)
		"soldierAiming": CineIntroFort.aiming(st, t, ms, now)
		"fortWide": CineIntroFort.fort(st, t, ms, now)
	var g := st.hud
	if SCENE_CUTS.has(from):
		CineTitles.black(g, 1.0 - ms / 380.0)
	if SCENE_CUTS.has(shot["to"]):
		CineTitles.black(g, 1.0 - (dur - ms) / 260.0)
	_words(st, str(shot["draw"]), ms, dur)
	CineTitles.black(g, 1.0 - (INTRO_DURATION - elapsed) / 900.0)
	CineTitles.letterbox(g, elapsed)
	CineTitles.progress(g, elapsed / INTRO_DURATION, Canvas2D.rgba(190, 210, 170, 0.55))
	CineTitles.skip_button(g, intro)


static func _words(st: CineStage, shot: String, ms: float, dur: float) -> void:
	var g := st.hud
	var ember := Color("#ff6a4c")
	match shot:
		"cafeDrinker":
			CineTitles.caption(g, I18n.t("NEW HAVEN — POPULATION 2.4M"), I18n.t("03:17 LOCAL · MARCH 14"), Color("#cfe2f2"), Color("#8cc4f0"), ms - 250.0, dur - 300.0)
		"familyFleeing":
			CineTitles.caption(g, I18n.t("⚠ OUTBREAK CONFIRMED"), I18n.t("CITY POLICE DISPATCHED · ALL UNITS"), ember, Color("#ffb49a"), ms - 150.0, dur - 150.0)
		"policeLine":
			CineTitles.caption(g, I18n.t("NHPD — CONTAINMENT LINE"), I18n.t("\"Hold the perimeter. Civilians evacuate west.\""), Color("#86a8ff"), Color("#d2dcff"), ms - 150.0, dur - 150.0)
		"copDragged":
			CineTitles.quote(g, I18n.t("\"…command, this is 0451. We can't hold.\""), I18n.t("— containment line collapsing —"), Color("#e2e8ff"), Color("#ffb08e"), ms - 100.0, dur - 100.0)
		"streetDead":
			CineTitles.caption(g, I18n.t("CITY LOST — EVACUATION FAILED"), I18n.t("0.3% OF CIVILIANS EXTRACTED · MILITARY FALLS BACK"), ember, Color("#ffb49a"), ms - 100.0, dur - 100.0)
		"convoyWide":
			CineTitles.caption(g, I18n.t("ARMY RESERVE — CONVOY OMEGA-7"), I18n.t("EN ROUTE TO FORT OMEGA · ETA 02:14"), Color("#a8d49a"), Color("#a4dca0"), ms - 300.0, dur - 300.0)
		"convoyClose":
			CineTitles.quote(g, I18n.t("\"All we have left, this is it.\""), I18n.t("— last reinforcements inbound —"), Color("#e0efd8"), Color("#9ad49a"), ms - 100.0, dur - 100.0)
		"fortWide":
			var out := clampf((dur - ms) / 700.0, 0.0, 1.0)
			CineTitles.logo(st, 128.0, ms - 600.0, out)
			var k2 := clampf((ms - 2400.0) / 1100.0, 0.0, 1.0) * out
			var k3 := clampf((ms - 4200.0) / 1200.0, 0.0, 1.0) * out
			CineTitles.text(g, I18n.t("FORT OMEGA — THE LAST PERIMETER"), CW / 2.0, 206.0, 14.0, Color("#dcecff"), k2, "center", 2.4)
			CineTitles.text(g, I18n.t("12 SOLDIERS · ONE WALL · NO RELIEF"), CW / 2.0, 226.0, 11.0, Color("#a9e07c"), k2, "center", 1.6)
			CineTitles.text(g, I18n.t("DAY 1 · 23:47"), CW / 2.0, 254.0, 11.0, Color("#9ad0ff"), k3, "center", 1.6)
			CineTitles.text(g, I18n.t("— hold what you can —"), CW / 2.0, 272.0, 11.0, Color("#d6dcea"), k3, "center", 1.0, false)
