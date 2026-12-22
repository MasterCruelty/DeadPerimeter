class_name MissionActors
## Everything standing in the sortie's depth band, sorted back to front
## (the items pass of dMissionWorld in src/update/mission.js, with
## dObstacle, extrasDrawables of src/render/missionExtras.js,
## cityDrawables of src/render/cityMission.js, dForkMedian,
## defendDrawables, the pickups, dExtractionAPC and dVaccineVial).
##
## Drawn on a CanvasItem: actors through the siege painters (People,
## Zombies via SiegeView, placed at their depth by Depth.at_depth), the
## props as SpriteCache frames painted once by VecCanvas (keyed by what
## changes their look: searched, open, blinking, a pulse step), so no
## vector drawing happens per frame. Text on them goes through RichLine.

const MGY := Depth.MGY
const VAN_DEPTH := 6.0
const BOX := Rect2(-60, -70, 120, 80)


static func _txt(ci: CanvasItem, xf: Transform2D, p: Vector2, s: String, size: int, col: Color, bold: bool = true, align: int = 0) -> void:
	ci.draw_set_transform_matrix(xf)
	RichLine.draw(ci, Style.bold() if bold else Style.regular(), p, s, size, col, align)


static func _frame(key: String, box: Rect2, paint: Callable) -> SpriteCache.Frame:
	return SpriteCache.frame("mi|" + key, box, paint, 2.0)


## Draw `f` (painted around the origin = the item's foot at x, MGY) with
## the item's depth transform.
static func _blit(ci: CanvasItem, f: SpriteCache.Frame, xf: Transform2D, x: float, alpha: float = 1.0) -> void:
	LivePaint.blit(ci, f, xf * Transform2D(0.0, Vector2(x, MGY)), 0.0, Color(1, 1, 1, alpha))


static func draw(ci: CanvasItem, m: Dictionary, now: float, view: Transform2D) -> void:
	# The fallen first (on the ground, back to front).
	var dead: Array = (m["zombies"] as Array).filter(func(z: Dictionary) -> bool: return z["state"] == "dead")
	dead.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Depth.dep(a) < Depth.dep(b))
	for z: Dictionary in dead:
		z["lane"] = 0
		SiegeView.d_zombie(ci, Depth.at_depth(view, float(z["x"]), Depth.dep(z), Depth.sy(z)), z, now)
	var items: Array = []
	var add := func(x: float, d: float, fn: Callable, y_off: float = 0.0) -> void:
		items.append([d, x, fn, y_off])
	for o: Dictionary in m["obstacles"]:
		add.call(float(o["x"]), Depth.dep(o), _d_obstacle_item.bind(o, now))
	var al: Variant = m.get("alarm")
	if al is Dictionary:
		add.call(float(al["x"]), Depth.dep(al), _d_alarm_car.bind(al, now))
	var sd: Variant = m.get("side")
	if sd is Dictionary and sd["type"] == "cache":
		add.call(float(sd["x"]), Depth.dep(sd), _d_cache.bind(sd, now))
	elif sd is Dictionary and sd["type"] == "nest":
		add.call(float(sd["x"]), Depth.dep(sd), _d_nest.bind(sd, now))
	if m["objective"] == "explore" and m.get("room") == null:
		add.call(CityMission.VAN_X, VAN_DEPTH, _d_van.bind(now))
		for s: Dictionary in m.get("segs", []) if m.get("segs") is Array else []:
			if not s["locked"]:
				continue
			for k in range(1, 5):
				var x := float(s["x0"]) + k * 3
				add.call(x, Js.rnd(k * Depth.BAND / 4.4), _d_barricade_stack.bind(x, k))
	if m.get("fork") is Dictionary and m.get("room") == null:
		items.append([Depth.fork_mid(), 0.0, _d_fork_median.bind(m), 0.0, true])
	if m["objective"] == "defend":
		_defend_drawables(m, now, add)
	for p: Dictionary in m["pickups"]:
		if not p["collected"]:
			add.call(float(p["x"]), Depth.dep(p), _d_pickup.bind(p, now), Depth.sy(p))
	for z: Dictionary in m["zombies"]:
		if z["state"] != "dead" and z["activated"]:
			z["lane"] = 0
			add.call(float(z["x"]), Depth.dep(z), _d_zombie.bind(z, now), Depth.sy(z))
	for r: Dictionary in m.get("rescuables", []):
		if r["state"] == "dead" or float(r["hp"]) <= 0:
			continue
		add.call(float(r["x"]), Depth.dep(r), _d_rescuable.bind(r, now), Depth.sy(r))
	for h: Dictionary in m.get("humans", []):
		add.call(float(h["x"]), Depth.dep(h) - (0.5 if h["state"] == "dead" else 0.0), _d_human.bind(h, now))
	var emb: Dictionary = m["extraction"]["soldierEmbarked"] if m.get("extraction") is Dictionary else {}
	var squad := func(p: Dictionary, lead: bool) -> void:
		if emb.get(p["id"], false) or float(p["x"]) < -1000:
			return
		var lift := Depth.sy(p) + Depth.jy(p)
		if Depth.jy(p) < -2:
			add.call(float(p["x"]), Depth.dep(p) - 0.1, _d_jump_shadow.bind(p), Depth.sy(p))
		add.call(float(p["x"]), Depth.dep(p) + (0.05 if lead else 0.0), _d_squad.bind(m, p, lead, now), lift)
	for f: Dictionary in m.get("followers", []):
		squad.call(f, false)
	squad.call(m["soldier"], true)
	if m.get("extraction") is Dictionary:
		var e: Dictionary = m["extraction"]
		add.call(float(e["x"]), Sortie.f(e, "depth"), _d_apc.bind(e, now))
	# Stable sort by depth (the React sort keeps the push order on ties).
	for i in items.size():
		items[i].append(i)
	items.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[a.size() - 1] < b[b.size() - 1]))
	for it: Array in items:
		var fn: Callable = it[2]
		if it.size() > 5:   # raw: draws at its own depths
			fn.call(ci, view)
		else:
			fn.call(ci, Depth.at_depth(view, it[1], maxf(0.0, it[0]), it[3]))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


