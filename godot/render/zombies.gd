class_name Zombies
## Zombie actors (port of src/render/actors/zombies.js). Ported so far:
## the face and the torn-clothes painters; the looks, poses and the
## walker / runner / spitter / tank / brute builds come with the siege.


## Sunken glowing eyes, rotted nose, slack jaw with teeth, blood.
static func face(eye: Color = Color("#ff3a1c")) -> Callable:
	return func(g: VecCanvas, R: float, expr: Dictionary) -> void:
		# sunken socket + glowing pupil (emissive in HD)
		g.fill_style = Paint.rgba(20, 6, 6, 0.85)
		g.begin_path()
		g.ellipse(R * 0.5, -1.6, 2.3, 1.9, 0.0, 0.0, TAU)
		g.fill()
		g.fill_style = eye
		g.begin_path()
		g.arc(R * 0.6, -1.5, 1.05, 0.0, TAU)
		g.fill()
		g.fill_style = Paint.rgba(255, 240, 200, 0.9)
		g.fill_rect(R * 0.62, -2.1, 0.6, 0.6)
		# rotted nose hole
		g.fill_style = Color("#1a0a08")
		g.begin_path()
		g.ellipse(R * 0.95, 0.8, 0.9, 1.2, 0.0, 0.0, TAU)
		g.fill()
		# slack jaw with teeth
		var open: float = expr.get("open", 0.4)
		g.fill_style = Color("#1a0606")
		g.begin_path()
		g.move_to(R * 0.2, 2.6)
		g.line_to(R + 0.6, 2.4)
		g.line_to(R * 0.85, 3.0 + open * 4.0)
		g.line_to(R * 0.25, 3.4 + open * 3.0)
		g.fill()
		g.fill_style = Color("#d8ccae")
		for i in 3:
			g.fill_rect(R * 0.35 + i * 1.5, 2.6, 0.9, 1.1)
		for i in 2:
			g.fill_rect(R * 0.45 + i * 1.6, 2.6 + open * 3.2, 0.9, 1.0)
		# blood around the mouth
		g.fill_style = Paint.rgba(120, 10, 10, 0.75)
		g.begin_path()
		g.ellipse(R * 0.7, 4.6 + open * 2.0, 2.2, 1.2, 0.3, 0.0, TAU)
		g.fill()
		# decay blotches
		g.fill_style = Paint.rgba(40, 30, 20, 0.35)
		g.begin_path()
		g.ellipse(-R * 0.3, -R * 0.5, 2.2, 1.5, 0.5, 0.0, TAU)
		g.fill()
		g.begin_path()
		g.ellipse(R * 0.1, R * 0.45, 1.4, 1.1, 0.0, 0.0, TAU)
		g.fill()


## Torn shirt: skin showing through rips, blood stains, optional ribs.
## o: {skin, tears: [[v, u, w, h]...], ribs}
static func rags(o: Dictionary) -> Callable:
	return func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
		g.fill_style = o["skin"]
		var tears: Array = o.get("tears", [[3, 8, 3, 2.4], [-4, 14, 2.4, 3]])
		for t: Array in tears:
			var c: Vector2 = P.call(float(t[0]), float(t[1]))
			g.begin_path()
			for i in 9:
				var a := float(i) / 9.0 * TAU
				var r := 0.55 if i % 2 else 1.0
				g.line_to(c.x + cos(a) * float(t[2]) * r, c.y + sin(a) * float(t[3]) * r)
			g.close_path()
			g.fill()
		# ragged hem: skin of the belly peeking out
		var h0: Vector2 = P.call(-7.0, 0.5)
		var h1: Vector2 = P.call(8.0, 0.5)
		g.begin_path()
		g.move_to(h0.x, h0.y)
		for i in 9:
			var p: Vector2 = P.call(-7.0 + i * 1.9, 1.5 + (2.4 if i % 2 else 0.0))
			g.line_to(p.x, p.y)
		g.line_to(h1.x, h1.y + 4.0)
		g.line_to(h0.x, h0.y + 4.0)
		g.fill()
		if o.get("ribs", false):
			g.stroke_style = Paint.rgba(60, 20, 16, 0.8)
			g.line_width = 0.7
			var u := 10.0
			while u < 18.0:
				var a: Vector2 = P.call(-1.0, u)
				var b: Vector2 = P.call(6.0, u - 0.8)
				g.begin_path()
				g.move_to(a.x, a.y)
				g.line_to(b.x, b.y)
				g.stroke()
				u += 2.0
		# blood
		var bs: Vector2 = P.call(5.0, 15.0)
		g.fill_style = g.radial_gradient(bs.x, bs.y, 0.0, bs.x, bs.y, 7.0) \
			.add_stop(0.0, Paint.rgba(110, 8, 8, 0.8)).add_stop(1.0, Paint.rgba(90, 6, 6, 0.0))
		g.fill_rect(bs.x - 8.0, bs.y - 8.0, 16.0, 16.0)
		var drip: Vector2 = P.call(6.0, 13.0)
		g.fill_style = Paint.rgba(100, 8, 8, 0.7)
		g.fill_rect(drip.x - 0.6, drip.y, 1.2, 6.0)
