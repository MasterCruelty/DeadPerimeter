class_name MissionBack
## The sortie world behind the actors (port of the backdrop half of
## dMissionWorld in src/update/mission.js, with dIndoorBackdrop,
## dOutdoorBackdrop, dDoorway, dBand, dProp, dBuilding, dLadder,
## dPlatform, dHazard, dRoomDecor / dRoomDoor of src/render/rooms.js and
## dBarricade of src/render/cityMission.js), drawn with Canvas2D in
## world coordinates (the caller sets the camera).
##
## Everything that does not move is recorded once into retained groups
## (Canvas2D.group, keyed by the world and what changed in it): the sky,
## the rest of the backdrop with the buildings' interiors and the rooms'
## decor, and the structure layer (props, buildings, doors, stairs,
## floors). Only what the React code animates is drawn every frame: the
## stars (parallax), the street band (its seams fan out from the middle
## of the screen), the door lamps, the barricade gates, the goal beam
## and the hazards.

const MGY := Depth.MGY
const CH := 530.0
const CHUNK := 900.0


static func _rect(g: Canvas2D, col: Variant, x: float, y: float, w: float, h: float) -> void:
	g.fill_style = Css.c(col)
	g.fill_rect(x, y, w, h)


static func _circle(g: Canvas2D, col: Variant, x: float, y: float, r: float) -> void:
	g.fill_style = Css.c(col)
	g.begin_path()
	g.arc(x, y, r, 0, TAU)
	g.fill()


static func _ellipse(g: Canvas2D, col: Variant, x: float, y: float, rx: float, ry: float, rot: float = 0.0) -> void:
	g.fill_style = Css.c(col)
	g.begin_path()
	g.ellipse(x, y, rx, ry, rot, 0, TAU)
	g.fill()


static func _line(g: Canvas2D, x0: float, y0: float, x1: float, y1: float) -> void:
	g.begin_path()
	g.move_to(x0, y0)
	g.line_to(x1, y1)
	g.stroke()


static func _text(g: Canvas2D, s: String, x: float, y: float, font: String, col: Variant, align: String = "center") -> void:
	g.font = font
	g.fill_style = Css.c(col)
	g.text_align = align
	g.fill_text(s, x, y)
	g.text_align = "left"


static func biome_of(key: Variant) -> Dictionary:
	return DBiomes.BIOMES.get(key, DBiomes.BIOMES[DBiomes.DEFAULT_BIOME]) if key != null else DBiomes.BIOMES[DBiomes.DEFAULT_BIOME]


# ── Frame ──────────────────────────────────────────────────────────

## The world layer under the actors. `key` names this world (a street
## or a room) for the retained groups.
static func draw(g: Canvas2D, m: Dictionary, now: float, key: String) -> void:
	var W := float(m["W"])
	var biome := biome_of(m.get("biomeKey"))
	var outdoor: bool = not biome.get("indoor", false)
	var stars_to := W
	if m.get("segs") == null and m.get("indoorBiomeKey") != null and float(m.get("entranceX", 0)) > 0:
		stars_to = float(m["entranceX"])
	# The sky and the backdrop are baked into textures, CHUNK px of world
	# a piece (one quad each instead of hundreds of translucent shapes).
	var cam := float(m.get("cameraX", 0.0))
	var c0 := int(floor(maxf(0.0, cam - 20) / CHUNK))
	var c1 := int(floor(minf(W, cam + 920) / CHUNK))
	if outdoor:
		for ci in range(c0, c1 + 1):
			g.baked("%s|sky|%d" % [key, ci], Rect2(ci * CHUNK, 0, CHUNK, MGY - 80), func(c: Canvas2D) -> void: _sky(c, W, biome, stars_to))
		_stars(g, m, W, stars_to)
	var doors_state := ""
	for d: Dictionary in m.get("rdoors", []) if m.get("rdoors") is Array else []:
		doors_state += "1" if d.get("visited", false) else "0"
	for ci in range(c0, c1 + 1):
		g.baked("%s|bd|%d" % [key, ci], Rect2(ci * CHUNK, 0, CHUNK, CH), func(c: Canvas2D) -> void: _backdrop(c, m, biome))
	d_band(g, m, biome)
	g.group(key + "|st|" + doors_state, func(c: Canvas2D) -> void: _structure(c, m))
	if m.get("room") == null:
		for d: Dictionary in m.get("rdoors", []) if m.get("rdoors") is Array else []:
			_door_lamp(g, d, now)
	# Barricade gates.
	if m.get("objective") == "explore" and m.get("room") == null:
		for s: Dictionary in m.get("segs", []) if m.get("segs") is Array else []:
			if s["locked"]:
				d_barricade(g, s, now)
	# Goal: a beam at the back and a lit line across the street.
	if m["objective"] != "defend" and m["objective"] != "explore":
		var gx := W - 30
		var pulse := 0.6 + 0.4 * sin(now / 300.0)
		var band := Depth.band_of(m)
		_rect(g, Color(114 / 255.0, 188 / 255.0, 64 / 255.0, pulse * 0.4), gx - 3, MGY - 120, 6, 120)
		g.fill_style = Color(114 / 255.0, 188 / 255.0, 64 / 255.0, pulse * 0.22)
		g.begin_path()
		g.move_to(gx - 3, MGY)
		g.line_to(gx + 3, MGY)
		g.line_to(gx + 5, MGY + band + 6)
		g.line_to(gx - 5, MGY + band + 6)
		g.close_path()
		g.fill()
		_text(g, I18n.t("★ GOAL ★"), gx - 26, MGY - 128, "bold 11px monospace", C.acc, "left")
	# On the ground: acid pools, then mines, at their depth, back to front.
	var hz: Array = (m.get("hazards", []) as Array).duplicate()
	hz.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Depth.dep(a) < Depth.dep(b))
	for kind: String in ["acid", "mine"]:
		for h: Dictionary in hz:
			if h["type"] == kind:
				_at_depth(g, float(h["x"]), Depth.dep(h), func() -> void: d_hazard(g, h, now))


static func _at_depth(g: Canvas2D, x: float, d: float, fn: Callable, y_off: float = 0.0) -> void:
	var k := Depth.depth_sc(d)
	g.save()
	g.translate(x, MGY + d + y_off)
	g.scale(k, k)
	g.translate(-x, -MGY)
	fn.call()
	g.restore()


# ── Backdrop ───────────────────────────────────────────────────────

static func _sky(g: Canvas2D, W: float, biome: Dictionary, to: float) -> void:
	g.fill_style = g.linear_gradient(0, 0, 0, MGY - 80).add_stop(0, Css.c(biome["sky"][0])).add_stop(1, Css.c(biome["sky"][1]))
	g.fill_rect(0, 0, minf(W, to), MGY - 80)


