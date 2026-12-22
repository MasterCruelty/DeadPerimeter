class_name CityMap
extends Control
## City map of the expedition screen (port of src/ui/CityMap.jsx, an
## SVG of MAP_W x MAP_H scaled to the panel width): districts, roads,
## Fort Omega, the places with their risk ring, infestation halo, loot
## bar, visits and job markers; "?" for the unexplored. A click on a
## known place emits picked(index into dests). Drawn once per change
## (the engine keeps the draw list), never per frame.

signal picked(i: int)

const ROAD_LINK := 190.0

var city: Dictionary
var dests: Array
var selected: int = -1
var jobs: Array = []
var _k: float = 1.0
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


func _fit() -> void:
	var h := size.x * DCity.MAP_H / float(DCity.MAP_W)
	if absf(custom_minimum_size.y - h) > 0.5:
		custom_minimum_size = Vector2(0, h)
	_k = size.x / float(DCity.MAP_W)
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


func _text(pos: Vector2, s: String, sz: float, col: Color, bold: bool = false, align: int = 0, spacing: float = 0.0) -> void:
	var f := Style.font(bold, spacing / maxf(1.0, sz), roundi(sz * _k))
	var fs := maxi(6, roundi(sz * _k))
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := pos.x - (w / 2.0 if align == 0 else 0.0)
	draw_string(f, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _dashed_circle(c: Vector2, r: float, col: Color, w: float, dash: float, gap: float) -> void:
	var circ := TAU * r
	var n := maxi(4, floori(circ / (dash + gap)))
	var step := TAU / n
	var da := step * dash / (dash + gap)
	for i in n:
		draw_arc(c, r, i * step, i * step + da, 6, col, w, true)


func _draw() -> void:
	if _k <= 0.0 or size.x < 10:
		return
	var W := float(DCity.MAP_W)
	var H := float(DCity.MAP_H)
	draw_rect(Rect2(Vector2.ZERO, _p(W, H)), Color("#0b0f0a"))
	# Grid
	var gc := Color(114 / 255.0, 188 / 255.0, 64 / 255.0, 0.06)
	var x := 20.0
	while x < W:
		draw_line(_p(x, 0), _p(x, H), gc, 1.0)
		x += 20
	var y := 20.0
	while y < H:
		draw_line(_p(0, y), _p(W, y), gc, 1.0)
		y += 20
	# River
	var river := PackedVector2Array()
	var a := Vector2(W - 40, 0)
	var c1 := Vector2(W - 120, 120)
	var c2 := Vector2(W - 10, 220)
	var b := Vector2(W - 90, H)
	for i in 41:
		var t := i / 40.0
		river.append(a.bezier_interpolate(c1, c2, b, t) * _k)
	draw_polyline(river, Color(60 / 255.0, 110 / 255.0, 150 / 255.0, 0.35), 18 * _k, true)
	# Districts
	for d: Dictionary in DCity.DISTRICTS:
		var r := Rect2(_p(d["x"], d["y"]), _p(d["w"], d["h"]))
		var sb := StyleBoxFlat.new()
		sb.bg_color = _rgba(d["tint"])
		sb.set_corner_radius_all(roundi(6 * _k))
		draw_style_box(sb, r)
		var bc := Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.12)
		for e: Array in [[r.position, r.position + Vector2(r.size.x, 0)], [r.position + Vector2(0, r.size.y), r.end], [r.position, r.position + Vector2(0, r.size.y)], [r.position + Vector2(r.size.x, 0), r.end]]:
			draw_dashed_line(e[0], e[1], bc, 1.0, 4 * _k, true)
		_text(_p(float(d["x"]) + 8, float(d["y"]) + 14), I18n.t(d["name"]), 10, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.4), false, -1, 2)
	# Roads
	var locs: Dictionary = city["locs"]
	for rd: Array in roads():
		var p0: Dictionary = rd[0]
		var p1: Dictionary = rd[1]
		var known: bool = (p0["id"] == "fort" or locs.get(p0["id"], {}).get("discovered", false)) and (p1["id"] == "fort" or locs.get(p1["id"], {}).get("discovered", false))
		if known:
			draw_line(_p(p0["x"], p0["y"]), _p(p1["x"], p1["y"]), Color(160 / 255.0, 150 / 255.0, 120 / 255.0, 0.35), 3 * _k, true)
		else:
			draw_dashed_line(_p(p0["x"], p0["y"]), _p(p1["x"], p1["y"]), Color(160 / 255.0, 150 / 255.0, 120 / 255.0, 0.1), 2 * _k, 4 * _k, true)
	# Fort Omega
	var fp := Vector2(float(DCity.FORT_POS["x"]), float(DCity.FORT_POS["y"]))
	draw_rect(Rect2(_p(fp.x - 16, fp.y - 12), _p(32, 24)), Color("#1a2a12"))
	draw_rect(Rect2(_p(fp.x - 16, fp.y - 12), _p(32, 24)), C.acc, false, 2 * _k)
	_text(_p(fp.x, fp.y + 5), "★", 13, Color("#ffd54a"))
	_text(_p(fp.x, fp.y + 26), "FORT OMEGA", 9, C.acc, true)
	var by_id := {}
	for i in dests.size():
		by_id[dests[i]["locId"]] = i
	for l: Dictionary in DCity.LOCATIONS:
		var st: Dictionary = locs.get(l["id"], {})
		var lp := Vector2(float(l["x"]), float(l["y"]))
		if st.is_empty() or not st.get("discovered", false):
			draw_circle(_p(lp.x, lp.y), 10 * _k, Color("#141612"), true, -1, true)
			_dashed_circle(_p(lp.x, lp.y), 10 * _k, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.25), 1.0, 2 * _k, 2 * _k)
			_text(_p(lp.x, lp.y + 4), "?", 11, Color(184 / 255.0, 204 / 255.0, 170 / 255.0, 0.4))
			continue
		var i: int = by_id.get(l["id"], -1)
		var infest := float(st["infest"])
		var risk := DCity.risk_of(infest)
		var is_sel := i >= 0 and selected == i
		var hr := (14 + infest * 22) * _k
		draw_texture_rect(halo(), Rect2(_p(lp.x, lp.y) - Vector2(hr, hr), Vector2(hr, hr) * 2), false, Color(1, 1, 1, 0.35 + infest * 0.5))
		if is_sel:
			_dashed_circle(_p(lp.x, lp.y), 19 * _k, Color.WHITE, 1.5 * _k, 4 * _k, 3 * _k)
		draw_circle(_p(lp.x, lp.y), 13 * _k, Color("#10140e"), true, -1, true)
		draw_circle(_p(lp.x, lp.y), 13 * _k, Color(DCity.RISK_COLOR[risk]), false, (3 if is_sel else 2) * _k, true)
		var isz := 15 * _k
		var tex := Icons.texture(Icons.id_of(l["icon"]), Vector2i(ceili(isz), ceili(isz)))
		if tex != null:
			draw_texture_rect(tex, Rect2(_p(lp.x, lp.y) - Vector2(isz, isz) / 2, Vector2(isz, isz)), false)
		draw_rect(Rect2(_p(lp.x - 13, lp.y + 16), _p(26, 3)), Color("#141612"))
		draw_rect(Rect2(_p(lp.x - 13, lp.y + 16), _p(26 * float(st["loot"]), 3)), Color("#88ddff"))
		_text(_p(lp.x, lp.y + 30), I18n.t(l["name"]), 9, Color.WHITE if is_sel else Color(220 / 255.0, 230 / 255.0, 210 / 255.0, 0.8))
		if int(st.get("visits", 0)) > 0:
			_text(_p(lp.x + 14, lp.y - 9), "✓", 9, Color("#88ee99"), false, -1)
		for j: Dictionary in jobs:
			if j.get("loc") == l["id"]:
				draw_circle(_p(lp.x - 14, lp.y - 12), 7 * _k, Color("#ffd54a"), true, -1, true)
				draw_circle(_p(lp.x - 14, lp.y - 12), 7 * _k, Color("#3a2a08"), false, 1.5 * _k, true)
				_text(_p(lp.x - 14, lp.y - 8.5), "!", 10, Color("#2a1a00"), true)
				break


static func _rgba(css: String) -> Color:
	var inner := css.substr(css.find("(") + 1).trim_suffix(")")
	var p := inner.split(",")
	return Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]) if p.size() > 3 else 1.0)


var _press_at := Vector2.INF


func _gui_input(e: InputEvent) -> void:
	# Picked on release: a finger dragged over the map scrolls the page.
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_press_at = mb.global_position
	if mb != null and not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.global_position.distance_to(_press_at) < 8:
		var m := (e as InputEventMouseButton).position / _k
		var best := -1
		var bd := maxf(18.0, 20.0 / _k)   # a fingertip on a small map
		for i in dests.size():
			var l := DCity.location(dests[i]["locId"])
			var d := m.distance_to(Vector2(float(l["x"]), float(l["y"])))
			if d < bd:
				bd = d
				best = i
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
