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
const SHOTS := [{"from": 0.0, "to": 3500.0, "draw": "cafeDrinker", "banner": "normal"}, {"from": 3500.0, "to": 7000.0, "draw": "quietStreet", "banner": "normal"}, {"from": 7000.0, "to": 10500.0, "draw": "zombieBite", "banner": "panic"}, {"from": 10500.0, "to": 13500.0, "draw": "familyFleeing", "banner": "panic"}, {"from": 13500.0, "to": 16000.0, "draw": "streetChaos", "banner": "panic"}, {"from": 16000.0, "to": 19500.0, "draw": "copFiring", "banner": "police"}, {"from": 19500.0, "to": 23500.0, "draw": "policeLine", "banner": "police"}, {"from": 23500.0, "to": 26500.0, "draw": "copDragged", "banner": "police"}, {"from": 26500.0, "to": 29500.0, "draw": "lastDefender", "banner": "collapse"}, {"from": 29500.0, "to": 32000.0, "draw": "streetDead", "banner": "collapse"}, {"from": 32000.0, "to": 35500.0, "draw": "convoyWide", "banner": "convoy"}, {"from": 35500.0, "to": 38500.0, "draw": "convoyClose", "banner": "convoy"}, {"from": 38500.0, "to": 42500.0, "draw": "soldierAiming", "banner": "fortOmega"}, {"from": 42500.0, "to": 50000.0, "draw": "fortWide", "banner": "fortOmega"}]

static func find_shot(t: Variant) -> Variant:
	for s: Variant in SHOTS:
		if (t >= Js.g(s, "from")) and (t < Js.g(s, "to")):
			return s
	return Js.at(SHOTS, len(SHOTS) - 1.0)

# ── Audio scheduling (re-aligned to the 45 s timeline) ─────────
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
	# Scene 1 (0-7s): quiet city hum.
	fire_once(intro, "hum", elapsed > 200.0, {t = "cityHum"})
	# Scene 2 (7-16s): panic — zombie bite hit + sustained screams.
	fire_once(intro, "biteHit", elapsed > 7400.0, {t = "zatk"})
	fire_once(intro, "scream1", elapsed > 7100.0, {t = "scream"})
	fire_once(intro, "scream2", elapsed > 8400.0, {t = "scream"})
	fire_once(intro, "scream3", elapsed > 10600.0, {t = "scream"})
	fire_once(intro, "scream4", elapsed > 12100.0, {t = "scream"})
	fire_once(intro, "scream5", elapsed > 13800.0, {t = "scream"})
	fire_once(intro, "scream6", elapsed > 15200.0, {t = "scream"})
	# Scene 3 (16-26.5s): police containment — sirens + sustained fire.
	fire_once(intro, "siren1", elapsed > 16100.0, {t = "siren"})
	fire_once(intro, "siren2", elapsed > 17800.0, {t = "siren"})
	fire_once(intro, "siren3", elapsed > 20200.0, {t = "siren"})
	fire_once(intro, "siren4", elapsed > 22500.0, {t = "siren"})
	# Cop firing close-up: 4 quick pistol shots up front
	var _t24: Array = [16200.0, 16500.0, 16800.0, 17100.0, 17400.0, 17700.0, 18000.0, 18400.0]
	for i_i: int in len(_t24):
		var i: float = i_i
		var tm: Variant = _t24[i_i]
		fire_once(intro, "gunNear" + Canvas2D.s(i), elapsed > tm, {t = "shot", w = "pistol"})
	# Police line wider: mixed fire
	var _t25: Array = [19700.0, 20100.0, 20500.0, 20900.0, 21300.0, 21700.0, 22100.0, 22500.0, 22900.0, 23300.0]
	for i_i: int in len(_t25):
		var i: float = i_i
		var tm: Variant = _t25[i_i]
		fire_once(intro, "gunWide" + Canvas2D.s(i), elapsed > tm, {t = "shot", w = ("shotgun" if (fmod(i, 3.0)) == 0.0 else ("rifle" if (fmod(i, 2.0)) == 0.0 else "pistol"))})
	# Cop dragged — his pistol firing wildly + final scream
	var _t26: Array = [23700.0, 24100.0, 24500.0, 24900.0, 25300.0, 25700.0, 26100.0]
	for i_i: int in len(_t26):
		var i: float = i_i
		var tm: Variant = _t26[i_i]
		fire_once(intro, "gunDrag" + Canvas2D.s(i), elapsed > tm, {t = "shot", w = "pistol"})
	fire_once(intro, "screamP1", elapsed > 24200.0, {t = "scream"})
	fire_once(intro, "screamP2", elapsed > 25800.0, {t = "scream"})
	# Scene 4 (26.5-32s): collapse — drop hum, start wind, last defender fires.
	fire_once(intro, "humOff", elapsed > 26400.0, {t = "cityHumStop"})
	fire_once(intro, "windOn", elapsed > 26500.0, {t = "windStart", intensity = 0.55})
	# Last defender's rifle (rapid-fire)
	var _t27: Array = [26700.0, 27000.0, 27300.0, 27600.0, 27900.0, 28200.0, 28500.0, 28800.0, 29100.0, 29400.0]
	for i_i: int in len(_t27):
		var i: float = i_i
		var tm: Variant = _t27[i_i]
		fire_once(intro, "lastShot" + Canvas2D.s(i), elapsed > tm, {t = "shot", w = "rifle"})
	# Fire crackles
	var _t28: Array = [27200.0, 28200.0, 29200.0, 30200.0, 31200.0]
	for i_i: int in len(_t28):
		var i: float = i_i
		var tm: Variant = _t28[i_i]
		fire_once(intro, "crack" + Canvas2D.s(i), elapsed > tm, {t = "crackle"})
	# Scene C (32-38.5s): military convoy — heli (distant air support)
	# + soft wind.
	fire_once(intro, "heliFar", elapsed > 32000.0, {t = "heliStart", intensity = 0.45})
	fire_once(intro, "heliFarOff", elapsed > 38000.0, {t = "heliStop"})
	# Scene 5 (38.5-50s): Fort Omega — title sting + wind out for the hush.
	fire_once(intro, "sting", elapsed > 43200.0, {t = "titleSting"})
	fire_once(intro, "windOff", elapsed > 47500.0, {t = "windStop"})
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