static func _stars(g: Canvas2D, m: Dictionary, W: float, to: float) -> void:
	var cam := float(m.get("cameraX", 0.0))
	for i in 60:
		var sx := fmod(i * 173 + cam * 0.2, W)
		if sx > to or sx < cam - 10 or sx > cam + 910:
			continue
		var sy := fmod(i * 97 + 17, MGY - 100)
		_rect(g, Color(1, 1, 1, 0.3 + (i % 4) * 0.18), sx, sy, 1.5, 1.5)


static func _backdrop(g: Canvas2D, m: Dictionary, biome: Dictionary) -> void:
	var W := float(m["W"])
	if m.get("segs") is Array:
		_outdoor(g, W, biome)
		for sg: Dictionary in m["segs"]:
			var ib := biome_of(sg["biomeKey"])
			var x0 := float(sg["x0"])
			var w := float(sg["x1"]) - x0
			g.save()
			g.begin_path()
			g.rect(x0, 0, w, CH)
			g.clip()
			g.translate(x0, 0)
			_indoor(g, w, ib)
			g.restore()
			_doorway(g, x0, ib)
			_doorway(g, float(sg["x1"]), ib)
	elif biome.get("indoor", false):
		_indoor(g, W, biome)
	elif m.get("indoorBiomeKey") != null and float(m.get("entranceX", 0)) > 0:
		var indoor := biome_of(m["indoorBiomeKey"])
		var ex := float(m["entranceX"])
		g.save()
		g.begin_path()
		g.rect(0, 0, ex, CH)
		g.clip()
		_outdoor(g, W, biome)
		g.restore()
		g.save()
		g.begin_path()
		g.rect(ex, 0, W - ex, CH)
		g.clip()
		_indoor(g, W, indoor)
		g.restore()
		_doorway(g, ex, indoor)
	else:
		_outdoor(g, W, biome)
	if m.get("room") != null:
		_room_decor(g, m)


## dOutdoorBackdrop without the sky and the stars (drawn before).
static func _outdoor(g: Canvas2D, W: float, biome: Dictionary) -> void:
	_circle(g, biome["accentLight"], W * 0.4, MGY - 120, 200)
	var n := int(biome["bldgCount"])
	var h_min := float(biome["bldgHRange"][0])
	var h_max := float(biome["bldgHRange"][1])
	for i in n:
		var bx := (i * W / n) + 50 + (i % 3) * 30
		var bw := 40.0 + (i * 7) % 70
		var bh := h_min + fmod(i * 23, h_max - h_min)
		_rect(g, biome["bldgFill"], bx, MGY - 80 - bh, bw, bh)
		_rect(g, biome["bldgRoof"], bx, MGY - 80 - bh, bw, 4)
		g.fill_style = Css.c(biome["bldgWindow"])
		var wx := bx + 8
		while wx < bx + bw - 5:
			var wy := MGY - 80 - bh + 10
			while wy < MGY - 90:
				if sin((bx + wx) * 0.1 + wy * 0.07) > 0.2:
					g.fill_rect(wx, wy, 8, 10)
				wy += 18
			wx += 14
	g.fill_style = g.linear_gradient(0, MGY, 0, CH).add_stop(0, Css.c(biome["ground"][0])).add_stop(1, Css.c(biome["ground"][1]))
	g.fill_rect(0, MGY, W, CH - MGY)
	g.stroke_style = Css.c(biome["groundLine"])
	g.line_width = 2
	_line(g, 0, MGY, W, MGY)


static func _indoor(g: Canvas2D, W: float, biome: Dictionary) -> void:
	var wall_top := 32.0
	var wall_bot := MGY - 80
	g.fill_style = g.linear_gradient(0, 0, 0, wall_top).add_stop(0, Css.c(biome["ceiling"][0])).add_stop(1, Css.c(biome["ceiling"][1]))
	g.fill_rect(0, 0, W, wall_top)
	_rect(g, biome["ceilingTrim"], 0, wall_top - 2, W, 2)
	_rect(g, biome["wallFill"], 0, wall_top, W, wall_bot - wall_top)
	g.stroke_style = Css.c(biome["wallDark"])
	g.line_width = 1
	var px := 0.0
	while px < W:
		_line(g, px, wall_top, px, wall_bot)
		px += 100
	var trim_y := wall_top + (wall_bot - wall_top) * 0.65
	_rect(g, biome["wallTrim"], 0, trim_y - 2, W, 4)
	if biome.get("windowCount") and biome.get("windowFill"):
		var win_w := 90.0
		var win_h := 70.0
		var spacing := maxf(260.0, W / (float(biome["windowCount"]) * 3))
		var wx := 120.0
		while wx < W:
			var wy := wall_top + 24
			_rect(g, biome["windowFill"], wx, wy, win_w, win_h)
			_rect(g, Color(1, 140 / 255.0, 60 / 255.0, 0.18), wx, wy + win_h * 0.6, win_w, win_h * 0.4)
			_rect(g, biome["wallDark"], wx + win_w / 2 - 1, wy, 2, win_h)
			_rect(g, biome["wallDark"], wx, wy + win_h / 2 - 1, win_w, 2)
			g.stroke_style = Css.c(biome["wallTrim"])
			g.line_width = 2
			g.stroke_rect(wx, wy, win_w, win_h)
			wx += spacing
	_rect(g, biome["wallDark"], 0, MGY - 88, W, 8)
	g.fill_style = g.linear_gradient(0, MGY, 0, CH).add_stop(0, Css.c(biome["ground"][0])).add_stop(1, Css.c(biome["ground"][1]))
	g.fill_rect(0, MGY, W, CH - MGY)
	g.stroke_style = Css.c(biome["groundLine"])
	g.line_width = 2
	_line(g, 0, MGY, W, MGY)
	g.line_width = 0.5
	var tx := 0.0
	while tx < W:
		_line(g, tx, MGY + 8, tx, CH)
		tx += 60
	var ls: float = float(biome["lightSpacing"]) if biome.get("lightSpacing") else 220.0
	var light := Css.c(biome["lightColor"])
	var lx := ls / 2
	while lx < W:
		match biome.get("lightFixture"):
			"panel":
				_rect(g, biome["ceilingTrim"], lx - 22, 4, 44, 7)
				_rect(g, light, lx - 20, 5, 40, 4)
			"bulb":
				g.stroke_style = Css.c(biome["ceilingTrim"])
				g.line_width = 1
				_line(g, lx, wall_top, lx, wall_top + 18)
				_circle(g, light, lx, wall_top + 22, 4)
			"tile":
				_rect(g, light, lx - 30, 2, 60, 8)
				_rect(g, biome["ceilingTrim"], lx - 32, 8, 64, 2)
		g.fill_style = g.radial_gradient(lx, 14, 0, lx, 14, 140).add_stop(0, light).add_stop(1, Color(0, 0, 0, 0))
		g.fill_rect(lx - 140, 0, 280, 200)
		g.fill_style = g.linear_gradient(lx, 12, lx, MGY - 20).add_stop(0, light).add_stop(0.6, Color(0, 0, 0, 0)).add_stop(1, Color(0, 0, 0, 0))
		g.global_alpha = 0.35
		g.begin_path()
		g.move_to(lx - 14, 12)
		g.line_to(lx + 14, 12)
		g.line_to(lx + 60, MGY - 6)
		g.line_to(lx - 60, MGY - 6)
		g.close_path()
		g.fill()
		g.global_alpha = 0.18
		_ellipse(g, light, lx, MGY - 1, 36, 4)
		g.global_alpha = 1
		lx += ls


