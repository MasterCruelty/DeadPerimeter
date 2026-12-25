class_name Zombies
## Zombie actors (from src/render/actors/zombies.js, repainted): the
## humanoid rig of the survivors with rotting skin, torn clothes and
## glowing eyes. The kinds, archetypes, variant numbers and who gets
## which look are those of the React build; builds, wounds and movement
## are its own: every walker variant has a damage (WOUNDS) and a gait
## (GAITS), and each type its proportions, so they tell apart by outline
## and by the way they move. Whole poses (arms included) are cached
## frames; the fall is painted too (FR.fall), not a turned sprite.


## The face of the dead over Humanoid's skull outline ("dead" looks): a lit
## brow and cheekbone over black hollows, a small burning eye deep in its
## pit, gums drawn back from long teeth. o picks what makes it its own:
## bone (cheek torn open), nojaw, skull (scalp gone), bloat (swollen, small
## eyes), scream (mouth split to the ear), acid (green, melted), tusk
## (underbite), mask (a stitched hide over the face).
static func face(eye: Color = Color("#ff3a1c"), o: Dictionary = {}) -> Callable:
	return func(g: VecCanvas, R: float, expr: Dictionary) -> void:
		var open: float = expr.get("open", 0.4)
		var out: bool = expr.get("dead", false)
		var p := func(x: float, y: float) -> Vector2: return Vector2(x * R, y * R)
		var q := func(cx: float, cy: float, x: float, y: float) -> Vector4: return Vector4(cx * R, cy * R, x * R, y * R)
		var wide: bool = o.get("scream", false)
		# Livid patches, veins at the temple.
		Humanoid._fill(g, [p.call(-0.9, -0.5), q.call(-0.4, -1.0, -0.1, -0.6), q.call(-0.3, -0.2, -0.9, -0.5)], Paint.rgba(48, 30, 44, 0.32))
		Humanoid._fill(g, [p.call(-0.9, 0.1), q.call(-0.5, 0.0, -0.4, 0.4), q.call(-0.7, 0.5, -0.9, 0.1)], Paint.rgba(34, 40, 20, 0.4))
		var vein := Paint.rgba(40, 30, 50, 0.5)
		Humanoid._curve(g, p.call(0.06, -0.5), p.call(0.2, -0.72), p.call(0.14, -0.94), vein, R * 0.05)
		Humanoid._curve(g, p.call(0.14, -0.7), p.call(0.3, -0.76), p.call(0.4, -0.92), vein, R * 0.04)
		if o.get("skull", false):
			# Scalp split to the bone, a crack in it.
			Humanoid._fill(g, [p.call(-0.5, -0.98), q.call(0.0, -1.16, 0.42, -0.96), p.call(0.3, -0.72), p.call(0.08, -0.8), p.call(-0.1, -0.62), p.call(-0.3, -0.78)], Color("#5a1512"))
			Humanoid._fill(g, [p.call(-0.36, -0.98), q.call(0.0, -1.1, 0.32, -0.94), p.call(0.22, -0.8), p.call(0.06, -0.88), p.call(-0.1, -0.74), p.call(-0.24, -0.86)], Color("#cbbf9c"))
			Humanoid._curve(g, p.call(-0.1, -1.02), p.call(0.06, -0.94), p.call(0.0, -0.8), Paint.rgba(30, 14, 8, 0.9), R * 0.05)
		# Hollow cheek behind the teeth, lit cheekbone above it.
		Humanoid._fill(g, [p.call(-0.02, 0.2), q.call(0.36, 0.2, 0.56, 0.44), q.call(0.5, 0.8, 0.16, 0.9), q.call(-0.06, 0.6, -0.02, 0.2)], Paint.rgba(14, 10, 8, 0.16 if o.get("bloat", false) else 0.5))
		Humanoid._curve(g, p.call(0.0, 0.14), p.call(0.4, 0.06), p.call(0.8, 0.26), Paint.rgba(236, 232, 200, 0.34), R * 0.13)
		# The pit of the eye under a hard brow.
		Humanoid._fill(g, [p.call(0.28, -0.34), q.call(0.6, -0.5, 1.0, -0.3), p.call(0.88, -0.02), q.call(0.62, 0.16, 0.36, 0.0)], Color("#0c0504"))
		Humanoid._curve(g, p.call(0.24, -0.42), p.call(0.62, -0.6), p.call(1.0, -0.32), Paint.rgba(236, 232, 200, 0.3), R * 0.12)
		Humanoid._curve(g, p.call(0.28, -0.3), p.call(0.62, -0.44), p.call(0.96, -0.2), Paint.rgba(0, 0, 0, 0.8), R * 0.13)
		if out:
			Humanoid._fill(g, [p.call(0.52, -0.1), q.call(0.66, -0.24, 0.8, -0.1), q.call(0.66, 0.02, 0.52, -0.1)], Color("#8c8672"))
		else:
			var c: Vector2 = p.call(0.68, -0.13)
			g.fill_style = g.radial_gradient(c.x, c.y, 0.0, c.x, c.y, R * 0.42).add_stop(0.0, Color(eye, 0.75)).add_stop(0.4, Color(eye, 0.25)).add_stop(1.0, Color(eye, 0.0))
			g.fill_rect(c.x - R * 0.42, c.y - R * 0.42, R * 0.84, R * 0.84)
			var ew := 0.12 if o.get("bloat", false) else 0.16
			Humanoid._fill(g, [p.call(0.68 - ew, -0.16), q.call(0.68, -0.3, 0.68 + ew, -0.08), q.call(0.68, 0.02, 0.68 - ew, -0.16)], eye)
			Humanoid._fill(g, [p.call(0.66, -0.16), q.call(0.7, -0.22, 0.76, -0.12), q.call(0.7, -0.08, 0.66, -0.16)], Paint.rgba(255, 244, 210, 1.0))
		# Nose rotted to a hole.
		Humanoid._fill(g, [p.call(0.84, 0.08), p.call(1.0, 0.14), p.call(0.92, 0.32), p.call(0.8, 0.28)], Color("#120605"))
		if o.get("mask", false):
			_hide_mask(g, R, eye, out)
		var y0 := 0.46
		if o.get("nojaw", false):
			# Nothing under the upper teeth but the throat.
			Humanoid._fill(g, [p.call(0.06, 0.4), p.call(1.06, 0.44), p.call(1.02, 0.6), p.call(0.5, 0.68), p.call(0.1, 0.86), p.call(-0.16, 0.7)], Color("#4a100e"))
			Humanoid._fill(g, [p.call(0.1, 0.56), p.call(0.5, 0.58), p.call(0.1, 0.8), p.call(-0.04, 0.7)], Color("#150303"))
			_teeth(g, R, 0.24, 1.02, y0, 7, 0.2, 1.0)
			return
		var y1 := 0.68 + open * 0.52
		var x0 := -0.06 if wide or o.get("bone", false) else 0.22
		# Lips gone: dark mouth, gums, teeth above and below.
		Humanoid._fill(g, [p.call(x0, y0 + 0.1), q.call(0.6, y0 - 0.16, 1.08, y0 - 0.06), p.call(1.02, y0 + 0.14), p.call(0.98 - open * 0.12, y1 + 0.08), q.call(0.5, y1 + 0.12, x0, y0 + 0.1)], Color("#5c1a16"))
		Humanoid._fill(g, [p.call(x0 + 0.08, y0 + 0.12), q.call(0.6, y0 - 0.02, 1.02, y0 + 0.06), p.call(0.94 - open * 0.12, y1 - 0.02), q.call(0.5, y1, x0 + 0.08, y0 + 0.12)], Color("#140303"))
		_teeth(g, R, x0 + 0.12, 1.03, y0, 6 if x0 > 0.0 else 8, 0.19, 1.0)
		_teeth(g, R, x0 + 0.24, 0.96 - open * 0.12, y1 + 0.04, 5 if x0 > 0.0 else 6, 0.16, -1.0)
		if o.get("tusk", false):
			for x: float in [0.62, 0.88]:
				Humanoid._fill(g, [p.call(x, y1 + 0.1), q.call(x + 0.02, y0 + 0.1, x + 0.12, y0 - 0.12), q.call(x + 0.18, y0 + 0.2, x + 0.16, y1 + 0.1)], Color("#d8cca4"))
				Humanoid._curve(g, p.call(x, y1 + 0.1), p.call(x + 0.02, y0 + 0.1), p.call(x + 0.12, y0 - 0.12), Paint.rgba(20, 8, 4, 0.8), R * 0.05)
		# Skin still bridging the open cheek.
		if open > 0.3:
			for x: float in [x0 + 0.1, x0 + 0.22]:
				Humanoid._curve(g, p.call(x, y0 + 0.06), p.call(x - 0.04, (y0 + y1) / 2.0), p.call(x + 0.06, y1), Color("#6e201a"), R * 0.07)
		# What ran down the chin: blood, or acid that glows.
		var run := Paint.rgba(150, 230, 60, 0.9) if o.get("acid", false) else Paint.rgba(112, 10, 8, 0.92)
		Humanoid._fill(g, [p.call(0.5, y1 + 0.02), p.call(0.96 - open * 0.12, y1), p.call(0.9, y1 + 0.46), p.call(0.82, y1 + 0.2), p.call(0.74, y1 + 0.56), p.call(0.66, y1 + 0.16), p.call(0.58, y1 + 0.3)], run)
		Humanoid._curve(g, p.call(0.72, y1 + 0.06), p.call(0.72, y1 + 0.2), p.call(0.74, y1 + 0.4), Color(1, 0.8, 0.7, 0.4), R * 0.05)


## A row of uneven teeth from x0 to x1 (units of R) hanging from y (dir 1)
## or standing on it (dir -1).
static func _teeth(g: VecCanvas, R: float, x0: float, x1: float, y: float, n: int, l: float, dir: float) -> void:
	var step := (x1 - x0) / n
	for i in n:
		var x := x0 + i * step
		var k: float = l * [1.0, 0.72, 1.25, 0.9, 1.1, 0.6, 1.2, 0.8][(i * 3 + (0 if dir > 0.0 else 1)) % 8]
		Humanoid._fill(g, [Vector2(x, y) * R, Vector2(x + step * 0.84, y - 0.02) * R, Vector2(x + step * 0.62, y + k * dir) * R, Vector2(x + step * 0.3, y + k * dir * 0.94) * R], Color("#ddcfa4") if i % 3 else Color("#b8a474"))


## THE BUTCHER's face: someone else's skin, sewn on.
static func _hide_mask(g: VecCanvas, R: float, eye: Color, out: bool) -> void:
	var p := func(x: float, y: float) -> Vector2: return Vector2(x * R, y * R)
	var q := func(cx: float, cy: float, x: float, y: float) -> Vector4: return Vector4(cx * R, cy * R, x * R, y * R)
	Humanoid._fill(g, [p.call(0.02, -0.98), q.call(0.8, -1.02, 0.98, -0.4), p.call(0.9, -0.1), p.call(1.02, 0.18), p.call(0.92, 0.4), q.call(0.5, 0.34, 0.16, 0.5), q.call(-0.06, 0.0, 0.02, -0.98)], Color("#b08a68"))
	Humanoid._fill(g, [p.call(0.44, -0.24), q.call(0.68, -0.4, 0.92, -0.2), q.call(0.7, 0.08, 0.44, -0.24)], Color("#0c0504"))
	if not out:
		g.fill_style = eye
		g.begin_path()
		g.arc(R * 0.7, -R * 0.15, R * 0.11, 0.0, TAU)
		g.fill()
		g.fill_style = Color("#fff0d0")
		g.begin_path()
		g.arc(R * 0.73, -R * 0.17, R * 0.045, 0.0, TAU)
		g.fill()
	var thread := Color("#1a0e08")
	Humanoid._curve(g, p.call(0.02, -0.9), p.call(0.0, 0.1), p.call(0.16, 0.5), thread, R * 0.05)
	Humanoid._curve(g, p.call(0.5, -1.0), p.call(0.44, -0.7), p.call(0.6, -0.36), thread, R * 0.05)
	g.stroke_style = thread
	g.line_width = R * 0.055
	for i in 6:
		var y := -0.76 + i * 0.22
		Humanoid._seg(g, p.call(-0.1, y), p.call(0.14, y + 0.05))
	for i in 3:
		Humanoid._seg(g, p.call(0.38, -0.88 + i * 0.16), p.call(0.58, -0.84 + i * 0.16))
	Humanoid._curve(g, p.call(0.3, 0.1), p.call(0.5, 0.2), p.call(0.8, 0.12), Paint.rgba(60, 30, 20, 0.6), R * 0.06)


## A rip in the cloth: an irregular slit along `dir`, skin inside with a
## shaded lip, frayed ends.
static func _rip(g: VecCanvas, c: Vector2, dir: Vector2, l: float, w: float, skin: Color, seed: int) -> void:
	var u := dir.normalized()
	var v := Vector2(-u.y, u.x)
	var up: Array[Vector2] = []
	var dn: Array[Vector2] = []
	for i in 6:
		var t := i / 5.0
		var bow := sin(t * PI)
		var j := 0.35 * sin(seed * 2.1 + i * 2.7)
		up.append(c + u * (t - 0.5) * l - v * w * (bow * 0.6 + j * bow))
		dn.append(c + u * (t - 0.5) * l + v * w * (bow * 0.6 - 0.3 * sin(seed + i * 1.9) * bow))
	g.fill_style = Paint.shade(skin, -0.12)
	g.begin_path()
	for q in up:
		g.line_to(q.x, q.y)
	dn.reverse()
	for q in dn:
		g.line_to(q.x, q.y)
	g.close_path()
	g.fill()
	# Bruised skin inside, the cloth's shadow on it, threads across.
	var m := c + v * w * 0.1
	Humanoid._fill(g, [m - u * l * 0.3, Humanoid._q(m - v * w * 0.3, m + u * l * 0.26), Humanoid._q(m + v * w * 0.45, m - u * l * 0.3)], Paint.rgba(70, 26, 48, 0.4))
	g.stroke_style = Paint.rgba(10, 6, 4, 0.75)
	g.line_width = 0.8
	g.begin_path()
	for q in up:
		g.line_to(q.x, q.y)
	g.stroke()
	g.stroke_style = Paint.rgba(190, 180, 160, 0.4)
	g.line_width = 0.3
	for i in 2:
		var t := c + u * l * (-0.16 + 0.3 * i)
		Humanoid._seg(g, t - v * w * 0.5, t + v * w * 0.4 + u * 0.5)