# ── Actors ─────────────────────────────────────────────────────────

static func _d_zombie(ci: CanvasItem, xf: Transform2D, z: Dictionary, now: float) -> void:
	SiegeView.d_zombie(ci, xf, z, now)


static func _d_rescuable(ci: CanvasItem, xf: Transform2D, r: Dictionary, now: float) -> void:
	var rc := {
		id = r["id"], name = r["name"], weapon = "pistol", x = r["x"], lane = 0, hp = r["hp"], maxHp = r["maxHp"],
		ammo = 0, maxAmmo = 1, state = "walk" if r["state"] == "following" else "idle", facing = r["facing"],
		walkPhase = r.get("walkPhase", 0.0), hurtTimer = r.get("hurtTimer", 0.0),
		civilian = r.get("questId") == null, veteran = r.get("questId") != null, onRoof = false, onExpedition = false, unarmed = true, npc = true,
	}
	SiegeView.d_soldier(ci, xf, rc, now, false)
	var x := float(r["x"])
	if r.get("questId") != null:
		_txt(ci, xf, Vector2(x, MGY - 92), "📋 " + str(r["name"]), 9, Color("#ffd54a"))
	if r["state"] == "idle":
		_txt(ci, xf, Vector2(x, MGY - 60 + sin(now / 240.0) * 2), "!", 14, Color("#88ddff"))


static func _d_human(ci: CanvasItem, xf: Transform2D, h: Dictionary, now: float) -> void:
	var hc := h.duplicate()
	hc["lane"] = 0
	hc["onExpedition"] = false
	hc["npc"] = true
	hc["civilian"] = not h.get("bandit", false) and not h.get("compact", false)
	hc["bandit"] = bool(h.get("bandit", false))
	hc["swat"] = bool(h.get("compact", false))
	hc["police"] = bool(h.get("compact", false))
	SiegeView.d_soldier(ci, xf, hc, now, false)
	if h["state"] == "dead":
		return
	var px := float(h["x"])
	var py := MGY - 64
	ci.draw_set_transform_matrix(xf)
	var col := Color("#cc2222") if h.get("hostile", false) else Color("#44bb44")
	ci.draw_circle(Vector2(px, py), 2, col)
	if h.get("colonel", false):
		_txt(ci, xf, Vector2(px, py - 6), "★ COL. VOSS", 9, Color("#ffd54a"))
		ci.draw_set_transform_matrix(xf)
	if float(h["hp"]) < float(h["maxHp"]):
		ci.draw_rect(Rect2(px - 11, py + 4, 22, 3), Color(20 / 255.0, 20 / 255.0, 20 / 255.0, 0.7))
		ci.draw_rect(Rect2(px - 11, py + 4, 22 * float(h["hp"]) / float(h["maxHp"]), 3), col)


static func _d_jump_shadow(ci: CanvasItem, xf: Transform2D, p: Dictionary) -> void:
	ci.draw_set_transform_matrix(xf)
	Fx.contact_shadow(ci, float(p["x"]), MGY + 1, 1 + Depth.jy(p) / 160.0, 15)


static func _d_squad(ci: CanvasItem, xf: Transform2D, m: Dictionary, p: Dictionary, lead: bool, now: float) -> void:
	var s := p.duplicate()
	s["lane"] = 0
	s["onExpedition"] = false
	SiegeView.d_soldier(ci, xf, s, now, lead)
	if m.get("_vaccineCarrierId") == p["id"]:
		_d_vial(ci, xf, float(p["x"]), now)


static func _d_vial(ci: CanvasItem, xf: Transform2D, x: float, now: float) -> void:
	var bob := sin(now / 220.0) * 1.6
	var pulse := 0.55 + 0.45 * (sin(now / 180.0) * 0.5 + 0.5)
	var y := MGY - 76 + bob
	ci.draw_set_transform_matrix(xf)
	ci.draw_circle(Vector2(x, y + 4), 10 + pulse * 2, Color(120 / 255.0, 1, 140 / 255.0, 0.30 * pulse))
	ci.draw_rect(Rect2(x - 3, y - 2, 6, 9), Color("#88ff88"))
	ci.draw_rect(Rect2(x - 4, y - 5, 8, 3), Color("#226622"))
	ci.draw_rect(Rect2(x - 2, y, 1, 5), Color(1, 1, 1, 0.55))


# ── Obstacles ──────────────────────────────────────────────────────

