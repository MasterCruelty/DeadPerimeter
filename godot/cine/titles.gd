class_name CineTitles
## Lettering of the cinematics, on the stage's hud: letterbox, progress,
## SKIP, place and date captions, spoken quotes, title cards and the
## game's own stencilled logo.

const CW := float(World.CW)
const CH := float(World.CH)
const BAR := 38.0
const PALE := Color("#e9ecdf")


## How far the bars have closed in: the world is not drawn under them.
static var bar_h: float = 0.0

## The black bars; they close in during the first moments.
static func letterbox(g: Canvas2D, elapsed: float, bar: float = BAR) -> void:
	var h := bar * CineAir.ease_out(elapsed / 900.0, 3.0)
	if not g.dry:
		bar_h = h
	g.fill_style = Color.BLACK
	g.fill_rect(0.0, 0.0, CW, h)
	g.fill_rect(0.0, CH - h, CW, h)


static func progress(g: Canvas2D, k: float, col: Color) -> void:
	g.fill_style = Color(1, 1, 1, 0.07)
	g.fill_rect(24.0, CH - 14.0, CW - 48.0, 1.5)
	g.fill_style = col
	g.fill_rect(24.0, CH - 14.0, (CW - 48.0) * clampf(k, 0.0, 1.0), 1.5)


## SKIP in the top bar; `state` gets the rectangle that takes the click.
static func skip_button(g: Canvas2D, state: Dictionary, r: Rect2 = Rect2(CW - 98.0, 8.0, 80.0, 22.0)) -> void:
	g.fill_style = Color(0.02, 0.03, 0.02, 0.7)
	g.fill_rect(r.position.x, r.position.y, r.size.x, r.size.y)
	g.stroke_style = Color(C.acc, 0.45)
	g.line_width = 1.0
	g.stroke_rect(r.position.x + 0.5, r.position.y + 0.5, r.size.x - 1.0, r.size.y - 1.0)
	g.fill_style = C.acc
	g.font = "bold 11px monospace"
	g.text_align = "center"
	g.fill_text(I18n.t("SKIP →"), r.position.x + r.size.x / 2.0, r.position.y + 15.0)
	g.text_align = "left"
	state["_skipBtn"] = {x = r.position.x, y = r.position.y, w = r.size.x, h = r.size.y}


const EVAC_SKIP := Rect2(CW - 96.0, CH - 30.0, 80.0, 22.0)


## Over the dark of an opening: SKIP (or its line) from the first frame,
## and past WAIT_QUIET a receiver looking for the station.
const WAIT_QUIET := 400.0

static func waiting(g: Canvas2D, cine_name: String, state: Dictionary, ms: float) -> void:
	match cine_name:
		"transmission": text(g, I18n.t("[SPACE / TAP] to skip"), CW / 2.0, CH - 22.0, 10.0, Color("#93a593"), 1.0, "center", 0.0, false)
		"extraction": text(g, I18n.t("[SPACE / TAP] to continue"), CW / 2.0, CH - 20.0, 10.0, Color("#8c8c84"), 1.0, "center", 0.0, false)
		"evac": skip_button(g, state, EVAC_SKIP)
		_: skip_button(g, state)
	if ms > WAIT_QUIET:
		tuning(g, ms - WAIT_QUIET)


