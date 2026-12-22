class_name BuildingArt
## A building of a sortie street, front on: the facade with its sign
## above, the front torn open below so the two walkable storeys show.
## Painted into the street's chunks (Scenery.Pen) from a building of
## Places.plan_of. Doors, stairs and floors stand exactly where the
## mission has them.

const MGY := Depth.MGY
const INK := Color(0.030, 0.030, 0.038)
const FRONT := {brick = Scenery.BRICK, plaster = Scenery.PLASTER, concrete = Scenery.CONCRETE, sheet = Scenery.SHEET, glass = Scenery.STEEL}
## Room door: opening 30 x 60. Street entrance: opening 60 x 110.
const DOOR_W := 30.0
const DOOR_H := 60.0
const ENTRY_W := 60.0
const ENTRY_H := 110.0


static func _c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


static func dim(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


static func building(p: Scenery.Pen, b: Dictionary, th: Dictionary, plan: Dictionary) -> void:
	var x0 := float(b["x0"])
	var x1 := float(b["x1"])
	if p.out(Rect2(x0 - 80, -20, x1 - x0 + 160, 500)):
		return
	_interior(p, b, plan)
	_front(p, b, th)
	if x0 > -40:
		entrance(p, x0, th, int(b["seed"]), true)
	if x1 < float(plan["W"]) + 40:
		entrance(p, x1, th, int(b["seed"]) + 5, false)


# ── Inside ─────────────────────────────────────────────────────────

static func _interior(p: Scenery.Pen, b: Dictionary, plan: Dictionary) -> void:
	var it: Dictionary = Places.INTERIORS[b["interior"]]
	var x0 := float(b["x0"])
	var x1 := float(b["x1"])
	var w := x1 - x0
	var cut := Places.CUT_Y - 8
	var wall := Color(it["wall"][1])
	var dado := Color(it["dado"])
	var off := Vector2(int(b["seed"]) % 700, int(b["seed"]) % 300)
	var fl: Variant = b["floor"]
	var fy := float(fl["y"]) if fl != null else MGY - 80.0
	p.surf(it["wall"][0], x0, cut, w, MGY - cut, dim(wall, 0.96), off)
	# Upstairs.
	p.surf(Scenery.PLASTER, x0, fy - 34, w, 30, dim(dado, 0.95), off)
	p.rect(x0, fy - 35.4, w, 1.6, dim(dado, 1.5))
	p.vgrad(x0, cut, w, 38, Color(0, 0, 0, 0.72), Color(0, 0, 0, 0))
	# Downstairs, under the floor's shadow.
	p.surf(it["wall"][0], x0, fy + 8, w, MGY - fy - 8, dim(wall, 0.92), off + Vector2(311, 90))
	p.surf(Scenery.PLASTER, x0, MGY - 26, w, 26, dim(dado, 0.86), off)
	p.rect(x0, MGY - 27.2, w, 1.4, dim(dado, 1.4))
	p.rect(x0, MGY - 4, w, 4, dim(dado, 0.45))
	p.vgrad(x0, fy + 6, w, 26, Color(0, 0, 0, 0.66), Color(0, 0, 0, 0))
	for s: float in [x0, x1 - 70]:
		p.hgrad(s, cut, 70, MGY - cut, Color(0, 0, 0, 0.42) if s == x0 else Color(0, 0, 0, 0), Color(0, 0, 0, 0) if s == x0 else Color(0, 0, 0, 0.42))
	# Lamps first: what they light, then the furniture in that light.
	for l: Dictionary in plan["lamps"]:
		if float(l["x"]) > x0 and float(l["x"]) < x1:
			light_pool(p, l)
	var keep: Array = []
	for d: Dictionary in b["doors"]:
		keep.append([float(d["x"]) - 27, float(d["x"]) + 27])
	var stair_keep := keep.duplicate()
	for l: Dictionary in b["stairs"]:
		var a := float(l["x"])
		var e := a + float(l["slopeDir"]) * 72.0
		stair_keep.append([minf(a, e) - 2, maxf(a, e) + 2])
	var r := Skyline.rng(int(b["seed"]) + 3)
	hang(p, r, it, x0 + 48, x1 - 48, cut + 26, fy - 78, [], 0.55)
	furnish(p, r, it["ground"], x0 + 44, x1 - 40, MGY - 1, 70.0, stair_keep)
	if fl != null:
		furnish(p, r, it["upper"], float(fl["x"]) + 8, float(fl["x"]) + float(fl["w"]) - 8, fy - 2, 100.0, [])
	# The room fades a little behind the actors.
	p.vgrad(x0, fy + 8, w, MGY - fy - 8, Color(0.02, 0.02, 0.035, 0.22), Color(0.02, 0.02, 0.035, 0.12))
	p.vgrad(x0, cut, w, fy - cut, Color(0.02, 0.02, 0.035, 0.16), Color(0.02, 0.02, 0.035, 0.10))
	if fl != null:
		slab(p, float(fl["x"]), fy, float(fl["w"]), int(b["seed"]))
	for d: Dictionary in b["doors"]:
		room_door(p, d)
	for l: Dictionary in b["stairs"]:
		stairs(p, l)
	for l: Dictionary in plan["lamps"]:
		if float(l["x"]) > x0 and float(l["x"]) < x1:
			hanging_lamp(p, l, 14.0 if float(l["y"]) < fy else 6.0)


## Pieces of furniture along a wall, clear of the ranges in `keep`.
static func furnish(p: Scenery.Pen, r: RandomNumberGenerator, ids: Array, x0: float, x1: float, y: float, h: float, keep: Array, scale: float = 1.0) -> void:
	if ids.is_empty():
		return
	var x := x0 + r.randf() * 14
	var i := r.randi() % ids.size()
	while x < x1 - 16:
		var id: String = ids[i % ids.size()]
		i += 1
		var w := float(Furniture.WIDTH.get(id, 50)) * scale
		var sub := r.randi()
		if r.randf() < 0.10:
			x += 26.0 * scale
			continue
		var hit := x1 if x + w > x1 else -1.0
		for k: Array in keep:
			if x < float(k[1]) and x + w > float(k[0]):
				hit = float(k[1])
		if hit > 0.0:
			# A narrower piece may still fit before the door or stairs.
			if hit == x1:
				break
			x = hit + 3
			continue
		if scale == 1.0:
			Furniture.piece(p, id, x, y, h, Skyline.rng(sub))
		else:
			p.save()
			p.at(x, y, scale, scale)
			Furniture.piece(p, id, 0, 0, h, Skyline.rng(sub))
			p.restore()
		x += w + (4 + r.randf() * 14) * scale


## Things on the wall between y0 and y1 (their tops).
static func hang(p: Scenery.Pen, r: RandomNumberGenerator, it: Dictionary, x0: float, x1: float, y0: float, y1: float, keep: Array, density: float, scale: float = 1.0) -> void:
	var ids: Array = it["items"]
	var tint := Color(it.get("flag", it["wall"][1]))
	var x := x0 + r.randf() * 20
	var i := r.randi() % ids.size()
	while x < x1 - 20:
		var id: String = ids[i % ids.size()]
		i += 1
		var w := float(Furniture.WALL_WIDTH.get(id, 30)) * scale
		var sub := r.randi()
		var free := x + w < x1
		for k: Array in keep:
			if x < float(k[1]) and x + w > float(k[0]):
				free = false
		if free and r.randf() < density + 0.25:
			p.save()
			p.at(x, lerpf(y0, y1, r.randf()), scale, scale)
			Furniture.wall_item(p, id, 0, 0, Skyline.rng(sub), tint)
			p.restore()
		x += w + (14 + r.randf() * 30 / density * 0.5) * scale


static func light_pool(p: Scenery.Pen, l: Dictionary) -> void:
	var on: float = l["on"]
	if on <= 0.0:
		return
	var x := float(l["x"])
	var y := float(l["y"])
	var d := float(l["drop"])
	var col: Color = l["col"]
	var k := 0.10 if l["flick"] else 0.17
	p.glow(x, y + d * 0.42, d * 1.0, d * 0.86, Color(col.r, col.g, col.b, k * 1.05))
	p.shade(PackedVector2Array([Vector2(x - 5, y + 3), Vector2(x + 5, y + 3), Vector2(x + d * 0.62, y + d), Vector2(x - d * 0.62, y + d)]),
		PackedColorArray([dim(col, k * 1.3), dim(col, k * 1.3), Color(0, 0, 0), Color(0, 0, 0)]), true)


static func hanging_lamp(p: Scenery.Pen, l: Dictionary, cord: float) -> void:
	var x := float(l["x"])
	var y := float(l["y"])
	var on: float = l["on"]
	var col: Color = l["col"]
	p.line(x, y - cord - 4, x, y - 4, 0.9, INK)
	p.poly(PackedVector2Array([Vector2(x - 9, y + 2), Vector2(x - 4, y - 5), Vector2(x + 4, y - 5), Vector2(x + 9, y + 2)]), INK)
	p.poly(PackedVector2Array([Vector2(x - 7.4, y + 1), Vector2(x - 3.4, y - 4), Vector2(x + 3.4, y - 4), Vector2(x + 7.4, y + 1)]), _c(62, 72, 66))
	p.line(x - 5.5, y - 1.5, x - 3, y - 4, 0.7, Color(1, 1, 1, 0.3))
	p.rect(x - 5.4, y + 1.4, 10.8, 2.0, dim(col, 1.1) if on > 0 and not l["flick"] else _c(60, 60, 58))


## The upper floor: beams and boards, its edge broken, posts under it.
static func slab(p: Scenery.Pen, x: float, y: float, w: float, seed: int) -> void:
	var r := Skyline.rng(seed + 9)
	for px: float in [x + 14, x + w - 22]:
		p.rect(px - 1, y + 4, 10, MGY - y - 4, INK)
		p.surf(Scenery.CONCRETE, px, y + 6, 8, MGY - y - 6, _c(96, 94, 88), Vector2(px, 0))
		p.rect(px, y + 6, 1.2, MGY - y - 6, Color(1, 1, 1, 0.16))
		p.rect(px - 3, y + 6, 14, 3.4, _c(70, 68, 64))
		p.rect(px - 2, MGY - 4, 12, 4, _c(60, 58, 55))
	p.rect(x - 1, y - 3, w + 2, 12, INK)
	p.surf(Scenery.CONCRETE, x, y + 1, w, 7, _c(102, 98, 90), Vector2(seed % 500, 40))
	p.surf(Scenery.PLANKS, x, y - 2, w, 3.4, _c(140, 112, 80), Vector2(seed % 300, 0))
	p.rect(x, y - 2, w, 0.9, _c(206, 188, 150, 0.75))
	p.vgrad(x, y + 9, w, 16, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0))
	# Broken ends and rebar.
	for e: Array in [[x, -1.0], [x + w, 1.0]]:
		for k in 4:
			var ey := y + 1 + k * 2.0
			p.line(float(e[0]), ey, float(e[0]) + float(e[1]) * (3 + r.randf() * 9), ey + StreetArt.rfn(r, 3), 0.8, _c(116, 72, 46))
	var hx := x + 30
	while hx < x + w - 40:
		if r.randf() < 0.25:
			p.vgrad(hx, y + 8, 2, 8 + r.randf() * 16, _c(60, 40, 28, 0.5), Color(0, 0, 0, 0))
		hx += 26.0


