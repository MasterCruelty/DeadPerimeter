class_name Hud
## The siege HUD (port of src/render/hud.js and the HUD banner of
## render/siegeEvents.js): top bar (day / wave progress, wall, kills,
## score, stash, hints, speed and mute toggles), radar, off-screen
## arrows, human-wave and condition tags, mini-boss bar, event banner,
## low-wall vignette, the wave-cleared banner with its grade, and the
## radio panel with the speaker's portrait; the placement hints and the
## pause panel. Drawn in screen space from the parts of HudKit.

const HUD_MUTE := Rect2(852, 5, 38, 27)
const HUD_SPEED := Rect2(806, 5, 40, 27)
const HUD_RADAR := Rect2(World.CW - 318, 42, 308, 26)
const RADIO_CPS := 15.0
const PANEL_W := 470.0
const PANEL_H := 60.0


static func _f(bold: bool) -> Font:
	return Style.bold() if bold else Style.regular()


static func _t(ci: CanvasItem, x: float, y: float, s: String, size: int, col: Color, bold: bool = false, align: int = -1) -> void:
	RichLine.draw(ci, _f(bold), Vector2(x, y), s, size, col, align)


static func _w(s: String, size: int, bold: bool = false) -> float:
	return RichLine.width(_f(bold), s, size)


## Enemies still to deal with this wave: queued spawns + living hostiles.
static func wave_remaining(gs: Dictionary) -> int:
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var live := 0
	for e: Dictionary in pool:
		if e["state"] != "dead":
			live += 1
	return live + (gs["spawnQueue"] as Array).size()


## `band`: with the top band and the boss's bar and the radio, or without
## when PhoneHud shows them beside the picture.
static func d_hud(ci: CanvasItem, gs: Dictionary, now: float, muted: bool, band: bool = true) -> void:
	var CW := float(World.CW)
	var CH := float(World.CH)
	if band:
		_band(ci, gs, now, muted)
	var wp := float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))
	var done: bool = gs.get("waveComplete", false)
	d_radar(ci, gs, now)
	d_offscreen(ci, gs, now)
	# What kind of night it is: twice as large where the band is not.
	var big := 1.0 if band else 2.0
	var tx := 10.0
	var tags := []
	if gs.get("isHumanWave", false):
		tags.append([I18n.t("⚠ HOSTILE SURVIVORS ⚠"), 11, HudKit.BAD, HudKit.BAD, Color("#ffb0a4"), Color(0.24, 0.05, 0.04, 0.9)])
	var mod: Variant = gs.get("waveMod")
	if mod is String and DWaveMods.WAVE_MODS.has(mod):
		var md: Dictionary = DWaveMods.WAVE_MODS[mod]
		var mc := Style.ink(Color(md["color"]))
		tags.append(["%s %s" % [md["icon"], I18n.t(md["name"])], 10, Color(mc, 0.6), mc, mc, HudKit.FACE])
	for t: Array in tags:
		var fs := int(float(t[1]) * big)
		var r := Rect2(tx, 45.0 if band else 6.0, _w(t[0], fs, true) + 20.0 * big, 20.0 * big - (6.0 if not band else 0.0))
		HudKit.plate(ci, r, t[2], 1.0, t[3], t[5])
		_t(ci, r.get_center().x + 1, r.position.y + (14.0 if band else 25.0), t[0], fs, t[4], true, 0)
		tx += r.size.x + 6
	var boss: Variant = gs.get("boss")
	if band and boss is Dictionary and boss["state"] != "dead":
		var bw := 300.0
		var bx := (CW - bw) / 2
		HudKit.plate(ci, Rect2(bx - 10, 71, bw + 20, 33), Color("#a83a28"), 1.0, Color.TRANSPARENT, Color(0.13, 0.03, 0.02, 0.9), 7)
		HudKit.icon(ci, "skull", bx - 2, 75, 14)
		HudKit.icon(ci, "skull", bx + bw - 12, 75, 14)
		_t(ci, CW / 2, 86, I18n.t(boss["bossName"]), 12, Color("#ff8a70"), true, 0)
		if float(boss.get("shield", 0.0)) > 0.0:
			HudKit.bar(ci, Rect2(bx, 101, bw, 4), float(boss["shield"]) / float(boss["shieldMax"]), Color("#9ac4dc"), 5)
		d_boss_hint(ci, boss, now, float(gs.get("bossHintAt", -1e9)))
		HudKit.bar(ci, Rect2(bx, 91, bw, 8), float(boss["hp"]) / float(boss["maxHp"]), Color("#ffc08a") if float(boss["hurtTimer"]) > 0 else Color("#e8482e"), 10)
	d_event_banner(ci, gs, now, not band)
	d_breach_hint(ci, gs, now, not band)
	if wp <= 0.3 and float(gs["baseHp"]) > 0:
		var a := 0.18 + 0.12 * (0.0 if Motion.reduced() else sin(now / 220.0))
		var tex := Fx.radial([[0.0, Color(120 / 255.0, 0, 0, 0)], [0.317, Color(120 / 255.0, 0, 0, 0)], [1.0, Color(150 / 255.0, 0, 0, 1)]])
		# Radial CH*0.35 -> CW*0.65 around the centre; the corners clamp.
		var R := CW * 0.65
		ci.draw_texture_rect(tex, Rect2(CW / 2 - R, CH / 2 - R, R * 2, R * 2), false, Color(1, 1, 1, a))
	if done and gs.get("waveClearAt") != null:
		d_cleared(ci, gs, now - float(gs["waveClearAt"]))
	if band:
		d_radio_subtitle(ci, gs)


