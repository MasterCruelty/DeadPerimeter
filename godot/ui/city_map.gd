class_name CityMap
extends Control
## City map of the expedition screen (the places and roads of
## src/ui/CityMap.jsx, MAP_W x MAP_H units): the town painted once per
## size (hills, river, blocks and streets of each district), over it
## the roads that are known, the way to the chosen place, and the places
## with their risk ring and pips, infestation halo, loot bar, visits and
## job marks; "?" for the unexplored. On a narrow screen the map is
## taller than its proportions, so the places keep apart. Labels look
## for a free spot around their place. A click on a known place emits
## picked(index into dests). Drawn once per change, never per frame.

signal picked(i: int)

const ROAD_LINK := 190.0
const INK := Color("#dce8d0")

var city: Dictionary
var dests: Array
var selected: int = -1
var jobs: Array = []
## Pixels per map unit across and down, and the size of the marks.
var _k: Vector2 = Vector2.ONE
## Drawn at least this high.
var least_h: float = 0.0
var _m: float = 1.0
var _hover: int = -1
## Where the names were put by the last drawing.
var labels: Array[Rect2] = []
static var _roads: Array = []
static var _halo: GradientTexture2D


func _init(c: Dictionary, d: Array, sel: int, active_jobs: Array) -> void:
	city = c
	dests = d
	selected = sel
	jobs = active_jobs
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_to_group("dp_hooks")
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_fit)
	mouse_exited.connect(func() -> void: _set_hover(-1))


func _fit() -> void:
	var h := size.x * DCity.MAP_H / float(DCity.MAP_W)
	if size.x < 560.0:
		h = size.x * 0.98
	h = maxf(h, least_h)
	if absf(custom_minimum_size.y - h) > 0.5:
		custom_minimum_size = Vector2(0, h)
	_k = Vector2(size.x / float(DCity.MAP_W), h / float(DCity.MAP_H))
	_m = clampf(size.x / float(DCity.MAP_W), 0.8, 1.4)
	queue_redraw()


func _set_hover(i: int) -> void:
	if i != _hover:
		_hover = i
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if i >= 0 else CURSOR_ARROW
		queue_redraw()


static func roads() -> Array:
	if _roads.is_empty():
		var pts := [{id = "fort", x = DCity.FORT_POS["x"], y = DCity.FORT_POS["y"]}]
		pts.append_array(DCity.LOCATIONS)
		for i in pts.size():
			for j in range(i + 1, pts.size()):
				var d := Vector2(float(pts[i]["x"]) - float(pts[j]["x"]), float(pts[i]["y"]) - float(pts[j]["y"])).length()
				if d <= ROAD_LINK or (i == 0 and d <= 200):
					_roads.append([pts[i], pts[j]])
	return _roads


static func halo() -> GradientTexture2D:
	if _halo == null:
		var g := Gradient.new()
		g.set_color(0, Color(220 / 255.0, 40 / 255.0, 30 / 255.0, 0.55))
		g.set_color(1, Color(220 / 255.0, 40 / 255.0, 30 / 255.0, 0.0))
		_halo = GradientTexture2D.new()
		_halo.gradient = g
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.width = 128
		_halo.height = 128
	return _halo


func _p(x: Variant, y: Variant) -> Vector2:
	return Vector2(float(x), float(y)) * _k


func _dashed_circle(c: Vector2, r: float, col: Color, w: float, dash: float, gap: float) -> void:
	var n := maxi(4, floori(TAU * r / (dash + gap)))
	var step := TAU / n
	var da := step * dash / (dash + gap)
	for i in n:
		draw_arc(c, r, i * step, i * step + da, 6, col, w, true)


# ── The town ───────────────────────────────────────────────────────

const HILLS := [[Vector2(735, 92), 150.0], [Vector2(70, 110), 165.0], [Vector2(300, 60), 95.0]]


static func _river_x(y: float) -> float:
	# The bezier of the river, close enough as a function of y.
	var t := clampf(y / float(DCity.MAP_H), 0.0, 1.0)
	return Vector2(DCity.MAP_W - 40, 0).bezier_interpolate(Vector2(DCity.MAP_W - 120, 120), Vector2(DCity.MAP_W - 10, 220), Vector2(DCity.MAP_W - 90, DCity.MAP_H), t).x


static func _rnd(i: int, j: int, k: int) -> float:
	return fposmod(sin(i * 127.1 + j * 311.7 + k * 74.7) * 43758.5453, 1.0)