## A flight of six steps (sim/sortie: 12 wide each), on a stringer, with
## a rail. The foot is at (x, yBot).
static func stairs(p: Scenery.Pen, l: Dictionary) -> void:
	var x := float(l["x"])
	var top := float(l["yTop"])
	var bot := float(l.get("yBot", MGY))
	var d := float(l["slopeDir"])
	var n := 6
	var sh := (bot - top) / n
	var sw := 12.0
	var side := PackedVector2Array([Vector2(x, bot)])
	for i in n:
		side.append(Vector2(x + d * i * sw, bot - (i + 1) * sh))
		side.append(Vector2(x + d * (i + 1) * sw, bot - (i + 1) * sh))
	var solid := side.duplicate()
	solid.append(Vector2(x + d * n * sw, top + 16))
	solid.append(Vector2(x + d * 15, bot))
	var ring := solid.duplicate()
	ring.append(solid[0])
	p.glow(x + d * 30, bot, 44, 5, Color(0, 0, 0, 0.6), false)
	p.path(ring, 2.2, INK)
	p.surf_poly(Scenery.PLANKS, solid, _c(122, 96, 68), Vector2(x, 0))
	for i in n:
		var a := x + d * i * sw
		var lx := minf(a, a + d * sw)
		p.rect(lx - 1, bot - (i + 1) * sh, sw + 2, 2.2, _c(178, 150, 110))
		p.rect(lx - 1, bot - (i + 1) * sh, sw + 2, 0.8, _c(230, 208, 168, 0.8))
		p.vgrad(lx, bot - (i + 1) * sh + 2.2, sw, sh - 2, Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.12))
	for i in n:
		var bx := x + d * (i + 0.5) * sw
		var by := bot - (i + 1) * sh
		p.line(bx, by, bx, by - 22, 1.5, _c(58, 50, 42))
	p.line(x + d * 0.5 * sw, bot - sh - 22, x + d * (n - 0.5) * sw, top - 22, 4.0, INK)
	p.line(x + d * 0.5 * sw, bot - sh - 22, x + d * (n - 0.5) * sw, top - 22, 2.4, _c(136, 94, 58))
	p.line(x + d * 0.5 * sw, bot - sh - 23, x + d * (n - 0.5) * sw, top - 23, 0.7, _c(220, 180, 130, 0.6))