static func night_text(gs: Dictionary) -> String:
	return I18n.t("DAY {d} · WAVE {w}/{max}", {d = gs["day"], w = gs["wave"], max = RunModes.last_text(gs)})


static func left_text(gs: Dictionary) -> String:
	var left := wave_remaining(gs)
	if gs.get("waveComplete", false):
		return I18n.t("CLEARED")
	return I18n.t("{n} HOSTILE LEFT", {n = left}) if left == 1 else I18n.t("{n} HOSTILES LEFT", {n = left})


## [who is selected, or how to move the squad; is anyone selected].
static func selected_text(gs: Dictionary) -> Array:
	for s: Dictionary in gs["soldiers"]:
		if s["id"] == gs.get("selectedSoldierId"):
			return [I18n.t("▸ {name} SELECTED", {name = str(s["name"]).to_upper()}), true]
	return [I18n.t("CLICK LANE → MOVE SQUAD"), false]


static func _band(ci: CanvasItem, gs: Dictionary, now: float, muted: bool) -> void:
	HudKit.band(ci, 38)
	# The night: which one, and how much of it is left.
	_t(ci, 10, 16, night_text(gs), 13, Color("#b4ec80"), true)
	var total := maxi(1, int(gs.get("waveTotal", 1)))
	var left := wave_remaining(gs)
	HudKit.bar(ci, Rect2(11, 24, 160, 7), 1.0 - float(left) / total, Color("#e06a58") if gs.get("isHumanWave", false) else Color("#b8b25a"), 10)
	var done: bool = gs.get("waveComplete", false)
	var lt := left_text(gs)
	HudKit.squeezed(ci, 177, 31, lt, 9, 106, HudKit.OK if done else HudKit.TXT, true)
	HudKit.rule(ci, 288, 6, 33)
	# The wall.
	var wp := float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))
	var wcol := HudKit.level_col(wp)
	HudKit.icon(ci, "wall", 295, 4, 13)
	_t(ci, 312, 15, I18n.t("WALL"), 9, HudKit.TXT, true)
	_t(ci, 420, 15, "%d/%d" % [maxi(0, roundi(float(gs["baseHp"]))), roundi(float(gs["baseMaxHp"]))], 11, wcol, true, 1)
	HudKit.bar(ci, Rect2(296, 22, 124, 9), wp, wcol, 8)
	if wp <= 0.3 and int(floor(now / 300.0)) % 2 == 0:
		ci.draw_rect(Rect2(293.5, 19.5, 129, 14), HudKit.BAD, false, 1.5)
	HudKit.rule(ci, 429, 6, 33)
	HudKit.icon(ci, "skull", 436, 5, 12)
	_t(ci, 452, 16, "%d" % int(gs["kills"]), 11, HudKit.TXT, true)
	HudKit.icon(ci, "star", 436, 20, 12)
	_t(ci, 452, 31, "%d" % int(gs["score"]), 11, HudKit.TXT, true)
	HudKit.rule(ci, 503, 6, 33)
	var r: Dictionary = gs["resources"]
	var ammo := int(r.get("ammo", 0))
	var sn := int(r.get("sniperAmmo", 0))
	HudKit.icon(ci, "gun", 510, 4, 14)
	_t(ci, 527, 16, "%d" % ammo, 11, HudKit.BAD if ammo < 30 else HudKit.WARN if ammo < 60 else HudKit.TXT, true)
	HudKit.icon(ci, "target", 510, 20, 13)
	_t(ci, 527, 31, "%d" % sn, 11, HudKit.BAD if sn == 0 else HudKit.TXT, true)
	if (gs["turrets"] as Array).size() > 0:
		var belt := int(r.get("turretAmmo", 0))
		HudKit.icon(ci, "belt", 566, 4, 14)
		_t(ci, 584, 16, "%d" % belt, 11, HudKit.BAD if belt == 0 else HudKit.TXT, true)
	HudKit.rule(ci, 624, 6, 33)
	var sel := selected_text(gs)
	HudKit.squeezed(ci, 632, 15, sel[0], 9, 166, HudKit.OK if sel[1] else HudKit.TXT, sel[1])
	HudKit.hints(ci, 632, 30, I18n.t("1-9 SELECT · ←/→ PAN · F SPEED"), 8, 166)
	var fast := int(gs.get("speed", 1)) > 1
	HudKit.plate(ci, HUD_SPEED, HudKit.WARN if fast else HudKit.EDGE, 1.0, Color.TRANSPARENT, Color("#4a3a08") if fast else Color("#14240e"), 4)
	_t(ci, HUD_SPEED.get_center().x, 23, "▶▶2×" if fast else "▶ 1×", 11, HudKit.WARN if fast else Color("#b4ec80"), true, 0)
	HudKit.plate(ci, HUD_MUTE, HudKit.BAD if muted else HudKit.EDGE, 1.0, Color.TRANSPARENT, Color("#46140e") if muted else Color("#14240e"), 4)
	HudKit.icon(ci, "muted" if muted else "sound", HUD_MUTE.get_center().x - 9, HUD_MUTE.get_center().y - 9, 18)


