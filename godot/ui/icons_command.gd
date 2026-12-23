class_name IconsCommand
## Icons for the emoji of the command center, the expedition screen and
## the end screens: headers, resources, the fort's survivors, the city
## map's places, perks, skills, recipes, conditions and objectives.
## Painted in a 16 x 16 box like ui/icons.gd, which looks them up here.

const EMOJI := {
	"🗺": "map", "🏠": "house", "🛰": "satellite", "🏴": "flag", "🚚": "truck", "🥫": "can",
	"👥": "people", "🧱": "bricks", "🔨": "hammer", "🧪": "flask", "🛏": "bed", "🏚": "derelict",
	"🏗": "crane", "🎖": "medal", "📖": "book", "📋": "clipboard", "🚁": "heli", "🏰": "castle",
	"💀": "skull", "🏆": "trophy", "🥈": "silver", "🥉": "bronze", "📡": "dish", "🙋": "hand",
	"📍": "pin", "👤": "bust", "🎮": "pad", "⏱": "watch", "⏳": "hourglass", "⛽": "fuel",
	"🏏": "bat", "🔴": "red", "🗡": "dagger", "🦺": "vest", "🦿": "leg", "🪓": "axe", "🫁": "lungs",
	"🆘": "sos", "🌙": "crescent", "🔒": "lock", "🧺": "basket", "🪺": "nest", "🏥": "hospital",
	"💉": "syringe", "🛣": "road", "🌆": "dusk", "🍔": "burger", "🏢": "office", "🏪": "store",
	"🏫": "school", "🏭": "factory", "🚓": "patrol", "🚔": "cruiser", "🛍": "bags", "🛒": "cart",
	"🩺": "stetho", "💣": "bomb", "🪖": "helmet",
}

## Symbols outside the emoji planes that the fonts lack (drawn as icons).
const EXTRA := [0x23F1, 0x23F3, 0x26FD]


static func painter(id: String) -> Callable:
	if not EMOJI.values().has(id):
		return Callable()
	return Callable(IconsCommand, "_" + id)


# ── Helpers ────────────────────────────────────────────────────────

static func _s(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)


static func _poly(T: VecCanvas, pts: PackedVector2Array, style: Variant) -> void:
	T.fill_style = style
	T.begin_path()
	T.move_to(pts[0].x, pts[0].y)
	for i in range(1, pts.size()):
		T.line_to(pts[i].x, pts[i].y)
	T.close_path()
	T.fill()


static func _line(T: VecCanvas, pts: PackedVector2Array, col: Variant, lw: float, cap: String = "round") -> void:
	T.stroke_style = col
	T.line_width = lw
	T.line_cap = cap
	T.line_join = "round"
	T.begin_path()
	T.move_to(pts[0].x, pts[0].y)
	for i in range(1, pts.size()):
		T.line_to(pts[i].x, pts[i].y)
	T.stroke()


static func _circ(T: VecCanvas, x: float, y: float, r: float, style: Variant) -> void:
	T.fill_style = style
	T.begin_path()
	T.arc(x, y, r, 0, TAU)
	T.fill()


static func _ring(T: VecCanvas, x: float, y: float, r: float, col: Variant, lw: float) -> void:
	T.stroke_style = col
	T.line_width = lw
	T.begin_path()
	T.arc(x, y, r, 0, TAU)
	T.stroke()


static func _rr(T: VecCanvas, x: float, y: float, w: float, h: float, r: float, style: Variant) -> void:
	T.fill_style = style
	T.begin_path()
	T.move_to(x + r, y)
	T.line_to(x + w - r, y)
	T.quad_to(x + w, y, x + w, y + r)
	T.line_to(x + w, y + h - r)
	T.quad_to(x + w, y + h, x + w - r, y + h)
	T.line_to(x + r, y + h)
	T.quad_to(x, y + h, x, y + h - r)
	T.line_to(x, y + r)
	T.quad_to(x, y, x + r, y)
	T.close_path()
	T.fill()


static func _v(x0: float, y0: float, x1: float, y1: float, c0: String, c1: String, T: VecCanvas) -> VecCanvas.Grad:
	return T.linear_gradient(x0, y0, x1, y1).add_stop(0, Color(c0)).add_stop(1, Color(c1))


static func P(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, a.size(), 2):
		out.append(Vector2(a[i], a[i + 1]))
	return out


## A small building: body, roof line, a grid of windows.
static func _building(T: VecCanvas, x: float, y: float, w: float, h: float, body: String, win: String, cols: int, rows: int) -> void:
	T.fill_style = _v(x, y, x + w, y + h, body, "#2a2e34", T)
	T.fill_rect(x, y, w, h)
	T.fill_style = Color(win)
	var cw := w / cols
	var rh := (h - 2) / rows
	for c in cols:
		for r in rows:
			T.fill_rect(x + c * cw + cw * 0.25, y + 1.5 + r * rh, cw * 0.5, rh * 0.5)


# ── Command center ─────────────────────────────────────────────────

static func _map(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([1, 3, 5.5, 1.5, 10.5, 3, 15, 1.5, 15, 13, 10.5, 14.5, 5.5, 13, 1, 14.5]), _v(0, 0, 16, 16, "#e8dcae", "#bda86a", T))
	_poly(T, P([5.5, 1.5, 10.5, 3, 10.5, 14.5, 5.5, 13]), Color(0, 0, 0, 0.14))
	_line(T, P([2.5, 10, 5, 7, 8, 9, 11, 5, 13.5, 6]), Color("#c04030"), 0.9)
	_circ(T, 11, 5, 1.3, Color("#d83a2a"))
	_line(T, P([3, 4, 4.5, 5.5]), Color("#4a8a40"), 0.8)