static func plaque(d: Dictionary) -> String:
	var K: Dictionary = Rooms.ROOM_KINDS[d["kind"]]
	return "%s %d" % [I18n.t(K["label"]), int(d["num"])] if d["kind"] == "apartment" or d["kind"] == "office" else I18n.t(K["label"])


## A door to a room, in the back wall (its lamp is drawn live).
static func room_door(p: Scenery.Pen, d: Dictionary) -> void:
	var K: Dictionary = Rooms.ROOM_KINDS[d["kind"]]
	var x := float(d["x"])
	var y := MGY
	var w := DOOR_W
	var h := DOOR_H
	var top := y - h
	var col := Color(K["door"])
	# Lamp light on the wall around it: the door reads before the shelves.
	p.glow(x, top + 18, 46, 46, _c(255, 206, 130, 0.24))
	p.rect(x - w / 2 - 5.4, top - 5.4, w + 10.8, h + 5.4, INK)
	p.surf(Scenery.STEEL, x - w / 2 - 4, top - 4, w + 8, h + 4, _c(150, 136, 112), Vector2(x, 0))
	p.rect(x - w / 2 - 4, top - 4, w + 8, 1.0, _c(255, 236, 196, 0.7))
	p.rect(x - w / 2 - 1.2, top - 1.2, w + 2.4, h + 1.2, INK)
	if d.get("visited", false):
		p.rect(x - w / 2, top, w, h, _c(10, 9, 9))
		p.quad(x - w / 2, top, w, h, _c(255, 206, 130, 0.30), _c(255, 206, 130, 0.06), _c(255, 206, 130, 0.10), _c(255, 206, 130, 0.42))
		p.poly(PackedVector2Array([Vector2(x + w / 2, top), Vector2(x + w / 2 - 9, top + 4), Vector2(x + w / 2 - 9, y - 3), Vector2(x + w / 2, y)]), dim(col, 0.85))
		p.line(x + w / 2 - 9, top + 4, x + w / 2 - 9, y - 3, 1.0, INK)
	else:
		p.surf(Scenery.STEEL if d["kind"] in ["storage", "armory", "lockers", "clinic"] else Scenery.PLASTER, x - w / 2, top, w, h, dim(col, 1.18), Vector2(x * 2.0, 40))
		p.rect(x - w / 2, top, w, 1.0, Color(1, 1, 1, 0.28))
		p.hgrad(x + 5, top, w / 2 - 5, h, Color(0, 0, 0, 0), Color(0, 0, 0, 0.35))
		for q: Array in [[5.0, 21.0], [32.0, 23.0]]:
			p.rect(x - w / 2 + 4, top + float(q[0]), w - 8, float(q[1]), Color(0, 0, 0, 0.35))
			p.rect(x - w / 2 + 5, top + float(q[0]) + 1, w - 10, float(q[1]) - 2, dim(col, 1.05))
			p.rect(x - w / 2 + 5, top + float(q[0]) + float(q[1]) - 2, w - 10, 1, Color(1, 1, 1, 0.18))
		if d["kind"] == "clinic" or d["kind"] == "office":
			p.rect(x - 8, top + 6, 16, 17, INK)
			p.vgrad(x - 7, top + 7, 14, 15, _c(214, 240, 226) if d["kind"] == "clinic" else _c(255, 220, 160), _c(130, 160, 150) if d["kind"] == "clinic" else _c(190, 140, 80))
			p.rect(x - 0.5, top + 7, 1, 15, INK)
			p.rect(x - 7, top + 14, 14, 1, INK)
		if d["kind"] == "clinic":
			p.rect(x - 2, top + 36, 4, 13, _c(206, 40, 36))
			p.rect(x - 6.5, top + 40.5, 13, 4, _c(206, 40, 36))
		if d["kind"] == "armory" or d["kind"] == "storage":
			p.rect(x - w / 2, y - 13, w, 6, _c(216, 172, 40))
			for k in 5:
				p.poly(PackedVector2Array([Vector2(x - w / 2 + 1 + k * 6, y - 7), Vector2(x - w / 2 + 4 + k * 6, y - 13), Vector2(x - w / 2 + 6.4 + k * 6, y - 13), Vector2(x - w / 2 + 3.4 + k * 6, y - 7)]), _c(24, 22, 20), false)
		p.circ(x + w / 2 - 5, y - 30, 2.4, INK)
		p.circ(x + w / 2 - 5.2, y - 30.3, 1.7, _c(236, 200, 100))
		# Light under the door.
		p.rect(x - w / 2 + 1, y - 2, w - 2, 1.6, _c(255, 216, 140))
	if int(d["seed"]) % 3 == 0:
		var hc := _c(126, 14, 12, 0.85)
		p.ell(x - 6, top + 31, 3.4, 4.2, hc, 0.2)
		for f in 4:
			p.line(x - 9 + f * 2.2, top + 29, x - 9.6 + f * 2.5, top + 22 - (1.6 if f == 1 or f == 2 else 0.0), 1.4, hc)
		p.vgrad(x - 7, top + 33, 1.6, 14, hc, Color(hc, 0))
	p.glow(x, y + 5, 30, 7, _c(255, 206, 130, 0.36))
	# Lamp arm and plaque.
	p.rect(x - 5, top - 15.4, 10, 3, INK)
	var t := plaque(d)
	var pw := p.text_w(t, 7.0) + 9
	p.rect(x - pw / 2 - 1, top - 6 - 24, pw + 2, 11.4, INK)
	p.rect(x - pw / 2, top - 6 - 23, pw, 9.4, _c(150, 143, 122))
	p.text(x, top - 6 - 15.6, t, 7.0, _c(12, 11, 10))