static func _stain(g: VecCanvas, c: Vector2, r: float, a: float = 0.8) -> void:
	g.fill_style = g.radial_gradient(c.x, c.y, 0.0, c.x, c.y, r).add_stop(0.0, Paint.rgba(84, 6, 6, a)).add_stop(0.55, Paint.rgba(78, 6, 6, a * 0.7)).add_stop(1.0, Paint.rgba(70, 5, 5, 0.0))
	g.fill_rect(c.x - r, c.y - r, r * 2.0, r * 2.0)


## Torn shirt: skin showing through rips, blood stains, optional ribs.
## o: {skin, tears: [[v, u, w, h]...], ribs, stripes, suit, gut}
static func rags(o: Dictionary) -> Callable:
	return func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
		var skin: Color = o["skin"]
		if o.get("stripes") != null:
			g.stroke_style = o["stripes"]
			g.line_width = 1.1
			var u0 := 3.0
			while u0 < 22.0:
				Humanoid._seg(g, P.call(-10.0, u0), P.call(10.0, u0))
				u0 += 3.2
			g.stroke_style = Paint.rgba(0, 0, 0, 0.25)
			var v0 := -8.0
			while v0 < 10.0:
				Humanoid._seg(g, P.call(v0, 0.0), P.call(v0, 22.0))
				v0 += 4.0
		if o.get("suit", false):
			var a0: Vector2 = P.call(2.6, 21.6)
			var b0: Vector2 = P.call(6.0, 11.0)
			var c0: Vector2 = P.call(8.0, 21.0)
			g.fill_style = Color("#b8b4a6")
			g.begin_path()
			g.move_to(a0.x, a0.y)
			g.line_to(b0.x, b0.y)
			g.line_to(c0.x, c0.y)
			g.fill()
			g.stroke_style = Color("#6a1414")
			g.line_width = 1.6
			Humanoid._seg(g, P.call(5.5, 20.0), P.call(6.4, 8.0))
			g.stroke_style = Paint.rgba(0, 0, 0, 0.5)
			g.line_width = 0.8
			Humanoid._seg(g, P.call(2.4, 21.0), P.call(5.6, 10.0))
		var tears: Array = o.get("tears", [[3, 8, 3, 2.4], [-4, 14, 2.4, 3]])
		for i in tears.size():
			var t: Array = tears[i]
			_rip(g, P.call(float(t[0]), float(t[1])), Vector2(1.0, -0.7 if i % 2 else 0.5), (float(t[2]) + float(t[3])) * 1.35, float(t[3]) * 0.95, skin, i + int(t[1]))
		# Older stains: mud at the hem, dried blood on the chest.
		var mud: Vector2 = P.call(0.0, 1.0)
		g.fill_style = g.linear_gradient(mud.x, mud.y, mud.x, mud.y - 7.0).add_stop(0.0, Paint.rgba(24, 18, 10, 0.55)).add_stop(1.0, Paint.rgba(24, 18, 10, 0.0))
		g.fill_rect(mud.x - 14.0, mud.y - 8.0, 28.0, 12.0)
		_stain(g, P.call(5.0, 17.0), 6.5, 0.75)
		g.fill_style = Paint.rgba(78, 6, 6, 0.75)
		for d: Array in [[4.0, 16.0, 7.0], [5.6, 15.0, 5.0], [2.6, 15.6, 3.6]]:
			var q: Vector2 = P.call(float(d[0]), float(d[1]))
			g.fill_rect(q.x - 0.45, q.y, 0.9, float(d[2]))
		if o.get("ribs", false):
			# Chest laid open: ribs over dark flesh.
			var rc: Vector2 = P.call(3.0, 13.0)
			g.fill_style = Color("#3c0c0a")
			g.begin_path()
			for i in 9:
				var a := i / 9.0 * TAU
				var r := 0.82 if i % 2 else 1.08
				g.line_to(rc.x + cos(a) * 4.4 * r, rc.y + sin(a) * 5.0 * r)
			g.close_path()
			g.fill()
			g.line_cap = "round"
			for i in 4:
				var y := 9.6 + i * 2.1
				var r0: Vector2 = P.call(-0.6, y + 0.5)
				var r1: Vector2 = P.call(3.2, y + 1.0)
				var r2: Vector2 = P.call(6.4, y - 0.6)
				g.stroke_style = Color("#b8aa86")
				g.line_width = 1.0
				g.begin_path()
				g.move_to(r0.x, r0.y)
				g.quad_to(r1.x, r1.y, r2.x, r2.y)
				g.stroke()
				g.stroke_style = Paint.rgba(20, 6, 4, 0.6)
				g.line_width = 0.4
				g.begin_path()
				g.move_to(r0.x, r0.y + 0.6)
				g.quad_to(r1.x, r1.y + 0.6, r2.x, r2.y + 0.6)
				g.stroke()


# ── Headgear ───────────────────────────────────────────────────────

