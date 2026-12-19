class_name Zombies
## Zombie actors (port of src/render/actors/zombies.js): the same
## humanoid rig as the survivors with rotting skin, torn clothes, glowing
## eyes and per-type builds (walker archetypes x variants, runner,
## spitter, tank, brute and the named mini-bosses). Whole poses (arms
## included) are cached frames, as in the React build.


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
			var a0: Vector2 = P.call(3.0, 21.0)
			var b0: Vector2 = P.call(6.0, 12.0)
			var c0: Vector2 = P.call(8.0, 21.0)
			g.fill_style = Color("#d8d4c8")
			g.begin_path()
			g.move_to(a0.x, a0.y)
			g.line_to(b0.x, b0.y)
			g.line_to(c0.x, c0.y)
			g.fill()
			g.stroke_style = Color("#7a1414")
			g.line_width = 1.6
			Humanoid._seg(g, P.call(5.5, 19.0), P.call(6.5, 9.0))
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


static func hair_for(col: Color, style: String) -> Callable:
	return func(T: VecCanvas, _G: Humanoid.Rig, hx: float, hy: float, R: float, a: float) -> void:
		if style == "bald":
			Paint.detail(T, func(g: VecCanvas) -> void:
				g.translate(hx, hy)
				g.rotate(a)
				g.fill_style = Paint.rgba(30, 20, 12, 0.4)
				g.begin_path()
				g.ellipse(-1.0, -R * 0.75, 3.0, 1.4, 0.0, 0.0, TAU)
				g.fill())
			return
		var L := Humanoid._head_space(hx, hy, a)
		var pts: Array
		if style == "long":
			pts = [L.call(-R - 1.0, 6.0), Humanoid._q(L.call(-R - 1.6, -R - 0.8), L.call(0.0, -R - 1.6)), L.call(R * 0.7, -R * 0.75),
				L.call(R * 0.2, -R * 0.4), L.call(-R * 0.2, -R * 0.6), L.call(-R * 0.5, 3.0), L.call(-R + 0.6, 8.0)]
		else:
			pts = [L.call(-R - 0.5, 0.0), Humanoid._q(L.call(-R - 0.8, -R - 0.6), L.call(0.5, -R - 1.4)), L.call(R * 0.45, -R * 0.85),
				L.call(R * 0.1, -R * 0.55), L.call(-R * 0.3, -R * 0.75), L.call(-R * 0.6, -0.5)]
		Paint.shape(T, pts, col)


# ── Looks ──────────────────────────────────────────────────────────