# ── The front ──────────────────────────────────────────────────────

static func _torn(r: RandomNumberGenerator, a: Vector2, b: Vector2, amp: float, step: float = 9.0) -> PackedVector2Array:
	var o := PackedVector2Array()
	var n := maxi(2, int(a.distance_to(b) / step))
	var d := (b - a).normalized()
	var k := Vector2(-d.y, d.x)
	for i in n + 1:
		o.append(a.lerp(b, i / float(n)) + k * (r.randf() * 2.0 - 1.0) * amp * (0.0 if i == 0 or i == n else 1.0))
	return o


static func _front(p: Scenery.Pen, b: Dictionary, th: Dictionary) -> void:
	var x0 := float(b["x0"]) - Places.PIER
	var x1 := float(b["x1"]) + Places.PIER
	var top := float(b["top"])
	var r := Skyline.rng(int(b["seed"]) + 21)
	var wall := Color(th["wall"])
	var kind: int = FRONT[th["front"]]
	var cut := Places.CUT_Y
	var off := Vector2(int(b["seed"]) % 900, 0)
	var ix0 := x0 + Places.PIER + 36
	var ix1 := x1 - Places.PIER - 36
	# One outline: down the left pier, along the torn edge, up the right.
	var left := _torn(r, Vector2(ix0 + 4, cut), Vector2(ix0 - 2, MGY), 4.0, 10.0)
	var mid := _torn(r, Vector2(ix0 + 4, cut), Vector2(ix1 - 4, cut), 6.0, 13.0)
	var right := _torn(r, Vector2(ix1 - 4, cut), Vector2(ix1 + 2, MGY), 4.0, 10.0)
	# The shadow the front throws inside.
	p.vgrad(ix0, cut - 6, ix1 - ix0, 22, Color(0, 0, 0, 0.75), Color(0, 0, 0, 0))
	p.hgrad(ix0 - 4, cut, 20, MGY - cut, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0))
	p.hgrad(ix1 - 16, cut, 20, MGY - cut, Color(0, 0, 0, 0), Color(0, 0, 0, 0.6))
	var lp := PackedVector2Array([Vector2(x0, MGY), Vector2(x0, cut - 0.5)])
	lp.append_array(left)
	var rp := PackedVector2Array([Vector2(x1, MGY), Vector2(x1, cut - 0.5)])
	rp.append_array(right)
	var tp := PackedVector2Array([Vector2(x0, cut), Vector2(x0, top), Vector2(x1, top), Vector2(x1, cut)])
	var rev := mid.duplicate()
	rev.reverse()
	tp.append_array(rev)
	for poly: PackedVector2Array in [lp, rp, tp]:
		p.surf_poly(kind, poly, wall, off)
	# The broken thickness of the wall along the tear, lit from above.
	for e: PackedVector2Array in [left, mid, right]:
		p.path(e, 5.0, INK)
		p.path(e, 3.2, _c(150, 104, 84) if kind == Scenery.BRICK else _c(150, 144, 134))
		p.path(Transform2D(0.0, Vector2(0.4, -0.9)) * e, 0.8, _c(230, 226, 214, 0.5))
	for i in range(1, mid.size() - 1, 3):
		p.path(PackedVector2Array([mid[i], mid[i] + Vector2(StreetArt.rfn(r, 3), 7 + r.randf() * 6), mid[i] + Vector2(StreetArt.rfn(r, 7), 14 + r.randf() * 10)]), 0.9, _c(112, 70, 46))
	p.vgrad(x0, top, x1 - x0, 90, Color(0.45, 0.56, 0.85, 0.13), Color(0.45, 0.56, 0.85, 0))
	for px: float in [x0, x1 - Places.PIER - 36]:
		p.vgrad(px, MGY - 90, Places.PIER + 34, 90, Color(0, 0, 0, 0), Color(0, 0, 0, 0.5))
	# Corners against the night.
	p.rect(x0 - 1, top, 1.6, MGY - top, INK)
	p.rect(x1 - 0.6, top, 1.6, MGY - top, INK)
	p.rect(x1 - 1.8, top, 1.0, MGY - top, _c(170, 195, 255, 0.30))
	p.rect(x0 + 0.6, top, 1.0, MGY - top, _c(170, 195, 255, 0.22))
	_facade(p, b, th, r, x0, x1, top, cut, wall)
	_roofline(p, b, th, r, x0, x1, top, wall)


