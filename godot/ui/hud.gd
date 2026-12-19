class_name Hud
## The siege HUD (port of src/render/hud.js and the HUD banner of
## render/siegeEvents.js): top bar (day / wave progress, wall, kills,
## score, stash, hints, speed and mute toggles), radar, off-screen
## arrows, human-wave and condition tags, mini-boss bar, event banner,
## low-wall vignette, the wave-cleared banner with its grade, and the
## radio panel with the speaker's portrait. Drawn in screen space.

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


static func _bar(ci: CanvasItem, x: float, y: float, w: float, h: float, pct: float, col: Color) -> void:
	ci.draw_rect(Rect2(x, y, w, h), Color(20 / 255.0, 20 / 255.0, 18 / 255.0, 0.95))
	ci.draw_rect(Rect2(x, y, clampf(pct, 0.0, 1.0) * w, h), col)
	ci.draw_rect(Rect2(x + 0.5, y + 0.5, w - 1, h - 1), Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.35), false, 1.0)


## Enemies still to deal with this wave: queued spawns + living hostiles.
static func wave_remaining(gs: Dictionary) -> int:
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var live := 0
	for e: Dictionary in pool:
		if e["state"] != "dead":
			live += 1
	return live + (gs["spawnQueue"] as Array).size()


static func d_hud(ci: CanvasItem, gs: Dictionary, now: float, muted: bool) -> void:
	var CW := float(World.CW)
	var CH := float(World.CH)
	var top := Color(6 / 255.0, 10 / 255.0, 6 / 255.0, 0.92)
	var bot := Color(0, 0, 0, 0.70)
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(CW, 0), Vector2(CW, 38), Vector2(0, 38)]), PackedColorArray([top, top, bot, bot]))
	ci.draw_line(Vector2(0, 38.5), Vector2(CW, 38.5), C.uib, 1.0)
	_t(ci, 12, 17, I18n.t("DAY {d} · WAVE {w}/{max}", {d = gs["day"], w = gs["wave"], max = DDifficulty.BALANCE["maxWaves"]}), 13, C.acc, true)
	var total := maxi(1, int(gs.get("waveTotal", 1)))
	var left := wave_remaining(gs)
	_bar(ci, 12, 24, 170, 6, 1.0 - float(left) / total, Color("#cc5544") if gs.get("isHumanWave", false) else Color("#8a9a5a"))
	var lt := I18n.t("CLEARED") if gs.get("waveComplete", false) else (I18n.t("{n} HOSTILE LEFT", {n = left}) if left == 1 else I18n.t("{n} HOSTILES LEFT", {n = left}))
	_t(ci, 186, 31, lt, 8, C.txt)
	var wp := float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))
	var wcol := C.acc if wp > 0.6 else C.wrn if wp > 0.3 else C.dng
	_t(ci, 296, 14, I18n.t("WALL"), 8, C.txt)
	_t(ci, 326, 14, "%d/%d" % [maxi(0, roundi(float(gs["baseHp"]))), roundi(float(gs["baseMaxHp"]))], 10, wcol, true)
	_bar(ci, 296, 20, 120, 8, wp, wcol)
	if wp <= 0.3 and int(floor(now / 300.0)) % 2 == 0:
		ci.draw_rect(Rect2(294.5, 18.5, 123, 11), C.dng, false, 1.0)
	_t(ci, 432, 16, "☠ %d" % int(gs["kills"]), 11, C.txt)
	_t(ci, 432, 31, "⭐ %d" % int(gs["score"]), 11, C.txt)
	var r: Dictionary = gs["resources"]
	var ammo := int(r.get("ammo", 0))
	_t(ci, 512, 16, "🔫 %d" % ammo, 10, C.dng if ammo < 30 else C.wrn if ammo < 60 else C.txt)
	_t(ci, 512, 31, "🎯 %d" % int(r.get("sniperAmmo", 0)), 10, C.dng if int(r.get("sniperAmmo", 0)) == 0 else C.txt)
	if (gs["turrets"] as Array).size() > 0:
		_t(ci, 572, 16, "🟠 %d" % int(r.get("turretAmmo", 0)), 10, C.dng if int(r.get("turretAmmo", 0)) == 0 else C.txt)
	var hint := Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.55)
	var sel := ""
	for s: Dictionary in gs["soldiers"]:
		if s["id"] == gs.get("selectedSoldierId"):
			sel = s["name"]
	_fit(ci, I18n.t("▸ {name} SELECTED", {name = sel.to_upper()}) if sel != "" else I18n.t("CLICK LANE → MOVE SQUAD"), 16, hint)
	_fit(ci, I18n.t("1-9 SELECT · ←/→ PAN · F SPEED"), 29, hint)
	var fast := int(gs.get("speed", 1)) > 1
	ci.draw_rect(HUD_SPEED, Color(80 / 255.0, 60 / 255.0, 0, 0.85) if fast else Color(0, 40 / 255.0, 0, 0.7))
	ci.draw_rect(HUD_SPEED.grow(-0.5), C.wrn if fast else C.uib, false, 1.0)
	_t(ci, HUD_SPEED.get_center().x, 23, "▶▶2×" if fast else "▶ 1×", 11, C.wrn if fast else C.acc, true, 0)
	ci.draw_rect(HUD_MUTE, Color(80 / 255.0, 0, 0, 0.7) if muted else Color(0, 40 / 255.0, 0, 0.7))
	ci.draw_rect(HUD_MUTE.grow(-0.5), C.dng if muted else C.uib, false, 1.0)
	var mt := Icons.texture("muted" if muted else "sound", Vector2i(16, 16))
	if mt != null:
		ci.draw_texture_rect(mt, Rect2(HUD_MUTE.get_center() - Vector2(8, 8), Vector2(16, 16)), false)
	d_radar(ci, gs, now)
	d_offscreen(ci, gs, now)
	if gs.get("isHumanWave", false):
		ci.draw_rect(Rect2(12, 44, 200, 18), Color(80 / 255.0, 20 / 255.0, 20 / 255.0, 0.85))
		ci.draw_rect(Rect2(12.5, 44.5, 199, 17), C.dng, false, 1.0)
		_t(ci, 112, 57, I18n.t("⚠ HOSTILE SURVIVORS ⚠"), 11, C.dng, true, 0)
	var mod: Variant = gs.get("waveMod")
	if mod is String and DWaveMods.WAVE_MODS.has(mod):
		var md: Dictionary = DWaveMods.WAVE_MODS[mod]
		var tx := 220.0 if gs.get("isHumanWave", false) else 12.0
		var label := "%s %s" % [md["icon"], I18n.t(md["name"])]
		var tw := _w(label, 10, true) + 16
		var mc := Color(md["color"])
		ci.draw_rect(Rect2(tx, 44, tw, 18), Color(14 / 255.0, 14 / 255.0, 10 / 255.0, 0.85))
		ci.draw_rect(Rect2(tx + 0.5, 44.5, tw - 1, 17), mc, false, 1.0)
		_symbol_line(ci, tx + 8, 57, md["icon"], I18n.t(md["name"]), 10, mc)
	var boss: Variant = gs.get("boss")
	if boss is Dictionary and boss["state"] != "dead":
		var bw := 300.0
		var bx := (CW - bw) / 2
		var by := 88.0
		ci.draw_rect(Rect2(bx - 6, by - 16, bw + 12, 30), Color(20 / 255.0, 4 / 255.0, 2 / 255.0, 0.85))
		_t(ci, CW / 2, by - 4, "☠ %s ☠" % I18n.t(boss["bossName"]), 11, Color("#ff5533"), true, 0)
		_bar(ci, bx, by + 1, bw, 7, float(boss["hp"]) / float(boss["maxHp"]), Color("#ffaa66") if float(boss["hurtTimer"]) > 0 else Color("#cc3322"))
	d_event_banner(ci, gs, now)
	if wp <= 0.3 and float(gs["baseHp"]) > 0:
		var a := 0.18 + 0.12 * sin(now / 220.0)
		var tex := Fx.radial([[0.0, Color(120 / 255.0, 0, 0, 0)], [0.317, Color(120 / 255.0, 0, 0, 0)], [1.0, Color(150 / 255.0, 0, 0, 1)]])
		# Radial CH*0.35 -> CW*0.65 around the centre; the corners clamp.
		var R := CW * 0.65
		ci.draw_texture_rect(tex, Rect2(CW / 2 - R, CH / 2 - R, R * 2, R * 2), false, Color(1, 1, 1, a))
	if gs.get("waveComplete", false) and gs.get("waveClearAt") != null:
		var age := now - float(gs["waveClearAt"])
		var f := 1.0 - minf(1.0, age / 2800.0)
		if f > 0:
			var rep: Variant = gs.get("lastWaveReport")
			if not (rep is Dictionary and int(rep["wave"]) == int(gs["wave"])):
				rep = null
			var bh := 90.0 if rep != null else 72.0
			ci.draw_rect(Rect2(CW / 2 - 182, CH / 2 - 40, 364, bh), Color(0, 20 / 255.0, 0, 0.94 * f))
			ci.draw_rect(Rect2(CW / 2 - 182, CH / 2 - 40, 364, bh), Color(C.acc, f), false, 2.0)
			_t(ci, CW / 2, CH / 2 + 4, I18n.t("✦ WAVE CLEARED ✦"), 26, Color(C.acc, f), true, 0)
			_t(ci, CW / 2, CH / 2 + 22, I18n.t("+{n} ammo · returning to command", {n = DDifficulty.wave_clear_ammo_for(gs["wave"])}), 10, Color(C.txt, f), false, 0)
			if rep != null:
				_t(ci, CW / 2, CH / 2 + 40, I18n.t("GRADE {g} · wall −{w} · {l} lost · {k} kills · {time}", {g = rep["grade"], w = rep["wallDmg"], l = rep["lost"], k = rep["kills"], time = Report.fmt_time(rep["time"])}),
					11, Color(Color(Report.GRADE_COL[rep["grade"]]), f), true, 0)
	d_radio_subtitle(ci, gs)


