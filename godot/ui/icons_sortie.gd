class_name IconsSortie
## Icons for the emoji of the sortie screens: the van, doors, the
## vaccine, grenades, side objectives, conditions, melee finds and the
## city places' signs. Painted in a 16 x 16 box like ui/icons.gd, which
## looks them up here after IconsSiege.

const EMOJI := {
	"🚐": "van", "🚪": "door", "👤": "person", "💉": "syringe", "🎖": "medal", "🥫": "can", "📋": "clipboard",
	"🏴": "flag", "🆘": "sos", "🔒": "lock", "🪺": "nest", "🚨": "siren", "💣": "bomb", "🤸": "roll", "🚚": "truck",
	"🌙": "moon", "🧺": "basket", "🏏": "bat", "🗡": "dagger", "🪓": "axe", "🚁": "heli", "⌛": "hourglass", "⛓": "chain",
	"🏪": "shop", "🍔": "burger", "🏢": "office", "🏫": "school", "🛒": "cart", "⛽": "fuel", "🚓": "police", "🚔": "police",
	"🩺": "stetho", "🌆": "city", "🏥": "hospital", "🛍": "bags", "🏭": "factory", "🛣": "road",
}


static func painter(id: String) -> Callable:
	match id:
		"van": return _van
		"door": return _door
		"syringe": return _syringe
		"medal": return _medal
		"can": return _can
		"clipboard": return _clipboard
		"flag": return _flag
		"sos": return _sos
		"lock": return _lock
		"nest": return _nest
		"siren": return _siren
		"bomb": return _bomb
		"roll": return _roll
		"truck": return _truck
		"basket": return _basket
		"bat": return _bat
		"dagger": return _dagger
		"axe": return _axe
		"heli": return _heli
		"hourglass": return _hourglass
		"chain": return _chain
		"shop": return _building.bind("#3a6a9a", "#e8c040")
		"burger": return _burger
		"office": return _office
		"school": return _building.bind("#9a4a3a", "#e8e0c8")
		"cart": return _cart
		"fuel": return _fuel
		"police": return _police
		"stetho": return _stetho
		"city": return _city
		"hospital": return _hospital
		"bags": return _bags
		"factory": return _factory
		"road": return _road
	return Callable()


static func _r(T: VecCanvas, col: String, x: float, y: float, w: float, h: float) -> void:
	T.fill_style = Color(col)
	T.fill_rect(x, y, w, h)


static func _c(T: VecCanvas, col: String, x: float, y: float, r: float) -> void:
	T.fill_style = Color(col)
	T.begin_path()
	T.arc(x, y, r, 0, TAU)
	T.fill()


static func _poly(T: VecCanvas, col: String, pts: Array) -> void:
	T.fill_style = Color(col)
	T.begin_path()
	for i in pts.size():
		var p: Vector2 = pts[i]
		if i == 0:
			T.move_to(p.x, p.y)
		else:
			T.line_to(p.x, p.y)
	T.close_path()
	T.fill()


static func _line(T: VecCanvas, col: String, w: float, a: Vector2, b: Vector2) -> void:
	T.stroke_style = Color(col)
	T.line_width = w
	T.begin_path()
	T.move_to(a.x, a.y)
	T.line_to(b.x, b.y)
	T.stroke()