const CLEAR_MS := 2800.0


## The wave is over: a band across the view, the grade stamped on it.
static func d_cleared(ci: CanvasItem, gs: Dictionary, age: float) -> void:
	if age < 0.0 or age >= CLEAR_MS:
		return
	var f := minf(1.0, (CLEAR_MS - age) / 600.0)
	var CW := float(World.CW)
	var cy := World.CH / 2.0 - 6.0
	var open := 1.0 if Motion.reduced() else 1.0 - pow(1.0 - clampf(age / 180.0, 0.0, 1.0), 3.0)
	var rep: Variant = gs.get("lastWaveReport")
	if not (rep is Dictionary and int(rep["wave"]) == int(gs["wave"])):
		rep = null
	var h := 96.0 * open
	var ink := Color(0.012, 0.026, 0.012)
	var clear := Color(ink, 0.0)
	var solid := Color(ink, 0.92 * f)
	for x: Array in [[0.0, 180.0, clear, solid], [180.0, CW - 180.0, solid, solid], [CW - 180.0, CW, solid, clear]]:
		ci.draw_polygon(PackedVector2Array([Vector2(x[0], cy - h / 2), Vector2(x[1], cy - h / 2), Vector2(x[1], cy + h / 2), Vector2(x[0], cy + h / 2)]), PackedColorArray([x[2], x[3], x[3], x[2]]))
	for y: float in [cy - h / 2, cy + h / 2]:
		ci.draw_polyline_colors(PackedVector2Array([Vector2(60, y), Vector2(CW / 2, y), Vector2(CW - 60, y)]), PackedColorArray([Color(C.acc, 0), Color("#a8e070", f), Color(C.acc, 0)]), 2.0)
	if open < 0.7:
		return
	var tx := CW / 2 + (46.0 if rep != null else 0.0)
	_t(ci, tx, cy - 12, I18n.t("✦ WAVE CLEARED ✦"), 27, Color("#c8f4a0", f), true, 0)
	_t(ci, tx, cy + 9, I18n.t("+{n} ammo · returning to command", {n = DDifficulty.wave_clear_ammo_for(gs["wave"])}), 11, Color(HudKit.TXT, f), false, 0)
	if rep == null:
		return
	var col := Color(Report.GRADE_COL[rep["grade"]])
	var line := I18n.t("GRADE {g} · wall −{w} · {l} lost · {k} kills · {time}", {g = rep["grade"], w = rep["wallDmg"], l = rep["lost"], k = rep["kills"], time = Report.fmt_time(rep["time"])})
	_t(ci, tx, cy + 31, line, 12, Color(Style.ink(col), f), true, 0)
	var half := maxf(_w(I18n.t("✦ WAVE CLEARED ✦"), 27, true), _w(line, 12, true)) / 2.0
	HudKit.grade(ci, rep["grade"], Vector2(tx - half - 52, cy), 50, col, age, f)


