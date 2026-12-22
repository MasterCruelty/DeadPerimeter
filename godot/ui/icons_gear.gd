class_name IconsGear
## Icons the screens ask for by name (no emoji stands for them): the
## pistol of the armory, the research subjects, heart, clock, wall,
## arrows and other marks. Painted in a 16 x 16 box like ui/icons.gd.

const IDS: Array[String] = ["pistol", "mags", "wall", "drill", "medic", "pierce", "scope", "reload", "heart", "gear", "swords",
	"exit", "stairs", "jump", "swap", "melee", "eye", "boots", "clock"]


static func painter(id: String) -> Callable:
	return Callable(IconsGear, "_" + id) if IDS.has(id) else Callable()


static func _s(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)


## One cartridge standing up in the box x, y, w, h.
static func round_up(T: VecCanvas, x: float, y: float, w: float, h: float, tip: Color = Color("#c87a4a")) -> void:
	var c := h * 0.42
	T.fill_style = T.linear_gradient(x, 0, x + w, 0).add_stop(0, tip.lightened(0.35)).add_stop(1, tip.darkened(0.45))
	T.begin_path()
	T.move_to(x + w * 0.14, y + c)
	T.quad_to(x + w * 0.16, y + c * 0.35, x + w * 0.5, y)
	T.quad_to(x + w * 0.84, y + c * 0.35, x + w * 0.86, y + c)
	T.close_path()
	T.fill()
	T.fill_style = T.linear_gradient(x, 0, x + w, 0).add_stop(0, Color("#f2d27a")).add_stop(0.4, Color("#d0a040")).add_stop(1, Color("#7a5418"))
	T.fill_rect(x, y + c, w, h - c - 1.0)
	T.fill_rect(x - 0.2, y + h - 0.9, w + 0.4, 0.9)
	T.fill_style = Color(0.2, 0.12, 0.02, 0.6)
	T.fill_rect(x, y + h - 1.5, w, 0.5)
	T.fill_rect(x, y + c, w, 0.4)


