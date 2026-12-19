class_name CineDefeat
## Game-over cinematic (port of src/render/defeat.js): five chained
## beats of Fort Omega being overrun, then Central Command realising the
## outpost has gone dark.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)
const WORLD_W := float(World.WORLD_W)

static func mk_sold(opts: Dictionary = {}) -> Variant:
	return {"id": Js.nz(Js.g(opts, "id"), "d"), "name": Js.or_(Js.g(opts, "name"), "X"), "weapon": Js.or_(Js.g(opts, "weapon"), "rifle"), "hp": Js.nz(Js.g(opts, "hp"), 100.0), "maxHp": 100.0, "ammo": Js.nz(Js.g(opts, "ammo"), 30.0), "maxAmmo": 30.0, "state": Js.or_(Js.g(opts, "state"), "idle"), "facing": Js.nz(Js.g(opts, "facing"), 1.0), "civilian": false, "bandit": false, "police": false, "swat": false, "onRoof": false, "onExpedition": false, "walkPhase": Js.nz(Js.g(opts, "walkPhase"), 0.0), "lastShot": Js.nz(Js.g(opts, "lastShot"), 0.0), "reloadStart": 0.0, "shootAt": Js.nz(Js.g(opts, "lastShot"), 0.0), "knifeTimer": 0.0, "hurtTimer": 0.0, "recoil": 0.0, "deadAt": Js.g(opts, "deadAt")}

# stable: the look comes from name + id
static func mk_zom(opts: Dictionary = {}) -> Variant:
	var type_: Variant = Js.or_(Js.g(opts, "type"), "walker")
	var ztp: Variant = Js.or_(Js.at(CineActors.ZTP, type_), CineActors.ZTP["walker"])
	return {"id": Js.nz(Js.g(opts, "id"), "dz"), "type": type_, "z": ztp, "hp": Js.nz(Js.g(opts, "hp"), Js.g(ztp, "hp")), "maxHp": Js.g(ztp, "hp"), "state": Js.or_(Js.g(opts, "state"), "walk"), "facing": Js.nz(Js.g(opts, "facing"), -1.0), "walkPhase": Js.nz(Js.g(opts, "walkPhase"), (randf() * PI) * 2.0), "atkTimer": 0.0, "hurtTimer": 0.0, "deadAt": Js.nz(Js.g(opts, "deadAt"), 0.0), "activated": true}

# stable: the outfit is picked from the id
# Game-over cinematic. Five chained beats that show Fort Omega being
# overrun, then a Central Command coda where HQ realises the outpost
# has gone dark. Skippable like the intro.
const DEFEAT_DURATION := 36000.0

const PHASES := {breach = {start = 0.0, end = 5000.0}, overrun = {start = 5000.0, end = 12000.0}, lastStand = {start = 12000.0, end = 19000.0}, silence = {start = 19000.0, end = 23000.0}, command = {start = 23000.0, end = 36000.0}}

static func phase_at(t: Variant) -> Variant:
	for _t0: Variant in Js.entries(PHASES):
		var name_: Variant = _t0[0]
		var p: Variant = _t0[1]
		if (t >= Js.g(p, "start")) and (t < Js.g(p, "end")):
			return {"name": name_, "t": (t - Js.g(p, "start")) / (Js.g(p, "end") - Js.g(p, "start")), "local": t - Js.g(p, "start")}
	return {"name": "silence", "t": 1.0, "local": Js.g(Js.g(PHASES, "silence"), "end") - Js.g(Js.g(PHASES, "silence"), "start")}

# ── Scripted defenders ─────────────────────────────────────────
# Deployed IN FRONT of the wall across the three lanes (front /
# mid / back) so the line has visible depth. Charlie is the
# forward man on the front lane and falls first; Alpha is dug in
# near the wall and fights to the very end.
# fallAt / hurtAt are CUMULATIVE ms from the start of the cinematic.
const DEFENDERS := [{"name": "Alpha", "x": WX + 14.0, "lane": 0.0, "weapon": "rifle", "fallAt": 17500.0, "hurtAt": 16800.0, "line": "For Fort Omega!", "urgent": true, "hero": true}, {"name": "Bravo", "x": WX + 110.0, "lane": 1.0, "weapon": "rifle", "fallAt": 9500.0, "hurtAt": 8700.0, "line": "Mag dry!"}, {"name": "Delta", "x": WX + 80.0, "lane": 2.0, "weapon": "sniper", "fallAt": 14000.0, "hurtAt": 13300.0, "line": "They're everywhere!", "urgent": true}, {"name": "Charlie", "x": WX + 220.0, "lane": 0.0, "weapon": "shotgun", "fallAt": 6500.0, "hurtAt": 5700.0, "line": "I'm hit!"}]

# Killer zombies — each appears next to its assigned defender just
# before that defender's hurtAt and stays there in 'attack' state,
# mauling the body. dx/dy now also respect the defender's lane so
# the killer renders at the matching depth.
const KILLERS := [{"defenderIdx": 3.0, "type": "runner", "dx": 28.0, "appearAt": 5300.0, "walkPhase": 0.0}, {"defenderIdx": 1.0, "type": "walker", "dx": 28.0, "appearAt": 8300.0, "walkPhase": 0.5}, {"defenderIdx": 2.0, "type": "walker", "dx": 28.0, "appearAt": 12900.0, "walkPhase": 1.0}, {"defenderIdx": 0.0, "type": "walker", "dx": 30.0, "appearAt": 16300.0, "walkPhase": 0.0}, {"defenderIdx": 0.0, "type": "runner", "dx": -26.0, "appearAt": 16500.0, "walkPhase": 0.7}, {"defenderIdx": 0.0, "type": "walker", "dx": 46.0, "appearAt": 16800.0, "walkPhase": 1.4}]

