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
	return SpriteCache.frame("mi|" + key, box, paint, 2.0, true)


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
	var cam := float(m.get("cameraX", 0.0))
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
	elif sd is Dictionary and sd["type"] == "drop" and sd["state"] == "active":
		add.call(float(sd["x"]), Depth.dep(sd), _d_drop.bind(sd, now - Sortie.f(m, "startedAt", now), now))
	if m.get("strike") is Dictionary and m.get("room") == null:
		for sh: Dictionary in m["strike"]["shells"]:
			add.call(float(sh["x"]), 0.0, _d_shell.bind(sh, now), float(sh["depth"]))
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
		elif z["state"] != "dead" and absf(float(z["x"]) - cam - World.CW / 2.0) < World.CW / 2.0 + 60.0 and not _shut_in(m, z):
			add.call(float(z["x"]), Depth.dep(z), _d_sleeper.bind(z, m, now), Depth.sy(z))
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
	SiegeView.d_tags(ci, xf, z, now, MGY, 1.0, false)


## Behind a barricade nobody has opened yet.
static func _shut_in(m: Dictionary, z: Dictionary) -> bool:
	var sg: Variant = CityMission.seg_at(m, float(z["x"])) if m.get("segs") is Array and m.get("room") == null else null
	return sg != null and sg["locked"]


## One that has noticed nothing yet; with the squad on tiptoe, what it
## can see is marked on the road.
static func _d_sleeper(ci: CanvasItem, xf: Transform2D, z: Dictionary, m: Dictionary, now: float) -> void:
	var look := Stealth.looks(z, now)
	var c := z.duplicate()
	c["facing"] = look
	c["lane"] = 0
	c["state"] = "idle"
	if Stealth.on(m):
		var s: Dictionary = m["soldier"]
		var x := float(z["x"])
		var d := absf(x - float(s["x"]))
		if d < 460.0 and absf(Depth.sy(z) - Depth.sy(s)) < 22:
			ci.draw_set_transform_matrix(xf)
			var near := (float(s["x"]) - x) * look > 0 and d + 2.0 * Depth.d_gap(z, s) < Stealth.SEES * 1.35
			var col := Color("#ff5a3c") if near else Color("#ffd060")
			var a := Vector2(x, MGY - 1)
			var b := Vector2(x + look * Stealth.SEES, MGY - 14)
			var e := Vector2(x + look * Stealth.SEES, MGY + 14)
			ci.draw_polygon(PackedVector2Array([a, b, e]), PackedColorArray([Color(col, 0.75), Color(col, 0.22), Color(col, 0.22)]))
			ci.draw_polyline(PackedVector2Array([a, b, e, a]), Color(col, 0.85), 1.2, true)
	SiegeView.d_zombie(ci, xf, c, now)


## The crate: down under its parachute in the first seconds, then smoke.
static func _d_drop(ci: CanvasItem, xf: Transform2D, sd: Dictionary, age: float, now: float) -> void:
	var x := float(sd["x"])
	var fall := clampf(1.0 - age / 3500.0, 0.0, 1.0)
	ci.draw_set_transform_matrix(xf)
	_ground_shadow(ci, x, 30.0)
	if fall <= 0.0:
		for i in 6:
			var ph := fmod(now / 1600.0 + i / 6.0, 1.0)
			ci.draw_circle(Vector2(x + 6 + ph * 24, MGY - 18 - ph * 80), 5 + ph * 15, Color(0.86, 0.46, 0.3, 0.32 * (1 - ph)))
	SiegeFx.d_crate(ci, xf * Transform2D(0.0, Vector2(1.25, 1.25), 0.0, Vector2(x, MGY - 9 - fall * 300)), 1.0 if fall > 0.0 else 0.0, now)
	if fall <= 0.0:
		_label(ci, xf, x, MGY - 44, I18n.t("SUPPLIES"), Color("#ffd54a"), now)


