class_name MissionHud
## The sortie HUD in screen space (Canvas2D ports of dMissionHUD in
## src/update/mission.js, dObjectives of src/render/objectives.js,
## dCityHUD, dMovesHUD of src/render/moves.js, dCheckpointBanner of
## src/render/checkpoint.js, dReportGrade of src/render/report.js), the
## trade dialog, the end overlay and the pause panel of the mission
## branch of DeadPerimeter.jsx. The radio panel is Hud.d_radio_subtitle
## (drawn under this layer by the screen).

const CW := 900.0
const CH := 530.0
const RIGHT := 892.0
const TOP := 45.0
const ROW := 12.0
const MAX_W := 286.0
const TOAST_MS := 2600.0
const CHECKPOINT_DUR := 2800.0


static func _font(g: Canvas2D, f: String) -> void:
	g.font = f


static func _t(g: Canvas2D, s: String, x: float, y: float, col: Variant, align: String = "left") -> void:
	g.fill_style = Css.c(col)
	g.text_align = align
	g.fill_text(s, x, y)
	g.text_align = "left"


## fillText with a maxWidth: squeezed horizontally when too wide.
static func _t_max(g: Canvas2D, s: String, x: float, y: float, max_w: float) -> void:
	var w := g.measure_text(s)
	if w <= max_w or w <= 0:
		g.fill_text(s, x, y)
		return
	g.save()
	g.translate(x, y)
	g.scale(max_w / w, 1)
	g.fill_text(s, 0, 0)
	g.restore()


static func _rect(g: Canvas2D, col: Variant, x: float, y: float, w: float, h: float) -> void:
	g.fill_style = Css.c(col)
	g.fill_rect(x, y, w, h)


static func _fit(g: Canvas2D, s: String, w: float) -> String:
	if g.measure_text(s) <= w:
		return s
	while s.length() > 4 and g.measure_text(s + "…") > w:
		s = s.left(s.length() - 1)
	return s + "…"


