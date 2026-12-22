class_name MissionFront
## The sortie world over the actors (camera space, Canvas2D): effects
## (dFx of src/render/effects.js, with the grenade blast), bullets
## (dBlt), grenades in flight (dNades of src/render/moves.js), the SOS
## timer (dMissionExtras), the door / stair prompts and the van sign
## (dRoomsWorld, dCityWorld, dClimbPrompt).

const MGY := Depth.MGY


static func draw(g: Canvas2D, m: Dictionary, now: float) -> void:
	for e: Dictionary in m["effects"]:
		d_fx(g, e, now)
	for b: Dictionary in m["bullets"]:
		d_blt(g, b)
	d_nades(g, m, now)
	# SOS timer.
	var sd: Variant = m.get("side")
	if sd is Dictionary and sd["type"] == "sos" and sd["state"] == "active":
		var left: Variant = MissionExtras.sos_left(m, now)
		for r: Dictionary in m.get("rescuables", []):
			if r["id"] == sd["rid"] and left != null:
				_label(g, float(r["x"]), MGY - 96 + Depth.dep(r), "🆘 %ds" % int(left), "#ff5544" if int(left) < 15 else "#88ddff", now)
	if m["objective"] == "explore":
		_rooms_world(g, m, now)
		if m.get("room") == null and m.get("_ventured", false):
			var p := CityMission.leave_progress(m, now)
			var b := sin(now / 240.0) * 2
			var vx := CityMission.VAN_X
			g.font = "bold 9px monospace"
			g.text_align = "center"
			g.fill_style = Css.c("#88ee99") if p > 0 else Color(200 / 255.0, 220 / 255.0, 180 / 255.0, 0.8)
			g.fill_text(I18n.t("LOADING UP…") if p > 0 else I18n.t("🚐 LEAVE HERE"), vx, MGY - 62 + MissionActors.VAN_DEPTH + b)
			g.text_align = "left"
			if p > 0:
				g.fill_style = Color(0, 0, 0, 0.6)
				g.fill_rect(vx - 30, MGY - 56 + MissionActors.VAN_DEPTH, 60, 5)
				g.fill_style = Css.c("#88ee99")
				g.fill_rect(vx - 30, MGY - 56 + MissionActors.VAN_DEPTH, 60 * p, 5)
	_climb_prompt(g, m, now)


static func _label(g: Canvas2D, x: float, y: float, text: String, col: String, now: float) -> void:
	var b := sin(now / 200.0) * 2
	g.font = "bold 9px monospace"
	g.text_align = "center"
	g.fill_style = Color(0, 0, 0, 0.6)
	g.fill_text(text, x + 1, y + b + 1)
	g.fill_style = Css.c(col)
	g.fill_text(text, x, y + b)
	g.text_align = "left"


## "E" key prompt (doors, stairs, ladders).
static func prompt(g: Canvas2D, x: float, y: float, text: String, now: float) -> void:
	var b := sin(now / 260.0) * 1.5
	g.font = "bold 10px monospace"
	var w := g.measure_text(text) + 30
	g.fill_style = Color(8 / 255.0, 10 / 255.0, 6 / 255.0, 0.88)
	g.fill_rect(x - w / 2, y - 14 + b, w, 18)
	g.stroke_style = Color(232 / 255.0, 216 / 255.0, 176 / 255.0, 0.7)
	g.line_width = 1
	g.stroke_rect(x - w / 2 + 0.5, y - 13.5 + b, w - 1, 17)
	g.fill_style = Css.c("#ffd54a")
	g.fill_rect(x - w / 2 + 5, y - 11 + b, 14, 12)
	g.fill_style = Css.c("#111")
	g.text_align = "center"
	g.fill_text("E", x - w / 2 + 12, y - 1.5 + b)
	g.fill_style = Css.c("#e8d8b0")
	g.fill_text(text, x + 9, y - 1.5 + b)
	g.text_align = "left"


static func _rooms_world(g: Canvas2D, m: Dictionary, now: float) -> void:
	var near: Variant = Rooms.door_at(m)
	if m.get("room") != null:
		if near is String:
			prompt(g, Rooms.ROOM_EXIT_X + 40, MGY - 96, I18n.t("BACK TO THE STREET"), now)
		return
	if near is Dictionary:
		prompt(g, float(near["x"]), MGY - 96, I18n.t("ENTER · {room}", {room = I18n.t(Rooms.ROOM_KINDS[near["kind"]]["name"]).to_upper()}), now)