static func _doorway(g: Canvas2D, x: float, indoor: Dictionary) -> void:
	var door_w := 60.0
	var door_h := 110.0
	var fx := x - door_w / 2
	var fy := MGY - door_h
	_rect(g, "#2a201a", fx - 14, fy - 18, door_w + 28, door_h + 18)
	g.fill_style = Css.c("#3a2a1c")
	var by := fy - 14
	while by < fy + door_h:
		var bx := fx - 12
		while bx < fx + door_w + 12:
			var off := (int(floor((by - (fy - 14)) / 6.0)) % 2) * 7
			g.fill_rect(bx + off, by, 12, 4)
			bx += 14
		by += 6
	_rect(g, indoor["ceiling"][1] if indoor.get("ceiling") else "#0a0a0a", fx, fy, door_w, door_h)
	g.fill_style = g.linear_gradient(fx, fy, fx, fy + door_h).add_stop(0, Color(220 / 255.0, 200 / 255.0, 140 / 255.0, 0.18)).add_stop(1, Color(220 / 255.0, 200 / 255.0, 140 / 255.0, 0))
	g.fill_rect(fx, fy, door_w, door_h)
	g.fill_style = Color(1, 210 / 255.0, 130 / 255.0, 0.30)
	g.begin_path()
	g.move_to(fx - 4, MGY)
	g.line_to(fx + door_w + 4, MGY)
	g.line_to(fx + door_w + 28, MGY + 16)
	g.line_to(fx - 28, MGY + 16)
	g.close_path()
	g.fill()
	_rect(g, "#1a1410", fx - 4, MGY - 3, door_w + 8, 6)
	_rect(g, "#1a1410", fx + 6, fy - 26, door_w - 12, 14)
	_text(g, I18n.t("ENTER"), x, fy - 16, "bold 8px monospace", "#cc8800")
	_rect(g, "#2a2018", fx + 8, fy - 24, 2, 2)
	_rect(g, "#2a2018", fx + door_w - 10, fy - 24, 2, 2)


# ── Street band ────────────────────────────────────────────────────

static func d_band(g: Canvas2D, m: Dictionary, biome: Dictionary) -> void:
	var band := Depth.band_of(m)
	var W := float(m["W"])
	var cam := float(m.get("cameraX", 0.0))
	var x0 := cam - 40
	var x1 := cam + 900 + 40
	var cx := cam + 450
	var front := MGY + band + 6
	var fan := func(x: float, k: float) -> float: return x + (x - cx) * k
	var indoor: Array = []
	if m.get("room") != null or biome.get("indoor", false):
		indoor = [[x0, x1]]
	elif m.get("segs") is Array:
		for sg: Dictionary in m["segs"]:
			indoor.append([float(sg["x0"]), float(sg["x1"])])
	elif m.get("indoorBiomeKey") != null and float(m.get("entranceX", 0)) > 0:
		indoor = [[float(m["entranceX"]), W]]
	var street := func(a: float, b: float) -> void:
		_rect(g, Color(200 / 255.0, 200 / 255.0, 180 / 255.0, 0.06), a, MGY, b - a, 14)
		g.stroke_style = Color(0, 0, 0, 0.28)
		g.line_width = 1
		var x: float = floor(a / 48) * 48
		while x < b:
			_line(g, x, MGY + 1, fan.call(x, 0.03), MGY + 14)
			x += 48
		_rect(g, Color(0, 0, 0, 0.42), a, MGY + 14, b - a, 3)
		_rect(g, Color(220 / 255.0, 220 / 255.0, 200 / 255.0, 0.10), a, MGY + 13, b - a, 1)
		g.stroke_style = Color(0, 0, 0, 0.16)
		x = floor(a / 130) * 130
		while x < b:
			_line(g, x + 20, MGY + 18, fan.call(x + 20, 0.2), front)
			x += 130
		var dy := MGY + Js.rnd(band * 0.62)
		g.fill_style = Color(210 / 255.0, 200 / 255.0, 150 / 255.0, 0.16)
		x = floor(a / 70) * 70
		while x < b:
			g.fill_rect(x, dy, 30, 2)
			x += 70
		_rect(g, Color(220 / 255.0, 220 / 255.0, 200 / 255.0, 0.09), a, front, b - a, 1)
		_rect(g, Color(0, 0, 0, 0.30), a, front + 1, b - a, CH - front)
	var floor_ := func(a: float, b: float) -> void:
		g.save()
		g.begin_path()
		g.rect(a, MGY, b - a, CH - MGY)
		g.clip()
		g.stroke_style = Color(0, 0, 0, 0.22)
		g.line_width = 1
		for k in range(1, 5):
			var y := MGY + Js.rnd(band * pow(k / 4.4, 1.15))
			_line(g, a, y, b, y)
		g.stroke_style = Color(1, 1, 1, 0.05)
		var x: float = floor(a / 60) * 60
		while x < b:
			_line(g, x, MGY + 2, fan.call(x, 0.14), front)
			x += 60
		_rect(g, Color(0, 0, 0, 0.22), a, MGY, b - a, 4)
		_rect(g, Color(1, 1, 1, 0.07), a, front, b - a, 1)
		_rect(g, Color(0, 0, 0, 0.34), a, front + 1, b - a, CH - front)
		g.restore()
	indoor.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var from := x0
	for seg: Array in indoor:
		var l := maxf(float(seg[0]), x0)
		var r := minf(float(seg[1]), x1)
		if l > from:
			street.call(from, l)
		if r > l:
			floor_.call(l, r)
		from = maxf(from, r)
	if from < x1:
		street.call(from, x1)
	g.fill_style = g.linear_gradient(0, MGY, 0, front).add_stop(0, Color(0, 0, 0, 0.22)).add_stop(1, Color(0, 0, 0, 0))
	g.fill_rect(x0, MGY, x1 - x0, front - MGY)


# ── Structure: props, buildings, doors, stairs, floors ─────────────

