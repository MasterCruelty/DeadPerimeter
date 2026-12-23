class_name Skyline
## The ruined city in the distance, for the siege and the sorties: rows
## of buildings painted through a Scenery.Pen, back to front, each row
## with its own colours and amount of detail.
##
## A palette (`pal`) is {wall, side, rim, dark, lit: [Color], lit_k,
## haze, detail}: detail 0 silhouettes with window dots, 1 windows with
## floors, 2 worn walls, sills, pipes and balconies.

static func rf(r: RandomNumberGenerator, a: float, b: float) -> float:
	return lerpf(a, b, r.randf())


static func rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


## A row of buildings from x0 to x1 standing on `base`. `skip`: ranges
## [x0, x1] left free.
static func row(p: Scenery.Pen, seed: int, x0: float, x1: float, base: float, pal: Dictionary, o: Dictionary, skip: Array = []) -> void:
	var r := rng(seed)
	var x := x0
	var i := 0
	while x < x1:
		var w := rf(r, o["w0"], o["w1"])
		# Heights in waves, so the row has a shape and not a comb's edge.
		var wave := 0.5 + 0.5 * sin(x * float(o.get("wave", 0.009)) + seed)
		var h := lerpf(float(o["h0"]), float(o["h1"]), clampf(wave * 0.7 + r.randf() * 0.45, 0.0, 1.0))
		var free := false
		for s: Array in skip:
			if x < float(s[1]) and x + w > float(s[0]):
				free = true
		var sub := r.randi()
		if not free and not p.out(Rect2(x - 20, base - h - 80, w + 40, h + 80)):
			building(p, rng(sub), x, w, h, base, pal, "", i)
		x += w + rf(r, 0.0, o.get("gap", 6.0))
		i += 1


## One building. `kind` "" picks one from the stream.
static func building(p: Scenery.Pen, r: RandomNumberGenerator, x: float, w: float, h: float, base: float, pal: Dictionary, kind: String = "", idx: int = 0) -> void:
	var detail: int = pal["detail"]
	if kind == "":
		var v := r.randf()
		kind = "broken" if v < 0.34 else "setback" if v < 0.52 else "skeleton" if v < 0.62 and detail > 0 else "gable" if v < 0.70 and h < 130.0 else "slab"
	var top := base - h
	var wall: Color = (pal["wall"] as Color).lerp(pal["side"], r.randf() * 0.35)
	wall = wall * rf(r, 0.86, 1.14)
	wall.a = 1.0
	var side: Color = pal["side"]
	# The side wall turned away from the viewer gives the block a volume.
	var sw := w * rf(r, 0.14, 0.26)
	var left := r.randf() < 0.5
	var fx := x + (sw if left else 0.0)
	var fw := w - sw
	if kind == "skeleton":
		_skeleton(p, r, x, w, h, base, wall, pal)
		return
	var tops := _top_edge(r, kind, fx, fw, top, h)
	var front := tops.duplicate()
	front.append(Vector2(fx + fw, base))
	front.append(Vector2(fx, base))
	var sx := x if left else fx + fw
	var sy0: float = (tops[0] as Vector2).y if left else (tops[tops.size() - 1] as Vector2).y
	var drop := rf(r, 1.0, 5.0)
	var spts := PackedVector2Array([Vector2(sx, sy0 + (drop if left else 0.0)), Vector2(sx + sw, sy0 + (0.0 if left else drop)), Vector2(sx + sw, base), Vector2(sx, base)])
	if detail >= 2:
		p.surf_poly(Scenery.FAR_WALL, spts, side, Vector2(idx * 77.0, 0))
		p.surf_poly(Scenery.BRICK if r.randf() < 0.45 else Scenery.FAR_WALL, front, wall, Vector2(idx * 91.0, 13))
	else:
		p.poly(spts, side, false)
		p.poly(front, wall)
	if kind == "broken":
		_wound(p, r, tops, wall, pal)
	# Edge catching the moon.
	var rim: Color = pal["rim"]
	p.path(tops, 0.9 if detail < 2 else 1.2, rim)
	p.line(fx if left else fx + fw, sy0, fx if left else fx + fw, base, 0.8, Color(rim, rim.a * 0.55))
	_windows(p, r, fx, fw, tops, base, wall, pal)
	if detail >= 1:
		_side_windows(p, r, sx, sw, sy0 + 10, base, pal)
	if detail >= 2:
		_dress(p, r, fx, fw, top, base, wall, pal)
	if kind != "broken" and kind != "gable":
		_roof(p, r, fx, fw, top if kind == "slab" else (tops[2] as Vector2).y if tops.size() > 4 else top, wall, pal)