const BOX := Rect2(-34, -76, 80, 80)
const BOX_DEAD := Rect2(-78, -26, 100, 36)
const FR := {walk = 10, attack = 6, idle = 4}
const WALKER_VARIANTS := 24
## Each day uses a pool of 8 of the 24 walker variants (rotating), so a
## wave paints about as many frames while the days look different.
const POOL := 8
const HAIR_COLS := ["#2a1c10", "#5a3a1a", "#141414", "#7a6040", "#8a8a80", "#3a2410"]
const ZSKINS := ["#8a8a6a", "#6a7a5a", "#7a8a6a", "#5a6a50", "#8a8270", "#6a7058"]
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
			g.fill_style = Paint.rgba(240, 236, 224, 0.9)
			Humanoid._rect_pp(g, P.call(-6.0, 0.0), P.call(8.0, 16.0))
			g.fill_style = Paint.rgba(120, 10, 10, 0.55)
			var c: Vector2 = P.call(2.0, 7.0)
			g.begin_path()
			g.ellipse(c.x, c.y, 4.0, 3.0, 0.4, 0.0, TAU)
			g.fill()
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
			return {skin = Paint.mix(skin, Color("#9a8a7a"), 0.35), shirt = Color("#d8d0c0"), sleeves = "none", pants = Color("#2a2420"), eye = Color("#ff2a10"), hair = [Color.BLACK, "bald"],
				torso = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
					g.fill_style = Color("#5a3a24")
					Humanoid._rect_pp(g, P.call(-8.0, -2.0), P.call(9.0, 20.0))
					g.fill_style = Paint.rgba(130, 8, 8, 0.8)
					for e: Array in [[2, 6, 5, 4], [-3, 13, 4, 6], [5, 16, 3, 3]]:
						var c: Vector2 = P.call(float(e[0]), float(e[1]))
						g.begin_path()
						g.ellipse(c.x, c.y, e[2], e[3], 0.3, 0.0, TAU)
						g.fill()
					g.stroke_style = Color("#2a1a10")
					g.line_width = 1.0
					Humanoid._seg(g, P.call(-6.0, 20.0), P.call(6.0, 22.0))}
		"GOLIATH":
			var sk := Paint.mix(skin, Color("#6a7a5a"), 0.2)
			return {skin = sk, shirt = Color("#3a4a66"), sleeves = "none", pants = Color("#3a4a66"), eye = Color("#ffcc22"), hair = [Color("#3a2410"), "long"],
				torso = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
					g.fill_style = skin
					Humanoid._rect_pp(g, P.call(-8.0, 14.0), P.call(9.0, 23.0))
					g.stroke_style = Color("#2a3a56")
					g.line_width = 2.2
					Humanoid._seg(g, P.call(-4.0, 14.0), P.call(-5.0, 23.0))
					Humanoid._seg(g, P.call(5.0, 14.0), P.call(6.0, 23.0))
					g.fill_style = Color("#c8b060")
					for vu: Vector2 in [Vector2(-4, 14), Vector2(5, 14)]:
						var c: Vector2 = P.call(vu.x, vu.y)
						g.fill_rect(c.x - 1.0, c.y - 1.0, 2.0, 2.0)}
		"THE WARDEN":
			return {skin = Paint.mix(skin, Color("#7a7a6a"), 0.3), shirt = Color("#2a3448"), sleeves = "long", pants = Color("#22262e"), eye = Color("#ff3a1c"),
				hat = Humanoid.helmet(Color("#1a1e26"), false, true),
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
			return {skin = Paint.mix(skin, Color("#b0b0a0"), 0.4), shirt = Color("#5a2a3a"), sleeves = "short", pants = Color("#5a2a3a"), barefoot = true, eye = Color("#c8ff40"), hair = [Color("#9a9a90"), "long"],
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
					g.fill_style = skin
					Humanoid._rect_pp(g, P.call(-8.0, 15.0), P.call(9.0, 23.0))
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
			var skin := Paint.mix(base, Color(ZSKINS[W["tint"]]), 0.35)
			var head: Callable
			if W.get("hat"):
				head = _hat(W["hat"])
			elif W.get("hood", false):
				head = Humanoid.beanie(Paint.mix(Color(W["shirt"]), Color.BLACK, 0.2))
			else:
				head = hair_for(Color(W["hair"][0]), W["hair"][1])
			l = {skin = skin, shirt = Color(W["shirt"]), sleeves = "long" if W.get("suit") or W.get("coat") or W.get("badge") or W.get("hood") else "short",
				pants = Color(W["pants"]), boots = Color("#2a2018"), barefoot = bool(W.get("barefoot", false)), ripPants = true,
				torsoDetail = archetype_detail(W, skin), headgear = head, face = face(), pose = {lean = 0.22, head = 0.28, reach = v % 2 == 0}}
		"runner":
			var skin2 := Paint.mix(base, Color("#c0b080"), 0.15)
			var R: Dictionary = [
				{shirt = "#8a8a7a", pants = "#3a3a44", shorts = true, sleeves = "none", hair = ["#1a1208", "short"]},
				{shirt = "#c83a3a", pants = "#22242a", shorts = true, sleeves = "short", hair = ["#5a3a1a", "long"]},
				{shirt = "#3a4a5a", pants = "#2a2a30", shorts = false, sleeves = "long", hair = ["#141414", "bald"]},
			][v]
			l = {skin = skin2, shirt = Color(R["shirt"]), sleeves = R["sleeves"], pants = Color(R["pants"]), shorts = R["shorts"], boots = Color("#2a2a2a"), ripPants = false,
				torsoDetail = rags({skin = skin2, tears = [[4, 12, 3, 4]], ribs = v == 0}), headgear = hair_for(Color(R["hair"][0]), R["hair"][1]),
				face = face(Color("#ffcc22")), pose = {lean = 0.42, head = 0.15}}
		"spitter":
			var skin3 := Paint.mix(base, Color("#7ab060"), 0.2)
			l = {skin = skin3, shirt = Color("#3a4a3a"), sleeves = "short", pants = Color("#2a2a22"), boots = Color("#1a1a14"), barefoot = true,
				torsoDetail = rags({skin = skin3, tears = [[2, 10, 4, 3]]}), headgear = hair_for(Color("#1a1a10"), "bald"), face = face(Color("#c8ff40")),
				sac = true, pose = {lean = 0.36, head = 0.1}}
		"tank":
			var skin4 := Paint.mix(base, Color("#5a6a4a"), 0.2)
			var tr := rags({skin = skin4, tears = [[5, 6, 3, 3], [-5, 12, 3, 4]]})
			l = {skin = skin4, shirt = Color("#3a3426"), sleeves = "long", pants = Color("#2e2a20"), boots = Color("#141210"), limbK = 1.35, bulk = 3.0, belly = 4.0, chestOut = 2.0,
				torsoDetail = func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
					tr.call(g, P, G)
					g.stroke_style = Color("#c8b030")
					g.line_width = 1.6
					for u: float in [4.0, 15.0]:
						Humanoid._seg(g, P.call(-10.0, u), P.call(11.0, u)),
				headgear = hair_for(Color("#1a1208"), "bald"), face = face(Color("#ff7a1c")), skullShape = Vector2(7.2, 7.4), pose = {lean = 0.18, head = 0.35}}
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
					face = face(B["eye"]), skullShape = Vector2(6.4, 6.8), spikes = boss != "THE WARDEN", pose = {lean = 0.26, head = 0.45}}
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
					headgear = hair_for(Color.BLACK, "bald"), face = face(Color("#ff2a10")), skullShape = Vector2(6.4, 6.8), spikes = true,
					pose = {lean = 0.26, head = 0.45}}
	l["key"] = key
	_looks[key] = l
	return l