static func draw(g: Canvas2D, m: Dictionary, now: float, opts: Dictionary = {}) -> void:
	if m.get("cond") == "night":
		_rect(g, Color(2 / 255.0, 4 / 255.0, 14 / 255.0, 0.22), 0, 0, CW, 600)
	g.fill_style = g.linear_gradient(0, 0, 0, 40).add_stop(0, Color(6 / 255.0, 10 / 255.0, 6 / 255.0, 0.94)).add_stop(1, Color(0, 0, 0, 0.74))
	g.fill_rect(0, 0, CW, 40)
	g.stroke_style = C.uib
	g.line_width = 1
	g.begin_path()
	g.move_to(0, 40.5)
	g.line_to(CW, 40.5)
	g.stroke()
	d_objectives(g, m, now)
	if m["objective"] == "explore" and int(m.get("keys", 0)) > 0:
		_font(g, "bold 10px monospace")
		_t(g, "✂ ×%d" % int(m["keys"]), 12, 112, "#ffd54a")
	var dest: Dictionary = m["dest"]
	var W := float(m["W"])
	var risk: String = dest.get("risk", "")
	var risk_col := Css.c("#dd4444") if risk == "HIGH" else C.wrn if risk == "MED" else C.acc
	_font(g, "bold 12px monospace")
	var title := ((str(dest["icon"]) + " ") if dest.get("icon") else "") + I18n.t(str(dest.get("name", ""))).to_upper()
	while g.measure_text(title) > 196 and title.length() > 4:
		title = title.left(title.length() - 2) + "…"
	_t(g, title, 12, 17, C.acc)
	_font(g, "9px monospace")
	var rk := I18n.t(risk)
	_t(g, rk, 12, 32, risk_col)
	g.fill_style = C.txt
	var sx := maxf(48.0, 18 + g.measure_text(rk))
	var obj: String
	if m["objective"] == "defend":
		obj = I18n.t("· HOLD THE FLAG")
	elif m.get("room") != null:
		obj = I18n.t("· {room} · E AT THE EXIT", {room = I18n.t(Rooms.room_kind(m["room"]["door"])["name"]).to_upper()})
	elif m["objective"] == "explore":
		obj = I18n.t("· EXPLORE · BACK TO VAN TO LEAVE")
	else:
		obj = I18n.t("· REACH THE EXIT")
	_t_max(g, obj, sx, 32, 220 - sx)

	# Route bar with markers.
	var px := 226.0
	var pw := 340.0
	var ph := 8.0
	var py := 11.0
	var mx := func(x: float) -> float: return px + (x / W) * pw
	_rect(g, "#141612", px, py, pw, ph)
	if m["objective"] == "defend" and m.get("defendStartedAt"):
		var pct := minf(1.0, (now - float(m["defendStartedAt"])) / float(m["defendDuration"]))
		_rect(g, "#ff8844", px, py, pw * pct, ph)
	else:
		_rect(g, Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.55), px, py, pw * float(m["soldier"]["x"]) / W, ph)
	g.stroke_style = C.uib
	g.stroke_rect(px + 0.5, py + 0.5, pw - 1, ph - 1)
	if float(m.get("entranceX", 0)) > 0:
		_rect(g, "#aa8844", float(mx.call(float(m["entranceX"]))) - 1, py - 2, 2, ph + 4)
	if m.get("fork") is Dictionary:
		var a: float = mx.call(float(m["fork"]["startX"]))
		_rect(g, Color(204 / 255.0, 136 / 255.0, 0, 0.45), a, py + ph - 2, float(mx.call(float(m["fork"]["endX"]))) - a, 2)
	for sg: Dictionary in m.get("segs", []) if m.get("segs") is Array else []:
		var a: float = mx.call(float(sg["x0"]))
		_rect(g, Color(200 / 255.0, 70 / 255.0, 50 / 255.0, 0.55) if sg["locked"] else Color(170 / 255.0, 140 / 255.0, 90 / 255.0, 0.45), a, py + 1, float(mx.call(float(sg["x1"]))) - a, ph - 2)
	if m["objective"] == "defend":
		_font(g, "9px monospace")
		_t(g, "⚑", mx.call(float(m["defendAnchor"])), py + 7, "#ff8800", "center")
	elif m["objective"] == "explore":
		_font(g, "10px monospace")
		_t(g, "🚪" if m.get("room") != null else "🚐", px - 9, py + 8, "#ffffff", "center")
	else:
		_font(g, "10px monospace")
		_t(g, "★", px + pw + 7, py + 8, C.acc, "center")
	for z: Dictionary in m["zombies"]:
		if z["state"] == "dead" or not z["activated"]:
			continue
		var r := 2.5 if z["type"] == "brute" else 1.2
		_rect(g, "#ff5533" if z["type"] == "brute" else Color(220 / 255.0, 70 / 255.0, 60 / 255.0, 0.85), float(mx.call(float(z["x"]))) - r, py + ph / 2 - r, r * 2, r * 2)
	for h: Dictionary in m.get("humans", []):
		if h["state"] == "dead" or not h.get("hostile", false) or not (h.get("activated", false) or h.get("compact", false)):
			continue
		var r := 2.5 if h.get("colonel", false) else 1.5
		_rect(g, "#d8b060" if h.get("compact", false) else "#ff8844", float(mx.call(float(h["x"]))) - r, py + ph / 2 - r, r * 2, r * 2)
	for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
		if not (p is Dictionary) or float(p["hp"]) <= 0 or p["state"] == "dead":
			continue
		_rect(g, "#ffffff" if is_same(p, m["soldier"]) else "#7cf060", float(mx.call(float(p["x"]))) - 1.5, py - 1, 3, ph + 2)

	# Hostiles-cleared counter (the goal-gate condition).
	var need := ceili(float(m["activatedCount"]) * float(DDifficulty.BALANCE["missionGoalKillRatio"]))
	var cleared := mini(int(m["killedCount"]), need)
	_font(g, "9px monospace")
	if m.get("compactAssault", false):
		var gr := Objectives.garrison_of(m)
		_t(g, I18n.t("🏴 GARRISON {a}/{b}", {a = gr["down"], b = gr["total"]}) + (I18n.t(" · VOSS DOWN") if gr["voss"] else ""), px, 33, C.acc if gr["done"] else Css.c("#d8b060"))
	elif m["objective"] == "explore":
		_t(g, I18n.t("☠ KILLS {n}", {n = int(m.get("killedCount", 0))}), px, 33, C.txt)
	else:
		_t(g, I18n.t("HOSTILES {a}/{b}", {a = cleared, b = need}), px, 33, C.acc if int(m["killedCount"]) >= need and need > 0 else C.wrn)
	var total: int = (m.get("rescuables", []) as Array).size()
	if total > 0:
		var following := 0
		for r: Dictionary in m["rescuables"]:
			if r["state"] == "following" and float(r["hp"]) > 0:
				following += 1
		_t(g, I18n.t("👤 RESCUE {a}/{b}", {a = following, b = total}), px + 110, 33, "#88ddff")
	if m.get("_vaccineCampaign", false):
		var col: Variant = "#88ff88" if m.get("_vaccineCollected", false) and not m.get("_vaccineDropped", false) else "#ff8844" if m.get("_vaccineDropped", false) else Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.6)
		var vt := (I18n.t("💉 VIAL DROPPED") if m.get("_vaccineDropped", false) else I18n.t("💉 VIAL SECURED")) if m.get("_vaccineCollected", false) else I18n.t("💉 VIAL —")
		_t(g, vt, px + 222, 33, col)

	# Lead status: HP + stamina + ammo + spare magazines.
	var s: Dictionary = m["soldier"]
	var hp_pct := maxf(0.0, float(s["hp"]) / Sortie.f(s, "maxHp", 100.0))
	var hp_col := C.acc if hp_pct > 0.6 else C.wrn if hp_pct > 0.3 else C.dng
	_font(g, "bold 10px monospace")
	_t(g, str(s["name"]).to_upper(), 590, 14, C.txt)
	_rect(g, "#141612", 660, 7, 90, 7)
	_rect(g, hp_col, 660, 7, 90 * hp_pct, 7)
	var mxs := Ent.max_stam(s)
	var st_pct := clampf((float(s["stam"]) if s.get("stam") != null else mxs) / mxs, 0.0, 1.0)
	_rect(g, "#141612", 660, 16, 90, 3)
	_rect(g, "#ffaa33" if Ent.winded(s) and int(floor(now / 200.0)) % 2 == 1 else "#5aa8e0", 660, 16, 90 * st_pct, 3)
	_font(g, "9px monospace")
	_t(g, str(maxi(0, roundi(float(s["hp"])))), 754, 14, C.txt)
	var knife: bool = int(s["ammo"]) <= 0 and int(s.get("magsLeft", 0)) <= 0
	_font(g, "bold 10px monospace")
	var at: String = I18n.t("🔪 KNIFE") if knife else I18n.t("RELOADING…") if s["state"] == "reload" else I18n.t("AMMO {a}/{b}", {a = int(s["ammo"]), b = int(s["maxAmmo"])})
	_t(g, at, 590, 31, C.dng if knife else C.wrn if int(s["ammo"]) <= 4 else C.acc)
	_font(g, "9px monospace")
	var ml := int(s.get("magsLeft", 0))
	_t(g, "%s %s%s" % [I18n.t("MAGS"), "▮".repeat(mini(6, ml)), "0" if ml == 0 else ""], 690, 31, C.dng if ml == 0 else C.txt)

	# Loot collected this sortie.
	_font(g, "10px monospace")
	var cx := 790.0
	var row := 0
	var c: Dictionary = m["collected"]
	for k: String in c:
		var v: Variant = c[k]
		if v == null or v is Array or k == "rescuedCivs" or (v is bool and not v) or ((v is int or v is float) and float(v) <= 0):
			continue
		var lbl: String = "👤" if k == "civilian" else "🎖" if k == "lostSoldier" else str(DExpeditions.objIcons.get(k, k.left(1)))
		var txt := lbl + ("" if v is bool else Sortie.num(v))
		var w := g.measure_text(txt) + 8
		if cx + w > CW - 4 and row == 0:
			row = 1
			cx = 790.0
		_t(g, txt, cx, 32 if row else 16, "#88ddff")
		cx += w

	# Party panel (followers) under the HUD.
	var i := 0
	for f: Dictionary in m.get("followers", []):
		if float(f["hp"]) <= 0 or f["state"] == "dead":
			continue
		var y := 46.0 + i * 15
		i += 1
		var fp := maxf(0.0, float(f["hp"]) / Sortie.f(f, "maxHp", 100.0))
		_rect(g, Color(4 / 255.0, 10 / 255.0, 4 / 255.0, 0.72), 8, y, 150, 13)
		_font(g, "9px monospace")
		_t(g, str(f["name"]).left(9), 12, y + 10, C.txt)
		_rect(g, "#141612", 74, y + 4, 40, 4)
		_rect(g, C.acc if fp > 0.6 else C.wrn if fp > 0.3 else C.dng, 74, y + 4, 40 * fp, 4)
		var dry: bool = int(f["ammo"]) <= 0 and int(f.get("magsLeft", 0)) <= 0
		_t(g, "🔪" if dry else "%d+%dm" % [int(f["ammo"]), int(f.get("magsLeft", 0))], 118, y + 10, C.dng if dry else Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.75))

	# Boss health bar.
	for z: Dictionary in m["zombies"]:
		if z["type"] == "brute" and z["state"] != "dead" and z["activated"] and absf(float(z["x"]) - float(s["x"])) < 560:
			var bw := 300.0
			var bx := (CW - bw) / 2
			var by := 72.0 if m["objective"] == "defend" else 48.0
			_rect(g, Color(20 / 255.0, 4 / 255.0, 4 / 255.0, 0.85), bx - 4, by - 2, bw + 8, 20)
			g.stroke_style = Css.c("#aa2222")
			g.stroke_rect(bx - 3.5, by - 1.5, bw + 7, 19)
			_rect(g, "#2a0808", bx, by + 9, bw, 6)
			_rect(g, "#dd3322", bx, by + 9, bw * maxf(0.0, float(z["hp"]) / float(z["maxHp"])), 6)
			_font(g, "bold 9px monospace")
			_t(g, I18n.t("☠ BRUTE"), CW / 2, by + 7, "#ffb0a0", "center")
			break

	# Defend timer.
	if m["objective"] == "defend":
		var ty := 46.0
		if m.get("defendStartedAt"):
			var left := maxi(0, ceili((float(m["defendDuration"]) - (now - float(m["defendStartedAt"]))) / 1000.0))
			var tot := ceili(float(m["defendDuration"]) / 1000.0)
			_rect(g, Color(0, 0, 0, 0.78), CW / 2 - 80, ty, 160, 24)
			g.stroke_style = Css.c("#ff8800")
			g.line_width = 1
			g.stroke_rect(CW / 2 - 79.5, ty + 0.5, 159, 23)
			_font(g, "bold 13px monospace")
			_t(g, I18n.t("🚚 EXTRACTION") if m.get("extraction") != null else I18n.t("⌛ DEFEND {s}s", {s = left}), CW / 2, ty + 16, "#ff8800", "center")
			_rect(g, "#1a1a1a", CW / 2 - 78, ty + 20, 156, 3)
			_rect(g, "#ff8800", CW / 2 - 78, ty + 20, 156 * (1 - float(left) / tot), 3)
		else:
			_rect(g, Color(0, 0, 0, 0.78), CW / 2 - 110, ty, 220, 22)
			g.stroke_style = Css.c("#ff8800")
			g.line_width = 1
			g.stroke_rect(CW / 2 - 109.5, ty + 0.5, 219, 21)
			_font(g, "bold 11px monospace")
			_t(g, I18n.t("REACH THE DEFEND FLAG →"), CW / 2, ty + 15, "#ff8800", "center")

	_font(g, "9px monospace")
	var fork: Variant = m.get("fork")
	var in_fork: bool = fork is Dictionary and float(s["x"]) >= float(fork["startX"]) - 240 and float(s["x"]) <= float(fork["endX"])
	_t(g, I18n.t("A/D MOVE · W/S PICK A ROAD (back or front) · SPACE FIRE · ESC PAUSE") if in_fork else I18n.t("A/D MOVE · W/S DEPTH · SPACE FIRE · C JUMP · E STAIRS/DOORS · ESC PAUSE"), 12, CH - 12, Color(160 / 255.0, 170 / 255.0, 120 / 255.0, 0.55))

	if m["state"] == "won" or m["state"] == "lost":
		_end_overlay(g, m, now)
	if m.get("dialog") is Dictionary and m["dialog"]["type"] == "trade":
		_trade(g, m)


