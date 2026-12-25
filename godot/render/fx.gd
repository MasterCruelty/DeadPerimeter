class_name Fx
## Gradient textures and small live effects for the siege view: the
## Canvas 2D radial / linear gradients of the React renderers become
## GradientTexture2D resources made once (keyed by their stops) and
## drawn stretched, so a glow or a muzzle flash costs one textured quad.

static var _radial: Dictionary[Array, Texture2D] = {}
static var _linear: Dictionary[Array, Texture2D] = {}


## Radial gradient texture: stops = [[offset, Color], ...] from the
## centre (0) to the rim (1).
static func radial(stops: Array) -> Texture2D:
	var t: Texture2D = _radial.get(stops)
	return t if t != null else _make(_radial, stops, true)


## Linear gradient texture, left (0) to right (1).
static func linear(stops: Array) -> Texture2D:
	var t: Texture2D = _linear.get(stops)
	return t if t != null else _make(_linear, stops, false)


static func _make(kept: Dictionary[Array, Texture2D], stops: Array, radial_fill: bool) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s: Array) -> float: return float(s[0])))
	g.colors = PackedColorArray(stops.map(func(s: Array) -> Color: return s[1]))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64 if radial_fill else 128
	gt.height = 64 if radial_fill else 4
	if radial_fill:
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
	kept[stops.duplicate(true)] = gt
	return gt


## A radial glow of radius r at c (the current transform applies).
static func glow(ci: CanvasItem, c: Vector2, r: float, stops: Array, modulate: Color = Color.WHITE) -> void:
	ci.draw_texture_rect(radial(stops), Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), false, modulate)


## An elliptic glow (rx, ry) at c.
static func glow_ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, stops: Array, modulate: Color = Color.WHITE) -> void:
	ci.draw_texture_rect(radial(stops), Rect2(c.x - rx, c.y - ry, rx * 2.0, ry * 2.0), false, modulate)


## Painted flash shapes: long star of a rifle (vented flash hider), short
## bloom of a pistol, wide ragged cone of a shotgun, the thin plume that
## escapes a suppressor. Three of each, picked by the shot.
const FLASH_KINDS := {rifle = "star", ak = "star", smg = "star", mg = "star", pistol = "ball", revolver = "ball", shotgun = "cone", dbarrel = "cone", sniper = "plume", hunting = "star"}


static func flash_frame(kind: String, v: int) -> SpriteCache.Frame:
	return SpriteCache.frame("fl|%s|%d" % [kind, v], Rect2(-10, -16, 44, 32), func(g: VecCanvas) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = Humanoid.hash_of(kind) + v
		# [angle, length, half width] of each tongue
		var ts: Array = []
		match kind:
			"star":
				ts = [[0.0, 25.0, 3.4], [0.62, 12.0, 2.0], [-0.62, 12.0, 2.0], [1.35, 8.0, 1.6], [-1.35, 8.0, 1.6]]
			"cone":
				for i in 7:
					ts.append([-0.5 + i * 0.167, 19.0 + r.randf() * 9.0, 2.9])
			"plume":
				ts = [[0.0, 11.0, 1.4], [0.35, 6.0, 1.0], [-0.35, 6.0, 1.0]]
			_:
				ts = [[0.0, 13.0, 3.6], [0.8, 8.0, 2.2], [-0.8, 8.0, 2.2]]
		for pass_: Array in [[1.0, 1.0, Paint.rgba(255, 96, 20, 0.75)], [0.8, 0.72, Paint.rgba(255, 176, 60, 0.95)], [0.55, 0.42, Color("#fff6d8")]]:
			g.fill_style = pass_[2]
			for t: Array in ts:
				var a: float = float(t[0]) + r.randf_range(-0.09, 0.09)
				var l: float = float(t[1]) * float(pass_[0]) * r.randf_range(0.82, 1.1)
				var w: float = float(t[2]) * float(pass_[1])
				var u := Vector2(cos(a), sin(a))
				var n := Vector2(-u.y, u.x)
				g.begin_path()
				g.move_to(0, 0)
				var c1 := u * l * 0.4 + n * w
				var c2 := u * l * 0.4 - n * w
				g.quad_to(c1.x, c1.y, u.x * l, u.y * l)
				g.quad_to(c2.x, c2.y, 0, 0)
				g.fill()
		g.fill_style = g.radial_gradient(1.0, 0.0, 0.0, 1.0, 0.0, 5.0).add_stop(0.0, Color(1, 1, 1, 1)).add_stop(0.5, Paint.rgba(255, 230, 150, 0.9)).add_stop(1.0, Paint.rgba(255, 150, 40, 0.0))
		g.fill_rect(-5, -6, 12, 12), 2.0)