static func _d_obstacle_item(ci: CanvasItem, xf: Transform2D, o: Dictionary, now: float) -> void:
	var x := float(o["x"])
	var type: String = o["type"]
	var sw := 28.0 if type == "car" else 30.0 if type == "container" else 16.0
	ci.draw_set_transform_matrix(xf)
	_ellipse_fill(ci, Vector2(x, MGY + 1), sw, 3.5, Color(0, 0, 0, 0.28))
	var searched: bool = o.get("searched", false)
	_blit(ci, obstacle_frame(type), xf, x, 0.55 if searched else 1.0)
	_obstacle_text(ci, xf, type, x, 0.55 if searched else 1.0)
	if searched:
		_txt(ci, xf, Vector2(x, MGY - 28), I18n.t("(empty)"), 7, Color(120 / 255.0, 120 / 255.0, 110 / 255.0, 0.6), false)
	elif o.get("searchable", false):
		var bob := sin(now / 250.0 + x * 0.02) * 2
		_txt(ci, xf, Vector2(x, MGY - 36 + bob), "★", 10, Color(220 / 255.0, 200 / 255.0, 80 / 255.0, 0.75))
		if o.get("_searchAt"):
			var p := minf(1.0, (now - float(o["_searchAt"])) / 700.0)
			ci.draw_set_transform_matrix(xf)
			ci.draw_rect(Rect2(x - 18, MGY - 50, 36, 4), Color(20 / 255.0, 30 / 255.0, 15 / 255.0, 0.8))
			ci.draw_rect(Rect2(x - 17, MGY - 49, 34 * p, 2), Color("#88ee99"))