static func _climb_prompt(g: Canvas2D, m: Dictionary, now: float) -> void:
	var s: Dictionary = m["soldier"]
	if float(s["hp"]) <= 0 or s.get("climbing") != null or Depth.jy(s) != 0.0 or Rooms.door_at(m) != null:
		return
	var l: Variant = Mission.ladder_at(m, s)
	if l == null:
		return
	var top := Depth.sy(s) < 0
	prompt(g, float(l["x"]), float(l["yTop"]) - 70 if top else MGY - 96, I18n.t("GO DOWN") if top else I18n.t("UPSTAIRS") if l["type"] == "stairs" else I18n.t("CLIMB"), now)


# ── Effects ────────────────────────────────────────────────────────

static func d_fx(g: Canvas2D, e: Dictionary, now: float) -> void:
	var life := (now - float(e["at"])) / float(e["dur"])
	if life >= 1 or life < 0:
		return
	g.save()
	g.global_alpha = 1 - life
	g.translate(float(e["x"]), float(e["y"]))
	match e["type"]:
		"blood":
			g.fill_style = C.bld
			for d: Dictionary in e["drops"]:
				var gv := life * life * 22
				g.begin_path()
				g.arc(float(d["x"]) + float(d["vx"]) * life * 18, float(d["y"]) + float(d["vy"]) * life * 14 + gv, float(d["r"]) * (1 - life * 0.4), 0, TAU)
				g.fill()
		"shell":
			g.fill_style = Css.c("#ccaa22")
			g.save()
			g.translate(float(e["vx"]) * life * 30, life * life * 25)
			g.rotate(life * 9)
			g.fill_rect(-2, -5, 4, 10)
			g.restore()
		"txt":
			g.fill_style = Css.c(e["col"] if e.get("col") else "#fff")
			g.font = "bold %spx monospace" % str(13 - life * 3)
			g.text_align = "center"
			g.fill_text(str(e["v"]), 0, -life * 34)
			g.text_align = "left"
		"slash":
			g.stroke_style = Color(1, 220 / 255.0, 100 / 255.0, (1 - life) * 0.9)
			g.line_width = 2.5 - life * 1.5
			_line(g, -14, -10, 14, 10)
			_line(g, -10, 10, 10, -10)
			g.stroke_style = Color(1, 1, 200 / 255.0, (1 - life) * 0.5)
			g.line_width = 1
			_line(g, -7, -5, 7, 5)
		"hit":
			g.fill_style = Color(1, 160 / 255.0, 0, 0.7)
			g.begin_path()
			g.arc(0, 0, 10 * (1 - life), 0, TAU)
			g.fill()
		"blast":
			_blast(g, e, life)
	g.restore()


static func _line(g: Canvas2D, x0: float, y0: float, x1: float, y1: float) -> void:
	g.begin_path()
	g.move_to(x0, y0)
	g.line_to(x1, y1)
	g.stroke()


