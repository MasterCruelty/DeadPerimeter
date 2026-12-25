class_name MissionFront
## The sortie world over the actors (camera space, Canvas2D): floating
## texts, grenades in flight (dNades of src/render/moves.js), the SOS
## timer (dMissionExtras), the door / stair prompts and the van sign
## (dRoomsWorld, dCityWorld, dClimbPrompt).

const MGY := Depth.MGY
const SHARED := ["blood", "shell", "slash", "hit", "blast", "ring"]


## The effects shared with the siege (SiegeFx), over the actors in
## camera space.
static func draw_shared(ci: CanvasItem, view: Transform2D, m: Dictionary, now: float) -> void:
	for e: Dictionary in m["effects"]:
		if e["type"] in SHARED:
			SiegeFx.d_fx(ci, view, e, now, ground_under(e))
	for b: Dictionary in m["bullets"]:
		SiegeFx.d_blt(ci, view, b)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Marks left on the floor, under the actors.
static func draw_marks(ci: CanvasItem, view: Transform2D, m: Dictionary, now: float) -> void:
	for e: Dictionary in m["effects"]:
		SiegeFx.leave_mark(e, now, ground_under(e))
	Decals.draw(ci, view)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Effects start at chest or gun height; a blast on the ground.
static func ground_under(e: Dictionary) -> float:
	return float(e["y"]) + (2.0 if e["type"] == "blast" else 27.0)


static func draw(g: Canvas2D, m: Dictionary, now: float) -> void:
	_near(g, m)
	# Blood, casings, sparks, blasts and bullets are painted with the
	# actors (draw_shared); the floating texts stay on this layer.
	for e: Dictionary in m["effects"]:
		if e["type"] == "txt":
			d_text(g, e, now)
	d_nades(g, m, now)
	# SOS timer.
	var sd: Variant = m.get("side")
	if sd is Dictionary and MissionExtras.CLOCKED.has(sd["type"]) and sd["state"] == "active":
		var left: Variant = MissionExtras.sos_left(m, now)
		if sd["type"] == "drop" and m.get("room") == null:
			_label(g, float(sd["x"]), MGY - 62 + Depth.dep(sd), "📦 %ds" % int(left), "#ff5544" if int(left) < 15 else "#ffd54a", now)
		for r: Dictionary in m.get("rescuables", []):
			if r["id"] == sd.get("rid") and left != null:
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


# ── Near things ────────────────────────────────────────────────────

const NEAR_K := 1.28
const NEAR_BOX := Rect2(0, 0, 210, 58)
const NEAR_KINDS := 5
## Highest point of the near things on screen: under the street's front
## edge, where nobody walks and nothing lies.
const NEAR_Y := World.CH - 50.0


## Things in shadow between the viewer and the street, sliding
## past faster than it does.
static func _near(g: Canvas2D, m: Dictionary) -> void:
	if Gfx.level == Gfx.LOW or m.get("room") != null:
		return
	var plan := Places.plan_of(m)
	var cam := float(m.get("cameraX", 0.0))
	var off := cam * (1.0 - NEAR_K)
	var seed := int(plan["seed"])
	var i := int(floor((cam * NEAR_K - 220) / 610.0))
	g.global_composite_operation = "premul"
	for n in 3:
		var h := Humanoid.hash_of("near%d|%d" % [seed, i + n])
		var x := (i + n) * 610.0 + (h >> 4) % 340
		var sx := x + off - cam
		if sx > -NEAR_BOX.size.x and sx < World.CW:
			var kind := h % NEAR_KINDS
			g.draw_texture(near_tex(kind), Rect2(x + off, NEAR_Y, NEAR_BOX.size.x, NEAR_BOX.size.y))
	g.global_composite_operation = "source-over"


static func near_tex(kind: int) -> Texture2D:
	return Scenery.bake("near|%d" % kind, NEAR_BOX, 1.6, func(p: Scenery.Pen) -> void: _paint_near(p, kind))