static func _end_overlay(g: Canvas2D, m: Dictionary, now: float) -> void:
	var f := minf(1.0, (now - float(m["endedAt"])) / 600.0)
	_rect(g, Color(0, 0, 0, f * 0.7), 0, 0, CW, CH)
	var case_lost: bool = m.get("_caseLost", false)
	var success: bool = m["state"] == "won" and not case_lost
	_font(g, "bold 36px monospace")
	_t(g, I18n.t("★ MISSION SUCCESS ★") if success else I18n.t("✖ THE VIAL IS LOST") if case_lost else I18n.t("✖ MISSION FAILED"), CW / 2, CH / 2 - 20, C.acc if success else C.dng, "center")
	_font(g, "12px monospace")
	_t(g, I18n.t("Returning to Fort Omega...") if success else I18n.t("The squad made it through without the vaccine.") if case_lost else I18n.t("{name} did not return.", {name = m["soldier"]["name"]}), CW / 2, CH / 2 + 10, C.txt, "center")
	var haul: Array = []
	var c: Dictionary = m["collected"]
	for k: String in c:
		if (c[k] is int or c[k] is float) and float(c[k]) > 0 and k != "rescuedCivs":
			haul.append("%s %s" % [DExpeditions.objIcons.get(k, k), Sortie.num(c[k])])
	_font(g, "11px monospace")
	var line := I18n.t("☠ {n} kills", {n = int(m["killedCount"])}) + ("   ·   " + "   ".join(PackedStringArray(haul)) if m["state"] == "won" and not haul.is_empty() else "")
	_t(g, line, CW / 2, CH / 2 + 34, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.8), "center")
	d_report_grade(g, SortieReport.sortie_report(m), CW / 2, CH / 2 + 50, f)