## Gun muzzle flash in weapon space at (mx, my): fa = 1..0 over 90 ms, fr
## the size. `weapon` picks the shape, `seed` (the shot's time) the
## variant and the tilt.
static func muzzle_flash(ci: CanvasItem, mx: float, my: float, fr: float, fa: float, weapon: String = "rifle", seed: float = 0.0) -> void:
	var kind: String = FLASH_KINDS.get(weapon, "star")
	var big := fr * (0.6 if kind == "plume" else 1.6 if kind == "cone" else 1.3)
	glow_ellipse(ci, Vector2(mx + fr * 0.4, my), big, big * 0.8, HALO, Color(1, 1, 1, fa * 0.8))
	# White and full for the first moment, then another tongue pattern,
	# shorter, burning out.
	var late := fa < 0.62
	var f := flash_frame(kind, (int(seed) + int(late)) % 3)
	var k := fr / 15.0 * (0.5 + 0.55 * fa if late else 1.15)
	var flip := -1.0 if int(seed / 3.0) % 2 else 1.0
	var r := f.rect()
	ci.draw_texture_rect_region(f.tex, Rect2(mx + r.position.x * k, my + r.position.y * k, r.size.x * k, r.size.y * k),
		Rect2(Vector2(0, 0 if flip > 0 else f.tex.get_height()), Vector2(f.tex.get_width(), f.tex.get_height() * flip)), Color(1, 1, 1, minf(1.0, fa * 1.5)))


## Round flash with a white core (turret, rooftop sniper).
static func round_flash(ci: CanvasItem, c: Vector2, r: float, core: float, fa: float) -> void:
	glow(ci, c, r * 1.4, HALO, Color(1, 1, 1, fa * 0.8))
	muzzle_flash(ci, c.x - core, c.y, r, fa, "mg", fa * 90.0)


const HALO := [[0.0, Color(1.0, 0.78, 0.4, 0.75)], [0.35, Color(1.0, 0.5, 0.15, 0.32)], [1.0, Color(1.0, 0.35, 0.08, 0.0)]]


## A soft, lumpy puff (smoke, dust, blood mist), tinted when drawn.
static func puff_frame(v: int) -> SpriteCache.Frame:
	return SpriteCache.frame("puff|%d" % v, Rect2(-16, -16, 32, 32), func(g: VecCanvas) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 31 + v
		for i in 7:
			var a := i / 7.0 * TAU + r.randf()
			var d := 0.0 if i == 0 else r.randf_range(4.0, 7.5)
			var c := Vector2(cos(a), sin(a)) * d
			var rad := 9.0 if i == 0 else r.randf_range(5.0, 8.0)
			g.fill_style = g.radial_gradient(c.x, c.y, 0.0, c.x, c.y, rad).add_stop(0.0, Color(1, 1, 1, 0.42)).add_stop(0.6, Color(1, 1, 1, 0.18)).add_stop(1.0, Color(1, 1, 1, 0.0))
			g.fill_rect(c.x - rad, c.y - rad, rad * 2.0, rad * 2.0), 1.0)