static func _ellipse_fill(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	ci.draw_colored_polygon(pts, col)


const OBSTACLE_TEXT := {
	"ammo-crate": ["AMMO", 7, "#cc9900", -8.0], "container": ["FORT-OMEGA", 6, "#cc9900", -18.0],
	"sign": ["STOP", 7, "#ffffff", -28.0], "evidence-box": ["EVIDENCE", 6, "#cc8800", -6.0],
}


static func _obstacle_text(ci: CanvasItem, xf: Transform2D, type: String, x: float, alpha: float) -> void:
	if not OBSTACLE_TEXT.has(type):
		return
	var t: Array = OBSTACLE_TEXT[type]
	var s: String = I18n.t(t[0]) if type != "container" and type != "sign" else t[0]
	_txt(ci, xf, Vector2(x, MGY + float(t[3])), s, int(t[1]), Color(Color(t[2]), alpha))


static func _r(g: VecCanvas, col: String, x: float, y: float, w: float, h: float) -> void:
	g.fill_style = Css.c(col)
	g.fill_rect(x, y, w, h)


static func _c(g: VecCanvas, col: String, x: float, y: float, r: float) -> void:
	g.fill_style = Css.c(col)
	g.begin_path()
	g.arc(x, y, r, 0, TAU)
	g.fill()


static func _e(g: VecCanvas, col: String, x: float, y: float, rx: float, ry: float, rot: float = 0.0) -> void:
	g.fill_style = Css.c(col)
	g.begin_path()
	g.ellipse(x, y, rx, ry, rot, 0, TAU)
	g.fill()


## dObstacle, at the origin (x = 0, MGY = 0).
static func obstacle_frame(type: String) -> SpriteCache.Frame:
	return _frame("ob|" + type, BOX, func(g: VecCanvas) -> void: paint_obstacle(g, type))


static func paint_obstacle(g: VecCanvas, type: String) -> void:
	match type:
		"car":
			_r(g, "#3a2a1a", -22, -22, 44, 18)
			_r(g, "#1a1410", -18, -32, 32, 12)
			_c(g, "#101010", -14, -2, 5)
			_c(g, "#101010", 14, -2, 5)
			_c(g, "rgba(255,140,40,0.15)", 0, -26, 18)
		"crate":
			_r(g, "#5a3e18", -12, -18, 24, 18)
			_r(g, "#3e2810", -12, -12, 24, 2)
			_r(g, "#3e2810", -12, -6, 24, 2)
		"sandbag":
			_e(g, "#584030", -8, -4, 10, 5)
			_e(g, "#4a3228", 6, -4, 11, 5, 0.2)
			_e(g, "#503a2e", -2, -11, 11, 5, -0.1)
			_e(g, "#604030", 4, -17, 9, 5, 0.1)
		"ammo-crate":
			_r(g, "#36321e", -14, -20, 28, 20)
			_r(g, "#1a1814", -14, -20, 28, 3)
			_r(g, "#1a1814", -14, -4, 28, 2)
		"container":
			_r(g, "#3a4628", -26, -38, 52, 38)
			_r(g, "#2a3220", -26, -38, 52, 4)
			for cx in range(-22, 19, 8):
				_r(g, "#1a2018", cx, -34, 2, 32)
		"stretcher":
			_r(g, "#9aa0a8", -18, -18, 36, 4)
			_r(g, "#3a3838", -16, -14, 4, 14)
			_r(g, "#3a3838", 12, -14, 4, 14)
			_c(g, "#202020", -14, -1, 3)
			_c(g, "#202020", 14, -1, 3)
			_r(g, "rgba(180,30,30,0.6)", -8, -17, 6, 2)
		"iv":
			_r(g, "#888", -1, -38, 2, 38)
			_c(g, "#aaa", 0, -40, 3)
			_r(g, "#cce6ff", -4, -36, 8, 12)
			_c(g, "#888", 0, 0, 5)
		"wheelchair":
			_r(g, "#2a3038", -8, -22, 16, 4)
			_r(g, "#1a2028", -6, -22, 12, 12)
			_c(g, "#101010", -8, -4, 7)
			_c(g, "#101010", 8, -4, 7)
		"medkit":
			_r(g, "#dddddd", -8, -12, 16, 12)
			_r(g, "#cc1818", -2, -11, 4, 10)
			_r(g, "#cc1818", -7, -7, 14, 2)
		"trash-bin":
			_r(g, "#1a1816", -9, -22, 18, 22)
			_r(g, "#2a2824", -10, -23, 20, 3)
			_r(g, "#3a3028", -6, -18, 12, 8)
		"traffic-cone":
			g.fill_style = Css.c("#cc4400")
			g.begin_path()
			g.move_to(0, -18)
			g.line_to(-6, 0)
			g.line_to(6, 0)
			g.close_path()
			g.fill()
			_r(g, "#fff", -4, -12, 8, 1.5)
			_r(g, "#fff", -5, -6, 10, 1.5)
		"sign":
			_r(g, "#2a2824", -1.5, -38, 3, 38)
			_r(g, "#cc1818", -14, -38, 28, 14)
		"desk":
			_r(g, "#3a2a18", -22, -20, 44, 20)
			_r(g, "#2a1c10", -22, -20, 44, 3)
			_r(g, "#1a1612", -20, -6, 4, 6)
			_r(g, "#1a1612", 16, -6, 4, 6)
			_r(g, "#181818", -8, -36, 16, 14)
			_r(g, "#2a4a5a", -7, -35, 14, 12)
			_r(g, "#1a1410", -3, -22, 6, 4)
			_r(g, "#dcd8c8", 10, -22, 8, 3)
		"locker":
			_r(g, "#3a4a55", -13, -44, 26, 44)
			_r(g, "#2a3640", -13, -44, 26, 3)
			_r(g, "#1a2228", -1, -42, 2, 40)
			_r(g, "#cccccc", -9, -24, 3, 3)
			_r(g, "#cccccc", 6, -24, 3, 3)
			_r(g, "#1a2228", -10, -40, 8, 4)
			_r(g, "#1a2228", 2, -40, 8, 4)
		"filing-cabinet":
			_r(g, "#48402a", -12, -28, 24, 28)
			_r(g, "#2a2418", -12, -28, 24, 2)
			for dy in 3:
				var y := -25.0 + dy * 8
				_r(g, "#2a2418", -12, y, 24, 1)
				_r(g, "#1a1410", -3, y + 3, 6, 1.5)
		"evidence-box":
			_r(g, "#7a6a48", -14, -16, 28, 16)
			_r(g, "#5a4a30", -14, -16, 28, 3)
		"gun-rack":
			_r(g, "#3a2818", -16, -42, 32, 42)
			_r(g, "#2a1c10", -16, -42, 32, 2)
			for dy in 3:
				var y := -36.0 + dy * 12
				_r(g, "#1a1410", -14, y, 28, 1.5)
				_r(g, "#0a0a08", -12, y - 3, 22, 2)
				_r(g, "#0a0a08", 8, y - 6, 4, 4)
		"glass-case":
			_r(g, "#2a2620", -18, -14, 36, 14)
			_r(g, "rgba(180,200,220,0.20)", -17, -26, 34, 14)
			g.stroke_style = Css.c("#9a9088")
			g.line_width = 1
			g.stroke_rect(-17, -26, 34, 14)
			_r(g, "#1a1410", -8, -19, 12, 3)
			_r(g, "#1a1410", -4, -16, 4, 4)
			_r(g, "rgba(255,255,255,0.10)", -15, -25, 6, 12)
		"workbench":
			_r(g, "#4a3220", -24, -18, 48, 18)
			_r(g, "#2a1c10", -24, -18, 48, 3)
			_r(g, "#1a1410", -22, -6, 3, 6)
			_r(g, "#1a1410", 19, -6, 3, 6)
			_r(g, "#5a5048", 4, -24, 10, 8)
			_r(g, "#1a1410", 7, -28, 4, 4)
			_r(g, "#8a8480", -18, -22, 12, 2)
			_r(g, "#3a2818", -14, -26, 3, 6)
		"cubicle":
			_r(g, "#5a6878", -24, -40, 48, 40)
			_r(g, "#3a4858", -24, -40, 48, 3)
			_r(g, "#2a3848", -24, -18, 48, 2)
			_r(g, "#3a2a18", -18, -16, 36, 8)
			_r(g, "#181818", -6, -28, 12, 12)
			_r(g, "#1a3a4a", -5, -27, 10, 10)
		"photocopier":
			_r(g, "#bcbcbc", -16, -30, 32, 30)
			_r(g, "#888888", -16, -30, 32, 4)
			_r(g, "#1a1a1a", -14, -24, 28, 6)
			_r(g, "#888888", -18, -14, 4, 6)
			_r(g, "#f8f4e8", -19, -12, 6, 3)
			_r(g, "#22cc44", 8, -28, 4, 2)
		"water-cooler":
			_r(g, "#cfd6dc", -8, -22, 16, 22)
			_r(g, "#3a4858", -9, -24, 18, 4)
			_e(g, "rgba(120,180,220,0.55)", 0, -36, 9, 14)
			_r(g, "#1a2228", -4, -50, 8, 4)
			_r(g, "#1a1410", -1, -14, 2, 4)
		"office-chair":
			_r(g, "#1a1812", -8, -30, 16, 14)
			_r(g, "#1a1812", -8, -14, 16, 4)
			_r(g, "#3a3a3a", -1, -10, 2, 6)
			for dx in range(-10, 11, 5):
				_c(g, "#1a1410", dx, -2, 2)
		_:
			_r(g, "#5a3e18", -12, -18, 24, 18)


# ── Side objectives, van, barricades (missionExtras.js, cityMission.js) ──

static func _d_alarm_car(ci: CanvasItem, xf: Transform2D, al: Dictionary, now: float) -> void:
	var x := float(al["x"])
	var blink: bool = al.get("triggered", false) and now - float(al.get("at", 0.0)) < 9000 and int(floor(now / 220.0)) % 2 == 0
	_blit(ci, _frame("alarm|%s" % blink, BOX, func(g: VecCanvas) -> void: _paint_alarm(g, blink)), xf, x)
	if blink:
		ci.draw_set_transform_matrix(xf)
		Fx.glow(ci, Vector2(x, MGY - 16), 80, [[0.0, Color(1, 170 / 255.0, 40 / 255.0, 0.35)], [1.0, Color(1, 140 / 255.0, 30 / 255.0, 0)]])


static func _paint_alarm(g: VecCanvas, blink: bool) -> void:
	_e(g, "rgba(0,0,0,0.35)", 0, 2, 46, 5)
	g.fill_style = g.linear_gradient(0, -30, 0, 0).add_stop(0, Css.c("#6a2a24")).add_stop(1, Css.c("#2a100c"))
	g.stroke_style = Css.c("#0a0606")
	g.line_width = 1.5
	g.begin_path()
	g.move_to(-44, -6)
	g.line_to(-42, -18)
	g.line_to(-22, -20)
	g.line_to(-12, -32)
	g.line_to(16, -32)
	g.line_to(28, -20)
	g.line_to(44, -17)
	g.line_to(45, -6)
	g.close_path()
	g.fill()
	g.stroke()
	_r(g, "rgba(120,150,170,0.35)", -9, -29, 22, 9)
	_c(g, "#0a0a0a", -26, -5, 7)
	_c(g, "#0a0a0a", 28, -5, 7)
	var lc := "#ffb030" if blink else "#5a3a10"
	_r(g, lc, 40, -16, 4, 4)
	_r(g, lc, -44, -16, 4, 4)


static func _d_cache(ci: CanvasItem, xf: Transform2D, sd: Dictionary, now: float) -> void:
	var x := float(sd["x"])
	var open: bool = sd["state"] == "done"
	_blit(ci, _frame("cache|%s" % open, BOX, func(g: VecCanvas) -> void: _paint_cache(g, open)), xf, x)
	_txt(ci, xf, Vector2(x, MGY - 8), "★ U.S. ★", 7, Color("#d8c070"))
	if sd["state"] == "active":
		ci.draw_set_transform_matrix(xf)
		if float(sd["progress"]) > 0:
			ci.draw_arc(Vector2(x, MGY - 56), 11, 0, TAU, 32, Color(0, 0, 0, 0.6), 4, true)
			ci.draw_arc(Vector2(x, MGY - 56), 11, -PI / 2, -PI / 2 + TAU * float(sd["progress"]), 32, Color("#ffd54a"), 3, true)
		_label(ci, xf, x, MGY - 74, I18n.t("🔒 CACHE"), Color("#ffd54a"), now)


static func _label(ci: CanvasItem, xf: Transform2D, x: float, y: float, text: String, col: Color, now: float) -> void:
	var b := sin(now / 200.0) * 2
	_txt(ci, xf, Vector2(x + 1, y + b + 1), text, 9, Color(0, 0, 0, 0.6))
	_txt(ci, xf, Vector2(x, y + b), text, 9, col)


static func _paint_cache(g: VecCanvas, open: bool) -> void:
	_e(g, "rgba(0,0,0,0.35)", 0, 2, 30, 5)
	_r(g, "#0c0e08", -27, -31, 54, 31)
	g.fill_style = g.linear_gradient(0, -30, 0, 0).add_stop(0, Css.c("#5a6440")).add_stop(1, Css.c("#2a3020"))
	g.fill_rect(-26, -30, 52, 29)
	_r(g, "rgba(0,0,0,0.3)", -26, -18, 52, 2)
	g.save()
	g.translate(-27, -31)
	g.rotate(-0.9 if open else 0.0)
	_r(g, "#4a5434", 0, -6, 54, 7)
	g.restore()
	if not open:
		_r(g, "#c8a040", -4, -28, 8, 7)
		g.stroke_style = Css.c("#c8a040")
		g.line_width = 1.5
		g.begin_path()
		g.arc(0, -28, 3, PI, TAU)
		g.stroke()


const NEST_STEPS := 12


static func _d_nest(ci: CanvasItem, xf: Transform2D, sd: Dictionary, now: float) -> void:
	var x := float(sd["x"])
	if sd["state"] == "done":
		ci.draw_set_transform_matrix(xf)
		_ellipse_fill(ci, Vector2(x, MGY - 4), 34, 9, Color("#141008"))
		for i in 4:
			var ph := fmod(now / 2200.0 + i / 4.0, 1.0)
			ci.draw_circle(Vector2(x - 8 + i * 6 + ph * 10, MGY - 14 - ph * 60), 6 + ph * 12, Color(40 / 255.0, 36 / 255.0, 30 / 255.0, 0.4 * (1 - ph)))
		return
	# The pulse (260 ms period) and the pustules (300 ms) in cached steps.
	var step := int(floor(fmod(now / 260.0, TAU) / TAU * NEST_STEPS))
	var hurt: bool = sd.get("hurtAt") != null and now - float(sd["hurtAt"]) < 120
	_blit(ci, _frame("nest|%d|%s" % [step, hurt], BOX, func(g: VecCanvas) -> void: _paint_nest(g, step, hurt)), xf, x)
	ci.draw_set_transform_matrix(xf)
	ci.draw_rect(Rect2(x - 30, MGY - 66, 60, 5), Color("#1a1a1a"))
	ci.draw_rect(Rect2(x - 30, MGY - 66, 60 * maxf(0.0, float(sd["hp"]) / float(sd["maxHp"])), 5), Color("#cc3355"))
	_label(ci, xf, x, MGY - 74, I18n.t("🪺 NEST"), Color("#ff7799"), now)


static func _paint_nest(g: VecCanvas, step: int, hurt: bool) -> void:
	var a := TAU * (step + 0.5) / NEST_STEPS
	var p := 1 + 0.06 * sin(a)
	g.fill_style = g.radial_gradient(0, -22, 4, 0, -18, 40 * p).add_stop(0, Css.c("#ffb0a0" if hurt else "#9a3a4a")).add_stop(0.5, Css.c("#5a1e2c")).add_stop(1, Css.c("#22080e"))
	g.begin_path()
	g.move_to(-40, 0)
	g.quad_to(-44 * p, -34 * p, -10, -46 * p)
	g.quad_to(18, -54 * p, 36 * p, -26)
	g.quad_to(46, -6, 40, 0)
	g.close_path()
	g.fill()
	g.stroke_style = Css.c("rgba(10,2,4,0.8)")
	g.line_width = 1.5
	g.stroke()
	for i in 5:
		var ang := i * 1.3
		var r := 3.0 + (i % 3)
		g.fill_style = Color(200 / 255.0, (90 + i * 15) / 255.0, 80 / 255.0, 0.6 + 0.3 * sin(a * 260.0 / 300.0 + i))
		g.begin_path()
		g.arc(-20 + i * 10, -24 - sin(ang) * 12, r, 0, TAU)
		g.fill()
	g.stroke_style = Css.c("#3a1018")
	g.line_width = 2
	for i: int in [-1, 1]:
		g.begin_path()
		g.move_to(i * 30, -4)
		g.quad_to(i * 52, -10 + sin(a * 260.0 / 400.0) * 4, i * 64, 0)
		g.stroke()


static func _d_van(ci: CanvasItem, xf: Transform2D, now: float) -> void:
	var beacon := int(floor(now / 500.0)) % 2 == 1
	_blit(ci, _frame("van|%s" % beacon, BOX, func(g: VecCanvas) -> void: _paint_van(g, beacon)), xf, CityMission.VAN_X)


static func _paint_van(g: VecCanvas, beacon: bool) -> void:
	_e(g, "rgba(0,0,0,0.4)", 0, 2, 56, 6)
	g.fill_style = g.linear_gradient(0, -46, 0, 0).add_stop(0, Css.c("#6c7058")).add_stop(0.5, Css.c("#4a4e3a")).add_stop(1, Css.c("#262a1c"))
	g.stroke_style = Css.c("#0a0b08")
	g.line_width = 1.5
	g.begin_path()
	g.move_to(-54, -8)
	g.line_to(-54, -44)
	g.line_to(24, -44)
	g.line_to(40, -28)
	g.line_to(56, -24)
	g.line_to(56, -8)
	g.close_path()
	g.fill()
	g.stroke()
	g.fill_style = Css.c("rgba(140,170,190,0.45)")
	g.begin_path()
	g.move_to(24, -41)
	g.line_to(36, -29)
	g.line_to(24, -29)
	g.close_path()
	g.fill()
	g.fill_rect(4, -40, 16, 10)
	g.stroke_style = Color(0, 0, 0, 0.5)
	g.begin_path()
	g.move_to(-2, -42)
	g.line_to(-2, -10)
	g.stroke()
	_r(g, "#e8e4d8", -36, -34, 18, 18)
	_r(g, "#b02020", -30, -32, 6, 14)
	_r(g, "#b02020", -34, -28, 14, 6)
	for wx: int in [-34, 34]:
		_c(g, "#0a0a0a", wx, -6, 9)
	for wx: int in [-34, 34]:
		_c(g, "#5a5a5a", wx, -6, 3)
	_r(g, "#fff4c8", 52, -22, 4, 5)
	_r(g, "#ffb030" if beacon else "#6a4a10", -10, -48, 8, 4)


static func _d_barricade_stack(ci: CanvasItem, xf: Transform2D, x: float, k: int) -> void:
	var f := _frame("bstack|%d" % k, BOX, func(g: VecCanvas) -> void: _paint_stack(g, k))
	LivePaint.blit(ci, f, xf * Transform2D(0.0, Vector2(x, MGY)))


static func _paint_stack(g: VecCanvas, k: int) -> void:
	_e(g, "rgba(0,0,0,0.3)", 0, 1, 24, 4)
	g.fill_style = Css.c("#7a6a48")
	for r in 3:
		for j in 2 - (1 if r == 2 else 0):
			g.begin_path()
			g.ellipse(-9 + j * 18 + (9 if r == 2 else 0), -6 - r * 10, 11, 6.5, 0, 0, TAU)
			g.fill()
	g.stroke_style = Color(0, 0, 0, 0.35)
	g.line_width = 1
	g.begin_path()
	g.move_to(-20, -6)
	g.line_to(20, -6)
	g.move_to(-18, -16)
	g.line_to(18, -16)
	g.stroke()
	_r(g, "#3a2a18", -3, -54 - (k % 2) * 8, 6, 54 + (k % 2) * 8)
	g.save()
	g.translate(0, -38)
	g.rotate(0.22 if k % 2 else -0.18)
	_r(g, "#6a4c2c", -22, -3, 44, 6)
	g.restore()
	g.stroke_style = Css.c("#8a8a80")
	g.begin_path()
	for i in 6:
		var px := -16 + i * 6.5
		var py := -58 - (k % 2) * 8 + sin(i * 1.7 + k) * 3
		if i == 0:
			g.move_to(px, py)
		else:
			g.line_to(px, py)
	g.stroke()


# ── Fork median and the defend emplacement ─────────────────────────

static func _d_fork_median(ci: CanvasItem, view: Transform2D, m: Dictionary) -> void:
	var f: Dictionary = m["fork"]
	var d := Depth.fork_mid()
	var block := _frame("median", BOX, _paint_median)
	var x := float(f["startX"]) + 21
	while x < float(f["endX"]):
		LivePaint.blit(ci, block, Depth.at_depth(view, x, d) * Transform2D(0.0, Vector2(x, MGY)))
		x += 46
	var sx := float(f["startX"]) - 10
	var xf := Depth.at_depth(view, sx, d)
	ci.draw_set_transform_matrix(xf)
	ci.draw_rect(Rect2(sx - 1.5, MGY - 52, 3, 52), Color("#1a1a1a"))
	ci.draw_rect(Rect2(sx - 20, MGY - 70, 40, 18), Color("#cc8800"))
	_txt(ci, xf, Vector2(sx, MGY - 61), I18n.t("FORK"), 7, Color.WHITE)
	_txt(ci, xf, Vector2(sx, MGY - 54), "↑W ↓S", 7, Color.WHITE)


static func _paint_median(g: VecCanvas) -> void:
	_r(g, "rgba(0,0,0,0.3)", -21, -1, 42, 4)
	g.fill_style = Css.c("#6a6a62")
	g.begin_path()
	g.move_to(-21, 0)
	g.line_to(-17, -9)
	g.line_to(-14, -18)
	g.line_to(14, -18)
	g.line_to(17, -9)
	g.line_to(21, 0)
	g.close_path()
	g.fill()
	_r(g, "#8a8a80", -14, -18, 28, 2)
	_r(g, "rgba(200,150,40,0.55)", -12, -12, 24, 2)


static func _bag(g: VecCanvas, bx: float, by: float) -> void:
	var w := 11.0
	var h := 7.0
	var r := 2.5
	g.fill_style = Css.c("#7a5a32")
	g.begin_path()
	g.move_to(bx - w / 2 + r, by)
	g.line_to(bx + w / 2 - r, by)
	g.quad_to(bx + w / 2, by, bx + w / 2, by + r)
	g.line_to(bx + w / 2, by + h - r)
	g.quad_to(bx + w / 2, by + h, bx + w / 2 - r, by + h)
	g.line_to(bx - w / 2 + r, by + h)
	g.quad_to(bx - w / 2, by + h, bx - w / 2, by + h - r)
	g.line_to(bx - w / 2, by + r)
	g.quad_to(bx - w / 2, by, bx - w / 2 + r, by)
	g.close_path()
	g.fill()
	_r(g, "#a07b48", bx - 4, by + 0.5, 8, 1.5)
	g.stroke_style = Css.c("#4a3820")
	g.line_width = 0.6
	g.begin_path()
	g.move_to(bx - 4, by + 4)
	g.line_to(bx + 4, by + 4)
	g.stroke()


static func _defend_drawables(m: Dictionary, now: float, add: Callable) -> void:
	var ax := float(m["defendAnchor"])
	var wall := _frame("bags|wall", BOX, func(g: VecCanvas) -> void:
		for row in 3:
			var y := -7.0 - row * 7
			var off := (row % 2) * 5.0
			for col in 2:
				_bag(g, -6 + off + col * 11, y))
	var stub := _frame("bags|stub", BOX, func(g: VecCanvas) -> void:
		for row in 2:
			_bag(g, -5 + (row % 2) * 5, -7 - row * 7)
			_bag(g, 6 + (row % 2) * 5, -7 - row * 7))
	var d := 4.0
	while d <= Depth.BAND - 2:
		var x := ax + 34
		add.call(x, d, func(ci: CanvasItem, xf: Transform2D) -> void: LivePaint.blit(ci, wall, xf * Transform2D(0.0, Vector2(x, MGY))))
		d += 14
	for dd: float in [6.0, Depth.BAND - 8]:
		var x := ax - 30
		add.call(x, dd, func(ci: CanvasItem, xf: Transform2D) -> void: LivePaint.blit(ci, stub, xf * Transform2D(0.0, Vector2(x, MGY))))
	var flag := _frame("bags|flag", BOX, func(g: VecCanvas) -> void:
		for col in 3:
			_bag(g, -8 + col * 11, -7)
		_r(g, "#1a1a1a", -1, -64, 2, 58))
	add.call(ax, Js.rnd(Depth.BAND / 2.0), func(ci: CanvasItem, xf: Transform2D) -> void:
		LivePaint.blit(ci, flag, xf * Transform2D(0.0, Vector2(ax, MGY)))
		var pulse := 0.6 + 0.4 * sin(now / 280.0)
		ci.draw_set_transform_matrix(xf)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(ax + 1, MGY - 62), Vector2(ax + 26, MGY - 54), Vector2(ax + 1, MGY - 46)]), Color(1, 140 / 255.0, 40 / 255.0, 0.5 + pulse * 0.4))
		_txt(ci, xf, Vector2(ax, MGY - 74), I18n.t("★ LAST STAND ★"), 10, C.acc))


