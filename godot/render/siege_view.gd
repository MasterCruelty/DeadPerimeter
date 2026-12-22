class_name SiegeView
## Draws the siege world in React order (the siege branch of the game
## loop in DeadPerimeter.jsx, dSoldier / dZombie / dHuman of
## render/soldier.js, zombie.js, human.js) and the placement view.
## `view` maps world -> canvas item (camera, zoom, shake).


## The backdrop and the fort. On its own canvas item: these cover the
## screen, and the plain shader is cheaper on them than the actors'.
static func draw_back(ci: CanvasItem, gs: Dictionary, now: float, view: Transform2D, mode: String, place: Dictionary) -> void:
	var cam := float(gs.get("cameraX", 0.0)) if mode == "siege" else float(place.get("cameraX", 0.0))
	var mod: Variant = gs.get("waveMod") if mode == "siege" else null
	Background.d_bg(ci, view, cam, now, mod)
	Base.d_base(ci, view, float(gs["baseHp"]), float(gs["baseMaxHp"]), now, 0.0 if mod == "night" else 1.0)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func draw_world(ci: CanvasItem, gs: Dictionary, now: float, view: Transform2D, mode: String, place: Dictionary) -> void:
	var cam := float(gs.get("cameraX", 0.0)) if mode == "siege" else float(place.get("cameraX", 0.0))
	if mode == "placement":
		_draw_placement(ci, gs, now, view, place)
		return
	for e: Dictionary in gs["effects"]:
		SiegeFx.leave_mark(e, now, ground_under(float(e["y"])))
	Decals.draw(ci, view)
	var sel: Variant = gs.get("selectedSoldierId")
	for lane: int in [2, 1, 0]:
		for pass_dead: bool in [true, false]:
			for z: Dictionary in gs["zombies"]:
				if int(z["lane"]) == lane and (z["state"] == "dead") == pass_dead:
					d_zombie(ci, view, z, now)
		for pass_dead: bool in [true, false]:
			for h: Dictionary in gs["humans"]:
				if int(h["lane"]) == lane and (h["state"] == "dead") == pass_dead:
					d_human(ci, view, h, now)
		for s: Dictionary in gs["soldiers"]:
			if int(s.get("lane", 0)) == lane and not s.get("onExpedition", false):
				d_soldier(ci, view, s, now, s["id"] == sel)
		if lane == 2:
			for b: Dictionary in gs["barricades"]:
				SiegeFx.d_barricade(ci, view, b)
	for t: Dictionary in gs["turrets"]:
		SiegeFx.d_turret(ci, view, t, now)
	for e: Dictionary in gs["effects"]:
		SiegeFx.d_fx(ci, view, e, now, ground_under(float(e["y"])))
	for b: Dictionary in gs["bullets"]:
		SiegeFx.d_blt(ci, view, b)
	SiegeFx.d_siege_event(ci, view, gs, now)
	SiegeFx.d_air(ci, view, cam, now)
	SiegeFx.d_wave_condition(ci, view, gs, now)
	SiegeFx.d_squad_marker(ci, view, gs.get("squadTarget"), gs.get("squadLane"), now)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## The ground line under an effect at height `y`: the lane whose guns and
## chests are nearest to it.
static func ground_under(y: float) -> float:
	var best := World.lane_y(0)
	var off := 1e9
	for l in 3:
		var d := absf(y - (World.lane_y(l) - 36.0 * World.lane_sc(l)))
		if d < off:
			off = d
			best = World.lane_y(l)
	return best


static func _actor_xf(view: Transform2D, x: float, y: float, sx: float, sy: float) -> Transform2D:
	return view * Transform2D(Vector2(sx, 0), Vector2(0, sy), Vector2(x, y))


static func _label(ci: CanvasItem, x: float, y: float, s: String, size: int, col: Color) -> void:
	RichLine.draw(ci, Style.bold(), Vector2(x, y), s, size, col, 0)


