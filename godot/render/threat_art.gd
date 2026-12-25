class_name ThreatArt
## The holes in the wall, the dead on it and the dead under the road
## (sim/threats.gd).

const EARTH := Color("#4a3824")
const EARTH_LIT := Color("#7a6040")


## Going up the face of the wall, then standing on the parapet.
static func d_climber(ci: CanvasItem, view: Transform2D, z: Dictionary, now: float) -> void:
	var k := float(z["climb"]["k"])
	var sc := lerpf(World.lane_sc(z["lane"]), 0.94, k)
	var y := lerpf(World.lane_y(z["lane"]), World.GY - DThreats.TOP, k)
	var x := float(z["x"])
	Zombies.draw_zombie_body(ci, z, now, view * Transform2D(Vector2(-sc, 0), Vector2(0, sc), Vector2(x, y)), false)
	ci.draw_set_transform_matrix(view)
	var a := 0.55 + 0.45 * sin(now / 110.0)
	var top := y - 66.0 * sc
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x - 5, top - 8), Vector2(x + 5, top - 8)]), Color("#ff6a3c", a))
	if float(z["hp"]) < float(z["maxHp"]):
		SiegeView._hp(ci, x, top - 14, 30, float(z["hp"]) / float(z["maxHp"]), C.dng)


## Earth heaving along the road.
static func d_mound(ci: CanvasItem, view: Transform2D, z: Dictionary, now: float) -> void:
	var y := World.lane_y(z["lane"])
	var sc := World.lane_sc(z["lane"])
	var x := float(z["x"])
	ci.draw_set_transform_matrix(view)
	# The furrow behind it, sinking back.
	for i in 6:
		var a := 0.5 - i * 0.08
		_clod(ci, Vector2(x + (12.0 + i * 13.0) * sc, y + 1.0), Vector2(9.0 - i, 2.6) * sc, Color(EARTH.darkened(0.25), a))
	_clod(ci, Vector2(x, y), Vector2(17, 7) * sc, EARTH)
	_clod(ci, Vector2(x - 3.0 * sc, y - 3.0 * sc), Vector2(11, 5) * sc, EARTH_LIT.darkened(0.15))
	_spray(ci, x - 6.0 * sc, y - 4.0 * sc, sc, int(z["id"]), now, 7, 15.0)


## In the ground up to somewhere: the body cut off at the road, earth
## thrown around it.
static func d_half_buried(ci: CanvasItem, view: Transform2D, z: Dictionary, now: float, body: Transform2D) -> void:
	var d: Dictionary = z["dig"]
	var down: bool = d["s"] == "down"
	var k := clampf(float(d["t"]) / (DThreats.DIG_MS if down else DThreats.RISE_MS), 0.0, 1.0)
	var out := k if down else 1.0 - k
	var y := World.lane_y(z["lane"])
	var sc := World.lane_sc(z["lane"])
	var x := float(z["x"])
	var af := Zombies.anim_frame(z, now)
	var look := Zombies.zombie_look("digger", z)
	var fr := Zombies.frame_sprite("digger", look, af["anim"], af["frame"])
	LivePaint.blit_above(ci, fr, body, 1.0 - out)
	ci.draw_set_transform_matrix(view)
	_clod(ci, Vector2(x, y + 1), Vector2(24, 7) * sc, EARTH.darkened(0.2))
	_clod(ci, Vector2(x - 9 * sc, y - 1), Vector2(12, 6) * sc, EARTH)
	_clod(ci, Vector2(x + 10 * sc, y - 1), Vector2(11, 5) * sc, EARTH_LIT.darkened(0.2))
	_spray(ci, x, y - 4.0 * sc, sc, int(z["id"]), now, 12, 30.0)


## A bomber lit from inside, faster and faster on the fuse.
static func swell(ci: CanvasItem, view: Transform2D, z: Dictionary, now: float, body: Transform2D) -> Transform2D:
	var y := World.lane_y(z["lane"])
	var sc := World.lane_sc(z["lane"])
	var lit := z.has("fuse")
	var p := 0.5 + 0.5 * sin(now / (38.0 if lit else 210.0))
	ci.draw_set_transform_matrix(view)
	Fx.glow(ci, Vector2(float(z["x"]) - 4.0, y - 34.0 * sc), (54.0 if lit else 40.0) * sc, GAS, Color(1, 1, 1, (0.5 if lit else 0.2) + 0.25 * p))
	return body * Transform2D(0.0, Vector2.ONE * (1.0 + (0.12 * p if lit else 0.015 * p)), 0.0, Vector2.ZERO)


const GAS := [[0.0, Color(1.0, 0.72, 0.28, 0.6)], [0.5, Color(1.0, 0.42, 0.16, 0.24)], [1.0, Color(1.0, 0.3, 0.1, 0.0)]]