static func _hill(p: Vector2) -> float:
	var h := 0.0
	for q: Array in HILLS:
		h = maxf(h, 1.0 - p.distance_to(q[0]) / float(q[1]))
	return h


static func _district(p: Vector2) -> Dictionary:
	for d: Dictionary in DCity.DISTRICTS:
		if Rect2(d["x"], d["y"], d["w"], d["h"]).has_point(p):
			return d
	return {}


## The terrain and the town, in map units; kx, ky stretch it.
static func paint_town(g: VecCanvas, w: float, h: float) -> void:
	var W := float(DCity.MAP_W)
	var H := float(DCity.MAP_H)
	var s := Vector2(w / W, h / H)
	g.fill_style = g.linear_gradient(0, 0, w, h).add_stop(0, Color("#1b2417")).add_stop(0.5, Color("#141b12")).add_stop(1, Color("#0f150e"))
	g.fill_rect(0, 0, w, h)
	# Hills: lit from the north-west, with their contour lines.
	for q: Array in HILLS:
		var c: Vector2 = q[0] * s
		var r: float = float(q[1])
		g.save()
		g.translate(c.x, c.y)
		g.scale(s.x, s.y)
		g.fill_style = g.radial_gradient(-r * 0.25, -r * 0.3, 0.0, 0.0, 0.0, r).add_stop(0, Color(0.62, 0.72, 0.46, 0.30)).add_stop(0.55, Color(0.36, 0.44, 0.27, 0.14)).add_stop(1, Color(0.2, 0.26, 0.16, 0.0))
		g.begin_path()
		g.arc(0, 0, r, 0, TAU)
		g.fill()
		g.fill_style = g.radial_gradient(r * 0.4, r * 0.45, 0.0, r * 0.4, r * 0.45, r * 0.7).add_stop(0, Color(0, 0, 0, 0.30)).add_stop(1, Color(0, 0, 0, 0))
		g.begin_path()
		g.arc(r * 0.4, r * 0.45, r * 0.7, 0, TAU)
		g.fill()
		g.restore()
		g.stroke_style = Color(0.70, 0.78, 0.52, 0.20)
		g.line_width = 0.7
		for l in 5:
			var rr := r * (0.22 + l * 0.17)
			g.begin_path()
			for i in 37:
				var a := i / 36.0 * TAU
				var k := 1.0 + 0.10 * sin(a * 3.0 + l + r) + 0.06 * sin(a * 5.0 - l * 2.0)
				var p := c + Vector2(cos(a), sin(a)) * rr * k * s
				if i == 0:
					g.move_to(p.x, p.y)
				else:
					g.line_to(p.x, p.y)
			g.stroke()
	# Blocks: footprints gathered by shade, one path each.
	var shades: Dictionary = {}
	var cell := Vector2(27, 23)
	var mark := Vector2(maxf(1.0, s.y / s.x), maxf(1.0, s.x / s.y))
	cell *= mark
	for j in ceili(H / cell.y):
		for i in ceili(W / cell.x):
			var o := Vector2(i * cell.x + (6.0 if j % 2 else 0.0), j * cell.y)
			var mid := o + cell / 2.0
			if absf(mid.x - _river_x(mid.y)) < 30.0 or _hill(mid) > 0.5:
				continue
			var d := _district(mid)
			if d.is_empty() and (_rnd(i, j, 1) > 0.62 or mid.x < 130.0):
				continue
			var tint := Color("#222a1e") if d.is_empty() else Color(_rgba(d["tint"]), 1.0).lerp(Color("#262d21"), 0.74)
			var inner := Rect2(o + Vector2(2.4, 2.4) * mark, cell - Vector2(4.8, 4.8) * mark)
			var lot: Array[Rect2] = []
			var f := _rnd(i, j, 2)
			var cut := 0.35 + 0.3 * _rnd(i, j, 3)
			if f < 0.3:
				lot = [Rect2(inner.position, Vector2(inner.size.x * cut - 0.8, inner.size.y)), Rect2(inner.position + Vector2(inner.size.x * cut + 0.8, 0), Vector2(inner.size.x * (1.0 - cut) - 0.8, inner.size.y * 0.6))]
			elif f < 0.6:
				lot = [Rect2(inner.position, Vector2(inner.size.x, inner.size.y * cut - 0.6)), Rect2(inner.position + Vector2(0, inner.size.y * cut + 0.6), Vector2(inner.size.x * 0.55, inner.size.y * (1.0 - cut) - 0.6))]
			elif f < 0.92:
				lot = [inner]
			for n in lot.size():
				var col := tint.lightened(0.05 + 0.10 * _rnd(i, j, 5 + n)) if _rnd(i, j, 8 + n) > 0.22 else tint.darkened(0.35)
				var key := Color(snappedf(col.r, 0.03), snappedf(col.g, 0.03), snappedf(col.b, 0.03))
				if not shades.has(key):
					shades[key] = []
				(shades[key] as Array).append(lot[n])
	g.fill_style = Color(0, 0, 0, 0.45)
	g.begin_path()
	for col: Color in shades:
		for r: Rect2 in shades[col]:
			g.rect((r.position.x + 1.4) * s.x, (r.position.y + 1.6) * s.y, r.size.x * s.x, r.size.y * s.y)
	g.fill()
	for col: Color in shades:
		g.fill_style = col
		g.begin_path()
		for r: Rect2 in shades[col]:
			g.rect(r.position.x * s.x, r.position.y * s.y, r.size.x * s.x, r.size.y * s.y)
		g.fill()
	# Districts: a wash of their colour and a survey line around.
	for d: Dictionary in DCity.DISTRICTS:
		var t := _rgba(d["tint"])
		g.fill_style = Color(t, 0.10)
		g.fill_rect(d["x"] * s.x, d["y"] * s.y, d["w"] * s.x, d["h"] * s.y)
	# River: bank, water, the light on it.
	for q: Array in [[27.0, Color("#0b110c"), 0.0], [22.0, Color("#1d3a48"), 0.0], [13.0, Color("#28505f"), -1.5], [2.0, Color(0.62, 0.82, 0.88, 0.28), -5.0]]:
		g.stroke_style = q[1]
		g.line_width = float(q[0]) * s.x
		g.begin_path()
		for i in 25:
			var y := i / 24.0 * H
			var x := (_river_x(y) + float(q[2])) * s.x
			if i == 0:
				g.move_to(x, y * s.y - 4.0)
			else:
				g.line_to(x, y * s.y + (4.0 if i == 24 else 0.0))
		g.stroke()
	# Avenues between the places, the town's own network, worn.
	for q: Array in [[5.2, Color(0.03, 0.045, 0.03, 0.9)], [2.6, Color("#2a3026")]]:
		g.stroke_style = q[1]
		g.line_width = float(q[0]) * maxf(0.7, s.x)
		g.line_cap = "round"
		g.begin_path()
		for rd: Array in roads():
			g.move_to(float(rd[0]["x"]) * s.x, float(rd[0]["y"]) * s.y)
			g.line_to(float(rd[1]["x"]) * s.x, float(rd[1]["y"]) * s.y)
		g.stroke()
	# The map's grid, and the dark of its edges.
	g.stroke_style = Color(0.62, 0.86, 0.45, 0.07)
	g.line_width = 0.6
	g.begin_path()
	var x := 86.0
	while x < W:
		g.move_to(x * s.x, 0)
		g.line_to(x * s.x, h)
		x += 86.0
	var y := 84.0
	while y < H:
		g.move_to(0, y * s.y)
		g.line_to(w, y * s.y)
		y += 84.0
	g.stroke()
	g.fill_style = g.radial_gradient(w * 0.5, h * 0.5, minf(w, h) * 0.45, w * 0.5, h * 0.5, maxf(w, h) * 0.62).add_stop(0, Color(0, 0, 0, 0)).add_stop(1, Color(0, 0, 0, 0.5))
	g.fill_rect(0, 0, w, h)