## Bull horns (THE OX), rooted at the temples and sweeping forward; the
## ring torn through the nose.
static func horns() -> Callable:
	return func(T: VecCanvas, _G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := Humanoid._head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		var q := func(cx: float, cy: float, x: float, y: float) -> Vector4: return Humanoid._q(P.call(cx, cy), P.call(x, y))
		Paint.shape(T, [P.call(0.4, -0.86), q.call(1.0, -1.1, 1.28, -1.9), q.call(1.5, -1.0, 0.72, -0.52)], Color("#8a7c5e"))
		Paint.shape(T, [P.call(-0.42, -0.62), q.call(-1.0, -1.0, -0.7, -1.62), q.call(-0.4, -2.2, 0.66, -2.34), q.call(-0.12, -1.86, -0.06, -1.4), q.call(-0.04, -1.0, 0.22, -0.72)], Color("#d2c49c"))
		Paint.shape(T, [P.call(-0.54, -0.72), q.call(-0.2, -0.98, 0.3, -0.8), q.call(0.34, -0.5, 0.2, -0.44), q.call(-0.2, -0.6, -0.5, -0.4)], Color("#4a3a2a"))
		Paint.detail(T, func(g: VecCanvas) -> void:
			for i in 4:
				Humanoid._curve(g, P.call(-0.62 - 0.05 * i + 0.1 * maxi(0, i - 2), -0.94 - i * 0.24), P.call(-0.4, -1.0 - i * 0.24), P.call(-0.08, -0.92 - i * 0.22), Paint.rgba(60, 40, 20, 0.6), 0.5)
			var c: Vector2 = P.call(1.0, 0.46)
			for e: Array in [[Paint.OUTLINE, 1.7], [Color("#d0a840"), 0.8]]:
				g.stroke_style = e[0]
				g.line_width = e[1]
				g.begin_path()
				g.arc(c.x, c.y, R * 0.3, 0.0, TAU)
				g.stroke())


## Riot helmet with a cracked visor (THE WARDEN).
static func riot_helmet(col: Color) -> Callable:
	var shell := Humanoid.helmet(col)
	return func(T: VecCanvas, G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
		shell.call(T, G, hx, hy, R, a)
		var L := Humanoid._head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.fill_style = Paint.rgba(120, 150, 170, 0.28)
			g.begin_path()
			for q: Vector2 in [P.call(0.3, -0.5), P.call(1.26, -0.56), P.call(1.4, 0.4), P.call(1.1, 0.56), P.call(0.9, 0.2), P.call(0.62, 0.5), P.call(0.34, 0.3)]:
				g.line_to(q.x, q.y)
			g.close_path()
			g.fill()
			g.stroke_style = Paint.rgba(190, 215, 230, 0.6)
			g.line_width = 0.5
			g.stroke()
			Humanoid._seg(g, P.call(0.9, 0.2), P.call(1.02, -0.4)))


static func hair_for(col: Color, style: String) -> Callable:
	return func(T: VecCanvas, G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := Humanoid._head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		if style == "veil":
			_veil(T, G, P, R, col)
			return
		var q := func(c: Vector2, p: Vector2) -> Vector4: return Humanoid._q(P.call(c.x, c.y), P.call(p.x, p.y))
		if style == "bald":
			# A few strands left on a split scalp.
			Paint.detail(T, func(g: VecCanvas) -> void:
				g.line_cap = "round"
				g.stroke_style = Paint.rgba(26, 18, 10, 0.85)
				g.line_width = 0.5
				for i in 4:
					Humanoid._seg(g, P.call(-0.86 + i * 0.12, -0.5 + i * 0.03), P.call(-1.24 + i * 0.1, 0.1 + 0.22 * (i % 2)))
				g.fill_style = Paint.rgba(80, 14, 12, 0.7)
				g.begin_path()
				var c: Vector2 = P.call(0.1, -0.8)
				g.ellipse(c.x, c.y, R * 0.3, R * 0.13, a + 0.2, 0.0, TAU)
				g.fill())
			return
		var pts: Array
		if style == "long":
			pts = [P.call(-0.5, 1.5), P.call(-0.74, 1.1), P.call(-0.92, 1.62), P.call(-1.14, 1.0), P.call(-1.42, 1.3), q.call(Vector2(-1.36, 0.3), Vector2(-1.16, -0.3)), q.call(Vector2(-1.04, -1.26), Vector2(0.05, -1.22)),
				q.call(Vector2(0.72, -1.16), Vector2(0.9, -0.52)), P.call(0.6, -0.7), P.call(0.5, -0.24), P.call(0.24, -0.62), P.call(0.06, 0.1), P.call(-0.16, -0.2), P.call(-0.3, 0.7), P.call(-0.44, 0.5)]
		else:
			pts = [P.call(-0.7, 0.5), P.call(-1.2, 0.34), q.call(Vector2(-1.16, -0.1), Vector2(-1.06, -0.4)), P.call(-1.24, -0.76), P.call(-0.8, -0.96), P.call(-0.7, -1.32), P.call(-0.24, -1.18), P.call(0.1, -1.44), P.call(0.34, -1.12),
				P.call(0.74, -1.1), P.call(0.66, -0.8), P.call(0.4, -0.86), P.call(0.24, -0.5), P.call(0.0, -0.74), P.call(-0.16, -0.24), P.call(-0.4, -0.4), P.call(-0.5, 0.2)]
		Paint.shape(T, pts, col)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.line_cap = "round"
			g.line_width = 0.4
			g.stroke_style = Color(Paint.shade(col, -0.5), 0.6)
			for i in 4:
				Humanoid._seg(g, P.call(-0.1 - i * 0.24, -1.0 + i * 0.12), P.call(-0.3 - i * 0.22, -0.4 + i * 0.16)))


## MOTHER's hair: a curtain to the breast, parted just enough for one eye.
static func _veil(T: VecCanvas, _G: Humanoid.Rig, P: Callable, R: float, col: Color) -> void:
	var q := func(cx: float, cy: float, x: float, y: float) -> Vector4: return Humanoid._q(P.call(cx, cy), P.call(x, y))
	Paint.shape(T, [P.call(-0.2, 2.6), P.call(-0.5, 2.0), P.call(-0.8, 3.0), P.call(-1.1, 2.1), P.call(-1.5, 2.6), q.call(-1.6, 0.6, -1.24, -0.3), q.call(-1.1, -1.34, 0.1, -1.3), q.call(1.02, -1.26, 1.12, -0.5),
		P.call(1.04, 0.0), P.call(0.96, -0.3), P.call(0.8, -0.5), P.call(0.5, -0.36), P.call(0.36, 0.3), P.call(0.42, 1.3), P.call(0.2, 0.9), P.call(0.1, 2.2)], col)
	Paint.detail(T, func(g: VecCanvas) -> void:
		for i in 7:
			var t := i / 6.0
			Humanoid._curve(g, P.call(0.3 - t * 0.9, -1.16 + t * 0.2), P.call(-0.3 - t * 0.9, -0.2), P.call(0.16 - t * 1.4, 1.5 + 0.6 * (i % 2)), Color(Paint.shade(col, -0.55 if i % 2 else 0.4), 0.6), R * 0.07)
		# A withered crown of flowers.
		for i in 5:
			var c: Vector2 = P.call(-0.8 + i * 0.4, -0.98 - 0.26 * sin(i * 0.8))
			g.fill_style = [Color("#7a2a3a"), Color("#4a4a2a"), Color("#8a6a4a")][i % 3]
			g.begin_path()
			g.arc(c.x, c.y, R * 0.19, 0.0, TAU)
			g.fill()
			g.fill_style = Color("#1c0e10")
			g.begin_path()
			g.arc(c.x, c.y, R * 0.07, 0.0, TAU)
			g.fill())


# ── Looks ──────────────────────────────────────────────────────────

const BOX := Rect2(-44, -80, 106, 94)
const BOX_DEAD := Rect2(-104, -58, 146, 80)
const BOX_FALL := Rect2(-104, -84, 164, 106)
## The same for the fall on the face.
const BOX_DEAD_F := Rect2(-42, -58, 146, 80)
const BOX_FALL_F := Rect2(-60, -84, 164, 106)
## idle: standing, head half up, up, half down, lolling, a twitch
## (idle_frame picks them). fall_b ends otherwise, fall_f goes on its face.
const FR := {walk = 16, attack = 9, idle = 6, feed = 6, fall = 6, fall_b = 6, fall_f = 6, fall_k = 6, crawl = 8, climb = 8}
## fall_k goes down on its knees first, then on its face: it ends as fall_f.
const FALLS := ["fall", "fall_b", "fall_f", "fall_k"]
const FACE_DOWN := ["fall_f", "fall_k", "crawl"]
## fall_b is the plain fall up to this frame.
const FALL_SPLIT := 3
const FALL_MS := 480.0
## What each walker variant lost, by variant number.
const WOUNDS := ["ribs", "stump", "jaw", "gut", "none", "neck", "stump_b", "bone"]
## How each walker variant moves: an even shuffle; a short stiff step on
## the bad leg; that leg trailing behind; the trunk thrown forward at
## every step.
const GAITS := ["shuffle", "limp", "drag", "lurch"]
const WALKER_VARIANTS := 24
## Each day uses a pool of 8 of the 24 walker variants (rotating), so a
## wave paints about as many frames while the days look different.
const POOL := 8
## Builds: eight neighbours in the variant list are eight different
## bodies, so a day's pool always has one of each. WOUNDS pairs up with
## them in the same order. dims: bone lengths; pose: how it carries itself.
const BODIES := [
	{limbK = 0.96, bulk = 0.0, hunch = 1.6, pose = {lean = 0.2, head = 0.2, arm = 1.35}},
	{limbK = 0.7, bulk = -2.3, hunch = 0.8, neckK = 0.62, skullShape = Vector2(5.7, 7.5), dims = {thigh = 13.2, shin = 13.2, torso = 20.0, upper = 12.0, fore = 12.0, neck = 4.4}, pose = {lean = 0.1, head = 0.34, arm = 0.3, gait = "limp"}},
	{limbK = 1.16, bulk = 2.8, belly = 6.6, chestOut = 1.2, hunch = 1.4, neckK = 1.3, skullShape = Vector2(6.9, 6.9), dims = {thigh = 11.2, shin = 11.4}, pose = {lean = 0.02, head = 0.16, arm = 0.75, gait = "waddle"}},
	{limbK = 0.88, bulk = -0.2, hunch = 6.0, neckK = 0.8, dims = {upper = 11.4, fore = 11.6}, pose = {lean = 0.7, head = -0.52, arm = 0.62, gait = "drag"}},
	{limbK = 1.14, bulk = 2.0, chestOut = 1.8, hunch = 2.6, neckK = 1.15, pose = {lean = 0.24, head = 0.06, arm = 1.15, gait = "lurch"}},
	{limbK = 0.84, bulk = -1.4, hunch = 2.4, neckK = 0.72, dims = {thigh = 10.8, shin = 10.8, torso = 17.4}, pose = {lean = 0.32, head = -0.16, arm = 1.6, gait = "shuffle"}},
	{limbK = 0.94, bulk = 0.4, hunch = 2.0, neckK = 0.7, pose = {lean = 0.16, head = 0.95, arm = 0.24, gait = "lurch"}},
	{limbK = 0.76, bulk = -1.8, hunch = 1.0, neckK = 0.66, dims = {torso = 19.6}, pose = {lean = -0.08, head = 0.5, arm = 1.0, gait = "drag"}},
]
const HAIR_COLS := ["#2a1c10", "#5a3a1a", "#141414", "#7a6040", "#8a8a80", "#3a2410"]
const ZSKINS := ["#aba288", "#5c7549", "#8f9a92", "#756a86", "#a08256", "#4c5c4a"]
const ARCHETYPES := [
	{shirts = ["#b8b2a0", "#8a8678", "#a89a7a"], pants = ["#3a4a66", "#2a3448"], tears = [[3, 8, 3.5, 2.6], [-3, 15, 2.6, 3]], ribs = true},
	{shirts = ["#7a2a24", "#2a4a7a", "#4a5a2a"], pants = ["#4a3a28", "#33333a"], stripes = "rgba(20,10,10,0.45)"},
	{shirts = ["#4a7a6a", "#4a6a8a"], pants = "same", barefoot = true},
	{shirts = ["#24262c", "#3a3a44"], pants = "same", suit = true},
	{shirts = ["#1d2a44"], pants = ["#1a1c24"], hat = "cop", badge = true},
	{shirts = ["#d86a1a", "#c8b020"], pants = ["#3a3a44", "#4a3e2e"], hat = "construction", hivis = true},
	{shirts = ["#4b5a3a", "#5a5a42"], pants = "same", hat = "soldier", camo = true},
	{shirts = ["#6a5a3a"], pants = ["#4a3e2a"], hat = "fire", hivis = true, coat = true},
	{shirts = ["#d8d4c8"], pants = ["#2a2a2a", "#3a3a44"], apron = true},
	{shirts = ["#6a6a66", "#3a3a3a", "#5a3a5a"], pants = ["#2c2c34", "#33415a"], hood = true},
]

static var pool_offset: int = 0
static var _looks: Dictionary[String, Dictionary] = {}


static func set_walker_pool(day: int) -> void:
	pool_offset = (maxi(1, day) * 5) % WALKER_VARIANTS


## Headgear that went through it all: grime, a split, dried blood.
static func _worn(hat: Callable) -> Callable:
	return func(T: VecCanvas, G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
		hat.call(T, G, hx, hy, R, a)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.translate(hx, hy)
			g.rotate(a)
			Humanoid._fill(g, [Vector2(-1.1, -0.3) * R, Humanoid._q(Vector2(-0.9, -1.1) * R, Vector2(-0.2, -1.2) * R), Humanoid._q(Vector2(-0.6, -0.8) * R, Vector2(-0.5, -0.24) * R)], Paint.rgba(20, 14, 8, 0.5))
			Humanoid._fill(g, [Vector2(0.1, -1.24) * R, Vector2(0.46, -1.16) * R, Vector2(0.5, -0.8) * R, Vector2(0.4, -0.86) * R, Vector2(0.36, -0.5) * R, Vector2(0.26, -0.8) * R, Vector2(0.16, -0.66) * R], Color("#5a0c0a", 0.9))
			Humanoid._curve(g, Vector2(-0.3, -1.2) * R, Vector2(-0.16, -0.9) * R, Vector2(-0.34, -0.66) * R, Color(0, 0, 0, 0.7), 0.5))


static func _hat(id: String) -> Callable:
	match id:
		"cop": return _worn(Humanoid.cap(Color("#1a2438"), Color("#050505"), true))
		"construction": return _worn(Humanoid.helmet(Color("#b08a26")))
		"soldier": return _worn(Humanoid.helmet(Color("#3a4628"), false, false, 4))
		_: return _worn(Humanoid.helmet(Color("#74221a")))


static func walker_variant(v: int) -> Dictionary:
	var A: Dictionary = ARCHETYPES[v % ARCHETYPES.size()]
	var r := Humanoid.hash_of("wv%d" % v)
	var shirts: Array = A["shirts"]
	var shirt: String = shirts[r % shirts.size()]
	var pants: String = shirt if A["pants"] is String else (A["pants"] as Array)[(r >> 3) % (A["pants"] as Array).size()]
	var style: String = ["short", "long", "bald", "short"][(r >> 5) & 3]
	var tears: Array = [[[3, 8, 3.5, 2.6], [-3, 15, 2.6, 3]], [[-2, 9, 2.4, 3.2]], [[4, 12, 3, 4], [-4, 5, 2, 2]], [[1, 16, 3.4, 2.4]]][(r >> 8) & 3]
	var W := A.duplicate()
	W.merge({shirt = shirt, pants = pants, hair = [HAIR_COLS[(r >> 10) % HAIR_COLS.size()], style], tears = A.get("tears", tears), tint = (r >> 13) % 6}, true)
	return W


static func _rgba(css: String) -> Color:
	var inner := css.substr(css.find("(") + 1, css.find(")") - css.find("(") - 1).split(",")
	return Color(float(inner[0]) / 255.0, float(inner[1]) / 255.0, float(inner[2]) / 255.0, float(inner[3]) if inner.size() > 3 else 1.0)


## Extra clothing marks of the archetypes on top of the rags.
static func archetype_detail(W: Dictionary, skin: Color) -> Callable:
	var o := W.duplicate()
	o["skin"] = skin
	if W.get("stripes") is String:
		o["stripes"] = _rgba(W["stripes"])
	var base := rags(o)
	return func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
		base.call(g, P, G)
		if W.get("hivis", false):
			g.stroke_style = Color("#d8d070") if W.get("coat", false) else Color("#e8e060")
			g.line_width = 1.7
			for u: float in [6.0, 15.0]:
				Humanoid._seg(g, P.call(-10.0, u), P.call(11.0, u))
		if W.get("apron", false):
			g.fill_style = Paint.rgba(206, 200, 184, 0.95)
			Humanoid._patch(g, P, -3.0, 0.0, 10.0, 15.0)
			g.stroke_style = Paint.rgba(60, 50, 36, 0.6)
			g.line_width = 0.6
			Humanoid._seg(g, P.call(-3.0, 0.0), P.call(-3.0, 15.0))
			Humanoid._seg(g, P.call(-3.0, 12.0), P.call(-9.0, 10.0))
			_stain(g, P.call(3.0, 8.0), 6.0, 0.85)
			_stain(g, P.call(6.0, 3.0), 4.0, 0.7)
		if W.get("badge", false):
			var b: Vector2 = P.call(4.0, 15.0)
			g.fill_style = Color("#dfb84a")
			g.begin_path()
			g.arc(b.x, b.y, 1.3, 0.0, TAU)
			g.fill()
		if W.get("camo", false):
			g.fill_style = Paint.rgba(30, 36, 20, 0.35)
			for vu: Vector2 in [Vector2(2, 6), Vector2(-4, 12), Vector2(5, 17)]:
				var c2: Vector2 = P.call(vu.x, vu.y)
				g.begin_path()
				g.ellipse(c2.x, c2.y, 3.0, 1.8, 0.5, 0.0, TAU)
				g.fill()


static func _rect_torso(skin: Color, a: Vector2, b: Vector2) -> Callable:
	return func(g: VecCanvas, P: Callable) -> void:
		g.fill_style = skin
		Humanoid._rect_pp(g, P.call(a.x, a.y), P.call(b.x, b.y))


## Builds of the named bosses: the butcher all belly, GOLIATH a tower, the
## warden stiff at attention, MOTHER thin-limbed round her womb, THE OX
## bent double behind its horns.
const BOSS_BODIES := {
	"THE BUTCHER": {limbK = 1.5, bulk = 4.4, belly = 9.5, hunch = 3.4, neckK = 2.3, dims = {thigh = 10.8, shin = 11.2, torso = 19.4, upper = 12.0, fore = 12.4}, pose = {lean = 0.1, head = 0.12, gait = "waddle", arm = 0.62}},
	"GOLIATH": {limbK = 1.62, bulk = 4.4, belly = 1.6, chestOut = 5.4, hunch = 6.4, dims = {thigh = 13.4, shin = 13.2, torso = 20.6, upper = 14.0, fore = 14.6}, pose = {lean = 0.28, head = 0.1, gait = "stomp"}},
	"THE WARDEN": {limbK = 1.36, bulk = 2.8, belly = 1.0, chestOut = 3.6, hunch = 2.0, neckK = 1.6, dims = {thigh = 13.0, shin = 13.0, torso = 20.4, upper = 12.4, fore = 12.4}, pose = {lean = 0.06, head = 0.14, gait = "stomp"}},
	"MOTHER": {limbK = 1.02, bulk = 1.6, belly = 11.0, chestOut = 1.0, hunch = 4.4, neckK = 1.0, armK = 1.0, dims = {thigh = 13.0, shin = 13.0, torso = 20.0, upper = 14.6, fore = 15.6}, pose = {lean = 0.18, head = 0.3, gait = "shuffle", arm = 1.0, reach = true}},
	"THE OX": {limbK = 1.6, bulk = 5.0, belly = 2.0, chestOut = 4.0, hunch = 8.4, neckK = 2.5, dims = {thigh = 11.6, shin = 11.4, torso = 20.4, upper = 13.4, fore = 13.6}, pose = {lean = 0.68, head = -0.56, gait = "stomp"}},
}


## The named mini-bosses each get a look (BOSS_LOOKS).
static func boss_look(name: String, skin: Color) -> Dictionary:
	match name:
		"THE BUTCHER":
			return {skin = Paint.mix(skin, Color("#9a8a7a"), 0.35), shirt = Color("#d8d0c0"), sleeves = "none", pants = Color("#2a2420"), belt = Color("#3a2214"), eye = Color("#ff2a10"), hair = [Color.BLACK, "bald"], prop = "cleaver", faceO = {mask = true}, extra = "hook",
				torso = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
					# Rubber apron with its straps, soaked down the front.
					g.fill_style = Color("#4e3220")
					Humanoid._patch(g, P, -2.0, -3.0, 16.0, 16.0)
					g.stroke_style = Color("#2a1a10")
					g.line_width = 1.3
					Humanoid._seg(g, P.call(-2.0, 16.0), P.call(-6.0, 23.0))
					Humanoid._seg(g, P.call(-2.0, 6.0), P.call(-15.0, 5.0))
					Humanoid._seg(g, P.call(-2.0, -3.0), P.call(-2.0, 16.0))
					for e: Array in [[4, 6, 9], [7, 12, 7], [1, 2, 6], [-7, 13, 5]]:
						_stain(g, P.call(float(e[0]), float(e[1])), float(e[2]), 0.95)}
		"GOLIATH":
			var sk := Paint.mix(skin, Color("#6a7a5a"), 0.2)
			return {skin = sk, shirt = Color("#3a4a66"), sleeves = "none", pants = Color("#3a4a66"), belt = Color("#2a3850"), eye = Color("#ffcc22"), hair = [Color("#3a2410"), "long"], prop = "chain", faceO = {tusk = true}, extra = "shackle",
				torso = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
					# Dungarees over a bare chest.
					g.fill_style = sk
					Humanoid._patch(g, P, -18.0, 12.5, 18.0, 30.0)
					_stain(g, P.call(6.0, 17.0), 7.0, 0.7)
					g.stroke_style = Color("#24324c")
					g.line_width = 2.4
					Humanoid._seg(g, P.call(-4.0, 14.0), P.call(-5.0, 23.0))
					Humanoid._seg(g, P.call(5.0, 14.0), P.call(6.0, 23.0))
					g.fill_style = Color("#c8b060")
					for vu: Vector2 in [Vector2(-4, 14), Vector2(5, 14)]:
						var c: Vector2 = P.call(vu.x, vu.y)
						g.fill_rect(c.x - 1.0, c.y - 1.0, 2.0, 2.0)}
		"THE WARDEN":
			return {skin = Paint.mix(skin, Color("#7a7a6a"), 0.3), shirt = Color("#2a3448"), sleeves = "long", pants = Color("#22262e"), belt = Color("#0e0f12"), eye = Color("#ff3a1c"),
				hat = riot_helmet(Color("#262c38")), prop = "baton", vest = Color("#1c2230"), extra = "pads",
				torso = func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
					rags({skin = skin, tears = [[5, 8, 3, 3], [-4, 15, 3, 3]]}).call(g, P, G)
					var c: Vector2 = P.call(4.0, 16.0)
					g.fill_style = Color("#c8c8c8")
					g.fill_rect(c.x - 2.0, c.y - 1.5, 4.0, 3.0)
					g.stroke_style = Color("#8a8a8a")
					g.line_width = 0.8
					for k in 4:
						var a: Vector2 = P.call(-7.0 + k * 2.0, 1.0)
						g.begin_path()
						g.ellipse(a.x, a.y, 1.2, 0.8, 0.0, 0.0, TAU)
						g.stroke()}
		"MOTHER":
			return {skin = Paint.mix(skin, Color("#b0b0a0"), 0.4), shirt = Color("#5a2a3a"), sleeves = "short", pants = Paint.mix(skin, Color("#b0b0a0"), 0.3), barefoot = true, skirt = Color("#5a2a3a"), eye = Color("#c8ff40"), hair = [Color("#9a9a90"), "veil"], faceO = {scream = true}, extra = "womb",
				torso = func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
					rags({skin = skin, tears = [[2, 6, 4, 3], [-5, 16, 2, 4]]}).call(g, P, G)
					g.stroke_style = Paint.rgba(240, 220, 230, 0.4)
					g.line_width = 0.8
					var u := 4.0
					while u < 20.0:
						Humanoid._seg(g, P.call(-8.0, u), P.call(9.0, u + 1.0))
						u += 5.0}
		_:
			return {skin = Paint.mix(skin, Color("#5a4a3a"), 0.35), shirt = Color("#4a3a26"), sleeves = "none", pants = Color("#4a3a26"), belt = Color("#1e140a"), eye = Color("#ff6a10"), hair = [Color.BLACK, "bald"], horns = true, faceO = {tusk = true, bloat = true}, extra = "ring",
				torso = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
					g.fill_style = Paint.mix(skin, Color("#5a4a3a"), 0.35)
					Humanoid._patch(g, P, -18.0, 8.0, 18.0, 30.0)
					g.fill_style = Color("#2a1c10")
					Humanoid._patch(g, P, -18.0, 6.0, 18.0, 8.4)
					_stain(g, P.call(4.0, 15.0), 6.0, 0.7)
					g.stroke_style = Paint.rgba(160, 60, 50, 0.85)
					g.line_width = 0.9
					for seg: Array in [[Vector2(-3, 20), Vector2(4, 17)], [Vector2(0, 18), Vector2(6, 21)], [Vector2(-5, 6), Vector2(2, 9)]]:
						var p0: Vector2 = seg[0]
						var p1: Vector2 = seg[1]
						Humanoid._seg(g, P.call(p0.x, p0.y), P.call(p1.x, p1.y))}


## zombieLook(type, z): cached per type / variant / boss.
static func zombie_look(type: String, z: Dictionary) -> Dictionary:
	var id: int = int(z.get("id", 0))
	# A named boss is looked up by its name below; the others by their id,
	# every frame.
	var named: bool = type == "brute" and z.get("bossName")
	if _pool_of_ids != pool_offset or _by_id.size() > 4000:
		_by_id.clear()
		_pool_of_ids = pool_offset
	var who := id * 8 + KINDS.find(type)
	if not named:
		var mine: Variant = _by_id.get(who)
		if mine != null:
			return mine
	var look := _look_of(type, id, z)
	if not named:
		_by_id[who] = look
	return look


const KINDS := ["walker", "runner", "spitter", "tank", "brute", "climber", "digger", "bomber"]
static var _by_id: Dictionary[int, Dictionary] = {}
static var _pool_of_ids: int = -1


static func _look_of(type: String, id: int, z: Dictionary) -> Dictionary:
	var base := Color(DZombies.ZTP[type]["sc"])
	var v := 0
	if type == "walker":
		v = (pool_offset + Humanoid.hash_of("w%d" % id) % POOL) % WALKER_VARIANTS
	elif type == "runner":
		v = Humanoid.hash_of("r%d" % id) % 3
	var boss: String = z["bossName"] if type == "brute" and z.get("bossName") else ""
	var key := "%s|%d|%s" % [type, v, boss]
	var l: Dictionary = _looks.get(key, {})
	if not l.is_empty():
		return l
	match type:
		"walker":
			var W := walker_variant(v)
			var skin := Paint.mix(base, Color(ZSKINS[(v * 5 + v / 8) % 6]), 0.84)
			var h2 := Humanoid.hash_of("zbuild%d" % v)
			var wound: String = WOUNDS[(v * 3 + 1) % WOUNDS.size()]
			var B: Dictionary = BODIES[v % BODIES.size()]
			W["ribs"] = wound == "ribs" or v % 8 == 7
			var shirt := Color(W["shirt"])
			var head: Callable
			if W.get("hat"):
				head = _hat(W["hat"])
			elif W.get("hood", false):
				head = Humanoid.hood(Paint.mix(shirt, Color.BLACK, 0.25))
			else:
				head = hair_for(Color(W["hair"][0]), W["hair"][1])
			l = {skin = skin, shirt = shirt, sleeves = "long" if W.get("suit") or W.get("coat") or W.get("badge") or W.get("hood") else "short",
				pants = Color(W["pants"]), boots = Color(["#2a2018", "#1a1a1c", "#463626", "#3a3a3e"][(h2 >> 14) % 4]), barefoot = bool(W.get("barefoot", false)), ripPants = true,
				torsoDetail = archetype_detail(W, skin), headgear = head, belt = null, collar = bool(W.get("suit", false)) or bool(W.get("coat", false)), ragged = true, browShade = W.has("hat") or bool(W.get("hood", false)),
				jawDrop = 0.1, nose = 0.35, dead = true, nojaw = wound == "jaw",
				face = face(Color("#ff3a1c"), {bone = wound == "bone", nojaw = wound == "jaw", skull = (h2 >> 18) % 3 == 0 and not W.has("hat") and not W.get("hood", false), bloat = v % 8 == 2}),
				wound = wound, rag = shirt}
			l.merge(B, true)
			var pz: Dictionary = {gait = GAITS[(h2 >> 12) % 4], reach = v % 3 == 0}
			pz.merge(B["pose"], true)
			l["pose"] = pz
			# What is left of who it was.
			if W.get("camo", false):
				l.merge({vest = Color("#3a3d2a"), belt = Color("#1c1810"), kneePad = Color("#22261a"), kit = "mags"}, true)
			elif W.get("badge", false):
				l.merge({belt = Color("#0e0e10"), handset = true, beltKit = true, packCol = Color("#1a1a20")}, true)
			elif W.get("coat", false):
				l.merge({pack = "tank", packCol = Color("#a08a30")}, true)
			elif W.get("hivis", false):
				l.merge({belt = Color("#5a4028"), beltKit = true, packCol = Color("#6a4c2c"), gloves = null}, true)
			elif W.get("hood", false):
				l.merge({pack = "assault", packCol = Color(["#4a2a2a", "#2a3a4a", "#3a3a2a"][(h2 >> 20) % 3])}, true)
		"runner":
			# Starved sprinter: arms too long, chest open, jaw unhinged.
			var skin2 := Paint.mix(base, Color("#c0b080"), 0.15)
			var R: Dictionary = [
				{shirt = "#8a8a7a", pants = "#3a3a44", shorts = true, sleeves = "none", hair = ["#1a1208", "short"], shoes = "#7a8a2a"},
				{shirt = "#c83a3a", pants = "#22242a", shorts = true, sleeves = "short", hair = ["#5a3a1a", "long"], shoes = "#2a6a7a"},
				{shirt = "#3a4a5a", pants = "#2a2a30", shorts = false, sleeves = "long", hair = ["#141414", "bald"], shoes = "#7a3a2a"},
			][v]
			l = {skin = skin2, shirt = Color(R["shirt"]), sleeves = R["sleeves"], pants = Color(R["pants"]), shorts = R["shorts"], boots = Color(R["shoes"]), ripPants = false,
				torsoDetail = rags({skin = skin2, tears = [[4, 12, 3, 4], [-4, 7, 3, 3]], ribs = true}), headgear = hair_for(Color(R["hair"][0]), R["hair"][1]),
				face = face(Color("#ffcc22"), {scream = true, skull = v == 2}), dead = true, belt = null, collar = false, limbK = 0.72, bulk = -2.2, hunch = 2.2, neckK = 0.66, nose = 0.3, jawDrop = 0.34, browShade = false, skullShape = Vector2(5.9, 7.3),
				dims = {upper = 12.6, fore = 13.4, neck = 4.6}, spine = true, wound = "none", rag = Color(R["shirt"]), pose = {lean = 0.56, head = -0.34, gait = "run"}}
		"spitter":
			# Swollen with acid: throat sac, boils along the back, split jaw.
			var skin3 := Paint.mix(base, Color("#7ab060"), 0.2)
			l = {skin = skin3, shirt = Color("#3a4a3a"), sleeves = "none", pants = Color("#2a2a22"), boots = Color("#1a1a14"), barefoot = true,
				torsoDetail = _acid_torso(skin3), headgear = hair_for(Color("#1a1a10"), "bald"), face = face(Color("#c8ff40"), {acid = true}), dead = true,
				belt = null, collar = false, limbK = 0.78, bulk = -0.6, belly = 5.4, hunch = 5.4, neckK = 1.3, nose = 0.2, jawDrop = 0.4, wound = "none", rag = Color("#3a4a3a"), nail = Color("#5a7a20"), dims = {neck = 5.6, upper = 11.6, fore = 12.0},
				sac = true, boils = true, pose = {lean = 0.56, head = -0.36, gait = "creep"}}
		"climber":
			# All sinew: arms like ropes, bone hooks for fingers, the back open.
			var skc := Paint.mix(base, Color("#c8c0b0"), 0.18)
			l = {skin = skc, shirt = Color("#23282c"), sleeves = "none", pants = Color("#2a2622"), shorts = true, boots = Color("#141210"), barefoot = true, ripPants = true,
				torsoDetail = rags({skin = skc, tears = [[2, 13, 5, 6], [-5, 8, 3, 5]], ribs = true}), headgear = hair_for(Color("#121010"), "long"), face = face(Color("#ffe060"), {scream = true, skull = true}), dead = true,
				belt = Color("#6a4a22"), collar = false, limbK = 0.8, bulk = -1.6, chestOut = 1.6, hunch = 4.6, neckK = 0.7, nose = 0.2, jawDrop = 0.3, skullShape = Vector2(5.7, 7.0),
				dims = {upper = 14.6, fore = 15.8, neck = 4.2}, spine = true, wound = "none", rag = Color("#23282c"), nail = Color("#e4dcc0"), hooks = true, pose = {lean = 0.74, head = -0.5, gait = "run"}}
		"digger":
			# Buried once already: caked in earth, forearms like shovels.
			var skd := Paint.mix(base, Color("#5a4630"), 0.3)
			var dr := rags({skin = skd, tears = [[4, 10, 4, 5], [-5, 6, 3, 4]]})
			l = {skin = skd, shirt = Color("#4a3a26"), sleeves = "short", pants = Color("#33291c"), boots = Color("#1c140c"), barefoot = true, ripPants = true, limbK = 1.16, armK = 1.42, bulk = 2.6, chestOut = 2.0,
				torsoDetail = func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
					dr.call(g, P, G)
					# Earth in clods, thicker below.
					for i in 16:
						var h := Humanoid.scatter(Humanoid.hash_of("mud%d" % i))
						var c: Vector2 = P.call(-11.0 + h % 22, pow((h >> 6) % 100 / 100.0, 1.6) * 24.0)
						g.fill_style = Paint.rgba(58 + (h >> 9) % 30, 40 + (h >> 9) % 20, 22, 0.8)
						g.begin_path()
						g.ellipse(c.x, c.y, 1.0 + (h >> 12) % 20 / 10.0, 0.8 + (h >> 15) % 12 / 10.0, h % 3, 0.0, TAU)
						g.fill(),
				headgear = _worn(Humanoid.helmet(Color("#8a6a2a"))), face = face(Color("#ffb040"), {bloat = true, tusk = true}), dead = true, belt = Color("#1a140c"), collar = false, hunch = 6.4, neckK = 1.6, nose = 0.3, jaw = 1.16, jawDrop = 0.12, browShade = true,
				dims = {upper = 13.0, fore = 14.6}, wound = "none", rag = Color("#3e301e"), nail = Color("#c8b888"), hooks = true, shovels = true, pose = {lean = 0.6, head = -0.3, gait = "stomp"}}
		"bomber":
			# Gas under tight skin: a belly about to go, seams glowing.
			var skb := Paint.mix(base, Color("#c07a68"), 0.35)
			l = {skin = skb, shirt = skb, sleeves = "none", pants = Color("#3a2c2c"), boots = Color("#1a1414"), barefoot = true, ripPants = true, limbK = 0.96, bulk = 3.0, belly = 7.0, chestOut = 1.0,
				torsoDetail = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
					for i in 5:
						Humanoid._curve(g, P.call(-7.0 + i * 4.0, 1.0), P.call(-4.0 + i * 4.6, 9.0), P.call(-7.0 + i * 3.6, 19.0), Paint.rgba(90, 24, 40, 0.6), 0.7)
					_stain(g, P.call(2.0, 20.0), 5.0, 0.6),
				headgear = hair_for(Color("#2a1a10"), "short"), face = face(Color("#ffd040"), {bloat = true}), dead = true, belt = null, collar = false, hunch = 2.4, neckK = 1.5, nose = 0.3, jaw = 1.1, jawDrop = 0.16, browShade = false,
				wound = "none", extra = "bomb", pose = {lean = -0.04, head = 0.1, gait = "waddle", arm = 0.9}}
		"tank":
			# Bomb suit: padded segments, a steel collar up to the teeth.
			var skin4 := Paint.mix(base, Color("#5a6a4a"), 0.2)
			var tr := rags({skin = skin4, tears = [[5, 6, 3, 3], [-5, 12, 3, 4]]})
			l = {skin = skin4, shirt = Color("#4a4430"), sleeves = "long", pants = Color("#3a3626"), boots = Color("#141210"), limbK = 1.46, bulk = 4.0, belly = 3.6, chestOut = 2.6,
				torsoDetail = func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
					tr.call(g, P, G)
					g.stroke_style = Color("#c8b030")
					g.line_width = 1.6
					for u: float in [4.0, 15.0]:
						Humanoid._seg(g, P.call(-10.0, u), P.call(11.0, u))
					for u: float in [6.6, 9.6, 12.6]:
						Humanoid._curve(g, P.call(-12.0, u), P.call(0.0, u - 1.4), P.call(12.0, u), Paint.rgba(0, 0, 0, 0.4), 0.9),
				headgear = hair_for(Color("#1a1208"), "bald"), face = face(Color("#ff7a1c"), {skull = true, bloat = true}), dead = true, skullShape = Vector2(5.9, 6.1), belt = Color("#1a140c"), collar = false, hunch = 3.0, neckK = 1.7, nose = 0.4, jaw = 1.2, jawDrop = 0.06, ragged = true, wound = "none", rag = Color("#3a3426"),
				vest = Color("#34342c"), kit = "nades", kneePad = Color("#2a2a26"), elbowPad = true, gorget = true, browShade = false, pose = {lean = 0.2, head = 0.22, gait = "stomp"}}
		_:
			var bskin := Paint.mix(base, Color("#4a5a3c"), 0.15)
			if boss != "":
				var B := boss_look(boss, bskin)
				var bh: Callable
				if B.get("hat") is Callable:
					bh = B["hat"]
				elif B.get("horns", false):
					bh = horns()
				else:
					bh = hair_for(B["hair"][0], B["hair"][1])
				l = {skin = B["skin"], shirt = B["shirt"], sleeves = B["sleeves"], pants = B["pants"], belt = B.get("belt"), boots = Color("#17130f"), barefoot = bool(B.get("barefoot", false)),
					limbK = 1.55, bulk = 4.0, belly = 9.0 if boss == "MOTHER" else 7.0 if boss == "THE BUTCHER" else 3.0, chestOut = 4.0, vest = B.get("vest"), kit = "none", torsoDetail = B["torso"], headgear = bh,
					face = face(B["eye"], B.get("faceO", {bloat = true})), dead = true, extra = B.get("extra", ""), armK = 1.16, skullShape = Vector2(5.8, 6.2), neckK = 2.0, nose = 0.3, jaw = 1.24, jawDrop = 0.1, collar = false, hunch = 5.6, browShade = false, wound = "none", dims = {upper = 13.0, fore = 13.5}, spikes = boss == "THE OX" or boss == "GOLIATH", prop = B.get("prop"), skirt = B.get("skirt"), ragged = true,
					pose = {lean = 0.34, head = -0.05, gait = "stomp"}}
				l.merge(BOSS_BODIES.get(boss, {}), true)
			else:
				l = {skin = bskin, shirt = bskin, sleeves = "none", pants = Color("#2c261c"), boots = Color("#100e0c"), barefoot = true, ripPants = true, limbK = 1.55, bulk = 4.0, belly = 3.0, chestOut = 4.0,
					torsoDetail = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
						g.fill_style = Paint.rgba(140, 40, 40, 0.6)
						var m: Vector2 = P.call(4.0, 12.0)
						g.begin_path()
						g.ellipse(m.x, m.y, 4.0, 6.0, 0.3, 0.0, TAU)
						g.fill()
						g.stroke_style = Paint.rgba(200, 90, 80, 0.55)
						g.line_width = 0.6
						for i in range(-2, 3):
							Humanoid._seg(g, Vector2(m.x - 3.0, m.y + i * 2.0), Vector2(m.x + 3.0, m.y + i * 2.0 - 1.0))
						g.stroke_style = Paint.rgba(20, 30, 20, 0.5)
						g.line_width = 0.7
						var v1: Vector2 = P.call(-6.0, 4.0)
						var v2: Vector2 = P.call(-2.0, 18.0)
						g.begin_path()
						g.move_to(v1.x, v1.y)
						g.quad_to(v1.x + 4.0, (v1.y + v2.y) / 2.0, v2.x, v2.y)
						g.stroke()
						var b: Vector2 = P.call(1.0, 3.0)
						g.fill_style = Paint.rgba(100, 8, 8, 0.6)
						g.begin_path()
						g.ellipse(b.x, b.y, 5.0, 2.5, 0.0, 0.0, TAU)
						g.fill(),
					headgear = hair_for(Color.BLACK, "bald"), face = face(Color("#ff2a10"), {tusk = true, skull = true}), dead = true, armK = 1.24, flayed = true, skullShape = Vector2(5.6, 5.9), neckK = 2.0, nose = 0.3, jaw = 1.24, jawDrop = 0.1, collar = false, hunch = 5.6, browShade = false, wound = "none", dims = {upper = 13.0, fore = 13.5}, spikes = true, rag = Color("#1e1a14"),
					pose = {lean = 0.42, head = -0.12, gait = "stomp"}}
	l["key"] = key
	_looks[key] = l
	return l


# ── Poses ──────────────────────────────────────────────────────────

static func pose_for(type: String, look: Dictionary, anim: String, f: int) -> Dictionary:
	var n: int = FR.get(anim, 1)
	var p := float(f) / n
	var w := p * TAU
	var P: Dictionary = look["pose"]
	var lean: float = P["lean"]
	var head: float = P["head"]
	var gait: String = P.get("gait", "shuffle")
	if anim in FALLS:
		return _fall(look, (f + 0.5) / n, FALLS.find(anim))
	if anim == "crawl":
		return _crawl(look, w)
	var pose: Dictionary
	if anim == "climb":
		# Belly to the wall: one arm reaches as the other pulls.
		var pull := sin(w)
		pose = Humanoid.stand_pose(0.0, {lean = 0.16 + 0.05 * sin(w * 2.0), head = -0.5 + 0.1 * pull, legF = Vector2(0.86 - 0.5 * pull, 1.5 - 0.5 * pull), legB = Vector2(0.5 + 0.5 * pull, 1.2 + 0.5 * pull)})
		var R := Humanoid.rig(pose, _dims(look))
		return {G = R, armF = Humanoid.fk_arm(R, 2.36 + 0.42 * pull, -0.5 - 0.35 * pull), armB = Humanoid.fk_arm(R, 2.36 - 0.42 * pull, -0.5 + 0.35 * pull), open = 0.7, w = w}
	var open := 0.35
	var af := Vector2(0.45 + sin(w) * 0.06, 0.15)   # shoulder, elbow of the near arm
	var ab := Vector2(0.3, 0.25)
	if anim == "walk":
		match gait:
			"run":
				# Sprint: long strides, trunk pumping, arms clawing the air.
				pose = Humanoid.walk_pose(p, {stride = 0.86, knee = 1.45, lean = lean + sin(w * 2.0) * 0.05, head = head})
				pose["drop"] = float(pose["drop"]) * 1.6
				af = Vector2(-sin(w) * 1.0 + 0.7, -1.25 + cos(w) * 0.3)
				ab = Vector2(sin(w) * 1.0 + 0.9, -1.1 - cos(w) * 0.3)
			"creep":
				# Low and bent, the head weaving, short quick feet.
				pose = Humanoid.walk_pose(p, {stride = 0.46, knee = 0.8, lean = lean + sin(w) * 0.04, head = head + sin(w + 0.8) * 0.14})
				pose["legF"] = (pose["legF"] as Vector2) + Vector2(0.42, 0.62)
				pose["legB"] = (pose["legB"] as Vector2) + Vector2(0.34, 0.66)
				af = Vector2(1.0 + sin(w) * 0.25, 0.5)
				ab = Vector2(0.8 - sin(w) * 0.25, 0.6)
			"stomp":
				# Mass: slow swing, the body drops onto each landing foot.
				pose = Humanoid.walk_pose(p, {stride = 0.36, knee = 0.75, lean = lean + sin(w * 2.0 + 0.6) * 0.045, head = head - sin(w * 2.0) * 0.05})
				pose["drop"] = float(pose["drop"]) + pow(maxf(0.0, cos(w * 2.0 - 0.5)), 3.0) * 1.8
				af = Vector2(0.42 + sin(w + 0.4) * 0.34, 0.22 + sin(w) * 0.1)
				ab = Vector2(0.34 - sin(w + 0.4) * 0.34, 0.26)
			"waddle":
				# Weight thrown from hip to hip over short steps.
				pose = Humanoid.walk_pose(p, {stride = 0.27, knee = 0.5, lean = lean + sin(w) * 0.09, head = head - sin(w) * 0.07})
				pose["drop"] = float(pose["drop"]) + absf(sin(w)) * 1.2
				af = Vector2(float(P.get("arm", 0.7)) + sin(w - 0.7) * 0.22, 0.3)
				ab = Vector2(0.62 - sin(w - 0.7) * 0.26, 0.3)
			_:
				pose = Humanoid.walk_pose(p, {stride = 0.42, knee = 0.7, lean = lean, head = head})
				var lb: Vector2 = pose["legB"]
				var lf: Vector2 = pose["legF"]
				match gait:
					"limp":
						# Quick, stiff step on the bad leg; the trunk dips over it.
						var on_bad := maxf(0.0, sin(w + 0.5))
						pose["legB"] = Vector2(lb.x * 0.55, 0.06 + lb.y * 0.15)
						pose["lean"] = lean + on_bad * 0.16
						pose["head"] = head - on_bad * 0.12
						pose["drop"] = float(pose["drop"]) + on_bad * 1.8
					"drag":
						# The leg never swings: it is pulled along, toes scraping.
						pose["legF"] = Vector2(lf.x * 1.15, lf.y)
						pose["legB"] = Vector2(-0.42 + sin(w) * -0.16, 0.08)
						pose["toe"] = -0.5
						pose["lean"] = lean + 0.08 + sin(w - 0.6) * 0.08
						pose["head"] = head + sin(w) * 0.1
						pose["drop"] = 1.2 + maxf(0.0, sin(w)) * 1.4
					"lurch":
						# Falls into every step and catches itself.
						var c := sin(w * 2.0 - 0.8)
						pose["lean"] = lean + 0.10 + c * 0.13
						pose["head"] = head - c * 0.24
						pose["legB"] = Vector2(lb.x * 1.05, lb.y * 0.7)
						pose["drop"] = float(pose["drop"]) + maxf(0.0, c) * 1.4
					_:
						pose["legB"] = Vector2(lb.x * 0.85, lb.y * 0.4)
						pose["lean"] = lean + sin(w) * 0.04
						pose["head"] = head + sin(w + 1.2) * 0.07
				# Arms hang from the shoulders and lag behind the trunk.
				var up: float = P.get("arm", 1.25)
				af = Vector2(up + sin(w - 0.9) * 0.16, -0.22 + sin(w - 1.4) * 0.14)
				ab = Vector2(1.05 + sin(w + 0.4) * 0.16, -0.16) if P.get("reach", false) else Vector2(0.18 - sin(w) * 0.34, 0.22 + sin(w - 0.7) * 0.12)
	elif anim == "attack":
		# Rear up, claws high, then the whole body comes down on the prey.
		var hit := pow(maxf(0.0, sin(w)), 0.7) - maxf(0.0, -sin(w)) * 0.6
		pose = Humanoid.stand_pose(p, {lean = lean + 0.04 + hit * 0.22, head = head - 0.18 - hit * 0.12, legF = Vector2(0.42 + hit * 0.12, 0.42 + hit * 0.2), legB = Vector2(-0.36 - hit * 0.08, 0.12)})
		open = 0.75 + hit * 0.35
		af = Vector2(1.85 - hit * 0.75, -0.55 + hit * 0.35)
		ab = Vector2(1.7 - sin(w - 0.7) * 0.65, -0.45 + sin(w - 0.7) * 0.3)
	elif anim == "feed":
		# On its knees over a body: the head goes down, tears, comes up.
		var tug := sin(w)
		pose = Humanoid.kneel_pose()
		pose["lean"] = 0.92 + 0.10 * tug
		pose["head"] = 0.30 + 0.26 * tug
		open = 0.55 + 0.3 * maxf(0.0, -tug)
		af = Vector2(0.62 + 0.18 * tug, -0.30)
		ab = Vector2(0.40 - 0.16 * tug, -0.20)
	else:
		# Standing: each body on its own legs, the trunk hanging forward.
		var hk := Humanoid.scatter(Humanoid.hash_of("stand" + str(look.get("key", ""))))
		var lf0: Vector2 = [Vector2(0.12, 0.15), Vector2(0.36, 0.34), Vector2(0.06, 0.04), Vector2(0.24, 0.5)][hk % 4]
		var lb0: Vector2 = [Vector2(-0.1, 0.1), Vector2(-0.26, 0.06), Vector2(-0.2, 0.3), Vector2(-0.08, 0.36)][(hk >> 2) % 4]
		var nod: float = [0.0, -0.22, -0.5, 0.18, 0.42, -0.1][f]
		var dip: float = [0.0, -0.03, -0.08, 0.03, 0.08, 0.06][f]
		pose = Humanoid.stand_pose(0.0, {lean = lean * 0.8 + 0.05 + dip, head = head * 0.6 + 0.15 + nod, legF = lf0, legB = lb0})
		open = [0.2, 0.3, 0.6, 0.2, 0.1, 0.7][f]
		var hang := 0.02 + 0.11 * (hk >> 4 & 3)
		af = Vector2(hang - dip, 0.2 + 0.1 * (hk >> 6 & 1))
		ab = Vector2(hang * 0.6 + 0.06, 0.3)
		if f == 5:
			# A shoulder jerks, the fingers snatch at nothing.
			af += Vector2(0.4, -0.7)
			ab += Vector2(-0.2, 0.5)
	var G := Humanoid.rig(pose, _dims(look))
	return {G = G, armF = Humanoid.fk_arm(G, af.x, af.y), armB = Humanoid.fk_arm(G, ab.x, ab.y), open = open, w = w}


static func _dims(look: Dictionary) -> Dictionary:
	var d: Dictionary = look.get("dims", {})
	return Humanoid.BODY.merged(d, true) if not d.is_empty() else Humanoid.BODY


## How a body lies in the end: on its back in one of three ways (each
## look has its own, `way` 1 the next one), or `way` 2 on its face.
static func _lie(look: Dictionary, way: int) -> Dictionary:
	if way == 2:
		return {pose = {lean = 0.04, head = -0.1, legF = Vector2(0.1, 0.5), legB = Vector2(-0.16, 0.06), drop = 0.0}, af = Vector2(2.5, 0.7), ab = Vector2(2.95, -0.2), prone = true}
	return People.lie_pose(Humanoid.hash_of("lie" + str(look["key"])) + way)


## Legs gone: flat on the ground, one arm after the other reaches ahead
## and hauls the rest along.
static func _crawl(look: Dictionary, w: float) -> Dictionary:
	var a := sin(w)
	var reach := func(s: float) -> Vector2: return Vector2(2.35 + 0.5 * s, 0.75 - 0.65 * s)
	var pose := {lean = -0.16 + 0.05 * absf(cos(w)), head = -0.62 + 0.1 * sin(w * 2.0), legF = Vector2(0.06 + 0.05 * a, 0.12 + 0.1 * a), legB = Vector2(-0.12 - 0.04 * a, 0.05), drop = 0.0}
	var G0 := Humanoid.rig(pose, _dims(look))
	var dy := -(5.5 + float(look.get("bulk", 0.0)) * 0.3 + float(look.get("belly", 0.0)) * 0.8)
	var af: Vector2 = reach.call(a)
	var ab: Vector2 = reach.call(-a)
	var th := PI / 2.0 - 0.05
	return {G = People.rotate_geom(G0, th, 0.0, dy), armF = People._rot_arm(Humanoid.fk_arm(G0, af.x, af.y), th, 0.0, dy), armB = People._rot_arm(Humanoid.fk_arm(G0, ab.x, ab.y), th, 0.0, dy), open = 0.7 + 0.2 * a, w = w}


## Shot where it stood: the knees fold, it kneels a moment, then drops on
## its face.
static func _fall_knees(look: Dictionary, t: float) -> Dictionary:
	var P: Dictionary = look["pose"]
	if t >= 0.6:
		return _fall(look, lerpf(0.62, 1.0, (t - 0.6) / 0.4), 2)
	var k := smoothstep(0.0, 0.42, t)
	var to := Humanoid.kneel_pose()
	var pose := Humanoid.stand_pose(0.0, {lean = lerpf(float(P["lean"]) + 0.05, 0.62, k), head = lerpf(float(P["head"]) + 0.15, 0.7, k), legF = Vector2(0.12, 0.15).lerp(to["legF"], k), legB = Vector2(-0.1, 0.1).lerp(to["legB"], k)})
	var G := Humanoid.rig(pose, _dims(look))
	return {G = G, armF = Humanoid.fk_arm(G, lerpf(0.9, 0.1, k), 0.2), armB = Humanoid.fk_arm(G, lerpf(0.6, -0.05, k), 0.25), open = 0.6, w = t * 3.0, dead = t > 0.4}


## The fall, t = 0..1: see People.fall_rig.
static func _fall(look: Dictionary, t: float, way: int = 0) -> Dictionary:
	if way == 3:
		return _fall_knees(look, t)
	var P: Dictionary = look["pose"]
	var from := Humanoid.stand_pose(0.0, {lean = float(P["lean"]) + 0.05, head = float(P["head"]) + 0.15, legF = Vector2(0.12, 0.15), legB = Vector2(-0.1, 0.1)})
	var thick := maxf(0.0, float(look.get("bulk", 0.0))) + float(look.get("hunch", 0.0)) * 0.8
	if way == 2:
		thick = float(look.get("bulk", 0.0)) * 0.3 + float(look.get("belly", 0.0)) * 0.8 + float(look.get("chestOut", 0.0)) * 0.5
	var r := People.fall_rig(from, Vector2(0.9, 0.2), Vector2(0.6, 0.25), _lie(look, way), t, _dims(look), thick)
	r["open"] = 0.7
	r["w"] = t * 3.0
	r["dead"] = t > 0.55
	return r


static func paint_zombie(T: VecCanvas, look: Dictionary, P: Dictionary) -> void:
	var G: Humanoid.Rig = P["G"]
	var w: float = P["w"]
	var wound: String = look.get("wound", "none")
	var skin: Color = look["skin"]
	var rag: Color = look.get("rag", look["shirt"])
	if wound == "stump_b":
		_stump(T, G, P["armB"], look, true)
	else:
		Humanoid.paint_arm(T, G, P["armB"], look, true, true)
	Humanoid.paint_leg(T, G, G.leg_b, look, true)
	Humanoid.paint_leg(T, G, G.leg_f, look, false)
	if look.get("spikes", false):
		_bones(T, G, look)
	if look.get("spine", false):
		_spine(T, G, look)
	if look.get("boils", false):
		_boils(T, G, w)
	Humanoid.paint_torso(T, G, look)
	if look.get("skirt") != null:
		_skirt(T, G, look["skirt"], w)
	elif look.get("rag") != null:
		_hem(T, G, rag, w, look)
	if wound == "gut":
		_guts(T, G, w)
	_extra_body(T, G, look, w)
	Humanoid.paint_head(T, G, look, {open = snappedf(P["open"], 0.1), dead = P.get("dead", false)})
	if look.get("nojaw", false):
		_tongue(T, G, w)
	if look.get("gorget", false):
		_gorget(T, G)
	if wound == "neck":
		var nk := G.neck + G.up * 2.6
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.fill_style = Color("#4a0c0a")
			g.begin_path()
			g.ellipse(nk.x + 1.0, nk.y, 2.2, 1.7, 0.4, 0.0, TAU)
			g.fill()
			g.stroke_style = Color("#b8aa86")
			g.line_width = 0.8
			Humanoid._seg(g, nk + Vector2(0.2, -1.0), nk + Vector2(0.9, 1.2))
			_stain(g, nk + Vector2(2.0, 5.0), 4.5, 0.8))
	if look.get("sac", false):
		_sac(T, G, w)
	if wound == "stump":
		_stump(T, G, P["armF"], look, false)
	else:
		var arm_look := look
		if look.has("armK"):
			arm_look = look.merged({limbK = float(look["limbK"]) * float(look["armK"])}, true)
		Humanoid.paint_arm(T, G, P["armF"], arm_look, false, true)
		_extra_arm(T, G, P["armF"], look)
		if look.get("hooks", false):
			_hooks(T, P["armF"], look)
		if look.get("prop") != null:
			_prop(T, str(look["prop"]), P["armF"], w)
	if look["shirt"] == skin:
		return
	# Blood on the near claws.
	if wound != "stump":
		var hand: Vector2 = (P["armF"] as Humanoid.Arm).hand
		Paint.detail(T, func(g: VecCanvas) -> void: _stain(g, hand, 3.4, 0.6))


