class_name CineEvac
## Helicopter evac cinematic (port of src/render/evac.js): the Black
## Hawk comes in over Fort Omega, the civilians climb aboard and it
## leaves. dHelicopter is shared with the transmission and the
## extraction.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)
const WORLD_W := float(World.WORLD_W)

# Animation total duration in ms. Split into three phases.
const EVAC_DURATION := 5400.0

const PHASE_ARRIVE := 1500.0

# 0 – 1500 ms
const PHASE_BOARD := 4000.0

# 1500 – 4000 ms (civilians climb)
# Phase LEAVE: 4000 – 5400 ms
# Hover x-position above Fort Omega (centred over the wall + a bit out)
const HOVER_X := WX + 50.0

const HOVER_Y := GY - 130.0

# Procedural UH-60 Black Hawk silhouette: cockpit on the right (facing
# direction of travel), 4-blade main rotor, twin engine humps, tail
# boom with horizontal stabilizer + side-mounted tail rotor, military
# wheel landing gear, white army-star insignia, nav lights.
static func d_helicopter(ctx: Canvas2D, cx: float, cy: float, now: float, opts: Dictionary = {}) -> void:
	ctx.save()
	ctx.translate(cx, cy)
	if Js.g(opts, "facing") == -1.0:
		ctx.scale(-1.0, 1.0)
	var HULL_LIT: Color = Color("#3a4a30")  # top highlight
	var HULL: Color = Color("#2a3826")  # base olive drab
	var HULL_SH: Color = Color("#1f2818")  # shadow
	var HULL_DK: Color = Color("#0e1408")  # panel lines / very dark
	var GLASS: Color = Color("#0a1418")  # tinted cockpit glass
	var GLASS_HI: Color = Canvas2D.rgba(150, 190, 220, 0.30)
	var METAL: Color = Color("#181614")
	# The hull is two retained groups (behind and in front of the tail
	# rotor); the rotors and the lights are drawn every frame.
	ctx.group("heli|hull", func(ctx: Canvas2D) -> void:
		# ── Landing wheels (military). 2 rear + 1 front, struts visible.
		ctx.stroke_style = HULL_DK
		ctx.line_width = 1.5
		ctx.begin_path()
		ctx.move_to(-14.0, 14.0)
		ctx.line_to(-14.0, 21.0)
		ctx.stroke()
		ctx.begin_path()
		ctx.move_to(2.0, 14.0)
		ctx.line_to(2.0, 21.0)
		ctx.stroke()
		ctx.begin_path()
		ctx.move_to(22.0, 14.0)
		ctx.line_to(22.0, 20.0)
		ctx.stroke()
		ctx.fill_style = METAL
		ctx.begin_path()
		ctx.ellipse(-14.0, 22.0, 5.0, 3.0, 0.0, 0.0, TAU)
		ctx.fill()
		ctx.begin_path()
		ctx.ellipse(2.0, 22.0, 5.0, 3.0, 0.0, 0.0, TAU)
		ctx.fill()
		ctx.begin_path()
		ctx.ellipse(22.0, 21.0, 4.0, 2.5, 0.0, 0.0, TAU)
		ctx.fill()
		ctx.fill_style = Color("#3a3530")
		ctx.begin_path()
		ctx.arc(-14.0, 22.0, 1.5, 0.0, TAU)
		ctx.fill()
		ctx.begin_path()
		ctx.arc(2.0, 22.0, 1.5, 0.0, TAU)
		ctx.fill()
		ctx.begin_path()
		ctx.arc(22.0, 21.0, 1.2, 0.0, TAU)
		ctx.fill()
		# ── Tail boom: long tapering tube to the back-left
		ctx.fill_style = HULL
		ctx.begin_path()
		ctx.move_to(-12.0, -2.0)
		ctx.line_to(-58.0, 0.0)
		ctx.line_to(-58.0, 4.0)
		ctx.line_to(-12.0, 6.0)
		ctx.close_path()
		ctx.fill()
		ctx.fill_style = HULL_SH
		ctx.begin_path()
		ctx.move_to(-12.0, 4.0)
		ctx.line_to(-58.0, 3.0)
		ctx.line_to(-58.0, 4.0)
		ctx.line_to(-12.0, 6.0)
		ctx.close_path()
		ctx.fill()
		# Boom highlight line
		ctx.fill_style = HULL_LIT
		ctx.fill_rect(-58.0, -0.5, 46.0, 0.8)
		# ── Horizontal stabilizer (the little wing near the tail)
		ctx.fill_style = HULL_SH
		ctx.fill_rect(-54.0, -3.0, 14.0, 2.0)
		ctx.fill_style = HULL
		ctx.fill_rect(-54.0, -4.0, 14.0, 1.0)
		# ── Tail fin (vertical) with end-mounted tail rotor
		ctx.fill_style = HULL_SH
		ctx.begin_path()
		ctx.move_to(-58.0, 0.0)
		ctx.line_to(-67.0, -10.0)
		ctx.line_to(-63.0, -10.0)
		ctx.line_to(-56.0, 2.0)
		ctx.close_path()
		ctx.fill()
		ctx.fill_style = HULL_DK
		ctx.fill_rect(-66.0, -10.0, 4.0, 1.2)
	)
	# Tail rotor disk (smaller + spinning faster)
	ctx.save()
	ctx.translate(-64.0, -5.0)
	ctx.rotate(now / 10.0)
	ctx.fill_style = METAL
	ctx.fill_rect(-7.0, -0.9, 14.0, 1.8)
	ctx.fill_rect(-0.9, -7.0, 1.8, 14.0)
	ctx.restore()
	var door: bool = Js.truthy(Js.g(opts, "doorOpen"))
	var glow: bool = Js.truthy(Js.g(opts, "engineGlow"))
	ctx.group("heli|body|%d|%d" % [int(door), int(glow)], func(ctx: Canvas2D) -> void:
		ctx.fill_style = HULL_DK
		ctx.begin_path()
		ctx.arc(-64.0, -5.0, 1.8, 0.0, TAU)
		ctx.fill()
		# ── Main fuselage: angular with raked nose to the right.
		ctx.fill_style = HULL
		ctx.begin_path()
		ctx.move_to(-14.0, -10.0)  # top-back
		ctx.line_to(18.0, -10.0)  # top-front (pre-nose break)
		ctx.line_to(28.0, -6.0)  # upper nose
		ctx.line_to(34.0, 2.0)  # nose tip
		ctx.line_to(30.0, 10.0)  # lower nose
		ctx.line_to(20.0, 14.0)  # bottom-front
		ctx.line_to(-14.0, 14.0)  # bottom-back
		ctx.close_path()
		ctx.fill()
		# Underside shadow
		ctx.fill_style = HULL_SH
		ctx.begin_path()
		ctx.move_to(-14.0, 11.0)
		ctx.line_to(22.0, 11.0)
		ctx.line_to(20.0, 14.0)
		ctx.line_to(-14.0, 14.0)
		ctx.close_path()
		ctx.fill()
		# Top highlight strip
		ctx.fill_style = HULL_LIT
		ctx.fill_rect(-14.0, -10.0, 32.0, 1.5)
		# Panel line
		ctx.fill_style = HULL_DK
		ctx.fill_rect(-14.0, 1.0, 32.0, 0.8)
		# ── Engine compartment + twin engine humps on the spine
		ctx.fill_style = HULL_SH
		ctx.fill_rect(-10.0, -15.0, 22.0, 6.0)
		ctx.fill_style = HULL
		ctx.begin_path()
		ctx.ellipse(-4.0, -13.0, 6.0, 3.2, 0.0, 0.0, TAU)
		ctx.fill()
		ctx.begin_path()
		ctx.ellipse(8.0, -13.0, 6.0, 3.2, 0.0, 0.0, TAU)
		ctx.fill()
		# Exhaust ports
		ctx.fill_style = HULL_DK
		ctx.fill_rect(-9.0, -11.0, 2.5, 2.0)
		ctx.fill_rect(3.0, -11.0, 2.5, 2.0)
		# Exhaust glow when arriving / departing (engine running hot)
		if glow:
			ctx.fill_style = Canvas2D.rgba(255, 160, 60, 0.6)
			ctx.begin_path()
			ctx.arc(-8.0, -10.0, 1.1, 0.0, TAU)
			ctx.fill()
			ctx.begin_path()
			ctx.arc(4.0, -10.0, 1.1, 0.0, TAU)
			ctx.fill()
		# ── Cockpit windshield (front, slanted) + side window
		ctx.fill_style = GLASS
		ctx.begin_path()
		ctx.move_to(20.0, -10.0)
		ctx.line_to(28.0, -6.0)
		ctx.line_to(28.0, 4.0)
		ctx.line_to(20.0, 0.0)
		ctx.close_path()
		ctx.fill()
		ctx.fill_rect(8.0, -8.0, 12.0, 6.0)
		# Glass reflections
		ctx.fill_style = GLASS_HI
		ctx.begin_path()
		ctx.move_to(21.0, -9.0)
		ctx.line_to(27.0, -6.0)
		ctx.line_to(26.0, -3.0)
		ctx.line_to(21.0, -5.0)
		ctx.close_path()
		ctx.fill()
		ctx.fill_rect(9.0, -7.0, 10.0, 1.5)
		# Window frame between front + side
		ctx.fill_style = METAL
		ctx.fill_rect(19.0, -8.0, 1.5, 8.0)
		# ── Cargo door on the rear-left of the body
		if door:
			ctx.fill_style = Color("#080a06")
			ctx.fill_rect(-12.0, -4.0, 14.0, 16.0)
			# Cabin floor light spill
			ctx.fill_style = Canvas2D.rgba(255, 200, 110, 0.35)
			ctx.fill_rect(-12.0, 8.0, 14.0, 4.0)
			ctx.stroke_style = HULL_DK
			ctx.line_width = 1.0
			ctx.stroke_rect(-12.0, -4.0, 14.0, 16.0)
		else:
			ctx.fill_style = HULL_SH
			ctx.fill_rect(-12.0, -4.0, 14.0, 16.0)
			ctx.fill_style = GLASS
			ctx.fill_rect(-10.0, -2.0, 10.0, 4.0)
			ctx.stroke_style = HULL_DK
			ctx.line_width = 0.8
			ctx.stroke_rect(-12.0, -4.0, 14.0, 16.0)
		# ── Army-style white star insignia on the side
		var draw_star := func(sx: Variant, sy: Variant, r: Variant) -> void:
			ctx.fill_style = Color("#dde2d0")
			ctx.begin_path()
			var i: float = 0.0
			while i < 10.0:
				var a: float = (-PI / 2.0) + ((i * PI) / 5.0)
				var rr: Variant = (r if (fmod(i, 2.0)) == 0.0 else r * 0.45)
				var px: float = sx + (cos(a) * rr)
				var py: float = sy + (sin(a) * rr)
				if i == 0.0:
					ctx.move_to(px, py)
				else:
					ctx.line_to(px, py)
				i += 1.0
			ctx.close_path()
			ctx.fill()
			# Surrounding bar (USAF / USA-style flanking stripes)
			ctx.fill_rect(sx - (r * 2.2), sy - (r * 0.45), r * 0.9, r * 0.9)
			ctx.fill_rect(sx + (r * 1.3), sy - (r * 0.45), r * 0.9, r * 0.9)
	
		draw_star.call(6.0, 5.0, 3.2)
		# Stencil-style hull number
		ctx.fill_style = Color("#dde2d0")
		ctx.font = "bold 4px monospace"
		ctx.fill_text("OMEGA-1", -10.0, -5.0)
		# ── Rotor mast assembly
		ctx.fill_style = HULL_DK
		ctx.fill_rect(-2.0, -20.0, 4.0, 6.0)
		ctx.fill_style = METAL
		ctx.begin_path()
		ctx.arc(0.0, -20.0, 2.8, 0.0, TAU)
		ctx.fill()
	)
	# ── Main rotor: 4 blades with motion blur and metallic tips
	var rot: float = now / 7.0
	ctx.save()
	ctx.translate(0.0, -22.0)
	var i: float = 0.0
	while i < 4.0:
		var a: float = rot + (i * (PI / 2.0))
		ctx.save()
		ctx.rotate(a)
		ctx.fill_style = Canvas2D.rgba(18, 16, 14, 0.78)
		ctx.fill_rect(-52.0, -1.3, 104.0, 2.6)
		# Bright metal blade tip
		ctx.fill_style = Canvas2D.rgba(180, 180, 170, 0.75)
		ctx.fill_rect(46.0, -1.3, 6.0, 2.6)
		ctx.restore()
		i += 1.0
	# Wide-area motion blur disk
	ctx.fill_style = Canvas2D.rgba(40, 40, 40, 0.18)
	ctx.begin_path()
	ctx.ellipse(0.0, 0.0, 54.0, 4.5, 0.0, 0.0, TAU)
	ctx.fill()
	# Hub
	ctx.fill_style = Color("#0a0c08")
	ctx.begin_path()
	ctx.arc(0.0, 0.0, 2.8, 0.0, TAU)
	ctx.fill()
	ctx.restore()
	# ── Nav / anti-collision lights
	# Red beacon on tail (blinks ~2 Hz)
	var blink_r: float = (1.0 if fmod(floorf(now / 280.0), 2.0) else 0.28)
	ctx.fill_style = Canvas2D.rgba(220, 40, 30, blink_r)
	ctx.begin_path()
	ctx.arc(-58.0, -2.0, 1.7, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Canvas2D.rgba(255, 90, 80, blink_r * 0.5)
	ctx.begin_path()
	ctx.arc(-58.0, -2.0, 3.0, 0.0, TAU)
	ctx.fill()
	# Green starboard nav on the nose
	var blink_g: float = (0.9 if fmod(floorf(now / 350.0), 2.0) else 0.35)
	ctx.fill_style = Canvas2D.rgba(60, 220, 90, blink_g)
	ctx.begin_path()
	ctx.arc(31.0, 9.0, 1.4, 0.0, TAU)
	ctx.fill()
	ctx.restore()

# Boarding-queue civilian, drawn with the shared actor rig (waves for
# the chopper while queued, walks/climbs while boarding).
const EVAC_CIV_SC := 0.62

static func d_evac_civilian(ctx: Canvas2D, x: float, y: float, now: float, i: float, moving: bool) -> void:
	ctx.save()
	ctx.translate(x, y)
	ctx.scale(EVAC_CIV_SC, EVAC_CIV_SC)
	CineActors.draw_soldier_body(ctx, {"name": ("evac" + Canvas2D.s(i)), "id": 9000.0 + i, "civilian": true, "unarmed": true, "npc": true, "state": ("walk" if moving else "idle"), "walkPhase": i * 1.7, "facing": 1.0}, now)
	ctx.restore()

# Schedules audio for the evac cinematic: rotor loop kicks in
# immediately and runs through the whole sequence, with the volume
# stepping up as the chopper closes the distance to the LZ.
static func schedule_evac_audio(evac: Dictionary, elapsed: float, now: float) -> void:
	if not (Js.g(evac, "_fired")):
		evac["_fired"] = {}
	if not (Js.g(evac, "soundQ")):
		evac["soundQ"] = []
	var fire := func(k: Variant, cond: Variant, ev: Variant) -> void:
		if not (cond) or Js.g(evac, "_fired").has(k):
			return
		Js.g(evac, "_fired")[k] = true
		Js.g(evac, "soundQ").append(ev)
	
	# Distant rotor as the chopper enters from off-screen.
	fire.call("heliFar", elapsed > 50.0, {t = "heliStart", intensity = 0.55})
	# Close-in rotor once it's on station (slight delay to feel like a
	# gain ramp — heliStop+restart gives a louder layer over the same loop).
	fire.call("heliStop1", elapsed > 1300.0, {t = "heliStop"})
	fire.call("heliNear", elapsed > 1450.0, {t = "heliStart", intensity = 1.0})
	# Stop when the helicopter is gone.
	fire.call("heliOff", elapsed >= (EVAC_DURATION - 200.0), {t = "heliStop"})
	# Pilot / ground chatter. Three callouts, one per phase. The
	# pushRadio cooldown on evac keeps them from stomping on each other.
	if (elapsed > 150.0) and not (Js.g(evac, "_fired").has("chatIn")):
		Js.g(evac, "_fired")["chatIn"] = true
		CineRadio.push_radio(evac, "evacIn", {cooldown = 100.0, pitch = "mid"}, now)
	if (elapsed > 1900.0) and not (Js.g(evac, "_fired").has("chatBoard")):
		Js.g(evac, "_fired")["chatBoard"] = true
		CineRadio.push_radio(evac, "evacBoard", {cooldown = 100.0, urgent = true, pitch = "high"}, now)
	if (elapsed > 4200.0) and not (Js.g(evac, "_fired").has("chatOut")):
		Js.g(evac, "_fired")["chatOut"] = true
		CineRadio.push_radio(evac, "evacOut", {cooldown = 100.0, pitch = "low"}, now)

static func d_evac_scene(ctx: Canvas2D, evac: Dictionary, now: float) -> void:
	# Background + base reused from the siege scene so the player sees
	# Fort Omega in the same posture they're used to.
	ctx.save()
	ctx.clear_rect(0.0, 0.0, CW, CH)
	CineBg.d_bg(ctx, 0.0, now)
	CineBase.d_base(ctx, Js.nz(Js.g(evac, "baseHp"), 200.0), Js.nz(Js.g(evac, "baseMaxHp"), 200.0), now)
	var elapsed: float = now - (Js.or_(Js.g(evac, "startedAt"), now))
	schedule_evac_audio(evac, elapsed, now)
	var heli_x: Variant = null
	var door_open: bool = false
	if elapsed < PHASE_ARRIVE:
		# Arriving — slide in from off-screen left
		var t: float = elapsed / PHASE_ARRIVE
		var ease: float = 1.0 - pow(1.0 - t, 2.0)
		heli_x = -140.0 + ((HOVER_X - -140.0) * ease)
	elif elapsed < PHASE_BOARD:
		# Hovering — gentle bob
		heli_x = HOVER_X + (sin(elapsed / 320.0) * 1.5)
		door_open = true
	else:
		# Leaving — accelerate to the right, slight rise
		var t: float = minf(1.0, (elapsed - PHASE_BOARD) / (EVAC_DURATION - PHASE_BOARD))
		var ease: float = t * t
		heli_x = HOVER_X + (((CW + 160.0) - HOVER_X) * ease)
	var heli_y: float = HOVER_Y + ((-((elapsed - PHASE_BOARD) / 100.0) if elapsed > PHASE_BOARD else sin(elapsed / 240.0) * 1.2))
	# Civilians: queued near the wall during arrive + board, climbing one
	# by one into the chopper during board. Once boarded they vanish.
	var civ_count: Variant = Js.or_(Js.g(evac, "civCount"), 0.0)
	var i: float = 0.0
	while i < civ_count:
		var base_x: float = 18.0 + (i * 16.0)
		var base_y: float = GY - 3.0
		if elapsed < PHASE_ARRIVE:
			# Just stand near the wall
			d_evac_civilian(ctx, base_x, base_y, now, i, false)
		elif elapsed < PHASE_BOARD:
			# Stagger each civilian's climb across the boarding window
			var window: float = PHASE_BOARD - PHASE_ARRIVE
			var slot_dur: float = window / civ_count
			var my_start: float = PHASE_ARRIVE + (i * slot_dur)
			if elapsed < my_start:
				d_evac_civilian(ctx, base_x, base_y, now, i, false)
			else:
				var climb_t: float = minf(1.0, (elapsed - my_start) / slot_dur)
				if climb_t >= 0.95:
					i += 1.0
					continue
				# boarded
				# Cargo door is on the rear-left of the body (local x = -12..+2).
				var door_x: float = heli_x - 5.0
				var door_y: float = heli_y + 4.0
				var cx: float = base_x + ((door_x - base_x) * climb_t)
				var cy: float = base_y + ((door_y - base_y) * climb_t)
				d_evac_civilian(ctx, cx, cy, now, i, true)
				# Rope from helicopter cargo door
				ctx.stroke_style = Canvas2D.rgba(200, 200, 160, 0.55)
				ctx.line_width = 1.0
				ctx.begin_path()
				ctx.move_to(door_x, door_y)
				ctx.line_to(cx, cy - (36.0 * EVAC_CIV_SC))
				ctx.stroke()
		i += 1.0
	# After PHASE_BOARD: civilians are aboard, no more sprites
	# Ground shadow of the helicopter, scaled by altitude (faded the
	# higher the chopper is) and positioned right under the body.
	var ground_y: float = GY - 1.0
	var altitude: float = ground_y - heli_y
	var shadow_a: float = maxf(0.05, 0.32 - (altitude / 600.0))
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, shadow_a)
	ctx.begin_path()
	ctx.ellipse(heli_x, ground_y, 50.0 - (altitude * 0.04), 4.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Helicopter on top. Engine exhaust glow shows when running hot
	# (i.e. during the arrive and depart phases).
	var engine_glow: Variant = Js.or_(elapsed < PHASE_ARRIVE, elapsed >= PHASE_BOARD)
	d_helicopter(ctx, heli_x, heli_y, now, {doorOpen = door_open, engineGlow = engine_glow})
	# Spotlight cone (only while hovering)
	if (elapsed >= PHASE_ARRIVE) and (elapsed < (PHASE_BOARD + 200.0)):
		ctx.save()
		var grd: VecCanvas.Grad = ctx.linear_gradient(heli_x, heli_y + 14.0, heli_x, GY)
		grd.add_stop(0.0, Canvas2D.rgba(255, 235, 160, 0.20))
		grd.add_stop(1.0, Canvas2D.rgba(255, 235, 160, 0))
		ctx.fill_style = grd
		ctx.begin_path()
		ctx.move_to(heli_x - 6.0, heli_y + 14.0)
		ctx.line_to(heli_x + 6.0, heli_y + 14.0)
		ctx.line_to(heli_x + 36.0, GY)
		ctx.line_to(heli_x - 36.0, GY)
		ctx.close_path()
		ctx.fill()
		ctx.restore()
	# Top banner: status text
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.74)
	ctx.fill_rect(0.0, 0.0, CW, 38.0)
	ctx.stroke_style = C.uib
	ctx.line_width = 1.0
	ctx.stroke_rect(0.0, 0.0, CW, 38.0)
	ctx.fill_style = Color("#88ddff")
	ctx.font = "bold 13px monospace"
	var status: String = (I18n.t("🚁 INBOUND — Stand clear of the LZ") if elapsed < PHASE_ARRIVE else ((I18n.t("🚁 BOARDING — {n} civilian extracting", {n = civ_count}) if civ_count == 1.0 else I18n.t("🚁 BOARDING — {n} civilians extracting", {n = civ_count})) if elapsed < PHASE_BOARD else I18n.t("🚁 DEPARTING — Safe transit confirmed")))
	ctx.fill_text(status, 14.0, 24.0)
	# Reward tally on the right
	ctx.fill_style = Color("#cce6ff")
	ctx.font = "11px monospace"
	var r: Variant = Js.or_(Js.g(evac, "reward"), {})
	ctx.fill_text(("+" + Canvas2D.s(Js.or_(Js.g(r, "food"), 0.0)) + " 🥫  +" + Canvas2D.s(Js.or_(Js.g(r, "medicine"), 0.0)) + " 💊  +" + Canvas2D.s(Js.or_(Js.g(r, "sniperAmmo"), 0.0)) + " 🎯  +" + Canvas2D.s(Js.or_(Js.g(r, "materials"), 0.0)) + " 🔧"), CW - 320.0, 24.0)
	# Radio chatter subtitle for the pilot / ground callouts.
	CineRadio.d_radio_subtitle(ctx, evac, now)
	ctx.restore()



static func draw(st: CineStage, state: Dictionary, now: float) -> void:
	d_evac_scene(st.hud, state, now)