## Tactical radar: the whole battlefield in a strip; click to pan.
static func d_radar(ci: CanvasItem, gs: Dictionary, now: float) -> void:
	var R := HUD_RADAR
	var W := float(World.WORLD_W)
	var sx := func(x: float) -> float: return R.position.x + (x / W) * R.size.x
	var row := func(lane: int) -> float: return R.position.y + R.size.y - 5 - lane * 8
	HudKit.plate(ci, R, Color("#5a8a40"), 1.0, Color.TRANSPARENT, Color(0.016, 0.04, 0.016, 0.88), 4)
	for l in 3:
		ci.draw_rect(Rect2(R.position.x + 2, row.call(l), R.size.x - 4, 1), Color(0.45, 0.74, 0.25, 0.14))
	for i in range(1, 6):
		ci.draw_rect(Rect2(R.position.x + R.size.x * i / 6.0, R.position.y + 2, 1, R.size.y - 4), Color(0.45, 0.74, 0.25, 0.10))
	# The fort: its wall and gate.
	var wx: float = sx.call(World.WX)
	ci.draw_rect(Rect2(R.position.x + 2, R.position.y + 2, wx - R.position.x - 2, R.size.y - 4), Color("#3f6a28"))
	ci.draw_rect(Rect2(wx - 2, R.position.y + 2, 2, R.size.y - 4), Color("#b4ec80"))
	var cx: float = sx.call(float(gs.get("cameraX", 0.0)))
	var cw := (World.CW / Siege.zoom_of(gs) / W) * R.size.x
	ci.draw_rect(Rect2(cx, R.position.y + 1, cw, R.size.y - 2), Color(0.86, 1.0, 0.75, 0.07))
	ci.draw_rect(Rect2(cx + 0.5, R.position.y + 1.5, cw - 1, R.size.y - 3), Color(0.88, 0.96, 0.8, 0.7), false, 1.0)
	for h: Dictionary in Threats.list(gs):
		if int(now / 260.0) % 2 == 0:
			ci.draw_rect(Rect2(wx - 4, float(row.call(h["lane"])) - 3, 6, 6), HudKit.BAD)
	for b: Dictionary in gs["barricades"]:
		ci.draw_rect(Rect2(float(sx.call(float(b["x"]))) - 1, R.position.y + 3, 2, R.size.y - 6), HudKit.WARN)
	for t: Dictionary in gs["turrets"]:
		ci.draw_rect(Rect2(float(sx.call(float(t["x"]))) - 2, float(row.call(0)) - 2, 4, 4), Color("#8ab8ff"))
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead" or s.get("onExpedition", false) or s.get("onRoof", false):
			continue
		var on: bool = s["id"] == gs.get("selectedSoldierId")
		var c := Vector2(sx.call(float(s["x"])), row.call(s["lane"]))
		if on:
			ci.draw_rect(Rect2(c - Vector2(3.5, 3.5), Vector2(7, 7)), Color.WHITE, false, 1.0)
		ci.draw_rect(Rect2(c - Vector2(1.75, 1.75), Vector2(3.5, 3.5)), Color.WHITE if on else Color("#8cff70"))
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var blink := 0.75 + 0.25 * sin(now / 160.0)
	for e: Dictionary in pool:
		if e["state"] == "dead":
			continue
		# The heavy ones are diamonds, the others dots.
		var big: bool = e["type"] == "tank" or e["type"] == "gunman" or e["type"] == "brute" or e["type"] == "bomber"
		var c := Vector2(minf(R.end.x - 3, sx.call(float(e["x"]))), row.call(e["lane"]))
		if big:
			ci.draw_primitive(PackedVector2Array([c + Vector2(0, -3.4), c + Vector2(3.4, 0), c + Vector2(0, 3.4), c + Vector2(-3.4, 0)]), PackedColorArray([Color(1, 0.66, 0.2, blink)]), PackedVector2Array())
		else:
			ci.draw_rect(Rect2(c - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), Color(1, 0.33, 0.26, blink))
	_t(ci, R.end.x - 5, R.position.y + 9, "RADAR", 7, Color("#a8c890"), true, 1)