static func _facade(p: Scenery.Pen, b: Dictionary, th: Dictionary, r: RandomNumberGenerator, x0: float, x1: float, top: float, cut: float, wall: Color) -> void:
	var sign_y := cut - 46.0
	var has_sign: bool = str(b["sign"]) != ""
	# Rows of windows above the sign (glass fronts: a curtain wall).
	var rows_to := sign_y - 10.0 if has_sign else cut - 14.0
	if th["front"] == "glass":
		var gy := top + 14
		while gy < rows_to - 14:
			var gx := x0 + 8
			while gx < x1 - 24:
				var v := r.randf()
				p.rect(gx, gy, 23, 25, INK)
				if v < 0.70:
					p.vgrad(gx + 1, gy + 1, 21, 23, _c(34, 50, 74), _c(20, 28, 42))
					p.poly(PackedVector2Array([Vector2(gx + 3, gy + 2), Vector2(gx + 12, gy + 2), Vector2(gx + 5, gy + 23), Vector2(gx + 1, gy + 23)]), _c(150, 180, 230, 0.16), false)
				elif v < 0.80:
					p.vgrad(gx + 1, gy + 1, 21, 23, _c(255, 214, 140), _c(170, 110, 60))
				elif v < 0.92:
					p.rect(gx + 1, gy + 1, 21, 23, _c(8, 9, 13))
					p.poly(PackedVector2Array([Vector2(gx + 1, gy + 24), Vector2(gx + 1, gy + 10), Vector2(gx + 7, gy + 18), Vector2(gx + 11, gy + 24)]), _c(140, 170, 210, 0.22), false)
				gx += 25.0
			gy += 27.0
	else:
		var wh := 30.0
		var ww := 22.0
		var gap := 46.0 if not th.get("balconies", false) else 58.0
		var n := int((x1 - x0 - 24) / gap)
		var mx := (x1 - x0 - (n - 1) * gap - ww) / 2
		var wy := rows_to - wh - 6
		while wy > top + 10:
			for i in n:
				_facade_window(p, r, x0 + mx + i * gap, wy, ww, wh, wall, th)
			wy -= wh + 22.0
			p.rect(x0, wy + wh + 11, x1 - x0, 2.2, dim(wall, 0.7))
			p.rect(x0, wy + wh + 11, x1 - x0, 0.7, dim(wall, 1.5))
	if has_sign:
		_sign(p, b, th, (x0 + x1) / 2, sign_y, minf(x1 - x0 - 60, 330.0), r)
	# Pipes, cables, units, stains.
	var px := x0 + 12 + r.randf() * 16
	p.rect(px - 0.8, top + 8, 5.6, MGY - top - 8, INK)
	p.rect(px, top + 8, 4, MGY - top - 8, dim(wall, 0.72))
	p.rect(px + 0.4, top + 8, 1.0, MGY - top - 8, Color(1, 1, 1, 0.20))
	for k in 4:
		p.rect(px - 1.4, top + 30 + k * 76, 6.8, 3, dim(wall, 0.5))
	for k in 2:
		var ax := lerpf(x0 + 50, x1 - 70, r.randf())
		if r.randf() < 0.7:
			_ac(p, ax, cut - 30 if not has_sign else maxf(top + 12, sign_y - 34), r)
	p.cable(x0, cut - 6, x1, cut - 3, 7, 1.1, INK)
	for k in 5:
		var sx := lerpf(x0, x1, r.randf())
		p.vgrad(sx, lerpf(top, cut - 40, r.randf()), 3 + r.randf() * 9, 40, Color(0, 0, 0, 0.26), Color(0, 0, 0, 0))
	# Posters and paint by the doors.
	Furniture.wall_item(p, "posters" if r.randf() < 0.5 else "poster", x1 - 34, MGY - 150 - r.randf() * 20, Skyline.rng(r.randi()), wall)
	Furniture.wall_item(p, "graffiti", x0 + 14, MGY - 172, Skyline.rng(r.randi()), wall)