# ── Poses ──────────────────────────────────────────────────────────

static func pose_for(type: String, look: Dictionary, anim: String, f: int) -> Dictionary:
	var n: int = FR.get(anim, 1)
	var p := float(f) / n
	var w := p * TAU
	var P: Dictionary = look["pose"]
	var pose: Dictionary
	var open := 0.35
	if anim == "walk":
		if type == "runner":
			pose = Humanoid.walk_pose(p, {stride = 0.8, knee = 1.3, lean = P["lean"], head = P["head"]})
		else:
			pose = Humanoid.walk_pose(p, {stride = 0.35 if type == "brute" or type == "tank" else 0.42, knee = 0.7, lean = P["lean"], head = P["head"]})
			var lb: Vector2 = pose["legB"]
			pose["legB"] = Vector2(lb.x, lb.y * 0.4)
	elif anim == "attack":
		pose = Humanoid.stand_pose(p, {lean = float(P["lean"]) + 0.12 + sin(w) * 0.05, head = float(P["head"]) - 0.2, legF = Vector2(0.4, 0.5), legB = Vector2(-0.32, 0.15)})
		open = 0.9
	else:
		pose = Humanoid.stand_pose(p, {lean = float(P["lean"]) + 0.05, head = float(P["head"]) + 0.15, legF = Vector2(0.12, 0.15), legB = Vector2(-0.1, 0.1)})
		open = 0.2
	var G := Humanoid.rig(pose)
	var arm_f: Humanoid.Arm
	var arm_b: Humanoid.Arm
	var sw: float = pose["swing"]
	if anim == "attack":
		arm_f = Humanoid.fk_arm(G, 1.75 + sin(w) * 0.35, -0.35)
		arm_b = Humanoid.fk_arm(G, 1.55 + sin(w + PI) * 0.35, -0.25)
	elif anim == "walk" and type == "runner":
		arm_f = Humanoid.fk_arm(G, sw * -0.9 + 0.2, -1.4)
		arm_b = Humanoid.fk_arm(G, sw * 0.9 + 0.2, -1.4)
	elif anim == "walk":
		arm_f = Humanoid.fk_arm(G, 1.3 + sin(w) * 0.12, -0.25)
		arm_b = Humanoid.fk_arm(G, 1.1 + sin(w + 1.0) * 0.12, -0.2) if P.get("reach", false) else Humanoid.fk_arm(G, 0.15 - sw * 0.25, 0.25)
	else:
		arm_f = Humanoid.fk_arm(G, 0.45 + sin(w) * 0.06, 0.15)
		arm_b = Humanoid.fk_arm(G, 0.3, 0.25)
	return {G = G, armF = arm_f, armB = arm_b, open = open, w = w}


static func paint_zombie(T: VecCanvas, look: Dictionary, P: Dictionary) -> void:
	var G: Humanoid.Rig = P["G"]
	var w: float = P["w"]
	Humanoid.paint_arm(T, G, P["armB"], look, true, true)
	Humanoid.paint_leg(T, G, G.leg_b, look, true)
	Humanoid.paint_torso(T, G, look)
	if look.get("spikes", false):
		var fw := Vector2(-G.up.y, G.up.x)
		for i in 4:
			var u := 8.0 + i * 3.6
			var b := G.hip - fw * 8.0 + G.up * u
			var tip := b - fw * 5.0 + G.up * 2.0
			Paint.shape(T, [b + G.up * 1.5, tip, b - G.up * 1.5], Color("#d8ccae"))
	Humanoid.paint_leg(T, G, G.leg_f, look, false)
	Humanoid.paint_head(T, G, look, {open = P["open"]})
	if look.get("sac", false):
		var pulse := 0.85 + sin(w * 2.0) * 0.15
		var sx := G.neck.x + 4.0
		var sy := G.neck.y - 1.0
		Paint.blob(T, sx, sy, 4.4 * pulse, 3.6 * pulse, 0.3, Color("#7ad040"))
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.fill_style = g.radial_gradient(sx + 1.0, sy - 1.0, 0.0, sx, sy, 4.4) \
				.add_stop(0.0, Paint.rgba(230, 255, 140, 0.95)).add_stop(1.0, Paint.rgba(120, 220, 60, 0.0))
			g.begin_path()
			g.ellipse(sx, sy, 4.2 * pulse, 3.4 * pulse, 0.3, 0.0, TAU)
			g.fill()
			g.fill_style = Paint.rgba(170, 255, 90, 0.85)
			g.fill_rect(G.head_c.x + 5.0, G.head_c.y + 5.0, 0.9, 4.0 + sin(w) * 1.5))
	Humanoid.paint_arm(T, G, P["armF"], look, false, true)