# Charlie — overrun first by a fast runner (front lane)
# Bravo — flanked by a walker (mid lane)
# Delta — pinned by a walker (back lane)
# Alpha — surrounded, three zombies converging (front lane)
# Foreground dead zombies on the ground — killed by defender fire
# before reaching the line. Spread across all three lanes so the
# scene has visible depth.
const DEAD_ZOMBIES := [{x = WX + 320.0, lane = 0.0, killedAt = 1400.0}, {x = WX + 260.0, lane = 1.0, killedAt = 2300.0}, {x = WX + 380.0, lane = 0.0, killedAt = 3100.0}, {x = WX + 290.0, lane = 2.0, killedAt = 4000.0}, {x = WX + 350.0, lane = 1.0, killedAt = 4800.0}, {x = WX + 200.0, lane = 0.0, killedAt = 7200.0}, {x = WX + 270.0, lane = 2.0, killedAt = 8400.0}, {x = WX + 160.0, lane = 1.0, killedAt = 10500.0}, {x = WX + 180.0, lane = 0.0, killedAt = 11800.0}]

# ── Actor renderers using the real in-game sprites ────────────
static func d_defeat_soldier(ctx: Canvas2D, d: Variant, elapsed: float, now: float) -> void:
	var dead: bool = elapsed >= Js.g(d, "fallAt")
	var dying: Variant = not (dead) and (elapsed >= Js.g(d, "hurtAt"))
	var lane: Variant = Js.or_(Js.g(d, "lane"), 0.0)
	var foot_y: Variant = World.lane_y(int(lane))
	var sc: Variant = Js.g(Js.at(World.LANES, lane), "sc")
	if dead:
		var sol: Variant = mk_sold({"name": Js.g(d, "name"), "weapon": Js.g(d, "weapon"), "facing": 1.0, "state": "dead", "deadAt": Js.g(d, "fallAt")})
		CineActors.sprite_at(CineActors.d_soldier, ctx, sol, Js.g(d, "x"), foot_y, sc, now)
		# Pool of blood on the road, scaled to the lane depth
		ctx.fill_style = Canvas2D.rgba(110, 5, 5, 0.55)
		ctx.begin_path()
		ctx.ellipse(Js.g(d, "x"), foot_y + (4.0 * sc), 16.0 * sc, 4.0 * sc, 0.0, 0.0, TAU)
		ctx.fill()
		return
	# Alpha (hero) switches to knife in the last ~1.5 s before he dies
	# — he's run out of ammo and goes melee.
	var ammo_out: Variant = Js.g(d, "hero") and ((Js.g(d, "fallAt") - elapsed) < 1500.0)
	# Living: alternate idle/shoot for muzzle-flash sync, more frantic
	# when dying.
	var cadence: float = (110.0 if dying else 180.0)
	var firing: Variant = not (ammo_out) and ((fmod(floorf((now / cadence) + Js.g(d, "x")), 2.0)) == 0.0)
	var sol: Variant = mk_sold({"name": Js.g(d, "name"), "weapon": Js.g(d, "weapon"), "facing": 1.0, "state": ("knife" if ammo_out else ("shoot" if firing else "idle")), "lastShot": now - 30.0, "walkPhase": Js.g(d, "x") * 0.05})
	var mz: Variant = CineActors.sprite_at(CineActors.d_soldier, ctx, sol, Js.g(d, "x"), foot_y, sc, now)
	if firing:
		# Muzzle flash overlay, scaled by lane depth.
		var _t1: Variant = Js.or_(mz, [Js.g(d, "x") + (26.0 * sc), foot_y - (40.0 * sc)])
		var fx: Variant = _t1[0]
		var fy: Variant = _t1[1]
		ctx.fill_style = Canvas2D.rgba(255, 210, 80, 0.95)
		ctx.begin_path()
		ctx.move_to(fx, fy)
		ctx.line_to(fx + (14.0 * sc), fy - (5.0 * sc))
		ctx.line_to(fx + (14.0 * sc), fy + (5.0 * sc))
		ctx.close_path()
		ctx.fill()
		ctx.fill_style = Canvas2D.rgba(255, 230, 140, 0.85)
		ctx.fill_rect(fx + (16.0 * sc), fy - 0.7, (28.0 + (fmod(Js.g(d, "x"), 20.0))) * sc, 1.4)
		# Ejecting brass casing
		var ej_t: float = fmod(now / cadence, 1.0)
		var ecx: float = (fx - (34.0 * sc)) + ((ej_t * 18.0) * sc)
		var ecy: float = ((fy - (4.0 * sc)) - ((ej_t * 12.0) * sc)) + (((ej_t * ej_t) * 30.0) * sc)
		ctx.fill_style = Color("#c4a850")
		ctx.fill_rect(ecx, ecy, 4.0 * sc, 2.0 * sc)
	# Blood spatter on dying soldier
	if dying:
		ctx.fill_style = Canvas2D.rgba(120, 4, 4, 0.7)
		ctx.fill_rect(Js.g(d, "x") - (4.0 * sc), foot_y - (36.0 * sc), 8.0 * sc, 4.0 * sc)

# Killer zombies (mauling a downed defender). Drawn AFTER the
# defenders so they layer on top. Respects the defender's lane so
# the killer sits at the same depth.
static func d_killer(ctx: Canvas2D, k: Variant, elapsed: float, now: float) -> void:
	if elapsed < Js.g(k, "appearAt"):
		return
	var def: Variant = Js.at(DEFENDERS, Js.g(k, "defenderIdx"))
	var lane: Variant = Js.or_(Js.g(def, "lane"), 0.0)
	var ly: Variant = World.lane_y(int(lane))
	var sc: Variant = Js.g(Js.at(World.LANES, lane), "sc")
	var facing: float = (-1.0 if Js.g(k, "dx") > 0.0 else 1.0)
	var z: Variant = mk_zom({"id": ("dk" + Canvas2D.s(Js.g(k, "type"))) + Canvas2D.s(Js.g(k, "walkPhase")), "type": Js.g(k, "type"), "facing": facing, "state": "attack", "walkPhase": Js.g(k, "walkPhase") + (now * 0.001)})
	var j: float = sin((now / 140.0) + Js.g(k, "dx")) * 1.4
	CineActors.sprite_at(CineActors.d_zombie, ctx, z, (Js.g(def, "x") + (Js.g(k, "dx") * sc)) + j, ly, sc, now)