static func _hp(ci: CanvasItem, x: float, y: float, w: float, pct: float, col: Color) -> void:
	ci.draw_rect(Rect2(x - w / 2, y, w, 4), Color("#1a1a1a"))
	ci.draw_rect(Rect2(x - w / 2, y, w * clampf(pct, 0.0, 1.0), 4), col)


static func d_zombie(ci: CanvasItem, view: Transform2D, z: Dictionary, now: float) -> void:
	var lane: int = z["lane"]
	var ly := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	var x := float(z["x"])
	var type: String = z["type"]
	var boss: bool = z.get("boss", false)
	var bulk := 1.95 if boss else 1.7 if type == "brute" else 1.35 if type == "tank" else 1.0
	var dead: bool = z["state"] == "dead"
	ci.draw_set_transform_matrix(view)
	if boss and not dead:
		var a := 0.13 + 0.06 * sin(now / 180.0)
		Fx.glow(ci, Vector2(x, ly - 50 * sc), 70 * sc, [[0.0, Color(1, 60 / 255.0, 30 / 255.0, 1)], [1.0, Color(1, 40 / 255.0, 20 / 255.0, 0)]], Color(1, 1, 1, a))
	if not dead and (boss or type == "brute" or type == "tank"):
		# Pale air behind the big ones: their hide is as dark as the street.
		var big := sc * bulk
		Fx.glow_ellipse(ci, Vector2(x, ly - 34 * big), 44 * big, 48 * big, [[0.0, Color(0.62, 0.70, 0.88, 0.34)], [0.55, Color(0.62, 0.70, 0.88, 0.20)], [1.0, Color(0.62, 0.70, 0.88, 0)]])
	Fx.contact_shadow(ci, x, ly + 1, sc * bulk, 26.0 if dead else 15.0)
	var walking: bool = z["state"] == "walk"
	if walking and type in ["brute", "tank", "runner"]:
		_step_dust(ci, x, ly, sc * bulk, float(z["facing"]), z, now)
	Zombies.draw_zombie_body(ci, z, now, _actor_xf(view, x, ly, sc * bulk * float(z["facing"]), sc * bulk), true)
	if dead or boss or float(z["hp"]) >= float(z["maxHp"]):
		return
	ci.draw_set_transform_matrix(view)
	var mul := 1.7 if type == "brute" else 1.35 if type == "tank" else 1.0
	var bary := ly - roundf(70 * sc * mul)
	var w := 60.0 if type == "brute" else 36.0
	_hp(ci, x, bary, w, float(z["hp"]) / float(z["maxHp"]), Color("#cc4400") if type == "brute" else C.dng)
	if type == "brute":
		_label(ci, x, bary - 4, I18n.t("★ BRUTE ★"), 8, Color("#cc4400"))


## Dust kicked up at each landing foot.
static func _step_dust(ci: CanvasItem, x: float, y: float, sc: float, facing: float, z: Dictionary, now: float) -> void:
	var run: bool = z["type"] == "runner"
	var cyc := (now / (230.0 if run else 420.0) + float(z.get("walkPhase", 0.0))) / PI
	var t := fposmod(cyc - 0.55, 1.0)
	var a := (1.0 - t) * minf(1.0, t * 8.0) * (0.16 if run else 0.24)
	var k := int(floor(cyc)) + int(z["id"])
	for i in ceili(2 * Gfx.particles()):
		var d := (1.0 if i else -1.0) * (3.0 + 9.0 * t)
		Fx.puff(ci, k + i, Vector2(x + facing * 4.0 * sc + d * sc, y - 3.0 * t * sc), (3.0 + 6.0 * t) * sc, Color(0.42, 0.38, 0.31, a))