## An arm torn off above the elbow: ragged sleeve, flesh, bone end.
static func _stump(T: VecCanvas, G: Humanoid.Rig, arm: Humanoid.Arm, look: Dictionary, back: bool) -> void:
	var s := G.shoulder
	var u := (arm.elbow - s).normalized()
	var v := Vector2(-u.y, u.x)
	var k: float = look.get("limbK", 1.0)
	var col: Color = look.get("sleeve", look["shirt"])
	if back:
		col = Paint.shade(col, -0.24)
	T.z = 1.0 if back else 10.0
	var e := s + u * 6.4
	# Torn muscle, wet, with the bone standing out of it.
	Paint.tube(T, [Vector3(e.x - u.x * 2.0, e.y - u.y * 2.0, 2.3 * k), Vector3(e.x + u.x * 1.6, e.y + u.y * 1.6, 1.7 * k)] as Array[Vector3], Color("#6a1613"))
	Paint.line(T, [e + u * 1.0, e + u * 5.0] as Array[Vector2], Paint.OUTLINE, 2.3)
	Paint.line(T, [e + u * 1.0, e + u * 4.8] as Array[Vector2], Color("#d0c29c"), 1.4)
	Paint.line(T, [e + u * 1.4 - v * 0.3, e + u * 4.4 - v * 0.3] as Array[Vector2], Color("#f0e8cc"), 0.5)
	for o: float in [-1.2, 1.3]:
		Paint.line(T, [e + v * o + u * 1.0, e + v * o * 1.3 + u * 4.0 + Vector2(0, 1.4)] as Array[Vector2], Color("#7a1a16"), 0.9)
	Paint.shape(T, [s - u * 1.0 - v * 3.3 * k, _q2(s - u * 6.0, s - u * 1.0 + v * 3.3 * k), e + v * 2.9 * k - u * 0.4, e + v * 1.8 + u * 1.9, e + v * 0.8 - u * 0.4, e - v * 0.6 + u * 1.6, e - v * 1.8 - u * 0.4, e - v * 2.9 * k + u * 1.0], col)
	Paint.detail(T, func(g: VecCanvas) -> void: _stain(g, e, 3.6, 0.85))
	T.z = 0.0