## An icon that may be a font symbol (☣ 🌫...) followed by text.
static func _symbol_line(ci: CanvasItem, x: float, y: float, icon: String, text: String, size: int, col: Color) -> void:
	_t(ci, x, y, "%s %s" % [icon, text], size, col, true)


# The hint lines squeezed into 160 px before the speed button.
static func _fit(ci: CanvasItem, s: String, y: float, col: Color) -> void:
	var f := _f(false)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	if w > 160:
		ci.draw_set_transform(Vector2(640, y), 0.0, Vector2(160.0 / w, 1.0))
		ci.draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		ci.draw_string(f, Vector2(640, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


## Tactical radar: the whole battlefield in a strip; click to pan.
static func d_radar(ci: CanvasItem, gs: Dictionary, now: float) -> void:
	var R := HUD_RADAR
	var W := float(World.WORLD_W)
	var sx := func(x: float) -> float: return R.position.x + (x / W) * R.size.x
	var row := func(lane: int) -> float: return R.position.y + R.size.y - 5 - lane * 8
	ci.draw_rect(R, Color(4 / 255.0, 10 / 255.0, 4 / 255.0, 0.82))
	ci.draw_rect(R.grow(-0.5), Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.45), false, 1.0)
	for l in 3:
		ci.draw_line(Vector2(R.position.x + 2, row.call(l)), Vector2(R.end.x - 2, row.call(l)), Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.10), 1.0)
	ci.draw_rect(Rect2(R.position.x, R.position.y + 2, float(sx.call(World.WX)) - R.position.x, R.size.y - 4), C.acc)
	var cx: float = sx.call(float(gs.get("cameraX", 0.0)))
	var cw := (World.CW / Siege.zoom_of(gs) / W) * R.size.x
	ci.draw_rect(Rect2(cx + 0.5, R.position.y + 1.5, cw - 1, R.size.y - 3), Color(220 / 255.0, 230 / 255.0, 200 / 255.0, 0.55), false, 1.0)
	for b: Dictionary in gs["barricades"]:
		ci.draw_rect(Rect2(float(sx.call(float(b["x"]))) - 1, R.position.y + 3, 2, R.size.y - 6), C.wrn)
	for t: Dictionary in gs["turrets"]:
		ci.draw_rect(Rect2(float(sx.call(float(t["x"]))) - 1.5, float(row.call(0)) - 1.5, 3, 3), Color("#6a9adf"))
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead" or s.get("onExpedition", false) or s.get("onRoof", false):
			continue
		ci.draw_rect(Rect2(float(sx.call(float(s["x"]))) - 1.5, float(row.call(s["lane"])) - 1.5, 3, 3), Color.WHITE if s["id"] == gs.get("selectedSoldierId") else Color("#7cf060"))
	var pool: Array = gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]
	var blink := 0.6 + 0.4 * sin(now / 160.0)
	for e: Dictionary in pool:
		if e["state"] == "dead":
			continue
		var big: bool = e["type"] == "tank" or e["type"] == "gunman"
		var rr := 2.2 if big else 1.5
		var col := Color(1, 150 / 255.0, 40 / 255.0, blink) if big else Color(230 / 255.0, 60 / 255.0, 50 / 255.0, blink)
		ci.draw_rect(Rect2(minf(R.end.x - 3, sx.call(float(e["x"]))) - rr, float(row.call(e["lane"])) - rr, rr * 2, rr * 2), col)
	ci.draw_string(_f(false), Vector2(R.position.x + 3, R.position.y + 8), "RADAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.5))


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
	var fill := Color(60 / 255.0, 8 / 255.0, 8 / 255.0, 0.85 * a)
	if left > 0:
		var pts := PackedVector2Array([Vector2(6, y), Vector2(22, y - 16), Vector2(70, y - 16), Vector2(70, y + 16), Vector2(22, y + 16)])
		ci.draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(C.dng, a), 1.0)
		_t(ci, 40, y + 4, "◀ %d" % left, 12, Color(1, 176 / 255.0, 160 / 255.0, a), true, 0)
	if right <= 0:
		return
	var p2 := PackedVector2Array([Vector2(CW - 6, y), Vector2(CW - 22, y - 16), Vector2(CW - 70, y - 16), Vector2(CW - 70, y + 16), Vector2(CW - 22, y + 16)])
	ci.draw_colored_polygon(p2, fill)
	p2.append(p2[0])
	ci.draw_polyline(p2, Color(C.dng, a), 1.0)
	_t(ci, CW - 40, y + 1, "%d ▶" % right, 12, Color(1, 176 / 255.0, 160 / 255.0, a), true, 0)
	if nearest < INF:
		_t(ci, CW - 42, y + 12, "%dm" % roundi(nearest), 8, Color(1, 190 / 255.0, 170 / 255.0, 0.85 * a), false, 0)