## Edge arrows counting hostiles outside the camera window.
static func d_offscreen(ci: CanvasItem, gs: Dictionary, now: float) -> void:
	var CW := float(World.CW)
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var cam := float(gs.get("cameraX", 0.0))
	var edge := cam + CW / Siege.zoom_of(gs)
	var right := 0
	var left := 0
	var nearest := INF
	for e: Dictionary in pool:
		if e["state"] == "dead":
			continue
		if float(e["x"]) > edge:
			right += 1
			nearest = minf(nearest, float(e["x"]) - edge)
		elif float(e["x"]) < cam:
			left += 1
	for q: Dictionary in gs["spawnQueue"]:
		if float(q["at"]) <= float(gs["waveTime"]) + 4000:
			right += 1
	var y := HUD_RADAR.end.y + 20
	var a := 0.65 + 0.35 * sin(now / 200.0)
	var fill := Color(0.30, 0.05, 0.04, 0.92)
	if left > 0:
		var pts := PackedVector2Array([Vector2(6, y), Vector2(22, y - 16), Vector2(70, y - 16), Vector2(70, y + 16), Vector2(22, y + 16)])
		ci.draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(HudKit.BAD, a), 1.5, true)
		_t(ci, 40, y + 4, "◀ %d" % left, 12, Color("#ffd0c6"), true, 0)
	if right <= 0:
		return
	var p2 := PackedVector2Array([Vector2(CW - 6, y), Vector2(CW - 22, y - 16), Vector2(CW - 70, y - 16), Vector2(CW - 70, y + 16), Vector2(CW - 22, y + 16)])
	ci.draw_colored_polygon(p2, fill)
	p2.append(p2[0])
	ci.draw_polyline(p2, Color(HudKit.BAD, a), 1.5, true)
	_t(ci, CW - 40, y + 1, "%d ▶" % right, 12, Color("#ffd0c6"), true, 0)
	if nearest < INF:
		_t(ci, CW - 42, y + 12, "%dm" % roundi(nearest), 9, Color("#ffc4b8"), false, 0)


## A hole nobody is at: which key sends a man.
static func d_breach_hint(ci: CanvasItem, gs: Dictionary, now: float, big: bool = false) -> void:
	var open := Threats.list(gs).filter(func(b: Dictionary) -> bool: return not (gs["soldiers"] as Array).any(func(s: Dictionary) -> bool: return s.get("patch") == b["lane"] and s["state"] != "dead"))
	if open.is_empty() or gs.get("waveComplete", false):
		return
	var text := I18n.t("BREACH IN THE WALL · B OR A CLICK ON IT SENDS A MAN")
	if big:
		text = I18n.t("BREACH IN THE WALL · TAP IT TO SEND A MAN")
	var col := Color("#ff9a7a")
	var fs := HudKit.fit(text, 24 if big else 12, World.CW - 60.0, true)
	var w := _w(text, fs, true) + 28
	var h := fs + 12.0
	var y := World.CH - 96.0 - (h if big else 0.0)
	HudKit.plate(ci, Rect2((World.CW - w) / 2.0, y, w, h), Color(col, 0.55 + 0.4 * sin(now / 150.0)), 1.0, col, Color(0.14, 0.03, 0.02, 0.9))
	_t(ci, World.CW / 2.0 + 1, y + h / 2.0 + fs * 0.36, text, fs, col, true, 0)


## Event banner under the HUD bar (dSiegeEventBanner).
static func d_event_banner(ci: CanvasItem, gs: Dictionary, now: float, big: bool = false) -> void:
	var ev: Variant = gs.get("waveEvent")
	if not (ev is Dictionary) or ev["state"] == "pending":
		return
	var age := now - float(ev["endedAt"] if ev.get("endedAt") != null else now)
	if ev["state"] != "active" and age > 3500:
		return
	var text: String
	var col: Color
	var nm := str(ev.get("name", "")).to_upper()
	if ev["state"] == "done":
		text = I18n.t("✔ {name} IS SAFE", {name = nm}) if ev["type"] == "survivor" else I18n.t("✔ SUPPLIES RECOVERED")
		col = Color("#88ee99")
	elif ev["state"] == "failed":
		text = I18n.t("✖ {name} DIDN'T MAKE IT", {name = nm}) if ev["type"] == "survivor" else I18n.t("✖ CRATE LOST")
		col = HudKit.BAD
	elif ev["type"] == "survivor":
		text = I18n.t("🧍 SURVIVOR INBOUND · LANE {lane} · COVER {name}", {lane = int(ev["lane"]) + 1, name = nm})
		col = Color("#88ee99")
	else:
		var lft := SiegeEvents.crate_left(ev, now)
		text = I18n.t("📦 SUPPLY DROP INCOMING") if lft < 0 else I18n.t("📦 RECOVER THE CRATE · MOVE A SOLDIER TO IT · {s}s", {s = lft})
		col = Color("#ffd54a")
	var sx := float(ev["x"]) - float(gs.get("cameraX", 0.0))
	if ev["state"] == "active":
		if sx < 0:
			text = "◀ " + text
		elif sx > World.CW / Siege.zoom_of(gs):
			text = text + " ▶"
	var fs := HudKit.fit(text, 24, World.CW - 60.0, true) if big else 11
	var w := _w(text, fs, true) + 28
	var x := (World.CW - w) / 2.0
	var boss: Variant = gs.get("boss")
	var y := 134.0 if boss is Dictionary and boss["state"] != "dead" else 72.0
	var a := 1.0 if ev["state"] == "active" else maxf(0.0, 1.0 - age / 3500.0)
	var h := 38.0 if big else 22.0
	HudKit.plate(ci, Rect2(x, y, w, h), Color(col, 0.75), a, col)
	_t(ci, World.CW / 2.0 + 1, y + h / 2.0 + fs * 0.36, text, fs, Color(col, a), true, 0)


