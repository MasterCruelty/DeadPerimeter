class_name Zombies
## Zombie actors (from src/render/actors/zombies.js, repainted): the
## humanoid rig of the survivors with rotting skin, torn clothes and
## glowing eyes. The kinds, archetypes, variant numbers and who gets
## which look are those of the React build; builds, wounds and movement
## are its own: every walker variant has a damage (WOUNDS) and a gait
## (GAITS), and each type its proportions, so they tell apart by outline
## and by the way they move. Whole poses (arms included) are cached
## frames; the fall is painted too (FR.fall), not a turned sprite.


## Sunken glowing eyes, rotted nose, slack jaw with teeth, blood.
## o: {skin} shades the sockets, {bone = true} lays the cheek open.
static func face(eye: Color = Color("#ff3a1c"), o: Dictionary = {}) -> Callable:
	return func(g: VecCanvas, R: float, expr: Dictionary) -> void:
		var open: float = expr.get("open", 0.4)
		# Skin blotches and a scabbed scalp.
		g.fill_style = Paint.rgba(34, 26, 16, 0.32)
		for b: Array in [[-0.4, -0.55, 0.36, 0.2, 0.5], [0.24, 0.32, 0.2, 0.15, 0.0], [-0.7, 0.05, 0.2, 0.3, 0.2]]:
			g.begin_path()
			g.ellipse(float(b[0]) * R, float(b[1]) * R, float(b[2]) * R, float(b[3]) * R, b[4], 0.0, TAU)
			g.fill()
		# Socket: a dark pit, wider than the eye.
		g.fill_style = g.radial_gradient(R * 0.62, -R * 0.16, 0.0, R * 0.6, -R * 0.16, R * 0.44).add_stop(0.0, Paint.rgba(16, 4, 4, 1.0)).add_stop(0.6, Paint.rgba(20, 6, 6, 0.85)).add_stop(1.0, Paint.rgba(20, 8, 6, 0.0))
		g.fill_rect(R * 0.14, -R * 0.62, R * 0.94, R * 0.9)
		# The glow goes out when the thing is dead for good.
		var out: bool = expr.get("dead", false)
		g.fill_style = Color("#8c8672") if out else eye
		g.begin_path()
		g.arc(R * 0.68, -R * 0.15, R * (0.11 if out else 0.15), 0.0, TAU)
		g.fill()
		g.fill_style = Paint.rgba(30, 24, 18, 1.0) if out else Paint.rgba(255, 240, 200, 0.95)
		g.begin_path()
		g.arc(R * 0.71, -R * 0.18, R * 0.05, 0.0, TAU)
		g.fill()
		# Rotted nose.
		g.fill_style = Color("#160806")
		g.begin_path()
		g.move_to(R * 0.94, R * 0.08)
		g.line_to(R * 1.16, R * 0.3)
		g.line_to(R * 0.9, R * 0.38)
		g.fill()
		# Mouth torn back along the cheek; the jaw hangs.
		var y0 := R * 0.5
		var y1 := R * (0.66 + open * 0.62)
		g.fill_style = Color("#180505")
		g.begin_path()
		g.move_to(R * 0.2, y0 + R * 0.06)
		g.quad_to(R * 0.6, y0 - R * 0.1, R * 1.02, y0)
		g.line_to(R * 0.9, y1)
		g.quad_to(R * 0.5, y1 + R * 0.06, R * 0.2, y0 + R * 0.06)
		g.fill()
		g.fill_style = Color("#cfc09a")
		for i in 5:
			var x := R * (0.4 + i * 0.12)
			var l := R * (0.17 if i % 2 else 0.12)
			g.begin_path()
			g.move_to(x, y0 - R * 0.03)
			g.line_to(x + R * 0.09, y0 - R * 0.04)
			g.line_to(x + R * 0.05, y0 + l)
			g.fill()
		for i in 3:
			var x := R * (0.44 + i * 0.15)
			g.begin_path()
			g.move_to(x, y1 - R * 0.02)
			g.line_to(x + R * 0.09, y1 - R * 0.02)
			g.line_to(x + R * 0.04, y1 - R * 0.15)
			g.fill()
		if o.get("bone", false):
			# Cheek gone: jawbone and back teeth.
			g.fill_style = Color("#5a1410")
			g.begin_path()
			g.ellipse(R * 0.16, R * 0.5, R * 0.34, R * 0.26, 0.3, 0.0, TAU)
			g.fill()
			g.fill_style = Color("#c8ba94")
			for i in 3:
				g.fill_rect(R * (0.02 + i * 0.13), R * 0.42, R * 0.09, R * 0.18)
		# Blood down the chin.
		g.fill_style = Paint.rgba(104, 8, 8, 0.85)
		g.begin_path()
		g.move_to(R * 0.5, y1 - R * 0.04)
		g.line_to(R * 0.94, y1 - R * 0.06)
		g.line_to(R * 0.84, y1 + R * 0.5)
		g.line_to(R * 0.74, y1 + R * 0.12)
		g.line_to(R * 0.64, y1 + R * 0.34)
		g.fill()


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
	g.stroke_style = Paint.rgba(10, 6, 4, 0.7)
	g.line_width = 0.7
	g.begin_path()
	for q in up:
		g.line_to(q.x, q.y)
	g.stroke()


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