## The survivor trade dialog; returns the ACCEPT / REFUSE hit rects.
static func _trade(g: Canvas2D, m: Dictionary) -> void:
	var offer: Dictionary = m["dialog"]["offer"]
	var w := 520.0
	var h := 200.0
	var x := (CW - w) / 2
	var y := (CH - h) / 2
	_rect(g, Color(0, 0, 0, 0.85), 0, 0, CW, CH)
	_rect(g, Color(10 / 255.0, 18 / 255.0, 10 / 255.0, 0.96), x, y, w, h)
	g.stroke_style = C.acc
	g.line_width = 2
	g.stroke_rect(x, y, w, h)
	_font(g, "bold 14px monospace")
	_t(g, I18n.t("SURVIVOR CAMP — TRADE OFFER"), CW / 2, y + 24, C.acc, "center")
	_font(g, "11px monospace")
	_t(g, I18n.t("\"We can spare some supplies — but it's not free.\""), CW / 2, y + 46, C.txt, "center")
	_t(g, I18n.t("They offer: {desc}", {desc = I18n.t(offer["desc"])}), CW / 2, y + 64, C.txt, "center")
	var fmt := func(o: Dictionary) -> String:
		var parts: Array = []
		for k: String in o:
			parts.append("%s %s" % [Sortie.num(o[k]), DExpeditions.objIcons.get(k, k)])
		return "   ".join(PackedStringArray(parts))
	_font(g, "bold 12px monospace")
	_t(g, I18n.t("YOU GIVE: {list}", {list = fmt.call(offer["give"])}), CW / 2, y + 92, "#ff8855", "center")
	_t(g, I18n.t("YOU GET:  {list}", {list = fmt.call(offer["get"])}), CW / 2, y + 112, "#88ddff", "center")
	var bw := 200.0
	var bh := 32.0
	var by := y + h - bh - 16
	var ax := x + 24
	var rx := x + w - bw - 24
	_rect(g, "#1a3a18", ax, by, bw, bh)
	g.line_width = 2
	g.stroke_style = C.acc
	g.stroke_rect(ax, by, bw, bh)
	_t(g, I18n.t("✓ ACCEPT"), ax + bw / 2, by + 21, C.acc, "center")
	_rect(g, "#3a1818", rx, by, bw, bh)
	g.stroke_style = C.dng
	g.stroke_rect(rx, by, bw, bh)
	_t(g, I18n.t("✖ REFUSE (fight)"), rx + bw / 2, by + 21, C.dng, "center")
	_font(g, "9px monospace")
	_t(g, "[Y]", ax + bw / 2, by + bh + 11, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.55), "center")
	_t(g, "[N]", rx + bw / 2, by + bh + 11, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.55), "center")
	if m["dialog"].get("_error"):
		_font(g, "10px monospace")
		_t(g, I18n.t(m["dialog"]["_error"]), CW / 2, by - 8, C.dng, "center")
	m["dialog"]["_buttons"] = {accept = Rect2(ax, by, bw, bh), refuse = Rect2(rx, by, bw, bh)}