static func _q2(c: Vector2, p: Vector2) -> Vector4:
	return Vector4(c.x, c.y, p.x, p.y)


## The shirt's shredded hem: strips over the trousers, swinging late.
static func _hem(T: VecCanvas, G: Humanoid.Rig, col: Color, w: float, look: Dictionary) -> void:
	var bulk: float = look.get("bulk", 0.0) * 0.7
	var belly: float = look.get("belly", 0.0) * 0.5
	var pts: Array = [Humanoid.torso_point(G, -5.6 - bulk, 2.6), Humanoid.torso_point(G, 5.6 + belly + bulk * 0.3, 2.6)]
	var x0 := 5.6 + belly + bulk * 0.3
	var span := x0 + 5.6 + bulk
	var h := Humanoid.hash_of("hem" + str(look.get("key", "")))
	for i in 9:
		var v := x0 - span * i / 8.0
		var l := (3.4 + ((h >> (i * 2)) & 3)) if i % 2 == 0 else 0.6
		var sway := sin(w - 0.8 + i * 0.5) * 0.24 * l
		pts.append(Humanoid.torso_point(G, v, 1.2) + Vector2(sway, l))
	T.z = 6.0
	Paint.shape(T, pts, Paint.shade(col, -0.14), true, false)
	var edge: Array[Vector2] = []
	for i in range(1, pts.size()):
		edge.append(pts[i])
	edge.append(pts[0])
	Paint.line(T, edge, Paint.INNER, 0.7)
	T.z = 0.0