## The hole of one lane: broken blocks, bars, the dark behind, planks
## going up as somebody works at it.
static func d_breach(ci: CanvasItem, view: Transform2D, gs: Dictionary, lane: int, now: float) -> void:
	var b := Threats.breach(gs, lane)
	if b.is_empty():
		return
	var y := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	var x := World.WX + 2.0
	var h := 62.0 * sc
	var w := 30.0 * sc
	ci.draw_set_transform_matrix(view)
	var open := minf(1.0, (now - float(b["at"])) / 220.0)
	var edge := PackedVector2Array()
	for i in 14:
		var t := PI + PI * i / 13.0
		var j := 0.84 + 0.16 * sin(i * 2.7 + lane * 1.9) + 0.09 * sin(i * 5.1)
		edge.append(Vector2(x + cos(t) * w * j * open, y - 2.0 + sin(t) * h * j * open))
	var rim := PackedVector2Array()
	for p in edge:
		rim.append(Vector2(x, y - h * 0.4) + (p - Vector2(x, y - h * 0.4)) * 1.17)
	ci.draw_colored_polygon(rim, Color("#7a7264"))
	ci.draw_colored_polygon(edge, Color("#0a0806"))
	Fx.glow(ci, Vector2(x - 4.0, y - h * 0.4), 34.0 * sc, INSIDE, Color(1, 1, 1, 0.55 + 0.12 * sin(now / 90.0)))
	ci.draw_polyline(edge, Color("#b4aa94", 0.8), 1.4, true)
	# Bent bars and the rubble at the foot.
	for i in 3:
		var p := edge[3 + i * 3]
		ci.draw_polyline(PackedVector2Array([p, p + Vector2(3.0 - i * 3.0, 9.0) * sc, p + Vector2(8.0 - i * 5.0, 15.0) * sc]), Color("#8a5a3a"), 1.5, true)
	for i in 9:
		var hs := Humanoid.scatter(Humanoid.hash_of("br%d%d" % [lane, i]))
		var c := Vector2(x + (hs % 74 - 30) * sc, y + 1.0 + (hs >> 7) % 5)
		var s := (3.0 + (hs >> 11) % 5) * sc
		var ang := (hs >> 14) % 6 * 0.5
		var q := PackedVector2Array()
		for e: Vector2 in [Vector2(-1, -0.8), Vector2(0.9, -1), Vector2(1.1, 0.5), Vector2(-0.8, 0.8)]:
			q.append(c + e.rotated(ang) * s)
		ci.draw_colored_polygon(q, Color("#8a8272").darkened((hs >> 17) % 4 * 0.12))
	var k := float(b["k"])
	for i in int(ceil(k * 6.0)):
		var py := y - 6.0 - i * h / 6.4
		var tilt := (i % 3 - 1) * 3.0
		var grow := clampf(k * 6.0 - i, 0.0, 1.0)
		var a := Vector2(x - w * 1.1, py + tilt)
		var e := a + Vector2(w * 2.2 * grow, -tilt * 2.0 * grow)
		ci.draw_line(a, e, Color("#1e140a"), 9.0 * sc)
		ci.draw_line(a, e, Color("#8a6a3e") if i % 2 else Color("#77582f"), 6.6 * sc)
		ci.draw_line(a + Vector2(0, -2), e + Vector2(0, -2), Color("#b8925a", 0.6), 1.2)
	# What it is, and how far the work is.
	var ty := y - h - 16.0
	var pulse := 0.6 + 0.4 * sin(now / 130.0)
	if k > 0.0:
		ci.draw_rect(Rect2(x + 20, ty + 4, 44, 6), Color("#12100c"))
		ci.draw_rect(Rect2(x + 21, ty + 5, 42.0 * k, 4), Color("#88ee99"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x + 28, ty - 13), Vector2(x + 36, ty + 1), Vector2(x + 20, ty + 1)]), Color("#ff5a34", pulse))
	SiegeView._label(ci, x + 28, ty, "!", 9, Color("#1a0a04"))


const INSIDE := [[0.0, Color(1.0, 0.62, 0.28, 0.55)], [1.0, Color(1.0, 0.4, 0.1, 0.0)]]


static func _clod(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var t := TAU * i / 14.0
		var j := 1.0 + 0.13 * sin(i * 2.3 + c.y)
		pts.append(c + Vector2(cos(t) * r.x * j, minf(sin(t), 0.35) * r.y * j))
	ci.draw_colored_polygon(pts, col)


static func _spray(ci: CanvasItem, x: float, y: float, sc: float, id: int, now: float, n: int, up: float) -> void:
	for i in ceili(n * Gfx.particles()):
		var t := fposmod(now / 460.0 + i * 0.37 + id * 0.13, 1.0)
		var h := Humanoid.scatter(id * 31 + i)
		var p := Vector2(x + ((h % 40) - 20) * sc * t, y - up * sc * 4.0 * t * (1.0 - t) * (0.5 + (h >> 6) % 10 / 20.0))
		ci.draw_circle(p, (1.0 + (h >> 10) % 3 * 0.6) * sc, EARTH_LIT if h & 1 else EARTH)