# ── Objectives panel and toast (render/objectives.js) ──────────────

static func d_objectives(g: Canvas2D, m: Dictionary, now: float) -> void:
	var objs := Objectives.mission_objectives(m, now)
	var cd: Variant = DMissionExtras.MISSION_CONDS.get(m["cond"]) if m.get("cond") != null else null
	if not objs.is_empty() or cd != null:
		_font(g, "bold 9px monospace")
		var rows: Array = []
		for o: Dictionary in objs:
			var mark := "✔" if o["state"] == "done" else "✖" if o["state"] == "failed" else "◇" if o.get("side", false) else "▸"
			rows.append({o = o, text = "%s %s" % [mark, o["text"]], count = str(o["count"]) if o["state"] == "active" and o.get("count") != null else ""})
		var head := I18n.t("OBJECTIVES")
		var tag := "%s %s" % [cd["icon"], I18n.t(cd["name"])] if cd != null else ""
		var w := g.measure_text(head) + (g.measure_text(tag) + 18 if tag != "" else 0.0) + 16
		for r: Dictionary in rows:
			w = maxf(w, g.measure_text(r["text"]) + (g.measure_text(r["count"]) + 10 if r["count"] != "" else 0.0) + 16)
		w = minf(MAX_W, maxf(150.0, ceilf(w)))
		var x := RIGHT - w
		var h := 15 + rows.size() * ROW + 3
		_rect(g, Color(6 / 255.0, 10 / 255.0, 6 / 255.0, 0.8), x, TOP, w, h)
		g.stroke_style = C.uib
		g.line_width = 1
		g.stroke_rect(x + 0.5, TOP + 0.5, w - 1, h - 1)
		_font(g, "8px monospace")
		_t(g, head, x + 7, TOP + 11, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.6))
		if tag != "":
			var hw := g.measure_text(head)
			_font(g, "bold 8px monospace")
			_t(g, _fit(g, tag, w - hw - 22), RIGHT - 7, TOP + 11, cd["color"], "right")
		for i in rows.size():
			var r: Dictionary = rows[i]
			var o: Dictionary = r["o"]
			var y := TOP + 15 + i * ROW + 8
			var st: String = o["state"]
			var col: Variant = C.acc if st == "done" else C.dng if st == "failed" else "#ffd54a" if o.get("side", false) or o.get("job", false) else C.txt
			_font(g, "bold 9px monospace")
			var cw: float = g.measure_text(r["count"]) + 10 if r["count"] != "" else 0.0
			g.global_alpha = 0.8 if st == "done" else 1.0
			_t(g, _fit(g, r["text"], w - 14 - cw), x + 7, y, col)
			if r["count"] != "":
				_t(g, r["count"], RIGHT - 7, y, "#ffd54a" if o.get("side", false) else C.wrn, "right")
			g.global_alpha = 1
	var ts: Variant = m.get("objToast")
	var age := now - float(ts["at"]) if ts is Dictionary else INF
	if m["state"] == "active" and age >= 0 and age < TOAST_MS:
		g.global_alpha = minf(1.0, minf(age / 150.0, (TOAST_MS - age) / 400.0))
		_font(g, "bold 12px monospace")
		var tw := g.measure_text(ts["title"])
		_font(g, "10px monospace")
		var bw := minf(440.0, maxf(tw, g.measure_text(ts["text"])) + 36)
		var bx := 450 - bw / 2
		var by := 80.0
		var col: Color = Css.c("#ffd54a") if ts["ok"] else C.dng
		_rect(g, Color(8 / 255.0, 12 / 255.0, 6 / 255.0, 0.88), bx, by, bw, 36)
		g.stroke_style = col
		g.line_width = 1
		g.stroke_rect(bx + 0.5, by + 0.5, bw - 1, 35)
		_font(g, "bold 12px monospace")
		_t(g, ts["title"], 450, by + 15, col, "center")
		_font(g, "10px monospace")
		_t(g, _fit(g, ts["text"], bw - 20), 450, by + 29, C.txt, "center")
		g.global_alpha = 1