static func _house(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([1, 8, 8, 1.5, 15, 8, 13.5, 8, 8, 3.2, 2.5, 8]), Color("#c84a32"))
	_poly(T, P([3, 8, 8, 3.4, 13, 8, 13, 14.5, 3, 14.5]), _v(0, 4, 0, 15, "#e8d8b8", "#b8a480", T))
	T.fill_style = Color("#6a4424")
	T.fill_rect(7, 10, 2.6, 4.5)
	T.fill_style = Color("#88c0e8")
	T.fill_rect(4.4, 9, 2, 2)
	T.fill_rect(10.4, 9, 1.8, 2)
	T.fill_style = Color("#6a6a6a")
	T.fill_rect(11, 2.5, 1.6, 3.5)


static func _satellite(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(-0.78)
	for sx: float in [-6.8, 2.6]:
		T.fill_style = _v(sx, -2.5, sx + 4.2, 2.5, "#3a6ac8", "#1a3a7a", T)
		T.fill_rect(sx, -2.6, 4.2, 5.2)
		T.fill_style = Color(1, 1, 1, 0.25)
		for i in 3:
			T.fill_rect(sx + 0.2 + i * 1.4, -2.6, 0.25, 5.2)
	T.fill_style = Color("#9aa4ae")
	T.fill_rect(-2.6, -0.4, 5.2, 0.8)
	_rr(T, -1.8, -2.2, 3.6, 4.4, 0.8, _v(0, -2, 0, 2, "#e8eaec", "#9aa0a8", T))
	T.restore()
	_circ(T, 12.5, 3.5, 1.0, Color("#e8c040"))


static func _flag(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = _v(0, 0, 16, 0, "#8a8e92", "#5a5e62", T)
	T.fill_rect(2.4, 1.2, 1.4, 14)
	T.fill_style = _v(0, 2, 0, 10, "#5e5644", "#322c20", T)
	T.begin_path()
	T.move_to(3.8, 2)
	T.bezier_to(7, 0.6, 9, 3.6, 14.6, 2.2)
	T.line_to(14.6, 9.2)
	T.bezier_to(9, 10.6, 7, 7.6, 3.8, 9)
	T.close_path()
	T.fill()
	_circ(T, 9.2, 5.6, 2.1, Color("#e0b860"))
	_circ(T, 9.2, 5.6, 1.0, Color("#3a3224"))


static func _truck(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_rr(T, 0.8, 4, 9.4, 7.4, 0.6, _v(0, 4, 0, 11, "#4a7aa8", "#2a4a70", T))
	_poly(T, P([10.6, 6, 13.4, 6, 15.4, 8.6, 15.4, 11.4, 10.6, 11.4]), _v(0, 6, 0, 11, "#d84a3a", "#982a22", T))
	_poly(T, P([11.4, 6.8, 13, 6.8, 14.4, 8.8, 11.4, 8.8]), Color("#a8d8f0"))
	for x: float in [3.6, 12.6]:
		_circ(T, x, 12, 1.9, Color("#1a1a1a"))
		_circ(T, x, 12, 0.8, Color("#8a8a8a"))


static func _can(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = _v(3, 0, 13, 0, "#9aa2aa", "#5a6068", T)
	T.fill_rect(3, 3.4, 10, 10.4)
	T.fill_style = _v(3, 0, 13, 0, "#e86a3a", "#a83a1a", T)
	T.fill_rect(3, 5.6, 10, 6)
	T.fill_style = Color("#f8e8c0")
	T.begin_path()
	T.ellipse(8, 8.6, 2.6, 1.6, 0, 0, TAU)
	T.fill()
	T.fill_style = Color("#c8d0d6")
	T.begin_path()
	T.ellipse(8, 3.4, 5, 1.5, 0, 0, TAU)
	T.fill()
	T.fill_style = Color("#5a6068")
	T.begin_path()
	T.ellipse(8, 13.8, 5, 1.2, 0, 0, PI)
	T.fill()


static func _people(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	for p: Array in [[10.6, "#4a6a8a", "#3a5470"], [5.4, "#5a7aa0", "#46658a"]]:
		var x: float = p[0]
		_circ(T, x, 5, 2.6, Color(p[1]))
		T.fill_style = Color(p[2])
		T.begin_path()
		T.move_to(x - 4.6, 15)
		T.quad_to(x - 4.6, 8.6, x, 8.6)
		T.quad_to(x + 4.6, 8.6, x + 4.6, 15)
		T.close_path()
		T.fill()


static func _bricks(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#d8ccb8")
	T.fill_rect(0.5, 2, 15, 12.6)
	for r in 4:
		var off := 0.0 if r % 2 == 0 else -3.5
		for c in 3:
			var x := 0.8 + off + c * 7.2
			var x0 := maxf(0.8, x)
			var x1 := minf(15.2, x + 6.6)
			if x1 - x0 > 0.5:
				T.fill_style = _v(0, 0, 0, 3, "#c8583a", "#943a22", T)
				T.fill_rect(x0, 2.3 + r * 3.1, x1 - x0, 2.6)


static func _hammer(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(0.75)
	T.fill_style = _v(-1, 0, 1, 0, "#b8844a", "#7a5226", T)
	T.fill_rect(-0.9, -2.5, 1.8, 10)
	_rr(T, -4.6, -6, 9.2, 3.6, 0.6, _v(0, -6, 0, -2.4, "#c8d0d8", "#6a7078", T))
	T.restore()


static func _flask(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(0.35)
	T.fill_style = Color(0.85, 0.9, 0.95, 0.55)
	T.fill_rect(-1.8, -7, 3.6, 11)
	T.fill_style = _v(0, -1, 0, 4, "#b070f0", "#6a2ac0", T)
	T.fill_rect(-1.8, -1, 3.6, 5)
	T.begin_path()
	T.arc(0, 4, 1.8, 0, PI)
	T.fill()
	T.fill_style = Color("#c8b090")
	T.fill_rect(-2.3, -7.6, 4.6, 1.4)
	T.fill_style = Color(1, 1, 1, 0.6)
	T.fill_rect(-1.1, -5.5, 0.6, 8)
	T.restore()


static func _bed(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#6a4424")
	T.fill_rect(0.8, 4, 1.6, 10)
	T.fill_rect(13.6, 8, 1.6, 6)
	_rr(T, 2.4, 8.2, 11.4, 3.4, 0.6, _v(0, 8, 0, 12, "#5a8ac8", "#2a5a98", T))
	_rr(T, 2.8, 6.4, 3.6, 2.2, 0.9, Color("#f0ece4"))
	T.fill_style = Color("#4a2e18")
	T.fill_rect(0.8, 11.6, 14.4, 1.2)


static func _derelict(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([1.5, 7.5, 7, 2.2, 9.6, 4.8, 8.2, 5.8, 11.4, 5.4, 14.5, 8.2, 14.5, 14.6, 2.5, 14.6, 2.5, 8.4]), _v(0, 2, 0, 15, "#9a8a70", "#5a4a36", T))
	_poly(T, P([1, 8, 7, 2, 9.4, 4.4, 7.4, 6, 3.4, 8.8]), Color("#6a3a26"))
	T.fill_style = Color("#2a2018")
	T.fill_rect(5, 10, 2.4, 4.6)
	T.fill_rect(9.8, 9, 2.4, 2.2)
	_line(T, P([10, 9, 12.2, 11.2]), Color("#9a8a70"), 0.5)
	_line(T, P([12.2, 9, 10, 11.2]), Color("#9a8a70"), 0.5)


static func _crane(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#e8b020")
	T.fill_rect(3.2, 2.6, 1.8, 12.4)
	T.fill_rect(1, 2, 14, 1.6)
	_line(T, P([3.4, 3.6, 4.8, 5, 3.4, 6.4, 4.8, 7.8, 3.4, 9.2, 4.8, 10.6, 3.4, 12]), Color("#8a6008"), 0.4, "butt")
	_line(T, P([12.5, 3.6, 12.5, 8.4]), Color("#3a3a3a"), 0.5)
	T.fill_style = Color("#6a6a6a")
	T.fill_rect(11.4, 8.4, 2.2, 1.6)
	T.fill_style = Color("#3a3a3a")
	T.fill_rect(0.5, 14.4, 7, 1.2)
	T.fill_rect(13.4, 2.6, 1.4, 1.6)


static func _medal(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([4.6, 0.8, 7.4, 0.8, 9, 7, 6.6, 7]), Color("#2a5ac8"))
	_poly(T, P([11.4, 0.8, 8.6, 0.8, 7, 7, 9.4, 7]), Color("#d83a2a"))
	_circ(T, 8, 10.4, 4.4, T.radial_gradient(6.8, 9, 0.5, 8, 10.4, 4.6).add_stop(0, Color("#fff0a0")).add_stop(1, Color("#c89018")))
	_star(T, 8, 10.4, 2.6, 1.1, Color("#a86a08"))


static func _star(T: VecCanvas, x: float, y: float, r0: float, r1: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		var r := r0 if i % 2 == 0 else r1
		pts.append(Vector2(x + cos(a) * r, y + sin(a) * r))
	_poly(T, pts, col)


static func _book(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([0.8, 3.4, 7.6, 4.4, 7.6, 14.4, 0.8, 13.4]), _v(0, 0, 8, 0, "#f4eedc", "#d8ceb0", T))
	_poly(T, P([15.2, 3.4, 8.4, 4.4, 8.4, 14.4, 15.2, 13.4]), _v(8, 0, 16, 0, "#d8ceb0", "#f4eedc", T))
	for i in 4:
		var y := 6.2 + i * 1.9
		_line(T, P([2, y - 0.2, 6.6, y + 0.4]), Color("#8a8070"), 0.45)
		_line(T, P([9.4, y + 0.4, 14, y - 0.2]), Color("#8a8070"), 0.45)
	T.fill_style = Color("#6a4a2a")
	T.fill_rect(7.6, 4.2, 0.8, 10.4)


static func _clipboard(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_rr(T, 2.2, 1.8, 11.6, 13.6, 1, _v(0, 0, 0, 16, "#b88a52", "#8a5e30", T))
	T.fill_style = Color("#f6f2e8")
	T.fill_rect(3.6, 3.6, 8.8, 10.6)
	_rr(T, 5.4, 0.8, 5.2, 2.6, 0.8, Color("#9aa2aa"))
	for i in 4:
		T.fill_style = Color("#7a8a9a")
		T.fill_rect(4.8, 5.6 + i * 2, 6.4 if i < 3 else 4, 0.7)


static func _heli(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#2a3a20")
	T.fill_rect(0.6, 2.6, 13.6, 0.8)
	T.fill_rect(7, 2.8, 1, 2.2)
	T.begin_path()
	T.move_to(2, 7.2)
	T.bezier_to(3, 4.6, 11, 4.4, 12.4, 6.4)
	T.bezier_to(13.4, 8, 13, 10.8, 10.4, 11)
	T.line_to(5, 11)
	T.close_path()
	T.fill_style = _v(0, 5, 0, 11, "#6a8a4a", "#3a5226", T)
	T.fill()
	T.fill_rect(0.4, 7, 3.6, 1.2)
	T.fill_style = Color("#3a5226")
	T.fill_rect(0.2, 5.6, 1, 2.6)
	_poly(T, P([9.6, 6, 12, 6.6, 12.6, 8.6, 9.6, 8.6]), Color("#a8d8f0"))
	T.fill_style = Color("#2a3a20")
	T.fill_rect(5, 12.6, 7.4, 0.8)
	T.fill_rect(6, 11, 0.7, 1.8)
	T.fill_rect(10.4, 11, 0.7, 1.8)


static func _castle(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	var g := _v(0, 2, 0, 15, "#b8b4ac", "#7a766e", T)
	_poly(T, P([1, 4, 2.6, 4, 2.6, 5.4, 4, 5.4, 4, 4, 5.6, 4, 5.6, 7, 10.4, 7, 10.4, 4, 12, 4, 12, 5.4, 13.4, 5.4, 13.4, 4, 15, 4, 15, 15, 1, 15]), g)
	T.fill_style = Color("#3a2a1a")
	T.begin_path()
	T.move_to(6.4, 15)
	T.line_to(6.4, 11.4)
	T.arc(8, 11.4, 1.6, PI, TAU)
	T.line_to(9.6, 15)
	T.close_path()
	T.fill()
	T.fill_style = Color("#2a2a2a")
	T.fill_rect(2.8, 8, 1.2, 2.2)
	T.fill_rect(12, 8, 1.2, 2.2)
	_line(T, P([8, 7, 8, 1]), Color("#5a5a5a"), 0.6)
	_poly(T, P([8.3, 1, 12, 2.2, 8.3, 3.4]), Color("#d83a2a"))


static func _skull(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	var g := T.radial_gradient(6.5, 5.5, 0.5, 8, 7, 7.5).add_stop(0, Color("#ffffff")).add_stop(1, Color("#b8b4a8"))
	T.fill_style = g
	T.begin_path()
	T.arc(8, 7, 6, PI * 0.85, PI * 2.15)
	T.line_to(12, 12)
	T.line_to(11.4, 15)
	T.line_to(4.6, 15)
	T.line_to(4, 12)
	T.close_path()
	T.fill()
	_circ(T, 5.6, 8, 1.8, Color("#1a1a1a"))
	_circ(T, 10.4, 8, 1.8, Color("#1a1a1a"))
	_poly(T, P([8, 10, 7, 12, 9, 12]), Color("#2a2a2a"))
	for x: float in [6.2, 8, 9.8]:
		T.fill_style = Color("#3a3a3a")
		T.fill_rect(x - 0.25, 13, 0.5, 2)


static func _trophy(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	var g := _v(3, 0, 13, 0, "#ffe070", "#c88a10", T)
	T.stroke_style = Color("#d8a020")
	T.line_width = 1.2
	for sx: float in [-1.0, 1.0]:
		T.begin_path()
		T.arc(8 + sx * 5.2, 4.8, 2, PI * 0.5 if sx < 0 else -PI * 0.5, PI * 1.5 if sx < 0 else PI * 0.5)
		T.stroke()
	T.fill_style = g
	T.begin_path()
	T.move_to(3.6, 1.4)
	T.line_to(12.4, 1.4)
	T.bezier_to(12.4, 7.6, 10, 9.4, 8, 9.4)
	T.bezier_to(6, 9.4, 3.6, 7.6, 3.6, 1.4)
	T.fill()
	T.fill_rect(7, 9, 2, 3)
	_rr(T, 4.4, 12, 7.2, 2.8, 0.5, _v(0, 12, 0, 15, "#8a5a2a", "#5a3a1a", T))


static func _medallion(T: VecCanvas, light: String, dark: String, n: String) -> void:
	_poly(T, P([4.4, 0.6, 7.2, 0.6, 9, 6, 6.6, 6]), Color("#2a5ac8"))
	_poly(T, P([11.6, 0.6, 8.8, 0.6, 7, 6, 9.4, 6]), Color("#d83a2a"))
	_circ(T, 8, 10.2, 5, T.radial_gradient(6.6, 8.6, 0.5, 8, 10.2, 5.2).add_stop(0, Color(light)).add_stop(1, Color(dark)))
	_ring(T, 8, 10.2, 3.8, Color(dark).darkened(0.25), 0.6)
	if n == "2":
		_line(T, P([6.6, 9, 7.4, 8.2, 8.8, 8.2, 9.4, 9.2, 6.6, 12, 9.6, 12]), Color(dark).darkened(0.45), 0.9)
	else:
		_line(T, P([6.6, 8.4, 9.2, 8.4, 7.8, 10, 9.4, 10.8, 8.8, 12, 6.6, 11.8]), Color(dark).darkened(0.45), 0.9)


static func _silver(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_medallion(T, "#ffffff", "#9aa0a8", "2")


static func _bronze(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_medallion(T, "#f0c090", "#a8642a", "3")


static func _dish(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#6a6e74")
	T.fill_rect(6.6, 10, 1.4, 4.4)
	_poly(T, P([3.6, 15, 11, 15, 9.2, 13.4, 5.4, 13.4]), Color("#4a4e54"))
	T.save()
	T.translate(7.4, 8)
	T.rotate(-0.7)
	T.fill_style = _v(-6, 0, 6, 0, "#e8eaec", "#9aa0a8", T)
	T.begin_path()
	T.ellipse(0, 0, 6, 2.6, 0, 0, PI)
	T.close_path()
	T.fill()
	_line(T, P([0, 0, 0, -4.4]), Color("#5a5e64"), 0.6)
	T.restore()
	_circ(T, 10.4, 4.6, 0.9, Color("#e84a3a"))
	T.stroke_style = Color(0.55, 0.85, 1, 0.8)
	T.line_width = 0.6
	for r: float in [2.4, 4.0]:
		T.begin_path()
		T.arc(10.4, 4.6, r, -PI * 0.55, -PI * 0.05)
		T.stroke()


static func _hand(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_circ(T, 7.2, 6.4, 2.8, Color("#e8b088"))
	T.fill_style = Color("#5a3a22")
	T.begin_path()
	T.arc(7.2, 5.8, 2.9, PI, TAU)
	T.fill()
	T.fill_style = _v(0, 9, 0, 16, "#4a8ad0", "#2a5a98", T)
	T.begin_path()
	T.move_to(2.4, 16)
	T.quad_to(2.4, 9.8, 7.2, 9.8)
	T.quad_to(11.6, 9.8, 11.8, 14)
	T.line_to(11.8, 16)
	T.close_path()
	T.fill()
	_line(T, P([10.4, 10.6, 12.6, 3.4]), Color("#e8b088"), 1.8)
	_circ(T, 12.8, 2.6, 1.3, Color("#e8b088"))


static func _pin(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = T.radial_gradient(6.4, 4.4, 0.4, 8, 6, 5).add_stop(0, Color("#ff7a6a")).add_stop(1, Color("#c0201a"))
	T.begin_path()
	T.arc(8, 6, 4.6, PI * 0.8, PI * 2.2)
	T.line_to(8, 15.4)
	T.close_path()
	T.fill()
	_circ(T, 8, 6, 1.7, Color("#7a1010"))


static func _bust(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_circ(T, 8, 5.4, 3.4, Color("#6a8aaa"))
	T.fill_style = Color("#5a7a9a")
	T.begin_path()
	T.move_to(1.8, 15.4)
	T.quad_to(1.8, 9.6, 8, 9.6)
	T.quad_to(14.2, 9.6, 14.2, 15.4)
	T.close_path()
	T.fill()


static func _pad(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = _v(0, 4, 0, 13, "#5a5e68", "#2e3038", T)
	T.begin_path()
	T.move_to(4.4, 4.4)
	T.line_to(11.6, 4.4)
	T.bezier_to(15.4, 4.4, 16.4, 13.4, 13.6, 13.4)
	T.bezier_to(11.8, 13.4, 11.4, 10.4, 9.6, 10.4)
	T.line_to(6.4, 10.4)
	T.bezier_to(4.6, 10.4, 4.2, 13.4, 2.4, 13.4)
	T.bezier_to(-0.4, 13.4, 0.6, 4.4, 4.4, 4.4)
	T.fill()
	T.fill_style = Color("#c8ccd4")
	T.fill_rect(3.2, 6.6, 3, 1)
	T.fill_rect(4.2, 5.6, 1, 3)
	_circ(T, 11.4, 6.4, 0.8, Color("#e84a3a"))
	_circ(T, 12.8, 7.8, 0.8, Color("#40b0e8"))


static func _watch(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#8a9098")
	T.fill_rect(6.8, 0.6, 2.4, 2)
	_circ(T, 8, 9, 6.2, _v(0, 3, 0, 15, "#c8ccd2", "#6a7078", T))
	_circ(T, 8, 9, 5, Color("#f6f4ee"))
	_line(T, P([8, 9, 8, 5.4]), Color("#d83a2a"), 0.9)
	_line(T, P([8, 9, 10.6, 9]), Color("#2a2a2a"), 0.9)
	_circ(T, 8, 9, 0.7, Color("#2a2a2a"))


static func _hourglass(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#8a5a2a")
	T.fill_rect(3, 1, 10, 1.6)
	T.fill_rect(3, 13.4, 10, 1.6)
	_poly(T, P([4.2, 2.6, 11.8, 2.6, 8.8, 8, 11.8, 13.4, 4.2, 13.4, 7.2, 8]), Color(0.8, 0.9, 1, 0.45))
	_poly(T, P([5.6, 4.6, 10.4, 4.6, 8, 7.6]), Color("#e8c060"))
	_poly(T, P([8, 10, 10.8, 13.4, 5.2, 13.4]), Color("#e8c060"))
	_line(T, P([8, 7.6, 8, 12.4]), Color("#e8c060"), 0.4)


static func _fuel(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_rr(T, 2.4, 1.6, 7.6, 13.4, 1, _v(0, 0, 10, 0, "#e8483a", "#a82a1e", T))
	T.fill_style = Color("#e8f4f8")
	T.fill_rect(3.6, 3, 5.2, 3.6)
	T.fill_style = Color("#2a2a2a")
	T.fill_rect(1.6, 14.4, 9.4, 1.2)
	_line(T, P([10, 6, 12.6, 6, 13.6, 7.4, 13.6, 12, 12.6, 12.6, 11.8, 11.4, 11.8, 4.2]), Color("#3a3a3a"), 0.9)


# ── Weapons, skills, perks ─────────────────────────────────────────

static func _bat(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(0.78)
	T.fill_style = _v(-2, 0, 2, 0, "#e0b070", "#9a6a30", T)
	T.begin_path()
	T.move_to(-0.6, 7.4)
	T.line_to(-1.9, -4.6)
	T.quad_to(0, -7.6, 1.9, -4.6)
	T.line_to(0.6, 7.4)
	T.close_path()
	T.fill()
	T.fill_style = Color("#2a2a2a")
	T.fill_rect(-0.8, 5, 1.6, 2.6)
	T.restore()


static func _red(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_circ(T, 8, 8, 6.8, T.radial_gradient(6, 5.6, 0.8, 8, 8, 7).add_stop(0, Color("#ff7060")).add_stop(1, Color("#c01a10")))


static func _dagger(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(-0.78)
	_poly(T, P([0, -7.6, 1.3, -5.6, 1.1, 3, -1.1, 3, -1.3, -5.6]), _v(-1.3, 0, 1.3, 0, "#f0f4f8", "#9aa2aa", T))
	T.fill_style = Color("#c89a30")
	T.fill_rect(-3, 3, 6, 1.1)
	T.fill_style = Color("#5a3a1e")
	T.fill_rect(-0.8, 4.1, 1.6, 3.4)
	_circ(T, 0, 7.8, 0.9, Color("#c89a30"))
	T.restore()


static func _vest(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([4, 1, 6.4, 1, 8, 4, 9.6, 1, 12, 1, 14, 4, 14, 15, 2, 15, 2, 4]), _v(0, 1, 0, 15, "#ff9a30", "#d86a10", T))
	T.fill_style = Color("#e8eef0")
	T.fill_rect(2, 9, 12, 1.4)
	T.fill_rect(2, 12, 12, 1.4)
	_line(T, P([8, 4, 8, 15]), Color("#a84a08"), 0.6)


static func _leg(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_rr(T, 4.6, 0.8, 5.4, 6, 1.4, _v(0, 0, 10, 0, "#c8ccd4", "#7a808a", T))
	_circ(T, 7.4, 8, 1.8, Color("#4a4e56"))
	T.fill_style = _v(0, 0, 10, 0, "#aab0b8", "#6a7078", T)
	T.fill_rect(6.4, 8.6, 2, 5)
	_poly(T, P([5, 13.4, 9, 13.4, 13.4, 14.4, 13.4, 15.4, 5, 15.4]), Color("#3a3e46"))


static func _axe(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(0.6)
	T.fill_style = _v(-1, 0, 1, 0, "#b8844a", "#7a5226", T)
	T.fill_rect(-0.8, -7, 1.6, 14.6)
	T.fill_style = _v(0, -7, 0, -1, "#e8eef2", "#8a929a", T)
	T.begin_path()
	T.move_to(0.6, -6)
	T.line_to(4, -7.4)
	T.quad_to(6.2, -4, 4, -0.6)
	T.line_to(0.6, -2.4)
	T.close_path()
	T.fill()
	T.restore()


static func _lungs(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	for sx: float in [-1.0, 1.0]:
		T.fill_style = T.radial_gradient(8 + sx * 3.4, 7, 0.6, 8 + sx * 3.8, 9, 5).add_stop(0, Color("#ff9aa0")).add_stop(1, Color("#c84a58"))
		T.begin_path()
		T.move_to(8 + sx * 1.2, 5)
		T.bezier_to(8 + sx * 6.6, 2.4, 8 + sx * 8.2, 13.6, 8 + sx * 5, 14.4)
		T.bezier_to(8 + sx * 2.4, 15, 8 + sx * 1.2, 12, 8 + sx * 1.2, 9)
		T.close_path()
		T.fill()
	_line(T, P([8, 1, 8, 7, 6.6, 8.6]), Color("#d87a84"), 1.1)
	_line(T, P([8, 7, 9.4, 8.6]), Color("#d87a84"), 1.1)


# ── Sortie conditions and objectives ───────────────────────────────

static func _sos(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_rr(T, 0.6, 3, 14.8, 10, 1.6, Color("#e02a2a"))
	# Letters as strokes (S O S), no font needed.
	_line(T, P([4.6, 5.6, 2.6, 5.6, 2.4, 7.8, 4.6, 8.2, 4.4, 10.4, 2.4, 10.4]), Color.WHITE, 1.0)
	_ring(T, 8, 8, 2.2, Color.WHITE, 1.0)
	_line(T, P([13.6, 5.6, 11.6, 5.6, 11.4, 7.8, 13.6, 8.2, 13.4, 10.4, 11.4, 10.4]), Color.WHITE, 1.0)


static func _crescent(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = T.radial_gradient(6, 6, 0.5, 8, 8, 7).add_stop(0, Color("#fff4b0")).add_stop(1, Color("#e8c040"))
	T.begin_path()
	T.arc(8, 8, 6.6, PI * 0.28, PI * 1.72)
	T.bezier_to(5, 3.4, 5, 12.6, 12.6, 12.8)
	T.close_path()
	T.fill()


static func _lock(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.stroke_style = Color("#9aa2aa")
	T.line_width = 1.8
	T.begin_path()
	T.arc(8, 6.4, 3.2, PI, TAU)
	T.line_to(11.2, 8)
	T.move_to(4.8, 8)
	T.line_to(4.8, 6.4)
	T.stroke()
	_rr(T, 2.8, 7.4, 10.4, 8, 1.2, _v(0, 7, 0, 15, "#f0c040", "#b8860c", T))
	_circ(T, 8, 10.6, 1.2, Color("#5a3a08"))
	T.fill_style = Color("#5a3a08")
	T.fill_rect(7.5, 10.8, 1, 2.6)


static func _basket(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.stroke_style = Color("#a86a30")
	T.line_width = 1.2
	T.begin_path()
	T.arc(8, 7, 4.6, PI, TAU)
	T.stroke()
	_poly(T, P([1.4, 7, 14.6, 7, 12.8, 14.6, 3.2, 14.6]), _v(0, 7, 0, 15, "#d8a060", "#9a6430", T))
	for i in 3:
		_line(T, P([2.2, 9 + i * 2, 13.8, 9 + i * 2]), Color("#7a4a1e"), 0.5)


static func _nest(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_circ(T, 6.4, 8.4, 2.2, Color("#e8f0f4"))
	_circ(T, 9.8, 8.6, 2.1, Color("#c8e0f0"))
	T.fill_style = _v(0, 8, 0, 15, "#a87a40", "#6a4a22", T)
	T.begin_path()
	T.move_to(0.8, 9)
	T.quad_to(8, 11.6, 15.2, 9)
	T.quad_to(14, 15, 8, 15)
	T.quad_to(2, 15, 0.8, 9)
	T.fill()
	for i in 4:
		_line(T, P([1.6 + i * 3, 11, 4.8 + i * 3, 13.6]), Color("#5a3a18"), 0.45)


static func _syringe(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(0.78)
	T.fill_style = Color(0.85, 0.92, 1, 0.7)
	T.fill_rect(-1.8, -4.6, 3.6, 8.4)
	T.fill_style = Color("#40b0e8")
	T.fill_rect(-1.8, -0.4, 3.6, 4.2)
	T.fill_style = Color("#6a7078")
	T.fill_rect(-0.25, 3.8, 0.5, 3.6)
	T.fill_rect(-0.5, -6.4, 1, 1.8)
	T.fill_rect(-2.6, -7.2, 5.2, 1)
	T.fill_rect(-2.6, -4.8, 5.2, 0.6)
	T.restore()


static func _road(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([6, 1, 10, 1, 15.4, 15, 0.6, 15]), _v(0, 1, 0, 15, "#5a5e64", "#3a3e44", T))
	_poly(T, P([7.6, 2.4, 8.4, 2.4, 8.6, 5, 7.4, 5]), Color("#f0d040"))
	_poly(T, P([7.2, 7, 8.8, 7, 9.1, 10.2, 6.9, 10.2]), Color("#f0d040"))
	_poly(T, P([6.6, 12, 9.4, 12, 9.7, 15, 6.3, 15]), Color("#f0d040"))


static func _bomb(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_circ(T, 7, 9.4, 5.6, T.radial_gradient(5.2, 7.4, 0.6, 7, 9.4, 5.8).add_stop(0, Color("#6a6e76")).add_stop(1, Color("#16181c")))
	T.fill_style = Color("#3a3e44")
	T.fill_rect(9.2, 3.4, 2.6, 2.4)
	_line(T, P([11, 3.6, 12.4, 1.8, 13.4, 2.4]), Color("#c8a070"), 0.7)
	_star(T, 14, 2, 1.8, 0.7, Color("#ffd040"))


static func _helmet(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = _v(0, 3, 0, 13, "#7a8a4a", "#4a5628", T)
	T.begin_path()
	T.arc(8, 10, 6.4, PI, TAU)
	T.line_to(15.4, 11.6)
	T.line_to(0.6, 11.6)
	T.close_path()
	T.fill()
	T.fill_style = Color("#3a4420")
	T.fill_rect(0.6, 11, 14.8, 1.4)
	_line(T, P([3.4, 12.4, 4.2, 15, 11.8, 15, 12.6, 12.4]), Color("#3a3020"), 0.7)
	T.fill_style = Color(1, 1, 1, 0.15)
	T.fill_rect(4, 5.4, 4, 1)


# ── City places ────────────────────────────────────────────────────

static func _hospital(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_building(T, 1, 4, 14, 11, "#e8e4dc", "#88b0d0", 4, 3)
	T.fill_style = Color("#e8e4dc")
	T.fill_rect(5, 1, 6, 4)
	T.fill_style = Color("#e02a2a")
	T.fill_rect(7.2, 1.6, 1.6, 3)
	T.fill_rect(6.5, 2.3, 3, 1.6)
	T.fill_style = Color("#5a6a7a")
	T.fill_rect(6.8, 12, 2.4, 3)


static func _dusk(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_rr(T, 0.4, 0.4, 15.2, 15.2, 2, _v(0, 0, 0, 16, "#3a3a7a", "#f08a4a", T))
	_circ(T, 11, 10, 2.6, Color("#ffd060"))
	for b: Array in [[1, 6, 3, 10], [4.4, 3, 3, 13], [8, 8, 2.6, 8], [11, 5, 3.6, 11]]:
		T.fill_style = Color("#1a1a2a")
		T.fill_rect(b[0], b[1], b[2], b[3])
		T.fill_style = Color("#ffd870")
		for i in int(float(b[3]) / 2.4):
			T.fill_rect(float(b[0]) + 0.7, float(b[1]) + 0.8 + i * 2.4, 0.7, 0.8)


static func _burger(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = _v(0, 2, 0, 7, "#f0b04a", "#c87a1e", T)
	T.begin_path()
	T.arc(8, 7, 6.6, PI, TAU)
	T.close_path()
	T.fill()
	T.fill_style = Color("#5ab83a")
	T.fill_rect(1, 7, 14, 1.4)
	T.fill_style = Color("#f0d040")
	T.fill_rect(1.6, 8.2, 12.8, 1)
	_rr(T, 1.2, 9, 13.6, 2.6, 1, Color("#6a3a1e"))
	_rr(T, 1.4, 11.4, 13.2, 3, 1.2, _v(0, 11, 0, 14.5, "#e8a040", "#b87020", T))
	T.fill_style = Color("#fff4d8")
	for p: Vector2 in [Vector2(5, 4), Vector2(8, 3), Vector2(11, 4.4)]:
		T.fill_rect(p.x, p.y, 0.9, 0.5)


static func _office(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_building(T, 3, 1, 10, 14, "#9aa8b8", "#d8e8f4", 3, 6)
	T.fill_style = Color("#4a5260")
	T.fill_rect(6.8, 12.2, 2.4, 2.8)


static func _store(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = _v(0, 4, 0, 15, "#e8e4dc", "#b8b2a6", T)
	T.fill_rect(1.4, 4.6, 13.2, 10.4)
	for i in 6:
		T.fill_style = Color("#e84a3a") if i % 2 == 0 else Color("#f8f4ec")
		T.fill_rect(1 + i * 2.33, 2.6, 2.34, 2.6)
	T.fill_style = Color("#88c0e8")
	T.fill_rect(2.6, 7, 6, 4.4)
	T.fill_style = Color("#5a4a3a")
	T.fill_rect(10, 7.4, 3.4, 7.6)


static func _school(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([4.4, 6, 8, 2.6, 11.6, 6]), Color("#c84a32"))
	_building(T, 1, 6, 14, 9, "#e8c890", "#7aa8d0", 4, 2)
	T.fill_style = Color("#5a3a22")
	T.fill_rect(6.8, 11.2, 2.4, 3.8)
	_circ(T, 8, 4.6, 0.9, Color("#f8f4ec"))
	_line(T, P([8, 2.6, 8, 0.6]), Color("#5a5a5a"), 0.5)
	_poly(T, P([8.2, 0.6, 10.4, 1.2, 8.2, 1.8]), Color("#d83a2a"))


static func _factory(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_poly(T, P([1, 15, 1, 8, 5, 5.6, 5, 8, 9, 5.6, 9, 8, 13, 5.6, 15, 6, 15, 15]), _v(0, 5, 0, 15, "#a86a50", "#6a3e2e", T))
	T.fill_style = Color("#6a6e74")
	T.fill_rect(11.6, 1, 2, 6)
	T.fill_style = Color(0.8, 0.8, 0.8, 0.6)
	T.begin_path()
	T.arc(13, 0.6, 1.4, 0, TAU)
	T.fill()
	T.fill_style = Color("#ffd870")
	for i in 3:
		T.fill_rect(2.4 + i * 4, 10, 2, 2)


static func _car(T: VecCanvas, body: String, stripe: String) -> void:
	T.fill_style = _v(0, 6, 0, 13, body, Color(body).darkened(0.45).to_html(), T)
	T.begin_path()
	T.move_to(0.8, 12.4)
	T.line_to(0.8, 9.2)
	T.line_to(3.4, 8.6)
	T.line_to(5.2, 5.4)
	T.line_to(11, 5.4)
	T.line_to(13, 8.6)
	T.line_to(15.2, 9.2)
	T.line_to(15.2, 12.4)
	T.close_path()
	T.fill()
	_poly(T, P([5.8, 6.2, 7.8, 6.2, 7.8, 8.6, 4.6, 8.6]), Color("#a8d8f0"))
	_poly(T, P([8.6, 6.2, 10.6, 6.2, 12, 8.6, 8.6, 8.6]), Color("#a8d8f0"))
	T.fill_style = Color(stripe)
	T.fill_rect(0.8, 9.8, 14.4, 1)
	T.fill_style = Color("#e02a2a")
	T.fill_rect(6.2, 4.2, 1.8, 1.2)
	T.fill_style = Color("#2a6ae8")
	T.fill_rect(8, 4.2, 1.8, 1.2)
	for x: float in [3.8, 12.2]:
		_circ(T, x, 12.6, 1.9, Color("#1a1a1a"))
		_circ(T, x, 12.6, 0.8, Color("#9a9a9a"))


static func _patrol(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_car(T, "#f0f2f4", "#1a3a8a")


static func _cruiser(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_car(T, "#2a3a6a", "#f0f2f4")


static func _bags(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	for b: Array in [[1.4, 5, 7.4, 10, "#e84a7a"], [7, 7, 7.6, 8.4, "#4ab0e8"]]:
		var x: float = b[0]
		var y: float = b[1]
		var bw: float = b[2]
		T.stroke_style = Color(b[4]).darkened(0.35)
		T.line_width = 0.9
		T.begin_path()
		T.arc(x + bw / 2, y, bw * 0.24, PI, TAU)
		T.stroke()
		_poly(T, P([x, y, x + bw, y, x + bw - 0.4, y + float(b[3]), x + 0.4, y + float(b[3])]), Color(b[4]))


static func _cart(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_line(T, P([0.6, 2, 3, 2, 4.8, 10.6, 13.4, 10.6]), Color("#9aa2aa"), 1.2)
	_poly(T, P([3.4, 3.6, 15, 3.6, 13.6, 9, 4.6, 9]), Color(0.6, 0.65, 0.7, 0.5))
	for i in 4:
		_line(T, P([5.6 + i * 2.4, 3.6, 5.8 + i * 2.1, 9]), Color("#9aa2aa"), 0.5)
	_line(T, P([3.8, 6.3, 14.3, 6.3]), Color("#9aa2aa"), 0.5)
	_circ(T, 6, 13.2, 1.4, Color("#3a3e44"))
	_circ(T, 12.4, 13.2, 1.4, Color("#3a3e44"))


static func _stetho(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.stroke_style = Color("#3a4a5a")
	T.line_width = 1.2
	T.line_cap = "round"
	T.begin_path()
	T.move_to(3, 1.4)
	T.line_to(3, 6)
	T.quad_to(3, 10, 6.6, 10)
	T.quad_to(10.2, 10, 10.2, 6)
	T.line_to(10.2, 1.4)
	T.move_to(6.6, 10)
	T.quad_to(6.6, 14.4, 10.6, 14.4)
	T.quad_to(13, 14.4, 13, 11.6)
	T.stroke()
	_circ(T, 13, 10, 2.2, _v(0, 8, 0, 12, "#c8ccd4", "#6a7078", T))
	_circ(T, 13, 10, 1, Color("#3a4a5a"))