# Dead zombies on the foreground street. Each was killed at killedAt
# (cumulative ms), then renders as a fallen body from there on.
# Lane-aware so the corpse sits at the correct depth.
static func d_ground_dead_zombie(ctx: Canvas2D, dz: Dictionary, elapsed: float, now: float) -> void:
	if elapsed < Js.g(dz, "killedAt"):
		return
	var lane: Variant = Js.or_(Js.g(dz, "lane"), 0.0)
	var ly: Variant = World.lane_y(int(lane))
	var sc: Variant = Js.g(Js.at(World.LANES, lane), "sc")
	var z: Variant = mk_zom({"id": "dd" + Canvas2D.s(Js.g(dz, "x")), "type": "walker", "facing": (-1.0 if (fmod(Js.g(dz, "x"), 2.0)) == 0.0 else 1.0), "state": "dead", "walkPhase": 0.0})
	z["deadAt"] = now - minf(1500.0, elapsed - Js.g(dz, "killedAt"))
	CineActors.sprite_at(CineActors.d_zombie, ctx, z, Js.g(dz, "x"), ly, sc, now)
	ctx.fill_style = Canvas2D.rgba(110, 5, 5, 0.5)
	ctx.begin_path()
	ctx.ellipse(Js.g(dz, "x"), ly + (2.0 * sc), 16.0 * sc, 3.5 * sc, 0.0, 0.0, TAU)
	ctx.fill()

static func d_fire(ctx: Canvas2D, x: float, y: float, now: float, size: float = 1.0) -> void:
	var flick: float = sin((now / 90.0) + x) * 2.0
	ctx.fill_style = Canvas2D.rgba(220, 80, 20, 0.85)
	ctx.begin_path()
	ctx.move_to(x, y)
	ctx.line_to(x - (6.0 * size), (y - (16.0 * size)) + flick)
	ctx.line_to(x, y - (22.0 * size))
	ctx.line_to(x + (6.0 * size), (y - (16.0 * size)) - flick)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Canvas2D.rgba(255, 200, 60, 0.75)
	ctx.begin_path()
	ctx.move_to(x, y - (3.0 * size))
	ctx.line_to(x - (3.0 * size), y - (12.0 * size))
	ctx.line_to(x, y - (18.0 * size))
	ctx.line_to(x + (3.0 * size), y - (12.0 * size))
	ctx.close_path()
	ctx.fill()

static func d_smoke(ctx: Canvas2D, x: float, y: float, now: float, alpha: float = 0.4, scale: float = 1.0) -> void:
	var drift: float = fmod((now / 80.0) + x, 360.0)
	var i: float = 0.0
	while i < 4.0:
		var px: float = x + (sin((drift / 20.0) + i) * 6.0)
		var py: float = (y - ((i * 7.0) * scale)) - (drift * 0.04)
		ctx.fill_style = Canvas2D.rgba(40, 40, 40, alpha * (1.0 - (i / 4.0)))
		ctx.begin_path()
		ctx.arc(px, py, (8.0 * scale) + i, 0.0, TAU)
		ctx.fill()
		i += 1.0

static func center_text(ctx: Canvas2D, text: Variant, y: float, opts: Dictionary = {}) -> void:
	var font_size: Variant = Js.or_(Js.g(opts, "size"), 14.0)
	ctx.font = (Canvas2D.s(Js.or_(Js.g(opts, "weight"), "bold")) + " " + Canvas2D.s(font_size) + "px monospace")
	ctx.text_align = "center"
	if Js.g(opts, "shadow"):
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, Js.g(opts, "shadow"))
		ctx.fill_text(text, (CW / 2.0) + 1.0, y + 1.0)
	ctx.fill_style = Js.or_(Js.g(opts, "color"), Color("#e8f0e0"))
	ctx.fill_text(text, CW / 2.0, y)
	ctx.text_align = "left"

# Audio schedule for the cinematic.
static func schedule_defeat_audio(defeat: Dictionary, elapsed: float) -> void:
	if not (Js.g(defeat, "_fired")):
		defeat["_fired"] = {}
	if not (Js.g(defeat, "soundQ")):
		defeat["soundQ"] = []
	var fire := func(k: Variant, cond: Variant, ev: Variant) -> void:
		if not (cond) or Js.g(defeat, "_fired").has(k):
			return
		Js.g(defeat, "_fired")[k] = true
		Js.g(defeat, "soundQ").append(ev)
	
	# Phase 1 — breach: rising base-hits, wind.
	fire.call("windOn", elapsed > 50.0, {t = "windStart", intensity = 0.6})
	var _t2: Array = [400.0, 1200.0, 2200.0, 3100.0, 3900.0, 4500.0]
	for i_i: int in len(_t2):
		var i: float = i_i
		var tm: Variant = _t2[i_i]
		fire.call("bhit" + Canvas2D.s(i), elapsed > tm, {t = "bhit"})
	# Phase 2 — overrun: gunshots galore + zombie attack noises.
	var i: float = 0.0
	while i < 18.0:
		fire.call("shot" + Canvas2D.s(i), elapsed > (5100.0 + (i * 320.0)), {t = "shot", w = ("shotgun" if (fmod(i, 4.0)) == 0.0 else ("rifle" if (fmod(i, 2.0)) == 0.0 else "pistol"))})
		i += 1.0
	var _t3: Array = [5400.0, 6800.0, 8300.0, 9700.0, 11200.0]
	for i_i: int in len(_t3):
		i = i_i
		var tm: Variant = _t3[i_i]
		fire.call("zatk" + Canvas2D.s(i), elapsed > tm, {t = "zatk"})
	# Phase 3 — last stand: heroic chatter.
	i = 0.0
	while i < 8.0:
		fire.call("shotLS" + Canvas2D.s(i), elapsed > (12200.0 + (i * 420.0)), {t = "shot", w = ("rifle" if (fmod(i, 3.0)) == 0.0 else "pistol")})
		i += 1.0
	# Phase 4 — silence: zombie groans drift in.
	var _t4: Array = [19500.0, 20800.0, 22200.0, 23300.0]
	for i_i: int in len(_t4):
		i = i_i
		var tm: Variant = _t4[i_i]
		fire.call("groan" + Canvas2D.s(i), elapsed > tm, {t = "groan", now = elapsed, zt = "walker"})
	# Final wind-down
	fire.call("windOff", elapsed > (DEFEAT_DURATION - 800.0), {t = "windStop"})