static func _facade_window(p: Scenery.Pen, r: RandomNumberGenerator, x: float, y: float, w: float, h: float, wall: Color, th: Dictionary) -> void:
	var v := r.randf()
	p.rect(x - 3, y - 4, w + 6, h + 7, dim(wall, 0.62))
	p.rect(x - 3, y - 4, w + 6, 1.4, dim(wall, 1.35))
	p.rect(x - 1, y - 1, w + 2, h + 2, INK)
	if v < 0.16:
		p.vgrad(x, y, w, h, _c(255, 196, 116), _c(190, 110, 50))
		p.rect(x, y, w, h * 0.34, _c(120, 66, 44, 0.8))
		p.glow(x + w / 2, y + h / 2, w * 1.5, h * 1.1, _c(255, 170, 80, 0.26))
	elif v < 0.34:
		p.rect(x, y, w, h, _c(12, 14, 20))
		for k in 3:
			p.save()
			p.at(x + w / 2, y + 6 + k * 9, 1, 1, StreetArt.rfn(r, 0.12))
			Furniture.box(p, -w / 2 - 3, -3, w + 6, 6, _c(110, 84, 56), Scenery.PLANKS)
			p.restore()
		return
	else:
		p.vgrad(x, y, w, h, _c(30, 42, 62), _c(13, 17, 26))
		p.poly(PackedVector2Array([Vector2(x + 2, y + 1), Vector2(x + 10, y + 1), Vector2(x + 4, y + h * 0.7), Vector2(x + 1, y + h * 0.7)]), _c(150, 180, 230, 0.20), false)
		if v > 0.78:
			p.poly(PackedVector2Array([Vector2(x + 6, y + h * 0.3), Vector2(x + 13, y + h * 0.2), Vector2(x + 18, y + h * 0.55), Vector2(x + 11, y + h * 0.8), Vector2(x + 5, y + h * 0.6)]), _c(5, 5, 8), false)
			p.vgrad(x - 1, y - 24, w + 2, 22, Color(0, 0, 0, 0), Color(0, 0, 0, 0.55))
	p.rect(x + w / 2 - 0.8, y, 1.6, h, dim(wall, 0.9))
	p.rect(x, y + h * 0.42, w, 1.4, dim(wall, 0.9))
	p.rect(x - 4, y + h + 2, w + 8, 2.6, dim(wall, 1.2))
	p.vgrad(x - 4, y + h + 4.6, w + 8, 7, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0))
	if th.get("balconies", false) and r.randf() < 0.6:
		p.rect(x - 9, y + h + 2, w + 18, 3, INK)
		p.rect(x - 9, y + h - 10, w + 18, 1.4, _c(70, 74, 82))
		for k in 9:
			p.rect(x - 9 + k * (w + 17) / 8.0, y + h - 10, 1.0, 13, _c(70, 74, 82))
		if r.randf() < 0.5:
			p.poly(PackedVector2Array([Vector2(x - 6, y + h - 10), Vector2(x + 8, y + h - 10), Vector2(x + 7, y + h + 8), Vector2(x - 5, y + h + 5)]), Color.from_hsv(r.randf(), 0.35, 0.5))


## The name over the front: a lit box sign, or cut letters.
static func _sign(p: Scenery.Pen, b: Dictionary, th: Dictionary, cx: float, y: float, max_w: float, r: RandomNumberGenerator) -> void:
	var s: String = b["sign"]
	var size := 19.0
	var w := p.text_w(s, size)
	if w > max_w - 30:
		size *= (max_w - 30) / w
		w = p.text_w(s, size)
	var h := size + 11.0
	var bw := w + 26.0
	var neon: String = th["neon"]
	for dx: float in [-bw * 0.36, bw * 0.36]:
		p.rect(cx + dx - 1.2, y - 6, 2.4, 8, INK)
	p.rect(cx - bw / 2 - 2, y - 2, bw + 4, h + 4, INK)
	var bg := Color(th["awning"])
	p.surf(Scenery.STEEL, cx - bw / 2, y, bw, h, dim(bg, 0.72), Vector2(int(b["seed"]) % 300, 0))
	p.rect(cx - bw / 2, y, bw, 1.2, Color(1, 1, 1, 0.32))
	p.vgrad(cx - bw / 2, y + h * 0.5, bw, h * 0.5, Color(0, 0, 0, 0), Color(0, 0, 0, 0.42))
	if th.get("cross", false):
		var qx := cx - bw / 2 - 22
		p.rect(qx - 13, y - 1, 26, 26, INK)
		p.rect(qx - 11.6, y + 0.4, 23.2, 23.2, _c(230, 236, 230))
		var cc := Color(neon) if neon != "" else _c(206, 40, 36)
		p.rect(qx - 3, y + 3.4, 6, 17, cc)
		p.rect(qx - 8.5, y + 9, 17, 6, cc)
		p.glow(qx, y + 12, 34, 34, Color(cc, 0.40))
	if neon != "":
		var nc := Color(neon)
		p.glow(cx, y + h / 2, bw * 0.66, h * 1.7, Color(nc, 0.40))
		p.text(cx, y + h * 0.5 + size * 0.36, s, size, dim(nc, 0.62))
		# One letter in a while is out.
		var x := cx - w / 2
		var step := w / s.length()
		var out := r.randi() % maxi(4, s.length() * 2)
		for i in s.length():
			if i != out:
				p.text(x + (i + 0.5) * step, y + h * 0.5 + size * 0.36, s[i], size, nc.lerp(Color.WHITE, 0.30))
		p.glow(cx, y + h + 16, bw * 0.56, 26, Color(nc, 0.20))
	else:
		p.text(cx + 0.9, y + h * 0.5 + size * 0.36 + 1.1, s, size, INK)
		p.text(cx, y + h * 0.5 + size * 0.36, s, size, _c(218, 206, 176))