## Each thing has a face turned to the sky and one turned to the viewer:
## in full shadow, but lighter than the kerb it stands on.
static func _paint_near(p: Scenery.Pen, kind: int) -> void:
	var top := Color(0.205, 0.230, 0.285)
	var face := Color(0.112, 0.126, 0.160)
	var foot := Color(0.030, 0.034, 0.046)
	var dark := Color(0.022, 0.025, 0.034)
	var H := NEAR_BOX.size.y
	p.glow(105, H, 100, 18, Color(0, 0, 0, 0.7), false)
	match kind:
		0:   # broken concrete with its bars
			for b: Array in [[64, 26, 54, 5], [122, 18, 134, 2], [142, 24, 160, 8]]:
				p.line(b[0], b[1], b[2], b[3], 2.6, Color(0.20, 0.125, 0.09))
			_near_face(p, [Vector2(6, H), Vector2(28, 38), Vector2(60, 26), Vector2(84, 34), Vector2(104, 26), Vector2(120, 18), Vector2(156, 31), Vector2(178, 46), Vector2(202, H)], face, foot)
			p.poly(PackedVector2Array([Vector2(28, 38), Vector2(60, 26), Vector2(84, 34), Vector2(58, 41)]), top)
			p.poly(PackedVector2Array([Vector2(92, 31), Vector2(120, 18), Vector2(156, 31), Vector2(124, 37)]), top.lightened(0.05))
			p.poly(PackedVector2Array([Vector2(84, 34), Vector2(92, 31), Vector2(98, H), Vector2(80, H)]), dark)
			for q: Array in [[14, 53, 9, 5], [186, 52, 11, 6], [70, 52, 8, 5]]:
				p.ell(q[0], q[1], q[2], q[3], face.lightened(0.04))
				p.ell(q[0] - 1, q[1] - 2, q[2] * 0.7, q[3] * 0.45, top)
		1:   # the roof of a car
			_near_face(p, [Vector2(6, H), Vector2(12, 45), Vector2(52, 38), Vector2(160, 38), Vector2(198, 45), Vector2(205, H)], Color(0.165, 0.090, 0.078), foot)
			p.poly(PackedVector2Array([Vector2(12, 45), Vector2(52, 37), Vector2(162, 37), Vector2(198, 45), Vector2(160, 44), Vector2(50, 44)]), Color(0.27, 0.155, 0.130))
			p.poly(PackedVector2Array([Vector2(50, 40), Vector2(73, 15), Vector2(135, 15), Vector2(163, 40)]), Color(0.140, 0.078, 0.068))
			p.poly(PackedVector2Array([Vector2(70, 18), Vector2(80, 9), Vector2(127, 9), Vector2(138, 18)]), Color(0.31, 0.180, 0.150))
			for g: Array in [[61, 38, 79, 20, 102, 20, 102, 38], [108, 38, 108, 20, 130, 20, 149, 38]]:
				p.poly(PackedVector2Array([Vector2(g[0], g[1]), Vector2(g[2], g[3]), Vector2(g[4], g[5]), Vector2(g[6], g[7])]), Color(0.040, 0.050, 0.068))
			p.poly(PackedVector2Array([Vector2(82, 38), Vector2(92, 20), Vector2(98, 20), Vector2(89, 38)]), Color(0.105, 0.130, 0.170))
			p.poly(PackedVector2Array([Vector2(112, 38), Vector2(119, 28), Vector2(127, 25), Vector2(124, 32), Vector2(133, 38)]), dark)
			p.line(105, 45, 105, H, 1.4, dark)
			p.line(88, 49, 97, 49, 2.0, Color(0.27, 0.155, 0.130))
		2:   # wire on stakes
			for c in 9:
				p.ring(33 + c * 18.0, 37, 13, 2.2, Color(0.075, 0.084, 0.106))
				p.ring(30 + c * 18.0, 36, 13, 2.2, Color(0.200, 0.215, 0.250))
				p.line(28 + c * 18.0, 20, 34 + c * 18.0, 26, 1.8, Color(0.25, 0.27, 0.31))
			for st: Array in [[30, 44, 12], [168, 156, 14]]:
				p.line(st[0], H, st[1], st[2], 7.0, Color(0.120, 0.098, 0.082))
				p.line(st[0] - 1.6, H, st[1] - 1.6, st[2], 2.6, Color(0.225, 0.185, 0.150))
		3:   # sandbags
			for row in 3:
				for k in 5 - row:
					var c := Vector2(34 + row * 17 + k * 34, H - 8 - row * 13)
					var t := 0.88 + 0.24 * fposmod(k * 0.37 + row * 0.61, 1.0)
					p.ell(c.x, c.y + 1.5, 20, 9.0, dark)
					p.ell(c.x, c.y, 18.6, 8.0, Color(0.135 * t, 0.122 * t, 0.100 * t))
					p.ell(c.x - 1, c.y - 3.0, 15.0, 4.0, Color(0.225 * t, 0.205 * t, 0.165 * t))
					p.line(c.x + 14, c.y - 3, c.x + 15.5, c.y + 3, 1.4, dark)
		4:   # a barrier and a bent sign
			p.line(160, H, 150, 10, 5.0, Color(0.10, 0.11, 0.135))
			p.line(158.6, H, 148.6, 10, 1.8, top)
			p.poly(PackedVector2Array([Vector2(126, 8), Vector2(172, 0), Vector2(178, 26), Vector2(132, 32)]), Color(0.19, 0.155, 0.075))
			p.poly(PackedVector2Array([Vector2(129, 10.5), Vector2(170, 3.4), Vector2(174.6, 23.8), Vector2(134, 29)]), Color(0.29, 0.235, 0.105))
			p.line(140, 17.6, 164, 13.6, 3.0, dark)
			p.line(142, 23.6, 158, 21, 3.0, dark)
			_near_face(p, [Vector2(16, H), Vector2(27, 42), Vector2(36, 27), Vector2(118, 27), Vector2(127, 42), Vector2(138, H)], face, foot)
			p.poly(PackedVector2Array([Vector2(36, 27), Vector2(43, 21), Vector2(112, 21), Vector2(118, 27)]), top)
			for k in 3:
				var x := 45.0 + k * 26.0
				p.poly(PackedVector2Array([Vector2(x, 40), Vector2(x + 8, 30), Vector2(x + 18, 30), Vector2(x + 10, 40)]), Color(0.23, 0.115, 0.075))


