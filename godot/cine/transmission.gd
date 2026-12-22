class_name CineTransmission
## Transmission cinematic, waves 10 / 20 / 25 (port of
## src/render/transmission.js; lines and drops in data/transmissions.gd).

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)
const WORLD_W := float(World.WORLD_W)

# Returns the line that should be visible at offsetMs, or null.
static func current_line(t: Dictionary, offset_ms: float) -> Variant:
	var cur: Variant = null
	for l: Variant in Js.g(t["data"], "lines"):
		if offset_ms >= Js.g(l, "at"):
			cur = l
		else:
			break
	return cur

# Soft text-wrap into 2 lines max so very long callouts stay readable.
static func wrap_two(ctx: Canvas2D, text: String, max_w: float) -> Array:
	if ctx.measure_text(text) <= max_w:
		return [text]
	var words: Variant = Array(text.split(" "))
	var l1: String = ""
	var i: float = 0.0
	while i < len(words):
		var test: Variant = ((Canvas2D.s(l1) + " " + Canvas2D.s(Js.at(words, i))) if l1 else Js.at(words, i))
		if ctx.measure_text(test) <= max_w:
			l1 = test
		else:
			return [l1, " ".join(Js.slice(words, i))]
		i += 1.0
	return [l1]

# Transmission cinematic (waves 10 / 20 / 25).
# 
# Fort Omega at night fills the frame (same parallax city as the siege,
# dimmed), with a field-radio console in the top-left whose waveform
# pulses while Command speaks. When the drop starts a Black Hawk crosses
# the sky, releases a parachuted crate that lands in front of the wall
# with a dust burst, and the console logs it. Audio cues are scheduled
# here and drained by the game loop (t.soundQ).
const DROP_X := WX + 190.0

static func schedule_tx_audio(t: Dictionary, off: float) -> void:
	var data: Dictionary = t["data"]
	if not (Js.g(t, "_fired")):
		t["_fired"] = {}
	if not (Js.g(t, "soundQ")):
		t["soundQ"] = []
	var fire := func(k: Variant, cond: Variant, ev: Variant) -> void:
		if cond and not (Js.g(t, "_fired").has(k)):
			Js.g(t, "_fired")[k] = true
			Js.g(t, "soundQ").append(ev)
	
	fire.call("static", off > 0.0, {t = "staticStart", level = 0.8})
	var _t0: Array = Js.g(data, "lines")
	for i_i: int in len(_t0):
		var i: float = i_i
		var l: Variant = _t0[i_i]
		fire.call("sq" + Canvas2D.s(i), off >= (Js.g(l, "at") - 60.0), {t = "squelch"})
	if Js.type_of(Js.g(data, "dropAt")) == "number":
		fire.call("heliIn", off > (Js.g(data, "dropAt") - 1800.0), {t = "heliStart", intensity = 0.7})
		fire.call("heliOut", off > (Js.g(data, "dropAt") + 2600.0), {t = "heliStop"})
		fire.call("thud", off > (Js.nz(Js.g(data, "landAt"), Js.g(data, "dropAt") + 4000.0)), {t = "thud"})
	fire.call("staticOff", off > (Js.g(data, "durMs") - 600.0), {t = "staticStop"})