## Blood leaving a wound towards +x: a ragged crown of tongues with drops
## torn off their tips. Drawn wet: dark body, lit upper edges.
static func splat_frame(v: int) -> SpriteCache.Frame:
	return SpriteCache.frame("splat|%d" % v, Rect2(-8, -16, 40, 32), func(g: VecCanvas) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 77 + v * 13
		var ts: Array = []
		for i in 8:
			ts.append([-0.95 + i * 0.27 + r.randf_range(-0.09, 0.09), r.randf_range(8.0, 24.0) * (1.0 - 0.35 * absf(i - 3.5) / 3.5), r.randf_range(1.0, 2.1)])
		for pass_: Array in [[1.0, 1.0, Color("#4a0606")], [0.86, 0.66, Color("#7c0c0a")], [0.6, 0.26, Color("#b8281e")]]:
			g.fill_style = pass_[2]
			for t: Array in ts:
				var u := Vector2(cos(t[0]), sin(t[0]))
				var n := Vector2(-u.y, u.x)
				var l := float(t[1]) * float(pass_[0])
				var w := float(t[2]) * float(pass_[1])
				var up := Vector2(0, -0.35) if pass_[1] < 0.5 else Vector2.ZERO
				g.begin_path()
				g.move_to(up.x, up.y)
				var c1 := u * l * 0.5 + n * w + up
				var c2 := u * l * 0.5 - n * w + up
				g.quad_to(c1.x, c1.y, u.x * l + up.x, u.y * l + up.y)
				g.quad_to(c2.x, c2.y, up.x, up.y)
				g.fill()
				# The drop beyond the tip.
				var d := u * (float(t[1]) + 2.4) + up
				g.begin_path()
				g.ellipse(d.x, d.y, 1.5 * w, 0.8 * w, float(t[0]), 0.0, TAU)
				g.fill(), 2.0)


## One tongue-edged mass of flame, white, to be tinted: a blast lays the
## same masses down several times, hotter and smaller each time, so that
## they melt into one fire whatever their number. Torn on top, where it
## is drawn upwards, blunt below; four of them, none round.
static func fire_frame(v: int) -> SpriteCache.Frame:
	return SpriteCache.frame("fire|%d" % v, Rect2(-24, -28, 48, 48), func(g: VecCanvas) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 5 + v * 31
		var ph: Array[float] = []
		for i in 5:
			ph.append(r.randf() * TAU)
		var stretch := Vector2(r.randf_range(0.82, 1.12), r.randf_range(0.8, 1.02))
		var n := 72
		for pass_: Array in [[1.0, 0.28], [0.93, 0.45], [0.85, 1.0]]:
			g.fill_style = Color(1, 1, 1, pass_[1])
			g.begin_path()
			for i in n:
				var a := i / float(n) * TAU
				var up := maxf(0.0, -sin(a))
				# Broad lobes, then the ragged edge, sharper towards the top.
				var d := 1.0 + 0.17 * sin(a * 2.0 + ph[0]) + 0.13 * sin(a * 3.0 + ph[1]) + 0.06 * sin(a * 7.0 + ph[2])
				d += (0.05 + 0.13 * up) * absf(sin(a * 5.5 + ph[3])) + (0.03 + 0.05 * up) * sin(a * 17.0 + ph[4])
				var q := Vector2(cos(a), sin(a)) * stretch * 14.0 * d * float(pass_[0]) + Vector2(0.0, -2.5 * up)
				g.line_to(q.x, q.y)
			g.close_path()
			g.fill(), 1.6)


## Heavy smoke: billows lit from above, black underneath. The tint sets
## its colour, white being pale ash.
static func smoke_frame(v: int) -> SpriteCache.Frame:
	return SpriteCache.frame("smoke|%d" % v, Rect2(-20, -20, 40, 40), func(g: VecCanvas) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 211 + v * 17
		for i in 10:
			var a := i / 10.0 * TAU * 1.7
			var d := (1.0 - i / 10.0) * 11.0
			var c := Vector2(cos(a) * d, sin(a) * d + (3.0 - i * 0.6))
			var rad := r.randf_range(6.4, 8.8)
			var lum := 0.34 + 0.05 * i
			g.fill_style = g.radial_gradient(c.x + 1.2, c.y - rad * 0.55, 0.0, c.x, c.y, rad).add_stop(0.0, Color(lum + 0.3, lum + 0.28, lum + 0.26, 0.9)).add_stop(0.6, Color(lum, lum * 0.96, lum * 0.92, 0.7)).add_stop(1.0, Color(lum * 0.5, lum * 0.48, lum * 0.46, 0.0))
			g.fill_rect(c.x - rad, c.y - rad, rad * 2.0, rad * 2.0), 1.4)