static func _structure(g: Canvas2D, m: Dictionary) -> void:
	for p: Dictionary in m.get("props", []):
		d_prop(g, p)
	for b: Dictionary in m.get("buildings", []) if m.get("buildings") is Array else []:
		d_building(g, b)
	if m.get("room") == null:
		for d: Dictionary in m.get("rdoors", []) if m.get("rdoors") is Array else []:
			d_room_door(g, d)
	for l: Dictionary in m.get("ladders", []) if m.get("ladders") is Array else []:
		d_ladder(g, l)
	for p: Dictionary in m.get("platforms", []) if m.get("platforms") is Array else []:
		d_platform(g, p)


static func d_prop(g: Canvas2D, p: Dictionary) -> void:
	var x := float(p["x"])
	var y := MGY
	match p["type"]:
		"lamppost-hospital":
			_rect(g, "#384858", x - 1.5, y - 50, 3, 50)
			_rect(g, "#aac8d8", x - 6, y - 56, 12, 6)
			_circle(g, "rgba(180,220,255,0.20)", x, y - 53, 22)
		"fence-military":
			_rect(g, "#2a2820", x - 18, y - 28, 36, 2)
			_rect(g, "#1a1812", x - 18, y - 28, 2, 28)
			_rect(g, "#1a1812", x + 16, y - 28, 2, 28)
			g.stroke_style = Css.c("rgba(80,80,60,0.5)")
			g.line_width = 1
			for dx in range(-16, 17, 4):
				_line(g, x + dx, y - 26, x + dx, y)
			for dy in range(-24, -1, 4):
				_line(g, x - 16, y + dy, x + 16, y + dy)
			g.stroke_style = Css.c("#484840")
			g.begin_path()
			for dx in range(-16, 17, 6):
				g.arc(x + dx, y - 31, 3, 0, TAU)
			g.stroke()
		"streetlamp-broken":
			_rect(g, "#1a1410", x - 1.5, y - 60, 3, 60)
			_rect(g, "#1a1410", x - 1.5, y - 60, 18, 3)
			_rect(g, "#3a1a08", x + 14, y - 64, 8, 6)
			_circle(g, "rgba(255,80,0,0.18)", x + 18, y - 60, 10)
		"wall-poster":
			var py := MGY - 160
			_rect(g, "#1a1410", x - 18, py, 36, 28)
			_rect(g, "#9a8868", x - 16, py + 2, 32, 24)
			_text(g, I18n.t("WANTED"), x, py + 11, "bold 6px monospace", "#1a1410")
			_rect(g, "#3a2818", x - 10, py + 14, 20, 8)
		"wall-flag":
			var py := MGY - 175
			_rect(g, "#3a2818", x - 22, py, 44, 2)
			_rect(g, "#502a18", x - 20, py + 2, 40, 30)
			_text(g, "★", x, py + 20, "bold 7px monospace", "#cca838")
		"exit-sign":
			var py := MGY - 180
			_rect(g, "#1a0a0a", x - 18, py, 36, 14)
			_rect(g, "#dd3322", x - 16, py + 2, 32, 10)
			_text(g, I18n.t("EXIT"), x, py + 10, "bold 8px monospace", "#fff")
			_circle(g, "rgba(220,50,30,0.20)", x, py + 7, 22)


static func d_building(g: Canvas2D, b: Dictionary) -> void:
	var indoor: Dictionary = DBiomes.BIOMES.get(b["biomeKey"], {})
	var floor_y := float(b["floorY"])
	var bx := float(b["x"])
	var bw := float(b["w"])
	var ceil_trim: String = indoor.get("ceilingTrim", "#1a1814")
	var wall_dark: String = indoor.get("wallDark", "#1a1410")
	var wall_fill: String = indoor.get("wallFill", "#3a2a18")
	_rect(g, ceil_trim, bx, floor_y + 8, bw, 4)
	var cx := bx + 80
	while cx < bx + bw - 60:
		_rect(g, wall_dark, cx - 4, floor_y + 6, 8, MGY - floor_y - 6)
		_rect(g, wall_fill, cx - 3, floor_y + 8, 2, MGY - floor_y - 10)
		_rect(g, ceil_trim, cx - 7, MGY - 6, 14, 6)
		cx += 220
	_rect(g, "rgba(0,0,0,0.18)", bx, floor_y - 50, bw, 50)
	var far_x := bx + bw - 6
	_rect(g, wall_dark, far_x, floor_y + 8, 6, MGY - floor_y - 6)
	_rect(g, "#1a1410", far_x - 24, MGY - 50, 22, 50)
	_rect(g, indoor["ceiling"][1] if indoor.get("ceiling") else "#1a1814", far_x - 22, MGY - 46, 18, 44)
	_rect(g, "#bbb", far_x - 8, MGY - 24, 2, 4)
	g.fill_style = Color(220 / 255.0, 200 / 255.0, 140 / 255.0, 0.10)
	g.begin_path()
	g.move_to(far_x - 24, MGY)
	g.line_to(far_x, MGY)
	g.line_to(far_x, MGY + 14)
	g.line_to(far_x - 40, MGY + 14)
	g.close_path()
	g.fill()


static func d_ladder(g: Canvas2D, l: Dictionary) -> void:
	var x := float(l["x"])
	var y_top := float(l["yTop"])
	var y_bot := float(l.get("yBot", MGY))
	if l["type"] == "stairs":
		var dir := float(l["slopeDir"])
		var n := 6
		var step_h := (y_bot - y_top) / n
		var step_w := 12.0
		for i in n:
			var sx := x + dir * (i * step_w)
			var sy := y_bot - (i + 1) * step_h
			var left := minf(sx, sx + dir * step_w)
			_rect(g, "#3a3530", left, sy, step_w + 1, step_h + 1)
			_rect(g, "#5a554a", left, sy, step_w + 1, 2)
			_rect(g, "#1a1814", left, sy + step_h - 1, step_w + 1, 1)
		g.stroke_style = Css.c("#5a4030")
		g.line_width = 2
		_line(g, x, y_bot - 4, x + dir * n * step_w, y_top - 4)
		g.stroke_style = Css.c("#3a281c")
		g.line_width = 1
		for i in range(0, n, 2):
			var sx := x + dir * (i * step_w + step_w / 2)
			var sy := y_bot - (i + 0.5) * step_h
			_line(g, sx, sy, sx, sy - 14)
	else:
		g.stroke_style = Css.c("#3a3530")
		g.line_width = 2
		_line(g, x - 5, y_top, x - 5, y_bot)
		_line(g, x + 5, y_top, x + 5, y_bot)
		g.fill_style = Css.c("#5a554a")
		var n := maxi(3, int(floor((y_bot - y_top) / 8)))
		for i in n + 1:
			g.fill_rect(x - 6, y_top + (float(i) / n) * (y_bot - y_top), 12, 1.5)
		_rect(g, "rgba(140,60,20,0.4)", x - 6, y_bot - 14, 1, 12)
		_rect(g, "rgba(140,60,20,0.4)", x + 5, y_bot - 18, 1, 16)