# ── The marks ──────────────────────────────────────────────────────

func _known(id: String) -> bool:
	return id == "fort" or (city["locs"] as Dictionary).get(id, {}).get("discovered", false)


## The way to the chosen place along known roads ([] when there is none).
func _way(to: String) -> Array[Vector2]:
	var at := {fort = Vector2(DCity.FORT_POS["x"], DCity.FORT_POS["y"])}
	for l: Dictionary in DCity.LOCATIONS:
		at[l["id"]] = Vector2(l["x"], l["y"])
	var dist := {fort = 0.0}
	var from := {}
	var open := ["fort"]
	while not open.is_empty():
		open.sort_custom(func(a: String, b: String) -> bool: return dist[a] < dist[b])
		var n: String = open.pop_front()
		if n == to:
			break
		for rd: Array in roads():
			var a: String = rd[0]["id"]
			var b: String = rd[1]["id"]
			if a != n and b != n:
				continue
			var o := b if a == n else a
			if not _known(o):
				continue
			var d: float = dist[n] + (at[n] as Vector2).distance_to(at[o])
			if d < float(dist.get(o, INF)):
				dist[o] = d
				from[o] = n
				open.append(o)
	var out: Array[Vector2] = []
	if not from.has(to):
		return out
	var c := to
	while c != "fort":
		out.push_front(at[c])
		c = from[c]
	out.push_front(at["fort"])
	return out