static func _pistol(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = T.linear_gradient(0, 4, 0, 9).add_stop(0, Color("#a8b0b8")).add_stop(1, Color("#4a5058"))
	T.begin_path()
	for p: Vector2 in [Vector2(1.5, 3.6), Vector2(14.5, 3.6), Vector2(14.5, 7.4), Vector2(7.5, 7.4), Vector2(6.6, 8.8), Vector2(1.5, 8.8)]:
		if p.x == 1.5 and p.y == 3.6:
			T.move_to(p.x, p.y)
		else:
			T.line_to(p.x, p.y)
	T.close_path()
	T.fill()
	T.fill_style = T.linear_gradient(0, 8, 0, 14).add_stop(0, Color("#7a5636")).add_stop(1, Color("#3a2614"))
	T.begin_path()
	T.move_to(2.0, 8.2)
	T.line_to(6.4, 8.2)
	T.line_to(5.4, 14.6)
	T.line_to(1.2, 14.6)
	T.close_path()
	T.fill()
	T.stroke_style = Color("#5a6068")
	T.line_width = 1.0
	T.begin_path()
	T.arc(8.2, 9.0, 1.8, 0, PI)
	T.stroke()
	T.fill_style = Color("#d8e0e8")
	T.fill_rect(2.5, 4.4, 11.0, 0.8)


static func _mags(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	for o: float in [0.0, 6.0]:
		T.fill_style = T.linear_gradient(1.5 + o, 0, 7.5 + o, 0).add_stop(0, Color("#7a8268")).add_stop(1, Color("#363c2c"))
		T.begin_path()
		T.move_to(2.4 + o, 4.6)
		T.line_to(6.8 + o, 4.6)
		T.quad_to(7.0 + o, 10.0, 9.0 + o, 14.0)
		T.line_to(4.6 + o, 15.0)
		T.quad_to(2.4 + o, 10.0, 2.4 + o, 4.6)
		T.fill()
		round_up(T, 3.2 + o, 0.6, 2.2, 4.2)
		T.fill_style = Color(1, 1, 1, 0.16)
		T.fill_rect(3.2 + o, 5.6, 0.7, 5.0)


static func _wall(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	for r in 4:
		var x := 0.8 if r % 2 == 0 else -2.4
		while x < 15.0:
			var a := maxf(0.8, x)
			var b := minf(15.2, x + 6.0)
			if b > a:
				T.fill_style = T.linear_gradient(0, 1.2 + r * 3.5, 0, 4.4 + r * 3.5).add_stop(0, Color("#b4b8ae")).add_stop(1, Color("#6c7068"))
				T.fill_rect(a, 1.2 + r * 3.5, b - a, 3.0)
			x += 6.5


## A man-shaped range target with hits in it.
static func _drill(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#d8cfb0")
	T.fill_rect(2.0, 1.0, 12.0, 14.0)
	T.fill_style = Color("#2c3228")
	T.begin_path()
	T.arc(8, 5.0, 2.2, 0, TAU)
	T.fill()
	T.begin_path()
	T.move_to(3.8, 14.0)
	T.quad_to(3.8, 7.6, 8.0, 7.6)
	T.quad_to(12.2, 7.6, 12.2, 14.0)
	T.close_path()
	T.fill()
	T.stroke_style = Color("#d8cfb0")
	T.line_width = 0.7
	T.begin_path()
	T.arc(8, 11.0, 1.9, 0, TAU)
	T.stroke()
	T.fill_style = Color("#e85a3a")
	for p: Vector2 in [Vector2(7.6, 10.6), Vector2(8.8, 11.6), Vector2(8.2, 4.6)]:
		T.begin_path()
		T.arc(p.x, p.y, 0.75, 0, TAU)
		T.fill()


static func _medic(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.stroke_style = Color("#8a9080")
	T.line_width = 1.4
	T.begin_path()
	T.move_to(5.4, 4.6)
	T.line_to(5.4, 2.2)
	T.line_to(10.6, 2.2)
	T.line_to(10.6, 4.6)
	T.stroke()
	T.fill_style = T.linear_gradient(0, 4, 0, 15).add_stop(0, Color("#e8e6da")).add_stop(1, Color("#a4a294"))
	T.fill_rect(1.0, 4.4, 14.0, 10.4)
	T.fill_style = Color("#c23a30")
	T.fill_rect(6.7, 6.0, 2.6, 7.2)
	T.fill_rect(4.4, 8.3, 7.2, 2.6)


## A round going through a plate.
static func _pierce(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = T.linear_gradient(6, 0, 10, 0).add_stop(0, Color("#8e969e")).add_stop(1, Color("#4a5058"))
	T.fill_rect(6.4, 0.8, 3.2, 5.0)
	T.fill_rect(6.4, 10.2, 3.2, 5.0)
	T.save()
	T.translate(15.6, 5.8)
	T.rotate(PI / 2.0)
	round_up(T, 0.2, 0.0, 4.0, 15.0, Color("#6a727a"))
	T.restore()
	T.stroke_style = Color("#ffcc66")
	T.line_width = 0.9
	T.begin_path()
	for q: Array in [[10.4, 4.6, 12.6, 2.2], [10.4, 11.4, 12.6, 13.8], [5.6, 4.6, 4.0, 3.0], [5.6, 11.4, 4.0, 13.0]]:
		T.move_to(q[0], q[1])
		T.line_to(q[2], q[3])
	T.stroke()


static func _scope(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = T.radial_gradient(6.5, 6, 0.5, 8, 8, 7).add_stop(0, Color("#4a7a86")).add_stop(1, Color("#14262c"))
	T.begin_path()
	T.arc(8, 8, 6.4, 0, TAU)
	T.fill()
	T.stroke_style = Color("#a4acb2")
	T.line_width = 1.5
	T.begin_path()
	T.arc(8, 8, 6.4, 0, TAU)
	T.stroke()
	T.stroke_style = Color("#d8f0c8")
	T.line_width = 0.8
	T.begin_path()
	for q: Array in [[8, 2, 8, 6.4], [8, 9.6, 8, 14], [2, 8, 6.4, 8], [9.6, 8, 14, 8]]:
		T.move_to(q[0], q[1])
		T.line_to(q[2], q[3])
	T.stroke()
	T.fill_style = Color("#ff5a3c")
	T.begin_path()
	T.arc(8, 8, 0.9, 0, TAU)
	T.fill()


static func _reload(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	round_up(T, 6.2, 3.8, 3.6, 8.6)
	T.stroke_style = Color("#a8d878")
	T.line_width = 1.5
	T.begin_path()
	T.arc(8, 8, 6.4, -2.7, -0.5)
	T.stroke()
	T.begin_path()
	T.arc(8, 8, 6.4, 0.44, 2.64)
	T.stroke()
	T.fill_style = Color("#a8d878")
	for q: Array in [[13.9, 7.0, 15.4, 3.4, 11.2, 4.4], [2.1, 9.0, 0.6, 12.6, 4.8, 11.6]]:
		T.begin_path()
		T.move_to(q[0], q[1])
		T.line_to(q[2], q[3])
		T.line_to(q[4], q[5])
		T.close_path()
		T.fill()


static func _heart(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = T.linear_gradient(0, 2, 0, 14).add_stop(0, Color("#f0665a")).add_stop(1, Color("#a02420"))
	T.begin_path()
	T.move_to(8, 14.4)
	T.bezier_to(-1.5, 8.0, 1.6, 0.6, 8, 4.6)
	T.bezier_to(14.4, 0.6, 17.5, 8.0, 8, 14.4)
	T.fill()


static func _gear(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = T.linear_gradient(0, 1, 0, 15).add_stop(0, Color("#c4ccd2")).add_stop(1, Color("#6a7278"))
	for i in 8:
		T.save()
		T.translate(8, 8)
		T.rotate(i * PI / 4.0)
		T.fill_rect(-1.4, -7.4, 2.8, 4.0)
		T.restore()
	T.begin_path()
	T.arc(8, 8, 5.2, 0, TAU)
	T.fill()
	T.fill_style = Color("#1a2016")
	T.begin_path()
	T.arc(8, 8, 2.2, 0, TAU)
	T.fill()


static func _swords(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	for sx: float in [1.0, -1.0]:
		T.save()
		T.translate(8, 8)
		T.scale(sx, 1.0)
		T.rotate(PI / 4.0)
		T.fill_style = T.linear_gradient(-1, 0, 1, 0).add_stop(0, Color("#eef2f4")).add_stop(1, Color("#8a9298"))
		T.begin_path()
		T.move_to(-1.0, 3.4)
		T.line_to(-1.0, -7.0)
		T.line_to(0.0, -9.0)
		T.line_to(1.0, -7.0)
		T.line_to(1.0, 3.4)
		T.close_path()
		T.fill()
		T.fill_style = Color("#c8a040")
		T.fill_rect(-2.6, 3.2, 5.2, 1.3)
		T.fill_style = Color("#6a4424")
		T.fill_rect(-0.8, 4.4, 1.6, 3.8)
		T.restore()


static func _arrow(T: VecCanvas, col: Color, pts: Array) -> void:
	T.fill_style = col
	T.begin_path()
	for i in pts.size():
		var p: Vector2 = pts[i]
		if i == 0:
			T.move_to(p.x, p.y)
		else:
			T.line_to(p.x, p.y)
	T.close_path()
	T.fill()


static func _exit(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#5a4630")
	T.fill_rect(1.5, 1.2, 7.4, 13.6)
	T.fill_style = Color("#0c100a")
	T.fill_rect(2.8, 2.5, 4.8, 12.3)
	_arrow(T, Color("#a8d878"), [Vector2(5.2, 6.8), Vector2(10.4, 6.8), Vector2(10.4, 4.2), Vector2(15.2, 8.0), Vector2(10.4, 11.8), Vector2(10.4, 9.2), Vector2(5.2, 9.2)])


static func _stairs(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_arrow(T, Color("#b8bcae"), [Vector2(1, 15), Vector2(1, 11.6), Vector2(5, 11.6), Vector2(5, 8.4), Vector2(9, 8.4), Vector2(9, 5.2), Vector2(15, 5.2), Vector2(15, 15)])
	_arrow(T, Color("#a8d878"), [Vector2(1.4, 7.0), Vector2(5.2, 3.4), Vector2(3.6, 1.8), Vector2(8.4, 1.0), Vector2(7.6, 5.8), Vector2(6.4, 4.6), Vector2(2.6, 8.2)])


static func _jump(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_arrow(T, Color("#a8d878"), [Vector2(8, 1), Vector2(13.4, 7), Vector2(10, 7), Vector2(10, 11.6), Vector2(6, 11.6), Vector2(6, 7), Vector2(2.6, 7)])
	T.fill_style = Color("#b8bcae")
	T.fill_rect(2.5, 13.2, 11, 1.8)


static func _swap(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_arrow(T, Color("#a8d878"), [Vector2(1, 4.2), Vector2(10, 4.2), Vector2(10, 1.4), Vector2(15, 5.4), Vector2(10, 9.0), Vector2(10, 6.6), Vector2(1, 6.6)])
	_arrow(T, Color("#c8a94a"), [Vector2(15, 9.6), Vector2(6, 9.6), Vector2(6, 7.0), Vector2(1, 10.8), Vector2(6, 14.6), Vector2(6, 12.0), Vector2(15, 12.0)])


static func _melee(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(PI / 4.0)
	T.fill_style = T.linear_gradient(-1.6, 0, 1.6, 0).add_stop(0, Color("#eef2f4")).add_stop(1, Color("#8a9298"))
	T.begin_path()
	T.move_to(-1.6, 2.6)
	T.line_to(-1.6, -5.4)
	T.quad_to(-1.4, -8.0, 1.6, -9.4)
	T.line_to(1.6, 2.6)
	T.close_path()
	T.fill()
	T.fill_style = Color("#6a6e72")
	T.fill_rect(-2.6, 2.4, 5.2, 1.2)
	T.fill_style = Color("#5a4028")
	T.fill_rect(-1.3, 3.6, 2.6, 5.2)
	T.restore()


static func _eye(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#dfe6d2")
	T.begin_path()
	T.move_to(0.8, 8)
	T.quad_to(8, 0.8, 15.2, 8)
	T.quad_to(8, 15.2, 0.8, 8)
	T.fill()
	for q: Array in [[3.2, "#4a7a3a"], [1.5, "#10140c"]]:
		T.fill_style = Color(str(q[1]))
		T.begin_path()
		T.arc(8, 8, q[0], 0, TAU)
		T.fill()


static func _boots(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	_arrow(T, Color("#7a5a38"), [Vector2(4, 1.4), Vector2(9.6, 1.4), Vector2(9.6, 8.0), Vector2(14.8, 10.4), Vector2(14.8, 13.0), Vector2(4, 13.0)])
	T.fill_style = Color("#2a2018")
	T.fill_rect(3.6, 12.8, 11.4, 1.9)
	T.fill_style = Color("#d8c8a0")
	for y: float in [3.4, 5.4, 7.4]:
		T.fill_rect(7.2, y, 2.4, 0.7)


static func _clock(T: VecCanvas, w: float, h: float) -> void:
	_s(T, w, h)
	T.fill_style = Color("#d8dcc8")
	T.begin_path()
	T.arc(8, 8, 6.4, 0, TAU)
	T.fill()
	T.stroke_style = Color("#6a7058")
	T.line_width = 1.4
	T.begin_path()
	T.arc(8, 8, 6.4, 0, TAU)
	T.stroke()
	T.stroke_style = Color("#1e2418")
	T.line_width = 1.2
	T.begin_path()
	T.move_to(8, 3.8)
	T.line_to(8, 8)
	T.line_to(11, 9.6)
	T.stroke()