static func tuning(g: Canvas2D, ms: float) -> void:
	var a := minf(1.0, ms / 250.0)
	var w := 300.0
	var x0 := (CW - w) / 2.0
	var y := CH / 2.0
	var col := Color("#3fe06a")
	# The needle hunts up and down the dial and settles for a moment.
	var u := 0.5 + 0.42 * sin(ms / 620.0) * cos(ms / 1370.0)
	g.fill_style = Color(col, 0.30 * a)
	for i in 41:
		var h := 9.0 if i % 10 == 0 else 6.0 if i % 5 == 0 else 3.5
		g.fill_rect(x0 + i * w / 40.0 - 0.5, y + 30.0 - h, 1.0, h)
	g.fill_rect(x0, y + 30.0, w, 1.0)
	g.fill_style = Color("#ff8a5c", 0.95 * a)
	g.fill_rect(x0 + u * w - 0.8, y + 14.0, 1.6, 20.0)
	# What it hears: noise, a voice near the station.
	var near := clampf(1.0 - absf(u - 0.62) / 0.13, 0.0, 1.0)
	var f := int(ms / 40.0)
	g.stroke_style = Color(col, a * (0.55 + 0.45 * near))
	g.line_width = 1.3
	g.begin_path()
	for i in 76:
		var t := i / 75.0
		var s := sin(t * PI)
		var v := (CineAir.rnd(i, f) - 0.5) * 13.0 * (1.0 - near) + sin(t * 46.0 + ms / 70.0) * sin(t * 9.0 - ms / 240.0) * 17.0 * near
		if i == 0:
			g.move_to(x0, y - 8.0)
		else:
			g.line_to(x0 + t * w, y - 8.0 + v * s)
	g.stroke()


static func black(g: Canvas2D, a: float, col: Color = Color.BLACK) -> void:
	if a <= 0.0:
		return
	g.fill_style = Color(col, minf(1.0, a))
	g.fill_rect(0.0, 0.0, CW, CH)


## Text with a soft shadow so it reads on any picture.
static func text(g: Canvas2D, s: String, x: float, y: float, size: float, col: Color, a: float, align: String = "left", spacing: float = 0.0, bold: bool = true) -> void:
	if a <= 0.0:
		return
	g.save()
	g.font = "%s%spx monospace" % ["bold " if bold else "", Canvas2D.s(size)]
	g.text_align = align
	g.letter_spacing = spacing
	g.global_alpha = a
	g.fill_style = Color(0, 0, 0, 0.75)
	g.fill_text(s, x + 1.0, y + 1.0)
	g.shadow_color = Color.BLACK
	g.shadow_blur = 5.0
	g.fill_style = col
	g.fill_text(s, x, y)
	g.shadow_blur = 0.0
	g.letter_spacing = 0.0
	g.restore()


## Place, date, order: a rule draws itself under the top bar, the line
## opens from it and the second line types in. `t` = ms since it began,
## `dur` = how long it stays.
static func caption(g: Canvas2D, head: String, sub: String, col: Color, sub_col: Color, t: float, dur: float) -> void:
	var out := clampf((dur - t) / 420.0, 0.0, 1.0)
	if t < 0.0 or out <= 0.0:
		return
	var x := 38.0
	var y := 82.0
	var w := 0.0
	g.font = "bold 17px monospace"
	g.letter_spacing = 2.0
	w = g.measure_text(head)
	g.letter_spacing = 0.0
	var k := CineAir.ease_out(t / 620.0, 3.0)
	# A shade behind, so bright skies do not eat the words.
	var sh := g.linear_gradient(0.0, 0.0, w + 180.0, 0.0)
	sh.add_stop(0.0, Color(0, 0, 0, 0.55 * out * k))
	sh.add_stop(1.0, Color(0, 0, 0, 0.0))
	g.fill_style = sh
	g.fill_rect(0.0, y - 28.0, w + 180.0, 60.0)
	g.fill_style = Color(col, 0.95 * out)
	g.fill_rect(x - 12.0, y - 15.0, 3.0, 40.0 * k)
	text(g, head, x + 12.0 * (1.0 - k), y, 17.0, PALE.lerp(col, 0.35), clampf((t - 120.0) / 380.0, 0.0, 1.0) * out, "left", 2.0)
	var n := int((t - 480.0) / 16.0)
	if n > 0:
		text(g, sub.substr(0, n), x, y + 20.0, 11.0, sub_col, out, "left", 0.8)


