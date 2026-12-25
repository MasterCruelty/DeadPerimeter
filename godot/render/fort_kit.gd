class_name FortKit
## What the fort shows of what was built and bought: a gun rack and a
## bench at the foot of the wall, crates, the infirmary's tent and the
## laboratory's module on the roof, snow on top of it all. Painted into
## the wall's texture (Base.paint), so it costs nothing while playing.
##
## A fort's look is one number, Base's `fit`:
##   bits 0-1 wall plating, 2-3 gunsmith, 4-5 infirmary, 6 workbench,
##   7 laboratory, 8 snow

const INK := Base.INK


static func fit_of(gs: Dictionary, snow: bool = false) -> int:
	var f := DDifficulty.fort_level(gs, "wall") | (DDifficulty.fort_level(gs, "guns") << 2) | (DDifficulty.fort_level(gs, "infirmary") << 4)
	for i in 2:
		var b: Variant = gs.get(["workbench", "researchLab"][i])
		if b is Dictionary and b.get("built", false):
			f |= 64 << i
	return f | (256 if snow else 0)


## Behind the parapet.
static func roof(p: Scenery.Pen, top: float, fit: int) -> void:
	var inf := (fit >> 4) & 3
	if inf > 0:
		_tent(p, 6.0, top - 2.0, 15.0 + inf * 3.0, inf)
	if fit & 128:
		_lab(p, 45.0, top - 3.0)


## A field hospital's tent; a second level lights it, a third puts the
## cross on a flag above it.
static func _tent(p: Scenery.Pen, x: float, y: float, w: float, level: int) -> void:
	var h := w * 1.35
	var out := PackedVector2Array([Vector2(x - w, y), Vector2(x - w * 0.92, y - h * 0.55), Vector2(x, y - h), Vector2(x + w * 0.92, y - h * 0.55), Vector2(x + w, y)])
	var ring := out.duplicate()
	ring.append(out[0])
	p.path(ring, 2.0, INK)
	p.surf_poly(Scenery.SHEET, out, Color("#a8a694"), Vector2(40, 90))
	p.poly(PackedVector2Array([Vector2(x, y - h), Vector2(x + w * 0.92, y - h * 0.55), Vector2(x + w, y), Vector2(x + w * 0.2, y)]), Color(0, 0, 0, 0.28), false)
	p.line(x - w * 0.92, y - h * 0.55, x + w * 0.92, y - h * 0.55, 0.8, Color(0, 0, 0, 0.5))
	if level >= 2:
		p.glow(x, y - h * 0.3, w * 0.9, h * 0.42, Color(1.0, 0.82, 0.5, 0.42))
	var c := Color("#c22c24")
	var u := w * 0.17
	p.circ(x, y - h * 0.55, u * 2.3, Color("#e6e2d4"))
	p.rect(x - u * 0.55, y - h * 0.55 - u * 1.6, u * 1.1, u * 3.2, c)
	p.rect(x - u * 1.6, y - h * 0.55 - u * 0.55, u * 3.2, u * 1.1, c)
	if level >= 3:
		var fx := x - w * 0.55
		p.line(fx, y - h * 0.7, fx, y - h - 20, 1.4, INK)
		p.rect(fx, y - h - 21, 17, 12, INK)
		p.rect(fx + 0.8, y - h - 20.2, 15.4, 10.4, Color("#dedaca"))
		p.rect(fx + 7.2, y - h - 18.6, 2.6, 7.2, c)
		p.rect(fx + 4.9, y - h - 16.3, 7.2, 2.6, c)


## A container with green light behind its panes and a dish.
static func _lab(p: Scenery.Pen, x: float, y: float) -> void:
	p.rect(x - 1, y - 25, 38, 25, INK)
	p.surf(Scenery.SHEET, x, y - 24, 36, 24, Color("#5b6a66"), Vector2(320, 14))
	p.rect(x, y - 24, 36, 1.0, Color(0.8, 0.9, 1.0, 0.4))
	for i in 2:
		p.rect(x + 5 + i * 14, y - 19, 11, 7.6, INK)
		p.vgrad(x + 6 + i * 14, y - 18, 9, 5.6, Color(0.62, 1.0, 0.72), Color(0.18, 0.52, 0.34))
	p.glow(x + 18, y - 15, 28, 15, Color(0.30, 1.0, 0.55, 0.30))
	p.line(x + 30, y - 24, x + 30, y - 34, 1.4, INK)
	p.save()
	p.at(x + 30, y - 36, 1, 1, -0.6)
	p.ell(0, 0, 8.6, 4.4, INK)
	p.ell(0, -0.4, 7.4, 3.4, Color("#9aa2a4"))
	p.ell(0.4, 0.2, 5.0, 2.0, Color("#5a6266"))
	p.line(0, 0, 0, -7, 0.9, Color("#c8ccce"))
	p.restore()