## MOTHER's gown: a torn skirt to the shins, dragging behind.
static func _skirt(T: VecCanvas, G: Humanoid.Rig, col: Color, w: float) -> void:
	var h := G.hip
	var s := sin(w - 0.7) * 1.6
	var pts: Array = [Humanoid.torso_point(G, -9.0, 5.0), Humanoid.torso_point(G, 9.0, 5.0), _q2(h + Vector2(12.0, 5.0), h + Vector2(10.5 + s, 16.0))]
	for i in 9:
		pts.append(h + Vector2(10.0 - i * 2.8 + s * (0.6 + i * 0.08), 18.6 + (2.2 if i % 2 else -2.6)))
	pts.append(_q2(h + Vector2(-12.0, 6.0), Humanoid.torso_point(G, -9.0, 5.0)))
	T.z = 6.5
	Paint.shape(T, pts, col)
	Paint.detail(T, func(g: VecCanvas) -> void:
		for i in 5:
			g.stroke_style = Paint.rgba(0, 0, 0, 0.3)
			g.line_width = 0.9
			var x := -6.0 + i * 3.4
			g.begin_path()
			g.move_to(h.x + x * 0.8, h.y - 2.0)
			g.quad_to(h.x + x, h.y + 8.0, h.x + x * 1.3 + s, h.y + 16.0)
			g.stroke()
		_stain(g, h + Vector2(5.0, 6.0), 8.0, 0.7))
	T.z = 0.0


## Entrails hanging out of an opened belly.
static func _guts(T: VecCanvas, G: Humanoid.Rig, w: float) -> void:
	var c := Humanoid.torso_point(G, 5.0, 4.6)
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.fill_style = Color("#360908")
		g.begin_path()
		g.ellipse(c.x - 0.6, c.y - 0.6, 3.2, 3.0, 0.2, 0.0, TAU)
		g.fill())
	T.z = 8.0
	var s := sin(w - 1.0) * 1.1
	for i in 3:
		var p := c + Vector2(-1.8 + i * 1.6, 0.4)
		var q := p + Vector2(s * (0.5 + i * 0.25), 4.2 + (i % 2) * 2.6)
		Paint.tube(T, [Vector3(p.x, p.y, 1.25), Vector3((p.x + q.x) / 2.0 + 0.8, (p.y + q.y) / 2.0, 1.15), Vector3(q.x, q.y, 0.95)] as Array[Vector3], Color("#8a3a34") if i % 2 else Color("#7a2a28"), false, 0.5)
	T.z = 0.0


## Bone growths breaking through the hunched back.
static func _bones(T: VecCanvas, G: Humanoid.Rig, look: Dictionary) -> void:
	var fw := Vector2(-G.up.y, G.up.x)
	var back := 7.0 + float(look.get("bulk", 0.0)) + float(look.get("hunch", 0.0)) * 0.8
	T.z = 3.0
	for i in 5:
		var u := 6.6 + i * 3.4
		var l := [4.0, 6.4, 8.2, 6.6, 4.4][i] as float
		var b := G.hip - fw * (back - absf(i - 2.4) * 0.9) + G.up * u
		var tip := b - fw * l + G.up * (1.2 + i * 0.9)
		var mid := b.lerp(tip, 0.5) - G.up * 0.9
		Paint.shape(T, [b + G.up * 1.7 + fw * 2.0, _q2(mid + G.up * 2.0, tip), _q2(mid - G.up * 0.6, b - G.up * 1.7 + fw * 2.0)], Color("#b8aa86"))
		Paint.line(T, [b - G.up * 1.0, b + G.up * 1.2] as Array[Vector2], Paint.rgba(90, 12, 10, 0.9), 1.3)
	T.z = 0.0


## The tongue left hanging where the jaw was.
static func _tongue(T: VecCanvas, G: Humanoid.Rig, w: float) -> void:
	var L := Humanoid._head_space(G.head_c.x, G.head_c.y, G.head_ang)
	var R: float = G.d["headR"]
	var a: Vector2 = L.call(R * 0.34, R * 0.7)
	var s := sin(w - 0.9) * 1.2
	T.z = 8.0
	Paint.tube(T, [Vector3(a.x, a.y, 1.2), Vector3(a.x + 1.4 + s * 0.4, a.y + 3.0, 1.15), Vector3(a.x + 1.0 + s, a.y + 6.4, 0.7)] as Array[Vector3], Color("#8a3034"), false, 0.6)
	Paint.line(T, [a + Vector2(0.5, 0.4), a + Vector2(1.5 + s * 0.4, 3.0)] as Array[Vector2], Color(1, 0.75, 0.7, 0.5), 0.5)
	T.z = 0.0


## Vertebrae standing through the skin of a starved back.
static func _spine(T: VecCanvas, G: Humanoid.Rig, look: Dictionary) -> void:
	var back := 6.6 + float(look.get("bulk", 0.0)) + float(look.get("hunch", 0.0)) * 0.6
	T.z = 3.0
	for i in 6:
		var c := Humanoid.torso_point(G, -back - 0.8 + absf(i - 3.0) * 0.45, 6.0 + i * 2.7)
		Paint.blob(T, c.x, c.y, 1.7, 1.3, G.lean, Color("#c4b58c"))
	T.z = 0.0


## Finger bones grown into hooks; on a digger the whole hand is a spade.
static func _hooks(T: VecCanvas, arm: Humanoid.Arm, look: Dictionary) -> void:
	var u := (arm.hand - arm.elbow).normalized()
	var v := Vector2(-u.y, u.x)
	var c: Color = look["nail"]
	T.z = 15.0
	if look.get("shovels", false):
		var h := arm.hand + u * 1.4
		Paint.shape(T, [h - v * 3.4, Humanoid._q(h + u * 3.0 - v * 5.4, h + u * 8.6 - v * 3.0), h + u * 10.6, Humanoid._q(h + u * 9.0 + v * 4.0, h + u * 3.4 + v * 4.6), h + v * 3.4], Paint.mix(look["skin"], Color("#2a1c10"), 0.35))
		for i in 4:
			var o := h + u * (7.2 + (1.0 if i in [1, 2] else 0.0)) + v * (-3.0 + i * 2.1)
			Paint.shape(T, [o - v * 0.9, o + u * 4.6 + v * 0.3, o + v * 0.9], c)
	else:
		for i in 3:
			var o := arm.hand + u * 1.6 + v * (-1.6 + i * 1.6)
			Paint.line(T, [o, o + u * 3.4 + v * 0.4, o + u * 5.0 - v * 1.5] as Array[Vector2], Paint.OUTLINE, 1.9)
			Paint.line(T, [o, o + u * 3.4 + v * 0.4, o + u * 5.0 - v * 1.5] as Array[Vector2], c, 1.0)
	T.z = 0.0