static func _res(type: String) -> float:
	return 1.9 if type == "brute" else 1.6 if type == "tank" else 1.3


static func frame_sprite(type: String, look: Dictionary, anim: String, f: int) -> SpriteCache.Frame:
	return SpriteCache.frame("z|%s|%s|%d" % [look["key"], anim, f], BOX, func(T: VecCanvas) -> void:
		paint_zombie(T, look, pose_for(type, look, anim, f)), _res(type))


static func corpse(type: String, look: Dictionary) -> SpriteCache.Frame:
	return SpriteCache.frame("zd|" + str(look["key"]), BOX_DEAD, func(T: VecCanvas) -> void:
		var G0 := Humanoid.rig(Humanoid.corpse_pose())
		var aF := Humanoid.fk_arm(G0, 2.6, 0.3)
		var aB := Humanoid.fk_arm(G0, -0.15, 0.2)
		var G := People.rotate_geom(G0, -PI / 2.0, 0.0, -8.0)
		Paint.detail(T, func(g: VecCanvas) -> void:
			var c := Vector2(-30, -8)
			g.fill_style = g.radial_gradient(c.x, c.y + 5.0, 1.0, c.x, c.y + 5.0, 24.0) \
				.add_stop(0.0, Paint.rgba(70, 6, 4, 0.8)).add_stop(1.0, Paint.rgba(50, 4, 4, 0.0))
			g.begin_path()
			g.ellipse(c.x, c.y + 5.0, 26.0, 5.5, 0.0, 0.0, TAU)
			g.fill())
		paint_zombie(T, look, {G = G, armF = People._rot_arm(aF, -PI / 2.0, 0.0, -8.0), armB = People._rot_arm(aB, -PI / 2.0, 0.0, -8.0), open = 0.7, w = 0.0}),
		1.9 if type == "brute" else 1.3)


## Animation and frame of a zombie at `now`.
static func anim_frame(z: Dictionary, now: float) -> Dictionary:
	var type: String = z.get("type", "walker")
	var anim := "attack" if z["state"] == "attack" else "walk" if z["state"] == "walk" else "idle"
	var speed := 260.0 if anim == "attack" else 230.0 if type == "runner" else 420.0 if anim == "walk" else 900.0
	var p := fposmod((now / speed + float(z.get("walkPhase", 0.0))) / TAU, 1.0)
	var n: int = FR[anim]
	return {anim = anim, frame = int(p * n) % n}


## drawZombieBody: in zombie-local space via xf.
static func draw_zombie_body(ci: CanvasItem, z: Dictionary, now: float, xf: Transform2D) -> void:
	var type: String = z.get("type", "walker")
	var look := zombie_look(type, z)
	var hurt := minf(1.0, float(z["hurtTimer"]) / 180.0) if float(z.get("hurtTimer", 0.0)) > 0 else 0.0
	if z["state"] == "dead":
		var dp := minf(1.0, (now - float(z.get("deadAt", 0.0))) / 480.0)
		if dp < 1.0:
			var ease := 1.0 - pow(1.0 - dp, 2.5)
			LivePaint.blit(ci, frame_sprite(type, look, "idle", 0), xf * Transform2D(-ease * PI / 2.0, Vector2.ZERO))
		else:
			LivePaint.blit(ci, corpse(type, look), xf)
		return
	var af := anim_frame(z, now)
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
		jobs.append(corpse.bind("walker", look))
	for t: String in ["runner", "tank", "spitter", "brute"]:
		var look2 := zombie_look(t, {id = 0})
		for anim: String in ["walk", "attack"]:
			for f in int(FR[anim]):
				jobs.append(frame_sprite.bind(t, look2, anim, f))
		jobs.append(corpse.bind(t, look2))
	return jobs