# ── Radio panel ────────────────────────────────────────────────────

static func _line_of(m: Dictionary) -> String:
	return I18n.t(m["line"], m.get("params", {}) if m.get("params") is Dictionary else {}) if m.get("line") else str(m.get("text", ""))


static func _wrap(text: String, max_w: float, size: int) -> Array[String]:
	var out: Array[String] = []
	var cur := ""
	for w in text.split(" "):
		var t := (cur + " " + w) if cur != "" else w
		if _w(t, size, true) > max_w and cur != "":
			out.append(cur)
			cur = w
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out


## The line on the net at this moment, or {} when it is quiet: its text,
## how many letters are out, who speaks, colours, age (ms) and alpha.
static func radio_line(rm: Variant) -> Dictionary:
	if not (rm is Dictionary):
		return {}
	var age := Radio.now() - float(rm["at"])
	var text := _line_of(rm)
	var hold := maxf(float(rm["dur"]), text.length() / RADIO_CPS * 1000.0 + 1600.0)
	if age < 0 or age >= hold:
		return {}
	var alpha := clampf(age / 120.0 if age < 120 else 1.0 - maxf(0.0, (age - (hold - 360.0)) / 360.0), 0.0, 1.0)
	if alpha <= 0:
		return {}
	var sp := Radio.speaker_info(rm)
	var cat: String = rm.get("category", "")
	var tint := Color("#ffaa66") if cat in ["hurt", "lowAmmo", "baseHit"] else Color("#ffd66a") if cat == "retreat" else Color("#ff8888") if cat == "defeat" else Color("#d8ecd0")
	return {text = text, shown = int(floor(age / 1000.0 * RADIO_CPS)), name = sp["name"], col = Style.ink(Color(sp["color"])), tint = tint, age = age, alpha = alpha}