# ── Pickups ────────────────────────────────────────────────────────

static func _d_pickup(ci: CanvasItem, xf: Transform2D, p: Dictionary, now: float) -> void:
	var x := float(p["x"])
	var bob := sin(now / 300.0 + x * 0.01) * 3
	var type: String = p["type"]
	ci.draw_set_transform_matrix(xf)
	_ellipse_fill(ci, Vector2(x, MGY + 1), 11 - bob, 3, Color(0, 0, 0, 0.3))
	var c := Vector2(x, MGY - 30 + bob)
	if type == "vaccine":
		var pulse := 0.55 + 0.45 * (sin(now / 180.0) * 0.5 + 0.5)
		ci.draw_circle(c, 28 + pulse * 4, Color(120 / 255.0, 1, 140 / 255.0, 0.22 * pulse))
		ci.draw_circle(c, 16, Color(120 / 255.0, 1, 140 / 255.0, 0.45 * pulse))
	else:
		ci.draw_circle(c, 18, Color(136 / 255.0, 221 / 255.0, 1, 0.18) if type == "civilian" else Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.18))
	ci.draw_rect(Rect2(c.x - 12, c.y - 12, 24, 24), Color(20 / 255.0, 30 / 255.0, 15 / 255.0, 0.85))
	var stroke := Color("#88ff88") if type == "vaccine" else Color("#ffd54a") if type == "gear" or type == "quest" else Color("#88ddff") if type == "civilian" else C.acc
	ci.draw_rect(Rect2(c.x - 12, c.y - 12, 24, 24), stroke, false, 1.5)
	var icon: String = Sortie.gear_icon(p["item"]) if type == "gear" else "📋" if type == "quest" else str(DExpeditions.objIcons.get(type, "?"))
	_txt(ci, xf, Vector2(c.x, c.y + 5), icon, 14, Color.WHITE, false)