## Something said over the picture, low and centred, with who or what
## under it.
static func quote(g: Canvas2D, line: String, sub: String, col: Color, sub_col: Color, t: float, dur: float) -> void:
	var a := clampf(minf(t / 350.0, (dur - t) / 400.0), 0.0, 1.0)
	if a <= 0.0:
		return
	var y := CH - 82.0
	var sh := g.linear_gradient(0.0, y - 40.0, 0.0, CH - BAR)
	sh.add_stop(0.0, Color(0, 0, 0, 0.0))
	sh.add_stop(1.0, Color(0, 0, 0, 0.62 * a))
	g.fill_style = sh
	g.fill_rect(0.0, y - 40.0, CW, CH - BAR - y + 40.0)
	text(g, line, CW / 2.0, y, 16.0, col, a, "center", 0.6)
	text(g, sub, CW / 2.0, y + 22.0, 11.0, sub_col, a * clampf((t - 500.0) / 400.0, 0.0, 1.0), "center", 1.0, false)


static func wrap_lines(g: Canvas2D, s: String, max_w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var l := ""
	for w in s.split(" "):
		var t := w if l == "" else l + " " + w
		if l != "" and g.measure_text(t) > max_w:
			out.append(l)
			l = w
		else:
			l = t
	if l != "":
		out.append(l)
	return out


## A line on the radio: who speaks, then the words as they come over the
## wire. `t` = ms since it began; bottom: where the last line stands.
static func radio_line(g: Canvas2D, who: String, line: String, col: Color, t: float, a: float, bottom: float = CH - 62.0, x0: float = 90.0, x1: float = CW - 90.0) -> void:
	if a <= 0.0:
		return
	g.font = "bold 14px monospace"
	var lines := wrap_lines(g, line, x1 - x0 - 40.0)
	var h := 26.0 + lines.size() * 19.0
	var y := bottom - h
	var mid := (x0 + x1) / 2.0
	var sh := g.linear_gradient(x0, 0.0, x1, 0.0)
	sh.add_stop(0.0, Color(0, 0, 0, 0.0))
	sh.add_stop(0.18, Color(0.01, 0.015, 0.015, 0.58 * a))
	sh.add_stop(0.82, Color(0.01, 0.015, 0.015, 0.58 * a))
	sh.add_stop(1.0, Color(0, 0, 0, 0.0))
	g.fill_style = sh
	g.fill_rect(x0, y - 6.0, x1 - x0, h + 12.0)
	var rule := g.linear_gradient(x0, 0.0, x1, 0.0)
	rule.add_stop(0.0, Color(col, 0.0))
	rule.add_stop(0.5, Color(col, 0.85 * a))
	rule.add_stop(1.0, Color(col, 0.0))
	g.fill_style = rule
	g.fill_rect(x0, y - 6.0, x1 - x0, 1.2)
	text(g, who, mid, y + 10.0, 10.0, col, a, "center", 2.0)
	var left := int(t / 28.0)
	for i in lines.size():
		# Every line keeps its place while it is typed.
		g.font = "bold 14px monospace"
		var lx := mid - g.measure_text(lines[i]) / 2.0
		text(g, lines[i].substr(0, maxi(0, left)), lx, y + 31.0 + i * 19.0, 14.0, Color("#f2f2ea"), a)
		left -= lines[i].length() + 1


## A headline in the middle of the picture with a rule and lines under
## it. rows = [[text, size, colour, from (ms)], ...]. `dirt`: scratched.
static func card(g: Canvas2D, title: String, y: float, size: float, col: Color, glow: Color, t: float, rows: Array, dirt: bool = true) -> void:
	if t <= 0.0:
		return
	var k := CineAir.ease_out(t / 1500.0, 2.6)
	var a := clampf(t / 700.0, 0.0, 1.0)
	g.save()
	g.font = "bold %spx monospace" % Canvas2D.s(size)
	g.text_align = "center"
	# The letters settle closer together as they come up.
	g.letter_spacing = lerpf(size * 0.34, size * 0.12, k)
	var fit := (CW - 90.0) / maxf(1.0, g.measure_text(title))
	if fit < 1.0:
		size = floorf(size * fit)
		g.font = "bold %spx monospace" % Canvas2D.s(size)
		g.letter_spacing = lerpf(size * 0.34, size * 0.12, k)
	var w := g.measure_text(title)
	g.global_alpha = a
	g.shadow_color = glow
	g.shadow_blur = size * 0.55
	g.fill_style = col
	g.fill_text(title, CW / 2.0, y)
	g.shadow_blur = 0.0
	g.letter_spacing = 0.0
	if dirt:
		# Wear cut through the letters: thin dark scratches.
		g.fill_style = Color(0.02, 0.015, 0.015, 0.62)
		for i in 26:
			var sx := CW / 2.0 - w / 2.0 + CineAir.rnd(i, 1) * w
			var sy := y - size * 0.72 * CineAir.rnd(i, 2)
			g.fill_rect(sx, sy, 6.0 + 34.0 * CineAir.rnd(i, 3), 0.6 + 0.7 * CineAir.rnd(i, 4))
	g.global_alpha = 1.0
	var r := w * 0.5 * CineAir.ease_out((t - 500.0) / 1100.0, 3.0)
	if r > 1.0:
		var rg := g.linear_gradient(CW / 2.0 - r, 0.0, CW / 2.0 + r, 0.0)
		rg.add_stop(0.0, Color(glow, 0.0))
		rg.add_stop(0.5, Color(glow, 0.95 * a))
		rg.add_stop(1.0, Color(glow, 0.0))
		g.fill_style = rg
		g.fill_rect(CW / 2.0 - r, y + size * 0.42, r * 2.0, 1.6)
	g.restore()
	for l: Array in rows:
		text(g, l[0], CW / 2.0, float(l[4]), l[1], l[2], clampf((t - float(l[3])) / 900.0, 0.0, 1.0), "center", float(l[1]) * 0.12, float(l[1]) > 11.0)


## A broken signal: torn bars and noise, k = 0..1.
static func glitch(g: Canvas2D, k: float, now: float, col: Color = Color("#8cffa8")) -> void:
	if k <= 0.0 or g.dry:
		return
	var f := int(now / 34.0)
	for i in int(6 + 26 * k):
		var y := CineAir.rnd(i, f) * CH
		var h := 1.0 + 22.0 * k * pow(CineAir.rnd(i, f + 1), 3.0)
		g.fill_style = Color(col.lerp(Color.BLACK, CineAir.rnd(i, f + 2)), 0.75 * k)
		g.fill_rect(CineAir.rnd(i, f + 3) * CW * 0.5 - 60.0, y, CW * (0.3 + 0.8 * CineAir.rnd(i, f + 4)), h)


# ── The logo ───────────────────────────────────────────────────────

const LW := 40.0
const LH := 58.0
const LOGO := "DEAD PERIMETER"
const LOGO_RECT := Rect2(-360, -56, 720, 112)

## Stencil letters on a 40 x 58 cell: polygons with the bridges a cut
## stencil needs.
const GLYPHS := {
	"D": [[0, 0, 11, 0, 11, 58, 0, 58], [14.5, 0, 28, 0, 38, 10, 38, 48, 28, 58, 14.5, 58, 14.5, 47, 23, 47, 27, 43, 27, 15, 23, 11, 14.5, 11]],
	"E": [[0, 0, 11, 0, 11, 58, 0, 58], [14.5, 0, 36, 0, 33, 11, 14.5, 11], [14.5, 23.5, 31, 23.5, 31, 34.5, 14.5, 34.5], [14.5, 47, 33, 47, 36, 58, 14.5, 58]],
	"A": [[13, 0, 18.2, 0, 18.2, 15, 11.4, 58, 0, 58], [21.8, 0, 27, 0, 40, 58, 28.6, 58, 21.8, 15], [15.2, 36, 24.8, 36, 26.4, 45.5, 13.6, 45.5]],
	"P": [[0, 0, 11, 0, 11, 58, 0, 58], [14.5, 0, 28, 0, 37, 9, 37, 27, 28, 36, 14.5, 36, 14.5, 25.5, 22.5, 25.5, 26, 22, 26, 14, 22.5, 10.5, 14.5, 10.5]],
	"R": [[0, 0, 11, 0, 11, 58, 0, 58], [14.5, 0, 28, 0, 37, 9, 37, 25, 29, 33, 14.5, 33, 14.5, 23, 22.5, 23, 26, 19.5, 26, 14, 22.5, 10.5, 14.5, 10.5], [14.5, 36.5, 26, 36.5, 39, 58, 26.5, 58, 14.5, 38.5]],
	"I": [[0, 0, 12, 0, 12, 27, 0, 27], [0, 30.5, 12, 30.5, 12, 58, 0, 58]],
	"M": [[0, 0, 10, 0, 10, 58, 0, 58], [13, 0, 17, 0, 23, 17, 29, 0, 33, 0, 33, 14, 26, 36, 20, 36, 13, 14], [36, 0, 46, 0, 46, 58, 36, 58]],
	"T": [[0, 0, 16, 0, 16, 11, 0, 11], [19, 0, 36, 0, 36, 11, 19, 11], [12, 14.5, 24, 14.5, 24, 58, 12, 58]],
}
const WIDTHS := {"I": 12.0, "M": 46.0, " ": 18.0}


## Painted steel letters, worn at the edges, with a trace of red behind.
static func paint_logo(p: Scenery.Pen) -> void:
	var gap := 9.0
	var total := -gap
	for ch in LOGO:
		total += float(WIDTHS.get(ch, LW - 1.0)) + gap
	var k := 690.0 / total
	p.glow(0, 6, 350, 52, Color(0.74, 0.10, 0.05, 0.34))
	p.save()
	p.at(-345, -LH * k / 2.0, k, k)
	var x := 0.0
	var i := 0
	for ch in LOGO:
		for part: Array in GLYPHS.get(ch, []):
			var pts := StreetArt._pts(part)
			for j in pts.size():
				pts[j].x += x
			var lift := pts.duplicate()
			for j in lift.size():
				lift[j] += Vector2(2.4, 3.0)
			p.poly(lift, Color(0.20, 0.02, 0.015))
			p.surf_poly(Scenery.CONCRETE, pts, Color("#f2efe0"), Vector2(i * 53, 0))
			var ring := pts.duplicate()
			ring.append(pts[0])
			p.path(ring, 0.9, Color(1, 1, 0.95, 0.55))
			i += 1
		x += float(WIDTHS.get(ch, LW - 1.0)) + gap
	# Chips and long scratches.
	for j in 90:
		var c := Vector2(CineAir.rnd(j, 1) * total, CineAir.rnd(j, 2) * LH)
		if j % 5 == 0:
			p.line(c.x, c.y, c.x + 26.0 + 30.0 * CineAir.rnd(j, 3), c.y - 5.0 + 8.0 * CineAir.rnd(j, 4), 0.7, Color(0.10, 0.03, 0.02, 0.75))
		else:
			p.ell(c.x, c.y, 0.7 + 2.0 * CineAir.rnd(j, 3), 0.5 + 1.1 * CineAir.rnd(j, 5), Color(0.13, 0.04, 0.03, 0.8), CineAir.rnd(j, 6) * 3.0)
	p.restore()


static func logo(st: CineStage, y: float, t: float, out: float = 1.0) -> void:
	var tex := st.texture("logo", LOGO_RECT, paint_logo, 1.0)
	if tex == null or t <= 0.0 or st.dry:
		return
	var a := clampf(t / 260.0, 0.0, 1.0) * out
	# It lands: a little too large, then in place.
	var s := 1.0 + 0.16 * pow(1.0 - clampf(t / 520.0, 0.0, 1.0), 3.0) + 0.012 * minf(1.0, t / 6000.0)
	var g := st.hud
	g.save()
	g.global_composite_operation = "premul"
	var r := Rect2(CW / 2.0 + LOGO_RECT.position.x * s, y + LOGO_RECT.position.y * s, LOGO_RECT.size.x * s, LOGO_RECT.size.y * s)
	g.draw_texture(tex, r, Color(1, 1, 1, a))
	g.restore()