## dRadioSubtitle: the last line on the net, typed out at the pace of
## the voice, with the speaker's portrait. top: y of the panel (default
## low over the lanes, clear of the control bar).
static func d_radio_subtitle(ci: CanvasItem, state: Dictionary, top: float = -1.0) -> void:
	var rm: Variant = state.get("radioMsg")
	var live := radio_line(rm)
	if live.is_empty():
		return
	var age: float = live["age"]
	var alpha: float = live["alpha"]
	var text: String = live["text"]
	var col: Color = live["col"]
	var type_ms := text.length() / RADIO_CPS * 1000.0
	var lines := _wrap(text, PANEL_W - 82, 12).slice(0, 3)
	var h := maxf(PANEL_H, 30.0 + lines.size() * 15)
	var x := (World.CW - PANEL_W) / 2.0
	var y := top if top >= 0 else World.CH - 40 - h
	HudKit.plate(ci, Rect2(x, y, PANEL_W, h), Color(col, 0.45), alpha, col, Color(0.022, 0.036, 0.02, 0.92), 7)
	ci.draw_rect(Rect2(x + 66, y + 18.5, PANEL_W - 74, 1), Color(col, 0.25 * alpha))
	Portrait.d_portrait(ci, rm.get("who"), x + 9, y + (h - 52) / 2, 52, age, alpha)
	ci.draw_rect(Rect2(x + 8.5, y + (h - 52) / 2 - 0.5, 53, 53), Color(col, 0.6 * alpha), false, 1.0)
	var typing := age < type_ms
	_t(ci, x + 70, y + 14, str(live["name"]).to_upper(), 10, Color(col, alpha), true)
	# The voice on the carrier: a row of levels, flat when it stops.
	for i in 14:
		var v := 1.0 if not typing or Motion.reduced() else 1.0 + 8.0 * absf(sin(age / 90.0 + i * 1.9) * sin(age / 47.0 + i))
		ci.draw_rect(Rect2(x + PANEL_W - 76 + i * 3.2, y + 14.5 - v, 2, v), Color(col, 0.75 * alpha))
	var tx := I18n.t("● TX") if typing else I18n.t("○ RX")
	var tcol := Color("#ff8a70") if typing and int(floor(age / 300.0)) % 2 == 0 else HudKit.DIM
	_t(ci, x + PANEL_W - 8, y + 13, tx, 8, Color(tcol, tcol.a * alpha), false, 1)
	var tint: Color = live["tint"]
	var left: int = live["shown"]
	for i in lines.size():
		if left <= 0:
			break
		var ln: String = lines[i]
		var shown := ln.substr(0, left)
		_t(ci, x + 70, y + 31 + i * 15, shown, 12, Color(tint, alpha), true)
		if typing and left <= ln.length():
			var cw := _w(shown, 12, true)
			ci.draw_rect(Rect2(x + 71 + cw, y + 22 + i * 15, 6, 11), Color(tint, alpha))
		left -= ln.length() + 1


## dRadioLog: the last logged lines, newest first, with small portraits.
static func d_radio_log(ci: CanvasItem, x: float, y: float, w: float, rows: int = 5) -> void:
	var log := Radio.radio_log().slice(0, rows)
	var h := 26.0 + maxi(1, log.size()) * 20
	HudKit.plate(ci, Rect2(x, y, w, h), Color("#4a7aa0"), 1.0, Color("#7ab8f0"), Color(0.022, 0.036, 0.02, 0.96), 6)
	_t(ci, x + 11, y + 15, I18n.t("📻 RADIO LOG"), 10, Color("#9ad0ff"), true)
	if log.is_empty():
		_t(ci, x + 11, y + 36, I18n.t("No traffic yet."), 10, HudKit.DIM)
	for i in log.size():
		var e: Dictionary = log[i]
		var ry := y + 22 + i * 20
		var sp := Radio.speaker_info(e)
		HudKit.face(ci, e.get("who"), x + 11, ry, 17, Color(sp["color"]).darkened(0.35))
		var nm := str(sp["name"]) + ":"
		_t(ci, x + 34, ry + 12, nm, 9, Style.ink(Color(sp["color"])), true)
		var nw := _w(nm, 9, true) + 6
		var said := _line_of(e)
		var room := w - 46 - nw
		if _w(said, 9) <= room:
			_t(ci, x + 34 + nw, ry + 12, said, 9, HudKit.TXT)
			continue
		# A long one takes two smaller lines of the same row.
		var at := said.length()
		while at > 0 and _w(said.left(at), 8) > room:
			at = said.rfind(" ", at - 1)
		at = maxi(at, 0)
		_t(ci, x + 34 + nw, ry + 7, said.left(at), 8, HudKit.TXT)
		_t(ci, x + 34 + nw, ry + 16, HudKit.cut(said.substr(at).strip_edges(), 8, room), 8, HudKit.TXT)


# ── Pause and placement ────────────────────────────────────────────

## The pause panel: what it is, how to go on, the keys.
static func d_paused(ci: CanvasItem, title: String, lines: Array, top: float, h: float) -> void:
	var CW := float(World.CW)
	ci.draw_rect(Rect2(0, 0, CW, World.CH), Color(0.006, 0.012, 0.006, 0.66))
	var r := Rect2(CW / 2 - 200, top, 400, h)
	HudKit.plate(ci, r, Color("#6a9a48"), 1.0, Color.TRANSPARENT, Color(0.022, 0.036, 0.02, 0.96), 10)
	for q: Array in [[r.position + Vector2(5, 5), 1, 1], [Vector2(r.end.x - 5, r.position.y + 5), -1, 1], [Vector2(r.position.x + 5, r.end.y - 5), 1, -1], [r.end - Vector2(5, 5), -1, -1]]:
		var o: Vector2 = q[0]
		ci.draw_line(o + Vector2(float(q[1]) * 5, 0), o + Vector2(float(q[1]) * 16, 0), Color("#a8e070"), 1.5)
		ci.draw_line(o + Vector2(0, float(q[2]) * 5), o + Vector2(0, float(q[2]) * 16), Color("#a8e070"), 1.5)
	_t(ci, CW / 2, top + 38, title, HudKit.fit(title, 28, 370, true), Color("#c8f4a0"), true, 0)
	_t(ci, CW / 2, top + 58, I18n.t("START — resume" if Pad.active else "Esc — resume"), 11, HudKit.TXT, true, 0)
	ci.draw_rect(Rect2(CW / 2 - 150, top + 67, 300, 1), Color("#3d6030"))
	for i in lines.size():
		var s := I18n.t(lines[i])
		_t(ci, CW / 2, top + 84 + i * 16, s, HudKit.fit(s, 10, 384), HudKit.TXT, false, 0)