static func d_platform(g: Canvas2D, p: Dictionary) -> void:
	var x := float(p["x"])
	var y := float(p["y"])
	var w := float(p["w"])
	if p["type"] == "floor":
		_rect(g, "#3a3a36", x, y - 2, w, 6)
		_rect(g, "#5a5a52", x, y - 2, w, 2)
		_rect(g, "#1a1a16", x, y + 4, w, 4)
		var s1 := x + 14
		var s2 := x + w - 22
		_rect(g, "#2a2a26", s1, y + 4, 8, MGY - y - 4)
		_rect(g, "#2a2a26", s2, y + 4, 8, MGY - y - 4)
		_rect(g, "#1a1a18", s1 - 3, y + 4, 14, 3)
		_rect(g, "#1a1a18", s2 - 3, y + 4, 14, 3)
		_rect(g, "rgba(0,0,0,0.25)", x, MGY - 1, w, 2)
	else:
		_rect(g, "#3a3530", x, y - 2, w, 5)
		g.fill_style = Css.c("#5a554a")
		var gx := x + 3
		while gx < x + w - 3:
			g.fill_rect(gx, y - 1, 3, 1)
			gx += 6
		_rect(g, "#2a2520", x + 4, y - 22, 2, 22)
		_rect(g, "#2a2520", x + w - 6, y - 22, 2, 22)
		_rect(g, "#2a2520", x + 4, y - 22, w - 8, 2)
		_rect(g, "rgba(140,60,20,0.4)", x + 14, y + 3, 2, 12)
		_rect(g, "rgba(140,60,20,0.4)", x + w - 24, y + 3, 2, 16)
		g.stroke_style = Css.c("#2a2520")
		g.line_width = 3
		g.begin_path()
		g.move_to(x + 6, y + 3)
		g.line_to(x + 30, MGY)
		g.move_to(x + w - 6, y + 3)
		g.line_to(x + w - 30, MGY)
		g.stroke()
		_rect(g, "rgba(0,0,0,0.20)", x + 10, MGY - 1, w - 20, 2)


# ── Room doors (render/rooms.js) ───────────────────────────────────

static func _plaque_text(d: Dictionary) -> String:
	var K: Dictionary = Rooms.ROOM_KINDS[d["kind"]]
	return "%s %d" % [I18n.t(K["label"]), int(d["num"])] if d["kind"] == "apartment" or d["kind"] == "office" else I18n.t(K["label"])


## The door without its lamp (the lamp flickers: _door_lamp).
static func d_room_door(g: Canvas2D, d: Dictionary) -> void:
	var K: Dictionary = Rooms.ROOM_KINDS[d["kind"]]
	var x := float(d["x"])
	var y := MGY
	var w := 30.0
	var h := 60.0
	var top := y - h
	_rect(g, "#16120e", x - w / 2 - 6, top - 6, w + 12, h + 6)
	_rect(g, "#2e2620", x - w / 2 - 4, top - 4, w + 8, h + 4)
	_rect(g, "#3a3229", x - w / 2 - 8, y - 3, w + 16, 3)
	if d.get("visited", false):
		_rect(g, "#060504", x - w / 2, top, w, h)
		_rect(g, "rgba(255,214,150,0.10)", x - w / 2, top, w * 0.55, h)
		g.fill_style = Css.c(K["door"])
		g.global_alpha = 0.85
		g.begin_path()
		g.move_to(x + w / 2, top)
		g.line_to(x + w / 2 - 9, top + 4)
		g.line_to(x + w / 2 - 9, y - 3)
		g.line_to(x + w / 2, y)
		g.close_path()
		g.fill()
		g.global_alpha = 1
	else:
		g.fill_style = g.linear_gradient(0, top, 0, y).add_stop(0, Css.c(K["door"])).add_stop(1, Css.c("#14100c"))
		g.fill_rect(x - w / 2, top, w, h)
		g.stroke_style = Color(0, 0, 0, 0.5)
		g.line_width = 1
		g.stroke_rect(x - w / 2 + 4.5, top + 5.5, w - 9, 20)
		g.stroke_rect(x - w / 2 + 4.5, top + 31.5, w - 9, 22)
		if d["kind"] == "clinic" or d["kind"] == "office":
			_rect(g, "rgba(190,240,220,0.55)" if d["kind"] == "clinic" else "rgba(255,220,160,0.45)", x - 6, top + 8, 12, 14)
			g.stroke_style = Css.c("rgba(40,40,40,0.6)")
			g.begin_path()
			g.move_to(x, top + 8)
			g.line_to(x, top + 22)
			g.move_to(x - 6, top + 15)
			g.line_to(x + 6, top + 15)
			g.stroke()
		_circle(g, "#d8b850", x + w / 2 - 6, y - 30, 1.8)
		_rect(g, "rgba(255,210,130,0.7)", x - w / 2, y - 2, w, 2)
		if d["kind"] == "clinic":
			_rect(g, "#c02020", x - 2, top + 34, 4, 12)
			_rect(g, "#c02020", x - 6, top + 38, 12, 4)
		if d["kind"] == "armory" or d["kind"] == "storage":
			_rect(g, "#d8b020", x - w / 2, y - 12, w, 4)
			g.fill_style = Css.c("#111")
			for k in range(0, int(w), 6):
				g.fill_rect(x - w / 2 + k, y - 12, 3, 4)
	if int(d["seed"]) % 3 == 0:
		_ellipse(g, "rgba(110,10,10,0.75)", x - 6, top + 30, 3.5, 4.5, 0.2)
		for f in 4:
			g.fill_rect(x - 9 + f * 2.2, top + 23 - (1 if f == 1 or f == 2 else 0), 1.4, 5)
	_rect(g, "#1a1714", x - 4, top - 16, 8, 2)
	var t := _plaque_text(d)
	g.font = "bold 7px monospace"
	var pw := g.measure_text(t) + 8
	_rect(g, "#c8c0a8", x - pw / 2, top - 6 - 22, pw, 9)
	_text(g, t, x, top - 6 - 15.5, "bold 7px monospace", "#1a1a14")


static func _door_lamp(g: Canvas2D, d: Dictionary, now: float) -> void:
	var x := float(d["x"])
	var top := MGY - 60
	var on := 0.85 + 0.15 * sin(now / 900.0 + x)
	_circle(g, Color(1, 214 / 255.0, 140 / 255.0, 0.16 * on), x, top - 12, 14)
	_rect(g, Color(1, 226 / 255.0, 160 / 255.0, on), x - 3, top - 14, 6, 4)


# ── Inside a room (render/rooms.js) ────────────────────────────────