static func d_crate(ctx: Canvas2D, x: float, y: float, chute: float, now: float) -> void:
	if chute > 0.0:
		ctx.save()
		ctx.global_alpha = chute
		var sway: float = sin(now / 420.0) * 0.08
		ctx.translate(x, y)
		ctx.rotate(sway)
		# canopy
		var cg: VecCanvas.Grad = ctx.linear_gradient(0.0, -58.0, 0.0, -36.0)
		cg.add_stop(0.0, Color("#e6e2d4"))
		cg.add_stop(1.0, Color("#9a968a"))
		ctx.fill_style = cg
		ctx.begin_path()
		ctx.move_to(-26.0, -36.0)
		ctx.quad_to(-24.0, -62.0, 0.0, -64.0)
		ctx.quad_to(24.0, -62.0, 26.0, -36.0)
		ctx.quad_to(13.0, -42.0, 0.0, -38.0)
		ctx.quad_to(-13.0, -42.0, -26.0, -36.0)
		ctx.fill()
		ctx.stroke_style = Canvas2D.rgba(0, 0, 0, 0.5)
		ctx.line_width = 1.0
		ctx.stroke()
		ctx.stroke_style = Canvas2D.rgba(200, 200, 190, 0.7)
		ctx.line_width = 0.7
		var _t2: Array = [[-26.0, -36.0], [-9.0, -39.0], [9.0, -39.0], [26.0, -36.0]]
		for _t1_i: int in len(_t2):
			var px: Variant = _t2[_t1_i][0]
			var py: Variant = _t2[_t1_i][1]
			ctx.begin_path()
			ctx.move_to(px, py)
			ctx.line_to(px * 0.25, -8.0)
			ctx.stroke()
		ctx.restore()
	ctx.save()
	ctx.translate(x, y)
	var g: VecCanvas.Grad = ctx.linear_gradient(0.0, -10.0, 0.0, 8.0)
	g.add_stop(0.0, Color("#6a5228"))
	g.add_stop(1.0, Color("#3a2a10"))
	ctx.fill_style = Canvas2D.rgba(6, 6, 4, 0.9)
	ctx.fill_rect(-13.0, -11.0, 26.0, 20.0)
	ctx.fill_style = g
	ctx.fill_rect(-12.0, -10.0, 24.0, 18.0)
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.35)
	ctx.fill_rect(-12.0, -3.0, 24.0, 2.0)
	ctx.fill_rect(-1.0, -10.0, 2.0, 18.0)
	ctx.fill_style = Color("#d8b040")
	ctx.font = "bold 6px monospace"
	ctx.text_align = "center"
	ctx.fill_text("US ARMY", 0.0, 5.0)
	ctx.text_align = "left"
	ctx.restore()

