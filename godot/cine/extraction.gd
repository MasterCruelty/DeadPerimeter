class_name CineExtraction
## Ending cinematic (port of src/render/extraction.js), played after the
## vaccine campaign: LZ Bravo at dawn for gold / silver / bronze, the
## burning convoy on Highway 17 for a failure; both end on a title card.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)
const WORLD_W := float(World.WORLD_W)

# Ending cinematic, played after the vaccine campaign and before the
# stats screen. Depends on the outcome tier:
# 
#   gold / silver / bronze — LZ Bravo rooftop at dawn: the Black Hawk
#     is down on the pad, the survivors run aboard (the carrier holds
#     the glowing sample case when it was delivered), walkers spill out
#     of the stairwell as the chopper lifts off into the sunrise.
#   failure — Highway 17: the convoy's APC burns on the asphalt, the
#     vial lies shattered in a green puddle, walkers drift past while
#     Command calls a convoy that never answers.
# 
# Both end on a title card. Audio cues go to e.soundQ (drained by the
# game loop); radio lines go through speakRadio / chatter by the loop.
const SCRIPTS := {gold = [{at = 600.0, speaker = "Dustoff 2-1", pitch = "mid", text = "LZ Bravo, Dustoff Two-One. Wheels down, load them up!"}, {at = 4600.0, speaker = "Omega", pitch = "mid", text = "Sample secure. Everybody made it. Let's go home."}, {at = 9600.0, speaker = "Dustoff 2-1", pitch = "mid", text = "Lifting. Contacts on the roof, not our problem anymore."}, {at = 13800.0, speaker = "Command", pitch = "low", text = "Fort Omega, you did it. Broadcasting the formula on every channel."}], silver = [{at = 600.0, speaker = "Dustoff 2-1", pitch = "mid", text = "LZ Bravo, wheels down. Where is the rest of your team?"}, {at = 4600.0, speaker = "Omega", pitch = "mid", text = "This is all of us. The sample is intact."}, {at = 9600.0, speaker = "Dustoff 2-1", pitch = "mid", text = "Copy. Lifting off, hang on."}, {at = 13800.0, speaker = "Command", pitch = "low", text = "We have the formula. Their names will be remembered."}], bronze = [{at = 600.0, speaker = "Dustoff 2-1", pitch = "mid", text = "LZ Bravo, wheels down. Do you have the package?"}, {at = 4600.0, speaker = "Omega", pitch = "mid", text = "Negative. The sample is gone. Just get us out."}, {at = 9600.0, speaker = "Dustoff 2-1", pitch = "mid", text = "Copy. Lifting."}, {at = 13800.0, speaker = "Command", pitch = "low", text = "Understood, Omega. We will find another vault. Come home."}], failure = [{at = 900.0, speaker = "Command", pitch = "low", text = "Convoy Omega, this is Central Command. Respond."}, {at = 5600.0, speaker = "Command", pitch = "low", text = "Convoy Omega, do you copy? Report status."}, {at = 10400.0, speaker = "Command", pitch = "low", text = "No contact. Mark Highway 17 as lost."}, {at = 14200.0, speaker = "Command", pitch = "low", text = "All garrisons, this is Command. We need volunteers."}]}

const CARDS := {gold = {title = "VACCINE DELIVERED", sub = "Full extraction from LZ Bravo", color = Color("#f0c850")}, silver = {title = "VACCINE DELIVERED", sub = "At a heavy price", color = Color("#d8d8d8")}, bronze = {title = "EVACUATED", sub = "The sample was lost en route", color = Color("#d0905a")}, failure = {title = "CONVOY LOST", sub = "Fort Omega held. The road did not.", color = Color("#cc4030")}}

const EXTRACTION_DURATION := 21000.0

const CARD_AT := 16200.0

# Kept for the legacy wave-30 path (stale saves land on the gold script).
static var EXTRACTION_SCRIPT: Array = SCRIPTS["gold"]