## Where a shell is about to land.
static func _d_shell(ci: CanvasItem, xf: Transform2D, sh: Dictionary, now: float) -> void:
	var k := clampf((now - float(sh["at"])) / MissionExtras.SHELL_MS, 0.0, 1.0)
	var c := Vector2(float(sh["x"]), MGY)
	ci.draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(1.0, 0.3), 0.0, Vector2(0, MGY * 0.7)))
	ci.draw_circle(c, Moves.NADE_R * k, Color(1.0, 0.3, 0.15, 0.16 + 0.16 * k))
	ci.draw_arc(c, Moves.NADE_R, 0, TAU, 40, Color(1.0, 0.42, 0.2, 0.75), 3.0, true)
	ci.draw_set_transform_matrix(xf)
	var y := MGY - 620.0 * (1.0 - k)
	ci.draw_line(Vector2(c.x, y - 46), Vector2(c.x, y), Color(1.0, 0.8, 0.5, 0.75), 2.5, true)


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
	SiegeView.d_tags(ci, xf, h, now, MGY, 1.0, false)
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
	var sw := 46.0 if type == "car" else 38.0 if type == "container" else 30.0 if type in ["desk", "cubicle", "workbench", "stretcher"] else 21.0
	ci.draw_set_transform_matrix(xf)
	_ground_shadow(ci, x, sw)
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


## A soft shadow under a thing `sw` wide each side.
static func _ground_shadow(ci: CanvasItem, x: float, sw: float) -> void:
	Fx.glow_ellipse(ci, Vector2(x, MGY + 0.5), sw * 1.15, 6.5, [[0.0, Color(0, 0, 0, 0.80)], [0.6, Color(0, 0, 0, 0.42)], [1.0, Color(0, 0, 0, 0)]])