## Boils full of acid along the spitter's back.
static func _boils(T: VecCanvas, G: Humanoid.Rig, w: float) -> void:
	T.z = 3.0
	for e: Array in [[-10.6, 9.0, 2.2], [-12.0, 13.0, 3.4], [-11.2, 17.6, 2.8], [-8.6, 21.0, 2.0]]:
		var c := Humanoid.torso_point(G, float(e[0]), float(e[1]))
		var r := float(e[2]) * (0.94 + 0.08 * sin(w * 2.0 + float(e[1])))
		Paint.blob(T, c.x, c.y, r, r * 0.9, 0.2, Color("#6aa832"))
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.fill_style = g.radial_gradient(c.x - r * 0.3, c.y - r * 0.3, 0.0, c.x, c.y, r * 0.8).add_stop(0.0, Paint.rgba(240, 255, 140, 0.95)).add_stop(1.0, Paint.rgba(160, 230, 60, 0.0))
			g.fill_rect(c.x - r, c.y - r, r * 2.0, r * 2.0))
	T.z = 0.0


## The spitter's bare trunk: acid showing through splits in the belly.
static func _acid_torso(skin: Color) -> Callable:
	return func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
		g.fill_style = skin
		Humanoid._patch(g, P, -18.0, -2.0, 18.0, 30.0)
		Humanoid._fill(g, [P.call(-12.0, 24.0), P.call(-2.0, 24.0), P.call(-3.6, 15.0), P.call(-5.0, 17.0), P.call(-6.0, 9.0), P.call(-8.0, 12.0), P.call(-12.0, 6.0)], Color("#3a4a3a"))
		for e: Array in [[3.0, 6.0, 4.6, 2.6, 0.5], [7.6, 9.0, 2.8, 2.0, -0.4], [-1.0, 11.0, 2.2, 1.6, 0.2]]:
			var c: Vector2 = P.call(float(e[0]), float(e[1]))
			g.fill_style = Paint.rgba(40, 70, 14, 0.55)
			g.begin_path()
			g.ellipse(c.x, c.y, float(e[2]) * 1.25, float(e[3]) * 1.3, e[4], 0.0, TAU)
			g.fill()
			g.fill_style = g.radial_gradient(c.x, c.y, 0.0, c.x, c.y, float(e[2])).add_stop(0.0, Paint.rgba(236, 255, 130, 0.95)).add_stop(0.5, Paint.rgba(150, 230, 60, 0.7)).add_stop(1.0, Paint.rgba(110, 190, 50, 0.0))
			g.begin_path()
			g.ellipse(c.x, c.y, e[2], e[3], e[4], 0.0, TAU)
			g.fill()
		for i in 4:
			Humanoid._curve(g, P.call(-4.0 + i * 3.4, 1.0), P.call(-2.0 + i * 3.0, 7.0), P.call(-5.0 + i * 3.6, 14.0), Paint.rgba(30, 60, 14, 0.55), 0.6)


## Steel collar and shoulder plate of the tank's bomb suit.
static func _gorget(T: VecCanvas, G: Humanoid.Rig) -> void:
	var P := func(v: float, u: float) -> Vector2: return Humanoid.torso_point(G, v, u)
	T.z = 8.0
	Paint.shape(T, [P.call(-7.4, 19.0), Humanoid._q(P.call(-9.0, 25.0), P.call(-7.2, 29.0)), Humanoid._q(P.call(-3.0, 25.6), P.call(2.0, 25.4)), Humanoid._q(P.call(7.0, 25.6), P.call(10.6, 27.0)), P.call(11.2, 19.6), Humanoid._q(P.call(2.0, 16.6), P.call(-7.4, 19.0))], Color("#4c5048"))
	Paint.detail(T, func(g: VecCanvas) -> void:
		Humanoid._curve(g, P.call(-6.6, 27.4), P.call(1.0, 22.8), P.call(10.0, 25.4), Paint.rgba(220, 226, 210, 0.4), 0.7)
		Humanoid._curve(g, P.call(-7.0, 20.8), P.call(2.0, 18.4), P.call(10.6, 21.0), Paint.rgba(0, 0, 0, 0.5), 0.7)
		g.fill_style = Paint.rgba(12, 12, 10, 0.9)
		for v: float in [-5.0, 0.0, 5.0, 9.0]:
			var c: Vector2 = P.call(v, 21.6 - 0.02 * v * v)
			g.begin_path()
			g.arc(c.x, c.y, 0.6, 0.0, TAU)
			g.fill()
		Humanoid._curve(g, P.call(3.0, 25.0), P.call(4.0, 22.8), P.call(6.4, 23.4), Paint.rgba(0, 0, 0, 0.7), 0.6)
		_stain(g, P.call(8.0, 23.6), 4.6, 0.85))
	T.z = 0.0


## What a named boss carries on the trunk.
static func _extra_body(T: VecCanvas, G: Humanoid.Rig, look: Dictionary, w: float) -> void:
	var P := func(v: float, u: float) -> Vector2: return Humanoid.torso_point(G, v, u)
	match str(look.get("extra", "")):
		"hook":
			# A meat hook left in the shoulder, its chain swinging.
			T.z = 9.0
			var a: Vector2 = P.call(-8.4, 20.4)
			var q := a + Vector2(-2.4, -1.4)
			for i in 5:
				var n := q + Vector2(sin(w - i * 0.4) * 0.9 - 0.5, 2.5)
				Paint.line(T, [q, n] as Array[Vector2], Paint.OUTLINE, 2.0)
				Paint.line(T, [q, n] as Array[Vector2], Color("#8a8e92") if i % 2 else Color("#5e6266"), 1.0)
				q = n
			Paint.line(T, [a + Vector2(-2.4, -1.4), a + Vector2(-1.4, -4.4), a + Vector2(1.6, -4.0), a + Vector2(2.0, 0.6)] as Array[Vector2], Paint.OUTLINE, 2.4)
			Paint.line(T, [a + Vector2(-2.4, -1.4), a + Vector2(-1.4, -4.4), a + Vector2(1.6, -4.0), a + Vector2(2.0, 0.6)] as Array[Vector2], Color("#a8acb0"), 1.2)
			Paint.detail(T, func(g: VecCanvas) -> void: _stain(g, a + Vector2(2.0, 1.4), 3.6, 0.95))
		"shackle":
			# Iron collar with its padlock.
			T.z = 9.0
			Paint.plate(T, [P.call(-6.0, 22.0), P.call(-5.6, 25.4), Humanoid._q(P.call(1.0, 22.8), P.call(7.6, 23.6)), P.call(7.8, 20.2), Humanoid._q(P.call(1.0, 19.4), P.call(-6.0, 22.0))], Color("#5e6266"), 9.0, 0.7)
			var c: Vector2 = P.call(6.0, 18.6)
			Paint.plate(T, [c + Vector2(-1.8, -1.6), c + Vector2(1.8, -1.6), c + Vector2(1.8, 2.0), c + Vector2(-1.8, 2.0)], Color("#a8883c"), 10.0, 0.6)
			Paint.line(T, [c + Vector2(0, -0.2), c + Vector2(0, 1.0)] as Array[Vector2], Color("#1a1408"), 0.8)
		"pads":
			# Shoulder guard and a torn number on the chest.
			T.z = 9.0
			Paint.shape(T, [P.call(-10.4, 14.0), Humanoid._q(P.call(-12.6, 24.0), P.call(-3.0, 25.2)), Humanoid._q(P.call(0.6, 22.0), P.call(-1.0, 17.0)), Humanoid._q(P.call(-5.0, 18.4), P.call(-10.4, 14.0))], Color("#2c3444"))
			Paint.line(T, [P.call(-9.8, 17.4), P.call(-6.0, 21.4), P.call(-1.4, 21.4)] as Array[Vector2], Paint.rgba(190, 205, 225, 0.35), 0.7)
		"bomb":
			# The gas shows through where the skin has thinned.
			T.z = 8.0
			var pot: Vector2 = P.call(7.6, 6.4)
			var gut := 11.4 + 0.5 * sin(w * 2.0)
			Paint.blob(T, pot.x, pot.y, gut, gut * 1.02, 0.1, look["skin"])
			T.z = 9.0
			for e: Array in [[8.4, 7.6, 5.6], [13.4, 12.6, 2.4], [1.0, 4.2, 2.8], [12.8, -0.4, 2.2], [-9.4, 14.0, 2.6]]:
				var c: Vector2 = P.call(float(e[0]), float(e[1]))
				var r := float(e[2]) * (1.0 + 0.09 * sin(w * 2.0 + float(e[1])))
				if e[2] != 5.6:
					Paint.blob(T, c.x, c.y, r, r * 0.92, 0.2, Color("#c4583a"))
				Paint.detail(T, func(g: VecCanvas) -> void:
					g.fill_style = g.radial_gradient(c.x, c.y, 0.0, c.x, c.y, r).add_stop(0.0, Paint.rgba(255, 236, 130, 0.95)).add_stop(0.45, Paint.rgba(255, 150, 50, 0.75)).add_stop(1.0, Paint.rgba(200, 50, 30, 0.0))
					g.fill_rect(c.x - r, c.y - r, r * 2.0, r * 2.0))
			Paint.detail(T, func(g: VecCanvas) -> void:
				for i in 4:
					Humanoid._curve(g, P.call(3.0 + i * 2.6, 1.8), P.call(7.0 + i * 2.4, 7.6), P.call(4.0 + i * 2.4, 14.0), Paint.rgba(110, 20, 20, 0.6), 0.6))
		"womb":
			# MOTHER's belly, alive: light and hands pushing from inside.
			T.z = 9.0
			Paint.detail(T, func(g: VecCanvas) -> void:
				var c: Vector2 = P.call(8.0, 7.6)
				g.fill_style = g.radial_gradient(c.x, c.y, 0.0, c.x, c.y, 8.0).add_stop(0.0, Paint.rgba(214, 240, 110, 0.7)).add_stop(0.6, Paint.rgba(160, 120, 70, 0.4)).add_stop(1.0, Paint.rgba(120, 40, 50, 0.0))
				g.begin_path()
				g.ellipse(c.x, c.y, 7.4, 7.0, 0.0, 0.0, TAU)
				g.fill()
				var push := sin(w * 2.0) * 0.6
				for h: Array in [[7.0 + push, 10.4, 0.2], [9.6 - push, 5.4, -0.5]]:
					var b: Vector2 = P.call(float(h[0]), float(h[1]))
					g.fill_style = Paint.rgba(50, 14, 24, 0.75)
					g.begin_path()
					g.arc(b.x, b.y, 1.25, 0.0, TAU)
					g.fill()
					for i in 4:
						var t := float(h[2]) - 0.9 + i * 0.55
						Humanoid._curve(g, b, b + Vector2(sin(t), -cos(t)) * 1.6, b + Vector2(sin(t), -cos(t)) * 3.1, Paint.rgba(50, 14, 24, 0.75), 0.85)
				for i in 3:
					Humanoid._curve(g, P.call(2.0 + i * 2.0, 1.6), P.call(5.0 + i * 2.6, 6.0), P.call(3.0 + i * 2.4, 13.0), Paint.rgba(70, 20, 50, 0.5), 0.6))
	T.z = 0.0


## What is on the near arm: raw muscle and bone on a brute, irons on
## GOLIATH.
static func _extra_arm(T: VecCanvas, _G: Humanoid.Rig, arm: Humanoid.Arm, look: Dictionary) -> void:
	var u := (arm.hand - arm.elbow).normalized()
	var v := Vector2(-u.y, u.x)
	var l := arm.hand.distance_to(arm.elbow)
	var k: float = float(look.get("limbK", 1.0)) * float(look.get("armK", 1.0))
	if look.get("flayed", false):
		T.z = 14.0
		Paint.detail(T, func(g: VecCanvas) -> void:
			# Skin peeled off the forearm down to the fibres.
			Humanoid._fill(g, [arm.elbow + u * l * 0.1 - v * 1.6 * k, Humanoid._q(arm.elbow + u * l * 0.4 - v * 2.6 * k, arm.elbow + u * l * 0.84 - v * 1.2 * k), arm.elbow + u * l * 0.76 + v * 0.6 * k, arm.elbow + u * l * 0.5 + v * 1.4 * k, arm.elbow + u * l * 0.34 + v * 0.7 * k, arm.elbow + u * l * 0.16 + v * 1.1 * k], Color("#7a201a"))
			for i in 4:
				var o := v * (-1.4 + i * 0.7) * k
				Humanoid._curve(g, arm.elbow + u * l * 0.18 + o, arm.elbow + u * l * 0.46 + o * 1.3, arm.elbow + u * l * 0.76 + o * 0.7, Color("#c06a58") if i % 2 else Color("#4a0e0c"), 0.6))
		for i in 3:
			# Bone spurs out of the back of the arm.
			var b := arm.elbow + u * l * (0.06 + i * 0.24) + v * 2.0 * k
			Paint.shape(T, [b - u * 1.5, b + v * (4.4 - i * 0.8) - u * 2.4, b + u * 1.5], Color("#c4b68e"))
	elif look.get("extra", "") == "shackle":
		T.z = 14.0
		var c := arm.elbow + u * l * 0.78
		Paint.plate(T, [c - u * 1.8 - v * 2.7 * k, c + u * 1.8 - v * 2.6 * k, c + u * 1.8 + v * 2.6 * k, c - u * 1.8 + v * 2.7 * k], Color("#5e6266"), 3.0, 0.7)
		Paint.line(T, [c - u * 1.0 - v * 1.6 * k, c + u * 1.0 - v * 1.6 * k] as Array[Vector2], Color(1, 1, 1, 0.4), 0.7)
	T.z = 0.0