static func d_human(ci: CanvasItem, view: Transform2D, h: Dictionary, now: float) -> void:
	var lane: int = h["lane"]
	var ly := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	var x := float(h["x"])
	var dead: bool = h["state"] == "dead"
	ci.draw_set_transform_matrix(view)
	Fx.contact_shadow(ci, x, ly + 1, sc, 26.0 if dead else 15.0)
	People.draw_hostile_body(ci, h, now, _actor_xf(view, x, ly, sc * float(h["facing"]), sc), true)
	if dead or float(h["hp"]) >= float(h["maxHp"]):
		return
	ci.draw_set_transform_matrix(view)
	_hp(ci, x, ly - roundf(70 * sc), 36, float(h["hp"]) / float(h["maxHp"]), C.dng)


static func _flash(ci: CanvasItem, actor: Transform2D, R: Dictionary, w: String, shoot_at: float, now: float, fr: float, round_flash: bool) -> void:
	var age := now - shoot_at
	if R.is_empty() or age >= 800.0 or age < 0.0:
		return
	var mz := Weapons.wpt(w, "muzzle")
	if age > 40.0:
		ci.draw_set_transform_matrix(actor)
		Fx.barrel_smoke(ci, (R["anchor"] as Vector2) + mz.rotated(float(R["tilt"])), age, w, shoot_at)
	if age >= 90.0:
		return
	var fa := 1.0 - age / 90.0
	ci.draw_set_transform_matrix(actor * Transform2D(float(R["tilt"]), R["anchor"]))
	if round_flash:
		Fx.round_flash(ci, Vector2(mz.x - float(R["rcl"]), mz.y), 16, 4, fa)
	else:
		Fx.muzzle_flash(ci, mz.x - float(R["rcl"]), mz.y, fr, fa, w, shoot_at)


static func d_soldier(ci: CanvasItem, view: Transform2D, s: Dictionary, now: float, selected: bool) -> void:
	var x := float(s["x"])
	if s.get("onRoof", false) and s["state"] != "dead":
		_d_rooftop(ci, view, s, now, selected)
		return
	var lane: int = s.get("lane", 0)
	var ly := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	var dead: bool = s["state"] == "dead"
	ci.draw_set_transform_matrix(view)
	Fx.contact_shadow(ci, x, ly + 1, sc, 26.0 if dead else 15.0)
	var actor := _actor_xf(view, x, ly, sc * float(s.get("facing", 1)), sc)
	var R := People.draw_soldier_body(ci, s, now, actor, float(s.get("jumpY", 0.0) if s.get("jumpY") != null else 0.0) > -2.0)
	if s.get("shootAt"):
		_flash(ci, actor, R, s["weapon"], float(s.get("shootAt", 0.0)), now, 10.0 if Weapons.base_of(s["weapon"]) == "pistol" else 15.0, false)
	ci.draw_set_transform_matrix(view)
	if dead:
		return
	var is_rl: bool = s["state"] == "reload"
	var is_knife: bool = s["state"] == "knife" or s.get("knifeReady", false)
	var ammo := int(s["ammo"])
	if not s.get("npc", false) and not is_rl:
		if ammo <= 3 and ammo > 0:
			_label(ci, x, ly - roundf(76 * sc), I18n.t("ammo|LOW"), 7, Color(200 / 255.0, 160 / 255.0, 20 / 255.0, 0.9))
		elif ammo == 0:
			_label(ci, x, ly - roundf(76 * sc), "🔪" if is_knife else I18n.t("DRY"), 7, Color(200 / 255.0, 40 / 255.0, 20 / 255.0, 0.95))
	if float(s["hp"]) < float(s["maxHp"]):
		var hp := float(s["hp"])
		_hp(ci, x, ly - roundf(70 * sc), 36, hp / float(s["maxHp"]), Color("#44bb44") if hp > 60 else C.wrn if hp > 30 else C.dng)
	if is_rl:
		_label(ci, x, ly - roundf(80 * sc), I18n.t("RELOAD"), 8, C.wrn)
	if selected:
		var ring := 0.7 + 0.3 * sin(now / 180.0)
		var col := Color(114 / 255.0, 188 / 255.0, 64 / 255.0, ring)
		_ellipse_line(ci, Vector2(x, ly + 2), 18, 5, col, 2.0)
		var ay := ly - roundf(86 * sc)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, ay), Vector2(x - 5, ay - 7), Vector2(x + 5, ay - 7)]), col)