## A shape shaded from `hi` at its top to `lo` at its foot.
static func _near_face(p: Scenery.Pen, pts: Array, hi: Color, lo: Color) -> void:
	var a := PackedVector2Array(pts)
	var y0 := INF
	for q in a:
		y0 = minf(y0, q.y)
	var cols := PackedColorArray()
	for q in a:
		cols.append(hi.lerp(lo, (q.y - y0) / (NEAR_BOX.size.y - y0)))
	p.shade(a, cols)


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
	g.fill_text(Pad.label("E"), x - w / 2 + 12, y - 1.5 + b)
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

## The floating texts (damage, pickups, notices).
static func d_text(g: Canvas2D, e: Dictionary, now: float) -> void:
	var life := (now - float(e["at"])) / float(e["dur"])
	if life >= 1 or life < 0:
		return
	var y := float(e["y"]) - 34.0 * (1.0 - (1.0 - life) * (1.0 - life))
	var a := minf(1.0, (1.0 - life) * 1.8)
	var col := Css.c(e["col"] if e.get("col") else "#fff")
	g.font = "bold %spx monospace" % str(13 - life * 3)
	g.text_align = "center"
	g.fill_style = Color(0, 0, 0, a * 0.75)
	g.fill_text(str(e["v"]), float(e["x"]) + 0.8, y + 1.0)
	g.fill_style = Color(col, col.a * a)
	g.fill_text(str(e["v"]), float(e["x"]), y)
	g.text_align = "left"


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
