class_name Logo
extends Control
## DEAD PERIMETER in our own stencil letters: plate steel, worn, with
## barbed wire between the two words and claw marks through the first.
## Painted once per size (SpriteCache).

## The lockup's own space.
const BOX := Vector2(200, 92)
const G := 0.9    # the stencil's bridges
const TH := 3.3   # thickness of the strokes

var _t: float = 0.0


func _init() -> void:
	name = "Logo"
	mouse_filter = MOUSE_FILTER_IGNORE


## Width asked for; the height follows.
func fit(w: float) -> void:
	custom_minimum_size = Vector2(w, w * BOX.y / BOX.x)
	queue_redraw()


func _draw() -> void:
	var s := Vector2(size.x, size.x * BOX.y / BOX.x)
	if s.x < 10.0:
		return
	var f := SpriteCache.frame("logo|%d" % roundi(s.x), Rect2(Vector2.ZERO, s), func(g: VecCanvas) -> void:
		g.scale(s.x / BOX.x, s.y / BOX.y)
		paint(g), 1.0)
	draw_texture_rect(f.tex, Rect2(Vector2.ZERO, s), false)


static func _r(x: float, y: float, w: float, h: float, cut: float = 0.5) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x + cut, y), Vector2(x + w, y), Vector2(x + w, y + h - cut), Vector2(x + w - cut, y + h), Vector2(x, y + h), Vector2(x, y + cut)])


static func _pts(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, a.size(), 2):
		out.append(Vector2(a[i], a[i + 1]))
	return out


## A letter as polygons in a box 14 high, with its width.
static func glyph(c: String) -> Array:
	var i := TH + G
	match c:
		"D": return [10.0, [_r(0, 0, TH, 14), _pts([i, 0, 7, 0, 10, 3, 10, 11, 7, 14, i, 14, i, 14 - TH, 5.8, 14 - TH, 10 - TH, 9.8, 10 - TH, 4.2, 5.8, TH, i, TH])]]
		"E": return [9.0, [_r(0, 0, TH, 14), _r(i, 0, 9 - i, TH), _r(i, 5.5, 8 - i, 2.9), _r(i, 14 - TH, 9 - i, TH)]]
		"A": return [10.4, [_pts([0, 14, 0, 3, 3, 0, 4.8, 0, 4.8, TH, 4.2, TH, TH, 4.3, TH, 14]), _pts([10.4, 14, 10.4, 3, 7.4, 0, 5.6, 0, 5.6, TH, 6.2, TH, 10.4 - TH, 4.3, 10.4 - TH, 14]), _r(TH + 0.5, 7.8, 10.4 - TH * 2 - 1.0, 2.7, 0.3)]]
		"P", "R":
			var out := [_r(0, 0, TH, 14), _pts([i, 0, 7.4, 0, 10, 2.6, 10, 6.4, 7.4, 9, i, 9, i, 6.1, 6, 6.1, 6.7, 5.4, 6.7, 3.6, 6, 2.9, i, 2.9])]
			if c == "R":
				out.append(_pts([4.6, 9.8, 7.9, 9.8, 10.3, 14, 6.7, 14]))
			return [10.0, out]
		"I": return [TH, [_r(0, 0, TH, 14)]]
		"M": return [12.6, [_r(0, 0, TH, 14), _r(12.6 - TH, 0, TH, 14), _pts([i, 0, 6.3, 4.8, 12.6 - i, 0, 12.6 - i, 4.6, 6.3, 9.8, i, 4.6])]]
		"T": return [10.0, [_r(0, 0, 4.6, TH), _r(5.4, 0, 4.6, TH), _r(5 - TH / 2, TH + G, TH, 14 - TH - G)]]
	return [5.0, []]


## The polygons of a word, `w` wide, its top left at `o`.
static func _word(text: String, o: Vector2, w: float, h: float, gap: float) -> Array:
	var total := -gap
	for c in text:
		total += float(glyph(c)[0]) + gap
	var k := Vector2(w / total, h / 14.0)
	var out := []
	var x := 0.0
	for c in text:
		var gl := glyph(c)
		for p: PackedVector2Array in gl[1]:
			var q := PackedVector2Array()
			for v in p:
				q.append(o + (v + Vector2(x, 0)) * k)
			out.append(q)
		x += float(gl[0]) + gap
	return out


static func _path(g: VecCanvas, polys: Array, d: Vector2 = Vector2.ZERO) -> void:
	g.begin_path()
	for p: PackedVector2Array in polys:
		g.move_to(p[0].x + d.x, p[0].y + d.y)
		for i in range(1, p.size()):
			g.line_to(p[i].x + d.x, p[i].y + d.y)
		g.close_path()