## Draws a square effect frame of radius r at c, turned by `rot`.
static func stamp(ci: CanvasItem, f: SpriteCache.Frame, base: Transform2D, c: Vector2, r: float, rot: float, col: Color) -> void:
	var k := r * 2.0 / f.w
	ci.draw_set_transform_matrix(base * Transform2D(rot, Vector2(k, k), 0.0, c))
	ci.draw_texture_rect(f.tex, f.rect(), false, col)


## Draws a puff of radius r at c in the current transform.
static func puff(ci: CanvasItem, v: int, c: Vector2, r: float, col: Color) -> void:
	var f := puff_frame(absi(v) % 4)
	ci.draw_texture_rect(f.tex, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), false, col)


## Smoke drifting off a barrel for half a second after the shot, in the
## actor's upright space (c = the muzzle).
static func barrel_smoke(ci: CanvasItem, c: Vector2, age: float, weapon: String, seed: float) -> void:
	var n := 4 if FLASH_KINDS.get(weapon, "star") == "cone" else 2
	n = ceili(n * Gfx.particles())
	for i in n:
		var t := (age - 40.0 - i * 60.0) / 620.0
		if t <= 0.0 or t >= 1.0:
			continue
		var drift := Vector2(5.0 + i * 5.0 + 9.0 * t, -3.0 * t - 12.0 * t * t)
		puff(ci, int(seed) + i, c + drift, 3.0 + 7.0 * t, Color(0.62, 0.62, 0.6, 0.34 * (1.0 - t) * minf(1.0, t * 6.0)))


const FLASH := [[0.0, Color(1, 230 / 255.0, 80 / 255.0, 1)], [0.4, Color(1, 100 / 255.0, 0, 0.7)], [1.0, Color(1, 50 / 255.0, 0, 0)]]
const SHADOW := [[0.0, Color(0, 0, 0, 0.55)], [1.0, Color(0, 0, 0, 0)]]


static var _contact: Texture2D


## Soft contact shadow under an actor's feet (dContactShadow).
static func contact_shadow(ci: CanvasItem, x: float, y: float, sc: float = 1.0, w: float = 16.0) -> void:
	if _contact == null:
		_contact = radial(SHADOW)
	var r := Vector2(w * sc, w * sc * 0.28)
	ci.draw_texture_rect(_contact, Rect2(Vector2(x, y) - r, r * 2.0), false)
	# Tight and dark where the feet touch.
	r = Vector2(w * sc * 0.6, w * sc * 0.13)
	ci.draw_texture_rect(_contact, Rect2(Vector2(x, y + 1.0 * sc) - r, r * 2.0), false)


## The shadow an actor's frame throws on the ground: towards the viewer
## from the moon behind the street, and away from the strongest lamp or
## gun flash near it (Lighting.caster_at). `xf` is the actor's transform
## (feet at its origin); needs the actors' material.
## `local` places a part (a head) in the actor's space; k = its strength.
static func cast_shadow(ci: CanvasItem, f: SpriteCache.Frame, xf: Transform2D, local: Transform2D = Transform2D.IDENTITY, k: float = 1.0) -> void:
	var p := xf.origin
	var side := signf(xf.x.x) if xf.x.x != 0.0 else 1.0
	if Lighting.moon > 0.0:
		var lean := clampf((p.x - Lighting.MOON_POS.x) / 520.0, -0.9, 0.9)
		_shadow_quad(ci, f, xf, lean * side, 0.34, 0.6 * Lighting.moon * k, local)
	if Gfx.level == Gfx.LOW:
		return
	var c := Lighting.caster_at(p)
	if float(c["k"]) > 0.08:
		_shadow_quad(ci, f, xf, float(c["dir"]) * 1.25 * side, 0.13, 0.7 * float(c["k"]) * k, local)


static func _shadow_quad(ci: CanvasItem, f: SpriteCache.Frame, xf: Transform2D, lean: float, squash: float, a: float, local: Transform2D) -> void:
	ci.draw_set_transform_matrix(xf * Transform2D(Vector2(1, 0), Vector2(-lean, -squash), Vector2.ZERO) * local)
	var ts := f.tex.get_size()
	ci.draw_texture_rect_region(f.tex, f.rect(), Rect2(ts.x * 6.0, 0.0, ts.x, ts.y), Color(0.0, 0.0, 0.02, a), false, false)