static func _sac(T: VecCanvas, G: Humanoid.Rig, w: float) -> void:
	var pulse := 0.92 + sin(w * 2.0) * 0.12
	var c := G.neck + Vector2(3.6, 0.6)
	T.z = 9.0
	for e: Array in [[1.8, 3.4, 2.4, 0.0], [-0.6, 1.8, 3.0, 1.0], [2.0, 0.0, 4.2, 2.0]]:
		var r := float(e[2]) * (0.94 + 0.1 * sin(w * 2.0 + float(e[3])))
		Paint.blob(T, c.x + float(e[0]), c.y + float(e[1]), r, r * 0.86, 0.3, Color("#5c9a30"))
	Paint.detail(T, func(g: VecCanvas) -> void:
		var q := c + Vector2(2.0, 0.0)
		g.fill_style = g.radial_gradient(q.x + 0.8, q.y - 0.8, 0.0, q.x, q.y, 4.4 * pulse) \
			.add_stop(0.0, Paint.rgba(236, 255, 120, 0.95)).add_stop(0.5, Paint.rgba(150, 230, 60, 0.6)).add_stop(1.0, Paint.rgba(110, 200, 50, 0.0))
		g.fill_rect(q.x - 6.0, q.y - 6.0, 12.0, 12.0)
		for i in 3:
			Humanoid._curve(g, q + Vector2(-2.6 + i * 1.7, -3.4), q + Vector2(-3.4 + i * 2.6, -0.4), q + Vector2(-1.4 + i * 1.2, 2.8), Paint.rgba(40, 80, 14, 0.6), 0.5)
		# Drool, stretching and falling.
		var m := G.head_c + Vector2(4.6, 5.2).rotated(G.head_ang)
		g.stroke_style = Paint.rgba(170, 255, 90, 0.8)
		g.line_width = 0.7
		Humanoid._seg(g, m, m + Vector2(0.3, 4.0 + sin(w) * 2.0)))
	T.z = 0.0


## What a named boss holds in its near hand.
static func _prop(T: VecCanvas, id: String, arm: Humanoid.Arm, w: float) -> void:
	var d := (arm.hand - arm.elbow).normalized()
	T.save()
	T.translate(arm.hand.x, arm.hand.y)
	T.rotate(d.angle())
	T.z = 13.0
	match id:
		"cleaver":
			Paint.plate(T, [Vector2(-1.5, -1.0), Vector2(4.6, -1.2), Vector2(4.6, 1.0), Vector2(-1.5, 1.0)], Color("#3a2010"), 13.0, 0.8)
			Paint.shape(T, [Vector2(4.4, -2.0), Vector2(15.0, -2.6), Vector2(15.6, 5.8), Vector2(5.0, 5.4)], Color("#8a8e94"), true)
			Paint.detail(T, func(g: VecCanvas) -> void:
				g.stroke_style = Color("#d8dce0")
				g.line_width = 0.9
				Humanoid._seg(g, Vector2(5.2, 5.0), Vector2(15.3, 5.4))
				g.fill_style = Color("#101010")
				g.begin_path()
				g.arc(13.2, -0.8, 0.8, 0.0, TAU)
				g.fill()
				_stain(g, Vector2(11.0, 4.4), 4.6, 0.95)
				_stain(g, Vector2(7.0, 5.0), 3.0, 0.9))
		"baton":
			Paint.tube(T, [Vector3(-3.0, 0.4, 1.1), Vector3(17.0, -0.6, 1.2)] as Array[Vector3], Color("#1c1c20"))
			Paint.line(T, [Vector2(1.6, 0.2), Vector2(1.8, -4.0)] as Array[Vector2], Color("#1c1c20"), 1.7)
			Paint.detail(T, func(g: VecCanvas) -> void: _stain(g, Vector2(15.0, -0.4), 3.0, 0.9))
		"chain":
			# Links trailing from the fist, swinging late.
			T.rotate(-d.angle())
			var q := Vector2.ZERO
			for i in 6:
				var a := PI / 2.0 + sin(w - 0.5 - i * 0.35) * 0.34
				var n := q + Vector2(cos(a), sin(a)) * 2.7
				Paint.line(T, [q, n] as Array[Vector2], Paint.OUTLINE, 2.2 if i % 2 else 1.7)
				Paint.line(T, [q, n] as Array[Vector2], Color("#74787c") if i % 2 else Color("#565a5e"), 1.1 if i % 2 else 0.7)
				q = n
	T.restore()
	T.z = 0.0


static func _res(type: String) -> float:
	return 1.9 if type == "brute" else 1.6 if type == "tank" else 1.3


static func frame_sprite(type: String, look: Dictionary, anim: String, f: int) -> SpriteCache.Frame:
	if anim == "fall_b" and f < FALL_SPLIT:
		anim = "fall"
	var key := "z|%s|%s|%d" % [look["key"], anim, f]
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	var box := BOX_FALL_F if anim in FACE_DOWN else BOX_FALL if anim in FALLS else BOX
	return SpriteCache.frame(key, box, func(T: VecCanvas) -> void:
		paint_zombie(T, look, pose_for(type, look, anim, f)), _res(type), true)


## A body on the ground; `way` = the fall that brought it there.
static func corpse(type: String, look: Dictionary, way: int = 0) -> SpriteCache.Frame:
	if way == 3:
		way = 2
	var key := "zd|%s|%d" % [look["key"], way]
	var known := SpriteCache.painted(key)
	if known != null:
		return known
	return SpriteCache.frame(key, BOX_DEAD_F if way == 2 else BOX_DEAD, func(T: VecCanvas) -> void:
		T.save()
		if way == 2:
			T.scale(-1.0, 1.0)
		People.paint_pool(T, Paint.rgba(58, 6, 5, 0.85))
		T.restore()
		var r := _fall(look, 1.0, way)
		paint_zombie(T, look, r),
		1.9 if type == "brute" else 1.3, true)


## Which way zombie `id` dies (`way` in the record decides it), and how its body differs from the next one
## of the same look: a little longer or shorter, turned, higher or lower.
static func way_of(z: Dictionary) -> int:
	if z.has("way"):
		return int(z["way"])
	return Humanoid.scatter(Humanoid.hash_of("die%d" % int(z.get("id", 0)))) % FALLS.size()


static func _lying_xf(z: Dictionary) -> Transform2D:
	var h := Humanoid.scatter(Humanoid.hash_of("rest%d" % int(z.get("id", 0))))
	var k := 0.93 + 0.035 * (h % 5)
	return Transform2D(0.02 * ((h >> 3) % 5 - 2), Vector2(k, 0.94 + 0.04 * ((h >> 6) % 4)), 0.0, Vector2(((h >> 8) % 9 - 4) * 1.5, ((h >> 12) % 3) * 0.8))


## A body thrown by what killed it (Wounds.fell): along, up, and over.
static func flung(z: Dictionary, t: float, xf: Transform2D) -> Transform2D:
	var fl: Variant = z.get("fling")
	if not (fl is Dictionary):
		return xf
	var f := signf(xf.x.x)
	var out := 1.0 - (1.0 - t) * (1.0 - t)
	var up := -float(fl["h"]) * 4.0 * t * (1.0 - t)
	return xf * Transform2D(-float(fl["spin"]) * 0.5 * sin(t * PI), Vector2(f * float(fl["dx"]) * out, up))


## Every frame of dying a look may need, as jobs.
static func death_jobs(type: String, look: Dictionary) -> Array[Callable]:
	var jobs: Array[Callable] = []
	for w in FALLS.size():
		for f in range(FALL_SPLIT if w == 1 else 0, int(FR["fall"])):
			jobs.append(frame_sprite.bind(type, look, FALLS[w], f))
		if w < 3:
			jobs.append(corpse.bind(type, look, w))
	return jobs


## The idle frame of zombie `id`: mostly still, now and then the head
## comes up to sniff or drops to the shoulder, and a twitch runs through
## it. Every one keeps its own time.
static func idle_frame(id: int, now: float) -> int:
	var h := Humanoid.scatter(Humanoid.hash_of("idle%d" % id))
	var tw := fposmod(now + h % 7919, 2600.0 + h % 2300)
	if tw < 80.0 or (tw > 150.0 and tw < 210.0 and h % 2 == 0):
		return 5
	var u := fposmod(now + (h >> 4) % 9973, 5000.0 + (h >> 3) % 3600) / 1000.0
	if u < 0.09 or (u > 1.0 and u < 1.09):
		return 1
	if u < 1.0:
		return 2
	if (u > 2.6 and u < 2.72) or (u > 4.0 and u < 4.12):
		return 3
	return 4 if u > 2.6 and u < 4.0 else 0


## Animation and frame of a zombie at `now`.
static func anim_frame(z: Dictionary, now: float) -> Dictionary:
	var type: String = z.get("type", "walker")
	if z.get("trick") is Dictionary and z["trick"]["state"] != "wait":
		# A boss at its move: claws up for the warning, running, on its knees.
		var st: String = z["trick"]["state"]
		if st == "stun":
			return {anim = "feed", frame = int(now / 260.0) % 2}
		if st == "wind":
			return {anim = "attack", frame = 1 + int(now / 220.0) % 2}
		return {anim = "walk", frame = int(fposmod(now / 640.0, 1.0) * int(FR["walk"]))} if z["trick"].has("to") else {anim = "attack", frame = 4}
	if z.get("crawl", false):
		return {anim = "crawl", frame = int(fposmod(now / (420.0 if z["state"] == "attack" else 760.0) + float(z.get("walkPhase", 0.0)), 1.0) * int(FR["crawl"]))}
	if Threats.climbing(z) and float(z["climb"]["k"]) < 1.0:
		return {anim = "climb", frame = int(fposmod(float(z["climb"]["k"]) * 7.0, 1.0) * int(FR["climb"]))}
	var anim: String = z["state"] if str(z["state"]) in ["attack", "walk", "feed"] else "idle"
	if anim == "idle":
		return {anim = anim, frame = idle_frame(int(z.get("id", 0)), now)}
	var speed := 260.0 if anim == "attack" else 170.0 if anim == "feed" else 230.0 if type in ["runner", "climber"] else 420.0 if anim == "walk" else 900.0
	var p := fposmod((now / speed + float(z.get("walkPhase", 0.0))) / TAU, 1.0)
	var n: int = FR[anim]
	return {anim = anim, frame = int(p * n) % n}


const FLINCH := {walker = 0.17, runner = 0.2, spitter = 0.15, tank = 0.06, brute = 0.035, climber = 0.18, digger = 0.09, bomber = 0.08}


## drawZombieBody: in zombie-local space via xf.
static func draw_zombie_body(ci: CanvasItem, z: Dictionary, now: float, xf: Transform2D, shadow: bool = false) -> void:
	var type: String = z.get("type", "walker")
	var look := zombie_look(type, z)
	var hurt := minf(1.0, float(z["hurtTimer"]) / 180.0) if float(z.get("hurtTimer", 0.0)) > 0 else 0.0
	if z["state"] == "dead":
		var dp := minf(1.0, (now - float(z.get("deadAt", 0.0))) / FALL_MS)
		var way := way_of(z)
		if dp < 1.0:
			LivePaint.blit(ci, frame_sprite(type, look, FALLS[way], int(dp * int(FR["fall"])) if not z.get("crawl", false) else int(FR["fall"]) - 1), flung(z, dp, xf) * Transform2D.IDENTITY.interpolate_with(_lying_xf(z), dp), hurt)
		else:
			LivePaint.blit(ci, corpse(type, look, way), flung(z, 1.0, xf) * _lying_xf(z))
		return
	if z.get("crawl", false) and now - float(z.get("crawlAt", 0.0)) < FALL_MS:
		# Down it goes, and from there on its belly.
		LivePaint.blit(ci, frame_sprite(type, look, "fall_f", int((now - float(z["crawlAt"])) / FALL_MS * int(FR["fall"]))), xf, hurt)
		return
	var af := anim_frame(z, now)
	af["frame"] = SpriteCache.ready_frame("z|%s|%s|" % [look["key"], af["anim"]], af["frame"], FR[af["anim"]])
	if af["anim"] == "idle":
		# Rocking on its feet, live.
		var h := Humanoid.scatter(Humanoid.hash_of("idle%d" % int(z.get("id", 0))))
		var sway := sin(now / (760.0 + h % 420) + h % 63) * 0.035 + sin(now / (310.0 + h % 97) + h % 17) * 0.008
		xf = xf * Transform2D(Vector2(1.0, 0.0), Vector2(-sway, 1.0 - absf(sway) * 0.25), Vector2.ZERO)
	if shadow:
		Fx.cast_shadow(ci, frame_sprite(type, look, af["anim"], af["frame"]), xf)
	if Wounds.tripping(z, now):
		# A foot gives: down over it, and up again.
		var k := sin((now - float(z["tripAt"])) / Wounds.TRIP_MS * PI)
		xf = xf * Transform2D(0.5 * k, Vector2(1.0, 1.0 - 0.1 * k), 0.0, Vector2(7.0 * k, 0.0))
	# A hit throws the body back for a moment; the heavier, the less.
	if hurt > 0.0:
		xf = xf * Transform2D(-hurt * hurt * float(FLINCH.get(type, 0.16)), Vector2.ZERO)
	LivePaint.blit(ci, frame_sprite(type, look, af["anim"], af["frame"]), xf, hurt)


## The frames a wave will need, as small jobs (Callables) so a screen can
## spread the rasterising over idle frames (zombiePrewarm): the day's
## walker pool, then the other types.
static func prewarm_jobs(day: int) -> Array[Callable]:
	set_walker_pool(day)
	var jobs: Array[Callable] = []
	var seen := {}
	for v in 60:
		var look := zombie_look("walker", {id = v})
		if seen.has(look["key"]):
			continue
		seen[look["key"]] = true
		for anim: String in ["walk", "attack"]:
			for f in int(FR[anim]):
				jobs.append(frame_sprite.bind("walker", look, anim, f))
		jobs.append(frame_sprite.bind("walker", look, "idle", 0))
		jobs.append_array(death_jobs("walker", look))
	# One of each runner (three looks), then the single looks.
	var late := (DThreats.KINDS.keys() as Array).filter(func(k: String) -> bool: return DThreats.count(k, day) > 0)
	for t: String in ["runner", "tank", "spitter", "brute"] + late:
		for id in (12 if t == "runner" else 1):
			var look2 := zombie_look(t, {id = id})
			if seen.has(look2["key"]):
				continue
			seen[look2["key"]] = true
			for anim: String in ["walk", "attack"] + (["climb"] if t == "climber" else []):
				for f in int(FR[anim]):
					jobs.append(frame_sprite.bind(t, look2, anim, f))
			jobs.append_array(death_jobs(t, look2))
	return jobs
