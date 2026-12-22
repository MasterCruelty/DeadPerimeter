class_name IconsSortie
## Icons for the emoji only the sortie shows (the van, doors, the car
## alarm, the roll, the barricade chain; ⌛ reuses the command center's
## hourglass). Painted in a 16 x 16 box like ui/icons.gd.

const EMOJI := {
	"🚐": "van", "🚪": "door", "🚨": "siren", "🤸": "roll", "⛓": "chain", "⌛": "hourglass",
}


static func painter(id: String) -> Callable:
	match id:
		"van": return _van
		"door": return _door
		"siren": return _siren
		"roll": return _roll
		"chain": return _chain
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


static func _chain(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#a8a8a0")
	T.line_width = 1.4
	for i in 3:
		T.begin_path()
		T.ellipse(3.5 + i * 4.5, 8 + (1 if i % 2 else -1) * 1.2, 2.6, 1.8, 0.5, 0, TAU)
		T.stroke()