static func _van(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_poly(T, "#e8e4d8", [Vector2(0.8, 12), Vector2(0.8, 4), Vector2(10.5, 4), Vector2(13, 7), Vector2(15.2, 7.6), Vector2(15.2, 12)])
	_poly(T, "#8ab0c8", [Vector2(10.6, 4.8), Vector2(12.6, 7.4), Vector2(10.6, 7.4)])
	_r(T, "#8ab0c8", 7, 5, 3, 2.4)
	_r(T, "#c02020", 3.2, 5.2, 1.4, 4.6)
	_r(T, "#c02020", 1.6, 6.8, 4.6, 1.4)
	_c(T, "#1a1a1a", 3.8, 12.2, 1.9)
	_c(T, "#1a1a1a", 12, 12.2, 1.9)


static func _door(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#3a2a1a", 3, 1, 10, 15)
	_r(T, "#8a5a2e", 4, 2, 8, 14)
	_r(T, "#6a4220", 5, 3, 6, 5)
	_r(T, "#6a4220", 5, 9.5, 6, 5)
	_c(T, "#e8c040", 10.3, 9, 0.8)


static func _syringe(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.translate(8, 8)
	T.rotate(-PI / 4)
	_r(T, "#d8e8f0", -2, -6, 4, 9)
	_r(T, "#7ad08a", -1.4, -2, 2.8, 4.6)
	_r(T, "#9aa4ac", -3, -7.4, 6, 1.4)
	_r(T, "#9aa4ac", -0.6, -9, 1.2, 1.8)
	_r(T, "#c8d0d8", -0.4, 3, 0.8, 4.6)


static func _medal(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_poly(T, "#2a5aa0", [Vector2(4, 0.5), Vector2(7, 0.5), Vector2(9, 6), Vector2(6, 6)])
	_poly(T, "#c02020", [Vector2(12, 0.5), Vector2(9, 0.5), Vector2(7, 6), Vector2(10, 6)])
	_c(T, "#c89a30", 8, 10.5, 4.6)
	_c(T, "#f0c850", 8, 10.5, 3.4)
	_poly(T, "#a87a20", [Vector2(8, 8), Vector2(8.8, 10), Vector2(10.6, 10), Vector2(9.2, 11.2), Vector2(9.8, 13), Vector2(8, 11.8), Vector2(6.2, 13), Vector2(6.8, 11.2), Vector2(5.4, 10), Vector2(7.2, 10)])


static func _can(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.linear_gradient(3, 0, 13, 0).add_stop(0, Color("#7a8088")).add_stop(0.5, Color("#d8dde2")).add_stop(1, Color("#6a7078"))
	T.fill_rect(3, 3, 10, 11)
	_r(T, "#c83a2a", 3, 6, 10, 5)
	_r(T, "#f0e0b0", 6, 7.4, 4, 2.2)
	_r(T, "#9aa0a8", 2.6, 2.4, 10.8, 1.2)
	_r(T, "#9aa0a8", 2.6, 13.4, 10.8, 1.2)


static func _clipboard(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#8a5a2e", 2.5, 2, 11, 13.5)
	_r(T, "#f4f0e4", 4, 4, 8, 10)
	_r(T, "#9aa0a8", 5.5, 1, 5, 2.6)
	for i in 4:
		_r(T, "#5a6a7a", 5, 6 + i * 2, 6 - (i % 2) * 2, 0.8)


static func _flag(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#6a6a6a", 2.4, 1, 1.4, 15)
	_poly(T, "#1a1a1a", [Vector2(3.8, 1.5), Vector2(14, 1.5), Vector2(12, 4.8), Vector2(14, 8.2), Vector2(3.8, 8.2)])


static func _sos(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#d82a2a", 0.5, 3, 15, 10)
	for i in 3:
		var x := 2.0 + i * 4.4
		if i == 1:
			T.stroke_style = Color("#ffffff")
			T.line_width = 1.2
			T.begin_path()
			T.arc(x + 1.5, 8, 2.2, 0, TAU)
			T.stroke()
		else:
			T.stroke_style = Color("#ffffff")
			T.line_width = 1.2
			T.begin_path()
			T.move_to(x + 3, 5.6)
			T.line_to(x, 5.6)
			T.line_to(x, 8)
			T.line_to(x + 3, 8)
			T.line_to(x + 3, 10.4)
			T.line_to(x, 10.4)
			T.stroke()


static func _lock(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#9aa0a8")
	T.line_width = 1.8
	T.begin_path()
	T.arc(8, 6.5, 3.4, PI, TAU)
	T.move_to(4.6, 6.5)
	T.line_to(4.6, 8)
	T.move_to(11.4, 6.5)
	T.line_to(11.4, 8)
	T.stroke()
	_r(T, "#e0b030", 3, 7.6, 10, 7.4)
	_c(T, "#5a4010", 8, 10.6, 1.2)
	_r(T, "#5a4010", 7.5, 10.6, 1, 2.6)


static func _nest(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = Color("#8a5a2e")
	T.begin_path()
	T.ellipse(8, 10.5, 7, 3.6, 0, 0, PI)
	T.fill()
	_r(T, "#6a4220", 1, 9.6, 14, 1.4)
	_c(T, "#9ac0d0", 6, 9, 2)
	_c(T, "#b8d4e0", 10, 9, 2)
	_c(T, "#a8cad8", 8, 8, 2)


static func _siren(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#5a5a5a", 2.5, 12.5, 11, 2.5)
	T.fill_style = Color("#e83a2a")
	T.begin_path()
	T.move_to(4, 12.5)
	T.line_to(4, 7)
	T.arc(8, 7, 4, PI, TAU)
	T.line_to(12, 12.5)
	T.close_path()
	T.fill()
	_r(T, "#ffb0a0", 6, 6, 1.4, 5)
	for a: Array in [[Vector2(1, 4), Vector2(2.6, 5.4)], [Vector2(15, 4), Vector2(13.4, 5.4)], [Vector2(8, 0.4), Vector2(8, 2)]]:
		_line(T, "#ffd040", 1.1, a[0], a[1])


static func _bomb(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_c(T, "#2a2e34", 7, 10, 5.4)
	_c(T, "#5a6068", 5.4, 8.4, 1.4)
	_r(T, "#5a5a5a", 9.6, 3.6, 2.6, 2.4)
	_line(T, "#c89a60", 1, Vector2(11, 3.6), Vector2(12.6, 1.6))
	_c(T, "#ffb030", 13.2, 1.4, 1.2)


static func _roll(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#72bc40")
	T.line_width = 1.4
	T.begin_path()
	T.arc(8, 8, 6.2, -PI * 0.9, PI * 0.55)
	T.stroke()
	_poly(T, "#72bc40", [Vector2(3.6, 13), Vector2(1.6, 10.2), Vector2(5, 10.4)])
	_c(T, "#e0b296", 8, 5.4, 1.8)
	_poly(T, "#4a5a3a", [Vector2(5.4, 7.4), Vector2(10.6, 7.4), Vector2(9.6, 11.2), Vector2(6.4, 11.2)])


static func _truck(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#4a5a3a", 0.5, 4, 10, 8)
	_poly(T, "#5a6a48", [Vector2(10.5, 6), Vector2(13.4, 6), Vector2(15.4, 9), Vector2(15.4, 12), Vector2(10.5, 12)])
	_r(T, "#8ab0c8", 11.2, 6.8, 2, 2)
	_c(T, "#1a1a1a", 3.6, 12.4, 1.8)
	_c(T, "#1a1a1a", 12.4, 12.4, 1.8)
	_c(T, "#d8b040", 5.5, 8, 1.2)


static func _basket(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#8a5a2e")
	T.line_width = 1.2
	T.begin_path()
	T.arc(8, 7, 4.6, PI, TAU)
	T.stroke()
	_poly(T, "#b07a40", [Vector2(1.5, 7), Vector2(14.5, 7), Vector2(12.6, 14.5), Vector2(3.4, 14.5)])
	for i in 3:
		_r(T, "#8a5a2e", 3 + i * 4, 7.5, 0.8, 6.6)


static func _bat(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.translate(8, 8)
	T.rotate(-PI / 4)
	T.fill_style = Color("#c89a5a")
	T.begin_path()
	T.move_to(-1, 7.5)
	T.line_to(1, 7.5)
	T.line_to(2, -6)
	T.arc(0, -6, 2, 0, PI, true)
	T.close_path()
	T.fill()
	_r(T, "#3a2a1a", -1.2, 5, 2.4, 2.6)


static func _dagger(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.translate(8, 8)
	T.rotate(-PI / 4)
	_poly(T, "#d8dce4", [Vector2(-1.2, -1), Vector2(0, -8), Vector2(1.2, -1)])
	_r(T, "#9a7a30", -3, -1, 6, 1.4)
	_r(T, "#5a3a1a", -0.8, 0.4, 1.6, 6)


static func _axe(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.translate(8, 8)
	T.rotate(-PI / 5)
	_r(T, "#8a5a2e", -0.8, -7, 1.6, 14)
	_poly(T, "#b02a20", [Vector2(0.8, -6.5), Vector2(6, -8), Vector2(6, -1.5), Vector2(0.8, -3)])
	_r(T, "#d8dce4", 5, -8, 1.2, 6.5)


static func _heli(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = Color("#3d6a8e")
	T.begin_path()
	T.ellipse(8, 9, 5.4, 3.4, 0, 0, TAU)
	T.fill()
	_r(T, "#3d6a8e", 0.5, 8, 4, 1.4)
	_r(T, "#bfe3f7", 9, 7, 3, 2.4)
	_r(T, "#2a2a2a", 2, 3.5, 12, 1)
	_r(T, "#2a2a2a", 7.4, 4, 1.2, 2.4)
	_r(T, "#2a2a2a", 4, 13, 8, 1)


static func _hourglass(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#8a5a2e", 3, 1, 10, 1.6)
	_r(T, "#8a5a2e", 3, 13.4, 10, 1.6)
	_poly(T, "#c8dce8", [Vector2(4, 2.6), Vector2(12, 2.6), Vector2(8.6, 8), Vector2(12, 13.4), Vector2(4, 13.4), Vector2(7.4, 8)])
	_poly(T, "#e0b040", [Vector2(5.6, 13.4), Vector2(10.4, 13.4), Vector2(8, 10.2)])
	_poly(T, "#e0b040", [Vector2(5.4, 4), Vector2(10.6, 4), Vector2(8, 7.4)])


static func _chain(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#a8a8a0")
	T.line_width = 1.4
	for i in 3:
		T.begin_path()
		T.ellipse(3.5 + i * 4.5, 8 + (1 if i % 2 else -1) * 1.2, 2.6, 1.8, 0.5, 0, TAU)
		T.stroke()


static func _building(T: VecCanvas, w: float, h: float, wall: String, sign: String) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, wall, 1.5, 4, 13, 11.5)
	_r(T, sign, 1.5, 2, 13, 3)
	_r(T, "#bfe3f7", 3, 7, 3.4, 3)
	_r(T, "#bfe3f7", 9.6, 7, 3.4, 3)
	_r(T, "#3a2a1a", 6.6, 11, 2.8, 4.5)


static func _burger(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = Color("#d8962a")
	T.begin_path()
	T.ellipse(8, 7, 6.6, 4, 0, PI, TAU)
	T.fill()
	_r(T, "#5ab040", 1.6, 7, 12.8, 1.4)
	_r(T, "#6a3a1a", 1.6, 8.4, 12.8, 2.2)
	_r(T, "#d8962a", 1.6, 10.6, 12.8, 2.4)


static func _office(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#7a8a9a", 3, 1, 10, 14.5)
	for y in 4:
		for x in 3:
			_r(T, "#bfe3f7", 4.2 + x * 2.8, 2.4 + y * 3, 1.8, 1.8)


static func _cart(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_line(T, "#9aa0a8", 1.2, Vector2(0.5, 2.5), Vector2(3, 2.5))
	_poly(T, "#9aa0a8", [Vector2(3, 4), Vector2(15, 4), Vector2(13.4, 10), Vector2(4.4, 10)])
	_r(T, "#5a6068", 4.8, 11, 8.6, 1)
	_c(T, "#2a2a2a", 5.4, 13.6, 1.4)
	_c(T, "#2a2a2a", 12.4, 13.6, 1.4)


static func _fuel(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#c83a2a", 2.5, 2, 8, 13.5)
	_r(T, "#f0e0c0", 4, 3.6, 5, 3.6)
	_line(T, "#2a2a2a", 1.2, Vector2(10.5, 6), Vector2(13.4, 8))
	_line(T, "#2a2a2a", 1.2, Vector2(13.4, 8), Vector2(13.4, 13))


static func _police(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_poly(T, "#e8e8e8", [Vector2(0.8, 12), Vector2(1.6, 8), Vector2(4.4, 7.4), Vector2(6, 4.6), Vector2(10.4, 4.6), Vector2(12, 7.4), Vector2(15, 8), Vector2(15.2, 12)])
	_r(T, "#2a4a8a", 0.8, 9.2, 14.4, 1.6)
	_r(T, "#2a6ae0", 6.4, 3, 1.6, 1.6)
	_r(T, "#e02a2a", 8, 3, 1.6, 1.6)
	_c(T, "#1a1a1a", 4, 12.4, 1.7)
	_c(T, "#1a1a1a", 12, 12.4, 1.7)


static func _stetho(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#4a5a6a")
	T.line_width = 1.3
	T.begin_path()
	T.move_to(3.5, 1.5)
	T.line_to(3.5, 7)
	T.quad_to(6.5, 11, 9.5, 7)
	T.line_to(9.5, 1.5)
	T.move_to(6.5, 9)
	T.quad_to(6.5, 15, 12, 12.5)
	T.stroke()
	_c(T, "#9aa0a8", 12.4, 11, 2.2)


static func _city(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.linear_gradient(0, 0, 0, 16).add_stop(0, Color("#3a2a5a")).add_stop(1, Color("#e07a3a"))
	T.fill_rect(0, 0, 16, 16)
	_r(T, "#1a1a2a", 1, 6, 4, 10)
	_r(T, "#1a1a2a", 6, 3, 4, 13)
	_r(T, "#1a1a2a", 11, 8, 4, 8)


static func _hospital(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#e8e4d8", 1.5, 3, 13, 12.5)
	_r(T, "#c02020", 7, 4.4, 2, 6)
	_r(T, "#c02020", 5, 6.4, 6, 2)
	_r(T, "#8ab0c8", 3, 11.4, 3, 2.4)
	_r(T, "#8ab0c8", 10, 11.4, 3, 2.4)


static func _bags(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_r(T, "#d83a8a", 1.5, 6, 8, 9)
	_r(T, "#3a8ad8", 7, 4, 7.5, 11)
	T.stroke_style = Color("#2a2a2a")
	T.line_width = 1
	T.begin_path()
	T.arc(10.7, 4, 2, PI, TAU)
	T.stroke()


static func _factory(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_poly(T, "#7a6a5a", [Vector2(0.5, 15.5), Vector2(0.5, 8), Vector2(4.5, 10.5), Vector2(4.5, 8), Vector2(8.5, 10.5), Vector2(8.5, 8), Vector2(12, 10), Vector2(12, 2), Vector2(14.5, 2), Vector2(15.5, 15.5)])
	_r(T, "#e0b040", 2.5, 12, 2, 1.6)
	_r(T, "#e0b040", 6.5, 12, 2, 1.6)


static func _road(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	_poly(T, "#3a3a3a", [Vector2(5.5, 1), Vector2(10.5, 1), Vector2(15.5, 15.5), Vector2(0.5, 15.5)])
	_r(T, "#f0e0a0", 7.5, 3, 1, 2.4)
	_r(T, "#f0e0a0", 7.4, 7, 1.2, 2.8)
	_r(T, "#f0e0a0", 7.3, 11.4, 1.4, 3.4)