## Bull horns (THE OX) over a bald scalp.
static func horns() -> Callable:
	return func(T: VecCanvas, _G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := Humanoid._head_space(hx, hy, a)
		Paint.shape(T, [L.call(-R * 0.55, -R * 0.55), Humanoid._q(L.call(-R - 2.5, -R * 0.7), L.call(-R - 3.2, -R - 2.6)), L.call(-R - 1.8, -R - 2.2),
			Humanoid._q(L.call(-R - 1.2, -R * 0.9), L.call(-R * 0.2, -R * 0.85))], Color("#d8ccae"))
		Paint.shape(T, [L.call(R * 0.15, -R * 0.75), Humanoid._q(L.call(R + 1.2, -R * 0.95), L.call(R + 2.4, -R - 2.8)), L.call(R + 1.1, -R - 2.4),
			Humanoid._q(L.call(R * 0.7, -R * 1.05), L.call(R * 0.45, -R * 0.95))], Color("#c8bc9e"))
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.translate(hx, hy)
			g.rotate(a)
			g.stroke_style = Color("#c8a040")
			g.line_width = 0.9
			g.begin_path()
			g.arc(R + 1.0, 2.4, 1.5, 0.0, TAU)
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
	return func(T: VecCanvas, _G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := Humanoid._head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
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


# ── Looks ──────────────────────────────────────────────────────────

const BOX := Rect2(-40, -76, 98, 83)
const BOX_DEAD := Rect2(-94, -42, 130, 56)
const FR := {walk = 16, attack = 9, idle = 4, fall = 6}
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
const HAIR_COLS := ["#2a1c10", "#5a3a1a", "#141414", "#7a6040", "#8a8a80", "#3a2410"]
const ZSKINS := ["#a39a80", "#5f7350", "#86907c", "#6e6a78", "#94805c", "#55624c"]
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


static func _hat(id: String) -> Callable:
	match id:
		"cop": return Humanoid.cap(Color("#121a2a"), Color("#050505"), true)
		"construction": return Humanoid.helmet(Color("#d8b020"))
		"soldier": return Humanoid.helmet(Color("#3a4628"))
		_: return Humanoid.helmet(Color("#a0281a"))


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


## The named mini-bosses each get a look (BOSS_LOOKS).
static func boss_look(name: String, skin: Color) -> Dictionary:
	match name:
		"THE BUTCHER":
			return {skin = Paint.mix(skin, Color("#9a8a7a"), 0.35), shirt = Color("#d8d0c0"), sleeves = "none", pants = Color("#2a2420"), eye = Color("#ff2a10"), hair = [Color.BLACK, "bald"], prop = "cleaver",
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
			return {skin = sk, shirt = Color("#3a4a66"), sleeves = "none", pants = Color("#3a4a66"), eye = Color("#ffcc22"), hair = [Color("#3a2410"), "long"], prop = "chain",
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
			return {skin = Paint.mix(skin, Color("#7a7a6a"), 0.3), shirt = Color("#2a3448"), sleeves = "long", pants = Color("#22262e"), eye = Color("#ff3a1c"),
				hat = riot_helmet(Color("#1a1e26")), prop = "baton",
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
			return {skin = Paint.mix(skin, Color("#b0b0a0"), 0.4), shirt = Color("#5a2a3a"), sleeves = "short", pants = Color("#5a2a3a"), barefoot = true, skirt = Color("#5a2a3a"), eye = Color("#c8ff40"), hair = [Color("#9a9a90"), "long"],
				torso = func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
					rags({skin = skin, tears = [[2, 6, 4, 3], [-5, 16, 2, 4]]}).call(g, P, G)
					g.stroke_style = Paint.rgba(240, 220, 230, 0.4)
					g.line_width = 0.8
					var u := 4.0
					while u < 20.0:
						Humanoid._seg(g, P.call(-8.0, u), P.call(9.0, u + 1.0))
						u += 5.0}
		_:
			return {skin = Paint.mix(skin, Color("#5a4a3a"), 0.35), shirt = Color("#4a3a26"), sleeves = "none", pants = Color("#4a3a26"), eye = Color("#ff6a10"), hair = [Color.BLACK, "bald"], horns = true,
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
	var base := Color(DZombies.ZTP[type]["sc"])
	var id: int = int(z.get("id", 0))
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
			var skin := Paint.mix(base, Color(ZSKINS[W["tint"]]), 0.6)
			var h2 := Humanoid.hash_of("zbuild%d" % v)
			var wound: String = WOUNDS[(v * 3 + 1) % WOUNDS.size()]
			W["ribs"] = wound == "ribs"
			var head: Callable
			if W.get("hat"):
				head = _hat(W["hat"])
			elif W.get("hood", false):
				head = Humanoid.beanie(Paint.mix(Color(W["shirt"]), Color.BLACK, 0.2))
			else:
				head = hair_for(Color(W["hair"][0]), W["hair"][1])
			l = {skin = skin, shirt = Color(W["shirt"]), sleeves = "long" if W.get("suit") or W.get("coat") or W.get("badge") or W.get("hood") else "short",
				pants = Color(W["pants"]), boots = Color(["#2a2018", "#1a1a1c", "#463626", "#3a3a3e"][(h2 >> 14) % 4]), barefoot = bool(W.get("barefoot", false)), ripPants = true,
				torsoDetail = archetype_detail(W, skin), headgear = head, face = face(Color("#ff3a1c"), {bone = wound == "bone"}), belt = null, collar = false, ragged = true, browShade = W.has("hat") or bool(W.get("hood", false)),
				limbK = [0.86, 0.94, 1.04][h2 % 3], bulk = [-1.2, -0.4, 0.9][(h2 >> 2) % 3], belly = [0.0, 0.0, 2.6, 0.0][(h2 >> 4) % 4], hunch = [0.6, 1.8, 3.0][(h2 >> 6) % 3], neckK = 0.8, jawDrop = 0.3 if wound == "jaw" else 0.1, nose = 0.35,
				wound = wound, rag = Color(W["shirt"]),
				pose = {lean = [0.14, 0.24, 0.34][(h2 >> 8) % 3], head = [0.18, 0.4, -0.12][(h2 >> 10) % 3], arm = [1.35, 1.1, 0.7, 1.5, 0.35][(h2 >> 16) % 5], reach = v % 2 == 0, gait = GAITS[(h2 >> 12) % 4]}}
		"runner":
			var skin2 := Paint.mix(base, Color("#c0b080"), 0.15)
			var R: Dictionary = [
				{shirt = "#8a8a7a", pants = "#3a3a44", shorts = true, sleeves = "none", hair = ["#1a1208", "short"]},
				{shirt = "#c83a3a", pants = "#22242a", shorts = true, sleeves = "short", hair = ["#5a3a1a", "long"]},
				{shirt = "#3a4a5a", pants = "#2a2a30", shorts = false, sleeves = "long", hair = ["#141414", "bald"]},
			][v]
			l = {skin = skin2, shirt = Color(R["shirt"]), sleeves = R["sleeves"], pants = Color(R["pants"]), shorts = R["shorts"], boots = Color("#2a2a2a"), ripPants = false,
				torsoDetail = rags({skin = skin2, tears = [[4, 12, 3, 4]], ribs = v == 0}), headgear = hair_for(Color(R["hair"][0]), R["hair"][1]),
				face = face(Color("#ffcc22")), belt = null, collar = false, limbK = 0.82, bulk = -1.6, hunch = 1.4, neckK = 0.76, nose = 0.3, jawDrop = 0.22, browShade = false,
				wound = "none", rag = Color(R["shirt"]), pose = {lean = 0.5, head = -0.2, gait = "run"}}
		"spitter":
			var skin3 := Paint.mix(base, Color("#7ab060"), 0.2)
			l = {skin = skin3, shirt = Color("#3a4a3a"), sleeves = "short", pants = Color("#2a2a22"), boots = Color("#1a1a14"), barefoot = true,
				torsoDetail = rags({skin = skin3, tears = [[2, 10, 4, 3]]}), headgear = hair_for(Color("#1a1a10"), "bald"), face = face(Color("#c8ff40")),
				belt = null, collar = false, limbK = 0.84, bulk = -0.6, belly = 3.4, hunch = 4.2, neckK = 1.25, nose = 0.2, jawDrop = 0.34, wound = "none", rag = Color("#3a4a3a"), nail = Color("#5a7a20"),
				sac = true, pose = {lean = 0.52, head = -0.28, gait = "creep"}}
		"tank":
			var skin4 := Paint.mix(base, Color("#5a6a4a"), 0.2)
			var tr := rags({skin = skin4, tears = [[5, 6, 3, 3], [-5, 12, 3, 4]]})
			l = {skin = skin4, shirt = Color("#3a3426"), sleeves = "long", pants = Color("#2e2a20"), boots = Color("#141210"), limbK = 1.42, bulk = 3.8, belly = 3.4, chestOut = 2.4,
				torsoDetail = func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
					tr.call(g, P, G)
					g.stroke_style = Color("#c8b030")
					g.line_width = 1.6
					for u: float in [4.0, 15.0]:
						Humanoid._seg(g, P.call(-10.0, u), P.call(11.0, u)),
				headgear = hair_for(Color("#1a1208"), "bald"), face = face(Color("#ff7a1c")), skullShape = Vector2(5.7, 6.3), belt = Color("#1a140c"), collar = false, hunch = 2.6, neckK = 1.7, nose = 0.4, jaw = 1.3, jawDrop = 0.08, ragged = true, wound = "none", rag = Color("#3a3426"),
				vest = Color("#2c2c26"), browShade = false, pose = {lean = 0.2, head = 0.22, gait = "stomp"}}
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
				l = {skin = B["skin"], shirt = B["shirt"], sleeves = B["sleeves"], pants = B["pants"], boots = Color("#100e0c"), barefoot = bool(B.get("barefoot", false)),
					limbK = 1.55, bulk = 4.0, belly = 6.0 if boss == "MOTHER" else 3.0, chestOut = 4.0, torsoDetail = B["torso"], headgear = bh,
					face = face(B["eye"]), skullShape = Vector2(5.4, 5.9), neckK = 2.0, nose = 0.3, jaw = 1.4, jawDrop = 0.16, collar = false, hunch = 5.6, browShade = false, wound = "none", dims = {upper = 13.0, fore = 13.5}, spikes = boss == "THE OX" or boss == "GOLIATH", prop = B.get("prop"), skirt = B.get("skirt"), ragged = true,
					pose = {lean = 0.34, head = -0.05, gait = "stomp"}}
			else:
				l = {skin = bskin, shirt = bskin, sleeves = "none", pants = Color("#1e1a14"), boots = Color("#100e0c"), barefoot = true, limbK = 1.55, bulk = 4.0, belly = 3.0, chestOut = 4.0,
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
					headgear = hair_for(Color.BLACK, "bald"), face = face(Color("#ff2a10")), skullShape = Vector2(5.4, 5.9), neckK = 2.0, nose = 0.3, jaw = 1.4, jawDrop = 0.16, collar = false, hunch = 5.6, browShade = false, wound = "none", dims = {upper = 13.0, fore = 13.5}, spikes = true, rag = Color("#1e1a14"),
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
	if anim == "fall":
		return _fall(look, (f + 0.5) / n)
	var pose: Dictionary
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
	else:
		pose = Humanoid.stand_pose(p, {lean = lean + 0.05, head = head + 0.15, legF = Vector2(0.12, 0.15), legB = Vector2(-0.1, 0.1)})
		open = 0.2
	var G := Humanoid.rig(pose, _dims(look))
	return {G = G, armF = Humanoid.fk_arm(G, af.x, af.y), armB = Humanoid.fk_arm(G, ab.x, ab.y), open = open, w = w}


static func _dims(look: Dictionary) -> Dictionary:
	var d: Dictionary = look.get("dims", {})
	return Humanoid.BODY.merged(d, true) if not d.is_empty() else Humanoid.BODY


## How a body lies in the end (each look has its own of three ways).
static func _lie(look: Dictionary) -> Dictionary:
	return People.lie_pose(Humanoid.hash_of("lie" + str(look["key"])))


## The fall, t = 0..1: see People.fall_rig.
static func _fall(look: Dictionary, t: float) -> Dictionary:
	var P: Dictionary = look["pose"]
	var from := Humanoid.stand_pose(0.0, {lean = float(P["lean"]) + 0.05, head = float(P["head"]) + 0.15, legF = Vector2(0.12, 0.15), legB = Vector2(-0.1, 0.1)})
	var r := People.fall_rig(from, Vector2(0.9, 0.2), Vector2(0.6, 0.25), _lie(look), t, _dims(look), maxf(0.0, float(look.get("bulk", 0.0))) + float(look.get("hunch", 0.0)) * 0.8)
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
	Humanoid.paint_torso(T, G, look)
	if look.get("skirt") != null:
		_skirt(T, G, look["skirt"], w)
	elif look.get("rag") != null:
		_hem(T, G, rag, w, look)
	if wound == "gut":
		_guts(T, G, w)
	Humanoid.paint_head(T, G, look, {open = P["open"], dead = P.get("dead", false)})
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
		Humanoid.paint_arm(T, G, P["armF"], look, false, true)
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
	var e := s + u * 6.0
	Paint.tube(T, [Vector3(e.x, e.y, 1.7 * k), Vector3(e.x + u.x * 2.4, e.y + u.y * 2.4, 1.0)] as Array[Vector3], Color("#5a1210"))
	Paint.line(T, [e + u * 2.0, e + u * 4.4] as Array[Vector2], Paint.OUTLINE, 1.7)
	Paint.line(T, [e + u * 2.0, e + u * 4.3] as Array[Vector2], Color("#c8ba94"), 1.0)
	Paint.shape(T, [s - u * 2.6 - v * 2.4 * k, _q2(s - u * 3.6, s - u * 2.6 + v * 2.4 * k), e + v * 2.9 * k + u * 0.4, e + v * 1.4 + u * 1.9, e + v * 0.4 - u * 0.2, e - v * 0.8 + u * 2.4, e - v * 1.8 + u * 0.2, e - v * 2.9 * k + u * 1.2], col)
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
		g.stroke_style = Paint.rgba(30, 70, 10, 0.7)
		g.line_width = 0.45
		g.begin_path()
		g.move_to(q.x - 3.0, q.y - 1.0)
		g.quad_to(q.x, q.y + 1.4, q.x + 3.2, q.y + 0.4)
		g.stroke()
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
	return SpriteCache.frame("z|%s|%s|%d" % [look["key"], anim, f], People.BOX_FALL if anim == "fall" else BOX, func(T: VecCanvas) -> void:
		paint_zombie(T, look, pose_for(type, look, anim, f)), _res(type), true)


static func corpse(type: String, look: Dictionary) -> SpriteCache.Frame:
	return SpriteCache.frame("zd|" + str(look["key"]), BOX_DEAD, func(T: VecCanvas) -> void:
		People.paint_pool(T, Paint.rgba(58, 6, 5, 0.85))
		var r := _fall(look, 1.0)
		paint_zombie(T, look, r),
		1.9 if type == "brute" else 1.3, true)


## Animation and frame of a zombie at `now`.
static func anim_frame(z: Dictionary, now: float) -> Dictionary:
	var type: String = z.get("type", "walker")
	var anim := "attack" if z["state"] == "attack" else "walk" if z["state"] == "walk" else "idle"
	var speed := 260.0 if anim == "attack" else 230.0 if type == "runner" else 420.0 if anim == "walk" else 900.0
	var p := fposmod((now / speed + float(z.get("walkPhase", 0.0))) / TAU, 1.0)
	var n: int = FR[anim]
	return {anim = anim, frame = int(p * n) % n}


const FLINCH := {walker = 0.17, runner = 0.2, spitter = 0.15, tank = 0.06, brute = 0.035}


## drawZombieBody: in zombie-local space via xf.
static func draw_zombie_body(ci: CanvasItem, z: Dictionary, now: float, xf: Transform2D, shadow: bool = false) -> void:
	var type: String = z.get("type", "walker")
	var look := zombie_look(type, z)
	var hurt := minf(1.0, float(z["hurtTimer"]) / 180.0) if float(z.get("hurtTimer", 0.0)) > 0 else 0.0
	if z["state"] == "dead":
		var dp := minf(1.0, (now - float(z.get("deadAt", 0.0))) / FALL_MS)
		if dp < 1.0:
			LivePaint.blit(ci, frame_sprite(type, look, "fall", int(dp * int(FR["fall"]))), xf, hurt)
		else:
			LivePaint.blit(ci, corpse(type, look), xf)
		return
	var af := anim_frame(z, now)
	af["frame"] = SpriteCache.ready_frame("z|%s|%s|" % [look["key"], af["anim"]], af["frame"], FR[af["anim"]])
	if shadow:
		Fx.cast_shadow(ci, frame_sprite(type, look, af["anim"], af["frame"]), xf)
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
		for anim: String in ["walk", "attack", "fall"]:
			for f in int(FR[anim]):
				jobs.append(frame_sprite.bind("walker", look, anim, f))
		jobs.append(frame_sprite.bind("walker", look, "idle", 0))
		jobs.append(corpse.bind("walker", look))
	for t: String in ["runner", "tank", "spitter", "brute"]:
		var look2 := zombie_look(t, {id = 0})
		for anim: String in ["walk", "attack", "fall"]:
			for f in int(FR[anim]):
				jobs.append(frame_sprite.bind(t, look2, anim, f))
		jobs.append(corpse.bind(t, look2))
	return jobs