# ── Moves panel (render/moves.js) ──────────────────────────────────

static func d_moves_hud(g: Canvas2D, m: Dictionary, now: float) -> void:
	if m["state"] != "active":
		return
	var s: Dictionary = m["soldier"]
	if float(s["hp"]) <= 0:
		return
	var w := 196.0
	var h := 50.0
	var x := CW - w - 8
	var y := CH - h - 3
	_rect(g, Color(4 / 255.0, 10 / 255.0, 4 / 255.0, 0.72), x, y, w, h)
	g.stroke_style = Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.35)
	g.line_width = 1
	g.stroke_rect(x + 0.5, y + 0.5, w - 1, h - 1)
	var dim := Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.55)
	var key := func(k: String, kx: float, ky: float) -> void:
		_font(g, "8px monospace")
		_t(g, k, kx, ky, dim)
	var n := Moves.nades_of(m)
	key.call("[G]", x + 6, y + 14)
	_font(g, "11px monospace")
	_t(g, "💣", x + 26, y + 15, Color.WHITE if n > 0 else Color(1, 1, 1, 0.35))
	for i in Moves.NADE_MAX:
		_rect(g, "#ffd54a" if i < n else Color(1, 1, 1, 0.12), x + 44 + i * 8, y + 7, 5, 8)
	key.call("[⇧]", x + 94, y + 14)
	var cd := Sortie.f(s, "rollCd")
	var tired := (float(s["stam"]) if s.get("stam") != null else Ent.max_stam(s)) < Moves.ROLL_COST
	_font(g, "bold 9px monospace")
	_t(g, I18n.t("ROLL"), x + 116, y + 14, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.5) if cd > 0 else Css.c("#ffaa33") if tired else C.acc)
	var bx := x + 120 + g.measure_text(I18n.t("ROLL"))
	var bw := x + w - 8 - bx
	_rect(g, "#141612", bx, y + 8, bw, 5)
	_rect(g, Color(120 / 255.0, 150 / 255.0, 110 / 255.0, 0.7) if cd > 0 else Css.c("#ffaa33") if tired else C.acc, bx, y + 8, bw * (1 - minf(1.0, cd / (Moves.ROLL_MS + Moves.ROLL_CD))), 5)
	key.call("[Q]", x + 6, y + 31)
	var slung: bool = s.get("knifeReady", false)
	var dry: bool = int(s["ammo"]) <= 0 and int(s.get("magsLeft", 0)) <= 0 and int(s.get("_loose", 0)) <= 0
	_font(g, "bold 9px monospace")
	var mel: Dictionary = DWeapons.MELEE[DWeapons.melee_of(s)]
	var wpn: Dictionary = DWeapons.WPN.get(s["weapon"], DWeapons.WPN["rifle"])
	var label: String = "%s %s" % [mel["icon"], I18n.t(mel["name"]).to_upper()] if slung else "🔫 " + I18n.t(wpn["name"])
	while g.measure_text(label) > 150 and label.length() > 4:
		label = label.left(label.length() - 2) + "…"
	_t(g, label, x + 26, y + 31, Css.c("#ffcc66") if slung else C.txt)
	key.call(I18n.t("[F] MELEE"), x + 6, y + 44)
	var rx := x + 16 + g.measure_text(I18n.t("[F] MELEE"))
	_font(g, "8px monospace")
	var rl := I18n.t("RELOADING…") if s["state"] == "reload" else I18n.t("[R] RELOAD · {n} LOOSE", {n = int(s["_loose"])}) if int(s.get("_loose", 0)) > 0 else I18n.t("[R] RELOAD")
	_t(g, rl, rx, y + 44, C.dng if dry else dim)
	if now - Sortie.f(s, "swapAt", -1e9) < 220:
		_rect(g, Color(1, 220 / 255.0, 120 / 255.0, 0.3 * (1 - (now - float(s["swapAt"])) / 220.0)), x + 2, y + 21, w - 4, 13)
	_font(g, "9px monospace")
	_t(g, I18n.t("SHIFT ROLL · G GRENADE · F MELEE · R RELOAD · Q GUN/MELEE"), 12, CH - 24, Color(160 / 255.0, 170 / 255.0, 120 / 255.0, 0.55))