## Lines of a name: one, or two on a narrow map.
func _lines(s: String) -> Array[String]:
	var cut := -1
	if size.x < 560.0 and s.length() > 10:
		for i in s.length():
			if s[i] == " " and (cut < 0 or absi(i * 2 - s.length()) < absi(cut * 2 - s.length())):
				cut = i
	if cut < 0:
		return [s]
	return [s.left(cut), s.substr(cut + 1)]


func _draw() -> void:
	if _k.x <= 0.0 or size.x < 10:
		return
	var m := _m
	var town := SpriteCache.frame("citymap|%dx%d" % [roundi(size.x), roundi(size.y)], Rect2(Vector2.ZERO, size), func(g: VecCanvas) -> void: paint_town(g, size.x, size.y), 1.0)
	draw_texture_rect(town.tex, Rect2(Vector2.ZERO, size), false)
	var locs: Dictionary = city["locs"]
	for rd: Array in roads():
		var a := _p(rd[0]["x"], rd[0]["y"])
		var b := _p(rd[1]["x"], rd[1]["y"])
		if _known(rd[0]["id"]) and _known(rd[1]["id"]):
			draw_line(a, b, Color("#a89f78"), 2.0 * m, true)
		else:
			draw_dashed_line(a, b, Color(0.66, 0.64, 0.5, 0.30), 1.2, 4.0, true)
	if selected >= 0 and selected < dests.size():
		var way := _way(dests[selected]["locId"])
		for i in range(1, way.size()):
			var a := way[i - 1] * _k
			var b := way[i] * _k
			draw_line(a, b, Color(0.05, 0.07, 0.03, 0.9), 6.0 * m, true)
			draw_dashed_line(a, b, Color("#ffe27a"), 3.0 * m, 7.0 * m, true)

	labels.clear()
	# Everything a label must keep off, and the marks themselves.
	var taken: Array[Rect2] = []
	var fp := _p(DCity.FORT_POS["x"], DCity.FORT_POS["y"])
	taken.append(Rect2(fp - Vector2(17, 14) * m, Vector2(34, 28) * m))
	var by_id := {}
	for i in dests.size():
		by_id[dests[i]["locId"]] = i
	for l: Dictionary in DCity.LOCATIONS:
		var r := (16.0 if _known(l["id"]) else 9.0) * m
		taken.append(Rect2(_p(l["x"], l["y"]) - Vector2(r, r), Vector2(r, r) * 2.0))
	_names(taken)
	for l: Dictionary in DCity.LOCATIONS:
		var p := _p(l["x"], l["y"])
		var st: Dictionary = locs.get(l["id"], {})
		if not _known(l["id"]):
			draw_circle(p, 9 * m, Color("#141a12"), true, -1, true)
			_dashed_circle(p, 9 * m, Color(0.72, 0.8, 0.66, 0.6), 1.0, 2, 2)
			draw_string(Style.bold(), p + Vector2(-10, 4 * m), "?", HORIZONTAL_ALIGNMENT_CENTER, 20, roundi(11 * m), Color("#aab89c"))
			continue
		_place(l, st, p, by_id.get(l["id"], -1), m)
	# Fort Omega: walls and corner towers.
	draw_rect(Rect2(fp - Vector2(15, 11) * m, Vector2(30, 22) * m), Color("#1c3012"))
	draw_rect(Rect2(fp - Vector2(15, 11) * m, Vector2(30, 22) * m), C.acc, false, 2.0 * m)
	for q: Vector2 in [Vector2(-15, -11), Vector2(15, -11), Vector2(-15, 11), Vector2(15, 11)]:
		draw_rect(Rect2(fp + (q - Vector2(3.5, 3.5)) * m, Vector2(7, 7) * m), Color("#a6e070"))
		draw_rect(Rect2(fp + (q - Vector2(1.8, 1.8)) * m, Vector2(3.6, 3.6) * m), Color("#1c3012"))
	draw_string(Style.bold(), fp + Vector2(-15 * m, 5 * m), "★", HORIZONTAL_ALIGNMENT_CENTER, 30 * m, roundi(13 * m), CUI.GOLD)
	_label(fp, 16 * m, "FORT OMEGA", Color("#b4ec80"), true, taken)
	for l: Dictionary in DCity.LOCATIONS:
		if _known(l["id"]):
			var i: int = by_id.get(l["id"], -1)
			var on := i >= 0 and (i == selected or i == _hover)
			_label(_p(l["x"], l["y"]), 17 * m, I18n.t(l["name"]), Color.WHITE if on else INK, i == selected, taken)
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color("#3d6030"), false, 1.0)