## mkExtraction: the cinematic's params from the game state, the
## campaign result ({tier, survivors, vaccineDelivered}) and the party
## still standing (the crew drawn boarding).
static func mk(gs: Dictionary, result: Dictionary = {}, party: Array = []) -> Dictionary:
	var tier: String = result.get("tier", "gold") if not result.is_empty() else "gold"
	var alive: Array = party
	if party.is_empty():
		alive = (gs.get("soldiers", []) as Array).filter(func(s: Dictionary) -> bool: return s.get("state") != "dead")
	var crew: Array = []
	for i in mini(6, alive.size()):
		var s: Dictionary = alive[i]
		crew.append({
			name = s.get("name"), id = Js.nz(Js.nz(Js.nz(s.get("lookId"), s.get("origId")), s.get("id")), i),
			weapon = Js.or_(s.get("weapon"), "rifle"), jacket = s.get("jacket"),
			civilian = Js.truthy(s.get("civilian")), veteran = Js.truthy(s.get("veteran")), police = Js.truthy(s.get("police")),
			swat = Js.truthy(s.get("swat")), bandit = Js.truthy(s.get("bandit")),
		})
	return {
		startedAt = 0.0, lineIdx = 0, tier = tier, crew = crew,
		survivors = result["survivors"] if not result.is_empty() else alive.size() + (gs.get("reserve", []) as Array).size(),
		vaccine = Js.truthy(result.get("vaccineDelivered")) if not result.is_empty() else true,
		day = gs.get("day", 0), script = SCRIPTS.get(tier, SCRIPTS["gold"]), durMs = EXTRACTION_DURATION,
	}


static func mk_z(i: float, type_: String = "walker") -> Dictionary:
	var hp: float = (CineActors.ZTP.get(type_, CineActors.ZTP["walker"]) as Dictionary)["hp"]
	return {id = "ez" + Canvas2D.s(i), type = type_, hp = hp, maxHp = hp, state = "walk", facing = 1.0, walkPhase = i * 1.9,
		atkTimer = 0.0, hurtTimer = 0.0, deadAt = 0.0, activated = true}


static func schedule_audio(e: Dictionary, off: float) -> void:
	if not (Js.g(e, "_fired")):
		e["_fired"] = {}
	if not (Js.g(e, "soundQ")):
		e["soundQ"] = []
	var fire := func(k: Variant, cond: Variant, ev: Variant) -> void:
		if cond and not (Js.g(e, "_fired").has(k)):
			Js.g(e, "_fired")[k] = true
			Js.g(e, "soundQ").append(ev)
	
	fire.call("wind", off > 0.0, {t = "windStart", intensity = 0.6})
	var _t0: Array = Js.g(e, "script")
	for i_i: int in len(_t0):
		var i: float = i_i
		var l: Variant = _t0[i_i]
		fire.call("sq" + Canvas2D.s(i), off >= (Js.g(l, "at") - 60.0), {t = "squelch"})
	if Js.g(e, "tier") == "failure":
		fire.call("static", off > 0.0, {t = "staticStart", level = 0.9})
		fire.call("fire1", off > 300.0, {t = "crackle"})
		fire.call("fire2", off > 7000.0, {t = "crackle"})
		fire.call("g1", off > 3500.0, {t = "groan", zt = "walker"})
		fire.call("g2", off > 9000.0, {t = "groan", zt = "walker"})
		fire.call("staticOff", off > CARD_AT, {t = "staticStop"})
	else:
		fire.call("heli", off > 0.0, {t = "heliStart", intensity = 1.0})
		fire.call("g1", off > 6800.0, {t = "groan", zt = "walker"})
		fire.call("heliOff", off > 13800.0, {t = "heliStop"})
	fire.call("windOff", off > (EXTRACTION_DURATION - 400.0), {t = "windStop"})
	fire.call("sting", off > CARD_AT, {t = "titleSting"})

# Warm sunrise over the night city.
static func dawn(ctx: Canvas2D, k: float) -> void:
	var g: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, GY)
	g.add_stop(0.0, Canvas2D.rgba(40, 30, 70, 0.25 * k))
	g.add_stop(0.6, Canvas2D.rgba(220, 110, 60, 0.28 * k))
	g.add_stop(1.0, Canvas2D.rgba(255, 170, 90, 0.45 * k))
	ctx.fill_style = g
	ctx.fill_rect(0.0, 0.0, CW, GY)
	var sx: float = CW * 0.8
	var sy: float = (GY - 20.0) - (40.0 * k)
	var halo: VecCanvas.Grad = ctx.radial_gradient(sx, sy, 10.0, sx, sy, 220.0)
	halo.add_stop(0.0, Canvas2D.rgba(255, 220, 150, 0.55 * k))
	halo.add_stop(1.0, Canvas2D.rgba(255, 150, 80, 0))
	ctx.fill_style = halo
	ctx.fill_rect(sx - 220.0, sy - 220.0, 440.0, 440.0)