## At the foot of the wall, behind the sandbags.
static func foot(p: Scenery.Pen, GY: float, fit: int) -> void:
	var guns := (fit >> 2) & 3
	if guns > 0:
		_rack(p, -8.0, GY + 2.0, guns)
	if fit & 64:
		_bench(p, 42.0, GY + 3.0)


static func _rack(p: Scenery.Pen, x: float, y: float, level: int) -> void:
	p.rect(x - 1, y - 42, 34, 42, INK)
	p.surf(Scenery.PLANKS, x, y - 41, 32, 40, Color("#4a3a26"), Vector2(60, 30))
	p.rect(x + 1.5, y - 39, 29, 36, Color(0, 0, 0, 0.45))
	for yy: float in [y - 30, y - 10]:
		p.rect(x + 1, yy, 30, 2.4, Color("#6e5636"))
	for i in 2 + level:
		var gx := x + 5.0 + i * 5.4
		p.line(gx, y - 4, gx + 0.6, y - 14, 3.2, Color("#5c4022") if i % 2 else Color("#26282a"))
		p.line(gx + 0.6, y - 14, gx + 1.0, y - 24, 2.4, Color("#3a3e42"))
		p.line(gx + 1.0, y - 24, gx + 1.4, y - 37, 1.2, Color("#50555a"))
		p.line(gx + 0.2, y - 14, gx + 0.8, y - 36, 0.5, Color(0.75, 0.82, 0.95, 0.5))
	# Crates of rounds, one more a level.
	for i in level - 1:
		var cy := y - i * 9.0
		p.rect(x + 34, cy - 9.6, 17, 9.6, INK)
		p.surf(Scenery.PLANKS, x + 34.8, cy - 8.8, 15.4, 8, Color("#59603a"), Vector2(i * 30, 5))
		p.rect(x + 39, cy - 6.6, 7, 3.2, Color(0.85, 0.78, 0.5, 0.65))
	if level >= 2:
		p.rect(x + 11, y - 47, 10, 2.4, INK)
		p.glow(x + 16, y - 40, 22, 26, Color(1.0, 0.74, 0.36, 0.38))


## Vice, tools on the wall, a work lamp.
static func _bench(p: Scenery.Pen, x: float, y: float) -> void:
	p.rect(x, y - 38, 32, 15, INK)
	p.surf(Scenery.PLANKS, x + 0.8, y - 37.2, 30.4, 13.4, Color("#5a4830"), Vector2(11, 44))
	for i in 5:
		p.line(x + 4 + i * 5.6, y - 35, x + 4 + i * 5.6, y - 27 + (i % 3), 1.5, Color("#9aa0a4") if i % 2 else Color("#b8752c"))
	p.rect(x - 1, y - 17, 36, 4.4, INK)
	p.surf(Scenery.PLANKS, x, y - 16.2, 34, 2.8, Color("#8a6a40"), Vector2(80, 3))
	for lx: float in [x + 1.5, x + 29.5]:
		p.rect(lx, y - 13, 3, 13, INK)
	p.rect(x + 5, y - 22, 7, 5, INK)
	p.rect(x + 6, y - 21.4, 5, 3.8, Color("#4a6a86"))
	p.line(x + 24, y - 17, x + 21, y - 27, 1.2, INK)
	p.poly(PackedVector2Array([Vector2(x + 16, y - 25), Vector2(x + 21, y - 30), Vector2(x + 24, y - 26)]), Color("#c0a040"))
	p.glow(x + 16, y - 19, 21, 12, Color(1.0, 0.84, 0.52, 0.45))