## The pause overlay of the siege, with the radio log.
static func d_pause(ci: CanvasItem) -> void:
	d_paused(ci, I18n.t("⏸ PAUSED"), Pad.help(["click lane: move · 1-9: select soldier", "←/→ or radar: pan · F: 2× speed · wheel or +/−: zoom",
		"H: hold · T or click an enemy: focus fire · B: to the wall", "E: ability · G: smoke"], "siege"), World.CH / 2.0 - 98, 146)
	d_radio_log(ci, World.CW / 2.0 - 260, World.CH - 186, 520, 6)


## How a boss is answered: for ten seconds as it comes, then at each of
## its moves.
static func d_boss_hint(ci: CanvasItem, boss: Dictionary, now: float, since: float) -> void:
	var d := DBosses.of(boss)
	var st := Bosses.state(boss)
	if d.is_empty() or (now - since > 10000.0 and not st in ["wind", "stun"]):
		return
	var text := I18n.t("STUNNED: fire everything!") if st == "stun" else I18n.t(d["hint"])
	var col := Color("#ffe27a") if st == "stun" else Color("#ffd0b0")
	var fs := HudKit.fit(text, 11, World.CW - 60.0, true)
	var w := _w(text, fs, true) + 24
	HudKit.plate(ci, Rect2((World.CW - w) / 2.0, 110, w, 19), Color(col, 0.5), 1.0, Color.TRANSPARENT, Color(0.1, 0.05, 0.03, 0.88))
	_t(ci, World.CW / 2.0, 123, text, fs, col, true, 0)


## Placing a barricade or a turret: what, how, and the way back to the
## fort when the camera has left it.
static func d_placement(ci: CanvasItem, pl: Dictionary) -> void:
	var CW := float(World.CW)
	var CH := float(World.CH)
	var cam := float(pl.get("cameraX", 0.0))
	if cam > World.WX + 20:
		HudKit.plate(ci, Rect2(6, CH / 2 - 24, 90, 48), HudKit.EDGE, 1.0, HudKit.OK)
		_t(ci, 16, CH / 2 - 7, "◀ FORT", 11, Color("#b4ec80"), true)
		_t(ci, 16, CH / 2 + 6, "  OMEGA", 11, Color("#b4ec80"), true)
		_t(ci, 16, CH / 2 + 18, "%dpx" % roundi(cam - World.WX), 9, HudKit.TXT)
	if cam < World.WORLD_W - CW - 20:
		HudKit.plate(ci, Rect2(CW - 102, CH / 2 - 24, 96, 38), HudKit.EDGE)
		_t(ci, CW - 14, CH / 2 - 7, I18n.t("PERIMETER ▶"), 11, Color("#b4ec80"), true, 1)
		_t(ci, CW - 14, CH / 2 + 7, "%dpx" % roundi(World.WORLD_W - CW - cam), 9, HudKit.TXT, false, 1)
	HudKit.band(ci, 38)
	var what := I18n.t("🪵 BARRICADE") if pl["kind"] == "barricade" else I18n.t("🛠 MG TURRET") if pl["kind"] == "turret" else "%s %s" % [DTraps.of(pl["kind"])["icon"], I18n.t(DTraps.of(pl["kind"])["name"])]
	_t(ci, CW / 2, 17, I18n.t("PLACE {what} — click in green zone", {what = what}), 13, Color("#b4ec80"), true, 0)
	var how := I18n.t("move cursor freely · [ESC] or right-click to cancel") + " · " + I18n.t("← → move · Enter builds")
	_t(ci, CW / 2, 31, how, HudKit.fit(how, 10, CW - 40), HudKit.TXT, false, 0)