# ── Checkpoint banner (render/checkpoint.js) ───────────────────────

static func d_checkpoint_banner(g: Canvas2D, m: Dictionary) -> void:
	var cb: Variant = m.get("_checkpointBanner")
	if not (cb is Dictionary):
		return
	if cb.get("at") == null:
		cb["at"] = m.get("simNow", 0.0)
	var age := float(m.get("simNow", 0.0)) - float(cb["at"])
	if age >= CHECKPOINT_DUR:
		m["_checkpointBanner"] = null
		return
	var alpha := maxf(0.0, minf(1.0, minf(age / 150.0, (CHECKPOINT_DUR - age) / 500.0)))
	var title := I18n.t("CHECKPOINT")
	var sub := I18n.t(cb["act"]).to_upper() + ((" · " + I18n.t("retry {n}", {n = int(cb["retry"])})) if int(cb.get("retry", 0)) > 0 else "")
	g.save()
	g.global_alpha = alpha
	_font(g, "10px monospace")
	var w := maxf(200.0, g.measure_text(sub) + 36)
	var x := (CW - w) / 2
	var y := 64.0
	_rect(g, Color(0, 0, 0, 0.72), x, y, w, 40)
	g.stroke_style = Css.c("#ffcc44")
	g.line_width = 1
	g.stroke_rect(x + 0.5, y + 0.5, w - 1, 39)
	_font(g, "bold 13px monospace")
	_t(g, " ".join(PackedStringArray(Array(title.split("")))), CW / 2, y + 17, "#ffcc44", "center")
	_font(g, "10px monospace")
	_t(g, sub, CW / 2, y + 32, C.txt, "center")
	g.restore()