static func _picture(g: Canvas2D, x: float, y: float, w: float, h: float, r: Rng.Mulberry) -> void:
	_rect(g, "#2a1c10", x - 2, y - 2, w + 4, h + 4)
	var hue := floorf(r.next() * 360)
	g.fill_style = g.linear_gradient(0, y, 0, y + h).add_stop(0, Css.c("hsl(%d,25%%,42%%)" % int(hue))).add_stop(1, Css.c("hsl(%d,20%%,22%%)" % (int(hue + 40) % 360)))
	g.fill_rect(x, y, w, h)
	g.fill_style = Color(0, 0, 0, 0.25)
	g.begin_path()
	g.move_to(x, y + h)
	g.line_to(x + w * 0.4, y + h * 0.45)
	g.line_to(x + w * 0.7, y + h * 0.7)
	g.line_to(x + w, y + h * 0.35)
	g.line_to(x + w, y + h)
	g.close_path()
	g.fill()


static func _night_window(g: Canvas2D, x: float, y: float, w: float, h: float, curtain: String) -> void:
	_rect(g, "#0a1220", x, y, w, h)
	_circle(g, "rgba(200,215,255,0.8)", x + w * 0.7, y + h * 0.3, 6)
	g.fill_style = Css.c("#05080e")
	for k in 5:
		g.fill_rect(x + k * w / 5, y + h - 14 - (k * 7) % 18, w / 5 - 2, 30)
	_rect(g, "rgba(255,150,60,0.35)", x + w * 0.2, y + h - 8, 3, 3)
	_rect(g, "rgba(255,150,60,0.35)", x + w * 0.55, y + h - 12, 2, 3)
	g.stroke_style = Css.c("#2a2420")
	g.line_width = 3
	g.stroke_rect(x, y, w, h)
	g.line_width = 2
	_line(g, x + w / 2, y, x + w / 2, y + h)
	if curtain != "":
		g.fill_style = Css.c(curtain)
		g.begin_path()
		g.move_to(x - 8, y - 6)
		g.quad_to(x + 8, y + h / 2, x - 2, y + h + 8)
		g.line_to(x - 12, y + h + 8)
		g.line_to(x - 12, y - 6)
		g.fill()
		g.begin_path()
		g.move_to(x + w + 8, y - 6)
		g.quad_to(x + w - 8, y + h / 2, x + w + 2, y + h + 8)
		g.line_to(x + w + 12, y + h + 8)
		g.line_to(x + w + 12, y - 6)
		g.fill()
	g.fill_style = Css.c("rgba(170,190,255,0.06)")
	g.begin_path()
	g.move_to(x, y + h)
	g.line_to(x + w, y + h)
	g.line_to(x + w + 70, MGY)
	g.line_to(x + 50, MGY)
	g.close_path()
	g.fill()


static func _shelf_rack(g: Canvas2D, x: float, w: float, r: Rng.Mulberry) -> void:
	var top := MGY - 150
	_rect(g, "#3a3e40", x, top, 4, 150)
	_rect(g, "#3a3e40", x + w - 4, top, 4, 150)
	var cols := ["#7a5a32", "#6a4a28", "#5a6a3a", "#8a7a5a", "#4a5a6a"]
	for lv in 4:
		var y := top + 18 + lv * 36
		_rect(g, "#4a4e50", x, y, w, 3)
		var bx := x + 6
		while bx < x + w - 14:
			if r.next() < 0.25:
				bx += 14 + r.next() * 10
				continue
			var bh := 10 + r.next() * 18
			var bw := 10 + r.next() * 10
			_rect(g, cols[int(floor(r.next() * 5))], bx, y - bh, minf(bw, x + w - 6 - bx), bh)
			_rect(g, "rgba(0,0,0,0.25)", bx, y - bh, minf(bw, x + w - 6 - bx), 2)
			bx += 14 + r.next() * 10


static func _bed(g: Canvas2D, x: float, hospital: bool) -> void:
	var y := MGY
	_rect(g, "#8a9490" if hospital else "#3a2416", x - 4, y - 46, 8, 46)
	_rect(g, "#5a6460" if hospital else "#2a1a0e", x, y - 18, 120, 8)
	g.fill_rect(x + 114, y - 26, 6, 26)
	_rect(g, "#d8dcd4" if hospital else "#c8b8a0", x + 2, y - 28, 112, 10)
	_rect(g, "#9ab4c0" if hospital else "#6a3a3a", x + 34, y - 30, 80, 13)
	_rect(g, "#e8e4d8", x + 6, y - 34, 24, 8)
	_ellipse(g, "rgba(110,10,10,0.6)", x + 50, y - 26, 12, 3)
	_rect(g, "#1a1612", x + 4, y - 10, 4, 10)
	g.fill_rect(x + 110, y - 10, 4, 10)