## Event banner under the HUD bar (dSiegeEventBanner).
static func d_event_banner(ci: CanvasItem, gs: Dictionary, now: float) -> void:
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
		col = Color("#ee6655")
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
	var w := _w(text, 10, true) + 22
	var x := (World.CW - w) / 2.0
	var boss: Variant = gs.get("boss")
	var y := 108.0 if boss is Dictionary and boss["state"] != "dead" else 72.0
	var a := 1.0 if ev["state"] == "active" else maxf(0.0, 1.0 - age / 3500.0)
	ci.draw_rect(Rect2(x, y, w, 18), Color(8 / 255.0, 12 / 255.0, 8 / 255.0, 0.88 * a))
	ci.draw_rect(Rect2(x + 0.5, y + 0.5, w - 1, 17), Color(col, a), false, 1.0)
	_t(ci, World.CW / 2.0, y + 13, text, 10, Color(col, a), true, 0)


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


## dRadioSubtitle: the last line on the net, typed out at the pace of
## the voice, with the speaker's portrait. top: y of the panel (default
## low over the lanes, clear of the control bar).
static func d_radio_subtitle(ci: CanvasItem, state: Dictionary, top: float = -1.0) -> void:
	var rm: Variant = state.get("radioMsg")
	if not (rm is Dictionary):
		return
	var age := Radio.now() - float(rm["at"])
	var text := _line_of(rm)
	var type_ms := text.length() / RADIO_CPS * 1000.0
	var hold := maxf(float(rm["dur"]), type_ms + 1600.0)
	if age < 0 or age >= hold:
		return
	var alpha := clampf(age / 120.0 if age < 120 else 1.0 - maxf(0.0, (age - (hold - 360.0)) / 360.0), 0.0, 1.0)
	if alpha <= 0:
		return
	var sp := Radio.speaker_info(rm)
	var col := Color(sp["color"])
	var lines := _wrap(text, PANEL_W - 82, 12).slice(0, 3)
	var h := maxf(PANEL_H, 30.0 + lines.size() * 15)
	var x := (World.CW - PANEL_W) / 2.0
	var y := top if top >= 0 else World.CH - 40 - h
	ci.draw_rect(Rect2(x, y, PANEL_W, h), Color(6 / 255.0, 10 / 255.0, 6 / 255.0, 0.86 * alpha))
	ci.draw_rect(Rect2(x + 0.5, y + 0.5, PANEL_W - 1, h - 1), Color(120 / 255.0, 180 / 255.0, 100 / 255.0, 0.55 * alpha), false, 1.0)
	ci.draw_rect(Rect2(x, y, 3, h), Color(col, 0.8 * alpha))
	Portrait.d_portrait(ci, rm.get("who"), x + 8, y + (h - 52) / 2, 52, age, alpha)
	ci.draw_rect(Rect2(x + 7.5, y + (h - 52) / 2 - 0.5, 53, 53), Color(120 / 255.0, 180 / 255.0, 100 / 255.0, 0.4 * alpha), false, 1.0)
	var typing := age < type_ms
	_t(ci, x + 70, y + 14, "◉ " + str(sp["name"]).to_upper(), 10, Color(col, alpha), true)
	var tx := I18n.t("● TX") if typing else I18n.t("○ RX")
	var tcol := Color("#ff6a4a") if typing and int(floor(age / 300.0)) % 2 == 0 else Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.45)
	_t(ci, x + PANEL_W - 8, y + 13, tx, 8, Color(tcol, tcol.a * alpha), false, 1)
	var cat: String = rm.get("category", "")
	var tint := Color("#ffaa66") if cat in ["hurt", "lowAmmo", "baseHit"] else Color("#ffd66a") if cat == "retreat" else Color("#ff8888") if cat == "defeat" else Color("#d8ecd0")
	var left := int(floor(age / 1000.0 * RADIO_CPS))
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
	var h := 22.0 + maxi(1, log.size()) * 20
	ci.draw_rect(Rect2(x, y, w, h), Color(6 / 255.0, 12 / 255.0, 6 / 255.0, 0.94))
	ci.draw_rect(Rect2(x + 0.5, y + 0.5, w - 1, h - 1), Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.5), false, 1.0)
	_t(ci, x + 8, y + 14, I18n.t("📻 RADIO LOG"), 10, C.acc, true)
	if log.is_empty():
		_t(ci, x + 8, y + 32, I18n.t("No traffic yet."), 10, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.5))
	for i in log.size():
		var e: Dictionary = log[i]
		var ry := y + 20 + i * 20
		var sp := Radio.speaker_info(e)
		Portrait.d_portrait(ci, e.get("who"), x + 8, ry, 17, INF, 0.95)
		var nm := str(sp["name"]) + ":"
		_t(ci, x + 31, ry + 12, nm, 9, Color(sp["color"]), true)
		var nw := _w(nm, 9, true) + 6
		var full := _line_of(e)
		var txt := full
		while txt.length() > 4 and _w(txt, 9) > w - 40 - nw:
			txt = txt.substr(0, txt.length() - 2)
		if txt != full:
			txt = txt.substr(0, txt.length() - 1) + "…"
		_t(ci, x + 31 + nw, ry + 12, txt, 9, Color(214 / 255.0, 230 / 255.0, 204 / 255.0, 0.9))