## Grenade: flash + fireball, a ground shock ring, smoke rising and
## debris thrown out (seeded per blast so it doesn't flicker).
static func _blast(g: Canvas2D, e: Dictionary, life: float) -> void:
	var r := Sortie.f(e, "r", 90.0)
	var sd := Sortie.f(e, "seed")
	var rnd := func(i: float) -> float:
		var v := sin(sd + i * 12.9898) * 43758.5453
		return v - floorf(v)
	g.global_alpha = 1
	for i in 7:
		var a: float = PI * (1.1 + float(rnd.call(i)) * 0.8)
		var d: float = r * (0.15 + life * (0.35 + float(rnd.call(i + 9)) * 0.3))
		var pr: float = 10 + float(rnd.call(i + 3)) * 12 + life * 16
		g.fill_style = Color(52 / 255.0, 48 / 255.0, 44 / 255.0, 0.5 * (1 - life))
		g.begin_path()
		g.arc(cos(a) * d * 0.6, sin(a) * d - life * 26, pr, 0, TAU)
		g.fill()
	if life < 0.35:
		var k := life / 0.35
		g.stroke_style = Color(1, 230 / 255.0, 190 / 255.0, 0.5 * (1 - k))
		g.line_width = 3 * (1 - k) + 0.5
		g.begin_path()
		g.ellipse(0, 2, r * (0.3 + k), r * (0.3 + k) * 0.28, 0, 0, TAU)
		g.stroke()
	if life < 0.4:
		var k := life / 0.4
		var fr := r * (0.35 + 0.35 * minf(1.0, k * 3))
		g.fill_style = g.radial_gradient(0, -6, 0, 0, -6, fr).add_stop(0, Color(1, 250 / 255.0, 220 / 255.0, 1 - k)) \
			.add_stop(0.35, Color(1, 170 / 255.0, 50 / 255.0, 0.9 * (1 - k))).add_stop(0.7, Color(200 / 255.0, 60 / 255.0, 10 / 255.0, 0.6 * (1 - k))).add_stop(1, Color(120 / 255.0, 30 / 255.0, 0, 0))
		g.begin_path()
		g.arc(0, -6, fr, 0, TAU)
		g.fill()
	g.fill_style = Color(40 / 255.0, 34 / 255.0, 28 / 255.0, 1 - life)
	for i in 12:
		var vx: float = (float(rnd.call(i + 20)) - 0.5) * 9
		var vy: float = -2 - float(rnd.call(i + 40)) * 5
		g.fill_rect(vx * life * 24, vy * life * 20 + life * life * 60, 2 + float(rnd.call(i)) * 2, 2)


static func d_blt(g: Canvas2D, b: Dictionary) -> void:
	g.save()
	g.translate(float(b["x"]), float(b["y"]))
	g.rotate(atan2(float(b["dy"]), float(b["dx"])))
	if b.get("spit", false):
		g.fill_style = g.linear_gradient(-10, 0, 0, 0).add_stop(0, Color(120 / 255.0, 200 / 255.0, 40 / 255.0, 0)).add_stop(1, Color(160 / 255.0, 240 / 255.0, 80 / 255.0, 0.85))
		g.fill_rect(-10, -1.5, 10, 3)
		g.fill_style = Css.c("#a8e060")
		g.begin_path()
		g.arc(0, 0, 3, 0, TAU)
		g.fill()
		g.fill_style = Css.c("#cfff8a")
		g.begin_path()
		g.arc(-1, 0, 1.2, 0, TAU)
		g.fill()
	else:
		g.fill_style = g.linear_gradient(-14, 0, 0, 0).add_stop(0, Color(1, 200 / 255.0, 0, 0)).add_stop(1, Css.c("#ff7733") if b.get("hostile", false) else C.trc)
		g.fill_rect(-14, -1, 14, 2)
		g.fill_style = Color.WHITE
		g.fill_rect(-2, -1.5, 5, 3)
	g.restore()


static func d_nades(g: Canvas2D, m: Dictionary, now: float) -> void:
	for n: Dictionary in m.get("nades", []) if m.get("nades") is Array else []:
		var x := float(n["x"])
		var y := float(n["y"])
		g.save()
		g.translate(x, y)
		g.group("nade-shadow", func(c: Canvas2D) -> void:
			c.fill_style = Color(0, 0, 0, 0.3)
			c.begin_path()
			c.ellipse(0, 5, 5, 1.4, 0, 0, TAU)
			c.fill())
		g.rotate(float(n["spin"]))
		g.group("nade", _nade)
		g.restore()
		var left := Moves.NADE_FUSE - (now - float(n["at"]))
		if int(floor(now / (70.0 if left < 500 else 160.0))) % 2 == 0:
			g.fill_style = Color(1, 60 / 255.0, 40 / 255.0, 0.95)
			g.begin_path()
			g.arc(x, y - 1, 1.6, 0, TAU)
			g.fill()


static func _nade(c: Canvas2D) -> void:
	c.fill_style = Css.c("#10140c")
	c.begin_path()
	c.ellipse(0, 0, 5.4, 6.4, 0, 0, TAU)
	c.fill()
	c.fill_style = Css.c("#4a5c32")
	c.begin_path()
	c.ellipse(0, 0, 4.4, 5.4, 0, 0, TAU)
	c.fill()
	c.fill_style = Css.c("#6e8448")
	c.fill_rect(-2.6, -3.4, 1.8, 2.2)
	c.fill_style = Css.c("#9a9a90")
	c.fill_rect(-1.8, -8.4, 3.6, 2.6)
	c.fill_rect(1.4, -8, 1.2, 6)