# ── Extraction APC ─────────────────────────────────────────────────

static func _d_apc(ci: CanvasItem, xf: Transform2D, e: Dictionary, now: float) -> void:
	var x := float(e["x"])
	var boarding: bool = e["phase"] == "boarding"
	var bob := sin(now / 110.0) * 0.5 if boarding else 0.0
	var f := _frame("apc|%s" % boarding, Rect2(-70, -70, 160, 80), func(g: VecCanvas) -> void: _paint_apc(g, boarding))
	LivePaint.blit(ci, f, xf * Transform2D(0.0, Vector2(x, MGY + bob)))
	_txt(ci, xf, Vector2(x + 30, MGY - 14 + bob + 5), "★", 14, Color("#c4a838"))
	ci.draw_set_transform_matrix(xf)
	if e["phase"] == "incoming" or e["phase"] == "leaving":
		var dir := 1.0 if e["phase"] == "incoming" else -1.0
		var lx := x + 70 if dir > 0 else x - 32
		var y := MGY
		ci.draw_colored_polygon(PackedVector2Array([Vector2(lx, y - 16), Vector2(lx + dir * 90, y - 26), Vector2(lx + dir * 90, y - 2)]), Color(1, 240 / 255.0, 200 / 255.0, 0.18))
		ci.draw_rect(Rect2(lx - (0.0 if dir > 0 else 2.0), y - 18, 3, 2), Color("#fff5cc"))
		ci.draw_rect(Rect2(lx - (0.0 if dir > 0 else 2.0), y - 12, 3, 2), Color("#fff5cc"))
	if boarding:
		_txt(ci, xf, Vector2(x + 10, MGY - 64 + bob), I18n.t("◀ BOARD UP"), 11, Color("#88ee99"))