static func _ellipse_fill(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	ci.draw_colored_polygon(pts, col)


const OBSTACLE_TEXT := {
	"ammo-crate": ["AMMO", 7, "#cc9900", -8.0], "container": ["FORT-OMEGA", 5, "#cc9900", -17.5],
	"sign": ["STOP", 8, "#ffffff", -29.0], "evidence-box": ["EVIDENCE", 5, "#5a3010", -5.6],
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
	return _frame("ob|" + type, BOX, func(g: VecCanvas) -> void: Props.obstacle(g, type))


# ── Side objectives, van, barricades (missionExtras.js, cityMission.js) ──

static func _d_alarm_car(ci: CanvasItem, xf: Transform2D, al: Dictionary, now: float) -> void:
	var x := float(al["x"])
	ci.draw_set_transform_matrix(xf)
	_ground_shadow(ci, x, 48.0)
	var blink: bool = al.get("triggered", false) and now - float(al.get("at", 0.0)) < 9000 and int(floor(now / 220.0)) % 2 == 0
	_blit(ci, _frame("alarm|%s" % blink, BOX, func(g: VecCanvas) -> void: Props.alarm_car(g, blink)), xf, x)
	if blink:
		ci.draw_set_transform_matrix(xf)
		Fx.glow(ci, Vector2(x, MGY - 16), 80, [[0.0, Color(1, 170 / 255.0, 40 / 255.0, 0.35)], [1.0, Color(1, 140 / 255.0, 30 / 255.0, 0)]])


static func _d_cache(ci: CanvasItem, xf: Transform2D, sd: Dictionary, now: float) -> void:
	var x := float(sd["x"])
	ci.draw_set_transform_matrix(xf)
	_ground_shadow(ci, x, 38.0)
	var open: bool = sd["state"] == "done"
	_blit(ci, _frame("cache|%s" % open, BOX, func(g: VecCanvas) -> void: Props.cache(g, open)), xf, x)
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
	ci.draw_set_transform_matrix(xf)
	_ground_shadow(ci, x, 58.0)
	_blit(ci, _frame("nest|%d|%s" % [step, hurt], BOX, func(g: VecCanvas) -> void: _paint_nest(g, step, hurt)), xf, x)
	ci.draw_set_transform_matrix(xf)
	ci.draw_rect(Rect2(x - 30, MGY - 66, 60, 5), Color("#1a1a1a"))
	ci.draw_rect(Rect2(x - 30, MGY - 66, 60 * maxf(0.0, float(sd["hp"]) / float(sd["maxHp"])), 5), Color("#cc3355"))
	_label(ci, xf, x, MGY - 74, I18n.t("🪺 NEST"), Color("#ff7799"), now)


static func _paint_nest(g: VecCanvas, step: int, hurt: bool) -> void:
	var a := TAU * (step + 0.5) / NEST_STEPS
	var p := 1 + 0.06 * sin(a)
	var skin := Color("#ffb0a0") if hurt else Color("#7a2c3a")
	var ink := Color(0.05, 0.015, 0.02)
	# Tendrils over the ground.
	for t: Array in [[-1, 30, 66, -6], [1, 28, 62, -9], [-1, 22, 50, 2], [1, 24, 54, 3]]:
		for w: Array in [[6.4, ink], [3.8, Color("#5a1c2a")], [1.2, Color("#a04a56")]]:
			g.stroke_style = w[1]
			g.line_width = w[0]
			g.line_cap = "round"
			g.begin_path()
			g.move_to(int(t[0]) * int(t[1]), -4)
			g.quad_to(int(t[0]) * (int(t[1]) + int(t[2])) / 2.0, float(t[3]) - 6 + sin(a + int(t[2])) * 3, int(t[0]) * int(t[2]), 1)
			g.stroke()
	# The mass, in lobes.
	for l: Array in [[-20, -16, 21, 19], [19, -14, 21, 17], [-2, -26, 25, 22]]:
		g.begin_path()
		g.ellipse(l[0], l[1], float(l[2]) * p, float(l[3]) * p, 0, 0, TAU)
		g.relief_volume(Vector2(l[0], l[1]), Vector2(l[0], l[1]), float(l[2]) * 0.8, float(l[2]))
		g.stroke_style = ink
		g.line_width = 2.8
		g.stroke()
		g.fill_style = g.radial_gradient(float(l[0]) + 5, float(l[1]) - 8, 2, l[0], l[1], float(l[2]) * 1.15).add_stop(0, Paint.shade(skin, 0.18)).add_stop(0.5, Paint.shade(skin, -0.2)).add_stop(1, Paint.shade(skin, -0.7))
		g.fill()
	for v: Array in [[-30, -8, -22, -30, -6, -40], [28, -6, 24, -26, 8, -42], [-8, -4, 2, -20, -4, -44]]:
		g.stroke_style = Color(0.24, 0.05, 0.10, 0.8)
		g.line_width = 1.5
		g.begin_path()
		g.move_to(v[0], v[1])
		g.quad_to(v[2], v[3], v[4], v[5])
		g.stroke()
	# Pustules, lit from within.
	for i in 6:
		var ang := i * 1.3
		var r := 3.2 + (i % 3) * 1.2
		var x := -24.0 + i * 9.6
		var y := -24 - sin(ang) * 12
		var k := 0.6 + 0.4 * sin(a * 260.0 / 300.0 + i)
		g.fill_style = ink
		g.begin_path()
		g.arc(x, y, r + 1.0, 0, TAU)
		g.fill()
		g.fill_style = g.radial_gradient(x + 1, y - 1, 0.4, x, y, r).add_stop(0, Color(1.0, 0.86, 0.5)).add_stop(0.55, Color(0.95, 0.42 + 0.2 * k, 0.24)).add_stop(1, Color(0.62, 0.16, 0.16))
		g.begin_path()
		g.arc(x, y, r, 0, TAU)
		g.fill()


static func _d_van(ci: CanvasItem, xf: Transform2D, now: float) -> void:
	var beacon := int(floor(now / 500.0)) % 2 == 1
	ci.draw_set_transform_matrix(xf)
	_ground_shadow(ci, CityMission.VAN_X, 70.0)
	_blit(ci, _frame("van|%s" % beacon, BOX, func(g: VecCanvas) -> void: Props.van(g, beacon)), xf, CityMission.VAN_X)


static func _d_barricade_stack(ci: CanvasItem, xf: Transform2D, x: float, k: int) -> void:
	var f := _frame("bstack|%d" % k, BOX, func(g: VecCanvas) -> void: Props.stack(g, k))
	LivePaint.blit(ci, f, xf * Transform2D(0.0, Vector2(x, MGY)))


# ── Fork median and the defend emplacement ─────────────────────────

static func _d_fork_median(ci: CanvasItem, view: Transform2D, m: Dictionary) -> void:
	var f: Dictionary = m["fork"]
	var d := Depth.fork_mid()
	var block := _frame("median", BOX, Props.median)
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


static func _bag(g: VecCanvas, bx: float, by: float) -> void:
	Props.bag(g, bx, by + 3.6, 6.6, 3.9, 0.03 * sin(bx), Color("#7a6848") if int(bx + by) % 2 == 0 else Color("#6e5c40"))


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
	var f := _frame("apc|%s" % boarding, Rect2(-70, -70, 160, 80), func(g: VecCanvas) -> void: Props.apc(g, boarding))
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