## District names, in the corner of the district that is free.
func _names(taken: Array[Rect2]) -> void:
	var fs := 10 if size.x >= 560.0 else 9
	var f := Style.font(true, 0.16, fs)
	for d: Dictionary in DCity.DISTRICTS:
		var r := Rect2(_p(d["x"], d["y"]), _p(d["w"], d["h"]))
		var c := Color(_rgba(d["tint"]), 1.0).lerp(Color.WHITE, 0.35)
		for e: Array in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [Vector2(r.position.x, r.end.y), 1, -1], [r.end, -1, -1]]:
			var o: Vector2 = e[0]
			draw_line(o, o + Vector2(12.0 * float(e[1]), 0), Color(c, 0.7), 1.0)
			draw_line(o, o + Vector2(0, 12.0 * float(e[2])), Color(c, 0.7), 1.0)
		var text := I18n.t(d["name"])
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var h := fs + 3.0
		for o: Vector2 in [Vector2(r.position.x + 6, r.position.y + 4), Vector2(r.end.x - w - 6, r.position.y + 4), Vector2(r.position.x + 6, r.end.y - h - 4), Vector2(r.end.x - w - 6, r.end.y - h - 4), Vector2(r.get_center().x - w / 2.0, r.position.y - h - 2)]:
			var box := Rect2(o, Vector2(w, h))
			if box.end.x > size.x - 2 or taken.any(func(t: Rect2) -> bool: return t.intersects(box)):
				continue
			taken.append(box)
			draw_string_outline(f, o + Vector2(0, fs), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.05, 0.07, 0.045, 0.85))
			draw_string(f, o + Vector2(0, fs), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
			break


func _place(l: Dictionary, st: Dictionary, p: Vector2, i: int, m: float) -> void:
	var infest := float(st["infest"])
	var risk := DCity.risk_of(infest)
	var rc := Color(DCity.RISK_COLOR[risk])
	var on := i >= 0 and selected == i
	var hr := (16 + infest * 24) * m
	draw_texture_rect(halo(), Rect2(p - Vector2(hr, hr), Vector2(hr, hr) * 2), false, Color(1, 1, 1, 0.4 + infest * 0.55))
	if on:
		draw_circle(p, 19 * m, Color(1.0, 0.89, 0.48, 0.20), true, -1, true)
		_dashed_circle(p, 19 * m, Color("#ffe27a"), 1.8 * m, 5 * m, 3 * m)
	elif i >= 0 and i == _hover:
		draw_circle(p, 17.5 * m, Color(1, 1, 1, 0.75), false, 1.4 * m, true)
	draw_circle(p, 14.5 * m, Color(0, 0, 0, 0.55), true, -1, true)
	draw_circle(p, 13 * m, Color("#18210f"), true, -1, true)
	draw_circle(p, 13 * m, rc, false, 2.4 * m, true)
	var isz := 16 * m
	var tex := Icons.texture(Icons.id_of(l["icon"]), Vector2i(ceili(isz), ceili(isz)))
	if tex != null:
		draw_texture_rect(tex, Rect2(p - Vector2(isz, isz) / 2, Vector2(isz, isz)), false)
	# Risk again as pips on the ring: one, two, three.
	var n: int = {LOW = 1, MED = 2, HIGH = 3}.get(risk, 1)
	for q in n:
		var a := -PI / 2.0 + (q - (n - 1) / 2.0) * 0.42
		var c := p + Vector2(cos(a), sin(a)) * 13.5 * m
		draw_circle(c, 2.5 * m, Color("#0c120a"), true, -1, true)
		draw_circle(c, 1.7 * m, rc.lightened(0.45), true, -1, true)
	var bar := Rect2(p + Vector2(-12, 14.5) * m, Vector2(24, 4) * m)
	draw_rect(bar.grow(1.0), Color("#0a0e08"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(st["loot"]), bar.size.y)), Color("#88ddff"))
	if int(st.get("visits", 0)) > 0:
		draw_circle(p + Vector2(12, -10) * m, 5.5 * m, Color("#12240e"), true, -1, true)
		draw_string(Style.bold(), p + Vector2(7, -6.8) * m, "✓", HORIZONTAL_ALIGNMENT_CENTER, 10 * m, roundi(9 * m), Color("#a0f0a0"))
	for j: Dictionary in jobs:
		if j.get("loc") == l["id"]:
			var c := p + Vector2(-12, -11) * m
			draw_circle(c, 7 * m, CUI.GOLD, true, -1, true)
			draw_circle(c, 7 * m, Color("#3a2a08"), false, 1.5 * m, true)
			draw_string(Style.bold(), c + Vector2(-5 * m, 3.8 * m), "!", HORIZONTAL_ALIGNMENT_CENTER, 10 * m, roundi(11 * m), Color("#2a1a00"))
			break