static func _ac(p: Scenery.Pen, x: float, y: float, r: RandomNumberGenerator) -> void:
	Furniture.box(p, x, y, 24, 16, _c(120, 124, 122))
	p.circ(x + 9, y + 8, 6, _c(44, 46, 48))
	for k in 4:
		p.line(x + 9, y + 8, x + 9 + cos(k * 1.57 + 0.5) * 5, y + 8 + sin(k * 1.57 + 0.5) * 5, 1.2, _c(96, 98, 98))
	for k in 4:
		p.rect(x + 17, y + 3 + k * 2.8, 5, 1.2, INK)
	p.vgrad(x + 10 + r.randf() * 8, y + 17, 2.0, 26, _c(60, 40, 28, 0.55), Color(0, 0, 0, 0))


static func _roofline(p: Scenery.Pen, b: Dictionary, th: Dictionary, r: RandomNumberGenerator, x0: float, x1: float, top: float, wall: Color) -> void:
	if top < 20.0:
		return
	p.rect(x0 - 5, top - 7, x1 - x0 + 10, 11, INK)
	p.surf(Scenery.CONCRETE, x0 - 4, top - 6, x1 - x0 + 8, 9, dim(wall, 1.05), Vector2(int(b["seed"]) % 200, 0))
	p.rect(x0 - 4, top - 6, x1 - x0 + 8, 1.2, _c(180, 204, 255, 0.55))
	if th.get("wire", false):
		StreetArt.wire(p, x0, x1, top - 11, 5)
	var x := x0 + 20 + r.randf() * 40
	while x < x1 - 40:
		match r.randi() % 5:
			0:
				_ac(p, x, top - 23, r)
			1:
				Skyline._mast(p, x, top - 6, 30 + r.randf() * 24, _c(34, 38, 48), r.randf() < 0.5)
			2:
				p.rect(x, top - 26, 12, 20, INK)
				p.surf(Scenery.BRICK, x + 1, top - 25, 10, 19, _c(96, 60, 48), Vector2(x, 0))
				p.rect(x - 1, top - 28, 14, 3, _c(60, 58, 60))
			3:
				p.poly(PackedVector2Array([Vector2(x, top - 6), Vector2(x + 5, top - 20), Vector2(x + 12, top - 26), Vector2(x + 9, top - 6)]), _c(40, 44, 54))
		x += 60 + r.randf() * 110