const ROOF := CH - 96.0

# rooftop surface (feet line)
const PAD_X := 560.0

static func d_rooftop(ctx: Canvas2D, now: float, k: float) -> void:
	# Slab with a front parapet edge.
	var g: VecCanvas.Grad = ctx.linear_gradient(0.0, ROOF - 30.0, 0.0, CH)
	g.add_stop(0.0, Color("#3a3836"))
	g.add_stop(0.3, Color("#2c2a28"))
	g.add_stop(1.0, Color("#151413"))
	ctx.fill_style = g
	ctx.fill_rect(0.0, ROOF - 30.0, CW, (CH - ROOF) + 30.0)
	ctx.fill_style = Canvas2D.rgba(255, 170, 100, 0.12 * k)
	ctx.fill_rect(0.0, ROOF - 30.0, CW, 3.0)
	ctx.stroke_style = Canvas2D.rgba(0, 0, 0, 0.35)
	ctx.line_width = 1.0
	var x: float = -40.0
	while x < CW:
		ctx.begin_path()
		ctx.move_to(x, ROOF - 28.0)
		ctx.line_to(x - 50.0, CH)
		ctx.stroke()
		x += 90.0
	# Helipad
	ctx.save()
	ctx.translate(PAD_X, ROOF + 6.0)
	ctx.scale(1.0, 0.22)
	ctx.stroke_style = Canvas2D.rgba(230, 200, 70, 0.75)
	ctx.line_width = 7.0
	ctx.begin_path()
	ctx.arc(0.0, 0.0, 130.0, 0.0, TAU)
	ctx.stroke()
	ctx.restore()
	ctx.fill_style = Canvas2D.rgba(235, 235, 225, 0.7)
	ctx.fill_rect(PAD_X - 34.0, ROOF - 1.0, 10.0, 14.0)
	ctx.fill_rect(PAD_X + 24.0, ROOF - 1.0, 10.0, 14.0)
	ctx.fill_rect(PAD_X - 24.0, ROOF + 4.0, 48.0, 4.0)
	# Edge lights blinking
	var i: float = 0.0
	while i < 6.0:
		var a: float = ((i / 6.0) * PI) * 2.0
		var on: bool = (fmod(floorf((now / 500.0) + i), 2.0)) == 0.0
		ctx.fill_style = (Canvas2D.rgba(120, 255, 140, 0.95) if on else Canvas2D.rgba(40, 90, 50, 0.8))
		ctx.begin_path()
		ctx.arc(PAD_X + (cos(a) * 140.0), (ROOF + 6.0) + (sin(a) * 30.0), 2.4, 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Stairwell hut (left) and AC units.
	ctx.fill_style = Color("#252321")
	ctx.fill_rect(30.0, ROOF - 120.0, 120.0, 100.0)
	ctx.fill_style = Color("#1a1817")
	ctx.fill_rect(22.0, ROOF - 128.0, 136.0, 10.0)
	ctx.fill_style = Color("#0c0b0a")
	ctx.fill_rect(70.0, ROOF - 92.0, 44.0, 72.0)
	ctx.fill_style = Canvas2D.rgba(255, 60, 40, 0.85)
	ctx.fill_rect(84.0, ROOF - 104.0, 16.0, 7.0)
	ctx.fill_style = Color("#2e2c2a")
	ctx.fill_rect(800.0, ROOF - 54.0, 70.0, 34.0)
	ctx.fill_rect(812.0, ROOF - 66.0, 46.0, 12.0)
	ctx.stroke_style = Color("#1a1918")
	ctx.line_width = 2.0
	x = 806.0
	while x < 866.0:
		ctx.begin_path()
		ctx.move_to(x, ROOF - 50.0)
		ctx.line_to(x, ROOF - 26.0)
		ctx.stroke()
		x += 8.0

static func d_sample_case(ctx: Canvas2D, x: float, y: float, now: float) -> void:
	var p: float = 0.7 + (0.3 * sin(now / 200.0))
	var gl: VecCanvas.Grad = ctx.radial_gradient(x, y, 1.0, x, y, 22.0)
	gl.add_stop(0.0, Canvas2D.rgba(120, 255, 140, 0.55 * p))
	gl.add_stop(1.0, Canvas2D.rgba(80, 255, 120, 0))
	ctx.fill_style = gl
	ctx.fill_rect(x - 22.0, y - 22.0, 44.0, 44.0)
	ctx.fill_style = Color("#c8ccd0")
	ctx.fill_rect(x - 7.0, y - 5.0, 14.0, 10.0)
	ctx.fill_style = Color("#5ae070")
	ctx.fill_rect(x - 5.0, y - 2.0, 10.0, 3.0)

static func d_l_z(ctx: Canvas2D, e: Dictionary, off: float, now: float) -> void:
	var k: float = minf(1.0, 0.35 + (off / 12000.0))
	CineBg.d_bg(ctx, 0.0, now)
	dawn(ctx, k)
	d_rooftop(ctx, now, k)
	# Helicopter: landed, then lifts off into the sunrise.
	var LIFT: float = 9800.0
	var HS: float = 2.3
	var rest_y: float = ROOF - 30.0
	var hx: Variant = PAD_X
	var hy: Variant = rest_y
	if off > LIFT:
		var t: float = (off - LIFT) / 1000.0
		hy = (rest_y - ((t * t) * 26.0)) - (t * 14.0)
		hx = PAD_X + ((pow(maxf(0.0, t - 1.2), 2.0)) * 70.0)
	# Rotor downwash dust while it's low.
	var low: float = maxf(0.0, 1.0 - ((rest_y - hy) / 160.0))
	if low > 0.0:
		var i: float = 0.0
		while i < 12.0:
			var ph: float = fmod((now / 700.0) + (i / 12.0), 1.0)
			var side: float = (1.0 if fmod(i, 2.0) else -1.0)
			ctx.fill_style = Canvas2D.rgba(150, 140, 125, (0.22 * low) * (1.0 - ph))
			ctx.begin_path()
			ctx.ellipse(PAD_X + (side * (40.0 + (ph * 200.0))), (ROOF + 4.0) - (ph * 10.0), 18.0 + (ph * 30.0), 6.0 + (ph * 6.0), 0.0, 0.0, TAU)
			ctx.fill()
			i += 1.0
	ctx.save()
	ctx.translate(hx, hy)
	ctx.scale(HS, HS)
	CineEvac.d_helicopter(ctx, 0.0, 0.0, now, {engineGlow = true, doorOpen = off < (LIFT + 600.0)})
	ctx.restore()
	# Survivors run from the stairwell to the open door and board.
	var door: float = PAD_X - 14.0
	var _t1: Array = Js.g(e, "crew")
	for i_i: int in len(_t1):
		var i: float = i_i
		var c: Variant = _t1[i_i]
		var start: float = 700.0 + (i * 650.0)
		if off < start:
			continue
		var x: float = 120.0 + ((off - start) * 0.11)
		if x >= door:
			continue
		# aboard
		ctx.save()
		ctx.translate(x, ROOF)
		ctx.scale(1.15, 1.15)
		CineActors.draw_soldier_body(ctx, Js.merge(c, {state = "walk", walkPhase = i * 1.3, facing = 1.0}), now * 1.35)
		ctx.restore()
		if (i == 0.0) and Js.g(e, "vaccine"):
			d_sample_case(ctx, x + 10.0, ROOF - 34.0, now)
	# Walkers stumble out of the stairwell after the last one is clear.
	var i: float = 0.0
	while i < 5.0:
		var start: float = 6600.0 + (i * 900.0)
		if off < start:
			i += 1.0
			continue
		var x: float = 95.0 + ((off - start) * 0.035)
		CineActors.sprite_at(CineActors.d_zombie, ctx, mk_z(i, ("runner" if i == 3.0 else "walker")), minf(x, door - 120.0), ROOF, 1.15, now)
		i += 1.0

static func d_wreck(ctx: Canvas2D, x: float, y: float, now: float) -> void:
	# Burnt APC hull on its side-ish, wheels gone.
	var hg: VecCanvas.Grad = ctx.linear_gradient(0.0, y - 56.0, 0.0, y)
	hg.add_stop(0.0, Color("#3e3426"))
	hg.add_stop(0.25, Color("#23211b"))
	hg.add_stop(1.0, Color("#0c0c0a"))
	ctx.fill_style = hg
	ctx.stroke_style = Color("#060605")
	ctx.line_width = 2.0
	ctx.begin_path()
	ctx.move_to(x - 96.0, y - 4.0)
	ctx.line_to(x - 84.0, y - 50.0)
	ctx.line_to(x + 36.0, y - 58.0)
	ctx.line_to(x + 98.0, y - 32.0)
	ctx.line_to(x + 92.0, y - 4.0)
	ctx.close_path()
	ctx.fill()
	ctx.stroke()
	# Hatch, vision slits and a scorched star.
	ctx.fill_style = Color("#1a1a16")
	ctx.fill_rect(x - 60.0, y - 48.0, 70.0, 14.0)
	ctx.fill_style = Color("#060606")
	ctx.fill_rect(x + 50.0, y - 40.0, 22.0, 4.0)
	ctx.fill_rect(x - 76.0, y - 32.0, 14.0, 4.0)
	ctx.fill_style = Canvas2D.rgba(200, 200, 190, 0.25)
	ctx.font = "bold 18px monospace"
	ctx.text_align = "center"
	ctx.fill_text("★", x + 10.0, y - 16.0)
	ctx.text_align = "left"
	# Bent turret barrel.
	ctx.stroke_style = Color("#151513")
	ctx.line_width = 5.0
	ctx.begin_path()
	ctx.move_to(x - 20.0, y - 52.0)
	ctx.quad_to(x + 20.0, y - 66.0, x + 50.0, y - 58.0)
	ctx.stroke()
	ctx.fill_style = Color("#0a0a09")
	var _t3: Array = [-62.0, -20.0, 30.0, 66.0]
	for _t2_i: int in len(_t3):
		var wx: Variant = _t3[_t2_i]
		ctx.begin_path()
		ctx.arc(x + wx, y - 2.0, 11.0, 0.0, TAU)
		ctx.fill()
	ctx.fill_style = Canvas2D.rgba(120, 40, 10, 0.5)
	ctx.fill_rect(x - 40.0, y - 40.0, 50.0, 10.0)
	# Flames
	var i: float = 0.0
	while i < 7.0:
		var fx: float = (x - 50.0) + (i * 16.0)
		var h: float = (26.0 + (16.0 * sin((now / 90.0) + (i * 1.7)))) + ((fmod(i, 3.0)) * 8.0)
		var g: VecCanvas.Grad = ctx.linear_gradient(0.0, (y - 50.0) - h, 0.0, y - 44.0)
		g.add_stop(0.0, Canvas2D.rgba(255, 220, 120, 0))
		g.add_stop(0.4, Canvas2D.rgba(255, 150, 40, 0.9))
		g.add_stop(1.0, Canvas2D.rgba(255, 80, 20, 0.95))
		ctx.fill_style = g
		ctx.begin_path()
		ctx.move_to(fx - 8.0, y - 44.0)
		ctx.quad_to(fx, (y - 50.0) - h, fx + 8.0, y - 44.0)
		ctx.fill()
		i += 1.0
	# Smoke column
	i = 0.0
	while i < 8.0:
		var ph: float = fmod((now / 2400.0) + (i / 8.0), 1.0)
		ctx.fill_style = Canvas2D.rgba(30, 28, 26, 0.45 * (1.0 - ph))
		ctx.begin_path()
		ctx.arc(((x - 10.0) + (ph * 60.0)) + (sin(i) * 10.0), (y - 70.0) - (ph * 260.0), 18.0 + (ph * 40.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	var fl: VecCanvas.Grad = ctx.radial_gradient(x - 10.0, y - 50.0, 10.0, x - 10.0, y - 50.0, 200.0)
	fl.add_stop(0.0, Canvas2D.rgba(255, 120, 40, 0.22 + (0.06 * sin(now / 70.0))))
	fl.add_stop(1.0, Canvas2D.rgba(255, 90, 30, 0))
	ctx.fill_style = fl
	ctx.fill_rect(x - 210.0, y - 250.0, 400.0, 300.0)

static func d_highway(ctx: Canvas2D, e: Dictionary, off: float, now: float) -> void:
	# Frame the road well past the fort, like the siege camera would.
	var cam: float = 0.0
	ctx.save()
	ctx.translate(-340.0, 0.0)
	CineBg.d_bg(ctx, 340.0, now)
	ctx.restore()
	ctx.fill_style = Canvas2D.rgba(6, 4, 10, 0.25)
	ctx.fill_rect(0.0, 0.0, CW, CH)
	d_wreck(ctx, 600.0 - cam, GY + 14.0, now)
	# Shattered vial in a green puddle.
	var vx: float = 420.0 - cam
	var vy: float = GY + 22.0
	var p: float = 0.7 + (0.3 * sin(now / 300.0))
	var pg: VecCanvas.Grad = ctx.radial_gradient(vx, vy, 2.0, vx, vy, 40.0)
	pg.add_stop(0.0, Canvas2D.rgba(90, 255, 120, 0.45 * p))
	pg.add_stop(1.0, Canvas2D.rgba(60, 220, 90, 0))
	ctx.fill_style = pg
	ctx.begin_path()
	ctx.ellipse(vx, vy, 40.0, 9.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#c8ccd0")
	ctx.fill_rect(vx - 14.0, vy - 5.0, 14.0, 9.0)
	ctx.fill_style = Canvas2D.rgba(180, 255, 190, 0.8)
	var _t5: Array = [[6.0, -2.0], [10.0, 1.0], [14.0, -1.0]]
	for _t4_i: int in len(_t5):
		var dx: Variant = _t5[_t4_i][0]
		var dy: Variant = _t5[_t4_i][1]
		ctx.fill_rect(vx + dx, vy + dy, 2.0, 1.0)
	# Walkers drifting past the wreck, oblivious.
	var i: float = 0.0
	while i < 6.0:
		var x: float = (((CW + 40.0) + (i * 150.0)) - (off * (0.03 + ((fmod(i, 3.0)) * 0.008)))) - cam
		if (x < -60.0) or (x > (CW + 60.0)):
			i += 1.0
			continue
		CineActors.sprite_at(CineActors.d_zombie, ctx, Js.merge(mk_z(i, ("tank" if i == 4.0 else "walker")), {facing = -1.0}), x, (GY + 30.0) + ((fmod(i, 3.0)) * 8.0), 1.0, now)
		i += 1.0

static func wrap_lines(ctx: Canvas2D, text: String, max_w: float) -> Array:
	var words: Variant = Array(text.split(" "))
	var out: Array = []
	var l: String = ""
	for w: Variant in words:
		var t: Variant = ((Canvas2D.s(l) + " " + Canvas2D.s(w)) if l else w)
		if (ctx.measure_text(t) > max_w) and l:
			out.append(l)
			l = w
		else:
			l = t
	if l:
		out.append(l)
	return out

static func d_extraction_scene(ctx: Canvas2D, e: Dictionary, now: float) -> void:
	var off: float = now - Js.g(e, "startedAt")
	schedule_audio(e, off)
	ctx.save()
	ctx.clear_rect(0.0, 0.0, CW, CH)
	if Js.g(e, "tier") == "failure":
		d_highway(ctx, e, off, now)
	else:
		d_l_z(ctx, e, off, now)
	# Letterbox + location tag.
	ctx.fill_style = Color("#000")
	ctx.fill_rect(0.0, 0.0, CW, 34.0)
	ctx.fill_rect(0.0, CH - 34.0, CW, 34.0)
	if off < 4200.0:
		ctx.global_alpha = minf(minf(1.0, off / 500.0), (4200.0 - off) / 600.0)
		ctx.fill_style = Color("#d8d8c8")
		ctx.font = "bold 13px monospace"
		ctx.text_align = "left"
		ctx.fill_text((I18n.t("HIGHWAY 17 · 05:41") if Js.g(e, "tier") == "failure" else I18n.t("LZ BRAVO · ROOFTOP · 05:52")), 24.0, 58.0)
		ctx.fill_style = Color("#9a9a8a")
		ctx.font = "10px monospace"
		ctx.fill_text(I18n.t("DAY {day} · OPERATION VACCINE", {day = Js.g(e, "day")}), 24.0, 74.0)
		ctx.global_alpha = 1.0
	# Radio subtitle with typewriter reveal.
	var cur: Variant = null
	for l: Variant in Js.g(e, "script"):
		if off >= Js.g(l, "at"):
			cur = l
		else:
			break
	if (cur and (off < (Js.g(cur, "at") + 4200.0))) and (off < CARD_AT):
		var since: float = off - Js.g(cur, "at")
		var col: Color = (Color("#ff9a70") if Js.g(cur, "speaker") == "Command" else (Color("#8aff8a") if Js.g(cur, "speaker") == "Omega" else Color("#9ad0ff")))
		ctx.font = "13px monospace"
		var lines: Variant = wrap_lines(ctx, I18n.t(Js.g(cur, "text")), CW - 160.0)
		var bh: float = 30.0 + (len(lines) * 18.0)
		var by: float = (CH - 46.0) - bh
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.72)
		ctx.fill_rect(60.0, by, CW - 120.0, bh)
		ctx.stroke_style = col
		ctx.line_width = 1.0
		ctx.stroke_rect(60.5, by + 0.5, CW - 121.0, bh - 1.0)
		ctx.text_align = "center"
		ctx.fill_style = col
		ctx.font = "bold 10px monospace"
		ctx.fill_text(("◉ " + Canvas2D.s(I18n.t(Js.g(cur, "speaker")).to_upper())), CW / 2.0, by + 15.0)
		ctx.fill_style = Color("#f0f0e8")
		ctx.font = "13px monospace"
		var left: float = floorf(since / 28.0)
		var _t6: Array = lines
		for i_i: int in len(_t6):
			var i: float = i_i
			var ln: Variant = _t6[i_i]
			ctx.fill_text(Js.slice(ln, 0.0, maxf(0.0, left)), CW / 2.0, (by + 34.0) + (i * 18.0))
			left -= len(ln) + 1.0
	# Title card.
	if off > CARD_AT:
		var a: float = minf(1.0, (off - CARD_AT) / 1200.0)
		var card: Variant = Js.or_(Js.at(CARDS, Js.g(e, "tier")), Js.g(CARDS, "gold"))
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.82 * a)
		ctx.fill_rect(0.0, 0.0, CW, CH)
		ctx.global_alpha = a
		ctx.text_align = "center"
		ctx.fill_style = Js.g(card, "color")
		ctx.font = "bold 34px monospace"
		ctx.fill_text(I18n.t(Js.g(card, "title")), CW / 2.0, (CH / 2.0) - 14.0)
		ctx.fill_style = Color("#c8c8b8")
		ctx.font = "13px monospace"
		ctx.fill_text(I18n.t(Js.g(card, "sub")), CW / 2.0, (CH / 2.0) + 14.0)
		var a2: float = minf(1.0, maxf(0.0, ((off - CARD_AT) - 1200.0) / 900.0))
		ctx.global_alpha = a2
		ctx.fill_style = Color("#8a8a7a")
		ctx.font = "11px monospace"
		ctx.fill_text((I18n.t("FORT OMEGA · 30 WAVES HELD · {n} SURVIVOR", {n = Js.g(e, "survivors")}) if Js.g(e, "survivors") == 1.0 else I18n.t("FORT OMEGA · 30 WAVES HELD · {n} SURVIVORS", {n = Js.g(e, "survivors")})), CW / 2.0, (CH / 2.0) + 44.0)
		ctx.global_alpha = 1.0
	# Progress + skip hint.
	var t01: float = minf(1.0, off / Js.g(e, "durMs"))
	ctx.fill_style = Color("#14141c")
	ctx.fill_rect(40.0, CH - 22.0, CW - 80.0, 3.0)
	ctx.fill_style = Js.g(Js.or_(Js.at(CARDS, Js.g(e, "tier")), Js.g(CARDS, "gold")), "color")
	ctx.fill_rect(40.0, CH - 22.0, (CW - 80.0) * t01, 3.0)
	ctx.fill_style = Color("#888")
	ctx.font = "10px monospace"
	ctx.text_align = "center"
	ctx.fill_text(I18n.t("[SPACE / TAP] to continue"), CW / 2.0, CH - 8.0)
	ctx.text_align = "left"
	ctx.restore()



static func draw(st: CineStage, state: Dictionary, now: float) -> void:
	d_extraction_scene(st.hud, state, now)