static func paint(g: VecCanvas) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 30
	var dead := _word("DEAD", Vector2(6, 4), 188, 46, 2.0)
	var peri := _word("PERIMETER", Vector2(6, 63), 188, 24, 1.9)
	for w: Array in [[dead, 4.0, 50.0, 1.0], [peri, 63.0, 87.0, 0.6]]:
		var polys: Array = w[0]
		var y0: float = w[1]
		var y1: float = w[2]
		var u: float = w[3]
		# Its shadow on the night, the thickness of the plate, the face.
		g.line_join = "round"
		_path(g, polys, Vector2(1.6, 2.4) * u)
		g.fill_style = Color(0, 0, 0, 0.6)
		g.stroke_style = Color(0, 0, 0, 0.45)
		g.line_width = 4.6 * u
		g.stroke()
		g.fill()
		_path(g, polys)
		g.stroke_style = Color("#0a1206")
		g.line_width = 3.0 * u
		g.stroke()
		_path(g, polys, Vector2(0, 1.5 * u))
		g.fill_style = Color("#1c3410")
		g.fill()
		_path(g, polys)
		g.fill_style = g.linear_gradient(0, y0, 0, y1).add_stop(0, Color("#dcf2b4")).add_stop(0.30, Color("#97d455")).add_stop(0.62, Color("#5f9c34")).add_stop(1, Color("#2f5a1c"))
		g.fill()
		g.save()
		_path(g, polys)
		g.clip()
		# Paint worn through to the steel, rust running down.
		for i in 46:
			var p := Vector2(rnd.randf_range(4, 196), rnd.randf_range(y0, y1))
			g.fill_style = Color(0.10, 0.15, 0.07, rnd.randf_range(0.15, 0.5)) if i % 3 else Color(0.42, 0.22, 0.08, 0.38)
			g.begin_path()
			g.ellipse(p.x, p.y, rnd.randf_range(0.4, 2.6) * u, rnd.randf_range(0.3, 1.3) * u, rnd.randf() * PI, 0, TAU)
			g.fill()
		g.line_cap = "round"
		for i in 30:
			var p := Vector2(rnd.randf_range(4, 196), rnd.randf_range(y0, y1))
			var l := rnd.randf_range(2.0, 9.0) * u
			g.stroke_style = Color(0.92, 1.0, 0.8, 0.32) if i % 2 else Color(0.05, 0.09, 0.03, 0.45)
			g.line_width = rnd.randf_range(0.2, 0.5) * u
			g.begin_path()
			g.move_to(p.x, p.y)
			g.line_to(p.x + l, p.y - l * rnd.randf_range(0.2, 0.9))
			g.stroke()
		for i in 9:
			var x := rnd.randf_range(6, 194)
			var y := rnd.randf_range(y0, lerpf(y0, y1, 0.5))
			g.fill_style = g.linear_gradient(0, y, 0, y + 16.0 * u).add_stop(0, Color(0.36, 0.17, 0.05, 0.55)).add_stop(1, Color(0.36, 0.17, 0.05, 0.0))
			g.fill_rect(x, y, rnd.randf_range(0.5, 1.3) * u, 16.0 * u)
		g.restore()
		_path(g, polys, Vector2(0, 0.35 * u))
		g.stroke_style = Color(0.95, 1.0, 0.84, 0.35)
		g.line_width = 0.35 * u
		g.stroke()
	# Four fingers dragged across the word.
	for q: Array in [[118.0, 0.0, 88.0, 50.0, 2.2], [128.0, -1.0, 99.0, 55.0, 2.9], [139.0, 1.0, 111.0, 54.0, 2.5], [149.0, 5.0, 125.0, 49.0, 1.7]]:
		var a := Vector2(q[0], q[1])
		var b := Vector2(q[2], q[3])
		var w: float = q[4]
		var n := (b - a).orthogonal().normalized()
		var bow := n * 2.6
		for e: Array in [[w + 1.1, Color("#8a1d12")], [w, Color("#0b1108")]]:
			var h: float = float(e[0]) / 2.0
			g.fill_style = e[1]
			g.begin_path()
			g.move_to(a.x, a.y)
			g.quad_to((a + (b - a) * 0.45 + bow + n * h).x, (a + (b - a) * 0.45 + bow + n * h).y, b.x, b.y)
			g.quad_to((a + (b - a) * 0.55 + bow - n * h).x, (a + (b - a) * 0.55 + bow - n * h).y, a.x, a.y)
			g.fill()
	# Barbed wire between the words.
	for q: Array in [[1.7, Color("#070a06")], [0.75, Color("#a4aca0")]]:
		g.stroke_style = q[1]
		g.line_width = q[0]
		for ph: float in [0.0, PI]:
			g.begin_path()
			for i in 101:
				var x := 1.0 + i * 1.98
				var y := 56.6 + sin(x * 0.42 + ph) * 0.95 + sin(x * 0.05) * 0.9
				if i == 0:
					g.move_to(x, y)
				else:
					g.line_to(x, y)
			g.stroke()
		g.begin_path()
		for i in 13:
			var x := 9.0 + i * 15.2
			var y := 56.6 + sin(x * 0.05) * 0.9
			g.move_to(x - 2.6, y - 3.0)
			g.line_to(x + 2.6, y + 3.0)
			g.move_to(x + 2.4, y - 3.2)
			g.line_to(x - 2.4, y + 2.8)
		g.stroke()