static func _ellipse_line(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var t := TAU * i / 32.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	ci.draw_polyline(pts, col, w, true)


## dRooftopSniper: kneeling behind sandbags on the parapet.
static func _d_rooftop(ci: CanvasItem, view: Transform2D, s: Dictionary, now: float, selected: bool) -> void:
	var x := float(s["x"])
	var GY := float(World.GY)
	var shoot_at := float(s.get("shootAt", 0.0))
	var k := s.duplicate()
	k["state"] = "reload" if s["state"] == "reload" else ("shoot" if now - shoot_at < 200 else "idle")
	k["kneel"] = true
	k["weapon"] = "sniper"
	k["facing"] = 1
	var actor := view * Transform2D(0.0, Vector2(x, GY - 154))
	var R := People.draw_soldier_body(ci, k, now, actor)
	LivePaint.blit(ci, People.bags_frame(), actor)
	_flash(ci, actor, R, "sniper", shoot_at, now, 16, true)
	ci.draw_set_transform_matrix(view)
	var hp := float(s["hp"])
	if hp < float(s["maxHp"]):
		ci.draw_rect(Rect2(x - 18, GY - 188, 36, 4), Color("#1a1a1a"))
		ci.draw_rect(Rect2(x - 18, GY - 188, 36 * hp / float(s["maxHp"]), 4), Color("#44bb44") if hp > 60 else C.wrn if hp > 30 else C.dng)
	if s["state"] == "reload":
		_label(ci, x, GY - 194, I18n.t("RELOAD"), 8, C.wrn)
	elif int(s["ammo"]) <= 1:
		_label(ci, x, GY - 194, I18n.t("DRY") if int(s["ammo"]) == 0 else I18n.t("ammo|LOW"), 7, Color(200 / 255.0, 40 / 255.0, 20 / 255.0, 0.95))
	if selected:
		_ellipse_line(ci, Vector2(x, GY - 152), 22, 6, Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.7 + 0.3 * sin(now / 180.0)), 2.0)


static func _draw_placement(ci: CanvasItem, gs: Dictionary, now: float, view: Transform2D, pl: Dictionary) -> void:
	for lane: int in [2, 1, 0]:
		for s: Dictionary in gs["soldiers"]:
			if int(s.get("lane", 0)) == lane and not s.get("onExpedition", false) and s["state"] != "dead":
				d_soldier(ci, view, s, now, false)
		if lane == 2:
			for b: Dictionary in gs["barricades"]:
				SiegeFx.d_barricade(ci, view, b)
	for t: Dictionary in gs["turrets"]:
		SiegeFx.d_turret(ci, view, t, now)
	var vr: Vector2 = pl["validRange"]
	var GY := float(World.GY)
	ci.draw_set_transform_matrix(view)
	ci.draw_rect(Rect2(vr.x, GY - 30, vr.y - vr.x, 30), Color(100 / 255.0, 220 / 255.0, 120 / 255.0, 0.18))
	ci.draw_rect(Rect2(vr.x + 0.5, GY - 30, vr.y - vr.x - 1, 30), Color(100 / 255.0, 220 / 255.0, 120 / 255.0, 0.6), false, 1.0)
	var mx := float(pl["mouseWorldX"])
	var gx := clampf(mx, vr.x, vr.y)
	if pl["kind"] == "barricade":
		SiegeFx.d_barricade(ci, view, {x = gx, hp = 140, maxHp = 140}, 0.7)
	else:
		SiegeFx.d_turret(ci, view, {x = gx, y = GY - 50, lane = 0, lastShot = 0.0}, now, 0.7)
	if mx < vr.x or mx > vr.y:
		ci.draw_set_transform_matrix(view)
		ci.draw_line(Vector2(mx - 10, GY - 10), Vector2(mx + 10, GY + 10), Color("#dd3333"), 2)
		ci.draw_line(Vector2(mx - 10, GY + 10), Vector2(mx + 10, GY - 10), Color("#dd3333"), 2)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Screen-space part of the placement view: header, edge hints.