## The way in from the street, on the wall line: a framed opening with
## its doors open, light behind them, an awning and a lamp. `lead`: the
## side the party comes from.
static func entrance(p: Scenery.Pen, x: float, th: Dictionary, seed: int, lead: bool) -> void:
	var r := Skyline.rng(seed + 55)
	var fx := x - ENTRY_W / 2
	var fy := MGY - ENTRY_H
	var aw := Color(th["awning"])
	p.rect(fx - 9, fy - 9, ENTRY_W + 18, ENTRY_H + 9, INK)
	p.surf(Scenery.CONCRETE, fx - 8, fy - 8, ENTRY_W + 16, ENTRY_H + 8, _c(134, 126, 114), Vector2(seed % 500, 100))
	p.rect(fx - 8, fy - 8, ENTRY_W + 16, 1.2, _c(240, 232, 210, 0.5))
	p.rect(fx - 1.6, fy - 1.6, ENTRY_W + 3.2, ENTRY_H + 1.6, INK)
	# The hall behind: a floor running away, a far wall, its light.
	p.vgrad(fx, fy, ENTRY_W, ENTRY_H, _c(46, 38, 34), _c(84, 62, 44))
	var bx := fx + 15
	var by := fy + 22
	p.rect(bx, by, 30, 62, _c(120, 92, 62))
	p.vgrad(bx, by, 30, 62, _c(255, 206, 130, 0.50), _c(255, 180, 100, 0.10))
	p.poly(PackedVector2Array([Vector2(fx, MGY), Vector2(bx, by + 62), Vector2(bx + 30, by + 62), Vector2(fx + ENTRY_W, MGY)]), _c(112, 88, 64), false)
	p.poly(PackedVector2Array([Vector2(fx, fy), Vector2(bx, by), Vector2(bx + 30, by), Vector2(fx + ENTRY_W, fy)]), _c(30, 26, 26), false)
	for c0: Array in [[fx, bx], [fx + ENTRY_W, bx + 30]]:
		p.line(float(c0[0]), fy, float(c0[1]), by, 0.8, INK)
		p.line(float(c0[0]), MGY, float(c0[1]), by + 62, 0.8, INK)
	p.rect(bx + 9, by + 18, 13, 44, _c(52, 38, 30))
	p.circ(fx + 30, by - 7, 2.6, _c(255, 236, 190))
	p.glow(fx + 30, by - 4, 40, 44, _c(255, 196, 110, 0.55))
	# Doors, swung against the jambs, their glass broken.
	for s: float in [-1.0, 1.0]:
		var hx := fx if s < 0 else fx + ENTRY_W
		var ex := hx - s * 11.0
		var leaf := PackedVector2Array([Vector2(hx, fy), Vector2(ex, fy + 7), Vector2(ex, MGY + 5), Vector2(hx, MGY)])
		p.poly(leaf, dim(aw, 0.8))
		var ring := leaf.duplicate()
		ring.append(leaf[0])
		p.path(ring, 1.4, INK)
		p.poly(PackedVector2Array([Vector2(hx - s * 2.4, fy + 12), Vector2(ex + s * 2.0, fy + 17), Vector2(ex + s * 2.0, MGY - 46), Vector2(hx - s * 2.4, MGY - 48)]), _c(24, 32, 42))
		p.line(hx - s * 3.4, fy + 20, ex + s * 3, fy + 46, 0.6, _c(190, 214, 240, 0.7))
		p.line(hx - s * 3.4, fy + 44, ex + s * 3, fy + 28, 0.6, _c(190, 214, 240, 0.5))
		p.rect(ex + s * 1.0 - 1, MGY - 44, 2, 12, _c(200, 190, 160))
	# Transom and sign.
	p.rect(fx, fy, ENTRY_W, 9, INK)
	p.vgrad(fx + 1, fy + 1, ENTRY_W - 2, 7, _c(255, 210, 140, 0.75), _c(200, 140, 70, 0.75))
	for k in 3:
		p.rect(fx + 14 + k * 15, fy, 1.4, 9, INK)
	if th["street"] == "yard":
		# A steel lintel with worn hazard paint.
		p.rect(fx - 13, fy - 24, ENTRY_W + 26, 17, INK)
		p.surf(Scenery.STEEL, fx - 12, fy - 23, ENTRY_W + 24, 15, dim(aw, 1.1), Vector2(seed % 300, 0))
		for i in 10:
			p.poly(PackedVector2Array([Vector2(fx - 10 + i * 8.4, fy - 9), Vector2(fx - 5 + i * 8.4, fy - 22), Vector2(fx - 1 + i * 8.4, fy - 22), Vector2(fx - 6 + i * 8.4, fy - 9)]), _c(212, 164, 44, 0.8), false)
		p.rect(fx - 12, fy - 23, ENTRY_W + 24, 1.0, Color(1, 1, 1, 0.3))
	elif lead or r.randf() < 0.7:
		# Awning, its cloth torn.
		var n := 7
		for i in n:
			var a := fx - 13 + i * (ENTRY_W + 26) / n
			var w := (ENTRY_W + 26) / n
			var dz := 0.0 if r.randf() < 0.8 else -5.0
			p.poly(PackedVector2Array([Vector2(a + (n / 2.0 - i) * 1.6, fy - 24), Vector2(a + w + (n / 2.0 - i - 1) * 1.6, fy - 24), Vector2(a + w, fy - 6 + dz), Vector2(a + w / 2, fy - 2.6 + dz), Vector2(a, fy - 6 + dz)]), aw if i % 2 == 0 else _c(186, 176, 150))
		p.line(fx - 8, fy - 24, fx + ENTRY_W + 8, fy - 24, 1.4, INK)
		p.vgrad(fx - 10, fy - 24, ENTRY_W + 20, 5, Color(1, 1, 1, 0.22), Color(1, 1, 1, 0))
		p.vgrad(fx - 8, fy - 6, ENTRY_W + 16, 14, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
	p.rect(x - 24, fy - 38, 48, 13, INK)
	p.rect(x - 23, fy - 37, 46, 11, _c(24, 26, 22))
	p.glow(x, fy - 32, 40, 16, _c(255, 176, 60, 0.32))
	p.text(x, fy - 28.4, I18n.t("ENTER"), 8.0, _c(255, 190, 80))
	# Light on the threshold and the pavement.
	p.rect(fx - 5, MGY - 2, ENTRY_W + 10, 5, INK)
	p.rect(fx - 4, MGY - 1.4, ENTRY_W + 8, 3, _c(150, 138, 118))
	p.shade(PackedVector2Array([Vector2(fx - 2, MGY + 3), Vector2(fx + ENTRY_W + 2, MGY + 3), Vector2(fx + ENTRY_W + 34, MGY + 40), Vector2(fx - 34, MGY + 40)]),
		PackedColorArray([_c(150, 104, 52), _c(150, 104, 52), Color(0, 0, 0), Color(0, 0, 0)]), true)


## A ledge on the street: a steel landing on brackets.
static func ledge(p: Scenery.Pen, x: float, y: float, w: float) -> void:
	for a: Array in [[x + 6, x + 26], [x + w - 6, x + w - 26]]:
		p.line(a[0], y + 3, a[1], MGY, 5.0, INK)
		p.line(a[0], y + 3, a[1], MGY, 3.2, _c(84, 80, 76))
	p.rect(x + 10, MGY - 1, w - 20, 2.4, Color(0, 0, 0, 0.35))
	p.rect(x - 1, y - 3, w + 2, 8, INK)
	p.surf(Scenery.STEEL, x, y - 2, w, 6, _c(122, 108, 92), Vector2(x, 0))
	p.rect(x, y - 2, w, 1.0, _c(224, 206, 172, 0.8))
	var gx := x + 3
	while gx < x + w - 3:
		p.rect(gx, y + 0.4, 3, 1.6, INK)
		gx += 6.0
	for rx: float in [x + 3, x + w * 0.35, x + w * 0.68, x + w - 6]:
		p.rect(rx - 0.6, y - 25, 3.4, 23, INK)
		p.rect(rx, y - 24, 2, 22, _c(104, 98, 92))
	for ry: float in [y - 25, y - 14]:
		p.rect(x + 3, ry - 0.7, w - 7, 3.0, INK)
		p.rect(x + 3, ry, w - 7, 1.6, _c(128, 118, 106))


static func ladder(p: Scenery.Pen, l: Dictionary) -> void:
	var x := float(l["x"])
	var top := float(l["yTop"])
	var bot := float(l.get("yBot", MGY))
	for s: float in [-6.0, 5.0]:
		p.rect(x + s - 0.8, top - 10, 3.6, bot - top + 10, INK)
		p.rect(x + s, top - 10, 2, bot - top + 10, _c(150, 138, 116))
		p.rect(x + s, top - 10, 0.7, bot - top + 10, _c(236, 222, 190, 0.7))
	var n := maxi(3, int((bot - top) / 8))
	for i in n + 1:
		var y := top + i / float(n) * (bot - top)
		p.rect(x - 6, y - 0.6, 13, 3, INK)
		p.rect(x - 5, y, 11, 1.6, _c(172, 158, 132))