static func d_transmission_scene(ctx: Canvas2D, t: Dictionary, now: float) -> void:
	var data: Dictionary = t["data"]
	var off: float = now - Js.g(t, "startedAt")
	schedule_tx_audio(t, off)
	# Fort Omega at night, dimmed so the radio UI reads on top.
	CineBg.d_bg(ctx, 0.0, now)
	CineBase.d_base(ctx, 300.0, 300.0, now)
	ctx.fill_style = Canvas2D.rgba(0, 6, 2, 0.45)
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Supply drop: helicopter pass + crate.
	if Js.type_of(Js.g(data, "dropAt")) == "number":
		var drop_at: Variant = Js.g(data, "dropAt")
		var land_at: Variant = Js.nz(Js.g(data, "landAt"), drop_at + 4000.0)
		var heli_t: float = (off - (drop_at - 1800.0)) / 4400.0
		if (heli_t > 0.0) and (heli_t < 1.0):
			var hx: float = -160.0 + ((CW + 320.0) * heli_t)
			var hy: float = 120.0 + (sin(heli_t * PI) * -18.0)
			CineEvac.d_helicopter(ctx, hx, hy, now, {engineGlow = true, doorOpen = (heli_t > 0.3) and (heli_t < 0.6)})
		if off >= drop_at:
			var p: float = minf(1.0, (off - drop_at) / maxf(800.0, land_at - drop_at))
			var start_x: float = -160.0 + ((CW + 320.0) * (1800.0 / 4400.0))
			var start_y: float = 132.0
			var ease: float = 1.0 - pow(1.0 - p, 1.6)
			var cx: float = start_x + ((DROP_X - start_x) * minf(1.0, p * 1.4))
			var cy: float = start_y + (((GY - 8.0) - start_y) * ease)
			d_crate(ctx, cx, cy, (1.0 if p < 1.0 else maxf(0.0, 1.0 - ((off - land_at) / 700.0))), now)
			if p >= 1.0:
				var dt: float = minf(1.0, (off - land_at) / 900.0)
				ctx.fill_style = Canvas2D.rgba(190, 170, 130, 0.45 * (1.0 - dt))
				ctx.begin_path()
				ctx.ellipse(DROP_X, GY + 2.0, 24.0 + (dt * 30.0), 5.0 + (dt * 3.0), 0.0, 0.0, TAU)
				ctx.fill()
				# Smoke marker the squad pops for the pick-up
				var i: float = 0.0
				while i < 6.0:
					var k: float = fmod((now / 1400.0) + (i / 6.0), 1.0)
					ctx.fill_style = Canvas2D.rgba(120, 200, 110, 0.25 * (1.0 - k))
					ctx.begin_path()
					ctx.arc((DROP_X + 18.0) + (k * 14.0), (GY - 4.0) - (k * 60.0), 4.0 + (k * 12.0), 0.0, TAU)
					ctx.fill()
					i += 1.0
	# Header band
	ctx.fill_style = Canvas2D.rgba(4, 12, 6, 0.88)
	ctx.fill_rect(0.0, 26.0, CW, 54.0)
	ctx.fill_style = Color("#22cc44")
	ctx.fill_rect(0.0, 26.0, CW, 1.5)
	ctx.fill_rect(0.0, 79.0, CW, 1.5)
	ctx.fill_style = Color("#22cc44")
	ctx.font = "bold 18px monospace"
	ctx.text_align = "center"
	ctx.fill_text(I18n.t(Js.g(data, "title")), CW / 2.0, 52.0)
	ctx.fill_style = Color("#88ee99")
	ctx.font = "11px monospace"
	ctx.fill_text(I18n.t("{sender} · DAY {n} · ENCRYPTED", {sender = I18n.t(Js.g(data, "sender")), n = Js.g(t, "wave")}), CW / 2.0, 70.0)
	if (fmod(floorf(off / 500.0), 2.0)) == 0.0:
		ctx.fill_style = Color("#dd2222")
		ctx.begin_path()
		ctx.arc(CW - 60.0, 48.0, 5.0, 0.0, TAU)
		ctx.fill()
		ctx.font = "bold 10px monospace"
		ctx.text_align = "left"
		ctx.fill_text("REC", CW - 50.0, 52.0)
	ctx.text_align = "left"
	# Field-radio console with live waveform
	var line: Variant = current_line(t, off)
	var since: float = (off - Js.g(line, "at") if line else 9999.0)
	var speaking: Variant = not (not (line)) and (since < minf(4200.0, 600.0 + (len(Js.g(line, "text")) * 55.0)))
	var px: float = 24.0
	var py: float = 94.0
	var pw: float = 300.0
	var ph: float = 86.0
	ctx.fill_style = Canvas2D.rgba(8, 16, 10, 0.9)
	ctx.fill_rect(px, py, pw, ph)
	ctx.stroke_style = Color("#2a6a34")
	ctx.line_width = 1.0
	ctx.stroke_rect(px + 0.5, py + 0.5, pw - 1.0, ph - 1.0)
	ctx.fill_style = Color("#6aaa70")
	ctx.font = "9px monospace"
	ctx.fill_text("CH 7 · 148.250 MHz", px + 8.0, py + 14.0)
	ctx.fill_text(("◉ RX" if speaking else "○ STBY"), (px + pw) - 52.0, py + 14.0)
	# signal bars
	var i: float = 0.0
	while i < 5.0:
		var on: bool = (i < (3.0 + floorf((sin(now / 90.0) + 1.0) * 1.1)) if speaking else i < 2.0)
		ctx.fill_style = (Color("#44dd66") if on else Color("#1a3a20"))
		ctx.fill_rect(((px + pw) - 92.0) + (i * 6.0), ((py + 14.0) - (i * 2.0)) - 3.0, 4.0, (i * 2.0) + 3.0)
		i += 1.0
	ctx.save()
	ctx.begin_path()
	ctx.rect(px + 6.0, py + 20.0, pw - 12.0, ph - 26.0)
	ctx.clip()
	ctx.stroke_style = Canvas2D.rgba(40, 120, 60, 0.25)
	ctx.line_width = 0.5
	var gx: float = px + 6.0
	while gx < (px + pw):
		ctx.begin_path()
		ctx.move_to(gx, py + 20.0)
		ctx.line_to(gx, py + ph)
		ctx.stroke()
		gx += 16.0
	var wf_y: float = (py + 20.0) + ((ph - 26.0) / 2.0)
	ctx.stroke_style = (Color("#44ee66") if speaking else Color("#1e5a28"))
	ctx.line_width = 1.6
	ctx.shadow_color = Color("#44ee66")
	ctx.shadow_blur = (6.0 if speaking else 0.0)
	ctx.begin_path()
	var x: float = px + 6.0
	while x < ((px + pw) - 6.0):
		var amp: float = (((sin((x * 0.09) + (now * 0.02)) * 12.0) + (sin((x * 0.23) + (now * 0.031)) * 6.0)) * (0.6 + (0.4 * sin(now / 130.0))) if speaking else sin((x * 0.05) + (now * 0.004)) * 1.5)
		if x == (px + 6.0):
			ctx.move_to(x, wf_y + amp)
		else:
			ctx.line_to(x, wf_y + amp)
		x += 2.0
	ctx.stroke()
	ctx.restore()
	if (Js.type_of(Js.g(data, "dropAt")) == "number") and (off >= Js.g(data, "dropAt")):
		var landed: bool = off >= (Js.nz(Js.g(data, "landAt"), Js.g(data, "dropAt") + 4000.0))
		ctx.fill_style = (Color("#88ee99") if landed else Color("#ffcc66"))
		ctx.font = "bold 10px monospace"
		ctx.fill_text((I18n.t("◆ CRATE ON THE GROUND") if landed else I18n.t("◇ SUPPLY DROP INBOUND")), px + 8.0, (py + ph) + 16.0)
	# Subtitle band
	if line:
		ctx.font = "14px monospace"
		ctx.text_align = "center"
		var wrapped: Variant = wrap_two(ctx, I18n.t(Js.g(line, "text")), CW - 120.0)
		var band_h: float = 32.0 + (len(wrapped) * 18.0)
		var by: float = (CH - 110.0) - ((len(wrapped) - 1.0) * 18.0)
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.8)
		ctx.fill_rect(40.0, by, CW - 80.0, band_h)
		ctx.stroke_style = Color("#22cc44")
		ctx.line_width = 1.0
		ctx.stroke_rect(40.5, by + 0.5, CW - 81.0, band_h - 1.0)
		ctx.fill_style = Color("#ff8866")
		ctx.font = "bold 10px monospace"
		ctx.fill_text(("◯ " + Canvas2D.s(I18n.t(Js.g(line, "speaker")))), CW / 2.0, by + 14.0)
		ctx.fill_style = Color("#fff")
		ctx.font = "13px monospace"
		# Typewriter reveal, like text coming over the wire.
		var chars: float = floorf(since / 28.0)
		var left: Variant = chars
		var _t3: Array = wrapped
		for i_i: int in len(_t3):
			i = i_i
			var w: Variant = _t3[i_i]
			var shown: Variant = Js.slice(w, 0.0, maxf(0.0, left))
			left -= len(w) + 1.0
			ctx.fill_text(shown, CW / 2.0, (by + 34.0) + (i * 18.0))
		ctx.text_align = "left"
	# Progress bar + skip hint
	var t01: float = minf(1.0, off / Js.g(data, "durMs"))
	ctx.fill_style = Color("#0a1410")
	ctx.fill_rect(40.0, CH - 26.0, CW - 80.0, 4.0)
	ctx.fill_style = Color("#22cc44")
	ctx.fill_rect(40.0, CH - 26.0, (CW - 80.0) * t01, 4.0)
	ctx.fill_style = Color("#9a9")
	ctx.font = "10px monospace"
	ctx.text_align = "center"
	ctx.fill_text(I18n.t("[SPACE / TAP] to skip"), CW / 2.0, CH - 12.0)
	ctx.text_align = "left"



static func draw(st: CineStage, state: Dictionary, now: float) -> void:
	d_transmission_scene(st.hud, state, now)