# ── Grade box (render/report.js) ───────────────────────────────────

static func d_report_grade(g: Canvas2D, rep: Dictionary, cx: float, y: float, alpha: float = 1.0) -> void:
	var rows := SortieReport.report_rows(rep)
	var half := ceili(rows.size() / 2.0)
	var w := 500.0
	var h := 18.0 + half * 13
	var x := cx - w / 2
	g.save()
	g.global_alpha = alpha
	_rect(g, Color(6 / 255.0, 12 / 255.0, 6 / 255.0, 0.9), x, y, w, h)
	g.stroke_style = C.uib
	g.line_width = 1
	g.stroke_rect(x + 0.5, y + 0.5, w - 1, h - 1)
	var col: Variant = Report.GRADE_COL.get(rep["grade"], C.txt)
	_font(g, "8px monospace")
	_t(g, I18n.t("GRADE"), x + 36, y + 14, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.6), "center")
	_font(g, "bold 40px monospace")
	_t(g, rep["grade"], x + 36, y + h / 2 + 22, col, "center")
	g.stroke_style = C.uib
	g.begin_path()
	g.move_to(x + 72.5, y + 6)
	g.line_to(x + 72.5, y + h - 6)
	g.stroke()
	for i in rows.size():
		var col_x := x + 84 + (0.0 if i < half else 210.0)
		var ry := y + 16 + (i % half) * 13
		_font(g, "9px monospace")
		_t(g, str(rows[i][0]), col_x, ry, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.7))
		_font(g, "bold 10px monospace")
		_t(g, str(rows[i][1]), col_x + 196, ry, C.txt, "right")
	g.restore()


# ── Pause panel (the mission branch of the frame loop) ─────────────

static func d_pause(g: Canvas2D) -> void:
	_rect(g, Color(0, 0, 0, 0.62), 0, 0, CW, CH)
	_rect(g, Color(6 / 255.0, 14 / 255.0, 6 / 255.0, 0.95), CW / 2 - 190, CH / 2 - 80, 380, 190)
	g.stroke_style = C.acc
	g.line_width = 1
	g.stroke_rect(CW / 2 - 189.5, CH / 2 - 79.5, 379, 189)
	_font(g, "bold 28px monospace")
	_t(g, I18n.t("⏸ SORTIE PAUSED"), CW / 2, CH / 2 - 38, C.acc, "center")
	_font(g, "11px monospace")
	_t(g, I18n.t("Esc — resume"), CW / 2, CH / 2 - 12, C.txt, "center")
	_font(g, "10px monospace")
	var dim := Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.65)
	var lines := ["A/D or ←/→ move · Space / mouse hold: fire", "hold fire while moving back = backpedal shooting",
		"W/S: move in depth · C: jump · E: stairs, ladders, doors", "stand by ★ containers to search them",
		"Shift: dodge roll · G: grenade · F: melee", "R: reload · Q: swap gun / melee weapon"]
	for i in lines.size():
		_t(g, I18n.t(lines[i]), CW / 2, CH / 2 + 10 + i * 16, dim, "center")