static func _decor(g: Canvas2D, kind: String, r: Rng.Mulberry) -> void:
	match kind:
		"apartment":
			_night_window(g, 470, 70, 110, 90, "#6a2a2a")
			_picture(g, 230, 90, 54, 40, r)
			_picture(g, 300, 100, 30, 38, r)
			_bed(g, 640, false)
			_rect(g, "#4a5a3a", 220, MGY - 40, 130, 24)
			g.fill_rect(214, MGY - 34, 12, 30)
			g.fill_rect(344, MGY - 34, 12, 30)
			_rect(g, "#3a4a2c", 222, MGY - 22, 126, 16)
			_rect(g, "#1a140e", 222, MGY - 6, 6, 6)
			g.fill_rect(342, MGY - 6, 6, 6)
			_rect(g, "#2a2018", 400, MGY - 30, 60, 30)
			_rect(g, "#0a0a0a", 404, MGY - 72, 52, 40)
			_rect(g, "rgba(120,150,180,0.12)", 408, MGY - 68, 30, 10)
			_rect(g, "#c8c8bc", 150, MGY - 110, 46, 110)
			_rect(g, "#a8a89c", 150, MGY - 72, 46, 2)
			g.fill_rect(188, MGY - 100, 3, 20)
			g.fill_rect(188, MGY - 62, 3, 24)
			_ellipse(g, "rgba(120,40,30,0.35)", 300, MGY + 10, 120, 8)
		"storage":
			_shelf_rack(g, 170, 150, r)
			_shelf_rack(g, 520, 150, r)
			_shelf_rack(g, 690, 150, r)
			g.fill_style = Css.c("#6a5030")
			for k in 4:
				g.fill_rect(360, MGY - 8 - k * 9, 100, 6)
			_rect(g, "#4a6a7a", 372, MGY - 70, 76, 34)
			_rect(g, "rgba(255,255,255,0.15)", 372, MGY - 70, 76, 4)
			_rect(g, "#d8d0b8", 360, 90, 110, 28)
			_text(g, I18n.t("NO SMOKING"), 415, 104, "bold 9px monospace", "#b02020")
			_text(g, I18n.t("STAFF ONLY"), 415, 114, "7px monospace", "#333")
		"office":
			_rect(g, "#0a1220", 560, 70, 150, 100)
			g.fill_style = Css.c("#b8b4a4")
			for k in 14:
				if k % 5 != 2:
					g.fill_rect(560, 72 + k * 7, 150, 3)
			g.stroke_style = Css.c("#2a2a2a")
			g.line_width = 3
			g.stroke_rect(560, 70, 150, 100)
			_rect(g, "#e8ece8", 230, 80, 150, 80)
			g.stroke_style = Css.c("#6a6a6a")
			g.stroke_rect(230, 80, 150, 80)
			g.stroke_style = Css.c("#2a4aa0")
			g.line_width = 1.5
			g.begin_path()
			g.move_to(245, 100)
			g.line_to(300, 100)
			g.move_to(245, 112)
			g.line_to(330, 112)
			g.move_to(250, 140)
			g.line_to(290, 125)
			g.line_to(320, 135)
			g.line_to(360, 105)
			g.stroke()
			g.stroke_style = Css.c("#b02020")
			g.begin_path()
			g.arc(345, 145, 9, 0, TAU)
			g.stroke()
			_circle(g, "#e8e4d8", 470, 90, 14)
			g.stroke_style = Css.c("#222")
			g.line_width = 2
			g.begin_path()
			g.arc(470, 90, 14, 0, TAU)
			g.move_to(470, 90)
			g.line_to(470, 80)
			g.move_to(470, 90)
			g.line_to(477, 94)
			g.stroke()
			_rect(g, "#5a3a24", 800, MGY - 26, 26, 26)
			for k in 7:
				_ellipse(g, "#3a5a2a", 813 + sin(k) * 12, MGY - 40 - k * 6, 7, 14, sin(k * 2) * 0.8)
			_rect(g, "#2a2018", 170, MGY - 120, 4, 120)
			g.fill_rect(160, MGY - 4, 24, 4)
			_rect(g, "#4a3a5a", 168, MGY - 112, 14, 40)
			_picture(g, 420, 130, 40, 30, r)
		"clinic":
			g.stroke_style = Css.c("rgba(40,60,50,0.35)")
			g.line_width = 1
			var yy := MGY - 120
			while yy < MGY:
				_line(g, 110, yy, Rooms.ROOM_W, yy)
				yy += 14
			var xx := 110.0
			while xx < Rooms.ROOM_W:
				_line(g, xx, MGY - 120, xx, MGY)
				xx += 14
			_rect(g, "#9aa0a0", 560, 60, 220, 3)
			g.fill_style = Css.c("rgba(150,190,200,0.75)")
			for k in 6:
				g.fill_rect(560 + k * 9, 63, 8, 180 + (k % 2) * 6)
			_bed(g, 640, true)
			_rect(g, "#e8f4f0", 250, 80, 90, 60)
			g.stroke_style = Css.c("#4a5450")
			g.line_width = 3
			g.stroke_rect(250, 80, 90, 60)
			_rect(g, "#20282a", 262, 88, 66, 46)
			g.stroke_style = Css.c("rgba(230,240,240,0.8)")
			g.line_width = 2
			for k in 4:
				g.begin_path()
				g.ellipse(295, 100 + k * 8, 22 - k * 2, 4, 0, PI, 0)
				g.stroke()
			_line(g, 295, 92, 295, 130)
			_rect(g, "#d8dcd4", 400, 80, 60, 70)
			_rect(g, "#c02020", 425, 95, 10, 34)
			g.fill_rect(413, 107, 34, 10)
			_rect(g, "#c8ccc4", 170, MGY - 60, 50, 10)
			_rect(g, "#8a8e88", 190, MGY - 50, 10, 50)
			g.fill_rect(193, MGY - 74, 4, 14)
		"lockers":
			for k in 8:
				var x := 470.0 + k * 34
				var open := r.next() < 0.3
				_rect(g, "#4a5a6a", x, MGY - 130, 32, 130)
				_rect(g, "#0a0c0e" if open else "#3a4a5a", x + 2, MGY - 126, 28, 122)
				if not open:
					g.fill_style = Color(0, 0, 0, 0.4)
					for v in 4:
						g.fill_rect(x + 8, MGY - 118 + v * 5, 16, 2)
					_rect(g, "#c8c8c8", x + 24, MGY - 70, 3, 8)
			_rect(g, "#5a4026", 500, MGY - 22, 220, 6)
			g.fill_rect(510, MGY - 16, 6, 16)
			g.fill_rect(704, MGY - 16, 6, 16)
			_rect(g, "#8a6a40", 200, 80, 140, 90)
			var cs := ["#e8e4d8", "#f0e090", "#e8e4d8", "#d8e8f0"]
			for i in 4:
				_rect(g, cs[i], 210 + i * 32, 90 + (i % 2) * 22, 26, 34)
			_rect(g, "#b02020", 214, 94, 18, 3)
		"armory":
			_rect(g, "#6a5a40", 220, 70, 260, 130)
			g.fill_style = Color(0, 0, 0, 0.25)
			var yy := 76
			while yy < 196:
				var xx := 226
				while xx < 476:
					g.fill_rect(xx, yy, 2, 2)
					xx += 10
				yy += 10
			for k in 4:
				if r.next() < 0.35:
					continue
				var y := 90.0 + k * 28
				_rect(g, "#1a1a18", 240, y, 150, 6)
				g.fill_rect(250, y + 6, 14, 10)
				g.fill_rect(330, y + 6, 8, 8)
			_rect(g, "#2a3a5a", 560, 80, 120, 70)
			_text(g, "★", 620, 124, "bold 22px monospace", "#d8b060")
			for k in 5:
				_ellipse(g, "#8a7a52", 170 + k * 22, MGY - 8, 12, 8)
			_rect(g, "#4a5a32", 720, MGY - 40, 60, 40)
			g.fill_rect(728, MGY - 72, 46, 32)
			_text(g, "7.62", 738, MGY - 18, "bold 7px monospace", "#d8d0b0", "left")
			_rect(g, "#d8d0b8", 560, 170, 150, 18)
			_text(g, I18n.t("AUTHORIZED ONLY"), 635, 182, "bold 8px monospace", "#b02020")