static func draw_placement_hud(ci: CanvasItem, pl: Dictionary) -> void:
	var CW := float(World.CW)
	var CH := float(World.CH)
	var cam := float(pl.get("cameraX", 0.0))
	var b := Style.bold()
	var r := Style.regular()
	if cam > World.WX + 20:
		ci.draw_rect(Rect2(6, CH / 2 - 22, 86, 44), Color(10 / 255.0, 16 / 255.0, 8 / 255.0, 0.78))
		ci.draw_rect(Rect2(6.5, CH / 2 - 22, 86, 44), C.acc, false, 1.0)
		ci.draw_string(b, Vector2(14, CH / 2 - 5), "◀ FORT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, C.acc)
		ci.draw_string(b, Vector2(14, CH / 2 + 8), "  OMEGA", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, C.acc)
		ci.draw_string(r, Vector2(14, CH / 2 + 18), "%dpx" % roundi(cam - World.WX), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#88ee99"))
	if cam < World.WORLD_W - CW - 20:
		ci.draw_rect(Rect2(CW - 92, CH / 2 - 22, 86, 44), Color(10 / 255.0, 16 / 255.0, 8 / 255.0, 0.78))
		ci.draw_rect(Rect2(CW - 91.5, CH / 2 - 22, 86, 44), C.acc, false, 1.0)
		RichLine.draw(ci, b, Vector2(CW - 12, CH / 2 - 5), I18n.t("PERIMETER ▶"), 11, C.acc, 1)
		RichLine.draw(ci, r, Vector2(CW - 12, CH / 2 + 8), "%dpx" % roundi(World.WORLD_W - CW - cam), 9, Color("#88ee99"), 1)
	ci.draw_rect(Rect2(0, 0, CW, 36), Color(10 / 255.0, 16 / 255.0, 8 / 255.0, 0.92))
	var what := I18n.t("🪵 BARRICADE") if pl["kind"] == "barricade" else I18n.t("🛠 MG TURRET")
	RichLine.draw(ci, b, Vector2(CW / 2, 18), I18n.t("PLACE {what} — click in green zone", {what = what}), 13, C.acc, 0)
	RichLine.draw(ci, r, Vector2(CW / 2, 31), I18n.t("move cursor freely · [ESC] or right-click to cancel") + " · " + I18n.t("← → move · Enter builds"), 10, C.txt, 0)


## The pause overlay with the radio log.
static func draw_pause(ci: CanvasItem) -> void:
	var CW := float(World.CW)
	var CH := float(World.CH)
	ci.draw_rect(Rect2(0, 0, CW, CH), Color(0, 0, 0, 0.62))
	ci.draw_rect(Rect2(CW / 2 - 170, CH / 2 - 70, 340, 130), Color(6 / 255.0, 14 / 255.0, 6 / 255.0, 0.95))
	ci.draw_rect(Rect2(CW / 2 - 169.5, CH / 2 - 69.5, 339, 129), C.acc, false, 1.0)
	RichLine.draw(ci, Style.bold(), Vector2(CW / 2, CH / 2 - 26), I18n.t("⏸ PAUSED"), 30, C.acc, 0)
	RichLine.draw(ci, Style.regular(), Vector2(CW / 2, CH / 2 + 2), I18n.t("Esc — resume"), 11, C.txt, 0)
	var dim := Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.6)
	RichLine.draw(ci, Style.regular(), Vector2(CW / 2, CH / 2 + 22), I18n.t("click lane: move · 1-9: select soldier"), 10, dim, 0)
	RichLine.draw(ci, Style.regular(), Vector2(CW / 2, CH / 2 + 38), I18n.t("←/→ or radar: pan · F: 2× speed · wheel or +/−: zoom"), 10, dim, 0)
	Hud.d_radio_log(ci, CW / 2 - 260, CH - 182, 520, 6)
