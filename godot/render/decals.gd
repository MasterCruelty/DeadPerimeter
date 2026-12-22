class_name Decals
## What a fight leaves on the ground: blood and casings. A ring of the
## last Gfx.decals() marks, all cut from one texture, so drawing them is
## one batch. Purely visual: fed from the effects the simulation emits,
## never saved, gone when the next world view starts (reset()).

const CELL := 64
const BLOOD_KINDS := 6
const CASINGS := 2

static var _tex: Texture2D
## Each: [kind, x, y, width, height, flip, colour]
static var _marks: Array[Array] = []
static var _next: int = 0
static var _seen: Dictionary[int, bool] = {}


static func reset() -> void:
	_marks.clear()
	_seen.clear()
	_next = 0


static func count() -> int:
	return _marks.size()


static func _add(kind: int, x: float, y: float, w: float, h: float, flip: bool, col: Color) -> void:
	var m := [kind, x, y, w, h, flip, col]
	var cap := Gfx.decals()
	if _marks.size() < cap:
		_marks.append(m)
		return
	_next = (_next + 1) % cap
	_marks[_next] = m


## A splash on the ground at (x, y); `s` is its size in logical units.
static func blood(x: float, y: float, s: float, seed: int, acid: bool = false) -> void:
	_add(absi(seed) % BLOOD_KINDS, x, y, s, s * 0.3, seed & 8 != 0, Color(0.36, 0.55, 0.16, 0.7) if acid else Color(1, 1, 1, 0.85))


static func casing(x: float, y: float, seed: int, s: float = 1.0) -> void:
	_add(BLOOD_KINDS + absi(seed) % CASINGS, x, y, 5.0 * s, 2.6 * s, seed & 2 != 0, Color.WHITE)


## True the first time an effect is seen (its start time and place).
static func first_seen(e: Dictionary) -> bool:
	var id := int(float(e["at"]) * 8.0) * 100003 + int(float(e["x"]) * 16.0) * 31 + int(float(e["y"]) * 16.0)
	if _seen.has(id):
		return false
	if _seen.size() > 600:
		_seen.clear()
	_seen[id] = true
	return true


static func draw(ci: CanvasItem, view: Transform2D) -> void:
	if _marks.is_empty():
		return
	var tex := _texture()
	ci.draw_set_transform_matrix(view)
	for m: Array in _marks:
		var w: float = m[3]
		var h: float = m[4]
		var src := Rect2(int(m[0]) * CELL, 0, CELL, CELL)
		if m[5]:
			src = Rect2(src.position.x + CELL, 0, -CELL, CELL)
		ci.draw_texture_rect_region(tex, Rect2(float(m[1]) - w / 2.0, float(m[2]) - h / 2.0, w, h), src, m[6])


static func _texture() -> Texture2D:
	if _tex != null:
		return _tex
	var n := BLOOD_KINDS + CASINGS
	var img := SpriteCache.render(Rect2(0, 0, n * CELL, CELL), func(g: VecCanvas) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 77
		for k in BLOOD_KINDS:
			var c := Vector2(k * CELL + CELL / 2.0, CELL / 2.0)
			# A ragged pool, drops thrown to one side, a wet highlight.
			g.fill_style = Color("#3c0605")
			g.begin_path()
			var a0 := 13.0 + k % 3 * 2.0
			for i in 22:
				var t := i / 22.0 * TAU
				var rr := a0 * (0.72 + r.randf() * 0.5)
				g.line_to(c.x + cos(t) * rr * 1.15, c.y + sin(t) * rr)
			g.close_path()
			g.fill()
			for i in 16:
				var t := r.randf_range(-0.7, 0.7) + (PI if i % 5 == 0 else 0.0)
				var d := r.randf_range(14.0, 27.0)
				g.begin_path()
				g.ellipse(c.x + cos(t) * d, c.y + sin(t) * d, r.randf_range(0.8, 3.2), r.randf_range(0.6, 1.8), t, 0.0, TAU)
				g.fill()
			g.fill_style = Paint.rgba(116, 18, 14, 0.55)
			g.begin_path()
			g.ellipse(c.x - 2.0, c.y - 2.0, a0 * 0.62, a0 * 0.4, 0.2, 0.0, TAU)
			g.fill()
		for k in CASINGS:
			var c := Vector2((BLOOD_KINDS + k) * CELL + CELL / 2.0, CELL / 2.0)
			g.save()
			g.translate(c.x, c.y)
			g.rotate(0.5 * k)
			g.fill_style = Paint.OUTLINE
			g.fill_rect(-28, -14, 56, 28)
			g.fill_style = g.linear_gradient(0, -11, 0, 11).add_stop(0.0, Color("#c8a050")).add_stop(0.35, Color("#94702c")).add_stop(1.0, Color("#3e2c10"))
			g.fill_rect(-25, -11, 50, 22)
			g.fill_style = Color("#1a1208")
			g.fill_rect(18, -11, 7, 22)
			g.restore(), 1.0)
	_tex = ImageTexture.create_from_image(img)
	return _tex