static func _room_decor(g: Canvas2D, m: Dictionary) -> void:
	var d: Dictionary = m["room"]["door"]
	var K: Dictionary = Rooms.ROOM_KINDS[d["kind"]]
	var r := Rng.Mulberry.new(int(d["seed"]))
	var RW := Rooms.ROOM_W
	g.fill_style = g.linear_gradient(0, MGY - 90, 0, MGY).add_stop(0, Color(0, 0, 0, 0)).add_stop(1, Color(0, 0, 0, 0.35))
	g.fill_rect(0, MGY - 90, RW, 90)
	_rect(g, "rgba(0,0,0,0.45)", 0, MGY - 6, RW, 6)
	_rect(g, "#0c0a08", 0, 0, 14, MGY)
	g.fill_rect(RW - 14, 0, 14, MGY)
	_decor(g, d["kind"], r)
	g.stroke_style = Color(0, 0, 0, 0.35)
	g.line_width = 1
	for k in 3:
		var x := 120 + r.next() * 680
		var y := 40 + r.next() * 80
		g.begin_path()
		g.move_to(x, y)
		for s in 5:
			x += (r.next() - 0.5) * 24
			y += 6 + r.next() * 10
			g.line_to(x, y)
		g.stroke()
	if r.next() < 0.7:
		var bx := 150 + r.next() * 600
		_ellipse(g, "rgba(100,8,8,0.55)", bx, MGY + 6, 26, 4)
		g.fill_rect(bx - 12, MGY - 60, 3, 40)
		g.fill_rect(bx - 4, MGY - 54, 2, 30)
	var x := Rooms.ROOM_EXIT_X
	var top := MGY - 64
	_rect(g, "#16120e", x - 22, top - 6, 44, 70)
	_rect(g, "#05070a", x - 17, top, 34, 64)
	_rect(g, "rgba(160,180,210,0.12)", x - 17, top, 34, 64)
	g.fill_style = Css.c(K["door"])
	g.begin_path()
	g.move_to(x - 17, top)
	g.line_to(x - 6, top + 4)
	g.line_to(x - 6, MGY - 3)
	g.line_to(x - 17, MGY)
	g.close_path()
	g.fill()
	_rect(g, "#0c3a18", x - 18, top - 22, 36, 12)
	_text(g, I18n.t("EXIT"), x, top - 13, "bold 8px monospace", "#5aff88")


# ── Barricade gate (render/cityMission.js) ─────────────────────────

static func d_barricade(g: Canvas2D, s: Dictionary, now: float) -> void:
	var x := float(s["x0"])
	var y := MGY
	var force := float(s.get("force", 0.0))
	g.save()
	g.translate(x, y)
	g.group("barricade-gate", _gate)
	g.restore()
	if force < 0.5:
		g.stroke_style = Css.c("#a8a8a0")
		g.line_width = 2
		for k in 6:
			g.begin_path()
			g.ellipse(x - 14 + k * 5.5, y - 66 + (k % 2), 3, 2, 0, 0, TAU)
			g.stroke()
		_rect(g, "#c8a040", x - 4, y - 64, 9, 8)
		g.stroke_style = Css.c("#c8a040")
		g.begin_path()
		g.arc(x + 0.5, y - 64, 3.5, PI, TAU)
		g.stroke()
	if force > 0:
		g.stroke_style = Color(0, 0, 0, 0.6)
		g.line_width = 4
		g.begin_path()
		g.arc(x, y - 122, 11, 0, TAU)
		g.stroke()
		g.stroke_style = Css.c("#ffb030")
		g.line_width = 3
		g.begin_path()
		g.arc(x, y - 122, 11, -PI / 2, -PI / 2 + TAU * force)
		g.stroke()
	var b := sin(now / 220.0) * 2
	_text(g, I18n.t("TEARING DOWN…") if force > 0 else I18n.t("⛓ BARRICADE"), x, y - 106 + b, "bold 9px monospace", "#ff9a6a")


## The static part of a gate, at the origin (x = s.x0, y = MGY).
static func _gate(g: Canvas2D) -> void:
	g.fill_style = Css.c("#7a6a48")
	for k in 3:
		for j in 3 - k:
			g.begin_path()
			g.ellipse(-18 + j * 18 + k * 9, -7 - k * 11, 11, 7, 0, 0, TAU)
			g.fill()
	g.stroke_style = Color(0, 0, 0, 0.35)
	g.line_width = 1
	for k in 3:
		_line(g, -30 + k * 9, -7 - k * 11, 30 - k * 9, -7 - k * 11)
	_rect(g, "#3a2a18", -16, -96, 6, 96)
	g.fill_rect(10, -96, 6, 96)
	for pl: Array in [[-60, 0.32], [-44, -0.28], [-74, 0.05], [-28, 0.12]]:
		g.save()
		g.translate(0, pl[0])
		g.rotate(pl[1])
		_rect(g, "#6a4c2c", -30, -4, 60, 8)
		_rect(g, "#3a2814", -26, -1, 2, 2)
		g.fill_rect(24, -1, 2, 2)
		g.restore()
	g.fill_style = Css.c("#5a2a22")
	g.begin_path()
	g.move_to(-24, -52)
	g.line_to(6, -58)
	g.line_to(8, -32)
	g.line_to(-22, -30)
	g.close_path()
	g.fill()
	_rect(g, "rgba(140,170,190,0.35)", -18, -54, 18, 8)
	g.stroke_style = Css.c("#8a8a80")
	g.line_width = 1
	g.begin_path()
	for k in 9:
		if k == 0:
			g.move_to(-26, -98)
		else:
			g.line_to(-26 + k * 6.5, -98 + sin(k * 1.7) * 3)
	g.stroke()


# ── Hazards ────────────────────────────────────────────────────────

static func d_hazard(g: Canvas2D, h: Dictionary, now: float) -> void:
	var x := float(h["x"])
	if h["type"] == "mine":
		if h["triggered"]:
			return
		var r := Sortie.f(h, "radius", 40.0)
		var blink := sin(now / 220.0) * 0.5 + 0.5
		g.stroke_style = Color(220 / 255.0, 60 / 255.0, 30 / 255.0, 0.18 + blink * 0.22)
		g.line_width = 1.5
		g.set_line_dash([4, 3])
		g.begin_path()
		g.ellipse(x, MGY + 1, r, 6, 0, 0, TAU)
		g.stroke()
		g.set_line_dash([])
		_ellipse(g, "rgba(40,38,34,0.95)", x, MGY - 1, 10, 3.5)
		_ellipse(g, "#2a2620", x, MGY - 2, 6, 2)
		_rect(g, "#1a1814", x - 1.2, MGY - 5, 2.4, 4)
		_circle(g, Color(1, 60 / 255.0, 20 / 255.0, 0.25 + blink * 0.55), x, MGY - 5, 3.5 + blink * 1.2)
		_circle(g, "#ff6620", x, MGY - 5, 1.5)
	elif h["type"] == "acid":
		var w := float(h["w"])
		_ellipse(g, "rgba(80,160,40,0.55)", x, MGY + 2, w / 2, 6)
		g.fill_style = Css.c("rgba(140,220,80,0.4)")
		for bi in 4:
			var bx := x - w / 2 + fmod(bi * 31 + int(now / 120), w)
			var by := MGY + 1 + sin(now / 200.0 + bi) * 1.5
			g.begin_path()
			g.arc(bx, by, 2.2, 0, TAU)
			g.fill()
		g.stroke_style = Css.c("rgba(180,255,80,0.8)")
		g.line_width = 1
		g.begin_path()
		g.ellipse(x, MGY + 2, w / 2, 6, 0, 0, TAU)
		g.stroke()
