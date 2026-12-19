class_name CineBg
## STAND-IN for the cinematics until the siege stage lands its port:
## the siege backdrop of src/render/background.js (dBg, dDecor), same
## names and inputs in snake_case. The sky, the two city layers and the
## ground (with its decor) are retained Canvas2D groups, drawn once; the
## fire plumes, the fog and the embers are drawn every frame.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)
const WORLD_W := float(World.WORLD_W)

## Small deterministic RNG (mulberry32) so the city is the same every
## run and the same as in the React build.
class Rng32:
	extends RefCounted
	var a: int

	func _init(seed: int) -> void:
		a = seed & 0xFFFFFFFF

	static func _imul(x: int, y: int) -> int:
		return (x * y) & 0xFFFFFFFF

	func next() -> float:
		a = (a + 0x6D2B79F5) & 0xFFFFFFFF
		var t := a
		t = _imul(t ^ (t >> 15), t | 1)
		t = (t ^ ((t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0


## Scenery along the siege road (src/data/expeditions.js SIEGE_DECOR).
const SIEGE_DECOR := [
	{type = "lamppost", x = 235.0}, {type = "blood", x = 290.0}, {type = "rubble", x = 340.0, lane = 2},
	{type = "sign", x = 420.0}, {type = "wreck", x = 500.0, lane = 2}, {type = "blood", x = 560.0},
	{type = "rubble", x = 650.0, lane = 2}, {type = "lamppost", x = 730.0}, {type = "wreck", x = 830.0, lane = 2},
	{type = "crater", x = 890.0}, {type = "wreck", x = 1000.0, lane = 2}, {type = "rubble", x = 1080.0, lane = 2},
	{type = "lamppost", x = 1140.0}, {type = "blood", x = 1200.0}, {type = "crater", x = 1240.0},
	{type = "sign", x = 1320.0}, {type = "wreck", x = 1400.0, lane = 2}, {type = "rubble", x = 1490.0, lane = 2},
	{type = "blood", x = 1550.0}, {type = "lamppost", x = 1610.0}, {type = "wreck", x = 1700.0, lane = 2},
	{type = "sign", x = 1780.0},
]

const FAR := {
	minW = 30.0, maxW = 70.0, minH = 90.0, maxH = 210.0, gap = 6.0, broken = 0.25,
	body = Color("#121a2b"), rim = Color(120 / 255.0, 140 / 255.0, 190 / 255.0, 0.10), sky = Color("#0d1424"),
	winDX = 7.0, winDY = 9.0, winW = 3.0, winH = 4.0, lit = 0.05, winDark = Color(30 / 255.0, 40 / 255.0, 60 / 255.0, 0.6),
	haze = Color(40 / 255.0, 40 / 255.0, 60 / 255.0, 0.55),
}
const MID := {
	minW = 46.0, maxW = 120.0, minH = 70.0, maxH = 200.0, gap = 18.0, broken = 0.35,
	body = Color("#090c13"), rim = Color(140 / 255.0, 160 / 255.0, 210 / 255.0, 0.16), sky = Color("#111a2c"),
	winDX = 11.0, winDY = 13.0, winW = 5.0, winH = 7.0, lit = 0.07, winDark = Color(16 / 255.0, 24 / 255.0, 40 / 255.0, 0.9),
	haze = Color(60 / 255.0, 30 / 255.0, 20 / 255.0, 0.40),
}

# Draws a single piece of siege scenery (cars, lampposts, rubble,
# signs, craters, dried blood). All decoration sits on or near
# ground level — no collision, purely visual.
static func d_decor(ctx: Canvas2D, d: Variant) -> void:
	var x: Variant = Js.g(d, "x")
	# Y baseline depends on lane (back lane = farther, smaller, higher)
	var lane: Variant = Js.nz(Js.g(d, "lane"), 0.0)
	var y: float = GY + Js.g(World.LANES[Js.ix(lane)], "dy")
	var sc: Variant = Js.g(World.LANES[Js.ix(lane)], "sc")
	match Js.g(d, "type"):
		"wreck":
			# Burned-out car: rusted body, smashed-in roof, no wheels
			ctx.save()
			ctx.translate(x, y)
			ctx.scale(sc, sc)
			ctx.fill_style = Color("#3a1f12")
			ctx.fill_rect(-26.0, -16.0, 52.0, 14.0)
			ctx.fill_style = Color("#1a0f08")
			ctx.fill_rect(-22.0, -26.0, 40.0, 12.0)
			# Caved-in roof
			ctx.fill_style = Color("#0a0604")
			ctx.begin_path()
			ctx.move_to(-22.0, -26.0)
			ctx.line_to(-10.0, -22.0)
			ctx.line_to(8.0, -28.0)
			ctx.line_to(18.0, -22.0)
			ctx.line_to(-22.0, -22.0)
			ctx.close_path()
			ctx.fill()
			# Smashed windshield (jagged)
			ctx.fill_style = Color("#1a2a28")
			ctx.fill_rect(2.0, -24.0, 14.0, 8.0)
			# Wheel wells (no wheels, just dark holes)
			ctx.fill_style = Color("#000")
			ctx.begin_path()
			ctx.arc(-14.0, -2.0, 5.0, PI, PI * 2.0)
			ctx.fill()
			ctx.begin_path()
			ctx.arc(14.0, -2.0, 5.0, PI, PI * 2.0)
			ctx.fill()
			# Rust streaks
			ctx.fill_style = Canvas2D.rgba(120, 60, 20, 0.6)
			ctx.fill_rect(-20.0, -12.0, 3.0, 8.0)
			ctx.fill_rect(10.0, -10.0, 2.0, 6.0)
			# Bullet holes
			ctx.fill_style = Color("#000")
			ctx.fill_rect(-6.0, -22.0, 2.0, 2.0)
			ctx.fill_rect(0.0, -18.0, 2.0, 2.0)
			ctx.fill_rect(-12.0, -16.0, 2.0, 2.0)
			ctx.restore()
		"lamppost":
			# Bent street lamp leaning forward
			ctx.save()
			ctx.translate(x, y)
			ctx.scale(sc, sc)
			ctx.fill_style = Color("#1a1612")
			ctx.fill_rect(-2.0, -68.0, 3.0, 68.0)
			# Bent crook
			ctx.fill_rect(-2.0, -68.0, 18.0, 3.0)
			ctx.fill_style = Color("#0a0806")
			ctx.fill_rect(14.0, -72.0, 8.0, 8.0)
			# Lamp glow (very faint, the bulb's dead but rusted housing catches moonlight)
			ctx.fill_style = Canvas2D.rgba(180, 160, 100, 0.05)
			ctx.begin_path()
			ctx.arc(18.0, -68.0, 14.0, 0.0, PI * 2.0)
			ctx.fill()
			ctx.restore()
		"rubble":
			# Pile of concrete chunks + rebar
			ctx.save()
			ctx.translate(x, y)
			ctx.scale(sc, sc)
			ctx.fill_style = Color("#3a3a32")
			ctx.begin_path()
			ctx.move_to(-20.0, 0.0)
			ctx.line_to(-14.0, -10.0)
			ctx.line_to(-4.0, -18.0)
			ctx.line_to(8.0, -14.0)
			ctx.line_to(16.0, -8.0)
			ctx.line_to(20.0, 0.0)
			ctx.close_path()
			ctx.fill()
			ctx.fill_style = Color("#1a1a14")
			ctx.fill_rect(-12.0, -8.0, 6.0, 4.0)
			ctx.fill_rect(2.0, -12.0, 5.0, 3.0)
			ctx.fill_rect(10.0, -6.0, 4.0, 3.0)
			# Rebar sticking out
			ctx.stroke_style = Color("#5a4a30")
			ctx.line_width = 1.0
			ctx.begin_path()
			ctx.move_to(-4.0, -18.0)
			ctx.line_to(-2.0, -28.0)
			ctx.stroke()
			ctx.begin_path()
			ctx.move_to(8.0, -14.0)
			ctx.line_to(12.0, -22.0)
			ctx.stroke()
			ctx.restore()
		"sign":
			# Bent traffic sign, signal red
			ctx.save()
			ctx.translate(x, y)
			ctx.scale(sc, sc)
			ctx.fill_style = Color("#1a1612")
			ctx.fill_rect(-1.0, -32.0, 2.0, 32.0)
			ctx.fill_style = Color("#5a1818")
			ctx.begin_path()
			ctx.move_to(-12.0, -34.0)
			ctx.line_to(12.0, -38.0)
			ctx.line_to(14.0, -22.0)
			ctx.line_to(-10.0, -18.0)
			ctx.close_path()
			ctx.fill()
			ctx.stroke_style = Color("#3a0a0a")
			ctx.line_width = 1.0
			ctx.stroke()
			ctx.fill_style = Color("#ccaaaa")
			ctx.font = "bold 8px monospace"
			ctx.text_align = "center"
			ctx.fill_text("!", 1.0, -26.0)
			ctx.text_align = "left"
			ctx.restore()
		"crater":
			# Dark blast crater on the road
			ctx.save()
			ctx.translate(x, y)
			ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.55)
			ctx.begin_path()
			ctx.ellipse(0.0, 2.0, 28.0, 8.0, 0.0, 0.0, PI * 2.0)
			ctx.fill()
			ctx.fill_style = Canvas2D.rgba(40, 30, 20, 0.6)
			ctx.begin_path()
			ctx.ellipse(0.0, 2.0, 22.0, 6.0, 0.0, 0.0, PI * 2.0)
			ctx.fill()
			# Scorch ring
			ctx.stroke_style = Canvas2D.rgba(60, 30, 10, 0.4)
			ctx.line_width = 1.0
			ctx.begin_path()
			ctx.ellipse(0.0, 2.0, 32.0, 10.0, 0.0, 0.0, PI * 2.0)
			ctx.stroke()
			ctx.restore()
		"blood":
			# Dried blood streak/pool on the front lane road
			ctx.save()
			ctx.translate(x, y)
			ctx.fill_style = Canvas2D.rgba(70, 10, 10, 0.55)
			ctx.begin_path()
			ctx.ellipse(-2.0, 3.0, 14.0, 4.0, 0.1, 0.0, PI * 2.0)
			ctx.fill()
			ctx.fill_style = Canvas2D.rgba(50, 5, 5, 0.7)
			ctx.begin_path()
			ctx.ellipse(2.0, 5.0, 9.0, 3.0, 0.0, 0.0, PI * 2.0)
			ctx.fill()
			# Drag-mark trail
			ctx.fill_style = Canvas2D.rgba(70, 10, 10, 0.30)
			ctx.begin_path()
			ctx.ellipse(14.0, 4.0, 12.0, 2.0, 0.0, 0.0, PI * 2.0)
			ctx.fill()
			ctx.restore()

# ── Siege backdrop ───────────────────────────────────────────────
# Layered parallax night city. Static layers are rendered once into
# offscreen canvases (at DPR resolution) and blitted every frame, so the
# richer art costs one drawImage per layer instead of hundreds of path
# fills. Animated bits (smoke plumes, fog, embers) are drawn on top.
# 
#   layer        parallax   content
#   sky          0.00       gradient, stars, moon, cloud streaks
#   far city     0.22       hazy blue silhouettes, sparse windows
#   mid city     0.50       detailed blocks, rooftop props, lit windows
#   fire plumes  0.50       animated smoke columns over burning blocks
#   ground       1.00       lanes + asphalt texture (world space)
# 
# dBg is called inside the world transform (translate(-camX)); each
# layer counter-translates by camX·(1-f) to get its parallax.
const HORIZON := GY - 66.0

# where the skyline meets the back lane
# Layer widths so a layer with parallax f still covers the viewport at
# the far end of the world: CW + (WORLD_W - CW) · f.
static func layer_w(f: float) -> Variant:
	return ceilf(CW + ((WORLD_W - CW) * f)) + 40.0

static func draw_sky(g: Canvas2D) -> void:
	var sg: VecCanvas.Grad = g.linear_gradient(0.0, 0.0, 0.0, HORIZON)
	sg.add_stop(0.0, Color("#02040a"))
	sg.add_stop(0.55, Color("#081120"))
	sg.add_stop(1.0, Color("#16182a"))
	g.fill_style = sg
	g.fill_rect(0.0, 0.0, CW, HORIZON + 2.0)
	# Burning-city glow on the horizon
	var hg: VecCanvas.Grad = g.linear_gradient(0.0, HORIZON - 120.0, 0.0, HORIZON)
	hg.add_stop(0.0, Canvas2D.rgba(120, 40, 10, 0))
	hg.add_stop(1.0, Canvas2D.rgba(150, 60, 20, 0.32))
	g.fill_style = hg
	g.fill_rect(0.0, HORIZON - 120.0, CW, 122.0)
	var r := Rng32.new(7)
	var i: float = 0.0
	while i < 140.0:
		var x: float = r.next() * CW
		var y: float = r.next() * (HORIZON - 90.0)
		var s: float = r.next()
		g.fill_style = Canvas2D.rgba(200.0 + (s * 55.0), 210.0 + (s * 45.0), 255, 0.15 + ((s * 0.6) * (1.0 - (y / HORIZON))))
		g.fill_rect(x, y, (1.6 if s > 0.92 else 0.9), (1.6 if s > 0.92 else 0.9))
		i += 1.0
	# Moon with halo and maria
	# Kept clear of the HUD radar strip (top-right).
	var mx: float = CW * 0.56
	var my: float = 112.0
	var halo: VecCanvas.Grad = g.radial_gradient(mx, my, 10.0, mx, my, 120.0)
	halo.add_stop(0.0, Canvas2D.rgba(190, 205, 255, 0.20))
	halo.add_stop(1.0, Canvas2D.rgba(190, 205, 255, 0))
	g.fill_style = halo
	g.fill_rect(mx - 120.0, my - 120.0, 240.0, 240.0)
	var mg: VecCanvas.Grad = g.radial_gradient(mx - 6.0, my - 6.0, 2.0, mx, my, 22.0)
	mg.add_stop(0.0, Color("#d8d6ca"))
	mg.add_stop(1.0, Color("#a4a79e"))
	g.fill_style = mg
	g.begin_path()
	g.arc(mx, my, 22.0, 0.0, PI * 2.0)
	g.fill()
	g.fill_style = Canvas2D.rgba(120, 124, 118, 0.35)
	var _t1: Array = [[-7.0, -4.0, 6.0], [6.0, 5.0, 4.0], [3.0, -9.0, 3.0], [-4.0, 9.0, 3.5]]
	for _t0_i: int in len(_t1):
		var dx: Variant = _t1[_t0_i][0]
		var dy: Variant = _t1[_t0_i][1]
		var rr: Variant = _t1[_t0_i][2]
		g.begin_path()
		g.arc(mx + dx, my + dy, rr, 0.0, PI * 2.0)
		g.fill()
	# Thin cloud streaks catching moonlight
	i = 0.0
	while i < 7.0:
		var cx: float = r.next() * CW
		var cy: float = 40.0 + (r.next() * 140.0)
		var cw: float = 120.0 + (r.next() * 260.0)
		var cg: VecCanvas.Grad = g.linear_gradient(cx - (cw / 2.0), 0.0, cx + (cw / 2.0), 0.0)
		cg.add_stop(0.0, Canvas2D.rgba(60, 70, 100, 0))
		cg.add_stop(0.5, Canvas2D.rgba(70, 80, 110, 0.1 + (r.next() * 0.12)))
		cg.add_stop(1.0, Canvas2D.rgba(60, 70, 100, 0))
		g.fill_style = cg
		g.begin_path()
		g.ellipse(cx, cy, cw / 2.0, 3.0 + (r.next() * 5.0), 0.0, 0.0, PI * 2.0)
		g.fill()
		i += 1.0

static func draw_city(g: Canvas2D, w: float, seed: float, opts: Dictionary) -> void:
	var r := Rng32.new(int(seed))
	var x: float = -10.0
	while x < w:
		var bw: float = Js.g(opts, "minW") + (r.next() * (Js.g(opts, "maxW") - Js.g(opts, "minW")))
		var bh: float = Js.g(opts, "minH") + (r.next() * (Js.g(opts, "maxH") - Js.g(opts, "minH")))
		var top: float = HORIZON - bh
		g.fill_style = Js.g(opts, "body")
		# Body with an optional setback crown
		g.fill_rect(x, top, bw, bh + 2.0)
		if r.next() < 0.4:
			var sw: float = bw * (0.4 + (r.next() * 0.3))
			g.fill_rect(x + ((bw - sw) / 2.0), (top - 10.0) - (r.next() * 18.0), sw, 30.0)
		# Shattered / collapsed roofline
		if r.next() < Js.g(opts, "broken"):
			g.fill_style = Js.g(opts, "sky")
			g.begin_path()
			g.move_to(x + (bw * 0.3), top - 1.0)
			var k: float = 0.0
			while k <= 6.0:
				g.line_to(x + (bw * (0.3 + (k * 0.1))), top + ((6.0 + (r.next() * 14.0) if fmod(k, 2.0) else r.next() * 4.0)))
				k += 1.0
			g.line_to(x + bw, top - 1.0)
			g.close_path()
			g.fill()
			g.fill_style = Js.g(opts, "body")
		# Rooftop props
		if r.next() < 0.35:
			# water tower
			var tx: float = (x + 6.0) + (r.next() * (bw - 20.0))
			g.fill_rect(tx, top - 16.0, 1.5, 16.0)
			g.fill_rect(tx + 10.0, top - 16.0, 1.5, 16.0)
			g.begin_path()
			g.ellipse(tx + 6.0, top - 20.0, 8.0, 7.0, 0.0, 0.0, PI * 2.0)
			g.fill()
			g.begin_path()
			g.move_to(tx - 3.0, top - 24.0)
			g.line_to(tx + 6.0, top - 32.0)
			g.line_to(tx + 15.0, top - 24.0)
			g.fill()
		if r.next() < 0.45:
			var ax: float = x + (r.next() * bw)
			g.fill_rect(ax, (top - 22.0) - (r.next() * 26.0), 1.2, 40.0)
		# Edge light (moon rim on the right side)
		g.fill_style = Js.g(opts, "rim")
		g.fill_rect((x + bw) - 1.5, top, 1.5, bh)
		# Windows
		var cols: float = floorf((bw - 8.0) / Js.g(opts, "winDX"))
		var rows: float = floorf((bh - 10.0) / Js.g(opts, "winDY"))
		var cx: float = 0.0
		while cx < cols:
			var ry: float = 0.0
			while ry < rows:
				var v: float = r.next()
				var wx: float = (x + 5.0) + (cx * Js.g(opts, "winDX"))
				var wy: float = (top + 8.0) + (ry * Js.g(opts, "winDY"))
				if v < Js.g(opts, "lit"):
					var warm: float = r.next()
					g.fill_style = (Canvas2D.rgba(255, 170.0 + (warm * 60.0), 90.0 + (warm * 60.0), 0.45 + (r.next() * 0.4)) if warm < 0.7 else Canvas2D.rgba(170, 200, 255, 0.5))
				elif v < (Js.g(opts, "lit") + 0.35):
					g.fill_style = Js.g(opts, "winDark")
				else:
					ry += 1.0
					continue
				g.fill_rect(wx, wy, Js.g(opts, "winW"), Js.g(opts, "winH"))
				ry += 1.0
			cx += 1.0
		x += bw + (r.next() * Js.g(opts, "gap"))
	# Atmospheric haze toward the horizon
	var hz: VecCanvas.Grad = g.linear_gradient(0.0, HORIZON - Js.g(opts, "maxH"), 0.0, HORIZON)
	hz.add_stop(0.0, Canvas2D.rgba(0, 0, 0, 0))
	hz.add_stop(1.0, Js.g(opts, "haze"))
	g.fill_style = hz
	g.fill_rect(0.0, (HORIZON - Js.g(opts, "maxH")) - 40.0, w, Js.g(opts, "maxH") + 42.0)

# Burning blocks in mid-city layer space (parallax 0.5). Exported so the
# HD lighting layer can put fire lights exactly under the plumes.
const CITY_FIRES := [{x = 330.0, y = HORIZON - 70.0, s = 1.0}, {x = 760.0, y = HORIZON - 40.0, s = 1.3}, {x = 1180.0, y = HORIZON - 90.0, s = 0.8}]

const CITY_FIRE_PARALLAX := 0.5

static func draw_ground(g: Canvas2D) -> void:
	# Back + mid lane strips and the front ground, as before but textured.
	g.fill_style = Color("#0d0c08")
	g.fill_rect(0.0, HORIZON - 2.0, WORLD_W, 8.0)
	g.fill_style = Js.g(World.LANES[2], "gshade")
	g.fill_rect(WX, (GY + Js.g(World.LANES[2], "dy")) - 4.0, WORLD_W - WX, 38.0)
	g.fill_style = Js.g(World.LANES[1], "gshade")
	g.fill_rect(WX, (GY + Js.g(World.LANES[1], "dy")) - 4.0, WORLD_W - WX, 38.0)
	var gg: VecCanvas.Grad = g.linear_gradient(0.0, GY, 0.0, CH)
	gg.add_stop(0.0, C.g1)
	gg.add_stop(1.0, C.g2)
	g.fill_style = gg
	g.fill_rect(0.0, GY, WORLD_W, CH - GY)
	# Lane edges catch a little light
	g.stroke_style = Canvas2D.rgba(120, 110, 80, 0.18)
	g.line_width = 1.0
	var _t3: Array = [GY + Js.g(World.LANES[2], "dy"), GY + Js.g(World.LANES[1], "dy")]
	for _t2_i: int in len(_t3):
		var y: Variant = _t3[_t2_i]
		g.begin_path()
		g.move_to(WX, y + 0.5)
		g.line_to(WORLD_W, y + 0.5)
		g.stroke()
	g.stroke_style = Color("#2a2716")
	g.line_width = 2.0
	g.begin_path()
	g.move_to(0.0, GY)
	g.line_to(WORLD_W, GY)
	g.stroke()
	# Asphalt grain
	var r := Rng32.new(99)
	var i: float = 0.0
	while i < 5200.0:
		var x: float = WX + (r.next() * (WORLD_W - WX))
		var y: float = HORIZON + (r.next() * (CH - HORIZON))
		var v: float = r.next()
		g.fill_style = (Canvas2D.rgba(0, 0, 0, 0.12 + (v * 0.2)) if v < 0.5 else Canvas2D.rgba(140, 130, 100, (v - 0.5) * 0.1))
		g.fill_rect(x, y, 1.0 + (r.next() * 1.5), 1.0)
		i += 1.0
	# Cracks and patches
	g.stroke_style = Canvas2D.rgba(0, 0, 0, 0.45)
	g.line_width = 0.8
	i = 0.0
	while i < 46.0:
		var x: float = WX + (r.next() * (WORLD_W - WX))
		var y: float = (GY + 6.0) + (r.next() * ((CH - GY) - 12.0))
		g.begin_path()
		g.move_to(x, y)
		var k: float = 0.0
		while k < 5.0:
			x += (r.next() - 0.3) * 22.0
			y += (r.next() - 0.5) * 8.0
			g.line_to(x, y)
			k += 1.0
		g.stroke()
		i += 1.0
	i = 0.0
	while i < 14.0:
		g.fill_style = Canvas2D.rgba(10, 10, 8, 0.35) if r.next() < 0.5 else Canvas2D.rgba(40, 38, 30, 0.35)
		g.fill_rect(WX + (r.next() * (WORLD_W - WX)), (GY + 10.0) + (r.next() * 90.0), 30.0 + (r.next() * 60.0), 6.0 + (r.next() * 10.0))
		i += 1.0
	# Faded centre-line dashes on the front road
	g.fill_style = Canvas2D.rgba(190, 170, 90, 0.10)
	var x: float = WX + 30.0
	while x < WORLD_W:
		g.fill_rect(x, GY + 64.0, 34.0, 3.0)
		x += 70.0
	# Puddles that reflect the sky (and, in HD, the lights)
	i = 0.0
	while i < 9.0:
		var px: float = (WX + 120.0) + (r.next() * ((WORLD_W - WX) - 200.0))
		var py: float = (GY + 20.0) + (r.next() * 90.0)
		var pw: float = 30.0 + (r.next() * 50.0)
		var pg: VecCanvas.Grad = g.linear_gradient(0.0, py - 4.0, 0.0, py + 4.0)
		pg.add_stop(0.0, Canvas2D.rgba(60, 75, 110, 0.35))
		pg.add_stop(1.0, Canvas2D.rgba(20, 25, 40, 0.25))
		g.fill_style = pg
		g.begin_path()
		g.ellipse(px, py, pw, 4.0 + (r.next() * 3.0), 0.0, 0.0, PI * 2.0)
		g.fill()
		i += 1.0

const CACHE := null

static func d_plumes(ctx: Canvas2D, now: float) -> void:
	var _t4: Array = CITY_FIRES
	for k_i: int in len(_t4):
		var k: float = k_i
		var f: Variant = _t4[k_i]
		# Fire glow on the rooftop
		var fl: float = 0.8 + ((0.2 * sin((now / 90.0) + (k * 2.0))) * sin((now / 53.0) + k))
		var gl: VecCanvas.Grad = ctx.radial_gradient(Js.g(f, "x"), Js.g(f, "y"), 2.0, Js.g(f, "x"), Js.g(f, "y"), 46.0 * Js.g(f, "s"))
		gl.add_stop(0.0, Canvas2D.rgba(255, 170, 60, 0.75 * fl))
		gl.add_stop(0.4, Canvas2D.rgba(255, 90, 20, 0.35 * fl))
		gl.add_stop(1.0, Canvas2D.rgba(255, 60, 0, 0))
		ctx.fill_style = gl
		ctx.fill_rect(Js.g(f, "x") - (50.0 * Js.g(f, "s")), Js.g(f, "y") - (50.0 * Js.g(f, "s")), 100.0 * Js.g(f, "s"), 100.0 * Js.g(f, "s"))
		# Flame tongues
		var j: float = 0.0
		while j < 7.0:
			var fx: float = Js.g(f, "x") + (((j - 3.0) * 5.0) * Js.g(f, "s"))
			var h: float = ((12.0 + (10.0 * sin(((now / 70.0) + (j * 1.7)) + k))) + ((3.0 - absf(j - 3.0)) * 5.0)) * Js.g(f, "s")
			var lean: float = ((sin((now / 160.0) + j) * 3.0) * Js.g(f, "s")) + (h * 0.15)
			var fg: VecCanvas.Grad = ctx.linear_gradient(0.0, Js.g(f, "y"), 0.0, Js.g(f, "y") - h)
			fg.add_stop(0.0, Canvas2D.rgba(255, 230, 140, 0.95))
			fg.add_stop(0.5, Canvas2D.rgba(255, 130, 30, 0.85))
			fg.add_stop(1.0, Canvas2D.rgba(200, 40, 10, 0))
			ctx.fill_style = fg
			ctx.begin_path()
			ctx.move_to(fx - (4.5 * Js.g(f, "s")), Js.g(f, "y"))
			ctx.quad_to((fx - (2.0 * Js.g(f, "s"))) + (lean * 0.4), Js.g(f, "y") - (h * 0.6), fx + lean, Js.g(f, "y") - h)
			ctx.quad_to((fx + (2.0 * Js.g(f, "s"))) + (lean * 0.4), Js.g(f, "y") - (h * 0.5), fx + (4.5 * Js.g(f, "s")), Js.g(f, "y"))
			ctx.fill()
			j += 1.0
		# Smoke column: puffs rising, widening, drifting with the wind
		var i: float = 0.0
		while i < 14.0:
			var t: float = fmod(((now / 5200.0) + (i / 14.0)) + (k * 0.31), 1.0)
			var y: float = (Js.g(f, "y") - 8.0) - ((t * 230.0) * Js.g(f, "s"))
			var x: float = (Js.g(f, "x") + ((t * t) * 90.0)) + (sin(((t * 6.0) + k) + i) * 6.0)
			var rr: float = (8.0 + (t * 34.0)) * Js.g(f, "s")
			var a: float = (1.0 - t) * 0.32
			ctx.fill_style = Canvas2D.rgba(28.0 + ((1.0 - t) * 40.0), 24.0 + ((1.0 - t) * 14.0), 26.0, a)
			ctx.begin_path()
			ctx.arc(x, y, rr, 0.0, PI * 2.0)
			ctx.fill()
			i += 1.0

static func d_fog(ctx: Canvas2D, now: float) -> void:
	# Slow ground mist banks between the skyline and the lanes.
	var i: float = 0.0
	while i < 9.0:
		var span: float = WORLD_W + 400.0
		var x: float = (fmod((i * 271.0) + (now * (0.006 + (i * 0.0015))), span)) - 200.0
		var y: float = (HORIZON + 6.0) + ((fmod(i, 3.0)) * 14.0)
		var fg: VecCanvas.Grad = ctx.radial_gradient(x, y, 4.0, x, y, 170.0)
		fg.add_stop(0.0, Canvas2D.rgba(120, 130, 150, 0.10))
		fg.add_stop(1.0, Canvas2D.rgba(120, 130, 150, 0))
		ctx.fill_style = fg
		ctx.save()
		ctx.translate(x, y)
		ctx.scale(1.0, 0.22)
		ctx.translate(-x, -y)
		ctx.fill_rect(x - 170.0, y - 170.0, 340.0, 340.0)
		ctx.restore()
		i += 1.0

static func d_embers(ctx: Canvas2D, now: float, cam_x: float) -> void:
	# Screen-space ash and embers blowing across the battlefield.
	ctx.save()
	ctx.translate(cam_x, 0.0)
	var i: float = 0.0
	while i < 46.0:
		var seed: float = i * 97.13
		var t: float = fmod((now / (7000.0 + ((fmod(i, 7.0)) * 900.0))) + (fmod(seed, 1.0)), 1.0)
		var x: float = (((CW + 40.0) * (1.0 - t)) - 20.0) + (sin((t * 9.0) + i) * 14.0)
		var y: float = ((fmod(i * 53.0, GY + 60.0)) + (sin((t * 5.0) + (i * 0.7)) * 20.0)) - (t * 60.0)
		var ember: bool = (fmod(i, 5.0)) == 0.0
		ctx.fill_style = (Canvas2D.rgba(255, 140.0 + ((fmod(i, 3.0)) * 30.0), 60, 0.55 + (0.4 * sin((now / 120.0) + i))) if ember else Canvas2D.rgba(150, 145, 140, 0.35))
		ctx.fill_rect(x, y, (1.6 if ember else 1.2), (1.6 if ember else 1.2))
		i += 1.0
	ctx.restore()

static func d_bg(ctx: Canvas2D, cam_x: float = 0.0, now: float = 0.0) -> void:
	# The static layers are retained groups: drawn once, reused.
	ctx.save()
	ctx.translate(cam_x, 0.0)
	ctx.group("bg|sky", draw_sky)
	ctx.restore()
	ctx.save()
	ctx.translate(cam_x * (1.0 - 0.22) - 20.0, 0.0)
	ctx.group("bg|far", func(g: Canvas2D) -> void: draw_city(g, layer_w(0.22), 11.0, FAR))
	ctx.restore()
	ctx.save()
	ctx.translate(cam_x * (1.0 - CITY_FIRE_PARALLAX), 0.0)
	ctx.save()
	ctx.translate(-20.0, 0.0)
	ctx.group("bg|mid", func(g: Canvas2D) -> void: draw_city(g, layer_w(CITY_FIRE_PARALLAX), 23.0, MID))
	ctx.restore()
	d_plumes(ctx, now)
	ctx.restore()
	ctx.group("bg|ground", func(g: Canvas2D) -> void:
		draw_ground(g)
		# Decorations sit on the ground. Craters and blood draw first
		# (they're below entities), then back-lane scenery (wrecks /
		# rubble / lampposts / signs) so they read as far-background.
		# Only the wall side (x >= WX) gets decor: the area left of the
		# wall is Fort Omega's interior and stays clean. (React draws
		# the decor after the fog; it is static, so it lives in the
		# ground group here, under the fog.)
		for d: Dictionary in SIEGE_DECOR:
			if d["x"] > WX and (d["type"] == "crater" or d["type"] == "blood"):
				d_decor(g, d)
		for d: Dictionary in SIEGE_DECOR:
			if d["x"] > WX and d["type"] != "crater" and d["type"] != "blood":
				d_decor(g, d))
	d_fog(ctx, now)
	d_embers(ctx, now, cam_x)
	# Lane labels (faint)
	ctx.fill_style = Canvas2D.rgba(80, 80, 60, 0.28)
	ctx.font = "8px monospace"
	ctx.fill_text(I18n.t("FRONT"), WX + 6.0, GY + 12.0)
	ctx.fill_text(I18n.t("MID"), WX + 6.0, (GY + Js.g(World.LANES[1], "dy")) + 12.0)
	ctx.fill_text(I18n.t("BACK"), WX + 6.0, (GY + Js.g(World.LANES[2], "dy")) + 12.0)