static func _top_edge(r: RandomNumberGenerator, kind: String, x: float, w: float, top: float, h: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	match kind:
		"broken":
			# A bite out of one corner or the middle of the top.
			var y := top + rf(r, 0.0, h * 0.08)
			var n := maxi(6, int(w / 6.0))
			var deep := minf(rf(r, 0.12, 0.36) * h, w * 0.75)
			# Mostly a corner gone, floor by floor.
			var c := 0.0 if r.randf() < 0.4 else 1.0 if r.randf() < 0.7 else rf(r, 0.3, 0.7)
			var reach := rf(r, 0.55, 0.85)
			for i in n + 1:
				var t := i / float(n)
				var bite := maxf(0.0, 1.0 - absf(t - c) / reach)
				var step := floorf(bite * 4.0 + r.randf() * 0.7) / 4.0
				o.append(Vector2(x + w * t, y + step * deep + rf(r, -1.5, 2.5)))
		"setback":
			var a := w * rf(r, 0.14, 0.26)
			var b := w * rf(r, 0.14, 0.26)
			var d := h * rf(r, 0.10, 0.24)
			o = PackedVector2Array([Vector2(x, top + d), Vector2(x + a, top + d), Vector2(x + a, top), Vector2(x + w - b, top), Vector2(x + w - b, top + d * 0.8), Vector2(x + w, top + d * 0.8)])
		"gable":
			o = PackedVector2Array([Vector2(x, top + 12), Vector2(x + w * 0.5, top - 4), Vector2(x + w, top + 12)])
		_:
			o = PackedVector2Array([Vector2(x, top), Vector2(x + w, top)])
	return o


static func _y_at(tops: PackedVector2Array, x: float) -> float:
	for i in tops.size() - 1:
		if x >= tops[i].x and x <= tops[i + 1].x:
			var d := tops[i + 1].x - tops[i].x
			return maxf(tops[i].y, tops[i + 1].y) if d < 0.01 else lerpf(tops[i].y, tops[i + 1].y, (x - tops[i].x) / d)
	return tops[0].y


## The torn floors under a broken top: dark cells, slabs and rebar.
static func _wound(p: Scenery.Pen, r: RandomNumberGenerator, tops: PackedVector2Array, wall: Color, pal: Dictionary) -> void:
	var low := PackedVector2Array()
	for i in tops.size():
		low.append(tops[i] + Vector2(0, rf(r, 5.0, 13.0)))
	var pts := tops.duplicate()
	low.reverse()
	pts.append_array(low)
	p.poly(pts, Color(wall * 0.42, 1.0), false)
	var rim: Color = pal["rim"]
	for i in range(1, tops.size() - 1):
		var t := tops[i]
		if r.randf() < 0.5:
			p.line(t.x - rf(r, 2.0, 7.0), t.y + rf(r, 3.0, 9.0), t.x + rf(r, 2.0, 6.0), t.y + rf(r, 3.0, 9.0), 1.3, Color(wall * 1.25, 1.0))
		if r.randf() < 0.45:
			p.line(t.x, t.y + 2, t.x + rf(r, -4.0, 4.0), t.y - rf(r, 3.0, 11.0), 0.6, Color(rim, rim.a * 0.8))


static func _windows(p: Scenery.Pen, r: RandomNumberGenerator, x: float, w: float, tops: PackedVector2Array, base: float, wall: Color, pal: Dictionary) -> void:
	var detail: int = pal["detail"]
	var dx := float([6.5, 8.5, 12.0][detail]) * rf(r, 0.9, 1.25)
	var dy := float([8.0, 11.0, 15.0][detail]) * rf(r, 0.92, 1.15)
	var ww := dx * rf(r, 0.40, 0.62)
	var wh := dy * rf(r, 0.45, 0.62)
	var n := int((w - dx * 0.5) / dx)
	if n < 1:
		return
	var m := (w - (n - 1) * dx - ww) / 2
	var top := INF
	for t in tops:
		top = minf(top, t.y)
	var lit: Array = pal["lit"]
	var y := base - 6.0 - wh
	var dark: Color = pal["dark"]
	# Which floors still have somebody, or a fire.
	while y > top + 5:
		var alive := r.randf() < float(pal["lit_k"]) * 2.2
		var burnt := detail > 0 and r.randf() < 0.10
		if detail == 2:
			p.rect(x + 1, y + wh + 2.6, w - 2, 0.9, Color(wall * 0.72, 1.0))
		for i in n:
			var wx := x + m + i * dx
			var v := r.randf()
			var u := r.randf()
			if y < maxf(_y_at(tops, wx), _y_at(tops, wx + ww)) + 7.0:
				continue
			if v < 0.10 and not alive:
				continue
			if alive and v < 0.42:
				var c: Color = lit[int(u * lit.size()) % lit.size()]
				p.rect(wx, y, ww, wh, c)
				if detail > 0:
					p.glow(wx + ww / 2, y + wh / 2, ww * 2.2, wh * 1.8, Color(c.r, c.g, c.b, 0.20))
				if detail == 2:
					# A curtain, a bar, somebody's outline.
					p.rect(wx + ww * 0.46, y, 0.7, wh, Color(wall * 0.5, 1.0))
					if u < 0.4:
						p.rect(wx, y, ww, wh * 0.4, Color(wall * 0.6, 0.6))
				continue
			p.rect(wx, y, ww, wh, dark if v > 0.2 else Color(dark * 0.55, 1.0))
			if detail == 2:
				p.rect(wx - 0.6, y + wh, ww + 1.2, 1.0, Color(wall * 1.35, 1.0))
				if u < 0.22:
					p.rect(wx + 0.6, y + 0.5, ww * 0.42, wh * 0.5, Color(0.42, 0.50, 0.66, 0.16))
				elif u < 0.34:
					p.line(wx - 0.5, y + wh * 0.3, wx + ww + 0.5, y + wh * 0.6, 1.4, Color(wall * 1.15, 1.0))
			if burnt:
				p.vgrad(wx - 1.5, y - dy * 0.8, ww + 3, dy * 0.8, Color(0, 0, 0, 0), Color(0, 0, 0, 0.55))
		y -= dy


static func _side_windows(p: Scenery.Pen, r: RandomNumberGenerator, x: float, w: float, top: float, base: float, pal: Dictionary) -> void:
	if w < 8.0:
		return
	var y := base - 12.0
	var dark: Color = pal["dark"]
	while y > top:
		if r.randf() < 0.6:
			p.rect(x + w * 0.36, y, w * 0.28, 5.0, Color(dark, 0.8))
		y -= 13.0


## Ledges, pipes, balconies, stains: only on the nearest rows.
static func _dress(p: Scenery.Pen, r: RandomNumberGenerator, x: float, w: float, top: float, base: float, wall: Color, pal: Dictionary) -> void:
	var rim: Color = pal["rim"]
	if r.randf() < 0.5:
		var px := x + rf(r, 3.0, w - 5.0)
		p.rect(px, top + 14, 1.8, base - top - 14, Color(wall * 0.62, 1.0))
		p.rect(px, top + 14, 0.6, base - top - 14, Color(rim, rim.a * 0.6))
	if r.randf() < 0.42 and w > 44.0:
		# Fire escape: landings joined by flights of steps.
		var fx := x + rf(r, 5.0, w - 34.0)
		var y := base - 34.0
		var flip := false
		while y > top + 26:
			p.rect(fx, y, 26, 1.4, Color(0.02, 0.025, 0.04, 1.0))
			p.rect(fx, y - 6, 26, 0.7, Color(0.02, 0.025, 0.04, 1.0))
			for k in 6:
				p.rect(fx + k * 5.0, y - 6, 0.6, 6, Color(0.02, 0.025, 0.04, 1.0))
			p.line(fx + (4.0 if flip else 22.0), y, fx + (22.0 if flip else 4.0), y + 22, 1.4, Color(0.02, 0.025, 0.04, 1.0))
			flip = not flip
			y -= 22.0
	for i in 2:
		if r.randf() < 0.5:
			var sx := x + r.randf() * w
			p.vgrad(sx, rf(r, top + 8, base - 40), rf(r, 4.0, 10.0), 36, Color(0, 0, 0, 0.30), Color(0, 0, 0, 0))


static func _roof(p: Scenery.Pen, r: RandomNumberGenerator, x: float, w: float, top: float, wall: Color, pal: Dictionary) -> void:
	var dark := Color(wall * 0.72, 1.0)
	var rim: Color = pal["rim"]
	p.rect(x - 1, top - 2.5, w + 2, 3.2, dark)
	p.rect(x - 1, top - 2.5, w + 2, 0.7, rim)
	var v := r.randf()
	if v < 0.26 and w > 24.0:
		var tx := x + rf(r, 5.0, w - 19.0)
		for lx: float in [0.0, 5.0, 11.0]:
			p.rect(tx + lx, top - 13, 1.2, 12, dark)
		p.line(tx, top - 3, tx + 11, top - 12, 0.7, dark)
		p.rect(tx - 2, top - 27, 16, 14, dark)
		p.poly(PackedVector2Array([Vector2(tx - 3, top - 27), Vector2(tx + 6, top - 34), Vector2(tx + 15, top - 27)]), dark)
		p.rect(tx + 12.6, top - 27, 1.2, 14, rim)
	elif v < 0.46:
		_mast(p, x + rf(r, 4.0, w - 4.0), top, rf(r, 18.0, 44.0), dark, r.randf() < 0.5)
	elif v < 0.62 and w > 30.0:
		var bx := x + rf(r, 2.0, w - 26.0)
		p.rect(bx, top - 9, 13, 8, dark)
		p.rect(bx, top - 9, 13, 0.8, rim)
		p.rect(bx + 16, top - 6, 8, 5, dark)
	elif v < 0.72 and w > 40.0:
		# The frame of a billboard, its sheet torn.
		var bx := x + rf(r, 2.0, w - 38.0)
		p.rect(bx + 5, top - 10, 1.4, 9, dark)
		p.rect(bx + 28, top - 10, 1.4, 9, dark)
		p.rect(bx, top - 28, 35, 18, dark)
		p.poly(PackedVector2Array([Vector2(bx + 1.5, top - 26), Vector2(bx + 22, top - 26), Vector2(bx + 17, top - 19), Vector2(bx + 20, top - 12), Vector2(bx + 1.5, top - 12)]), Color(wall * 1.6, 1.0))


static func _mast(p: Scenery.Pen, x: float, y: float, h: float, col: Color, lamp: bool) -> void:
	p.line(x, y, x, y - h, 1.2, col)
	for k in 3:
		p.line(x - 5 + k, y - h * (0.55 + k * 0.16), x + 5 - k, y - h * (0.55 + k * 0.16), 0.7, col)
	p.line(x, y - h * 0.8, x - h * 0.22, y, 0.45, col)
	p.line(x, y - h * 0.8, x + h * 0.22, y, 0.45, col)
	if lamp:
		p.glow(x, y - h, 6, 6, Color(1.0, 0.12, 0.08, 0.5))
		p.circ(x, y - h, 1.0, Color(1.0, 0.25, 0.18))


## A building stripped to its frame: slabs and columns, sky between.
static func _skeleton(p: Scenery.Pen, r: RandomNumberGenerator, x: float, w: float, h: float, base: float, wall: Color, pal: Dictionary) -> void:
	var dy := 17.0
	var floors := int(h / dy)
	var cols := maxi(3, int(w / 16.0))
	var c := Color(wall * 0.95, 1.0)
	var rim: Color = pal["rim"]
	p.rect(x, base - h * 0.34, w, h * 0.34, c)
	p.shade(PackedVector2Array([Vector2(x + 2, base - h * 0.34), Vector2(x + 2, base - h * 0.9), Vector2(x + w * 0.55, base - h * 0.75), Vector2(x + w - 2, base - h * 0.34)]),
		PackedColorArray([Color(c * 0.6, 0.95), Color(c * 0.6, 0.5), Color(c * 0.6, 0.55), Color(c * 0.6, 0.95)]))
	for f in floors:
		var y := base - f * dy
		var right := w * (1.0 - maxf(0.0, (f / float(floors) - 0.45)) * rf(r, 0.5, 0.95))
		p.rect(x, y - 2.4, right, 2.6, c)
		p.rect(x, y - 2.4, right, 0.7, rim)
		p.line(x + right, y - 1, x + right + rf(r, 2.0, 7.0), y + rf(r, 0.0, 6.0), 0.6, c)
		for k in cols:
			var cx := x + 1 + k * (w - 4) / (cols - 1)
			if cx < x + right - 1 and r.randf() < 0.92:
				p.rect(cx, y - dy, 2.2, dy, c)


## A tower crane, its jib over the roofs.
static func crane(p: Scenery.Pen, x: float, base: float, h: float, jib: float, col: Color, rim: Color) -> void:
	var y := base - h
	p.line(x - 2.5, base, x - 2.5, y, 0.9, col)
	p.line(x + 2.5, base, x + 2.5, y, 0.9, col)
	var k := 0
	while k * 7.0 < h:
		var a := y + k * 7.0
		p.line(x - 2.5, a, x + 2.5, a + 7, 0.6, col)
		p.line(x + 2.5, a, x - 2.5, a + 7, 0.6, col)
		k += 1
	var d := signf(jib)
	p.line(x - d * 24, y, x + jib, y - 2, 1.2, col)
	p.line(x - d * 4, y - 6, x + jib * 0.96, y - 4, 0.6, col)
	var n := int(absf(jib) / 7.0)
	for i in n:
		p.line(x + d * i * 7, y - 1, x + d * (i * 7 + 3.5), y - 5, 0.5, col)
	p.line(x, y - 16, x + jib * 0.7, y - 4, 0.5, col)
	p.line(x, y - 16, x - d * 22, y, 0.5, col)
	p.line(x, y, x, y - 16, 1.4, col)
	p.rect(x - d * 24 - 4, y - 1, 8, 7, col)
	p.rect(x - 3.5, y, 7, 6, col)
	var hx := x + jib * 0.62
	p.line(hx, y - 2, hx, y + h * 0.34, 0.4, col)
	p.rect(hx - 2, y + h * 0.34, 4, 3, col)
	p.line(x - d * 24, y - 0.8, x + jib, y - 2.8, 0.4, rim)


## Fire inside a building seen through its openings: bright cells with
## soot over them.
static func burning_floor(p: Scenery.Pen, x: float, y: float, n: int, dx: float, ww: float, wh: float, seed: int) -> void:
	var r := rng(seed)
	for i in n:
		var wx := x + i * dx
		var k := rf(r, 0.55, 1.0)
		p.vgrad(wx - 2, y - wh * 1.5, ww + 4, wh * 1.6, Color(0.01, 0.01, 0.012, 0), Color(0.01, 0.01, 0.012, 0.85))
		p.vgrad(wx, y, ww, wh, Color(0.95 * k, 0.36 * k, 0.07, 1.0), Color(1.0, 0.76 * k, 0.28 * k, 1.0))
		p.rect(wx + ww * 0.45, y, 0.9, wh, Color(0.05, 0.03, 0.03))
		p.glow(wx + ww / 2, y + wh / 2, ww * 2.4, wh * 2.0, Color(1.0, 0.42, 0.10, 0.34 * k))