## A name on a dark tab, in the first free spot around `p` (the least
## crowded one when none is free).
func _label(p: Vector2, r: float, text: String, col: Color, bold: bool, taken: Array[Rect2]) -> void:
	var fs := 10
	var f := Style.font(bold)
	var lines := _lines(text)
	var w := 0.0
	for s in lines:
		w = maxf(w, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var box := Vector2(w + 8, lines.size() * (fs + 1) + 4)
	var low := r + 4.0 * _m
	var best := Rect2()
	var cost := INF
	for o: Vector2 in [Vector2(-box.x / 2, low), Vector2(-box.x / 2, -r - box.y - 1), Vector2(r + 2, -box.y / 2), Vector2(-r - box.x - 2, -box.y / 2),
			Vector2(-box.x * 0.2, low), Vector2(-box.x * 0.8, low), Vector2(-box.x * 0.2, -r - box.y - 1), Vector2(-box.x * 0.8, -r - box.y - 1),
			Vector2(r * 0.8, low * 0.7), Vector2(-box.x - r * 0.8, low * 0.7), Vector2(r * 0.8, -r - box.y * 0.6), Vector2(-box.x - r * 0.8, -r - box.y * 0.6)]:
		var q := Rect2((p + o).round(), box)
		q.position.x = clampf(q.position.x, 2.0, size.x - box.x - 2.0)
		if q.position.y < 2.0 or q.end.y > size.y - 2.0:
			continue
		var c := 0.0
		for t in taken:
			c += t.intersection(q).get_area()
		if c < cost:
			cost = c
			best = q
		if c <= 0.0:
			break
	if cost == INF:
		return
	taken.append(best)
	labels.append(best)
	draw_rect(best, Color(0.035, 0.05, 0.03, 0.86))
	draw_rect(Rect2(best.position, Vector2(2, best.size.y)), Color(col, 0.7))
	for i in lines.size():
		draw_string(f, best.position + Vector2(4, fs + 0.5 + i * (fs + 1)), lines[i], HORIZONTAL_ALIGNMENT_CENTER, best.size.x - 8, fs, col)


static func _rgba(css: String) -> Color:
	var inner := css.substr(css.find("(") + 1).trim_suffix(")")
	var p := inner.split(",")
	return Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]) if p.size() > 3 else 1.0)


var _press_at := Vector2.INF


## The place under a point of this control, or -1; a fingertip's reach.
func place_at(at: Vector2) -> int:
	var best := -1
	var bd := maxf(18.0 * _m, 20.0)
	for i in dests.size():
		var d := at.distance_to(place_pos(dests[i]["locId"]))
		if d < bd:
			bd = d
			best = i
	return best


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_set_hover(place_at((e as InputEventMouseMotion).position))
	# Picked on release: a finger dragged over the map scrolls the page.
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_press_at = mb.global_position
	if mb != null and not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.global_position.distance_to(_press_at) < 8:
		var best := place_at(mb.position)
		if best >= 0:
			picked.emit(best)
			accept_event()


## Centre of a place in this control's coordinates (tests, web hooks).
func place_pos(loc_id: String) -> Vector2:
	var l := DCity.location(loc_id)
	return _p(l["x"], l["y"])


## Web test hooks: "Place_<id>" for every place that can be picked.
func hook_points() -> Dictionary:
	var out := {}
	for d: Dictionary in dests:
		out["Place_" + str(d["locId"])] = place_pos(d["locId"])
	return out