static func _paint_apc(g: VecCanvas, boarding: bool) -> void:
	_r(g, "#2a3424", -36, -32, 92, 30)
	g.fill_style = Css.c("#1f281a")
	g.begin_path()
	g.move_to(56, -32)
	g.line_to(72, -24)
	g.line_to(72, -2)
	g.line_to(56, -2)
	g.close_path()
	g.fill()
	_r(g, "#5a6044", -30, -44, 50, 14)
	_r(g, "#1a2a30", -26, -41, 42, 8)
	_r(g, "#1a2014", 6, -50, 16, 8)
	_r(g, "#2a3424", 14, -54, 22, 4)
	if boarding:
		_r(g, "#0a0e08", -36, -30, 4, 28)
		_r(g, "#1a2014", -56, -30, 20, 28)
		_r(g, "#0a0e08", -32, -28, 26, 24)
	else:
		_r(g, "#0a0e08", -30, -28, 22, 24)
	g.fill_style = Css.c("#1a2014")
	var rx := -32
	while rx < 50:
		g.fill_rect(rx, -18, 2, 2)
		rx += 12
	for wx: int in [-22, 14, 46]:
		_c(g, "#080a06", wx, -1, 8)
	for wx: int in [-22, 14, 46]:
		_c(g, "#3a3a3a", wx, -1, 3)