# Per-defender scripted voice lines.
static func schedule_defender_voices(defeat: Dictionary, elapsed: float, now: float) -> void:
	if not (Js.g(defeat, "_vfired")):
		defeat["_vfired"] = {}
	var _t5: Array = DEFENDERS
	for i_i: int in len(_t5):
		var i: float = i_i
		var d: Variant = _t5[i_i]
		var k: float = "voice" + Canvas2D.s(i)
		if Js.g(defeat, "_vfired").has(k):
			continue
		if elapsed < Js.g(d, "hurtAt"):
			continue
		Js.g(defeat, "_vfired")[k] = true
		CineRadio.push_radio(defeat, "defeat", {line = Js.g(d, "line"), urgent = Js.truthy(Js.g(d, "urgent")), cooldown = 50.0}, now)

# ── Shared scene helpers ───────────────────────────────────────
# Backdrop sky + burning city for the active-combat phases.
static func d_combat_backdrop(ctx: Canvas2D, elapsed: float, now: float) -> void:
	# Same layered city as the siege, washed in the red of a city that
	# is losing: blood-red sky grade and extra fire glow on the horizon.
	CineBg.d_bg(ctx, 0.0, now)
	ctx.save()
	ctx.global_composite_operation = "multiply"
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, GY)
	sg.add_stop(0.0, Color("#c04030"))
	sg.add_stop(1.0, Color("#ff8060"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, GY)
	ctx.restore()
	var hg: VecCanvas.Grad = ctx.linear_gradient(0.0, GY - 160.0, 0.0, GY - 60.0)
	hg.add_stop(0.0, Canvas2D.rgba(255, 90, 30, 0))
	hg.add_stop(1.0, Canvas2D.rgba(255, 90, 30, 0.18 + (0.06 * sin(now / 300.0))))
	ctx.fill_style = hg
	ctx.fill_rect(0.0, GY - 160.0, CW, 100.0)
	var _t6: Array = [140.0, 480.0, 800.0]
	for i_i: int in len(_t6):
		var i: float = i_i
		var x: Variant = _t6[i_i]
		if (fmod(i + (float(int(elapsed / 900.0))), 2.0)) == 0.0:
			d_smoke(ctx, x, GY - 120.0, now, 0.4, 1.2)

# Wall, damaged proportionally to elapsed time. After OVERRUN phase
# the wall starts collapsing (rubble + a black breach gap).
static func d_combat_wall(ctx: Canvas2D, elapsed: float) -> void:
	var dmg_fraction: float = minf(1.0, elapsed / 12000.0)  # 0..1 over the
	# first 12 s
	var wall_hp: float = maxf(2.0, 200.0 - (dmg_fraction * 200.0))
	CineBase.d_base(ctx, wall_hp, 200.0, elapsed)
	# Cracks growing over time
	if elapsed > 2500.0:
		ctx.stroke_style = Color("#000")
		ctx.line_width = 1.5
		ctx.begin_path()
		ctx.move_to(WX - 30.0, GY - 70.0)
		ctx.line_to(WX - 25.0, GY - 30.0)
		ctx.line_to(WX - 32.0, GY - 8.0)
		ctx.stroke()
	if elapsed > 4000.0:
		ctx.begin_path()
		ctx.move_to(WX - 50.0, GY - 80.0)
		ctx.line_to(WX - 34.0, GY - 40.0)
		ctx.line_to(WX - 42.0, GY - 4.0)
		ctx.stroke()
	# Breach gap once OVERRUN starts (>5 s)
	if elapsed > 5500.0:
		var gap_w: float = minf(60.0, (elapsed - 5500.0) / 60.0)
		ctx.fill_style = Color("#0a0806")
		ctx.fill_rect((WX - 30.0) - (gap_w / 2.0), GY - 80.0, gap_w, 80.0)
		# Jagged rubble in front
		ctx.fill_style = Color("#1a1814")
		ctx.begin_path()
		ctx.move_to((WX - 30.0) - (gap_w / 2.0), GY)
		ctx.line_to(((WX - 30.0) - (gap_w / 2.0)) + 6.0, GY - 12.0)
		ctx.line_to(((WX - 30.0) - (gap_w / 2.0)) + 14.0, GY - 6.0)
		ctx.line_to(((WX - 30.0) + (gap_w / 2.0)) - 14.0, GY - 10.0)
		ctx.line_to(((WX - 30.0) + (gap_w / 2.0)) - 4.0, GY - 4.0)
		ctx.line_to((WX - 30.0) + (gap_w / 2.0), GY)
		ctx.close_path()
		ctx.fill()

# Smoke/fire patches inside the perimeter, growing as the wall falls.
static func d_inner_fires(ctx: Canvas2D, elapsed: float, now: float) -> void:
	if elapsed < 6000.0:
		return
	var intensity: float = minf(1.0, (elapsed - 6000.0) / 6000.0)
	var fires: Array = [WX - 50.0, WX - 10.0, WX + 40.0, WX + 110.0, WX + 180.0]
	var _t7: Array = fires
	for i_i: int in len(_t7):
		var i: float = i_i
		var fx: Variant = _t7[i_i]
		if (i / len(fires)) > intensity:
			continue
		d_fire(ctx, fx, GY - 4.0, now, 0.9 + ((fmod(i, 2.0)) * 0.3))
		d_smoke(ctx, fx, GY - 24.0, now, 0.5, 1.1)

# Background advancing horde — count grows with time, types harden
# as the fight wears on. Distributed across all 3 lanes so the
# wave reads as a wall of bodies converging, not a single line.
static func d_horde_wave(ctx: Canvas2D, elapsed: float, now: float) -> void:
	var t_norm: float = minf(1.0, elapsed / 16000.0)
	var total: float = floorf(14.0 + (t_norm * 28.0))
	# Draw back-to-front so closer zombies layer on top.
	var lane: float = 2.0
	while lane >= 0.0:
		var i: Variant = lane
		while i < total:
			var start_time: float = fmod(i * 500.0, 5000.0)
			if elapsed < start_time:
				i += 3.0
				continue
			var t_walk: float = (elapsed - start_time) / 1000.0
			var base_start_x: float = (CW + 40.0) + (fmod(i * 22.0, 220.0))
			var speed: float = 12.0 + ((fmod(i, 5.0)) * 4.0)
			var zx: float = (base_start_x - (t_walk * speed)) + (sin((now / 400.0) + i) * 2.0)
			if zx < (WX + 240.0):
				i += 3.0
				continue
			if zx > (CW + 20.0):
				i += 3.0
				continue
			var ztype: String = ("tank" if ((fmod(i, 7.0)) == 0.0) and (elapsed > 8000.0) else ("runner" if (fmod(i, 4.0)) == 0.0 else "walker"))
			var z: Variant = mk_zom({"id": "dh" + Canvas2D.s(i), "type": ztype, "facing": -1.0, "state": "walk", "walkPhase": i * 0.3})
			CineActors.sprite_at(CineActors.d_zombie, ctx, z, zx, World.lane_y(int(lane)), Js.g(Js.at(World.LANES, lane), "sc"), now)
			i += 3.0
		lane -= 1.0
	# After overrun, additional zombies INSIDE the perimeter (came
	# through the breach) — also spread across lanes.
	if elapsed > 6500.0:
		var inside: float = floorf((elapsed - 6500.0) / 600.0)
		var i: float = 0.0
		while i < minf(inside, 10.0):
			lane = fmod(i, 3.0)
			var zx: float = ((WX - 30.0) - (i * 22.0)) + (sin((now / 300.0) + i) * 2.0)
			if zx < 30.0:
				i += 1.0
				continue
			var z: Variant = mk_zom({"id": "dw" + Canvas2D.s(i), "type": ("runner" if (fmod(i, 4.0)) == 0.0 else "walker"), "facing": 1.0, "state": "walk", "walkPhase": i * 0.4})
			CineActors.sprite_at(CineActors.d_zombie, ctx, z, zx, World.lane_y(int(lane)), Js.g(Js.at(World.LANES, lane), "sc"), now)
			i += 1.0

# The full action layer: defenders + killer zombies attached to
# fallen defenders + dead zombies on the ground + background wave.
static func d_action_layer(ctx: Canvas2D, elapsed: float, now: float) -> void:
	# Dead zombies on the road first (so defenders + killers layer
	# on top).
	var _t9: Array = DEAD_ZOMBIES
	for _t8_i: int in len(_t9):
		var dz: Variant = _t9[_t8_i]
		d_ground_dead_zombie(ctx, dz, elapsed, now)
	# Background wave
	d_horde_wave(ctx, elapsed, now)
	# Defenders (alive and fallen)
	var _t11: Array = DEFENDERS
	for _t10_i: int in len(_t11):
		var d: Variant = _t11[_t10_i]
		d_defeat_soldier(ctx, d, elapsed, now)
	# Killer zombies on top of fallen defenders
	var _t13: Array = KILLERS
	for _t12_i: int in len(_t13):
		var k: Variant = _t13[_t12_i]
		d_killer(ctx, k, elapsed, now)

# ── Phase renderers ────────────────────────────────────────────
# Each phase just sets up the right backdrop tint + screen accents
# and stamps the banner. The actual fight is driven by elapsed
# (cumulative) inside dActionLayer.
static func d_breach(ctx: Canvas2D, defeat: Dictionary, ph: Dictionary, now: float) -> void:
	var elapsed: Variant = Js.g(ph, "local")
	d_combat_backdrop(ctx, elapsed, now)
	d_combat_wall(ctx, elapsed)
	d_action_layer(ctx, elapsed, now)
	# Screen shake red flash on impacts later in the phase
	if (Js.g(ph, "t") > 0.5) and ((fmod(floorf(now / 600.0), 2.0)) == 0.0):
		ctx.fill_style = Canvas2D.rgba(180, 30, 20, 0.06)
		ctx.fill_rect(0.0, 0.0, CW, CH)
	# Banner
	var a: float = minf(1.0, Js.g(ph, "t") * 4.0) - maxf(0.0, (Js.g(ph, "t") - 0.8) * 5.0)
	ctx.global_alpha = maxf(0.0, a)
	center_text(ctx, I18n.t("THE WALL IS BREACHED"), 60.0, {size = 18.0, color = Color("#ff5544"), shadow = 0.7})
	center_text(ctx, I18n.t("— hostile contact at the gate —"), 80.0, {size = 11.0, color = Color("#ffaa88")})
	ctx.global_alpha = 1.0

static func d_overrun(ctx: Canvas2D, defeat: Dictionary, ph: Dictionary, now: float) -> void:
	var elapsed: float = Js.g(ph, "local") + Js.g(Js.g(PHASES, "breach"), "end")
	d_combat_backdrop(ctx, elapsed, now, {skyTop = Color("#180606"), skyBot = Color("#3a1410")})
	d_combat_wall(ctx, elapsed)
	d_inner_fires(ctx, elapsed, now)
	d_action_layer(ctx, elapsed, now)
	# Heavy hits: red flash
	if (fmod(floorf(now / 320.0), 4.0)) == 0.0:
		ctx.fill_style = Canvas2D.rgba(180, 30, 20, 0.08)
		ctx.fill_rect(0.0, 0.0, CW, CH)
	var a: float = minf(1.0, Js.g(ph, "t") * 6.0) - maxf(0.0, (Js.g(ph, "t") - 0.85) * 7.0)
	ctx.global_alpha = maxf(0.0, a)
	center_text(ctx, I18n.t("PERIMETER OVERRUN"), 60.0, {size = 18.0, color = Color("#ff5544"), shadow = 0.7})
	center_text(ctx, I18n.t("— last positions, last bullets —"), 80.0, {size = 11.0, color = Color("#ffaa88")})
	ctx.global_alpha = 1.0

static func d_last_stand(ctx: Canvas2D, defeat: Dictionary, ph: Dictionary, now: float) -> void:
	var elapsed: float = (Js.g(ph, "local") + Js.g(Js.g(PHASES, "breach"), "end")) + (Js.g(Js.g(PHASES, "overrun"), "end") - Js.g(Js.g(PHASES, "overrun"), "start"))
	d_combat_backdrop(ctx, elapsed, now, {skyTop = Color("#0a0606"), skyBot = Color("#1a1410")})
	d_combat_wall(ctx, elapsed)
	d_inner_fires(ctx, elapsed, now)
	d_action_layer(ctx, elapsed, now)
	# Pulsing red vignette during LAST STAND
	var pulse: float = 0.1 + (0.04 * sin(now / 180.0))
	ctx.fill_style = Canvas2D.rgba(180, 20, 20, pulse)
	ctx.fill_rect(0.0, 0.0, CW, CH)
	var a: float = minf(1.0, Js.g(ph, "t") * 6.0) - maxf(0.0, (Js.g(ph, "t") - 0.85) * 7.0)
	ctx.global_alpha = maxf(0.0, a)
	center_text(ctx, I18n.t("LAST STAND"), 60.0, {size = 18.0, color = Color("#ffaa44"), shadow = 0.7})
	center_text(ctx, I18n.t("— one rifle, one mag, one wall —"), 80.0, {size = 11.0, color = Color("#ffcc88")})
	ctx.global_alpha = 1.0

static func d_silence(ctx: Canvas2D, defeat: Dictionary, ph: Dictionary, now: float) -> void:
	# Near-black, distant smoke. Only sounds remain.
	ctx.fill_style = Color("#050404")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	ctx.fill_style = Color("#0a0806")
	ctx.fill_rect(0.0, GY, CW, CH - GY)
	# The wall has fallen — only jagged stubs remain
	ctx.fill_style = Color("#1a1814")
	ctx.fill_rect(0.0, GY - 30.0, 28.0, 30.0)  # left stub
	ctx.fill_rect(WX - 14.0, GY - 22.0, 14.0, 22.0)  # middle remnant
	ctx.fill_rect(WX + 8.0, GY - 12.0, 10.0, 12.0)  # right tip
	# Smouldering rubble + dust
	d_smoke(ctx, WX - 60.0, GY - 6.0, now, 0.42, 1.3)
	d_smoke(ctx, WX, GY - 6.0, now, 0.38, 1.2)
	d_smoke(ctx, WX + 80.0, GY - 6.0, now, 0.35, 1.1)
	d_smoke(ctx, WX + 180.0, GY - 6.0, now, 0.28, 0.9)
	# Defenders left where they fell (using the same x-positions as
	# their final death poses). dDefeatSoldier already handles the
	# 'dead' state past fallAt — we just call it with a high enough
	# elapsed value.
	var elapsed_final: Variant = Js.g(Js.g(PHASES, "silence"), "end")  # everyone dead by this t
	var _t15: Array = DEFENDERS
	for _t14_i: int in len(_t15):
		var d: Variant = _t15[_t14_i]
		d_defeat_soldier(ctx, d, elapsed_final, now)
	# Killer zombies + the rest of the dead litter the scene too
	var _t17: Array = KILLERS
	for _t16_i: int in len(_t17):
		var k: Variant = _t17[_t16_i]
		d_killer(ctx, k, elapsed_final, now)
	var _t19: Array = DEAD_ZOMBIES
	for _t18_i: int in len(_t19):
		var dz: Variant = _t19[_t18_i]
		d_ground_dead_zombie(ctx, dz, elapsed_final, now)
	# A few extra zombies shambling among the dead — real sprites
	var i: float = 0.0
	while i < 5.0:
		var zx: float = ((WX - 100.0) + (i * 70.0)) + (sin((now / 500.0) + i) * 6.0)
		var z: Variant = mk_zom({"id": "de" + Canvas2D.s(i), "type": "walker", "facing": (1.0 if (fmod(i, 2.0)) == 0.0 else -1.0), "state": "walk", "walkPhase": i * 0.5})
		CineActors.sprite_at(CineActors.d_zombie, ctx, z, zx, GY, 1.0, now)
		i += 1.0
	# Title card
	var title_a: float = minf(1.0, maxf(0.0, (Js.g(ph, "local") - 500.0) / 1200.0))
	var sub1_a: float = minf(1.0, maxf(0.0, (Js.g(ph, "local") - 1900.0) / 1400.0))
	var sub2_a: float = minf(1.0, maxf(0.0, (Js.g(ph, "local") - 3400.0) / 1400.0))
	ctx.global_alpha = title_a
	ctx.fill_style = Color("#e8d0a0")
	ctx.font = "bold 42px monospace"
	ctx.text_align = "center"
	ctx.shadow_color = Color("#cc2222")
	ctx.shadow_blur = 18.0
	ctx.fill_text(I18n.t("FORT OMEGA HAS FALLEN"), CW / 2.0, 130.0)
	ctx.shadow_blur = 0.0
	ctx.fill_style = Color("#cc6644")
	ctx.font = "11px monospace"
	ctx.fill_text("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━", CW / 2.0, 150.0)
	ctx.text_align = "left"
	ctx.global_alpha = sub1_a
	center_text(ctx, I18n.t("THEY HELD UNTIL THE LAST ROUND"), 178.0, {size = 13.0, color = Color("#ccc6b0"), shadow = 0.5})
	ctx.global_alpha = sub2_a
	center_text(ctx, I18n.t("— no relief ever came —"), 206.0, {size = 11.0, color = Color("#cc9988"), weight = "normal"})
	ctx.global_alpha = 1.0

# ── Coda: Central Command operations room ─────────────────────
# HQ tries to raise Fort Omega. The radio is dead. Four scripted
# transmissions, voiced via TTS, end with an officer accepting
# the loss. Background: dim CRT-green ops room with a wall map.
const COMMAND_LINES := [{at = 1200.0, speaker = "Command", pitch = "low", text = "Fort Omega, this is Central Command. Report your status."}, {at = 5000.0, speaker = "Command", pitch = "low", text = "Fort Omega, do you copy. Over."}, {at = 8500.0, speaker = "Command", pitch = "low", text = "All callsigns be advised — Fort Omega has gone dark."}, {at = 12000.0, speaker = "Command", pitch = "low", text = "God help them."}]

static func d_command_room(ctx: Canvas2D, defeat: Dictionary, ph: Dictionary, now: float) -> void:
	var local: Variant = Js.g(ph, "local")
	# Dim concrete bunker palette
	ctx.fill_style = Color("#080a08")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# CRT phosphor scanlines
	ctx.fill_style = Canvas2D.rgba(40, 140, 80, 0.05)
	var y: float = 22.0
	while y < (CH - 22.0):
		ctx.fill_rect(0.0, y, CW, 1.0)
		y += 3.0
	# Wall map of the city (rectangle with grid + Fort Omega marker)
	var mx: float = 80.0
	var my: float = 60.0
	var mw: float = 360.0
	var mh: float = 200.0
	ctx.fill_style = Color("#0e1610")
	ctx.fill_rect(mx, my, mw, mh)
	ctx.stroke_style = Color("#22441c")
	ctx.line_width = 2.0
	ctx.stroke_rect(mx + 0.5, my + 0.5, mw - 1.0, mh - 1.0)
	# Grid
	ctx.stroke_style = Canvas2D.rgba(40, 140, 80, 0.18)
	ctx.line_width = 1.0
	var x: float = mx + 30.0
	while x < (mx + mw):
		ctx.begin_path()
		ctx.move_to(x, my)
		ctx.line_to(x, my + mh)
		ctx.stroke()
		x += 30.0
	y = my + 30.0
	while y < (my + mh):
		ctx.begin_path()
		ctx.move_to(mx, y)
		ctx.line_to(mx + mw, y)
		ctx.stroke()
		y += 30.0
	# City silhouettes inside the map
	ctx.fill_style = Color("#1a2a18")
	var _t20: Array = [50.0, 110.0, 165.0, 220.0, 290.0]
	for i_i: int in len(_t20):
		var i: float = i_i
		var bx: Variant = _t20[i_i]
		ctx.fill_rect(mx + bx, (my + 90.0) + (fmod(i * 11.0, 30.0)), 22.0 + (fmod(i * 7.0, 18.0)), 50.0 + (fmod(i * 13.0, 40.0)))
	# Fort Omega marker (pulsing red dot, then turns to X after 5s)
	var lost: bool = local > 8500.0
	var fx: float = mx + 60.0
	var fy: float = my + 150.0
	if not (lost):
		var pulse: float = 0.5 + (0.5 * sin(now / 320.0))
		ctx.fill_style = Canvas2D.rgba(255, 60.0 + (pulse * 50.0), 30.0 + (pulse * 30.0), 0.95)
		ctx.begin_path()
		ctx.arc(fx, fy, 6.0 + (pulse * 2.0), 0.0, TAU)
		ctx.fill()
	else:
		ctx.stroke_style = Color("#aa2222")
		ctx.line_width = 3.0
		ctx.begin_path()
		ctx.move_to(fx - 9.0, fy - 9.0)
		ctx.line_to(fx + 9.0, fy + 9.0)
		ctx.move_to(fx - 9.0, fy + 9.0)
		ctx.line_to(fx + 9.0, fy - 9.0)
		ctx.stroke()
	ctx.fill_style = Color("#cccccc")
	ctx.font = "bold 9px monospace"
	ctx.fill_text("FORT OMEGA", fx + 12.0, fy + 3.0)
	# Map label
	ctx.fill_style = Color("#22cc44")
	ctx.font = "bold 10px monospace"
	ctx.fill_text(I18n.t("SECTOR 7-W  /  TACTICAL OVERLAY"), mx + 8.0, my - 6.0)
	# Other outpost labels (already dark by now)
	ctx.fill_style = Color("#553030")
	ctx.font = "8px monospace"
	ctx.fill_text(I18n.t("SITE BRAVO — LOST"), mx + 200.0, my + 60.0)
	ctx.fill_text(I18n.t("SITE ECHO — LOST"), mx + 200.0, my + 84.0)
	ctx.fill_text(I18n.t("SITE NOVA — LOST"), mx + 200.0, my + 108.0)
	# Right console panel: comms terminal
	var px: float = (mx + mw) + 20.0
	var py: Variant = my
	var pw: float = (CW - px) - 60.0
	var ph_: Variant = mh
	ctx.fill_style = Color("#0a0e0a")
	ctx.fill_rect(px, py, pw, ph_)
	ctx.stroke_style = Color("#22441c")
	ctx.line_width = 2.0
	ctx.stroke_rect(px + 0.5, py + 0.5, pw - 1.0, ph_ - 1.0)
	ctx.fill_style = Color("#22cc44")
	ctx.font = "bold 11px monospace"
	ctx.fill_text(I18n.t("COMMS"), px + 8.0, py + 16.0)
	# Waveform animation (alive while a line is being voiced)
	var speak_line: Variant = Js.find(Js.reversed(Js.slice(COMMAND_LINES, )), func(l: Variant) -> Variant:
		return (local >= Js.g(l, "at")) and (local < (Js.g(l, "at") + 4000.0))
	)
	var speaking: bool = not (not (speak_line))
	ctx.stroke_style = (Color("#22cc44") if speaking else Color("#1a4a22"))
	ctx.line_width = 1.5
	var wf_y: float = py + 50.0
	ctx.begin_path()
	var first: bool = true
	x = px + 8.0
	while x < ((px + pw) - 8.0):
		var amp: float = ((sin((x * 0.06) + (now * 0.012)) * 12.0) + (sin((x * 0.14) + (now * 0.02)) * 6.0) if speaking else sin((x * 0.04) + (now * 0.002)) * 1.5)
		if first:
			ctx.move_to(x, wf_y + amp)
			first = false
		else:
			ctx.line_to(x, wf_y + amp)
		x += 3.0
	ctx.stroke()
	# Log lines: each transmission shows up after its at-offset
	ctx.fill_style = Color("#88ee99")
	ctx.font = "9px monospace"
	var log_y: float = py + 84.0
	var _t22: Array = COMMAND_LINES
	for _t21_i: int in len(_t22):
		var l: Variant = _t22[_t21_i]
		if local < Js.g(l, "at"):
			continue
		var txt: String = ("> " + Canvas2D.s(I18n.t(Js.g(l, "text"))))
		var a: float = minf(1.0, (local - Js.g(l, "at")) / 800.0)
		ctx.global_alpha = a
		# Soft wrap
		var max_: float = 36.0
		var s: Variant = txt
		while len(s) > max_:
			var cut: Variant = (s.rfind(" ", max_) if s.rfind(" ", max_) > 0.0 else max_)
			ctx.fill_text(Js.slice(s, 0.0, cut), px + 8.0, log_y)
			log_y += 12.0
			s = Js.slice(s, cut).strip_edges(true, false)
		ctx.fill_text(s, px + 8.0, log_y)
		log_y += 14.0
		ctx.global_alpha = 1.0
	# Officer silhouette at the console (bottom-right desk)
	var ox: float = CW - 130.0
	var oy: float = CH - 40.0
	ctx.fill_style = Color("#1a1a14")
	ctx.fill_rect(ox - 18.0, oy - 6.0, 36.0, 8.0)  # desk
	ctx.fill_style = Color("#0a1410")
	ctx.fill_rect(ox - 8.0, oy - 26.0, 16.0, 20.0)  # torso
	ctx.fill_style = Color("#101a14")
	ctx.begin_path()
	ctx.arc(ox, oy - 32.0, 8.0, 0.0, TAU)
	ctx.fill()  # head
	# Headphones
	ctx.fill_style = Color("#3a3a30")
	ctx.begin_path()
	ctx.arc(ox - 8.0, oy - 32.0, 3.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(ox + 8.0, oy - 32.0, 3.0, 0.0, TAU)
	ctx.fill()
	# CRT screen reflection on the officer's face
	ctx.fill_style = Canvas2D.rgba(40, 180, 80, 0.18)
	ctx.begin_path()
	ctx.arc(ox, oy - 34.0, 9.0, 0.0, TAU)
	ctx.fill()
	# Black bar top + bottom (letterbox)
	ctx.fill_style = Color("#000")
	ctx.fill_rect(0.0, 0.0, CW, 22.0)
	ctx.fill_rect(0.0, CH - 22.0, CW, 22.0)
	# Header band on the top letterbox
	ctx.fill_style = Color("#22cc44")
	ctx.font = "bold 11px monospace"
	ctx.text_align = "center"
	ctx.fill_text(I18n.t("CENTRAL COMMAND  /  OPERATIONS ROOM"), CW / 2.0, 15.0)
	ctx.text_align = "left"
	# Title that lands at the end
	var fade_a: float = minf(1.0, maxf(0.0, (local - 11500.0) / 1200.0))
	if fade_a > 0.0:
		ctx.global_alpha = fade_a
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.78)
		ctx.fill_rect(60.0, CH - 110.0, CW - 120.0, 60.0)
		ctx.fill_style = Color("#e8d0a0")
		ctx.font = "bold 18px monospace"
		ctx.text_align = "center"
		ctx.fill_text(I18n.t("SECTOR 7-W — DARK"), CW / 2.0, CH - 84.0)
		ctx.fill_style = Color("#cc6644")
		ctx.font = "11px monospace"
		ctx.fill_text(I18n.t("all units, all callsigns, no contact"), CW / 2.0, CH - 66.0)
		ctx.text_align = "left"
		ctx.global_alpha = 1.0

# TTS firing for the command coda — fires each line once when its
# at-offset becomes active.
static func schedule_command_voices(defeat: Dictionary, ph: Dictionary) -> void:
	if not (Js.g(defeat, "_cvfired")):
		defeat["_cvfired"] = {}
	if Js.g(ph, "name") != "command":
		return
	var local: Variant = Js.g(ph, "local")
	var _t23: Array = COMMAND_LINES
	for i_i: int in len(_t23):
		var i: float = i_i
		var l: Variant = _t23[i_i]
		if Js.g(defeat, "_cvfired").has(i):
			continue
		if local < Js.g(l, "at"):
			continue
		Js.g(defeat, "_cvfired")[i] = true
		Audio.speak(Js.g(l, "text"), {}, {npc = "command", pitch = Js.g(l, "pitch")})

static func d_defeat_scene(ctx: Canvas2D, defeat: Dictionary, now: float) -> void:
	var elapsed: float = now - (Js.or_(Js.g(defeat, "startedAt"), now))
	schedule_defeat_audio(defeat, elapsed)
	schedule_defender_voices(defeat, elapsed, now)
	var ph: Variant = phase_at(minf(elapsed, DEFEAT_DURATION))
	schedule_command_voices(defeat, ph)
	ctx.save()
	ctx.clear_rect(0.0, 0.0, CW, CH)
	if Js.g(ph, "name") == "breach":
		d_breach(ctx, defeat, ph, now)
	elif Js.g(ph, "name") == "overrun":
		d_overrun(ctx, defeat, ph, now)
	elif Js.g(ph, "name") == "lastStand":
		d_last_stand(ctx, defeat, ph, now)
	elif Js.g(ph, "name") == "silence":
		d_silence(ctx, defeat, ph, now)
	else:
		d_command_room(ctx, defeat, ph, now)
	# Letterboxing
	ctx.fill_style = Color("#000")
	ctx.fill_rect(0.0, 0.0, CW, 22.0)
	ctx.fill_rect(0.0, CH - 22.0, CW, 22.0)
	# Progress bar
	var prog: float = minf(1.0, elapsed / DEFEAT_DURATION)
	ctx.fill_style = Canvas2D.rgba(200, 80, 60, 0.50)
	ctx.fill_rect(20.0, CH - 14.0, (CW - 40.0) * prog, 2.0)
	# SKIP button (top-right)
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.5)
	ctx.fill_rect(CW - 96.0, 28.0, 80.0, 22.0)
	ctx.stroke_style = C.uib
	ctx.stroke_rect(CW - 96.0, 28.0, 80.0, 22.0)
	ctx.fill_style = C.acc
	ctx.font = "bold 11px monospace"
	ctx.text_align = "center"
	ctx.fill_text(I18n.t("SKIP →"), CW - 56.0, 43.0)
	ctx.text_align = "left"
	defeat["_skipBtn"] = {x = CW - 96.0, y = 28.0, w = 80.0, h = 22.0}
	# Radio subtitle for the defender voice lines.
	CineRadio.d_radio_subtitle(ctx, defeat, now)
	ctx.restore()