## The last state of the wall: a gap down to the rooms behind.
static func breach(p: Scenery.Pen, top: float, GY: float) -> void:
	var r := Skyline.rng(41)
	var c := Vector2(62, GY - 52)
	for ring: Array in [[1.16, Color("#7c776c")], [1.0, Color("#3a3732")], [0.86, Color("#0c0a0a")]]:
		var rr := Skyline.rng(43)
		var pts := PackedVector2Array()
		for i in 26:
			var t := TAU * i / 26.0
			pts.append(c + Vector2(cos(t) * 28.0, sin(t) * 40.0) * float(ring[0]) * (0.80 + rr.randf() * 0.28))
		p.poly(pts, ring[1])
	# A room with its light still on, a beam fallen across it.
	p.glow(c.x + 4, c.y + 6, 21, 25, Color(1.0, 0.48, 0.16, 0.55))
	p.rect(c.x - 16, c.y - 22, 30, 3, Color("#241c18"))
	p.line(c.x - 18, c.y + 18, c.x + 17, c.y - 14, 5.4, INK)
	p.line(c.x - 18, c.y + 18, c.x + 17, c.y - 14, 3.6, Color("#5a4632"))
	for i in 12:
		var t := r.randf() * TAU
		var o := c + Vector2(cos(t) * 26.0, sin(t) * 37.0)
		p.path(PackedVector2Array([o, o.lerp(c, 0.18 + r.randf() * 0.1) + Vector2(StreetArt.rfn(r, 3), StreetArt.rfn(r, 3)), o.lerp(c, 0.34 + r.randf() * 0.12) + Vector2(0, 3)]), 1.1, Color("#7a4a30"))
	# Cracks running from it to the gate and the top.
	for q: Array in [[86, GY - 72, 96, GY - 84, 92, GY - 100, 104, GY - 118, 100, top + 6], [38, GY - 76, 26, GY - 92, 32, GY - 112, 20, top + 8]]:
		p.path(StreetArt._pts(q), 2.6, Color(0.02, 0.02, 0.02, 0.95))
	StreetArt.rubble(p, c.x, GY + 9, 0.9, 79, 86, Color(0.38, 0.37, 0.34))
	StreetArt.rubble(p, c.x + 18, GY + 14, 0.6, 80, 60, Color(0.30, 0.29, 0.28))


## Snow lying along the top, on the tower and on the sandbags.
static func snow(p: Scenery.Pen, top: float, GY: float, WX: float, stage: int) -> void:
	var r := Skyline.rng(57)
	for seg: Array in ([[-20, 34], [68, 116], [160, WX + 12]] if stage >= 2 else [[-20, WX + 12]]):
		_lay(p, r, float(seg[0]), float(seg[1]), top - 9.5, 5.0)
	_lay(p, r, -20.0, WX + 94.0, GY + 1.5, 4.0)
	_lay(p, r, -20.0, WX + 98.0, GY + 10.5, 4.0)
	var x := Base.TOWER_X
	var cy := top - 52.0
	p.poly(PackedVector2Array([Vector2(x - 25, cy - 31), Vector2(x - 24, cy - 35), Vector2(x - 2, cy - 46), Vector2(x + 24, cy - 35), Vector2(x + 25, cy - 31), Vector2(x - 2, cy - 42)]), Weather.SNOW)
	_lay(p, r, 98.0, 148.0, GY - 98.5, 2.6)


## A bank of snow from x0 to x1 resting on `y`.
static func _lay(p: Scenery.Pen, r: RandomNumberGenerator, x0: float, x1: float, y: float, h: float) -> void:
	var pts := PackedVector2Array([Vector2(x0, y + 1.6)])
	var x := x0
	while x < x1:
		pts.append(Vector2(x, y - h * (0.45 + 0.55 * r.randf())))
		x += 5.0 + r.randf() * 5.0
	pts.append(Vector2(x1, y))
	pts.append(Vector2(x1, y + 1.6))
	p.poly(pts, Weather.SNOW)
	p.path(pts.slice(1, pts.size() - 1), 0.8, Color(1, 1, 1, 0.55))
	p.rect(x0, y + 0.6, x1 - x0, 1.4, Color(0.30, 0.38, 0.54, 0.5))
