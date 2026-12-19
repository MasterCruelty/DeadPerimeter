class_name CineIntro
## Opening cinematic (port of src/render/intro.js): fourteen shots over
## 50 s, from a quiet night in New Haven through the outbreak, the
## police line and the collapse to the convoy and Fort Omega.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)
const WX := float(World.WX)
const WORLD_W := float(World.WORLD_W)

# Convenience entity builders for the cinematic. These are minimal
# records that satisfy dSoldier / dZombie's expectations without
# pulling in the full mkSoldier / mkZombie factories.
static func mk_intro_soldier(opts: Dictionary = {}) -> Variant:
	return {"id": Js.or_(Js.g(opts, "id"), "i"), "name": Js.or_(Js.g(opts, "name"), "X"), "weapon": Js.or_(Js.g(opts, "weapon"), "rifle"), "hp": Js.nz(Js.g(opts, "hp"), 100.0), "maxHp": 100.0, "ammo": Js.nz(Js.g(opts, "ammo"), 30.0), "maxAmmo": 30.0, "state": Js.or_(Js.g(opts, "state"), "idle"), "facing": Js.nz(Js.g(opts, "facing"), 1.0), "civilian": not (not (Js.g(opts, "civilian"))), "bandit": not (not (Js.g(opts, "bandit"))), "police": not (not (Js.g(opts, "police"))), "swat": not (not (Js.g(opts, "swat"))), "onRoof": false, "onExpedition": false, "walkPhase": Js.nz(Js.g(opts, "walkPhase"), (randf() * PI) * 2.0), "lastShot": Js.nz(Js.g(opts, "lastShot"), 0.0), "reloadStart": 0.0, "shootAt": Js.nz(Js.g(opts, "lastShot"), 0.0), "knifeTimer": 0.0, "hurtTimer": 0.0, "recoil": 0.0}

# stable id: the look comes from name + id
static func mk_intro_zombie(opts: Dictionary = {}) -> Variant:
	var type_: Variant = Js.or_(Js.g(opts, "type"), "walker")
	var ztp: Variant = Js.or_(Js.at(CineActors.ZTP, type_), CineActors.ZTP["walker"])
	return {"id": Js.or_(Js.g(opts, "id"), "iz"), "type": type_, "z": ztp, "hp": Js.nz(Js.g(opts, "hp"), Js.g(ztp, "hp")), "maxHp": Js.g(ztp, "hp"), "state": Js.or_(Js.g(opts, "state"), "walk"), "facing": Js.nz(Js.g(opts, "facing"), -1.0), "walkPhase": Js.nz(Js.g(opts, "walkPhase"), (randf() * PI) * 2.0), "atkTimer": 0.0, "hurtTimer": 0.0, "deadAt": 0.0, "activated": true}

# stable: the outfit is picked from the id
# Opening cinematic — storyboarded as 14 distinct shots over 50 s.
# Player feedback v2: every close-up shot should feature a character
# actively *doing* something (firing, fleeing, dying, marching) rather
# than just framing an object. New military-convoy scene bridges the
# collapse and Fort Omega.
const INTRO_DURATION := 50000.0

# ── Timeline ───────────────────────────────────────────────────
const SHOTS := [{"from": 0.0, "to": 3500.0, "draw": "cafeDrinker", "banner": "normal"}, {"from": 3500.0, "to": 7000.0, "draw": "quietStreet", "banner": "normal"}, {"from": 7000.0, "to": 10500.0, "draw": "zombieBite", "banner": "panic"}, {"from": 10500.0, "to": 13500.0, "draw": "familyFleeing", "banner": "panic"}, {"from": 13500.0, "to": 16000.0, "draw": "streetChaos", "banner": "panic"}, {"from": 16000.0, "to": 19500.0, "draw": "copFiring", "banner": "police"}, {"from": 19500.0, "to": 23500.0, "draw": "policeLine", "banner": "police"}, {"from": 23500.0, "to": 26500.0, "draw": "copDragged", "banner": "police"}, {"from": 26500.0, "to": 29500.0, "draw": "lastDefender", "banner": "collapse"}, {"from": 29500.0, "to": 32000.0, "draw": "streetDead", "banner": "collapse"}, {"from": 32000.0, "to": 35500.0, "draw": "convoyWide", "banner": "convoy"}, {"from": 35500.0, "to": 38500.0, "draw": "convoyClose", "banner": "convoy"}, {"from": 38500.0, "to": 42500.0, "draw": "soldierAiming", "banner": "fortOmega"}, {"from": 42500.0, "to": 50000.0, "draw": "fortWide", "banner": "fortOmega"}]

# ── Scene 1: pre-outbreak ─────────────────────────────────
# ── Scene 2: outbreak ─────────────────────────────────────
# ── Scene 3: police containment ───────────────────────────
# ── Scene 4: collapse ─────────────────────────────────────
# ── NEW Scene C: military convoy marching to Fort Omega ────
# ── Scene 5: Fort Omega — the last bulwark ────────────────
static func find_shot(t: Variant) -> Variant:
	for s: Variant in SHOTS:
		if (t >= Js.g(s, "from")) and (t < Js.g(s, "to")):
			return s
	return Js.at(SHOTS, len(SHOTS) - 1.0)

# Fade helpers
# ── Small drawing primitives reused across shots ───────────────
static func d_background_bokeh(ctx: Canvas2D, tint_top: Variant, tint_bot: Variant, light_count: float = 0.0) -> void:
	var g: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, CH)
	g.add_stop(0.0, tint_top)
	g.add_stop(1.0, tint_bot)
	ctx.fill_style = g
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Bokeh blobs (out-of-focus warm dots)
	var i: float = 0.0
	while i < light_count:
		var bx: float = fmod((i * 137.0) + 71.0, CW)
		var by: float = 60.0 + (fmod(i * 97.0, 200.0))
		var r: float = 22.0 + ((fmod(i, 4.0)) * 8.0)
		var alpha: float = 0.1 + ((fmod(i, 5.0)) * 0.04)
		ctx.fill_style = Canvas2D.rgba(255, 200, 130, alpha)
		ctx.begin_path()
		ctx.arc(bx, by, r, 0.0, TAU)
		ctx.fill()
		i += 1.0

static func d_letterbox(ctx: Canvas2D) -> void:
	ctx.fill_style = Color("#000")
	ctx.fill_rect(0.0, 0.0, CW, 22.0)
	ctx.fill_rect(0.0, CH - 22.0, CW, 22.0)

static func d_progress_bar(ctx: Canvas2D, prog: float, color: Variant = Canvas2D.rgba(180, 200, 160, 0.45)) -> void:
	ctx.fill_style = color
	ctx.fill_rect(20.0, CH - 14.0, (CW - 40.0) * prog, 2.0)

static func d_skip_button(ctx: Canvas2D, intro: Dictionary) -> void:
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.5)
	ctx.fill_rect(CW - 96.0, 28.0, 80.0, 22.0)
	ctx.stroke_style = C.uib
	ctx.line_width = 1.0
	ctx.stroke_rect(CW - 96.0, 28.0, 80.0, 22.0)
	ctx.fill_style = C.acc
	ctx.font = "bold 11px monospace"
	ctx.text_align = "center"
	ctx.fill_text(I18n.t("SKIP →"), CW - 56.0, 43.0)
	ctx.text_align = "left"
	intro["_skipBtn"] = {x = CW - 96.0, y = 28.0, w = 80.0, h = 22.0}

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

# ── Shot drawers ───────────────────────────────────────────────
# 1.1 — Café patron checking a phone, the emergency-alert text lighting
# his face. He sets down a coffee cup and starts to rise from his seat
# (worry-into-alarm body language). Café interior bokeh behind.
static func d_shot_cafe_drinker(ctx: Canvas2D, t: Variant, now: float) -> void:
	d_background_bokeh(ctx, Color("#0e1018"), Color("#2a1e16"), 22.0)
	# Café back wall + window glow
	ctx.fill_style = Color("#1f1814")
	ctx.fill_rect(0.0, 0.0, CW, CH - 180.0)
	# Faint pendant lamps
	var lp: float = 80.0
	while lp < CW:
		var grd: VecCanvas.Grad = ctx.radial_gradient(lp, 90.0, 4.0, lp, 90.0, 110.0)
		grd.add_stop(0.0, Canvas2D.rgba(255, 210, 140, 0.55))
		grd.add_stop(1.0, Canvas2D.rgba(255, 210, 140, 0))
		ctx.fill_style = grd
		ctx.fill_rect(lp - 110.0, 0.0, 220.0, 200.0)
		ctx.fill_style = Color("#1a1a1a")
		ctx.fill_rect(lp - 1.0, 0.0, 2.0, 60.0)
		ctx.fill_style = Color("#3a2814")
		ctx.fill_rect(lp - 7.0, 60.0, 14.0, 12.0)
		lp += 180.0
	# Table — wood plank, in the foreground
	ctx.fill_style = Color("#3a2818")
	ctx.fill_rect(0.0, CH - 180.0, CW, 180.0)
	ctx.fill_style = Color("#1f1410")
	ctx.fill_rect(0.0, CH - 180.0, CW, 5.0)
	ctx.stroke_style = Color("#2a1a12")
	ctx.line_width = 1.0
	var g: float = 0.0
	while g < 6.0:
		ctx.begin_path()
		ctx.move_to(0.0, (CH - 160.0) + (g * 24.0))
		ctx.line_to(CW, (CH - 162.0) + (g * 24.0))
		ctx.stroke()
		g += 1.0
	# The patron — three-quarter side view, leaning forward over his
	# coffee, phone close to the face. Drawn with curved silhouettes
	# and anatomy callouts (jaw, neck, shoulder, arm, hand) so the
	# shape reads as a person, not a polygon.
	var px: float = 290.0
	var py: float = CH - 160.0
	var pulse: float = (sin(now / 220.0) * 0.5) + 0.5
	# ── Chair ────────────────────────────────────────────────────
	# Back support (vertical bar tucked behind the figure)
	ctx.fill_style = Color("#1a1410")
	ctx.fill_rect(px - 72.0, py - 96.0, 12.0, 152.0)
	ctx.fill_style = Color("#0e0a08")
	ctx.fill_rect(px - 72.0, py - 96.0, 12.0, 4.0)
	# Top rail of chair back
	ctx.fill_style = Color("#241a12")
	ctx.begin_path()
	ctx.move_to(px - 78.0, py - 98.0)
	ctx.line_to(px - 54.0, py - 102.0)
	ctx.line_to(px - 50.0, py - 90.0)
	ctx.line_to(px - 76.0, py - 86.0)
	ctx.close_path()
	ctx.fill()
	# Seat slat peeking behind the patron (just under the lower back)
	ctx.fill_style = Color("#1a1410")
	ctx.fill_rect(px - 78.0, py + 4.0, 60.0, 6.0)
	# ── Body ─────────────────────────────────────────────────────
	# Sweater base colour
	var sweater: Color = Color("#2d3046")
	var sweater_shadow: Color = Color("#1c1f30")
	var skin: Color = Color("#c69a78")
	var skin_shadow: Color = Color("#9a7256")
	# Back / spine curve — leaning forward over the table
	ctx.fill_style = sweater
	ctx.begin_path()
	# Start at the lumbar, curve up to the shoulder blade, over the
	# shoulder, then down the front of the chest to the lap.
	ctx.move_to(px - 40.0, py + 32.0)
	ctx.bezier_to(px - 56.0, py - 18.0, px - 58.0, py - 70.0, px - 28.0, py - 96.0)  # back
	ctx.bezier_to(px - 10.0, py - 108.0, px + 22.0, py - 104.0, px + 36.0, py - 92.0)  # shoulder line
	ctx.bezier_to(px + 50.0, py - 60.0, px + 56.0, py - 16.0, px + 48.0, py + 20.0)  # chest curve
	ctx.line_to(px + 44.0, py + 56.0)
	ctx.line_to(px - 36.0, py + 56.0)
	ctx.close_path()
	ctx.fill()
	# Shoulder shadow (folds where the arm meets the torso)
	ctx.fill_style = sweater_shadow
	ctx.begin_path()
	ctx.move_to(px + 14.0, py - 94.0)
	ctx.bezier_to(px + 22.0, py - 70.0, px + 28.0, py - 40.0, px + 22.0, py - 16.0)
	ctx.bezier_to(px + 14.0, py - 40.0, px + 8.0, py - 72.0, px + 8.0, py - 92.0)
	ctx.close_path()
	ctx.fill()
	# Spine shadow line down the back
	ctx.begin_path()
	ctx.move_to(px - 38.0, py + 30.0)
	ctx.bezier_to(px - 46.0, py - 10.0, px - 48.0, py - 50.0, px - 30.0, py - 86.0)
	ctx.line_width = 1.5
	ctx.stroke_style = sweater_shadow
	ctx.stroke()
	# ── Neck ─────────────────────────────────────────────────────
	ctx.fill_style = skin
	ctx.begin_path()
	ctx.move_to(px + 4.0, py - 96.0)
	ctx.bezier_to(px + 4.0, py - 104.0, px + 26.0, py - 106.0, px + 28.0, py - 96.0)
	ctx.line_to(px + 28.0, py - 84.0)
	ctx.line_to(px + 4.0, py - 84.0)
	ctx.close_path()
	ctx.fill()
	# Neck shadow under the jaw
	ctx.fill_style = skin_shadow
	ctx.fill_rect(px + 4.0, py - 88.0, 24.0, 4.0)
	# ── Left arm (camera-side): rests on the table, holding the mug ─
	# Upper arm tucked against the torso, forearm extending forward
	ctx.fill_style = sweater
	ctx.begin_path()
	ctx.move_to(px + 38.0, py - 88.0)
	ctx.bezier_to(px + 58.0, py - 78.0, px + 70.0, py - 50.0, px + 70.0, py - 18.0)
	ctx.line_to(px + 80.0, py - 16.0)
	ctx.bezier_to(px + 76.0, py - 52.0, px + 64.0, py - 82.0, px + 46.0, py - 96.0)
	ctx.close_path()
	ctx.fill()
	# Forearm reaching forward
	ctx.begin_path()
	ctx.move_to(px + 66.0, py - 22.0)
	ctx.bezier_to(px + 96.0, py - 22.0, px + 124.0, py - 26.0, px + 142.0, py - 30.0)
	ctx.line_to(px + 142.0, py - 18.0)
	ctx.bezier_to(px + 122.0, py - 14.0, px + 92.0, py - 10.0, px + 68.0, py - 12.0)
	ctx.close_path()
	ctx.fill()
	# Cuff line
	ctx.fill_style = sweater_shadow
	ctx.fill_rect(px + 138.0, py - 30.0, 4.0, 14.0)
	# Hand resting on table — visible knuckles
	ctx.fill_style = skin
	ctx.begin_path()
	ctx.ellipse(px + 152.0, py - 22.0, 12.0, 7.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Thumb
	ctx.begin_path()
	ctx.ellipse(px + 148.0, py - 14.0, 3.0, 4.0, 0.2, 0.0, TAU)
	ctx.fill()
	# Knuckle creases
	ctx.fill_style = skin_shadow
	ctx.fill_rect(px + 150.0, py - 26.0, 8.0, 1.0)
	ctx.fill_rect(px + 150.0, py - 22.0, 8.0, 1.0)
	# ── Right arm (raised, holding the phone close to face) ──────
	# Upper arm — shoulder out, elbow bent up
	ctx.fill_style = sweater
	ctx.begin_path()
	ctx.move_to(px - 4.0, py - 100.0)
	ctx.bezier_to(px - 16.0, py - 116.0, px - 16.0, py - 130.0, px - 8.0, py - 142.0)
	ctx.bezier_to(px + 4.0, py - 138.0, px + 14.0, py - 122.0, px + 14.0, py - 104.0)
	ctx.close_path()
	ctx.fill()
	# Forearm — angles up toward face
	ctx.begin_path()
	ctx.move_to(px - 10.0, py - 138.0)
	ctx.bezier_to(px - 6.0, py - 154.0, px + 4.0, py - 162.0, px + 16.0, py - 162.0)
	ctx.line_to(px + 22.0, py - 150.0)
	ctx.bezier_to(px + 12.0, py - 148.0, px + 4.0, py - 142.0, px + 2.0, py - 130.0)
	ctx.close_path()
	ctx.fill()
	# Wrist + hand gripping the phone
	ctx.fill_style = skin
	ctx.begin_path()
	ctx.ellipse(px + 18.0, py - 158.0, 10.0, 6.0, -0.1, 0.0, TAU)
	ctx.fill()
	# ── Phone (rotated, glowing screen, pulsing alert) ───────────
	ctx.save()
	ctx.translate(px + 26.0, py - 162.0)
	ctx.rotate(-0.18)
	# Bezel
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(-14.0, -28.0, 28.0, 56.0)
	# Screen
	ctx.fill_style = Color("#1a4ccc")
	ctx.fill_rect(-12.0, -26.0, 24.0, 52.0)
	# Pulsing red alert banner
	ctx.fill_style = Canvas2D.rgba(220, 30, 30, 0.6 + (pulse * 0.35))
	ctx.fill_rect(-12.0, -26.0, 24.0, 11.0)
	ctx.fill_style = Color("#fff")
	ctx.font = "bold 4px monospace"
	ctx.text_align = "center"
	ctx.fill_text(I18n.t("CITY ALERT"), 0.0, -19.0)
	ctx.font = "3.5px monospace"
	ctx.fill_text(I18n.t("SHELTER IN"), 0.0, -10.0)
	ctx.fill_text(I18n.t("PLACE NOW"), 0.0, -4.0)
	# Camera bump
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.arc(0.0, -32.0, 2.0, 0.0, TAU)
	ctx.fill()
	ctx.text_align = "left"
	ctx.restore()
	# ── Head ─────────────────────────────────────────────────────
	# Jaw line — egg-shaped, slightly tilted toward the phone
	var hx: float = px + 14.0
	var hy: float = py - 110.0
	ctx.fill_style = skin
	ctx.begin_path()
	ctx.move_to(hx - 18.0, hy - 4.0)
	ctx.bezier_to(hx - 22.0, hy - 28.0, hx - 12.0, hy - 42.0, hx + 4.0, hy - 42.0)
	ctx.bezier_to(hx + 20.0, hy - 42.0, hx + 30.0, hy - 30.0, hx + 30.0, hy - 10.0)
	ctx.bezier_to(hx + 30.0, hy + 4.0, hx + 26.0, hy + 14.0, hx + 14.0, hy + 18.0)
	ctx.bezier_to(hx + 2.0, hy + 22.0, hx - 12.0, hy + 16.0, hx - 18.0, hy + 6.0)
	ctx.close_path()
	ctx.fill()
	# Jaw shadow
	ctx.fill_style = skin_shadow
	ctx.begin_path()
	ctx.move_to(hx - 14.0, hy + 8.0)
	ctx.bezier_to(hx + 4.0, hy + 22.0, hx + 24.0, hy + 14.0, hx + 28.0, hy + 4.0)
	ctx.line_to(hx + 28.0, hy + 8.0)
	ctx.bezier_to(hx + 22.0, hy + 18.0, hx + 0.0, hy + 24.0, hx - 16.0, hy + 12.0)
	ctx.close_path()
	ctx.fill()
	# Ear (small, partial — back side of head)
	ctx.fill_style = skin
	ctx.begin_path()
	ctx.ellipse(hx - 18.0, hy - 8.0, 3.0, 6.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = skin_shadow
	ctx.fill_rect(hx - 19.0, hy - 6.0, 2.0, 3.0)
	# Hair — short, dark, with a forward fringe
	ctx.fill_style = Color("#1f140e")
	ctx.begin_path()
	ctx.move_to(hx - 22.0, hy - 6.0)
	ctx.bezier_to(hx - 24.0, hy - 36.0, hx - 8.0, hy - 50.0, hx + 8.0, hy - 50.0)
	ctx.bezier_to(hx + 26.0, hy - 50.0, hx + 34.0, hy - 36.0, hx + 32.0, hy - 18.0)
	ctx.bezier_to(hx + 28.0, hy - 26.0, hx + 14.0, hy - 30.0, hx + 0.0, hy - 26.0)
	ctx.bezier_to(hx - 10.0, hy - 22.0, hx - 18.0, hy - 16.0, hx - 22.0, hy - 6.0)
	ctx.close_path()
	ctx.fill()
	# Fringe accent (lighter strands)
	ctx.fill_style = Color("#2e1f14")
	ctx.begin_path()
	ctx.ellipse(hx + 4.0, hy - 32.0, 14.0, 5.0, -0.1, 0.0, TAU)
	ctx.fill()
	# Eyebrow (furrowed, slightly slanted)
	ctx.fill_style = Color("#1a120c")
	ctx.begin_path()
	ctx.move_to(hx + 12.0, hy - 16.0)
	ctx.line_to(hx + 26.0, hy - 14.0)
	ctx.line_to(hx + 26.0, hy - 12.0)
	ctx.line_to(hx + 12.0, hy - 13.0)
	ctx.close_path()
	ctx.fill()
	# Eye socket shadow + eye
	ctx.fill_style = skin_shadow
	ctx.fill_rect(hx + 14.0, hy - 11.0, 12.0, 3.0)
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(hx + 18.0, hy - 10.0, 4.0, 2.0)
	# Nose bridge (subtle shadow) + nostril
	ctx.fill_style = skin_shadow
	ctx.begin_path()
	ctx.move_to(hx + 28.0, hy - 8.0)
	ctx.line_to(hx + 32.0, hy - 4.0)
	ctx.line_to(hx + 30.0, hy)
	ctx.line_to(hx + 28.0, hy - 4.0)
	ctx.close_path()
	ctx.fill()
	# Mouth — slightly parted (worried)
	ctx.fill_style = Color("#3a1f1a")
	ctx.fill_rect(hx + 18.0, hy + 8.0, 8.0, 2.0)
	ctx.fill_style = Color("#5a3026")
	ctx.fill_rect(hx + 18.0, hy + 7.0, 8.0, 1.0)
	# Cool blue light spill on face from phone (above + foreground)
	ctx.fill_style = Canvas2D.rgba(40, 90, 210, 0.18 + (pulse * 0.14))
	ctx.begin_path()
	ctx.arc(hx + 18.0, hy - 4.0, 28.0, 0.0, TAU)
	ctx.fill()
	# Highlight on the cheek closest to the phone
	ctx.fill_style = Canvas2D.rgba(150, 180, 230, 0.1 + (pulse * 0.06))
	ctx.begin_path()
	ctx.ellipse(hx + 22.0, hy - 2.0, 10.0, 6.0, -0.2, 0.0, TAU)
	ctx.fill()
	# The half-finished coffee mug + newspaper on the table beside him
	var mx: float = 700.0
	var my: float = CH - 110.0
	# Saucer
	ctx.fill_style = Color("#1a0e08")
	ctx.begin_path()
	ctx.ellipse(mx, my + 28.0, 38.0, 5.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Mug
	ctx.fill_style = Color("#eeeae0")
	ctx.fill_rect(mx - 24.0, my - 30.0, 48.0, 56.0)
	ctx.begin_path()
	ctx.ellipse(mx, my + 26.0, 24.0, 5.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#3a1f12")
	ctx.begin_path()
	ctx.ellipse(mx, my - 30.0, 24.0, 5.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Handle
	ctx.stroke_style = Color("#eeeae0")
	ctx.line_width = 6.0
	ctx.begin_path()
	ctx.arc(mx + 27.0, my - 4.0, 12.0, -PI / 2.2, PI / 2.2)
	ctx.stroke()
	# Steam
	var s: float = 0.0
	while s < 2.0:
		ctx.begin_path()
		var sx: float = (mx - 6.0) + (s * 12.0)
		ctx.move_to(sx, my - 30.0)
		var i: float = 0.0
		while i < 8.0:
			var sy: float = (my - 30.0) - (i * 6.0)
			var wsx: float = sx + (sin(((now / 250.0) + (i * 0.7)) + s) * 7.0)
			ctx.line_to(wsx, sy)
			i += 1.0
		ctx.stroke_style = Canvas2D.rgba(220, 220, 210, 0.16 - (s * 0.04))
		ctx.line_width = 2.5
		ctx.stroke()
		s += 1.0
	# Newspaper folded — partially visible
	var nx: float = 780.0
	var ny: float = CH - 80.0
	ctx.fill_style = Color("#dcd5bc")
	ctx.fill_rect(nx, ny, 110.0, 70.0)
	ctx.fill_style = Color("#1a1a1a")
	ctx.font = "bold 6px monospace"
	ctx.fill_text("NEW HAVEN HERALD", nx + 4.0, ny + 9.0)
	ctx.fill_style = Color("#3a3328")
	ctx.font = "bold 9px monospace"
	ctx.fill_text(I18n.t("QUARANTINE"), nx + 4.0, ny + 24.0)
	ctx.fill_text(I18n.t("EXTENDED"), nx + 4.0, ny + 36.0)
	ctx.fill_style = Color("#5a5040")
	var i: float = 0.0
	while i < 3.0:
		ctx.fill_rect(nx + 4.0, (ny + 44.0) + (i * 6.0), 100.0 - (fmod(i * 18.0, 30.0)), 1.0)
		i += 1.0

# 1.2 — Quiet street wide shot. Silhouettes of pedestrians and a
# parked car under warm sodium lamps.
static func d_shot_quiet_street(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Sky
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, GY - 60.0)
	sg.add_stop(0.0, Color("#0a0e1a"))
	sg.add_stop(1.0, Color("#2a2a35"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, GY - 60.0)
	# Distant skyline
	var sk: Array = [40.0, 140.0, 250.0, 370.0, 480.0, 600.0, 720.0, 830.0]
	var _t0: Array = sk
	for i_i: int in len(_t0):
		var i: float = i_i
		var sx: Variant = _t0[i_i]
		var bh: float = 90.0 + (fmod(i * 47.0, 110.0))
		ctx.fill_style = Color("#0e1218")
		ctx.fill_rect(sx, (GY - 60.0) - bh, 90.0, bh)
		# Random lit windows
		ctx.fill_style = Canvas2D.rgba(255, 220, 140, 0.5)
		var wy: float = ((GY - 60.0) - bh) + 12.0
		while wy < (GY - 70.0):
			var wx: float = sx + 8.0
			while wx < (sx + 82.0):
				if sin((sx * 0.1) + (wy * 0.07)) > -0.2:
					ctx.fill_rect(wx, wy, 7.0, 8.0)
				wx += 14.0
			wy += 18.0
	# Street and sidewalk
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(0.0, GY - 60.0, CW, 60.0)
	ctx.fill_style = Color("#262626")
	ctx.fill_rect(0.0, GY, CW, CH - GY)
	ctx.stroke_style = Color("#777")
	ctx.line_width = 1.0
	ctx.set_line_dash([14.0, 16.0])
	ctx.begin_path()
	ctx.move_to(0.0, GY - 14.0)
	ctx.line_to(CW, GY - 14.0)
	ctx.stroke()
	ctx.set_line_dash([])
	# Lamp posts with warm halos
	var lp: float = 100.0
	while lp < CW:
		ctx.fill_style = Color("#1a1a1a")
		ctx.fill_rect(lp - 1.5, GY - 130.0, 3.0, 70.0)
		ctx.fill_rect(lp - 14.0, GY - 132.0, 16.0, 3.0)
		# Lamp halo
		var grd: VecCanvas.Grad = ctx.radial_gradient(lp - 7.0, GY - 126.0, 2.0, lp - 7.0, GY - 126.0, 80.0)
		grd.add_stop(0.0, Canvas2D.rgba(255, 220, 130, 0.65))
		grd.add_stop(1.0, Canvas2D.rgba(255, 220, 130, 0))
		ctx.fill_style = grd
		ctx.fill_rect(lp - 90.0, GY - 200.0, 180.0, 220.0)
		lp += 240.0
	# Parked car silhouette
	ctx.fill_style = Color("#0e0e10")
	ctx.fill_rect(180.0, GY - 32.0, 90.0, 26.0)
	ctx.fill_rect(190.0, GY - 42.0, 70.0, 14.0)
	ctx.fill_style = Color("#1a1a1a")
	ctx.begin_path()
	ctx.arc(200.0, GY - 4.0, 8.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(252.0, GY - 4.0, 8.0, 0.0, TAU)
	ctx.fill()
	# Tail-light glow
	ctx.fill_style = Canvas2D.rgba(255, 80, 40, 0.8)
	ctx.fill_rect(180.0, GY - 22.0, 3.0, 4.0)
	# Pedestrians walking by — silhouettes with shifting positions
	var peds: Array = [{x = fmod(380.0 + (now * 0.018), CW + 60.0), facing = 1.0}, {x = fmod(520.0 + (now * 0.022), CW + 60.0), facing = 1.0}, {x = (CW + 40.0) - (fmod(now * 0.025, CW + 60.0)), facing = -1.0}]
	var _t1: Array = peds
	for i_i: int in len(_t1):
		var i: float = i_i
		var p: Variant = _t1[i_i]
		var px: Variant = Js.g(p, "x")
		var wob: float = sin((now / 200.0) + i) * 1.2
		ctx.fill_style = Color("#0a0a0a")
		# body
		ctx.fill_rect(px - 4.0, GY - 32.0, 8.0, 24.0)
		# head
		ctx.begin_path()
		ctx.arc(px, GY - 38.0, 4.0, 0.0, TAU)
		ctx.fill()
		# legs
		ctx.fill_rect(px - 4.0, (GY - 8.0) + wob, 3.0, 8.0)
		ctx.fill_rect(px + 1.0, (GY - 8.0) - wob, 3.0, 8.0)
	# A cat crossing the street further down
	var cat_x: float = (fmod(now / 22.0, CW + 80.0)) - 40.0
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(cat_x, GY - 6.0, 14.0, 4.0)
	ctx.fill_rect(cat_x + 10.0, GY - 9.0, 3.0, 3.0)
	ctx.fill_rect(cat_x - 4.0, GY - 4.0, 3.0, 2.0)

# 2.1 — A civilian being attacked: a zombie lunging at and biting the
# shoulder/neck of a screaming woman in foreground. She pushes back at
# its face with one hand. Blood spray. Dramatic close-up.
static func d_shot_zombie_bite(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Apocalyptic red sky with smoke
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, CH)
	sg.add_stop(0.0, Color("#3a0606"))
	sg.add_stop(0.6, Color("#5a1810"))
	sg.add_stop(1.0, Color("#1a0608"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Drifting smoke
	var i: float = 0.0
	while i < 8.0:
		var sx: float = fmod((i * 137.0) + 30.0, CW)
		var sy: float = 40.0 + (fmod(i * 31.0, 140.0))
		ctx.fill_style = Canvas2D.rgba(30, 18, 14, 0.4 + ((fmod(i, 3.0)) * 0.1))
		ctx.begin_path()
		ctx.arc(sx, sy, 50.0 + ((fmod(i, 3.0)) * 14.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Burning building silhouette behind
	ctx.fill_style = Color("#0a0604")
	ctx.fill_rect(0.0, GY - 200.0, CW, 200.0)
	ctx.fill_style = Canvas2D.rgba(255, 90, 30, 0.5)
	i = 0.0
	while i < 4.0:
		var fx: float = (i * 250.0) + 100.0
		ctx.begin_path()
		ctx.move_to(fx - 14.0, GY - 200.0)
		ctx.line_to(fx, (GY - 220.0) + (sin((now / 80.0) + i) * 4.0))
		ctx.line_to(fx + 14.0, GY - 200.0)
		ctx.close_path()
		ctx.fill()
		i += 1.0
	# Street
	ctx.fill_style = Color("#1a0e08")
	ctx.fill_rect(0.0, CH - 40.0, CW, 40.0)
	# Push-struggle animation — small back-and-forth tug
	var tug: float = sin(now / 140.0) * 4.0
	# The victim — woman facing right, head thrown back screaming, hair
	# flying, one arm pushing at the zombie's face. Body silhouette is
	# built from bezier curves (shoulders, ribcage, hips, drape of the
	# coat) instead of stacked vertices so it reads as a person, not a
	# paper cutout.
	var vx: float = (CW * 0.3) + tug
	var vy: float = CH * 0.55
	# ── Coat ────────────────────────────────────────────────────
	# Hem flares slightly with the struggle motion.
	var hem_sway: float = sin(now / 220.0) * 4.0
	ctx.fill_style = Color("#8a5a3a")
	ctx.begin_path()
	ctx.move_to((vx - 52.0) + (hem_sway * 0.3), vy + 130.0)  # hem L
	ctx.bezier_to(vx - 64.0, vy + 60.0, vx - 64.0, vy - 4.0, vx - 58.0, vy - 36.0)  # outer L (waist → ribs)
	ctx.bezier_to(vx - 56.0, vy - 60.0, vx - 48.0, vy - 76.0, vx - 30.0, vy - 82.0)  # L shoulder slope
	ctx.bezier_to(vx - 14.0, vy - 86.0, vx + 8.0, vy - 84.0, vx + 28.0, vy - 76.0)  # collar opening
	ctx.bezier_to(vx + 46.0, vy - 70.0, vx + 56.0, vy - 56.0, vx + 60.0, vy - 32.0)  # R shoulder/ribs
	ctx.bezier_to(vx + 64.0, vy - 4.0, vx + 64.0, vy + 60.0, (vx + 54.0) - (hem_sway * 0.3), vy + 130.0)
	ctx.close_path()
	ctx.fill()
	# Coat front opening (centre seam), suggested with a curved shadow
	ctx.stroke_style = Color("#5a3622")
	ctx.line_width = 2.0
	ctx.begin_path()
	ctx.move_to(vx + 4.0, vy - 78.0)
	ctx.bezier_to(vx + 6.0, vy - 40.0, vx + 2.0, vy + 40.0, vx, vy + 126.0)
	ctx.stroke()
	# Lapel
	ctx.fill_style = Color("#5a3622")
	ctx.begin_path()
	ctx.move_to(vx + 4.0, vy - 78.0)
	ctx.line_to(vx + 26.0, vy - 70.0)
	ctx.line_to(vx + 12.0, vy - 46.0)
	ctx.close_path()
	ctx.fill()
	# Belt — a curved band that follows the waist, with a buckle
	ctx.fill_style = Color("#3a2010")
	ctx.begin_path()
	ctx.move_to(vx - 60.0, vy - 20.0)
	ctx.bezier_to(vx - 30.0, vy - 14.0, vx + 30.0, vy - 14.0, vx + 60.0, vy - 20.0)
	ctx.line_to(vx + 60.0, vy - 12.0)
	ctx.bezier_to(vx + 30.0, vy - 6.0, vx - 30.0, vy - 6.0, vx - 60.0, vy - 12.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#8a6840")
	ctx.fill_rect(vx - 4.0, vy - 18.0, 8.0, 6.0)  # buckle
	# ── Head, tilted back in a scream ───────────────────────────
	# Skull as an ellipse (head, not a sphere) with a jaw drop wedge
	# suggesting the open mouth posture.
	ctx.fill_style = Color("#bf8a6a")
	ctx.begin_path()
	ctx.ellipse(vx + 8.0, vy - 110.0, 30.0, 36.0, -0.15, 0.0, TAU)
	ctx.fill()
	# Neck (visible because the head is thrown back)
	ctx.fill_style = Color("#8a5a3a")
	ctx.begin_path()
	ctx.move_to(vx - 8.0, vy - 80.0)
	ctx.bezier_to(vx - 4.0, vy - 70.0, vx + 14.0, vy - 70.0, vx + 18.0, vy - 80.0)
	ctx.line_to(vx + 18.0, vy - 92.0)
	ctx.line_to(vx - 8.0, vy - 92.0)
	ctx.close_path()
	ctx.fill()
	# Jaw-line shadow (gives the chin its angle)
	ctx.fill_style = Color("#9a6a4e")
	ctx.begin_path()
	ctx.move_to(vx - 18.0, vy - 96.0)
	ctx.bezier_to(vx - 10.0, vy - 80.0, vx + 24.0, vy - 78.0, vx + 32.0, vy - 92.0)
	ctx.bezier_to(vx + 24.0, vy - 88.0, vx - 10.0, vy - 88.0, vx - 18.0, vy - 96.0)
	ctx.close_path()
	ctx.fill()
	# ── Long flowing hair (multiple bezier strands, not flat flaps) ──
	# Behind the head (deepest), drawn first so face overlays it.
	var hair_dark: Color = Color("#1f1208")
	var hair_mid: Color = Color("#2c1812")
	ctx.fill_style = hair_dark
	ctx.begin_path()
	ctx.move_to(vx - 12.0, vy - 130.0)
	ctx.bezier_to(vx - 50.0, vy - 130.0, vx - 86.0, vy - 100.0, vx - 86.0, vy - 60.0)
	ctx.bezier_to(vx - 80.0, vy - 56.0, vx - 60.0, vy - 70.0, vx - 40.0, vy - 86.0)
	ctx.bezier_to(vx - 28.0, vy - 96.0, vx - 18.0, vy - 110.0, vx - 12.0, vy - 130.0)
	ctx.close_path()
	ctx.fill()
	# Mid-length strand at the top crown
	ctx.fill_style = hair_mid
	ctx.begin_path()
	ctx.move_to(vx - 22.0, vy - 138.0)
	ctx.bezier_to(vx - 50.0, vy - 134.0, vx - 70.0, vy - 118.0, vx - 72.0, vy - 96.0)
	ctx.bezier_to(vx - 64.0, vy - 100.0, vx - 46.0, vy - 116.0, vx - 30.0, vy - 128.0)
	ctx.close_path()
	ctx.fill()
	# Wisps flying forward over the brow
	ctx.fill_style = hair_dark
	ctx.begin_path()
	ctx.move_to(vx + 10.0, vy - 140.0)
	ctx.bezier_to(vx + 28.0, vy - 136.0, vx + 38.0, vy - 126.0, vx + 36.0, vy - 110.0)
	ctx.bezier_to(vx + 28.0, vy - 120.0, vx + 16.0, vy - 130.0, vx + 8.0, vy - 130.0)
	ctx.close_path()
	ctx.fill()
	# Skull-cap (top of head where hair is parted)
	ctx.fill_style = hair_mid
	ctx.begin_path()
	ctx.move_to(vx - 18.0, vy - 138.0)
	ctx.bezier_to(vx, vy - 150.0, vx + 22.0, vy - 144.0, vx + 26.0, vy - 130.0)
	ctx.bezier_to(vx + 8.0, vy - 138.0, vx - 8.0, vy - 138.0, vx - 18.0, vy - 138.0)
	ctx.close_path()
	ctx.fill()
	# ── Eyes (round eyeball + iris + pupil, not flat rectangles) ──
	# Eye socket shadow
	ctx.fill_style = Color("#5a3622")
	ctx.begin_path()
	ctx.ellipse(vx + 4.0, vy - 118.0, 5.0, 3.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.ellipse(vx + 16.0, vy - 118.0, 5.0, 3.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Sclera (whites)
	ctx.fill_style = Color("#f0e8d4")
	ctx.begin_path()
	ctx.ellipse(vx + 4.0, vy - 118.0, 4.0, 2.5, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.ellipse(vx + 16.0, vy - 118.0, 4.0, 2.5, 0.0, 0.0, TAU)
	ctx.fill()
	# Iris (terror-wide, looking up and to the right at the zombie)
	ctx.fill_style = Color("#3a2a18")
	ctx.begin_path()
	ctx.arc(vx + 6.0, vy - 119.0, 2.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(vx + 18.0, vy - 119.0, 2.0, 0.0, TAU)
	ctx.fill()
	# Pupils (dilated)
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.arc(vx + 6.0, vy - 119.0, 1.2, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(vx + 18.0, vy - 119.0, 1.2, 0.0, TAU)
	ctx.fill()
	# Eyebrows raised in fear — thin tapered strokes, not bars
	ctx.stroke_style = Color("#3a2010")
	ctx.line_width = 1.6
	ctx.line_cap = "round"
	ctx.begin_path()
	ctx.move_to(vx - 2.0, vy - 126.0)
	ctx.quad_to(vx + 4.0, vy - 130.0, vx + 10.0, vy - 124.0)
	ctx.stroke()
	ctx.begin_path()
	ctx.move_to(vx + 12.0, vy - 124.0)
	ctx.quad_to(vx + 18.0, vy - 130.0, vx + 24.0, vy - 124.0)
	ctx.stroke()
	ctx.line_cap = "butt"
	# Tear streak from the right eye
	ctx.fill_style = Canvas2D.rgba(200, 220, 230, 0.6)
	ctx.begin_path()
	ctx.ellipse(vx + 18.0, vy - 110.0, 1.0, 5.0, 0.0, 0.0, TAU)
	ctx.fill()
	# ── Mouth wide open (screaming) ────────────────────────────
	# Open maw with rounded lip rim + teeth, plus a tongue suggestion.
	ctx.fill_style = Color("#2a0606")
	ctx.begin_path()
	ctx.ellipse(vx + 10.0, vy - 92.0, 10.0, 14.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Lip rim (slightly lighter outer band)
	ctx.stroke_style = Color("#5a2818")
	ctx.line_width = 2.0
	ctx.begin_path()
	ctx.ellipse(vx + 10.0, vy - 92.0, 10.0, 14.0, 0.0, 0.0, TAU)
	ctx.stroke()
	# Upper teeth
	ctx.fill_style = Color("#f0e8d4")
	ctx.fill_rect(vx + 3.0, vy - 100.0, 14.0, 3.0)
	# Tongue
	ctx.fill_style = Color("#7a2a2a")
	ctx.begin_path()
	ctx.ellipse(vx + 10.0, vy - 86.0, 5.0, 3.0, 0.0, 0.0, TAU)
	ctx.fill()
	# ── Pushing arm extended toward the zombie's face ──
	# Drawn as a tapering bezier shape so it has a real elbow + wrist,
	# not just a fat round-capped line.
	ctx.fill_style = Color("#bf8a6a")
	ctx.begin_path()
	ctx.move_to(vx + 32.0, vy - 70.0)  # shoulder
	ctx.bezier_to(vx + 60.0, vy - 76.0, vx + 90.0, vy - 96.0, vx + 116.0, vy - 102.0)  # upper arm/elbow → forearm
	ctx.bezier_to(vx + 118.0, vy - 100.0, vx + 118.0, vy - 98.0, vx + 116.0, vy - 96.0)
	ctx.bezier_to(vx + 90.0, vy - 90.0, vx + 60.0, vy - 70.0, vx + 36.0, vy - 58.0)  # back along underside
	ctx.close_path()
	ctx.fill()
	# Sleeve (coat material covers upper third of the arm)
	ctx.fill_style = Color("#8a5a3a")
	ctx.begin_path()
	ctx.move_to(vx + 30.0, vy - 76.0)
	ctx.bezier_to(vx + 50.0, vy - 80.0, vx + 70.0, vy - 86.0, vx + 80.0, vy - 86.0)
	ctx.line_to(vx + 78.0, vy - 76.0)
	ctx.bezier_to(vx + 60.0, vy - 70.0, vx + 40.0, vy - 64.0, vx + 32.0, vy - 60.0)
	ctx.close_path()
	ctx.fill()
	# Sleeve cuff
	ctx.fill_style = Color("#5a3622")
	ctx.begin_path()
	ctx.move_to(vx + 76.0, vy - 88.0)
	ctx.line_to(vx + 86.0, vy - 90.0)
	ctx.line_to(vx + 84.0, vy - 80.0)
	ctx.line_to(vx + 74.0, vy - 78.0)
	ctx.close_path()
	ctx.fill()
	# Hand splayed in a defensive push (palm-out, fingers spread)
	ctx.fill_style = Color("#bf8a6a")
	ctx.begin_path()
	ctx.ellipse(vx + 116.0, vy - 100.0, 10.0, 8.0, -0.3, 0.0, TAU)
	ctx.fill()
	# Spread fingers
	ctx.stroke_style = Color("#bf8a6a")
	ctx.line_width = 4.0
	ctx.line_cap = "round"
	var f: float = 0.0
	while f < 4.0:
		var ang: float = -1.0 + (f * 0.35)
		ctx.begin_path()
		ctx.move_to(vx + 116.0, vy - 100.0)
		ctx.line_to((vx + 116.0) + (cos(ang) * 14.0), (vy - 100.0) + (sin(ang) * 14.0))
		ctx.stroke()
		f += 1.0
	ctx.line_cap = "butt"
	# The zombie — real in-game dZombie sprite scaled up, in the
	# 'attack' state so its arms are out and it's leaning into the bite.
	# Tug animation moves it slightly toward the victim each frame.
	var zx: float = (CW * 0.65) - tug
	var ZSCALE: float = 4.5
	var bite_z: Variant = mk_intro_zombie({"id": "ib", "type": "walker", "facing": -1.0, "state": "attack", "walkPhase": now / 240.0})
	CineActors.sprite_at(CineActors.d_zombie, ctx, bite_z, zx, CH - 50.0, ZSCALE, now)
	# Blood spray exploding from the bite point on her shoulder
	var bp_x: float = vx + 30.0
	var bp_y: float = vy - 90.0
	# Pool on her coat
	ctx.fill_style = Canvas2D.rgba(120, 4, 4, 0.85)
	ctx.begin_path()
	ctx.ellipse(bp_x, bp_y, 22.0, 14.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Spray droplets in all directions
	i = 0.0
	while i < 18.0:
		var a: float = (((i / 18.0) * PI) * 2.0) + (sin(now / 100.0) * 0.1)
		var dist: float = 40.0 + (absf(sin((now / 60.0) + i)) * 30.0)
		var dx: float = bp_x + (cos(a) * dist)
		var dy: float = bp_y + (sin(a) * dist)
		var r: float = 2.0 + (fmod(i, 3.0))
		ctx.fill_style = Canvas2D.rgba(140, 5, 5, 0.7 - ((fmod(i, 4.0)) * 0.1))
		ctx.begin_path()
		ctx.arc(dx, dy, r, 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Drip lines down her coat
	ctx.stroke_style = Canvas2D.rgba(120, 4, 4, 0.78)
	ctx.line_width = 3.0
	i = 0.0
	while i < 5.0:
		var lx: float = (bp_x - 14.0) + (i * 7.0)
		ctx.begin_path()
		ctx.move_to(lx, bp_y + 6.0)
		ctx.line_to(lx, (bp_y + 60.0) + (fmod(i * 7.0, 30.0)))
		ctx.stroke()
		i += 1.0

# Old reach-through-glass shot, kept as a fallback if SHOTS still
# references it during dev. Unused in the current SHOTS list.
static func _dShotClawingHand_unused(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Dark interior
	ctx.fill_style = Color("#0a0608")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Outside light bleeding through the broken window
	var grd: VecCanvas.Grad = ctx.radial_gradient((CW / 2.0) + 60.0, CH / 2.0, 30.0, (CW / 2.0) + 60.0, CH / 2.0, 380.0)
	grd.add_stop(0.0, Canvas2D.rgba(255, 160, 80, 0.55))
	grd.add_stop(1.0, Canvas2D.rgba(40, 10, 4, 0))
	ctx.fill_style = grd
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Glass frame
	ctx.stroke_style = Color("#0a0a0a")
	ctx.line_width = 6.0
	ctx.stroke_rect(120.0, 60.0, CW - 240.0, CH - 120.0)
	# Crack pattern emanating from the centre
	ctx.stroke_style = Canvas2D.rgba(220, 220, 210, 0.55)
	ctx.line_width = 1.2
	var cx: float = CW / 2.0
	var cy: float = (CH / 2.0) + 10.0
	var i: float = 0.0
	while i < 14.0:
		var a: float = ((i * PI) / 7.0) + 0.2
		ctx.begin_path()
		ctx.move_to(cx, cy)
		var px: Variant = cx
		var py: Variant = cy
		var s: float = 0.0
		while s < 5.0:
			var dist: float = (40.0 + (s * 25.0)) + ((fmod(i, 3.0)) * 10.0)
			px = cx + (cos(a + ((0.2 if fmod(s, 2.0) else -0.2))) * dist)
			py = cy + (sin(a + ((0.2 if fmod(s, 2.0) else -0.2))) * dist)
			ctx.line_to(px, py)
			s += 1.0
		ctx.stroke()
		i += 1.0
	# Hole in the centre
	ctx.fill_style = Color("#070406")
	ctx.begin_path()
	ctx.ellipse(cx, cy, 70.0, 56.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.stroke_style = Canvas2D.rgba(220, 220, 210, 0.7)
	ctx.begin_path()
	ctx.ellipse(cx, cy, 70.0, 56.0, 0.0, 0.0, TAU)
	ctx.stroke()
	# The hand reaching through, fingers extended toward camera
	var reach: float = minf(1.0, t * 1.3)
	var hx: float = cx + (sin(now / 320.0) * 2.0)
	var hy: float = cy + 8.0
	# Wrist (rotten skin)
	ctx.fill_style = Color("#3a4a30")
	ctx.begin_path()
	ctx.ellipse(hx, hy + 30.0, 26.0, 14.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Palm
	ctx.fill_style = Color("#4d6042")
	ctx.begin_path()
	ctx.ellipse(hx, hy + 6.0, 32.0, 26.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Fingers (5)
	var f: float = 0.0
	while f < 5.0:
		var ang: float = (-PI / 2.0) + ((f - 2.0) * 0.32)
		var len_: float = 56.0 + ((12.0 if f == 2.0 else 0.0))
		var fx: float = hx + ((cos(ang) * len_) * reach)
		var fy: float = hy + ((sin(ang) * len_) * reach)
		ctx.stroke_style = Color("#4d6042")
		ctx.line_width = 14.0 - (absf(f - 2.0) * 1.5)
		ctx.line_cap = "round"
		ctx.begin_path()
		ctx.move_to(hx, hy)
		ctx.line_to(fx, fy)
		ctx.stroke()
		# Fingernails dark
		ctx.fill_style = Color("#1a1a14")
		ctx.begin_path()
		ctx.arc(fx, fy, 3.0, 0.0, TAU)
		ctx.fill()
		f += 1.0
	ctx.line_cap = "butt"
	# Blood drips
	var b: float = 0.0
	while b < 5.0:
		var bx: float = (hx - 24.0) + (b * 12.0)
		var drip: float = 30.0 + (fmod((now / 80.0) + (b * 12.0), 90.0))
		ctx.fill_style = Canvas2D.rgba(140, 5, 5, 0.75)
		ctx.begin_path()
		ctx.ellipse(bx, (hy + 30.0) + drip, 2.5, 6.0, 0.0, 0.0, TAU)
		ctx.fill()
		b += 1.0
	# Glass shards still attached around the hole
	ctx.fill_style = Canvas2D.rgba(220, 220, 210, 0.7)
	i = 0.0
	while i < 8.0:
		var a: float = ((i * PI) / 4.0) + 0.4
		var px: float = cx + (cos(a) * 80.0)
		var py: float = cy + (sin(a) * 60.0)
		ctx.begin_path()
		ctx.move_to(px, py)
		ctx.line_to(px + (cos(a) * 12.0), py + (sin(a) * 9.0))
		ctx.line_to(px + (cos(a + 0.2) * 6.0), py + (sin(a + 0.2) * 4.0))
		ctx.close_path()
		ctx.fill()
		i += 1.0

# 2.2 — Silhouette of an adult and a child running, pursuers behind.
static func d_shot_family_fleeing(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Apocalypse-red sky with smoke streaks
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, CH)
	sg.add_stop(0.0, Color("#3a0606"))
	sg.add_stop(0.6, Color("#5a1a10"))
	sg.add_stop(1.0, Color("#0e0606"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Smoke clouds
	var i: float = 0.0
	while i < 8.0:
		var sx: float = fmod((i * 137.0) + 41.0, CW)
		var sy: float = 40.0 + (fmod(i * 31.0, 120.0))
		ctx.fill_style = Canvas2D.rgba(20, 15, 12, 0.35 + ((fmod(i, 3.0)) * 0.1))
		ctx.begin_path()
		ctx.arc(sx, sy, 40.0 + ((fmod(i, 3.0)) * 10.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Distant burning skyline
	i = 0.0
	while i < 6.0:
		var bx: float = 60.0 + (i * 140.0)
		var bh: float = 100.0 + (fmod(i * 41.0, 90.0))
		ctx.fill_style = Color("#0a0604")
		ctx.fill_rect(bx, (GY - 70.0) - bh, 110.0, bh)
		# Flame at the top
		ctx.fill_style = Canvas2D.rgba(255, 120, 40, 0.75)
		ctx.begin_path()
		ctx.move_to(bx + 30.0, (GY - 70.0) - bh)
		ctx.line_to(bx + 20.0, ((GY - 80.0) - bh) + (sin((now / 100.0) + i) * 4.0))
		ctx.line_to(bx + 40.0, (GY - 88.0) - bh)
		ctx.line_to(bx + 60.0, ((GY - 78.0) - bh) - (sin((now / 90.0) + i) * 4.0))
		ctx.line_to(bx + 70.0, (GY - 70.0) - bh)
		ctx.close_path()
		ctx.fill()
		i += 1.0
	# Ground
	ctx.fill_style = Color("#1a0e08")
	ctx.fill_rect(0.0, GY - 6.0, CW, (CH - GY) + 6.0)
	# Crack lines on the asphalt
	ctx.stroke_style = Color("#080404")
	ctx.line_width = 1.5
	i = 0.0
	while i < 5.0:
		ctx.begin_path()
		ctx.move_to(120.0 + (i * 160.0), GY)
		ctx.line_to(140.0 + (i * 160.0), GY + 30.0)
		ctx.line_to(180.0 + (i * 160.0), GY + 5.0)
		ctx.stroke()
		i += 1.0
	# Camera "tracks" the family from right to left — at t=0 they're
	# far right, at t=1 they're at mid-left, with pursuers gaining.
	# Silhouettes against the fire-glow horizon — drawn with curved
	# running anatomy (leaning torso, swinging arms, mid-stride legs)
	# so they read as people in motion, not stick figures.
	var fx: float = (CW * 0.7) - (t * 280.0)
	var wob: float = sin(now / 130.0) * 2.5
	var stride: float = sin(now / 100.0)
	var arm_swing: float = sin((now / 100.0) + PI)
	var silhouette: Color = Color("#0a0606")
	# ── Adult (leaning forward in a run, free arm pumping back) ──
	ctx.fill_style = silhouette
	# Torso (leaning forward)
	ctx.begin_path()
	ctx.move_to(fx - 7.0, (GY - 60.0) + (wob * 0.4))
	ctx.bezier_to(fx - 10.0, GY - 50.0, fx - 10.0, GY - 38.0, fx - 8.0, GY - 30.0)
	ctx.line_to(fx + 6.0, GY - 28.0)
	ctx.bezier_to(fx + 8.0, GY - 40.0, fx + 8.0, GY - 54.0, fx + 5.0, (GY - 62.0) + (wob * 0.4))
	ctx.close_path()
	ctx.fill()
	# Head + neck
	ctx.begin_path()
	ctx.ellipse(fx + 1.0, (GY - 70.0) + (wob * 0.4), 6.0, 7.0, 0.1, 0.0, TAU)
	ctx.fill()
	ctx.fill_rect(fx - 2.0, (GY - 64.0) + (wob * 0.4), 5.0, 4.0)
	# Hair flying back
	ctx.begin_path()
	ctx.move_to(fx + 4.0, GY - 76.0)
	ctx.line_to(fx + 12.0, GY - 70.0)
	ctx.line_to(fx + 6.0, GY - 68.0)
	ctx.close_path()
	ctx.fill()
	# Forward arm pulling the child (leading toward the child)
	ctx.begin_path()
	ctx.move_to(fx - 4.0, GY - 50.0)
	ctx.bezier_to(fx - 12.0, GY - 46.0, fx - 20.0, GY - 40.0, fx - 24.0, GY - 36.0)
	ctx.line_to(fx - 22.0, GY - 32.0)
	ctx.bezier_to(fx - 16.0, GY - 36.0, fx - 8.0, GY - 42.0, fx - 2.0, GY - 46.0)
	ctx.close_path()
	ctx.fill()
	# Free arm pumping back (running motion)
	var back_arm_y: float = (GY - 44.0) + (arm_swing * 6.0)
	ctx.begin_path()
	ctx.move_to(fx + 5.0, GY - 52.0)
	ctx.bezier_to(fx + 14.0, GY - 50.0, fx + 20.0, back_arm_y, fx + 22.0, back_arm_y + 4.0)
	ctx.line_to(fx + 18.0, back_arm_y + 6.0)
	ctx.bezier_to(fx + 14.0, back_arm_y + 2.0, fx + 8.0, GY - 48.0, fx + 3.0, GY - 48.0)
	ctx.close_path()
	ctx.fill()
	# Mid-stride legs — one forward, one back-pushing
	ctx.begin_path()
	# Forward leg (thigh bent up, calf down)
	ctx.move_to(fx - 6.0, GY - 30.0)
	ctx.bezier_to(fx - 12.0, GY - 22.0, (fx - 14.0) + (stride * 4.0), GY - 12.0, (fx - 12.0) + (stride * 6.0), GY - 6.0)
	ctx.line_to((fx - 8.0) + (stride * 6.0), GY - 6.0)
	ctx.bezier_to((fx - 8.0) + (stride * 4.0), GY - 12.0, fx - 4.0, GY - 22.0, fx - 2.0, GY - 30.0)
	ctx.close_path()
	ctx.fill()
	# Back-pushing leg (extended behind)
	ctx.begin_path()
	ctx.move_to(fx + 2.0, GY - 30.0)
	ctx.bezier_to(fx + 6.0, GY - 22.0, (fx + 10.0) - (stride * 4.0), GY - 14.0, (fx + 12.0) - (stride * 6.0), GY - 8.0)
	ctx.line_to((fx + 16.0) - (stride * 6.0), GY - 8.0)
	ctx.bezier_to((fx + 14.0) - (stride * 4.0), GY - 14.0, fx + 10.0, GY - 22.0, fx + 6.0, GY - 30.0)
	ctx.close_path()
	ctx.fill()
	# Feet
	ctx.fill_rect((fx - 14.0) + (stride * 6.0), GY - 7.0, 7.0, 3.0)
	ctx.fill_rect((fx + 10.0) - (stride * 6.0), GY - 9.0, 7.0, 3.0)
	# ── Child (small, being pulled along, struggling to keep up) ──
	var cx: float = fx - 28.0
	var child_stride: float = sin(now / 90.0)
	# Torso (smaller, more upright)
	ctx.begin_path()
	ctx.move_to(cx - 5.0, (GY - 34.0) + (wob * 0.3))
	ctx.bezier_to(cx - 7.0, GY - 28.0, cx - 7.0, GY - 22.0, cx - 5.0, GY - 18.0)
	ctx.line_to(cx + 4.0, GY - 18.0)
	ctx.bezier_to(cx + 6.0, GY - 24.0, cx + 6.0, GY - 30.0, cx + 3.0, (GY - 35.0) + (wob * 0.3))
	ctx.close_path()
	ctx.fill()
	# Head (proportionally bigger relative to body)
	ctx.begin_path()
	ctx.arc(cx, (GY - 40.0) + (wob * 0.3), 5.0, 0.0, TAU)
	ctx.fill()
	# Hair (longer, flying back)
	ctx.begin_path()
	ctx.move_to(cx + 3.0, GY - 42.0)
	ctx.line_to(cx + 10.0, GY - 38.0)
	ctx.line_to(cx + 4.0, GY - 36.0)
	ctx.close_path()
	ctx.fill()
	# Reaching arm (gripping adult's hand)
	ctx.begin_path()
	ctx.move_to(cx + 3.0, GY - 28.0)
	ctx.bezier_to(cx + 9.0, GY - 28.0, cx + 16.0, GY - 32.0, cx + 20.0, GY - 34.0)
	ctx.line_to(cx + 20.0, GY - 30.0)
	ctx.bezier_to(cx + 14.0, GY - 28.0, cx + 8.0, GY - 24.0, cx + 4.0, GY - 24.0)
	ctx.close_path()
	ctx.fill()
	# Trailing arm (small backswing)
	ctx.begin_path()
	ctx.move_to(cx - 4.0, GY - 28.0)
	ctx.bezier_to(cx - 8.0, GY - 26.0, cx - 10.0, GY - 22.0, cx - 9.0, GY - 18.0)
	ctx.line_to(cx - 6.0, GY - 20.0)
	ctx.close_path()
	ctx.fill()
	# Legs mid-stride
	ctx.begin_path()
	ctx.move_to(cx - 4.0, GY - 18.0)
	ctx.bezier_to(cx - 6.0, GY - 12.0, (cx - 6.0) + (child_stride * 3.0), GY - 8.0, (cx - 6.0) + (child_stride * 4.0), GY - 4.0)
	ctx.line_to((cx - 3.0) + (child_stride * 4.0), GY - 4.0)
	ctx.bezier_to((cx - 3.0) + (child_stride * 3.0), GY - 10.0, cx - 1.0, GY - 14.0, cx - 1.0, GY - 18.0)
	ctx.close_path()
	ctx.fill()
	ctx.begin_path()
	ctx.move_to(cx + 2.0, GY - 18.0)
	ctx.bezier_to(cx + 4.0, GY - 12.0, (cx + 6.0) - (child_stride * 3.0), GY - 8.0, (cx + 6.0) - (child_stride * 4.0), GY - 4.0)
	ctx.line_to((cx + 9.0) - (child_stride * 4.0), GY - 4.0)
	ctx.bezier_to((cx + 9.0) - (child_stride * 3.0), GY - 10.0, cx + 5.0, GY - 14.0, cx + 5.0, GY - 18.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_rect((cx - 8.0) + (child_stride * 4.0), GY - 5.0, 5.0, 2.0)
	ctx.fill_rect((cx + 4.0) - (child_stride * 4.0), GY - 5.0, 5.0, 2.0)
	# Pursuers — 3 zombie silhouettes behind, slightly slower, with
	# a stumbling gait (uneven leg lengths + arms reaching forward).
	var p: float = 0.0
	while p < 3.0:
		var px: float = ((CW * 1.05) - (t * 240.0)) + (p * 36.0)
		var wb: float = sin((now / 240.0) + p) * 1.6
		var z_stride: float = sin((now / 180.0) + (p * 1.7))
		ctx.fill_style = Color("#1a261a")
		# Hunched torso
		ctx.begin_path()
		ctx.move_to(px - 6.0, (GY - 56.0) + wb)
		ctx.bezier_to(px - 10.0, GY - 46.0, px - 10.0, GY - 34.0, px - 7.0, GY - 26.0)
		ctx.line_to(px + 7.0, GY - 26.0)
		ctx.bezier_to(px + 10.0, GY - 36.0, px + 10.0, GY - 48.0, px + 6.0, (GY - 58.0) + wb)
		ctx.close_path()
		ctx.fill()
		# Sloped head
		ctx.begin_path()
		ctx.ellipse((px - 1.0) + (wb * 0.3), (GY - 64.0) + wb, 5.0, 6.0, 0.2, 0.0, TAU)
		ctx.fill()
		# Outstretched arms (one higher, one lower)
		ctx.begin_path()
		ctx.move_to(px - 4.0, GY - 50.0)
		ctx.bezier_to(px - 14.0, GY - 52.0, px - 22.0, GY - 48.0, px - 26.0, GY - 44.0)
		ctx.line_to(px - 24.0, GY - 40.0)
		ctx.bezier_to(px - 18.0, GY - 44.0, px - 10.0, GY - 46.0, px - 2.0, GY - 46.0)
		ctx.close_path()
		ctx.fill()
		ctx.begin_path()
		ctx.move_to(px + 4.0, GY - 48.0)
		ctx.bezier_to(px + 14.0, GY - 46.0, px + 22.0, GY - 40.0, px + 26.0, GY - 36.0)
		ctx.line_to(px + 24.0, GY - 32.0)
		ctx.bezier_to(px + 16.0, GY - 38.0, px + 8.0, GY - 42.0, px + 2.0, GY - 44.0)
		ctx.close_path()
		ctx.fill()
		# Uneven legs (zombie stumble)
		ctx.begin_path()
		ctx.move_to(px - 5.0, GY - 28.0)
		ctx.bezier_to(px - 7.0, GY - 20.0, (px - 7.0) + (z_stride * 2.0), GY - 12.0, (px - 6.0) + (z_stride * 3.0), GY - 6.0)
		ctx.line_to((px - 3.0) + (z_stride * 3.0), GY - 6.0)
		ctx.bezier_to((px - 3.0) + (z_stride * 2.0), GY - 12.0, px - 1.0, GY - 20.0, px - 1.0, GY - 28.0)
		ctx.close_path()
		ctx.fill()
		ctx.begin_path()
		ctx.move_to(px + 1.0, GY - 28.0)
		ctx.bezier_to(px + 3.0, GY - 18.0, (px + 5.0) - (z_stride * 2.0), GY - 10.0, (px + 6.0) - (z_stride * 3.0), GY - 4.0)
		ctx.line_to((px + 9.0) - (z_stride * 3.0), GY - 4.0)
		ctx.bezier_to((px + 9.0) - (z_stride * 2.0), GY - 12.0, px + 5.0, GY - 20.0, px + 5.0, GY - 28.0)
		ctx.close_path()
		ctx.fill()
		p += 1.0

# 2.3 — Pull-back: chaotic street with many silhouettes and rubble.
static func d_shot_street_chaos(ctx: Canvas2D, t: Variant, now: float) -> void:
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, CH)
	sg.add_stop(0.0, Color("#2a0a08"))
	sg.add_stop(1.0, Color("#0e0606"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Smoke
	var i: float = 0.0
	while i < 10.0:
		var sx: float = fmod((i * 99.0) + 30.0, CW)
		var sy: float = 30.0 + (fmod(i * 19.0, 140.0))
		ctx.fill_style = Canvas2D.rgba(20, 15, 12, 0.3 + ((fmod(i, 3.0)) * 0.1))
		ctx.begin_path()
		ctx.arc(sx, sy, 30.0 + ((fmod(i, 4.0)) * 8.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Burning skyline
	i = 0.0
	while i < 8.0:
		var bx: float = i * 120.0
		var bh: float = 80.0 + (fmod(i * 31.0, 130.0))
		ctx.fill_style = Color("#0a0604")
		ctx.fill_rect(bx, (GY - 90.0) - bh, 100.0, bh)
		if fmod(i, 2.0):
			ctx.fill_style = Canvas2D.rgba(255, 110, 40, 0.7)
			ctx.begin_path()
			ctx.move_to(bx + 20.0, (GY - 90.0) - bh)
			ctx.line_to(bx + 40.0, ((GY - 110.0) - bh) + (sin((now / 100.0) + i) * 4.0))
			ctx.line_to(bx + 60.0, (GY - 90.0) - bh)
			ctx.close_path()
			ctx.fill()
		i += 1.0
	ctx.fill_style = Color("#1a0e08")
	ctx.fill_rect(0.0, GY - 60.0, CW, (CH - GY) + 60.0)
	# Overturned car in the foreground
	ctx.fill_style = Color("#181818")
	ctx.fill_rect(120.0, GY - 30.0, 130.0, 30.0)
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(150.0, GY - 50.0, 70.0, 20.0)
	# Wheels (one up in the air)
	ctx.fill_style = Color("#1a1a1a")
	ctx.begin_path()
	ctx.arc(140.0, GY + 4.0, 10.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(220.0, GY + 4.0, 10.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(160.0, GY - 56.0, 8.0, 0.0, TAU)
	ctx.fill()
	# Burning on the bottom
	ctx.fill_style = Canvas2D.rgba(255, 120, 40, 0.7)
	i = 0.0
	while i < 5.0:
		var fx: float = 140.0 + (i * 24.0)
		ctx.begin_path()
		ctx.move_to(fx - 5.0, GY)
		ctx.line_to(fx, (GY - 22.0) + (sin((now / 80.0) + i) * 3.0))
		ctx.line_to(fx + 5.0, GY)
		ctx.close_path()
		ctx.fill()
		i += 1.0
	# Many small silhouettes running every which way
	var fleeing: float = 14.0
	i = 0.0
	while i < fleeing:
		var dir: float = (1.0 if fmod(i, 2.0) else -1.0)
		var x: float = fmod((i * 71.0) + (now * 0.12), CW)
		var xx: Variant = (x if dir > 0.0 else CW - x)
		var wob: float = sin((now / 160.0) + i) * 1.4
		ctx.fill_style = Color("#0a0606")
		ctx.fill_rect(xx - 3.0, (GY - 30.0) + (wob * 0.3), 6.0, 22.0)
		ctx.begin_path()
		ctx.arc(xx, GY - 36.0, 3.0, 0.0, TAU)
		ctx.fill()
		ctx.fill_rect(xx - 3.0, GY - 8.0, 2.5, 8.0)
		ctx.fill_rect(xx, GY - 8.0, 2.5, 8.0)
		i += 1.0
	# A few zombie silhouettes mixed in
	i = 0.0
	while i < 6.0:
		var x: float = (320.0 + (i * 80.0)) + (sin((now / 250.0) + i) * 5.0)
		ctx.fill_style = Color("#1a261a")
		ctx.fill_rect(x - 4.0, GY - 32.0, 8.0, 26.0)
		ctx.begin_path()
		ctx.arc(x, GY - 38.0, 4.0, 0.0, TAU)
		ctx.fill()
		ctx.fill_rect(x - 8.0, GY - 22.0, 4.0, 2.0)
		ctx.fill_rect(x + 4.0, GY - 22.0, 4.0, 2.0)
		i += 1.0
	# Red alert pulse
	var p: float = (sin(now / 250.0) * 0.5) + 0.5
	ctx.fill_style = Canvas2D.rgba(180, 30, 30, 0.08 + (p * 0.1))
	ctx.fill_rect(0.0, 0.0, CW, CH)

# 3.1 — Police officer in tactical stance, both hands on pistol,
# FIRING at off-screen zombies on the right. Bright muzzle flash,
# brass casings ejecting. Backlit by the strobing light bar of his
# cruiser. Full mid-shot, ¾ side view.
static func d_shot_cop_firing(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Dark backdrop with cool/warm rim contrast
	ctx.fill_style = Color("#06080c")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Police cruiser silhouette behind, with red/blue light bar pulsing
	var lb_phase: float = fmod(floorf(now / 200.0), 2.0)
	ctx.fill_style = Color("#11141a")
	ctx.fill_rect(0.0, CH - 220.0, CW, 130.0)
	ctx.fill_style = Color("#0a1418")
	ctx.fill_rect(60.0, CH - 280.0, CW - 120.0, 60.0)  # car body
	ctx.fill_style = Color("#f4f4f4")
	ctx.fill_rect(60.0, CH - 240.0, CW - 120.0, 12.0)  # white stripe
	# Light bar
	ctx.fill_style = (Color("#cc1818") if lb_phase else Color("#1a4ccc"))
	ctx.fill_rect((CW / 2.0) - 100.0, CH - 296.0, 90.0, 14.0)
	ctx.fill_style = (Color("#1a4ccc") if lb_phase else Color("#cc1818"))
	ctx.fill_rect((CW / 2.0) + 10.0, CH - 296.0, 90.0, 14.0)
	# Light halo on the sky
	var halo: VecCanvas.Grad = ctx.radial_gradient(CW / 2.0, CH - 280.0, 20.0, CW / 2.0, CH - 280.0, 360.0)
	halo.add_stop(0.0, (Canvas2D.rgba(220, 30, 30, 0.28) if lb_phase else Canvas2D.rgba(40, 80, 220, 0.32)))
	halo.add_stop(1.0, Canvas2D.rgba(0, 0, 0, 0))
	ctx.fill_style = halo
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Ground in foreground
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(0.0, CH - 90.0, CW, 90.0)
	# Brass casings on the ground (clinking)
	var i: float = 0.0
	while i < 5.0:
		var cx2: float = (240.0 + (i * 60.0)) + (sin((now / 200.0) + i) * 6.0)
		ctx.fill_style = Color("#c4a850")
		ctx.fill_rect(cx2, (CH - 80.0) + (fmod(i, 3.0)), 6.0, 3.0)
		i += 1.0
	# The officer — drawn via the real in-game dSoldier sprite with the
	# police palette, scaled up to fill the close-up. State 'shoot'
	# animates the recoil pose; a muzzle-flash overlay is layered on top.
	var ox: float = (CW / 2.0) - 60.0
	var oy: float = CH - 60.0
	var SCALE: float = 5.0
	var flash_on: bool = (fmod(floorf(now / 140.0), 2.0)) == 0.0
	var officer: Variant = mk_intro_soldier({"name": "NHPD-0451", "weapon": "pistol", "police": true, "state": ("shoot" if flash_on else "idle"), "facing": 1.0, "lastShot": now - 40.0})
	var mz_o: Variant = CineActors.sprite_at(CineActors.d_soldier, ctx, officer, ox, oy, SCALE, now)
	# MUZZLE FLASH overlay at the pistol barrel (timed pulses)
	if flash_on:
		var _t2: Variant = Js.or_(mz_o, [ox + 90.0, oy - 215.0])
		var fx: Variant = _t2[0]
		var fy: Variant = _t2[1]
		var fgr: VecCanvas.Grad = ctx.radial_gradient(fx, fy, 4.0, fx, fy, 110.0)
		fgr.add_stop(0.0, Canvas2D.rgba(255, 255, 220, 1))
		fgr.add_stop(0.35, Canvas2D.rgba(255, 180, 60, 0.75))
		fgr.add_stop(1.0, Canvas2D.rgba(180, 40, 10, 0))
		ctx.fill_style = fgr
		ctx.fill_rect(fx - 110.0, fy - 110.0, 220.0, 220.0)
		# Bright triangular core
		ctx.fill_style = Canvas2D.rgba(255, 255, 210, 0.95)
		ctx.begin_path()
		ctx.move_to(fx, fy - 18.0)
		ctx.line_to(fx + 60.0, fy)
		ctx.line_to(fx + 90.0, fy - 6.0)
		ctx.line_to(fx + 60.0, fy + 12.0)
		ctx.line_to(fx, fy + 18.0)
		ctx.close_path()
		ctx.fill()
		# Light spill on officer's face + chest
		var sp: VecCanvas.Grad = ctx.radial_gradient(fx - 50.0, fy + 10.0, 10.0, fx - 50.0, fy + 10.0, 120.0)
		sp.add_stop(0.0, Canvas2D.rgba(255, 200, 120, 0.28))
		sp.add_stop(1.0, Canvas2D.rgba(255, 200, 120, 0))
		ctx.fill_style = sp
		ctx.fill_rect(fx - 170.0, fy - 110.0, 240.0, 240.0)
		# Ejecting brass casing
		var ej_t: float = fmod(now / 140.0, 1.0)
		var ecx: float = (fx - 32.0) + (ej_t * 40.0)
		var ecy: float = ((fy - 30.0) - (ej_t * 30.0)) + ((ej_t * ej_t) * 60.0)
		ctx.fill_style = Color("#c4a850")
		ctx.fill_rect(ecx, ecy, 6.0, 3.0)
	# Bullet streaks heading off-frame right (showing the bullets in air)
	i = 0.0
	while i < 4.0:
		var bx: float = ((ox + 200.0) + (i * 80.0)) + (fmod(now * 1.2, 80.0))
		if bx > CW:
			i += 1.0
			continue
		ctx.fill_style = Canvas2D.rgba(255, 230, 140, 0.85)
		ctx.fill_rect(bx, oy - 192.0, 36.0, 1.4)
		i += 1.0

# Old badge-flash close-up, kept as a fallback (unused).
static func _dShotBadgeFlash_unused(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Pitch-black background with deep blue rim light
	ctx.fill_style = Color("#040608")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Cool rim light from above
	var grd: VecCanvas.Grad = ctx.radial_gradient(CW / 2.0, 60.0, 20.0, CW / 2.0, 60.0, 380.0)
	grd.add_stop(0.0, Canvas2D.rgba(40, 80, 140, 0.35))
	grd.add_stop(1.0, Canvas2D.rgba(0, 0, 0, 0))
	ctx.fill_style = grd
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Officer's chest in foreground (huge — close-up)
	ctx.fill_style = Color("#0e1622")
	ctx.fill_rect((CW / 2.0) - 220.0, 80.0, 440.0, CH)
	# Yellow tactical vest stripe
	ctx.fill_style = Color("#c4a838")
	ctx.fill_rect((CW / 2.0) - 220.0, CH - 240.0, 440.0, 22.0)
	# The badge — central, golden, with engraved letters
	var bx: float = CW / 2.0
	var by: float = 280.0
	# Outer star
	ctx.fill_style = Color("#b88828")
	ctx.begin_path()
	var i: float = 0.0
	while i < 14.0:
		var ang: float = (-PI / 2.0) + ((i * PI) / 7.0)
		var r: float = (92.0 if (fmod(i, 2.0)) == 0.0 else 56.0)
		var px: float = bx + (cos(ang) * r)
		var py: float = by + (sin(ang) * r)
		if i == 0.0:
			ctx.move_to(px, py)
		else:
			ctx.line_to(px, py)
		i += 1.0
	ctx.close_path()
	ctx.fill()
	# Inner shield
	ctx.fill_style = Color("#dfb84a")
	ctx.begin_path()
	ctx.ellipse(bx, by, 52.0, 60.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#a07820")
	ctx.fill_rect(bx - 50.0, by - 4.0, 100.0, 6.0)
	# Badge text
	ctx.fill_style = Color("#3a2810")
	ctx.font = "bold 12px monospace"
	ctx.text_align = "center"
	ctx.fill_text("NHPD", bx, by - 14.0)
	ctx.font = "bold 22px monospace"
	ctx.fill_text("0451", bx, by + 22.0)
	ctx.font = "bold 8px monospace"
	ctx.fill_text(I18n.t("NEW HAVEN POLICE"), bx, by + 40.0)
	ctx.text_align = "left"
	# Hand grip on pistol intruding from the right edge — close
	ctx.fill_style = Color("#1a1814")
	# Pistol body
	ctx.fill_rect(CW - 280.0, CH - 200.0, 160.0, 36.0)
	# Slide on top
	ctx.fill_style = Color("#0a0808")
	ctx.fill_rect(CW - 290.0, CH - 210.0, 170.0, 16.0)
	# Grip
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.move_to(CW - 240.0, CH - 164.0)
	ctx.line_to(CW - 200.0, CH - 100.0)
	ctx.line_to(CW - 150.0, CH - 100.0)
	ctx.line_to(CW - 170.0, CH - 164.0)
	ctx.close_path()
	ctx.fill()
	# Hand
	ctx.fill_style = Color("#bf8a6a")
	ctx.fill_rect(CW - 200.0, CH - 178.0, 70.0, 60.0)
	# Trigger finger
	ctx.fill_style = Color("#a07252")
	ctx.fill_rect(CW - 220.0, CH - 172.0, 22.0, 8.0)
	# Muzzle flash — bright explosion at the barrel tip
	var flash_on: bool = (fmod(floorf(now / 220.0), 3.0)) == 0.0
	if flash_on or (t < 0.3):
		var fx: float = CW - 296.0
		var fy: float = CH - 196.0
		# Outer halo
		var fgr: VecCanvas.Grad = ctx.radial_gradient(fx, fy, 4.0, fx, fy, 120.0)
		fgr.add_stop(0.0, Canvas2D.rgba(255, 230, 140, 1))
		fgr.add_stop(0.4, Canvas2D.rgba(255, 160, 40, 0.65))
		fgr.add_stop(1.0, Canvas2D.rgba(180, 40, 10, 0))
		ctx.fill_style = fgr
		ctx.fill_rect(fx - 120.0, fy - 120.0, 240.0, 240.0)
		# Bright core
		ctx.fill_style = Canvas2D.rgba(255, 255, 210, 0.95)
		ctx.begin_path()
		ctx.move_to(fx, fy)
		ctx.line_to(fx - 60.0, fy - 26.0)
		ctx.line_to(fx - 90.0, fy)
		ctx.line_to(fx - 60.0, fy + 26.0)
		ctx.close_path()
		ctx.fill()
		# Light spill onto the badge
		ctx.fill_style = Canvas2D.rgba(255, 200, 120, 0.35)
		ctx.begin_path()
		ctx.ellipse(bx + 40.0, by + 4.0, 80.0, 70.0, 0.0, 0.0, TAU)
		ctx.fill()

# 3.2 — Wider police containment line: cars, officers firing, zombies.
static func d_shot_police_line(ctx: Canvas2D, t: Variant, now: float) -> void:
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, CH)
	sg.add_stop(0.0, Color("#1a0e10"))
	sg.add_stop(1.0, Color("#0a0606"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Distant city in flames
	var i: float = 0.0
	while i < 6.0:
		var bx: float = i * 160.0
		var bh: float = 70.0 + (fmod(i * 23.0, 90.0))
		ctx.fill_style = Color("#0a0604")
		ctx.fill_rect(bx, (GY - 110.0) - bh, 120.0, bh)
		if fmod(i, 2.0):
			ctx.fill_style = Canvas2D.rgba(255, 90, 30, 0.5)
			ctx.begin_path()
			ctx.move_to(bx + 30.0, (GY - 110.0) - bh)
			ctx.line_to(bx + 50.0, (GY - 130.0) - bh)
			ctx.line_to(bx + 70.0, (GY - 110.0) - bh)
			ctx.close_path()
			ctx.fill()
		i += 1.0
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(0.0, GY - 50.0, CW, (CH - GY) + 50.0)
	# Lane lines
	ctx.stroke_style = Color("#888")
	ctx.line_width = 1.0
	ctx.set_line_dash([16.0, 18.0])
	ctx.begin_path()
	ctx.move_to(0.0, GY - 12.0)
	ctx.line_to(CW, GY - 12.0)
	ctx.stroke()
	ctx.set_line_dash([])
	# Two police cars in foreground with flashing lights
	var cars: Array = [180.0, 380.0]
	var _t3: Array = cars
	for ci_i: int in len(_t3):
		var ci: float = ci_i
		var cx: Variant = _t3[ci_i]
		var cy: float = GY - 28.0
		# Body
		ctx.fill_style = Color("#22222a")
		ctx.fill_rect(cx - 60.0, cy, 120.0, 22.0)
		ctx.fill_style = Color("#f4f4f4")
		ctx.fill_rect(cx - 60.0, cy + 12.0, 120.0, 10.0)
		# Cabin
		ctx.fill_style = Color("#0a1418")
		ctx.fill_rect(cx - 44.0, cy - 18.0, 88.0, 18.0)
		# Light bar
		var phase: float = fmod(floorf((now / 220.0) + ci), 2.0)
		ctx.fill_style = (Color("#cc1818") if phase else Color("#1a4ccc"))
		ctx.fill_rect(cx - 28.0, cy - 26.0, 26.0, 8.0)
		ctx.fill_style = (Color("#1a4ccc") if phase else Color("#cc1818"))
		ctx.fill_rect(cx + 2.0, cy - 26.0, 26.0, 8.0)
		# Halo of lights
		ctx.fill_style = (Canvas2D.rgba(220, 30, 30, 0.25) if phase else Canvas2D.rgba(40, 80, 220, 0.25))
		ctx.begin_path()
		ctx.arc(cx, cy - 22.0, 80.0, 0.0, TAU)
		ctx.fill()
		# Wheels
		ctx.fill_style = Color("#0a0a0a")
		ctx.begin_path()
		ctx.arc(cx - 36.0, cy + 22.0, 9.0, 0.0, TAU)
		ctx.fill()
		ctx.begin_path()
		ctx.arc(cx + 36.0, cy + 22.0, 9.0, 0.0, TAU)
		ctx.fill()
		# POLICE text
		ctx.fill_style = Color("#22222a")
		ctx.font = "bold 6px monospace"
		ctx.text_align = "center"
		ctx.fill_text("POLICE", cx, cy + 19.0)
		ctx.text_align = "left"
	# Officers behind the cars — five cops, mostly with the classic
	# peaked NHPD cap, two with SWAT helmets. Each cop has a scripted
	# deathAt time (0..1) so the line gets eaten one cop at a time as
	# zombies break through.
	var officers: Array = [{x = 120.0, deathAt = 0.55, swat = false}, {x = 240.0, deathAt = 0.95, swat = true}, {x = 340.0, deathAt = 0.75, swat = false}, {x = 460.0, deathAt = 0.99, swat = true}, {x = 530.0, deathAt = 0.65, swat = false}]
	# SWAT, dies last
	# SWAT, last to fall
	# Bodies of fallen officers drawn first so the standing ones layer
	# on top.
	var _t4: Array = officers
	for oi_i: int in len(_t4):
		var oi: float = oi_i
		var ofc: Variant = _t4[oi_i]
		if t < Js.g(ofc, "deathAt"):
			continue
		var cop: Variant = mk_intro_soldier({"name": "NHPD-" + Canvas2D.s(oi + 1.0), "weapon": "pistol", "police": true, "swat": Js.g(ofc, "swat"), "facing": 1.0, "state": "dead"})
		CineActors.sprite_at(CineActors.d_soldier, ctx, cop, Js.g(ofc, "x"), GY, 1.6, now)
		# Blood pool
		ctx.fill_style = Canvas2D.rgba(110, 5, 5, 0.55)
		ctx.begin_path()
		ctx.ellipse(Js.g(ofc, "x"), GY + 2.0, 20.0, 4.0, 0.0, 0.0, TAU)
		ctx.fill()
	# Living officers — firing pistols, muzzle flash + bullet streak
	var _t5: Array = officers
	for oi_i: int in len(_t5):
		var oi: float = oi_i
		var ofc: Variant = _t5[oi_i]
		if t >= Js.g(ofc, "deathAt"):
			continue
		var firing: bool = (fmod(floorf((now / 200.0) + oi), 2.0)) == 0.0
		var cop: Variant = mk_intro_soldier({"name": "NHPD-" + Canvas2D.s(oi + 1.0), "weapon": "pistol", "police": true, "swat": Js.g(ofc, "swat"), "facing": 1.0, "state": ("shoot" if firing else "idle"), "lastShot": now - 40.0, "walkPhase": oi * 0.7})
		var mz_c: Variant = CineActors.sprite_at(CineActors.d_soldier, ctx, cop, Js.g(ofc, "x"), GY, 1.6, now)
		if firing:
			var _t6: Variant = Js.or_(mz_c, [Js.g(ofc, "x") + 24.0, GY - 42.0])
			var fx: Variant = _t6[0]
			var fy: Variant = _t6[1]
			ctx.fill_style = Canvas2D.rgba(255, 210, 80, 0.95)
			ctx.begin_path()
			ctx.move_to(fx, fy)
			ctx.line_to(fx + 14.0, fy - 4.0)
			ctx.line_to(fx + 14.0, fy + 4.0)
			ctx.close_path()
			ctx.fill()
			ctx.fill_style = Canvas2D.rgba(255, 230, 140, 0.85)
			ctx.fill_rect(fx + 16.0, fy - 0.5, 40.0 + (fmod(oi * 17.0, 60.0)), 1.4)
	# Zombies — pre-defined attackers, each with a scripted target cop
	# and an arrival time. Before arrival they walk left; after, they
	# stop at the cop's position in 'attack' state (mauling).
	var attackers: Array = [{"offset": 0.0, "targetIdx": 4.0, "arriveAt": 0.3, "type": "runner"}, {"offset": 80.0, "targetIdx": 0.0, "arriveAt": 0.45, "type": "walker"}, {"offset": 160.0, "targetIdx": 2.0, "arriveAt": 0.55, "type": "walker"}, {"offset": 220.0, "targetIdx": 4.0, "arriveAt": 0.6, "type": "runner"}, {"offset": 300.0, "targetIdx": 0.0, "arriveAt": 0.5, "type": "walker"}, {"offset": 380.0, "targetIdx": 2.0, "arriveAt": 0.7, "type": "walker"}, {"offset": 460.0, "targetIdx": 3.0, "arriveAt": 0.8, "type": "walker"}, {"offset": 520.0, "targetIdx": 1.0, "arriveAt": 0.85, "type": "walker"}, {"offset": 580.0, "targetIdx": 3.0, "arriveAt": 0.92, "type": "runner"}, {"offset": 640.0, "targetIdx": 1.0, "arriveAt": 0.95, "type": "walker"}]
	var _t7: Array = attackers
	for zi_i: int in len(_t7):
		var zi: float = zi_i
		var zw: Variant = _t7[zi_i]
		var start_x: float = (CW + 40.0) + Js.g(zw, "offset")
		var target_x: float = Js.g(Js.at(officers, Js.g(zw, "targetIdx")), "x") + 26.0
		var zx: Variant = null
		var zstate: Variant = null
		if t < Js.g(zw, "arriveAt"):
			var prog: float = t / Js.g(zw, "arriveAt")
			zx = start_x + ((target_x - start_x) * prog)
			zstate = "walk"
		else:
			zx = target_x + (sin((now / 140.0) + zi) * 2.0)  # mauling jitter
			zstate = "attack"
		var z: Variant = mk_intro_zombie({"id": "iw" + Canvas2D.s(zi), "type": Js.g(zw, "type"), "facing": -1.0, "state": zstate, "walkPhase": zi * 0.4})
		CineActors.sprite_at(CineActors.d_zombie, ctx, z, zx, GY, 1.35, now)
	# Dead zombies left in the foreground street (killed by cop fire
	# before reaching the line). Pre-scripted so they appear in order.
	var corpses: Array = [{x = 720.0, killedAt = 0.1}, {x = 650.0, killedAt = 0.25}, {x = 600.0, killedAt = 0.4}, {x = 560.0, killedAt = 0.55}]
	var _t9: Array = corpses
	for _t8_i: int in len(_t9):
		var c: Variant = _t9[_t8_i]
		if t < Js.g(c, "killedAt"):
			continue
		# Pretend it died ~700 ms ago in the cinematic timeline (long
		# enough for dZombie to render as fully fallen).
		var z: Variant = mk_intro_zombie({"id": "ic" + Canvas2D.s(Js.g(c, "killedAt")), "type": "walker", "facing": -1.0, "state": "dead"})
		z["deadAt"] = now - 900.0
		CineActors.sprite_at(CineActors.d_zombie, ctx, z, Js.g(c, "x"), GY, 1.35, now)
		# Blood pool
		ctx.fill_style = Canvas2D.rgba(110, 5, 5, 0.5)
		ctx.begin_path()
		ctx.ellipse(Js.g(c, "x"), GY + 2.0, 18.0, 3.5, 0.0, 0.0, TAU)
		ctx.fill()

# 3.3 — Officer being grabbed and pulled down by zombies. He fires
# wildly into the air as he goes down. Two zombies on him; his
# pistol's muzzle flash lights the scene briefly.
static func d_shot_cop_dragged(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Dark street with flickering lamp + distant fires
	ctx.fill_style = Color("#06080a")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	var flick: float = (1.0 if sin(now / 90.0) > 0.4 else 0.45)
	var halo: VecCanvas.Grad = ctx.radial_gradient(CW * 0.3, 60.0, 10.0, CW * 0.3, 60.0, 520.0)
	halo.add_stop(0.0, Canvas2D.rgba(255, 200, 120, 0.3 * flick))
	halo.add_stop(1.0, Canvas2D.rgba(0, 0, 0, 0))
	ctx.fill_style = halo
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Burning skyline
	var i: float = 0.0
	while i < 6.0:
		var bx: float = i * 160.0
		var bh: float = 70.0 + (fmod(i * 31.0, 90.0))
		ctx.fill_style = Color("#0a0604")
		ctx.fill_rect(bx, (GY - 50.0) - bh, 140.0, bh)
		i += 1.0
	ctx.fill_style = Canvas2D.rgba(255, 80, 20, 0.18)
	ctx.fill_rect(0.0, GY - 50.0, CW, 20.0)
	# Ground
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(0.0, GY, CW, CH - GY)
	# Background police car (out of focus)
	ctx.fill_style = Color("#181820")
	ctx.fill_rect(50.0, GY - 60.0, 220.0, 50.0)
	ctx.fill_style = Color("#0a1418")
	ctx.fill_rect(80.0, GY - 86.0, 160.0, 26.0)
	ctx.fill_style = Color("#cc1818")
	ctx.fill_rect(140.0, GY - 96.0, 40.0, 5.0)
	# Bullet holes in the car
	ctx.fill_style = Color("#000")
	i = 0.0
	while i < 5.0:
		ctx.begin_path()
		ctx.arc(100.0 + (i * 28.0), GY - 30.0, 2.0, 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Tug animation
	var tug: float = sin(now / 150.0) * 5.0
	# The officer — on his back, propped on one elbow, the other arm
	# firing the pistol up into the air. Drawn with curved silhouettes
	# so the body reads as a person being pulled down, not a slab.
	var ox: float = CW * 0.5
	var oy: float = CH - 60.0
	# Skin / uniform palette
	var navy_d: Color = Color("#0a121e")
	var navy: Color = Color("#162236")
	var navy_l: Color = Color("#1f3148")
	var skin: Color = Color("#c69a78")
	var skin_d: Color = Color("#9a7256")
	# ── Right leg (flailing toward the leg-grabbing zombie on the left)
	ctx.fill_style = navy
	ctx.begin_path()
	ctx.move_to(ox - 28.0, oy - 6.0)
	ctx.bezier_to(ox - 50.0, oy - 14.0, ox - 78.0, oy - 16.0, ox - 92.0, oy - 12.0)
	ctx.bezier_to(ox - 96.0, oy - 6.0, ox - 88.0, oy + 2.0, ox - 72.0, oy + 4.0)
	ctx.bezier_to(ox - 50.0, oy + 6.0, ox - 32.0, oy + 8.0, ox - 22.0, oy + 6.0)
	ctx.close_path()
	ctx.fill()
	# Knee fold shadow
	ctx.fill_style = navy_d
	ctx.begin_path()
	ctx.move_to(ox - 56.0, oy - 12.0)
	ctx.line_to(ox - 60.0, oy + 2.0)
	ctx.line_to(ox - 50.0, oy + 4.0)
	ctx.line_to(ox - 52.0, oy - 8.0)
	ctx.close_path()
	ctx.fill()
	# Right boot
	ctx.fill_style = Color("#080808")
	ctx.begin_path()
	ctx.move_to(ox - 92.0, oy - 14.0)
	ctx.line_to((ox - 110.0) + tug, oy - 16.0)
	ctx.bezier_to((ox - 116.0) + tug, oy - 10.0, (ox - 116.0) + tug, oy + 2.0, (ox - 108.0) + tug, oy + 4.0)
	ctx.line_to(ox - 90.0, oy + 2.0)
	ctx.close_path()
	ctx.fill()
	# Boot lacing highlight
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect((ox - 104.0) + tug, oy - 10.0, 10.0, 1.5)
	ctx.fill_rect((ox - 104.0) + tug, oy - 6.0, 10.0, 1.5)
	ctx.fill_rect((ox - 104.0) + tug, oy - 2.0, 10.0, 1.5)
	# ── Left leg (flailing the other direction)
	ctx.fill_style = navy
	ctx.begin_path()
	ctx.move_to(ox + 10.0, oy - 8.0)
	ctx.bezier_to(ox + 30.0, oy - 16.0, ox + 58.0, oy - 18.0, ox + 76.0, oy - 14.0)
	ctx.bezier_to(ox + 92.0, oy - 4.0, ox + 86.0, oy + 4.0, ox + 70.0, oy + 6.0)
	ctx.bezier_to(ox + 50.0, oy + 8.0, ox + 28.0, oy + 8.0, ox + 16.0, oy + 6.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = navy_d
	ctx.begin_path()
	ctx.move_to(ox + 42.0, oy - 14.0)
	ctx.line_to(ox + 46.0, oy)
	ctx.line_to(ox + 36.0, oy + 2.0)
	ctx.line_to(ox + 38.0, oy - 10.0)
	ctx.close_path()
	ctx.fill()
	# Left boot
	ctx.fill_style = Color("#080808")
	ctx.begin_path()
	ctx.move_to(ox + 76.0, oy - 16.0)
	ctx.line_to((ox + 94.0) - tug, oy - 14.0)
	ctx.bezier_to((ox + 100.0) - tug, oy - 8.0, (ox + 100.0) - tug, oy + 4.0, (ox + 90.0) - tug, oy + 6.0)
	ctx.line_to(ox + 74.0, oy + 4.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect((ox + 84.0) - tug, oy - 8.0, 10.0, 1.5)
	ctx.fill_rect((ox + 84.0) - tug, oy - 4.0, 10.0, 1.5)
	ctx.fill_rect((ox + 84.0) - tug, oy, 10.0, 1.5)
	# ── Torso (slanted, on his back) ────────────────────────────
	ctx.save()
	ctx.translate(ox, oy - 20.0)
	ctx.rotate(-0.18)
	# Main torso silhouette — curved sides for shoulders + waist
	ctx.fill_style = navy
	ctx.begin_path()
	ctx.move_to(-44.0, 8.0)
	ctx.bezier_to(-50.0, -20.0, -52.0, -56.0, -42.0, -78.0)
	ctx.bezier_to(-28.0, -86.0, -8.0, -90.0, 12.0, -88.0)
	ctx.bezier_to(32.0, -82.0, 44.0, -64.0, 46.0, -38.0)
	ctx.bezier_to(48.0, -12.0, 44.0, 4.0, 36.0, 10.0)
	ctx.line_to(-36.0, 12.0)
	ctx.close_path()
	ctx.fill()
	# Belt
	ctx.fill_style = Color("#c4a838")
	ctx.fill_rect(-44.0, -58.0, 90.0, 7.0)
	ctx.fill_style = Color("#7a6420")
	ctx.fill_rect(-44.0, -52.0, 90.0, 1.0)
	# Belt buckle
	ctx.fill_style = Color("#e8c450")
	ctx.fill_rect(-6.0, -60.0, 14.0, 10.0)
	ctx.fill_style = Color("#a08020")
	ctx.fill_rect(-4.0, -56.0, 10.0, 2.0)
	# Uniform highlight (chest panel)
	ctx.fill_style = navy_l
	ctx.begin_path()
	ctx.move_to(-26.0, -78.0)
	ctx.line_to(8.0, -78.0)
	ctx.line_to(14.0, -64.0)
	ctx.line_to(-32.0, -62.0)
	ctx.close_path()
	ctx.fill()
	# Badge on chest
	ctx.fill_style = Color("#dfb84a")
	ctx.begin_path()
	i = 0.0
	while i < 10.0:
		var ang: float = (-PI / 2.0) + ((i * PI) / 5.0)
		var rr: float = (7.0 if (fmod(i, 2.0)) == 0.0 else 3.0)
		var bx: float = 8.0 + (cos(ang) * rr)
		var by: float = -38.0 + (sin(ang) * rr)
		if i == 0.0:
			ctx.move_to(bx, by)
		else:
			ctx.line_to(bx, by)
		i += 1.0
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#9a7820")
	ctx.begin_path()
	ctx.arc(8.0, -38.0, 2.0, 0.0, TAU)
	ctx.fill()
	# Blood splatter on uniform from the bite
	ctx.fill_style = Canvas2D.rgba(120, 4, 4, 0.78)
	ctx.begin_path()
	ctx.move_to(-30.0, -78.0)
	ctx.bezier_to(-14.0, -76.0, 4.0, -74.0, 22.0, -70.0)
	ctx.bezier_to(28.0, -56.0, 32.0, -42.0, 30.0, -32.0)
	ctx.bezier_to(14.0, -34.0, -8.0, -36.0, -28.0, -34.0)
	ctx.bezier_to(-30.0, -50.0, -32.0, -66.0, -30.0, -78.0)
	ctx.close_path()
	ctx.fill()
	# Drip lines
	ctx.fill_style = Canvas2D.rgba(100, 2, 2, 0.7)
	ctx.fill_rect(-22.0, -32.0, 2.0, 14.0)
	ctx.fill_rect(-12.0, -30.0, 2.0, 18.0)
	ctx.fill_rect(2.0, -32.0, 2.0, 16.0)
	ctx.fill_rect(18.0, -32.0, 2.0, 12.0)
	# ── Head (turned back, screaming) ──────────────────────────
	# Skull base
	ctx.fill_style = skin
	ctx.begin_path()
	# Egg-shaped head with chin pointing back-left (he's screaming up)
	ctx.move_to(-18.0, -98.0)
	ctx.bezier_to(-22.0, -118.0, -10.0, -130.0, 6.0, -130.0)
	ctx.bezier_to(22.0, -130.0, 32.0, -118.0, 30.0, -100.0)
	ctx.bezier_to(30.0, -88.0, 24.0, -80.0, 12.0, -80.0)
	ctx.bezier_to(-2.0, -82.0, -16.0, -88.0, -18.0, -98.0)
	ctx.close_path()
	ctx.fill()
	# Jaw shadow (he's tilted back)
	ctx.fill_style = skin_d
	ctx.begin_path()
	ctx.move_to(-14.0, -84.0)
	ctx.line_to(14.0, -78.0)
	ctx.line_to(20.0, -82.0)
	ctx.line_to(-16.0, -88.0)
	ctx.close_path()
	ctx.fill()
	# Hair (short military buzz, with sweat shine)
	ctx.fill_style = Color("#1a1a16")
	ctx.begin_path()
	ctx.move_to(-20.0, -118.0)
	ctx.bezier_to(-22.0, -130.0, -8.0, -134.0, 8.0, -134.0)
	ctx.bezier_to(24.0, -134.0, 32.0, -130.0, 32.0, -116.0)
	ctx.bezier_to(26.0, -122.0, 14.0, -126.0, 4.0, -126.0)
	ctx.bezier_to(-8.0, -126.0, -16.0, -124.0, -20.0, -118.0)
	ctx.close_path()
	ctx.fill()
	# Police cap slid back (tipping off the head)
	ctx.fill_style = navy_d
	ctx.begin_path()
	ctx.move_to(-26.0, -120.0)
	ctx.line_to(8.0, -126.0)
	ctx.line_to(8.0, -116.0)
	ctx.line_to(-22.0, -110.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#c4a838")
	ctx.fill_rect(-18.0, -120.0, 22.0, 2.0)
	# Mouth wide open (scream) — proper jaw aperture with teeth + tongue
	ctx.fill_style = Color("#1a0606")
	ctx.begin_path()
	ctx.move_to(-4.0, -94.0)
	ctx.bezier_to(-6.0, -86.0, 4.0, -82.0, 12.0, -84.0)
	ctx.bezier_to(16.0, -88.0, 14.0, -94.0, 8.0, -96.0)
	ctx.bezier_to(2.0, -98.0, -2.0, -96.0, -4.0, -94.0)
	ctx.close_path()
	ctx.fill()
	# Teeth (upper row)
	ctx.fill_style = Color("#e0ddc0")
	ctx.fill_rect(-2.0, -94.0, 12.0, 2.0)
	# Tongue
	ctx.fill_style = Color("#7a2020")
	ctx.fill_rect(0.0, -88.0, 8.0, 3.0)
	# Eyes wide in panic
	ctx.fill_style = Color("#fff")
	ctx.begin_path()
	ctx.ellipse(-6.0, -108.0, 4.5, 3.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.ellipse(8.0, -108.0, 4.5, 3.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#1a1a1a")
	ctx.begin_path()
	ctx.arc(-6.0, -108.0, 1.8, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(8.0, -108.0, 1.8, 0.0, TAU)
	ctx.fill()
	# Eyebrow furrowed (terror)
	ctx.fill_style = Color("#1a1a16")
	ctx.fill_rect(-12.0, -114.0, 10.0, 2.0)
	ctx.fill_rect(2.0, -114.0, 10.0, 2.0)
	# Nose
	ctx.fill_style = skin_d
	ctx.begin_path()
	ctx.move_to(2.0, -108.0)
	ctx.line_to(6.0, -100.0)
	ctx.line_to(0.0, -98.0)
	ctx.close_path()
	ctx.fill()
	# Sweat bead
	ctx.fill_style = Canvas2D.rgba(140, 180, 200, 0.6)
	ctx.begin_path()
	ctx.arc(-16.0, -98.0, 1.4, 0.0, TAU)
	ctx.fill()
	# ── Bracing arm (left, propping up off the ground) ─────────
	ctx.fill_style = navy
	ctx.begin_path()
	ctx.move_to(-42.0, -34.0)
	ctx.bezier_to(-58.0, -28.0, -70.0, -18.0, -74.0, -8.0)
	ctx.bezier_to(-72.0, 2.0, -64.0, 4.0, -54.0, 0.0)
	ctx.bezier_to(-42.0, -2.0, -32.0, -10.0, -28.0, -22.0)
	ctx.close_path()
	ctx.fill()
	# Cuff
	ctx.fill_style = navy_d
	ctx.fill_rect(-74.0, -10.0, 14.0, 6.0)
	# Hand bracing on ground
	ctx.fill_style = skin
	ctx.begin_path()
	ctx.ellipse(-80.0, -2.0, 9.0, 6.0, 0.3, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = skin_d
	ctx.fill_rect(-84.0, -2.0, 8.0, 2.0)
	# ── Firing arm (right, raised, pistol pointing up) ─────────
	# Upper arm
	ctx.fill_style = navy
	ctx.begin_path()
	ctx.move_to(28.0, -76.0)
	ctx.bezier_to(38.0, -98.0, 44.0, -118.0, 42.0, -134.0)
	ctx.bezier_to(54.0, -134.0, 60.0, -118.0, 58.0, -100.0)
	ctx.bezier_to(56.0, -84.0, 48.0, -72.0, 40.0, -68.0)
	ctx.close_path()
	ctx.fill()
	# Forearm extending straight up
	ctx.begin_path()
	ctx.move_to(42.0, -134.0)
	ctx.bezier_to(42.0, -150.0, 46.0, -160.0, 52.0, -162.0)
	ctx.bezier_to(60.0, -162.0, 64.0, -154.0, 62.0, -140.0)
	ctx.line_to(58.0, -134.0)
	ctx.close_path()
	ctx.fill()
	# Hand gripping the pistol
	ctx.fill_style = skin
	ctx.begin_path()
	ctx.ellipse(56.0, -162.0, 8.0, 6.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = skin_d
	ctx.fill_rect(50.0, -160.0, 12.0, 1.5)
	# Pistol — proper silhouette with grip, slide, barrel
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(52.0, -184.0, 10.0, 22.0)  # grip + slide
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(48.0, -176.0, 18.0, 6.0)  # slide top
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(58.0, -190.0, 5.0, 8.0)  # barrel tip
	ctx.fill_style = Color("#2a2a2a")
	ctx.fill_rect(54.0, -178.0, 6.0, 1.0)  # ejection port
	# Muzzle flash going up (every other beat)
	var fflash: bool = (fmod(floorf(now / 180.0), 2.0)) == 0.0
	if fflash:
		var fx: float = 60.0
		var fy: float = -196.0
		var fg: VecCanvas.Grad = ctx.radial_gradient(fx, fy, 3.0, fx, fy, 80.0)
		fg.add_stop(0.0, Canvas2D.rgba(255, 255, 220, 1))
		fg.add_stop(0.4, Canvas2D.rgba(255, 160, 40, 0.6))
		fg.add_stop(1.0, Canvas2D.rgba(180, 40, 10, 0))
		ctx.fill_style = fg
		ctx.fill_rect(fx - 80.0, fy - 80.0, 160.0, 160.0)
		ctx.fill_style = Canvas2D.rgba(255, 255, 210, 0.95)
		ctx.begin_path()
		ctx.move_to(fx - 8.0, fy + 8.0)
		ctx.line_to(fx + 2.0, fy - 30.0)
		ctx.line_to(fx + 14.0, fy + 8.0)
		ctx.close_path()
		ctx.fill()
		# Ejecting brass casing
		var ecx: float = 48.0 + ((fmod(now / 180.0, 1.0)) * 18.0)
		var ecy: float = -176.0 - ((fmod(now / 180.0, 1.0)) * 12.0)
		ctx.fill_style = Color("#c4a850")
		ctx.fill_rect(ecx, ecy, 4.0, 2.0)
	ctx.restore()
	# Zombie #1 — biting the officer's shoulder/neck on the right.
	# Drawn with curved torso + arms reaching forward into the bite.
	var z1x: float = ox + 80.0
	var z1y: Variant = oy
	# Torso silhouette
	ctx.fill_style = Color("#2a3826")
	ctx.begin_path()
	ctx.move_to(z1x - 22.0, z1y)
	ctx.bezier_to(z1x - 32.0, z1y - 30.0, z1x - 28.0, z1y - 60.0, z1x - 14.0, z1y - 78.0)
	ctx.bezier_to(z1x + 6.0, z1y - 88.0, z1x + 28.0, z1y - 86.0, z1x + 42.0, z1y - 70.0)
	ctx.bezier_to(z1x + 56.0, z1y - 48.0, z1x + 58.0, z1y - 18.0, z1x + 44.0, z1y)
	ctx.close_path()
	ctx.fill()
	# Torn-shirt edges flapping
	ctx.fill_style = Color("#1a2418")
	ctx.begin_path()
	ctx.move_to(z1x - 18.0, z1y - 40.0)
	ctx.line_to(z1x - 28.0, z1y - 32.0)
	ctx.line_to(z1x - 24.0, z1y - 22.0)
	ctx.line_to(z1x - 14.0, z1y - 28.0)
	ctx.close_path()
	ctx.fill()
	# Spine shadow
	ctx.fill_style = Color("#1a2418")
	ctx.begin_path()
	ctx.move_to(z1x + 8.0, z1y - 80.0)
	ctx.bezier_to(z1x + 14.0, z1y - 50.0, z1x + 10.0, z1y - 20.0, z1x + 4.0, z1y)
	ctx.line_width = 1.5
	ctx.stroke_style = Color("#1a2418")
	ctx.stroke()
	# Neck + head (leaning into the bite)
	ctx.fill_style = Color("#5a7042")
	# Neck stub
	ctx.begin_path()
	ctx.move_to(z1x - 16.0, z1y - 82.0)
	ctx.line_to(z1x + 6.0, z1y - 88.0)
	ctx.line_to(z1x + 8.0, z1y - 96.0)
	ctx.line_to(z1x - 14.0, z1y - 92.0)
	ctx.close_path()
	ctx.fill()
	# Skull
	ctx.begin_path()
	ctx.move_to(z1x - 24.0, z1y - 98.0)
	ctx.bezier_to(z1x - 28.0, z1y - 116.0, z1x - 16.0, z1y - 126.0, z1x, z1y - 122.0)
	ctx.bezier_to(z1x + 14.0, z1y - 118.0, z1x + 20.0, z1y - 104.0, z1x + 14.0, z1y - 92.0)
	ctx.bezier_to(z1x + 4.0, z1y - 86.0, z1x - 14.0, z1y - 88.0, z1x - 24.0, z1y - 98.0)
	ctx.close_path()
	ctx.fill()
	# Skull-shadow / sunken cheek
	ctx.fill_style = Color("#3a4828")
	ctx.begin_path()
	ctx.ellipse(z1x - 8.0, z1y - 100.0, 6.0, 4.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Red glowing eye
	ctx.fill_style = Color("#cc1818")
	ctx.fill_rect(z1x - 14.0, z1y - 110.0, 4.0, 3.0)
	# Eye glow halo
	ctx.fill_style = Canvas2D.rgba(255, 40, 30, 0.35)
	ctx.begin_path()
	ctx.arc(z1x - 12.0, z1y - 108.0, 6.0, 0.0, TAU)
	ctx.fill()
	# Open jaw biting
	ctx.fill_style = Color("#1a0606")
	ctx.begin_path()
	ctx.move_to(z1x - 24.0, z1y - 92.0)
	ctx.bezier_to(z1x - 26.0, z1y - 82.0, z1x - 14.0, z1y - 76.0, z1x - 6.0, z1y - 80.0)
	ctx.bezier_to(z1x - 2.0, z1y - 86.0, z1x - 8.0, z1y - 96.0, z1x - 18.0, z1y - 96.0)
	ctx.close_path()
	ctx.fill()
	# Teeth (jagged broken row)
	ctx.fill_style = Color("#a89a78")
	ctx.fill_rect(z1x - 22.0, z1y - 92.0, 2.0, 4.0)
	ctx.fill_rect(z1x - 18.0, z1y - 92.0, 2.0, 5.0)
	ctx.fill_rect(z1x - 14.0, z1y - 92.0, 2.0, 4.0)
	ctx.fill_rect(z1x - 10.0, z1y - 92.0, 2.0, 5.0)
	# Blood streaming down the jaw
	ctx.fill_style = Color("#9a0808")
	ctx.fill_rect(z1x - 18.0, z1y - 86.0, 8.0, 5.0)
	ctx.begin_path()
	ctx.move_to(z1x - 14.0, z1y - 82.0)
	ctx.bezier_to(z1x - 14.0, z1y - 70.0, z1x - 12.0, z1y - 60.0, z1x - 14.0, z1y - 50.0)
	ctx.line_width = 2.0
	ctx.stroke_style = Color("#9a0808")
	ctx.stroke()
	# Arms grabbing officer's torso — proper rounded form
	ctx.fill_style = Color("#2a3826")
	# Right arm (clutching)
	ctx.begin_path()
	ctx.move_to(z1x - 18.0, z1y - 64.0)
	ctx.bezier_to(z1x - 40.0, z1y - 60.0, z1x - 56.0, z1y - 56.0, z1x - 64.0, z1y - 50.0)
	ctx.bezier_to(z1x - 62.0, z1y - 42.0, z1x - 50.0, z1y - 44.0, z1x - 36.0, z1y - 48.0)
	ctx.bezier_to(z1x - 22.0, z1y - 50.0, z1x - 14.0, z1y - 54.0, z1x - 12.0, z1y - 58.0)
	ctx.close_path()
	ctx.fill()
	# Clawed hand
	ctx.fill_style = Color("#7a8a52")
	ctx.begin_path()
	ctx.ellipse(z1x - 64.0, z1y - 52.0, 7.0, 5.0, 0.3, 0.0, TAU)
	ctx.fill()
	# Fingers
	ctx.fill_style = Color("#5a7042")
	ctx.fill_rect(z1x - 72.0, z1y - 56.0, 6.0, 2.0)
	ctx.fill_rect(z1x - 72.0, z1y - 52.0, 6.0, 2.0)
	ctx.fill_rect(z1x - 72.0, z1y - 48.0, 5.0, 2.0)
	# Left arm (grabbing lower)
	ctx.fill_style = Color("#2a3826")
	ctx.begin_path()
	ctx.move_to(z1x - 14.0, z1y - 40.0)
	ctx.bezier_to(z1x - 36.0, z1y - 38.0, z1x - 52.0, z1y - 30.0, z1x - 60.0, z1y - 22.0)
	ctx.bezier_to(z1x - 58.0, z1y - 14.0, z1x - 46.0, z1y - 16.0, z1x - 32.0, z1y - 22.0)
	ctx.bezier_to(z1x - 18.0, z1y - 26.0, z1x - 10.0, z1y - 30.0, z1x - 8.0, z1y - 34.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#7a8a52")
	ctx.begin_path()
	ctx.ellipse(z1x - 60.0, z1y - 22.0, 6.0, 5.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Zombie #2 — pulling the officer's legs from below-left.
	# Crawling stance, lower body off-screen, top half visible.
	var z2x: float = ox - 150.0
	var z2y: float = oy + 4.0
	ctx.fill_style = Color("#2a3826")
	# Torso (low, crawling)
	ctx.begin_path()
	ctx.move_to(z2x - 20.0, z2y)
	ctx.bezier_to(z2x - 26.0, z2y - 20.0, z2x - 18.0, z2y - 36.0, z2x, z2y - 40.0)
	ctx.bezier_to(z2x + 24.0, z2y - 38.0, z2x + 38.0, z2y - 30.0, z2x + 36.0, z2y - 14.0)
	ctx.bezier_to(z2x + 32.0, z2y - 4.0, z2x + 16.0, z2y, z2x - 4.0, z2y)
	ctx.close_path()
	ctx.fill()
	# Head (looking up at officer's leg)
	ctx.fill_style = Color("#5a7042")
	ctx.begin_path()
	ctx.move_to(z2x - 16.0, z2y - 44.0)
	ctx.bezier_to(z2x - 20.0, z2y - 60.0, z2x - 8.0, z2y - 68.0, z2x + 6.0, z2y - 66.0)
	ctx.bezier_to(z2x + 18.0, z2y - 62.0, z2x + 22.0, z2y - 50.0, z2x + 14.0, z2y - 40.0)
	ctx.bezier_to(z2x + 2.0, z2y - 36.0, z2x - 12.0, z2y - 38.0, z2x - 16.0, z2y - 44.0)
	ctx.close_path()
	ctx.fill()
	# Sunken jaw shadow
	ctx.fill_style = Color("#3a4828")
	ctx.fill_rect(z2x - 10.0, z2y - 44.0, 18.0, 3.0)
	# Two red eyes
	ctx.fill_style = Color("#cc1818")
	ctx.fill_rect(z2x - 10.0, z2y - 56.0, 3.0, 2.0)
	ctx.fill_rect(z2x + 4.0, z2y - 56.0, 3.0, 2.0)
	ctx.fill_style = Canvas2D.rgba(255, 40, 30, 0.30)
	ctx.begin_path()
	ctx.arc(z2x - 8.0, z2y - 54.0, 5.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(z2x + 6.0, z2y - 54.0, 5.0, 0.0, TAU)
	ctx.fill()
	# Snarling mouth (lower row of teeth visible, blood on chin)
	ctx.fill_style = Color("#1a0606")
	ctx.begin_path()
	ctx.ellipse(z2x - 2.0, z2y - 46.0, 7.0, 3.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#a89a78")
	ctx.fill_rect(z2x - 6.0, z2y - 47.0, 1.5, 3.0)
	ctx.fill_rect(z2x - 2.0, z2y - 47.0, 1.5, 3.0)
	ctx.fill_rect(z2x + 2.0, z2y - 47.0, 1.5, 3.0)
	ctx.fill_style = Color("#9a0808")
	ctx.fill_rect(z2x - 4.0, z2y - 42.0, 8.0, 4.0)
	# Arms reaching up to grab the officer's ankles
	ctx.fill_style = Color("#2a3826")
	# Right arm (closer, reaching forward-right)
	ctx.begin_path()
	ctx.move_to(z2x + 20.0, z2y - 32.0)
	ctx.bezier_to(z2x + 40.0, z2y - 28.0, z2x + 56.0, z2y - 22.0, z2x + 60.0, z2y - 14.0)
	ctx.bezier_to(z2x + 58.0, z2y - 6.0, z2x + 46.0, z2y - 8.0, z2x + 32.0, z2y - 14.0)
	ctx.bezier_to(z2x + 18.0, z2y - 20.0, z2x + 14.0, z2y - 26.0, z2x + 14.0, z2y - 30.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#7a8a52")
	ctx.begin_path()
	ctx.ellipse(z2x + 60.0, z2y - 14.0, 6.0, 4.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#5a7042")
	ctx.fill_rect(z2x + 62.0, z2y - 18.0, 5.0, 1.5)
	ctx.fill_rect(z2x + 62.0, z2y - 14.0, 5.0, 1.5)
	ctx.fill_rect(z2x + 62.0, z2y - 10.0, 5.0, 1.5)
	# Left arm (further back, grasping at officer's other leg)
	ctx.fill_style = Color("#2a3826")
	ctx.begin_path()
	ctx.move_to(z2x + 16.0, z2y - 14.0)
	ctx.bezier_to(z2x + 38.0, z2y - 8.0, z2x + 56.0, z2y - 4.0, z2x + 62.0, z2y + 2.0)
	ctx.bezier_to(z2x + 60.0, z2y + 10.0, z2x + 46.0, z2y + 6.0, z2x + 32.0, z2y)
	ctx.bezier_to(z2x + 18.0, z2y - 4.0, z2x + 12.0, z2y - 8.0, z2x + 12.0, z2y - 12.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#7a8a52")
	ctx.begin_path()
	ctx.ellipse(z2x + 62.0, z2y + 2.0, 6.0, 4.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Blood pool growing under the officer
	ctx.fill_style = Canvas2D.rgba(110, 5, 5, 0.55)
	ctx.begin_path()
	ctx.ellipse(ox, oy + 8.0, 90.0 + (tug * 0.5), 7.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Streetlamp flicker overlay
	if flick < 0.6:
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.15)
		ctx.fill_rect(0.0, 0.0, CW, CH)

# Old wounded-officer shot (unused).
static func _dShotWounded_unused(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Dark, smokey street; rim light from a flickering streetlamp
	ctx.fill_style = Color("#040606")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Lamp flicker
	var flick: float = (1.0 if sin(now / 90.0) > 0.4 else 0.45)
	var grd: VecCanvas.Grad = ctx.radial_gradient(CW * 0.7, 60.0, 10.0, CW * 0.7, 60.0, 480.0)
	grd.add_stop(0.0, Canvas2D.rgba(255, 200, 120, 0.35 * flick))
	grd.add_stop(1.0, Canvas2D.rgba(0, 0, 0, 0))
	ctx.fill_style = grd
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Distant fires
	ctx.fill_style = Canvas2D.rgba(255, 90, 30, 0.18)
	ctx.fill_rect(0.0, GY - 20.0, CW, 20.0)
	# The car (close, foreground)
	ctx.fill_style = Color("#181820")
	ctx.fill_rect(80.0, CH - 240.0, CW - 160.0, 220.0)
	ctx.fill_style = Color("#0a1418")
	ctx.fill_rect(180.0, CH - 230.0, 180.0, 60.0)
	# Door panel + handle
	ctx.fill_style = Color("#0e0e14")
	ctx.fill_rect(80.0, CH - 160.0, 280.0, 110.0)
	ctx.fill_style = Color("#3a3a40")
	ctx.fill_rect(150.0, CH - 130.0, 20.0, 5.0)
	# Police lights on top (dim)
	ctx.fill_style = Color("#5a1010")
	ctx.fill_rect(280.0, CH - 248.0, 60.0, 8.0)
	# POLICE text
	ctx.fill_style = Color("#f0f0f0")
	ctx.font = "bold 12px monospace"
	ctx.fill_text("POLICE", 200.0, CH - 200.0)
	ctx.fill_style = Color("#888")
	ctx.font = "9px monospace"
	ctx.fill_text("NHPD · 0451", 200.0, CH - 186.0)
	# Slumped officer leaning against the car door
	var ox: float = 460.0
	var oy: float = CH - 50.0
	# Legs splayed out
	ctx.fill_style = Color("#1a2840")
	ctx.fill_rect(ox, oy - 6.0, 90.0, 20.0)
	ctx.fill_rect(ox + 30.0, oy + 14.0, 70.0, 14.0)
	# Boots
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(ox + 80.0, oy - 8.0, 14.0, 10.0)
	ctx.fill_rect(ox + 90.0, oy + 24.0, 14.0, 10.0)
	# Torso slumped
	ctx.fill_style = Color("#1a2840")
	ctx.fill_rect(ox - 6.0, oy - 80.0, 36.0, 80.0)
	# Yellow vest
	ctx.fill_style = Color("#c4a838")
	ctx.fill_rect(ox - 6.0, oy - 76.0, 36.0, 4.0)
	# Blood spreading down
	ctx.fill_style = Canvas2D.rgba(140, 5, 5, 0.7)
	ctx.begin_path()
	ctx.move_to(ox - 4.0, oy - 60.0)
	ctx.line_to(ox + 16.0, oy - 50.0)
	ctx.line_to(ox + 28.0, oy + 6.0)
	ctx.line_to(ox - 8.0, oy + 8.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Canvas2D.rgba(80, 2, 2, 0.6)
	ctx.begin_path()
	ctx.ellipse(ox + 4.0, oy + 16.0, 56.0, 6.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Head tilted, looking down
	ctx.fill_style = Color("#bf8a6a")
	ctx.begin_path()
	ctx.arc(ox + 20.0, oy - 92.0, 9.0, 0.0, TAU)
	ctx.fill()
	# Police cap
	ctx.fill_style = Color("#1a2840")
	ctx.fill_rect(ox + 12.0, oy - 100.0, 18.0, 5.0)
	ctx.begin_path()
	ctx.arc(ox + 20.0, oy - 100.0, 9.0, PI, 0.0)
	ctx.fill()
	# Arm holding radio up to the head
	ctx.stroke_style = Color("#1a2840")
	ctx.line_width = 8.0
	ctx.begin_path()
	ctx.move_to(ox + 18.0, oy - 70.0)
	ctx.line_to(ox + 8.0, oy - 88.0)
	ctx.stroke()
	# The radio in hand
	ctx.fill_style = Color("#0e0e10")
	ctx.fill_rect(ox - 2.0, oy - 96.0, 12.0, 18.0)
	ctx.fill_style = Color("#1a3a18")
	ctx.fill_rect(ox, oy - 94.0, 8.0, 4.0)
	# LED blink (red)
	if fmod(floorf(now / 280.0), 2.0):
		ctx.fill_style = Color("#ff2020")
		ctx.fill_rect(ox + 3.0, oy - 84.0, 2.0, 2.0)
	# Speech wave above the radio
	ctx.stroke_style = Canvas2D.rgba(180, 220, 180, 0.5 + (0.4 * sin(now / 130.0)))
	ctx.line_width = 1.2
	var r: float = 0.0
	while r < 3.0:
		ctx.begin_path()
		ctx.arc(ox + 4.0, oy - 88.0, 10.0 + (r * 5.0), -PI * 0.7, -PI * 0.3)
		ctx.stroke()
		r += 1.0
	# Light flicker overlay
	if flick < 0.6:
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.15)
		ctx.fill_rect(0.0, 0.0, CW, CH)

# 4.1 — A lone soldier holding the line as the city burns behind him.
# He fires a rifle at off-screen zombies; the burning wreck of a car
# behind him lights his silhouette. Shell casings on the ground.
static func d_shot_last_defender(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Sky on fire
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, GY)
	sg.add_stop(0.0, Color("#0a0604"))
	sg.add_stop(0.6, Color("#3a1410"))
	sg.add_stop(1.0, Color("#5a2210"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, GY)
	# Heavy smoke
	var i: float = 0.0
	while i < 12.0:
		var sx: float = (fmod((i * 79.0) + (now * 0.04), CW + 100.0)) - 50.0
		var sy: float = 20.0 + (fmod(i * 23.0, 200.0))
		ctx.fill_style = Canvas2D.rgba(20, 15, 12, 0.32 + ((fmod(i, 3.0)) * 0.1))
		ctx.begin_path()
		ctx.arc(sx, sy, 50.0 + ((fmod(i, 4.0)) * 12.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	ctx.fill_style = Color("#1a0e08")
	ctx.fill_rect(0.0, GY, CW, CH - GY)
	# Burning wreck of a car BEHIND the soldier (slightly left + back)
	var cx: float = CW * 0.3
	var cy: float = GY - 30.0
	ctx.fill_style = Color("#181818")
	ctx.fill_rect(cx - 110.0, cy, 220.0, 32.0)
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(cx - 70.0, cy - 30.0, 140.0, 30.0)
	ctx.fill_style = Color("#1a1a1a")
	ctx.begin_path()
	ctx.arc(cx - 80.0, cy + 36.0, 14.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(cx + 80.0, cy + 36.0, 14.0, 0.0, TAU)
	ctx.fill()
	# Flames + light pulse
	var f: float = 0.0
	while f < 5.0:
		var fx: float = (cx - 60.0) + (f * 30.0)
		var flick: float = sin((now / 80.0) + f) * 4.0
		var fh: float = (65.0 + ((fmod(f, 3.0)) * 18.0)) + flick
		ctx.fill_style = Canvas2D.rgba(220, 80, 20, 0.85)
		ctx.begin_path()
		ctx.move_to(fx - 10.0, cy - 12.0)
		ctx.line_to(fx - 4.0, cy - fh)
		ctx.line_to(fx + 4.0, cy - fh)
		ctx.line_to(fx + 10.0, cy - 12.0)
		ctx.close_path()
		ctx.fill()
		ctx.fill_style = Canvas2D.rgba(255, 200, 60, 0.7)
		ctx.begin_path()
		ctx.move_to(fx - 4.0, cy - 14.0)
		ctx.line_to(fx, cy - (fh * 0.85))
		ctx.line_to(fx + 4.0, cy - 14.0)
		ctx.close_path()
		ctx.fill()
		f += 1.0
	# Fire light spill on the ground
	ctx.fill_style = Canvas2D.rgba(255, 140, 40, 0.18)
	ctx.fill_rect(0.0, cy + 32.0, CW, 30.0)
	# SHELL CASINGS ejected and lying on the ground
	i = 0.0
	while i < 8.0:
		var ecx: float = (540.0 + (i * 22.0)) + (fmod((now / 18.0) + i, 50.0))
		ctx.fill_style = Color("#c4a850")
		ctx.fill_rect(fmod(ecx, CW), (GY - 4.0) + (fmod(i, 3.0)), 5.0, 2.5)
		i += 1.0
	# The SOLDIER — drawn via the real in-game dSoldier sprite, scaled
	# up. The 'shoot' state synchronises the recoil pose with the
	# muzzle-flash overlay (drawn below).
	var sx: float = CW * 0.62
	var sy: float = CH - 50.0
	var SCALE_SOL: float = 4.6
	var flash_on: bool = (fmod(floorf(now / 110.0), 2.0)) == 0.0
	var def: Variant = mk_intro_soldier({"name": "Alpha", "weapon": "rifle", "facing": 1.0, "state": ("shoot" if flash_on else "idle"), "lastShot": now - 50.0})
	var mz_d: Variant = CineActors.sprite_at(CineActors.d_soldier, ctx, def, sx, sy, SCALE_SOL, now)
	# MUZZLE FLASH overlay — anchored near the rifle barrel tip of the
	# scaled sprite.
	if flash_on:
		var _t10: Variant = Js.or_(mz_d, [sx + 130.0, sy - 210.0])
		var fx: Variant = _t10[0]
		var fy: Variant = _t10[1]
		var fg: VecCanvas.Grad = ctx.radial_gradient(fx, fy, 4.0, fx, fy, 130.0)
		fg.add_stop(0.0, Canvas2D.rgba(255, 255, 210, 1))
		fg.add_stop(0.35, Canvas2D.rgba(255, 180, 60, 0.75))
		fg.add_stop(1.0, Canvas2D.rgba(180, 40, 10, 0))
		ctx.fill_style = fg
		ctx.fill_rect(fx - 130.0, fy - 130.0, 260.0, 260.0)
		# Triangular flash core
		ctx.fill_style = Canvas2D.rgba(255, 255, 210, 0.95)
		ctx.begin_path()
		ctx.move_to(fx, fy - 14.0)
		ctx.line_to(fx + 60.0, fy)
		ctx.line_to(fx + 90.0, fy - 4.0)
		ctx.line_to(fx + 60.0, fy + 12.0)
		ctx.line_to(fx, fy + 14.0)
		ctx.close_path()
		ctx.fill()
		# Brass casing flying upward-right
		var ej_t: float = fmod(now / 110.0, 1.0)
		var ecx: float = (fx - 150.0) + (ej_t * 30.0)
		var ecy: float = ((fy - 10.0) - (ej_t * 26.0)) + ((ej_t * ej_t) * 50.0)
		ctx.fill_style = Color("#c4a850")
		ctx.fill_rect(ecx, ecy, 6.0, 3.0)
	# Bullet streaks heading right
	i = 0.0
	while i < 4.0:
		var bx: float = ((sx + 250.0) + (i * 70.0)) + (fmod((now * 1.4) + (i * 30.0), 70.0))
		if bx > CW:
			i += 1.0
			continue
		ctx.fill_style = Canvas2D.rgba(255, 230, 140, 0.85)
		ctx.fill_rect(bx, sy - 167.0, 32.0, 1.5)
		i += 1.0
	# Zombie silhouettes JUST visible at the right edge — what he's shooting at
	# Zombie horde at the right edge — real dZombie sprites at small scale
	i = 0.0
	while i < 3.0:
		var zx: float = (CW - 60.0) + (i * 22.0)
		if zx > (CW + 20.0):
			i += 1.0
			continue
		var z: Variant = mk_intro_zombie({"id": "ih" + Canvas2D.s(i), "type": ("runner" if i == 1.0 else "walker"), "facing": -1.0, "state": "walk", "walkPhase": i * 0.7})
		CineActors.sprite_at(CineActors.d_zombie, ctx, z, zx, sy + 6.0, 1.4, now)
		i += 1.0

# Old burning-car still life (unused).
static func _dShotBurningCar_unused(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Smoky orange-black sky
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, GY)
	sg.add_stop(0.0, Color("#0a0604"))
	sg.add_stop(0.6, Color("#3a1410"))
	sg.add_stop(1.0, Color("#5a2210"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, GY)
	# Heavy smoke
	var i: float = 0.0
	while i < 14.0:
		var sx: float = (fmod((i * 79.0) + (now * 0.04), CW + 100.0)) - 50.0
		var sy: float = 20.0 + (fmod(i * 23.0, 200.0))
		ctx.fill_style = Canvas2D.rgba(20, 15, 12, 0.3 + ((fmod(i, 3.0)) * 0.1))
		ctx.begin_path()
		ctx.arc(sx, sy, 50.0 + ((fmod(i, 4.0)) * 12.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	ctx.fill_style = Color("#1a0e08")
	ctx.fill_rect(0.0, GY, CW, CH - GY)
	# The car — large and central
	var cx: float = CW / 2.0
	var cy: float = GY - 40.0
	# Body
	ctx.fill_style = Color("#181818")
	ctx.fill_rect(cx - 180.0, cy, 360.0, 50.0)
	# Cabin
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(cx - 120.0, cy - 50.0, 240.0, 50.0)
	# Smashed windshield
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(cx - 110.0, cy - 46.0, 220.0, 42.0)
	ctx.stroke_style = Canvas2D.rgba(220, 220, 210, 0.5)
	ctx.line_width = 1.0
	i = 0.0
	while i < 12.0:
		ctx.begin_path()
		ctx.move_to(cx - 80.0, cy - 24.0)
		ctx.line_to((cx - 80.0) + (cos(((i / 12.0) * PI) * 2.0) * 60.0), (cy - 24.0) + (sin(((i / 12.0) * PI) * 2.0) * 22.0))
		ctx.stroke()
		i += 1.0
	# Wheels
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.arc(cx - 130.0, cy + 50.0, 22.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(cx + 130.0, cy + 50.0, 22.0, 0.0, TAU)
	ctx.fill()
	# Tire rim
	ctx.fill_style = Color("#1a1a1a")
	ctx.begin_path()
	ctx.arc(cx - 130.0, cy + 50.0, 12.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(cx + 130.0, cy + 50.0, 12.0, 0.0, TAU)
	ctx.fill()
	# Hood detail — open and bent
	ctx.fill_style = Color("#0e0e0e")
	ctx.begin_path()
	ctx.move_to(cx - 180.0, cy)
	ctx.line_to(cx - 220.0, (cy - 30.0) + (sin(now / 200.0) * 2.0))
	ctx.line_to(cx - 130.0, cy - 22.0)
	ctx.close_path()
	ctx.fill()
	# FIRE — large flames erupting from the hood and roof
	var f: float = 0.0
	while f < 7.0:
		var fx: float = (cx - 100.0) + (f * 30.0)
		var flick: float = sin((now / 80.0) + f) * 4.0
		var fh: float = (80.0 + ((fmod(f, 3.0)) * 26.0)) + flick
		# Outer flame
		ctx.fill_style = Canvas2D.rgba(220, 80, 20, 0.85)
		ctx.begin_path()
		ctx.move_to(fx - 14.0, cy - 30.0)
		ctx.line_to(fx - 8.0, cy - fh)
		ctx.line_to(fx, (cy - fh) - 10.0)
		ctx.line_to(fx + 8.0, cy - fh)
		ctx.line_to(fx + 14.0, cy - 30.0)
		ctx.close_path()
		ctx.fill()
		# Inner flame
		ctx.fill_style = Canvas2D.rgba(255, 200, 60, 0.75)
		ctx.begin_path()
		ctx.move_to(fx - 6.0, cy - 30.0)
		ctx.line_to(fx - 3.0, cy - (fh * 0.75))
		ctx.line_to(fx, cy - (fh * 0.95))
		ctx.line_to(fx + 3.0, cy - (fh * 0.75))
		ctx.line_to(fx + 6.0, cy - 30.0)
		ctx.close_path()
		ctx.fill()
		# Core
		ctx.fill_style = Canvas2D.rgba(255, 255, 180, 0.7)
		ctx.begin_path()
		ctx.ellipse(fx, cy - (fh * 0.5), 3.0, 8.0, 0.0, 0.0, TAU)
		ctx.fill()
		f += 1.0
	# Ground heat shimmer
	ctx.fill_style = Canvas2D.rgba(255, 160, 80, 0.18)
	ctx.fill_rect(cx - 220.0, cy + 70.0, 440.0, 10.0)

# 4.2 — Wide of the street with bodies, a helicopter vanishing.
static func d_shot_street_dead(ctx: Canvas2D, t: Variant, now: float) -> void:
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, CH)
	sg.add_stop(0.0, Color("#080608"))
	sg.add_stop(0.6, Color("#2a1814"))
	sg.add_stop(1.0, Color("#1a0e08"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Distant burning city
	var i: float = 0.0
	while i < 8.0:
		var bx: float = i * 120.0
		var bh: float = 70.0 + (fmod(i * 31.0, 110.0))
		ctx.fill_style = Color("#0a0604")
		ctx.fill_rect(bx, (GY - 60.0) - bh, 100.0, bh)
		i += 1.0
	ctx.fill_style = Canvas2D.rgba(255, 80, 20, 0.18)
	ctx.fill_rect(0.0, GY - 70.0, CW, 20.0)
	# Ground
	ctx.fill_style = Color("#1a0e08")
	ctx.fill_rect(0.0, GY, CW, CH - GY)
	# Long shadows of debris
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.5)
	i = 0.0
	while i < 6.0:
		var x: float = (i * 160.0) + 60.0
		ctx.fill_rect(x, GY + 4.0, 80.0, 4.0)
		i += 1.0
	# Bodies scattered across the foreground
	var bodies: Array = [{x = 120.0, y = GY - 4.0, kind = "civ"}, {x = 240.0, y = GY - 2.0, kind = "cop"}, {x = 380.0, y = GY - 6.0, kind = "civ"}, {x = 460.0, y = GY - 4.0, kind = "cop"}, {x = 600.0, y = GY - 2.0, kind = "civ"}, {x = 720.0, y = GY - 6.0, kind = "cop"}, {x = 820.0, y = GY - 4.0, kind = "civ"}]
	var _t12: Array = bodies
	for _t11_i: int in len(_t12):
		var b: Variant = _t12[_t11_i]
		# Pool of blood
		ctx.fill_style = Canvas2D.rgba(110, 5, 5, 0.55)
		ctx.begin_path()
		ctx.ellipse(Js.g(b, "x"), Js.g(b, "y") + 4.0, 22.0, 5.0, 0.0, 0.0, TAU)
		ctx.fill()
		# Body
		ctx.fill_style = (Color("#1a2840") if Js.g(b, "kind") == "cop" else Color("#3a2818"))
		ctx.fill_rect(Js.g(b, "x") - 16.0, Js.g(b, "y") - 4.0, 32.0, 6.0)
		# Yellow vest if cop
		if Js.g(b, "kind") == "cop":
			ctx.fill_style = Color("#a08828")
			ctx.fill_rect(Js.g(b, "x") - 16.0, Js.g(b, "y") - 2.0, 32.0, 1.5)
		# Head sideways
		ctx.fill_style = Color("#bf8a6a")
		ctx.begin_path()
		ctx.arc(Js.g(b, "x") - 18.0, Js.g(b, "y") - 4.0, 3.5, 0.0, TAU)
		ctx.fill()
	# A wrecked car, smoking
	ctx.fill_style = Color("#181818")
	ctx.fill_rect(500.0, GY - 26.0, 90.0, 26.0)
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(520.0, GY - 42.0, 50.0, 16.0)
	ctx.fill_style = Color("#1a1a1a")
	ctx.begin_path()
	ctx.arc(515.0, GY + 2.0, 8.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.arc(575.0, GY + 2.0, 8.0, 0.0, TAU)
	ctx.fill()
	# Smoke from the car
	i = 0.0
	while i < 5.0:
		var sx: float = 545.0 + (sin((now / 200.0) + i) * 5.0)
		var sy: float = (GY - 46.0) - (i * 14.0)
		ctx.fill_style = Canvas2D.rgba(40, 30, 28, 0.45 - (i * 0.07))
		ctx.begin_path()
		ctx.arc(sx, sy, 10.0 + (i * 2.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Helicopter vanishing into the distance — moves up-right as time goes
	var hx: float = ((CW * 0.4) - 60.0) + (t * 700.0)
	var hy: float = 90.0 - (t * 30.0)
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(hx - 6.0, hy - 1.5, 12.0, 3.0)
	ctx.fill_rect(hx + 6.0, hy - 1.0, 7.0, 1.5)
	ctx.fill_rect(hx + 11.0, hy - 4.0, 1.5, 4.0)
	ctx.fill_style = Canvas2D.rgba(20, 20, 20, 0.65)
	var rot: float = now / 30.0
	ctx.fill_rect((hx - 10.0) + (sin(rot) * 2.0), hy - 5.0, 20.0, 1.0)
	ctx.fill_rect((hx - 10.0) - (sin(rot) * 2.0), hy - 5.0, 20.0, 1.0)
	# Searchlight beam down (only at first)
	if t < 0.4:
		var sgr: VecCanvas.Grad = ctx.linear_gradient(hx, hy, hx, GY)
		sgr.add_stop(0.0, Canvas2D.rgba(255, 230, 180, 0.4 - (t * 0.7)))
		sgr.add_stop(1.0, Canvas2D.rgba(255, 230, 180, 0))
		ctx.fill_style = sgr
		ctx.begin_path()
		ctx.move_to(hx - 4.0, hy + 2.0)
		ctx.line_to(hx + 4.0, hy + 2.0)
		ctx.line_to(hx + 30.0, GY)
		ctx.line_to(hx - 30.0, GY)
		ctx.close_path()
		ctx.fill()

# 5.1 — Soldier on the Fort Omega wall, mid-shot ¾ view, raising his
# rifle to take aim down-range at the encroaching horde. Helmet, vest,
# breath cloud in the cold. Resolute pose.
static func d_shot_soldier_aiming(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Deep night sky
	ctx.fill_style = Color("#080a18")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Stars
	var i: float = 0.0
	while i < 50.0:
		var sx: float = fmod(i * 173.0, CW)
		var sy: float = fmod(i * 97.0, GY - 80.0)
		ctx.fill_style = Canvas2D.rgba(255, 255, 255, 0.25 + ((fmod(i, 5.0)) * 0.12))
		ctx.fill_rect(sx, sy, 1.4, 1.4)
		i += 1.0
	# Crescent moon
	ctx.fill_style = Color("#dde2d0")
	ctx.begin_path()
	ctx.arc(740.0, 70.0, 24.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#080a18")
	ctx.begin_path()
	ctx.arc(748.0, 66.0, 24.0, 0.0, TAU)
	ctx.fill()
	# Distant burning city horizon (low) — provides warm rim light
	var horizon: VecCanvas.Grad = ctx.linear_gradient(0.0, CH - 200.0, 0.0, CH - 90.0)
	horizon.add_stop(0.0, Canvas2D.rgba(120, 40, 15, 0))
	horizon.add_stop(1.0, Canvas2D.rgba(220, 80, 30, 0.55))
	ctx.fill_style = horizon
	ctx.fill_rect(0.0, CH - 200.0, CW, 110.0)
	ctx.fill_style = Color("#0a0a08")
	i = 0.0
	while i < 8.0:
		var bx: float = i * 120.0
		var bh: float = 30.0 + (fmod(i * 23.0, 60.0))
		ctx.fill_rect(bx, (CH - 110.0) - bh, 110.0, bh)
		i += 1.0
	# Rampart top (wall under the soldier)
	ctx.fill_style = Color("#1a1814")
	ctx.fill_rect(0.0, CH - 80.0, CW, 80.0)
	ctx.fill_style = Color("#0e0c08")
	ctx.fill_rect(0.0, CH - 86.0, CW, 6.0)
	# Sandbag detail in front
	i = 0.0
	while i < 7.0:
		var bx: float = i * 140.0
		ctx.fill_style = Color("#7a5a32")
		ctx.begin_path()
		ctx.ellipse(bx, CH - 86.0, 80.0, 14.0, 0.0, PI, 0.0)
		ctx.fill()
		ctx.fill_style = Color("#a07b48")
		ctx.fill_rect(bx - 50.0, CH - 90.0, 100.0, 3.0)
		i += 1.0
	# The soldier — real in-game sprite scaled up. The sandbag wall is
	# his "ground"; feet land on top of it. Slight wob from rifle recoil
	# is provided by the sprite's own walkPhase. 'shoot' state every
	# other beat gives a subtle muzzle hint paired with the laser dot.
	var sx: float = CW * 0.45
	var SCALE_SOL: float = 4.0
	var flash_on: bool = (fmod(floorf(now / 220.0), 2.0)) == 0.0
	var aim: Variant = mk_intro_soldier({"name": "Delta", "weapon": "sniper", "facing": 1.0, "state": ("shoot" if flash_on else "idle"), "lastShot": now - 50.0})
	CineActors.sprite_at(CineActors.d_soldier, ctx, aim, sx, CH - 90.0, SCALE_SOL, now)
	# Breath cloud + moonlight rim accent
	var bz: float = fmod(now / 800.0, 1.0)
	ctx.fill_style = Canvas2D.rgba(220, 225, 230, 0.32 * (1.0 - bz))
	ctx.begin_path()
	ctx.ellipse((sx + 76.0) + (bz * 18.0), (CH - 284.0) - (bz * 14.0), 9.0 + (bz * 12.0), 5.0 + (bz * 5.0), 0.0, 0.0, TAU)
	ctx.fill()
	# Red laser sight dot off in the distance
	if (fmod(floorf(now / 600.0), 2.0)) == 0.0:
		ctx.fill_style = Canvas2D.rgba(255, 40, 40, 0.85)
		ctx.begin_path()
		ctx.arc(CW - 30.0, CH - 280.0, 2.0, 0.0, TAU)
		ctx.fill()
		ctx.fill_style = Canvas2D.rgba(255, 40, 40, 0.2)
		ctx.begin_path()
		ctx.arc(CW - 30.0, CH - 280.0, 6.0, 0.0, TAU)
		ctx.fill()

# Old rifle-grip-only close-up (unused).
static func _dShotRifleGrip_unused(ctx: Canvas2D, _t: float, _now: float) -> void:
	# Dark cool background with a soft orange glow from distant fires
	ctx.fill_style = Color("#06070a")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	var grd: VecCanvas.Grad = ctx.radial_gradient(CW * 0.7, CH * 0.7, 30.0, CW * 0.7, CH * 0.7, 500.0)
	grd.add_stop(0.0, Canvas2D.rgba(255, 120, 40, 0.22))
	grd.add_stop(1.0, Canvas2D.rgba(0, 0, 0, 0))
	ctx.fill_style = grd
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Subtle moonlight rim from above
	var m: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, CH)
	m.add_stop(0.0, Canvas2D.rgba(140, 170, 210, 0.10))
	m.add_stop(1.0, Canvas2D.rgba(0, 0, 0, 0))
	ctx.fill_style = m
	ctx.fill_rect(0.0, 0.0, CW, CH)
	# Rifle, drawn very large, diagonal
	ctx.save()
	ctx.translate((CW / 2.0) - 30.0, (CH / 2.0) + 20.0)
	ctx.rotate(-0.18)
	# Stock
	ctx.fill_style = Color("#2a1c10")
	ctx.fill_rect(-340.0, -22.0, 220.0, 44.0)
	ctx.fill_style = Color("#1a1008")
	ctx.fill_rect(-340.0, 14.0, 220.0, 8.0)
	# Receiver
	ctx.fill_style = Color("#181818")
	ctx.fill_rect(-120.0, -28.0, 140.0, 50.0)
	# Barrel
	ctx.fill_style = Color("#0e0e0e")
	ctx.fill_rect(20.0, -10.0, 280.0, 16.0)
	# Front sight
	ctx.fill_rect(280.0, -22.0, 6.0, 14.0)
	# Magazine
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(-80.0, 22.0, 32.0, 56.0)
	# Trigger guard
	ctx.stroke_style = Color("#0a0a0a")
	ctx.line_width = 5.0
	ctx.begin_path()
	ctx.arc(-40.0, 36.0, 14.0, -0.2, PI + 0.2)
	ctx.stroke()
	# Scope rail
	ctx.fill_style = Color("#1a1a1a")
	ctx.fill_rect(-80.0, -34.0, 90.0, 8.0)
	# The gloved hand on the grip
	# Glove (tan / OD green)
	ctx.fill_style = Color("#3a4a30")
	# Knuckles (top of glove curving over the grip)
	ctx.begin_path()
	ctx.move_to(-90.0, -20.0)
	ctx.quad_to(-60.0, -50.0, -10.0, -50.0)
	ctx.quad_to(40.0, -45.0, 40.0, 10.0)
	ctx.line_to(40.0, 50.0)
	ctx.line_to(-90.0, 50.0)
	ctx.close_path()
	ctx.fill()
	# Trigger finger extended into the guard
	ctx.fill_style = Color("#3a4a30")
	ctx.fill_rect(-45.0, 18.0, 18.0, 8.0)
	# Knuckle creases (darker lines)
	ctx.stroke_style = Color("#1f2818")
	ctx.line_width = 1.5
	ctx.begin_path()
	ctx.move_to(-50.0, -30.0)
	ctx.line_to(-30.0, -36.0)
	ctx.stroke()
	ctx.begin_path()
	ctx.move_to(-30.0, -32.0)
	ctx.line_to(-10.0, -38.0)
	ctx.stroke()
	ctx.begin_path()
	ctx.move_to(-10.0, -32.0)
	ctx.line_to(10.0, -36.0)
	ctx.stroke()
	# Glove cuff with strap
	ctx.fill_style = Color("#2a3a22")
	ctx.fill_rect(20.0, 30.0, 40.0, 22.0)
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(22.0, 38.0, 36.0, 4.0)
	# Forearm / wrist (sleeve)
	ctx.fill_style = Color("#2a3826")
	ctx.fill_rect(60.0, 30.0, 100.0, 30.0)
	ctx.restore()
	# Faint cold breath visible near the top (cold-night detail)
	ctx.fill_style = Canvas2D.rgba(220, 225, 230, 0.10)
	ctx.begin_path()
	ctx.ellipse((CW / 2.0) - 80.0, 80.0, 26.0, 10.0, 0.0, 0.0, TAU)
	ctx.fill()

# C.1 — Wide of a military convoy rolling across the dark ruined
# highway toward Fort Omega. Two Humvees + a troop truck, headlights
# cutting through dust + smoke. Soldiers visible in roof turrets.
static func d_shot_convoy_wide(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Night sky, very dark with smoke
	var sg: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 0.0, GY)
	sg.add_stop(0.0, Color("#080608"))
	sg.add_stop(0.7, Color("#181410"))
	sg.add_stop(1.0, Color("#2a1a14"))
	ctx.fill_style = sg
	ctx.fill_rect(0.0, 0.0, CW, GY)
	# Faint distant smoke plumes
	var i: float = 0.0
	while i < 10.0:
		var sx: float = fmod((i * 117.0) + 30.0, CW)
		var sy: float = 30.0 + (fmod(i * 19.0, 160.0))
		ctx.fill_style = Canvas2D.rgba(28, 18, 14, 0.3 + ((fmod(i, 3.0)) * 0.08))
		ctx.begin_path()
		ctx.arc(sx, sy, 50.0 + ((fmod(i, 4.0)) * 12.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Distant skyline silhouette
	i = 0.0
	while i < 7.0:
		var bx: float = i * 140.0
		var bh: float = 50.0 + (fmod(i * 31.0, 80.0))
		ctx.fill_style = Color("#0a0808")
		ctx.fill_rect(bx, (GY - 60.0) - bh, 120.0, bh)
		i += 1.0
	# Faint orange horizon glow
	var horizon: VecCanvas.Grad = ctx.linear_gradient(0.0, GY - 40.0, 0.0, GY)
	horizon.add_stop(0.0, Canvas2D.rgba(120, 40, 15, 0))
	horizon.add_stop(1.0, Canvas2D.rgba(180, 60, 25, 0.45))
	ctx.fill_style = horizon
	ctx.fill_rect(0.0, GY - 40.0, CW, 40.0)
	# Highway road
	ctx.fill_style = Color("#181818")
	ctx.fill_rect(0.0, GY, CW, CH - GY)
	# Lane markings sliding leftward (we're tracking the convoy moving right)
	ctx.stroke_style = Color("#a09a40")
	ctx.line_width = 2.0
	var dash: float = fmod(now * 0.18, 80.0)
	ctx.set_line_dash([26.0, 30.0])
	ctx.line_dash_offset = -dash
	ctx.begin_path()
	ctx.move_to(0.0, GY + 50.0)
	ctx.line_to(CW, GY + 50.0)
	ctx.stroke()
	ctx.set_line_dash([])
	# Roadside debris on the right shoulder
	ctx.fill_style = Color("#0a0a0a")
	var d: float = 0.0
	while d < 4.0:
		var dx: float = (fmod((d * 220.0) + (now * 0.18), CW + 100.0)) - 50.0
		ctx.fill_rect(dx, GY + 6.0, 18.0, 5.0)
		d += 1.0
	# The convoy — three vehicles moving across. They drift slightly
	# right-to-left within frame (camera tracks slower than truck so
	# they enter from right and exit left over the shot).
	var drift: float = -t * 240.0
	var vehicles: Array = [{"type": "humvee", "x": 720.0 + drift}, {"type": "truck", "x": 480.0 + drift}, {"type": "humvee", "x": 210.0 + drift}]
	var _t14: Array = vehicles
	for _t13_i: int in len(_t14):
		var v: Variant = _t14[_t13_i]
		draw_convoy_vehicle(ctx, Js.g(v, "x"), GY - 4.0, Js.g(v, "type"), now)
	# Headlight cones in front of the lead vehicle
	var lead_x: float = Js.g(vehicles[0], "x") + 70.0
	var lg: VecCanvas.Grad = ctx.linear_gradient(lead_x, GY - 30.0, lead_x + 180.0, GY + 20.0)
	lg.add_stop(0.0, Canvas2D.rgba(255, 230, 180, 0.55))
	lg.add_stop(1.0, Canvas2D.rgba(255, 230, 180, 0))
	ctx.fill_style = lg
	ctx.begin_path()
	ctx.move_to(lead_x, GY - 24.0)
	ctx.line_to(lead_x, GY - 12.0)
	ctx.line_to(lead_x + 220.0, GY + 6.0)
	ctx.line_to(lead_x + 220.0, GY - 40.0)
	ctx.close_path()
	ctx.fill()
	# Tail-light glow on the rear vehicle
	var rear_x: float = Js.g(vehicles[2], "x") - 24.0
	ctx.fill_style = Canvas2D.rgba(220, 40, 30, 0.6)
	ctx.fill_rect(rear_x, GY - 22.0, 5.0, 6.0)
	# Dust trail behind the convoy
	i = 0.0
	while i < 10.0:
		var dx: float = ((Js.g(vehicles[2], "x") - 40.0) - (i * 24.0)) + (sin((now / 200.0) + i) * 3.0)
		if dx < -20.0:
			i += 1.0
			continue
		ctx.fill_style = Canvas2D.rgba(80, 60, 40, 0.32 - (i * 0.025))
		ctx.begin_path()
		ctx.arc(dx, GY - 8.0, 14.0 + (i * 3.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Distant FORT OMEGA visible on the horizon to the right —
	# tiny silhouette of wall + searchlight beam
	var fx: float = CW - 50.0
	ctx.fill_style = Color("#0e0e0e")
	ctx.fill_rect(fx, GY - 50.0, 50.0, 50.0)
	ctx.fill_rect(fx + 14.0, GY - 60.0, 6.0, 14.0)
	# Searchlight beam from Fort Omega
	var sweep: float = sin(now / 1200.0) * 0.4
	ctx.save()
	ctx.translate(fx + 16.0, GY - 60.0)
	ctx.rotate(sweep + PI)
	var lg2: VecCanvas.Grad = ctx.linear_gradient(0.0, 0.0, 200.0, 80.0)
	lg2.add_stop(0.0, Canvas2D.rgba(255, 250, 200, 0.18))
	lg2.add_stop(1.0, Canvas2D.rgba(255, 250, 200, 0))
	ctx.fill_style = lg2
	ctx.begin_path()
	ctx.move_to(0.0, 0.0)
	ctx.line_to(220.0, 30.0)
	ctx.line_to(220.0, 60.0)
	ctx.line_to(0.0, 6.0)
	ctx.close_path()
	ctx.fill()
	ctx.restore()

# Shared 5-point star — used for the ARMY decal on both vehicle types.
# Wraps the previous inline copies that rebuilt the same path.
static func draw_army_star(ctx: Canvas2D, cx: float, cy: float, r: float) -> void:
	ctx.begin_path()
	var i: float = 0.0
	while i < 10.0:
		var ang: float = (-PI / 2.0) + ((i * PI) / 5.0)
		var rr: Variant = (r if (fmod(i, 2.0)) == 0.0 else r * 0.48)
		var px: float = cx + (cos(ang) * rr)
		var py: float = cy + (sin(ang) * rr)
		if i == 0.0:
			ctx.move_to(px, py)
		else:
			ctx.line_to(px, py)
		i += 1.0
	ctx.close_path()
	ctx.fill()

# Realistic tyre — outer rubber, inner hub, 5 lugs around the hub so
# the wheel reads as a wheel and not as two concentric discs.
static func draw_tyre(ctx: Canvas2D, cx: float, cy: float, r: float) -> void:
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.arc(cx, cy, r, 0.0, TAU)
	ctx.fill()
	# Sidewall tread highlight
	ctx.stroke_style = Color("#1a1a1a")
	ctx.line_width = 1.2
	ctx.begin_path()
	ctx.arc(cx, cy, r - 1.0, 0.0, TAU)
	ctx.stroke()
	# Hub
	ctx.fill_style = Color("#252525")
	ctx.begin_path()
	ctx.arc(cx, cy, r * 0.55, 0.0, TAU)
	ctx.fill()
	# Lug nuts
	ctx.fill_style = Color("#0a0a0a")
	var l: float = 0.0
	while l < 5.0:
		var a: float = ((l / 5.0) * PI) * 2.0
		ctx.begin_path()
		ctx.arc(cx + ((cos(a) * r) * 0.35), cy + ((sin(a) * r) * 0.35), 1.2, 0.0, TAU)
		ctx.fill()
		l += 1.0
	# Centre cap
	ctx.fill_style = Color("#404040")
	ctx.begin_path()
	ctx.arc(cx, cy, r * 0.18, 0.0, TAU)
	ctx.fill()

static func draw_convoy_vehicle(ctx: Canvas2D, x: float, y: float, type_: Variant, now: float) -> void:
	if type_ == "humvee":
		# ── Humvee (HMMWV) — wide, low, with sloped bonnet ─────────
		# The body silhouette is built from one filled path so the hood
		# slope, fender flares and rear cargo all read as one chunky
		# 4×4 rather than two rectangles stacked on top of each other.
		ctx.fill_style = Color("#3a4a30")
		ctx.begin_path()
		ctx.move_to(x - 68.0, y + 2.0)  # rear-lower corner
		ctx.line_to(x - 68.0, y - 24.0)  # rear panel
		ctx.line_to(x - 60.0, y - 50.0)  # rear roof corner
		ctx.line_to(x - 36.0, y - 56.0)  # roof apex (rear cab)
		ctx.line_to(x + 18.0, y - 56.0)  # roof apex (front cab)
		ctx.line_to(x + 30.0, y - 46.0)  # windshield top
		ctx.line_to(x + 48.0, y - 28.0)  # bonnet slope
		ctx.line_to(x + 68.0, y - 22.0)  # grille top
		ctx.line_to(x + 68.0, y + 2.0)  # grille bottom
		ctx.close_path()
		ctx.fill()
		# Underbody / wheel-well shadow
		ctx.fill_style = Color("#1f2818")
		ctx.fill_rect(x - 68.0, y + 2.0, 136.0, 4.0)
		# Bonnet highlight (sheen along the sloped panel)
		ctx.fill_style = Color("#4a5a3c")
		ctx.begin_path()
		ctx.move_to(x + 30.0, y - 44.0)
		ctx.line_to(x + 50.0, y - 28.0)
		ctx.line_to(x + 50.0, y - 25.0)
		ctx.line_to(x + 30.0, y - 40.0)
		ctx.close_path()
		ctx.fill()
		# Windshield — slightly tilted
		ctx.fill_style = Color("#0a1418")
		ctx.begin_path()
		ctx.move_to(x - 16.0, y - 52.0)
		ctx.line_to(x + 28.0, y - 50.0)
		ctx.line_to(x + 30.0, y - 36.0)
		ctx.line_to(x - 16.0, y - 38.0)
		ctx.close_path()
		ctx.fill()
		# Window reflection
		ctx.fill_style = Canvas2D.rgba(120, 140, 140, 0.20)
		ctx.fill_rect(x - 12.0, y - 50.0, 18.0, 4.0)
		# Door divider + side window (driver door)
		ctx.fill_style = Color("#1f2818")
		ctx.fill_rect(x - 16.0, y - 36.0, 2.0, 30.0)
		ctx.fill_style = Color("#0a1418")
		ctx.fill_rect(x - 38.0, y - 36.0, 22.0, 12.0)
		# Rear door (passenger / cargo door)
		ctx.fill_style = Color("#1f2818")
		ctx.fill_rect(x - 40.0, y - 36.0, 2.0, 30.0)
		# ARMY star on the door
		ctx.fill_style = Color("#dde2d0")
		draw_army_star(ctx, x - 28.0, y - 14.0, 6.0)
		# Headlight cluster (twin sealed-beams + amber indicator)
		ctx.fill_style = Color("#fff5c4")
		ctx.begin_path()
		ctx.arc(x + 64.0, y - 16.0, 3.0, 0.0, TAU)
		ctx.fill()
		ctx.begin_path()
		ctx.arc(x + 64.0, y - 8.0, 3.0, 0.0, TAU)
		ctx.fill()
		ctx.fill_style = Color("#cc8820")
		ctx.fill_rect(x + 64.0, y - 2.0, 4.0, 2.0)
		# Grille slats (vertical bars)
		ctx.fill_style = Color("#0a0e08")
		var g: float = 0.0
		while g < 6.0:
			ctx.fill_rect((x + 54.0) + (g * 2.4), y - 22.0, 1.4, 18.0)
			g += 1.0
		# Front bumper with brush guard
		ctx.fill_style = Color("#1a2014")
		ctx.fill_rect(x + 50.0, y - 4.0, 22.0, 6.0)
		ctx.stroke_style = Color("#2c3826")
		ctx.line_width = 1.5
		ctx.begin_path()
		ctx.move_to(x + 58.0, y - 22.0)
		ctx.line_to(x + 58.0, y - 6.0)
		ctx.move_to(x + 66.0, y - 22.0)
		ctx.line_to(x + 66.0, y - 6.0)
		ctx.stroke()
		# Antenna whipping in the wind from the rear
		ctx.stroke_style = Color("#1a1a14")
		ctx.line_width = 1.0
		ctx.begin_path()
		ctx.move_to(x - 60.0, y - 56.0)
		ctx.quad_to(x - 80.0, y - 78.0, (x - 74.0) + (sin(now / 320.0) * 3.0), y - 96.0)
		ctx.stroke()
		# Roof-mounted .50-cal cupola with gunner peeking out
		ctx.fill_style = Color("#1a1a14")
		ctx.begin_path()
		ctx.move_to(x - 18.0, y - 56.0)
		ctx.line_to(x - 18.0, y - 66.0)
		ctx.quad_to(x, y - 70.0, x + 18.0, y - 66.0)
		ctx.line_to(x + 18.0, y - 56.0)
		ctx.close_path()
		ctx.fill()
		# Gunner shoulders + head + helmet
		ctx.fill_style = Color("#0a0e08")
		ctx.begin_path()
		ctx.move_to(x - 10.0, y - 66.0)
		ctx.line_to(x - 10.0, y - 76.0)
		ctx.quad_to(x, y - 80.0, x + 10.0, y - 76.0)
		ctx.line_to(x + 10.0, y - 66.0)
		ctx.close_path()
		ctx.fill()
		ctx.fill_style = Color("#bf8a6a")
		ctx.begin_path()
		ctx.arc(x, y - 82.0, 4.0, 0.0, TAU)
		ctx.fill()
		ctx.fill_style = Color("#1a2418")
		ctx.begin_path()
		ctx.move_to(x - 6.0, y - 84.0)
		ctx.quad_to(x, y - 92.0, x + 6.0, y - 84.0)
		ctx.line_to(x + 6.0, y - 80.0)
		ctx.line_to(x - 6.0, y - 80.0)
		ctx.close_path()
		ctx.fill()
		# M2 .50-cal mounted up top
		ctx.fill_style = Color("#0a0a0a")
		ctx.fill_rect(x + 4.0, y - 74.0, 30.0, 3.0)
		# Barrel cooling fins (a few notches)
		ctx.fill_style = Color("#1a1a1a")
		var f: float = 0.0
		while f < 4.0:
			ctx.fill_rect((x + 14.0) + (f * 4.0), y - 76.0, 1.6, 6.0)
			f += 1.0
		# Pintle mount under the gun
		ctx.fill_style = Color("#1a1a14")
		ctx.fill_rect(x + 2.0, y - 70.0, 5.0, 6.0)
		# Wheels with fender arches that bite into the body silhouette
		ctx.fill_style = Color("#3a4a30")
		ctx.begin_path()
		ctx.arc(x - 42.0, y, 18.0, PI, 0.0)
		ctx.fill()
		ctx.begin_path()
		ctx.arc(x + 42.0, y, 18.0, PI, 0.0)
		ctx.fill()
		draw_tyre(ctx, x - 42.0, y + 4.0, 13.0)
		draw_tyre(ctx, x + 42.0, y + 4.0, 13.0)
	elif type_ == "truck":
		# ── M939 / M35-style 6×6 troop truck ────────────────────────
		# Cab — boxy but with a sloped windshield and a rounded roof
		ctx.fill_style = Color("#3a4a30")
		ctx.begin_path()
		ctx.move_to(x + 30.0, y + 2.0)
		ctx.line_to(x + 30.0, y - 36.0)  # cab rear wall
		ctx.line_to(x + 38.0, y - 52.0)  # roof rear
		ctx.line_to(x + 70.0, y - 52.0)  # roof front
		ctx.line_to(x + 80.0, y - 36.0)  # hood join
		ctx.line_to(x + 84.0, y - 22.0)  # hood top
		ctx.line_to(x + 84.0, y + 2.0)  # grille bottom
		ctx.close_path()
		ctx.fill()
		# Hood highlight
		ctx.fill_style = Color("#4a5a3c")
		ctx.fill_rect(x + 70.0, y - 32.0, 12.0, 2.0)
		# Windshield (split, two panes)
		ctx.fill_style = Color("#0a1418")
		ctx.begin_path()
		ctx.move_to(x + 42.0, y - 50.0)
		ctx.line_to(x + 70.0, y - 50.0)
		ctx.line_to(x + 72.0, y - 38.0)
		ctx.line_to(x + 42.0, y - 38.0)
		ctx.close_path()
		ctx.fill()
		ctx.stroke_style = Color("#1f2818")
		ctx.line_width = 1.5
		ctx.begin_path()
		ctx.move_to(x + 56.0, y - 50.0)
		ctx.line_to(x + 57.0, y - 38.0)
		ctx.stroke()
		# Window reflection
		ctx.fill_style = Canvas2D.rgba(120, 140, 140, 0.18)
		ctx.fill_rect(x + 45.0, y - 48.0, 10.0, 3.0)
		# Driver door + side window
		ctx.fill_style = Color("#1f2818")
		ctx.fill_rect(x + 38.0, y - 36.0, 26.0, 28.0)
		ctx.fill_style = Color("#0a1418")
		ctx.fill_rect(x + 40.0, y - 34.0, 16.0, 10.0)
		ctx.fill_style = Color("#2c3826")
		ctx.fill_rect(x + 62.0, y - 18.0, 2.0, 6.0)  # door handle
		# Headlights + grille
		ctx.fill_style = Color("#fff5c4")
		ctx.begin_path()
		ctx.arc(x + 82.0, y - 24.0, 3.0, 0.0, TAU)
		ctx.fill()
		ctx.begin_path()
		ctx.arc(x + 82.0, y - 16.0, 3.0, 0.0, TAU)
		ctx.fill()
		# Grille slats (horizontal)
		ctx.fill_style = Color("#0a0e08")
		var g: float = 0.0
		while g < 5.0:
			ctx.fill_rect(x + 72.0, (y - 10.0) + (g * 2.4), 12.0, 1.4)
			g += 1.0
		# Front bumper
		ctx.fill_style = Color("#1a2014")
		ctx.fill_rect(x + 70.0, y - 2.0, 16.0, 5.0)
		# Side step under the door
		ctx.fill_style = Color("#181814")
		ctx.fill_rect(x + 38.0, y - 4.0, 26.0, 3.0)
		# Cargo box with canvas cover — arched silhouette
		ctx.fill_style = Color("#2a3826")
		ctx.begin_path()
		ctx.move_to(x - 90.0, y + 2.0)
		ctx.line_to(x - 90.0, y - 48.0)
		ctx.quad_to(x - 86.0, y - 62.0, x - 72.0, y - 62.0)  # arched front-top
		ctx.line_to(x + 22.0, y - 62.0)
		ctx.quad_to(x + 30.0, y - 62.0, x + 30.0, y - 50.0)
		ctx.line_to(x + 30.0, y + 2.0)
		ctx.close_path()
		ctx.fill()
		# Canvas cover ribs (vertical lacing)
		ctx.stroke_style = Color("#1f2818")
		ctx.line_width = 1.4
		var i: float = 0.0
		while i < 6.0:
			var rx: float = (x - 80.0) + (i * 20.0)
			ctx.begin_path()
			ctx.move_to(rx, y - 60.0)
			ctx.line_to(rx, y - 4.0)
			ctx.stroke()
			i += 1.0
		# Lashing rope along the bottom of the canvas
		ctx.stroke_style = Color("#5a4a2a")
		ctx.line_width = 1.2
		ctx.begin_path()
		i = 0.0
		while i < 6.0:
			ctx.move_to((x - 88.0) + (i * 22.0), y - 8.0)
			ctx.quad_to((x - 80.0) + (i * 22.0), y - 4.0, (x - 70.0) + (i * 22.0), y - 8.0)
			i += 1.0
		ctx.stroke()
		# Tailgate band at the rear
		ctx.fill_style = Color("#1f2818")
		ctx.fill_rect(x - 90.0, y - 8.0, 8.0, 10.0)
		# Soldiers in the back, just helmets + shoulders showing through
		# the open rear flap.
		i = 0.0
		while i < 3.0:
			var hx: float = (x - 64.0) + (i * 28.0)
			# Shoulders
			ctx.fill_style = Color("#2c3a24")
			ctx.begin_path()
			ctx.move_to(hx - 6.0, y - 52.0)
			ctx.line_to(hx + 6.0, y - 52.0)
			ctx.line_to(hx + 8.0, y - 46.0)
			ctx.line_to(hx - 8.0, y - 46.0)
			ctx.close_path()
			ctx.fill()
			# Face
			ctx.fill_style = Color("#bf8a6a")
			ctx.begin_path()
			ctx.arc(hx, y - 56.0, 4.0, 0.0, TAU)
			ctx.fill()
			# Helmet
			ctx.fill_style = Color("#1a2418")
			ctx.begin_path()
			ctx.move_to(hx - 5.0, y - 58.0)
			ctx.quad_to(hx, y - 64.0, hx + 5.0, y - 58.0)
			ctx.line_to(hx + 5.0, y - 54.0)
			ctx.line_to(hx - 5.0, y - 54.0)
			ctx.close_path()
			ctx.fill()
			i += 1.0
		# ARMY star on the cargo side
		ctx.fill_style = Color("#dde2d0")
		draw_army_star(ctx, x - 38.0, y - 28.0, 8.0)
		# Mud spatter along the canvas bottom
		ctx.fill_style = Canvas2D.rgba(40, 30, 18, 0.7)
		var m: float = 0.0
		while m < 9.0:
			var mx: float = ((x - 88.0) + (m * 14.0)) + ((3.0 if fmod(m, 2.0) else 0.0))
			ctx.fill_rect(mx, (y - 6.0) + (fmod(m, 3.0)), 4.0, 2.0)
			m += 1.0
		# Triple-axle wheels with proper fender arches
		ctx.fill_style = Color("#3a4a30")
		var _t16: Array = [-60.0, 0.0, 50.0]
		for _t15_i: int in len(_t16):
			var wx: Variant = _t16[_t15_i]
			ctx.begin_path()
			ctx.arc(x + wx, y, 17.0, PI, 0.0)
			ctx.fill()
		var _t18: Array = [-60.0, 0.0, 50.0]
		for _t17_i: int in len(_t18):
			var wx: Variant = _t18[_t17_i]
			draw_tyre(ctx, x + wx, y + 4.0, 13.0)

# C.2 — Close-up of a soldier on top of one of the trucks, rifle in
# hand, looking ahead grimly. Wind blowing his hair. The Fort Omega
# wall visible in the background, growing as they approach.
static func d_shot_convoy_close(ctx: Canvas2D, t: Variant, now: float) -> void:
	# Night sky with smoke
	ctx.fill_style = Color("#0a0c14")
	ctx.fill_rect(0.0, 0.0, CW, CH)
	var i: float = 0.0
	while i < 8.0:
		var sx: float = (fmod((i * 137.0) + (now * 0.05), CW + 100.0)) - 50.0
		var sy: float = 40.0 + (fmod(i * 23.0, 140.0))
		ctx.fill_style = Canvas2D.rgba(30, 20, 16, 0.35 + ((fmod(i, 3.0)) * 0.08))
		ctx.begin_path()
		ctx.arc(sx, sy, 50.0 + ((fmod(i, 3.0)) * 10.0), 0.0, TAU)
		ctx.fill()
		i += 1.0
	# Distant Fort Omega wall on the horizon (growing — eased)
	var grow: float = 1.0 + (t * 0.3)
	var wall_y: float = GY - 60.0
	ctx.fill_style = Color("#1a1814")
	ctx.fill_rect(CW * 0.55, wall_y, 360.0 * grow, 90.0)
	ctx.fill_style = Color("#0e0c08")
	ctx.fill_rect(CW * 0.55, wall_y - 6.0, 360.0 * grow, 6.0)
	# Crenellations
	i = 0.0
	while i < 6.0:
		ctx.fill_rect((CW * 0.55) + ((i * 60.0) * grow), wall_y - 16.0, 12.0, 10.0)
		i += 1.0
	# Watchtower
	ctx.fill_style = Color("#181814")
	ctx.fill_rect(CW * 0.92, wall_y - 50.0, 30.0, 50.0)
	ctx.fill_rect(CW * 0.91, wall_y - 60.0, 32.0, 10.0)
	# Searchlight from tower
	var lgr: VecCanvas.Grad = ctx.linear_gradient(CW * 0.93, wall_y - 50.0, (CW * 0.93) - 300.0, wall_y + 100.0)
	lgr.add_stop(0.0, Canvas2D.rgba(255, 250, 200, 0.4))
	lgr.add_stop(1.0, Canvas2D.rgba(255, 250, 200, 0))
	ctx.fill_style = lgr
	ctx.begin_path()
	ctx.move_to(CW * 0.93, wall_y - 48.0)
	ctx.line_to((CW * 0.93) - 8.0, wall_y - 38.0)
	ctx.line_to((CW * 0.93) - 280.0, wall_y + 60.0)
	ctx.line_to((CW * 0.93) - 260.0, wall_y + 80.0)
	ctx.close_path()
	ctx.fill()
	# Horizon glow
	var horizon: VecCanvas.Grad = ctx.linear_gradient(0.0, GY - 30.0, 0.0, GY)
	horizon.add_stop(0.0, Canvas2D.rgba(120, 40, 15, 0))
	horizon.add_stop(1.0, Canvas2D.rgba(180, 60, 25, 0.4))
	ctx.fill_style = horizon
	ctx.fill_rect(0.0, GY - 30.0, CW, 30.0)
	# Road blurring past below (motion lines)
	ctx.fill_style = Color("#181818")
	ctx.fill_rect(0.0, GY, CW, CH - GY)
	ctx.stroke_style = Canvas2D.rgba(120, 120, 100, 0.5)
	ctx.line_width = 2.0
	i = 0.0
	while i < 10.0:
		var yy: float = (GY + 8.0) + (i * 14.0)
		var off: float = fmod((now * 0.6) + (i * 30.0), CW)
		ctx.begin_path()
		ctx.move_to(CW - off, yy)
		ctx.line_to((CW - off) + 50.0, yy + 2.0)
		ctx.stroke()
		i += 1.0
	# Truck cargo bed framing (foreground edges)
	ctx.fill_style = Color("#1a2418")
	ctx.fill_rect(0.0, CH - 130.0, CW, 130.0)
	ctx.fill_style = Color("#0e1408")
	ctx.fill_rect(0.0, CH - 130.0, CW, 6.0)
	# Canvas cover top edge framing the top
	ctx.fill_style = Color("#1a2418")
	ctx.fill_rect(0.0, 0.0, CW, 60.0)
	ctx.fill_style = Color("#0e1408")
	ctx.fill_rect(0.0, 56.0, CW, 6.0)
	# Canvas rib silhouettes
	ctx.fill_style = Color("#0e1408")
	i = 0.0
	while i < 8.0:
		ctx.fill_rect(i * 120.0, 0.0, 4.0, 60.0)
		i += 1.0
	# The SOLDIER — large mid-shot, looking forward (right) toward Fort
	# Omega. Built from curved bezier pieces (shoulders, chest, neck,
	# jaw) rather than stacked rectangles so the silhouette reads as a
	# person rather than a cardboard cutout.
	var sx: float = CW * 0.36
	var sy: float = CH - 130.0
	var breathe: float = sin(now / 1100.0) * 1.2
	# ── Torso: olive uniform with V-taper from shoulder to waist ──
	ctx.fill_style = Color("#3a4a30")
	ctx.begin_path()
	ctx.move_to(sx - 86.0, sy + 4.0)
	ctx.bezier_to(sx - 92.0, sy - 26.0, sx - 92.0, sy - 56.0, sx - 78.0, sy - 70.0)
	ctx.bezier_to(sx - 60.0, sy - 84.0, sx - 40.0, sy - 86.0, sx - 22.0, sy - 86.0)
	ctx.line_to(sx + 22.0, sy - 86.0)
	ctx.bezier_to(sx + 40.0, sy - 86.0, sx + 60.0, sy - 84.0, sx + 78.0, sy - 70.0)
	ctx.bezier_to(sx + 92.0, sy - 56.0, sx + 92.0, sy - 26.0, sx + 86.0, sy + 4.0)
	ctx.close_path()
	ctx.fill()
	# Chest centre-seam shadow for depth
	ctx.fill_style = Color("#2c3a24")
	ctx.begin_path()
	ctx.move_to(sx - 18.0, sy - 82.0)
	ctx.line_to(sx + 18.0, sy - 82.0)
	ctx.bezier_to(sx + 14.0, sy - 60.0, sx + 12.0, sy - 30.0, sx + 16.0, sy + 4.0)
	ctx.line_to(sx - 16.0, sy + 4.0)
	ctx.bezier_to(sx - 12.0, sy - 30.0, sx - 14.0, sy - 60.0, sx - 18.0, sy - 82.0)
	ctx.close_path()
	ctx.fill()
	# ── Tactical vest pouches (with shadow + MOLLE webbing) ──
	var draw_pouch := func(px: Variant, py: Variant, pw: Variant, ph: Variant) -> void:
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.45)
		ctx.fill_rect(px + 2.0, py + 3.0, pw, ph)
		ctx.fill_style = Color("#1f2a18")
		ctx.begin_path()
		ctx.move_to(px + 4.0, py)
		ctx.line_to((px + pw) - 4.0, py)
		ctx.quad_to(px + pw, py, px + pw, py + 4.0)
		ctx.line_to(px + pw, (py + ph) - 4.0)
		ctx.quad_to(px + pw, py + ph, (px + pw) - 4.0, py + ph)
		ctx.line_to(px + 4.0, py + ph)
		ctx.quad_to(px, py + ph, px, (py + ph) - 4.0)
		ctx.line_to(px, py + 4.0)
		ctx.quad_to(px, py, px + 4.0, py)
		ctx.close_path()
		ctx.fill()
		ctx.stroke_style = Color("#3a4a30")
		ctx.line_width = 1.0
		ctx.begin_path()
		ctx.move_to(px + 3.0, py + 14.0)
		ctx.line_to((px + pw) - 3.0, py + 14.0)
		ctx.stroke()
		ctx.begin_path()
		ctx.move_to(px + 3.0, (py + ph) - 14.0)
		ctx.line_to((px + pw) - 3.0, (py + ph) - 14.0)
		ctx.stroke()
	
	draw_pouch.call(sx - 60.0, sy - 64.0, 42.0, 56.0)
	draw_pouch.call(sx + 18.0, sy - 64.0, 42.0, 56.0)
	# Tan webbing strap across the chest
	ctx.fill_style = Color("#7a6a3a")
	ctx.fill_rect(sx - 60.0, sy - 28.0, 120.0, 4.0)
	ctx.fill_style = Color("#52441e")
	ctx.fill_rect(sx - 60.0, sy - 25.0, 120.0, 1.0)
	# ── US flag shoulder patch (sewn-on parallelogram) ──
	ctx.fill_style = Canvas2D.rgba(0, 0, 0, 0.45)
	ctx.fill_rect(sx + 52.0, sy - 76.0, 22.0, 12.0)
	ctx.fill_style = Color("#0a2855")
	ctx.fill_rect(sx + 50.0, sy - 78.0, 22.0, 12.0)
	ctx.fill_style = Color("#dcdcdc")
	i = 0.0
	while i < 4.0:
		ctx.fill_rect(sx + 50.0, (sy - 78.0) + (i * 3.0), 22.0, 1.0)
		i += 1.0
	ctx.fill_style = Color("#cc1818")
	ctx.fill_rect(sx + 50.0, sy - 70.0, 22.0, 2.0)
	# ── Arms — rounded with sleeve cuffs and domed gloves ──
	ctx.fill_style = Color("#3a4a30")
	# Left (far-side) arm tucked behind the stock
	ctx.begin_path()
	ctx.move_to(sx - 78.0, sy - 70.0)
	ctx.bezier_to(sx - 96.0, sy - 60.0, sx - 100.0, sy - 30.0, sx - 92.0, sy + 4.0)
	ctx.line_to(sx - 66.0, sy + 4.0)
	ctx.bezier_to(sx - 72.0, sy - 30.0, sx - 70.0, sy - 56.0, sx - 60.0, sy - 70.0)
	ctx.close_path()
	ctx.fill()
	# Right (camera-side) arm gripping the rifle, forearm angled in
	ctx.begin_path()
	ctx.move_to(sx + 78.0, sy - 70.0)
	ctx.bezier_to(sx + 96.0, sy - 56.0, sx + 96.0, sy - 28.0, sx + 80.0, sy)
	ctx.line_to(sx + 50.0, sy + 6.0)
	ctx.bezier_to(sx + 54.0, sy - 24.0, sx + 58.0, sy - 54.0, sx + 62.0, sy - 70.0)
	ctx.close_path()
	ctx.fill()
	# Sleeve seam shading
	ctx.fill_style = Color("#2c3a24")
	ctx.fill_rect(sx - 92.0, sy - 32.0, 26.0, 3.0)
	ctx.fill_rect(sx + 66.0, sy - 32.0, 26.0, 3.0)
	# Gloves
	ctx.fill_style = Color("#1a2418")
	ctx.begin_path()
	ctx.ellipse(sx - 78.0, sy + 8.0, 18.0, 12.0, 0.0, 0.0, TAU)
	ctx.fill()
	ctx.begin_path()
	ctx.ellipse(sx + 64.0, sy + 10.0, 18.0, 12.0, -0.2, 0.0, TAU)
	ctx.fill()
	ctx.stroke_style = Color("#0a0a0a")
	ctx.line_width = 1.0
	var k: float = 0.0
	while k < 3.0:
		ctx.begin_path()
		ctx.move_to((sx - 86.0) + (k * 5.0), sy + 2.0)
		ctx.line_to((sx - 82.0) + (k * 5.0), sy + 6.0)
		ctx.stroke()
		ctx.begin_path()
		ctx.move_to((sx + 56.0) + (k * 5.0), sy + 4.0)
		ctx.line_to((sx + 60.0) + (k * 5.0), sy + 8.0)
		ctx.stroke()
		k += 1.0
	# ── Rifle held diagonally across the chest ──
	ctx.save()
	ctx.translate(sx, sy - 30.0)
	ctx.rotate(-0.3)
	# Stock with rounded buttplate
	ctx.fill_style = Color("#1a1410")
	ctx.begin_path()
	ctx.move_to(-104.0, -6.0)
	ctx.quad_to(-110.0, 0.0, -104.0, 8.0)
	ctx.line_to(-50.0, 8.0)
	ctx.line_to(-50.0, -6.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#2a2018")
	ctx.fill_rect(-100.0, -5.0, 50.0, 3.0)  # cheek-weld
	# Receiver + charging handle bump
	ctx.fill_style = Color("#1a1a1c")
	ctx.fill_rect(-50.0, -10.0, 60.0, 20.0)
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(-32.0, -14.0, 18.0, 4.0)
	# Handguard with vent slots
	ctx.fill_style = Color("#222226")
	ctx.fill_rect(10.0, -7.0, 50.0, 14.0)
	var v: float = 0.0
	while v < 4.0:
		ctx.fill_style = Color("#0a0a0a")
		ctx.fill_rect(16.0 + (v * 10.0), -4.0, 4.0, 8.0)
		v += 1.0
	ctx.fill_style = Color("#0e0e10")
	ctx.fill_rect(60.0, -4.0, 32.0, 8.0)  # barrel
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(88.0, -10.0, 3.0, 6.0)  # front sight
	# Curved STANAG magazine
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.move_to(-30.0, 10.0)
	ctx.line_to(-14.0, 10.0)
	ctx.quad_to(-10.0, 16.0, -12.0, 30.0)
	ctx.line_to(-16.0, 36.0)
	ctx.line_to(-30.0, 34.0)
	ctx.quad_to(-34.0, 22.0, -32.0, 14.0)
	ctx.close_path()
	ctx.fill()
	# Trigger guard
	ctx.stroke_style = Color("#0a0a0a")
	ctx.line_width = 3.0
	ctx.begin_path()
	ctx.arc(-20.0, 14.0, 7.0, -0.2, PI + 0.2)
	ctx.stroke()
	ctx.restore()
	# ── Head + neck ─────────────────────────────────────────────
	var hx: Variant = sx
	var hy: float = (sy - 130.0) + breathe
	# Neck (cylindrical, shaded toward the bottom)
	ctx.fill_style = Color("#8a6248")
	ctx.fill_rect(hx - 10.0, hy + 24.0, 20.0, 16.0)
	ctx.fill_style = Color("#6a4a36")
	ctx.fill_rect(hx - 10.0, hy + 32.0, 20.0, 8.0)
	# Face — egg-shaped
	ctx.fill_style = Color("#bf8a6a")
	ctx.begin_path()
	ctx.ellipse(hx, hy, 26.0, 32.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Jaw shadow defining the chin angle
	ctx.fill_style = Color("#9a6a4e")
	ctx.begin_path()
	ctx.move_to(hx - 22.0, hy + 6.0)
	ctx.bezier_to(hx - 16.0, hy + 26.0, hx + 16.0, hy + 26.0, hx + 22.0, hy + 6.0)
	ctx.bezier_to(hx + 18.0, hy + 16.0, hx - 18.0, hy + 16.0, hx - 22.0, hy + 6.0)
	ctx.close_path()
	ctx.fill()
	# Stubble — textured dots along the jaw line, not a solid bar
	ctx.fill_style = Color("#3a2a1a")
	var s: float = 0.0
	while s < 22.0:
		var sax: float = (hx - 18.0) + (s * 2.1)
		var say: float = (hy + 12.0) + (fmod(s * 7.0, 5.0))
		ctx.fill_rect(sax, say, 1.0, 1.0)
		s += 1.0
	# ── Helmet (MICH-style, NVG mount, chin strap) ──
	ctx.fill_style = Color("#1f2a18")
	ctx.begin_path()
	ctx.move_to(hx - 32.0, hy - 4.0)
	ctx.bezier_to(hx - 36.0, hy - 26.0, hx - 22.0, hy - 40.0, hx, hy - 42.0)
	ctx.bezier_to(hx + 22.0, hy - 40.0, hx + 36.0, hy - 26.0, hx + 32.0, hy - 4.0)
	ctx.line_to(hx + 32.0, hy + 2.0)
	ctx.line_to(hx - 32.0, hy + 2.0)
	ctx.close_path()
	ctx.fill()
	# Helmet rim (slightly lighter)
	ctx.fill_style = Color("#2c3a24")
	ctx.begin_path()
	ctx.move_to(hx - 32.0, hy + 2.0)
	ctx.bezier_to(hx - 22.0, hy - 4.0, hx + 22.0, hy - 4.0, hx + 32.0, hy + 2.0)
	ctx.close_path()
	ctx.fill()
	# Moonlight specular highlight
	ctx.fill_style = Canvas2D.rgba(200, 210, 180, 0.18)
	ctx.begin_path()
	ctx.ellipse(hx - 12.0, hy - 30.0, 12.0, 6.0, -0.4, 0.0, TAU)
	ctx.fill()
	# NVG mount block + folded-up monocular
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(hx - 5.0, hy - 44.0, 14.0, 7.0)
	ctx.fill_style = Color("#181818")
	ctx.fill_rect(hx + 1.0, hy - 52.0, 7.0, 10.0)
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.arc(hx + 4.0, hy - 52.0, 4.0, 0.0, TAU)
	ctx.fill()
	# Chin strap curving under the jaw
	ctx.stroke_style = Color("#0a0a0a")
	ctx.line_width = 2.0
	ctx.begin_path()
	ctx.move_to(hx - 28.0, hy)
	ctx.quad_to(hx, hy + 26.0, hx + 28.0, hy)
	ctx.stroke()
	# ── Eyes (only the camera-side one is fully visible) ──
	# Brow ridge as a subtle elliptical shadow, not a flat bar
	ctx.fill_style = Color("#7a5236")
	ctx.begin_path()
	ctx.ellipse(hx + 10.0, hy - 6.0, 11.0, 3.0, -0.15, 0.0, TAU)
	ctx.fill()
	# Eye socket
	ctx.fill_style = Color("#3a2418")
	ctx.begin_path()
	ctx.ellipse(hx + 10.0, hy + 1.0, 6.0, 3.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Sclera
	ctx.fill_style = Color("#e8dfc8")
	ctx.begin_path()
	ctx.ellipse(hx + 11.0, hy + 1.0, 4.0, 2.0, 0.0, 0.0, TAU)
	ctx.fill()
	# Iris + pupil looking forward
	ctx.fill_style = Color("#3a4a30")
	ctx.begin_path()
	ctx.arc(hx + 13.0, hy + 1.0, 2.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.arc(hx + 14.0, hy + 1.0, 1.0, 0.0, TAU)
	ctx.fill()
	# Far-side eye barely visible past the nose bridge
	ctx.fill_style = Color("#3a2418")
	ctx.fill_rect(hx - 8.0, hy, 4.0, 2.0)
	# Nose ridge highlight
	ctx.stroke_style = Color("#8a5a3a")
	ctx.line_width = 1.5
	ctx.begin_path()
	ctx.move_to(hx + 4.0, hy - 4.0)
	ctx.quad_to(hx + 8.0, hy + 8.0, hx + 4.0, hy + 12.0)
	ctx.stroke()
	# Wind streaks across his face/scarf
	ctx.stroke_style = Canvas2D.rgba(180, 170, 150, 0.45)
	ctx.line_width = 1.2
	i = 0.0
	while i < 5.0:
		var yy: float = ((sy - 150.0) + (i * 10.0)) + (fmod(now / 12.0, 8.0))
		ctx.begin_path()
		ctx.move_to(sx + 40.0, yy)
		ctx.line_to(sx + 80.0, yy + 2.0)
		ctx.stroke()
		i += 1.0
	# Breath cloud
	var bz: float = fmod(now / 700.0, 1.0)
	ctx.fill_style = Canvas2D.rgba(220, 225, 230, 0.32 * (1.0 - bz))
	ctx.begin_path()
	ctx.ellipse(sx + 32.0, (sy - 122.0) + (bz * 4.0), 14.0 + (bz * 10.0), 6.0 + (bz * 4.0), 0.0, 0.0, TAU)
	ctx.fill()
	# Second soldier silhouette (background, back-to-camera, looking
	# forward) — also rounded, not a flat rectangle.
	var sx2: float = CW * 0.72
	var sy2: float = CH - 100.0
	ctx.fill_style = Color("#1a2418")
	ctx.begin_path()
	ctx.move_to(sx2 - 18.0, sy2)
	ctx.bezier_to(sx2 - 20.0, sy2 - 30.0, sx2 - 18.0, sy2 - 60.0, sx2 - 14.0, sy2 - 76.0)
	ctx.line_to(sx2 + 14.0, sy2 - 76.0)
	ctx.bezier_to(sx2 + 18.0, sy2 - 60.0, sx2 + 20.0, sy2 - 30.0, sx2 + 18.0, sy2)
	ctx.close_path()
	ctx.fill()
	ctx.begin_path()
	ctx.arc(sx2, sy2 - 86.0, 12.0, 0.0, TAU)
	ctx.fill()
	ctx.fill_style = Color("#0a0a0a")
	ctx.begin_path()
	ctx.move_to(sx2 - 14.0, sy2 - 92.0)
	ctx.bezier_to(sx2 - 14.0, sy2 - 102.0, sx2 + 14.0, sy2 - 102.0, sx2 + 14.0, sy2 - 92.0)
	ctx.line_to(sx2 + 14.0, sy2 - 88.0)
	ctx.line_to(sx2 - 14.0, sy2 - 88.0)
	ctx.close_path()
	ctx.fill()
	ctx.fill_style = Color("#0a0a0a")
	ctx.fill_rect(sx2 + 12.0, sy2 - 60.0, 30.0, 4.0)

# 5.2 — Fort Omega wide: the wall + soldiers + title card.
static func d_shot_fort_wide(ctx: Canvas2D, t: Variant, now: float) -> void:
	# The same parallax city the player defends in the siege.
	CineBg.d_bg(ctx, 0.0, now)
	# The actual game wall
	CineBase.d_base(ctx, 200.0, 200.0)
	# ── Soldiers deployed in defensive depth across all 3 lanes ─────
	# The team is staggered front/mid/back so the line has visible
	# depth — front-line riflemen, mid-lane support, back-lane snipers.
	# Each soldier renders at their lane scale (back-lane soldiers
	# read smaller / farther via LANES[lane].sc).
	var deployed: Array = [{x = WX + 60.0, weapon = "rifle", pose = "shoot", lane = 0.0}, {x = WX + 180.0, weapon = "shotgun", pose = "idle", lane = 0.0}, {x = WX + 310.0, weapon = "rifle", pose = "shoot", lane = 0.0}, {x = WX + 110.0, weapon = "rifle", pose = "idle", lane = 1.0}, {x = WX + 260.0, weapon = "sniper", pose = "shoot", lane = 1.0}, {x = WX + 160.0, weapon = "sniper", pose = "idle", lane = 2.0}, {x = WX + 340.0, weapon = "rifle", pose = "shoot", lane = 2.0}]
	# Front lane (closest, 1.0× scale) — front-line riflemen
	# Mid lane (0.80× scale) — flanking support
	# Back lane (0.64× scale) — overwatch snipers + rifleman
	# Sandbag emplacements at the feet of the front-lane soldiers (the
	# mid/back lanes don't need them — they're set back from the line).
	var _t19: Array = deployed.filter(func(d: Variant) -> Variant:
		return Js.g(d, "lane") == 0.0
	)
	for i_i: int in len(_t19):
		var i: float = i_i
		var d: Variant = _t19[i_i]
		if (fmod(i, 2.0)) == 0.0:
			ctx.fill_style = Color("#5a4828")
			ctx.begin_path()
			ctx.ellipse(Js.g(d, "x") + 18.0, GY - 2.0, 12.0, 6.0, 0.0, 0.0, TAU)
			ctx.fill()
			ctx.fill_style = Color("#705836")
			ctx.begin_path()
			ctx.ellipse(Js.g(d, "x") + 8.0, GY - 1.0, 12.0, 6.0, 0.0, 0.0, TAU)
			ctx.fill()
			ctx.fill_style = Color("#8a6c44")
			ctx.fill_rect(Js.g(d, "x") + 2.0, GY - 4.0, 22.0, 2.0)
	# Render farthest lane first so closer soldiers layer on top.
	var _t21: Array = [2.0, 1.0, 0.0]
	for _t20_i: int in len(_t21):
		var lane: Variant = _t21[_t20_i]
		var _t22: Array = deployed.filter(func(d: Variant) -> Variant:
			return Js.g(d, "lane") == lane
		)
		for i_i: int in len(_t22):
			var i: float = i_i
			var d: Variant = _t22[i_i]
			var wob: float = sin(((now / 420.0) + (i * 1.3)) + (lane * 0.5)) * 0.4
			var sc: Variant = Js.g(Js.at(World.LANES, lane), "sc")
			var ly: Variant = World.lane_y(int(lane))
			var sol: Variant = mk_intro_soldier({"name": (("R" + Canvas2D.s(lane)) + "_") + Canvas2D.s(i), "weapon": Js.g(d, "weapon"), "facing": 1.0, "state": Js.g(d, "pose"), "walkPhase": (i * 0.7) + wob, "lastShot": now - 30.0})
			var mz: Variant = CineActors.sprite_at(CineActors.d_soldier, ctx, sol, Js.g(d, "x"), ly + wob, sc, now)
			# Muzzle flash for shooting poses
			if (Js.g(d, "pose") == "shoot") and ((fmod(floorf((now / 120.0) + Js.g(d, "x")), 2.0)) == 0.0):
				var _t23: Variant = Js.or_(mz, [Js.g(d, "x") + (22.0 * sc), ly - (40.0 * sc)])
				var fx: Variant = _t23[0]
				var fy: Variant = _t23[1]
				ctx.fill_style = Canvas2D.rgba(255, 210, 80, 0.9)
				ctx.begin_path()
				ctx.move_to(fx, fy)
				ctx.line_to(fx + (11.0 * sc), fy - (4.0 * sc))
				ctx.line_to(fx + (11.0 * sc), fy + (4.0 * sc))
				ctx.close_path()
				ctx.fill()
	# ── Mass zombie horde, spread across all 3 lanes ────────────────
	# Camera time t∈[0,1]. Zombies start at the right edge and creep
	# closer as the shot progresses. Distributed across front/mid/back
	# lanes so the wave has visible depth — the player sees the
	# entire mass converging on the defensive line.
	var Z_COUNT: float = 38.0
	var total_creep: float = 240.0
	var i: float = 0.0
	while i < Z_COUNT:
		var lane: float = fmod(i, 3.0)
		var sc: Variant = Js.g(Js.at(World.LANES, lane), "sc")
		var ly: Variant = World.lane_y(int(lane))
		var start_x: float = ((CW - 30.0) + ((fmod(i, 7.0)) * 22.0)) + (floorf(i / 7.0) * 42.0)
		var speed_jitter: float = 0.7 + (fmod(i * 0.13, 0.6))
		var zx: float = (start_x - ((t * total_creep) * speed_jitter)) + (sin((now / 700.0) + (i * 0.7)) * 1.5)
		if (zx > (CW + 40.0)) or (zx < (WX + 360.0)):
			i += 1.0
			continue
		var ztype: String = ("tank" if (fmod(i, 9.0)) == 0.0 else ("runner" if (fmod(i, 4.0)) == 0.0 else "walker"))
		var z: Variant = mk_intro_zombie({"id": "ir" + Canvas2D.s(i), "type": ztype, "facing": -1.0, "state": "walk", "walkPhase": i * 0.4})
		CineActors.sprite_at(CineActors.d_zombie, ctx, z, zx, ly, sc, now)
		i += 1.0
	# Faint dust haze across all 3 lanes on the horizon
	var dust: VecCanvas.Grad = ctx.linear_gradient(0.0, GY - 80.0, 0.0, GY + 6.0)
	dust.add_stop(0.0, Canvas2D.rgba(40, 35, 30, 0))
	dust.add_stop(0.5, Canvas2D.rgba(60, 50, 40, 0.16))
	dust.add_stop(1.0, Canvas2D.rgba(0, 0, 0, 0))
	ctx.fill_style = dust
	ctx.fill_rect(WX + 360.0, GY - 80.0, (CW - WX) - 360.0, 86.0)
	# Search light sweep from the watchtower over the killzone (over the
	# soldiers' heads, going outward toward the horde).
	var sweep: float = sin(now / 1200.0) * 0.4
	var lx: float = WX - 22.0
	var ly: float = GY - 226.0
	var lgr: VecCanvas.Grad = ctx.linear_gradient(lx, ly, lx + 700.0, ly + 220.0)
	lgr.add_stop(0.0, Canvas2D.rgba(255, 250, 200, 0.22))
	lgr.add_stop(1.0, Canvas2D.rgba(255, 250, 200, 0))
	ctx.fill_style = lgr
	ctx.save()
	ctx.translate(lx, ly)
	ctx.rotate(sweep)
	ctx.begin_path()
	ctx.move_to(0.0, 0.0)
	ctx.line_to(700.0, 80.0)
	ctx.line_to(700.0, 200.0)
	ctx.line_to(0.0, 16.0)
	ctx.close_path()
	ctx.fill()
	ctx.restore()

# ── Per-banner overlay text (drawn at unscaled screen coords) ──
static func d_banner_text(ctx: Canvas2D, shot: Dictionary, elapsed: float, _now: float) -> void:
	ctx.save()
	ctx.set_transform(1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
	# Show the banner during the shot, fading in and out at its edges
	var in_win: float = 700.0
	var out_win: float = 700.0
	var shot_elapsed: float = elapsed - Js.g(shot, "from")
	var dur: float = Js.g(shot, "to") - Js.g(shot, "from")
	var alpha: float = minf(1.0, minf(shot_elapsed / in_win, (dur - shot_elapsed) / out_win))
	alpha = maxf(0.0, alpha)
	ctx.global_alpha = alpha
	match Js.g(shot, "banner"):
		"normal":
			if Js.g(shot, "draw") == "cafeDrinker":
				center_text(ctx, I18n.t("NEW HAVEN — POPULATION 2.4M"), 56.0, {size = 16.0, shadow = 0.6})
				center_text(ctx, I18n.t("03:17 LOCAL · MARCH 14"), 76.0, {size = 11.0, color = Color("#88ccff")})
		"panic":
			if Js.g(shot, "draw") == "familyFleeing":
				center_text(ctx, I18n.t("⚠ OUTBREAK CONFIRMED"), 56.0, {size = 18.0, color = Color("#ff5544"), shadow = 0.7})
				center_text(ctx, I18n.t("CITY POLICE DISPATCHED · ALL UNITS"), 76.0, {size = 11.0, color = Color("#ffaa88")})
		"police":
			if Js.g(shot, "draw") == "policeLine":
				center_text(ctx, I18n.t("NHPD — CONTAINMENT LINE"), 56.0, {size = 16.0, color = Color("#88aaff"), shadow = 0.7})
				center_text(ctx, I18n.t("\"Hold the perimeter. Civilians evacuate west.\""), 76.0, {size = 11.0, color = Color("#cce")})
			elif Js.g(shot, "draw") == "copDragged":
				center_text(ctx, I18n.t("\"…command, this is 0451. We can't hold.\""), 56.0, {size = 13.0, color = Color("#cce"), shadow = 0.5})
				center_text(ctx, I18n.t("— containment line collapsing —"), 76.0, {size = 11.0, color = Color("#ffaa88")})
		"collapse":
			if Js.g(shot, "draw") == "streetDead":
				center_text(ctx, I18n.t("CITY LOST — EVACUATION FAILED"), 56.0, {size = 16.0, color = Color("#ff6644"), shadow = 0.7})
				center_text(ctx, I18n.t("0.3% OF CIVILIANS EXTRACTED · MILITARY FALLS BACK"), 76.0, {size = 11.0, color = Color("#ffaa88")})
		"convoy":
			if Js.g(shot, "draw") == "convoyWide":
				center_text(ctx, I18n.t("ARMY RESERVE — CONVOY OMEGA-7"), 56.0, {size = 16.0, color = Color("#cce6cc"), shadow = 0.6})
				center_text(ctx, I18n.t("EN ROUTE TO FORT OMEGA · ETA 02:14"), 76.0, {size = 11.0, color = Color("#88cc88")})
			elif Js.g(shot, "draw") == "convoyClose":
				center_text(ctx, I18n.t("\"All we have left, this is it.\""), 56.0, {size = 13.0, color = Color("#cce6cc"), shadow = 0.5})
				center_text(ctx, I18n.t("— last reinforcements inbound —"), 76.0, {size = 11.0, color = Color("#88cc88")})
		"fortOmega":
			if Js.g(shot, "draw") == "fortWide":
				var local_t: float = elapsed - Js.g(shot, "from")
				var title_a: float = minf(1.0, maxf(0.0, (local_t - 600.0) / 1200.0))
				var tagline_a: float = minf(1.0, maxf(0.0, (local_t - 2400.0) / 1400.0))
				var sub_a: float = minf(1.0, maxf(0.0, (local_t - 4200.0) / 1600.0))
				ctx.global_alpha = title_a * alpha
				ctx.fill_style = Color("#dde2d0")
				ctx.font = "bold 42px monospace"
				ctx.text_align = "center"
				ctx.shadow_color = Color("#cc4422")
				ctx.shadow_blur = 16.0
				ctx.fill_text("DEAD PERIMETER", CW / 2.0, 120.0)
				ctx.shadow_blur = 0.0
				ctx.font = "11px monospace"
				ctx.fill_style = Color("#ff8866")
				ctx.fill_text("━━━━━━━━━━━━━━━━━━━━━━━━", CW / 2.0, 138.0)
				ctx.text_align = "left"
				ctx.global_alpha = tagline_a * alpha
				center_text(ctx, I18n.t("FORT OMEGA — THE LAST PERIMETER"), 162.0, {size = 14.0, color = Color("#cce6ff"), shadow = 0.5})
				center_text(ctx, I18n.t("12 SOLDIERS · ONE WALL · NO RELIEF"), 182.0, {size = 11.0, color = C.acc})
				ctx.global_alpha = sub_a * alpha
				center_text(ctx, I18n.t("DAY 1 · 23:47"), 210.0, {size = 11.0, color = Color("#88ccff")})
				center_text(ctx, I18n.t("— hold what you can —"), 228.0, {size = 10.0, color = Color("#cce"), weight = "normal"})
	ctx.global_alpha = 1.0
	ctx.restore()

# ── Audio scheduling (re-aligned to the 45 s timeline) ─────────
static func fire_once(intro: Dictionary, key: Variant, condition: bool, evt: Dictionary) -> void:
	if not (condition):
		return
	if Js.g(intro, "_fired").has(key):
		return
	Js.g(intro, "_fired")[key] = true
	Js.g(intro, "soundQ").append(evt)

static func schedule_intro_audio(intro: Dictionary, elapsed: float) -> void:
	if not (Js.g(intro, "_fired")):
		intro["_fired"] = {}
	if not (Js.g(intro, "soundQ")):
		intro["soundQ"] = []
	# Scene 1 (0-7s): quiet city hum.
	fire_once(intro, "hum", elapsed > 200.0, {t = "cityHum"})
	# Scene 2 (7-16s): panic — zombie bite hit + sustained screams.
	fire_once(intro, "biteHit", elapsed > 7400.0, {t = "zatk"})
	fire_once(intro, "scream1", elapsed > 7100.0, {t = "scream"})
	fire_once(intro, "scream2", elapsed > 8400.0, {t = "scream"})
	fire_once(intro, "scream3", elapsed > 10600.0, {t = "scream"})
	fire_once(intro, "scream4", elapsed > 12100.0, {t = "scream"})
	fire_once(intro, "scream5", elapsed > 13800.0, {t = "scream"})
	fire_once(intro, "scream6", elapsed > 15200.0, {t = "scream"})
	# Scene 3 (16-26.5s): police containment — sirens + sustained fire.
	fire_once(intro, "siren1", elapsed > 16100.0, {t = "siren"})
	fire_once(intro, "siren2", elapsed > 17800.0, {t = "siren"})
	fire_once(intro, "siren3", elapsed > 20200.0, {t = "siren"})
	fire_once(intro, "siren4", elapsed > 22500.0, {t = "siren"})
	# Cop firing close-up: 4 quick pistol shots up front
	var _t24: Array = [16200.0, 16500.0, 16800.0, 17100.0, 17400.0, 17700.0, 18000.0, 18400.0]
	for i_i: int in len(_t24):
		var i: float = i_i
		var tm: Variant = _t24[i_i]
		fire_once(intro, "gunNear" + Canvas2D.s(i), elapsed > tm, {t = "shot", w = "pistol"})
	# Police line wider: mixed fire
	var _t25: Array = [19700.0, 20100.0, 20500.0, 20900.0, 21300.0, 21700.0, 22100.0, 22500.0, 22900.0, 23300.0]
	for i_i: int in len(_t25):
		var i: float = i_i
		var tm: Variant = _t25[i_i]
		fire_once(intro, "gunWide" + Canvas2D.s(i), elapsed > tm, {t = "shot", w = ("shotgun" if (fmod(i, 3.0)) == 0.0 else ("rifle" if (fmod(i, 2.0)) == 0.0 else "pistol"))})
	# Cop dragged — his pistol firing wildly + final scream
	var _t26: Array = [23700.0, 24100.0, 24500.0, 24900.0, 25300.0, 25700.0, 26100.0]
	for i_i: int in len(_t26):
		var i: float = i_i
		var tm: Variant = _t26[i_i]
		fire_once(intro, "gunDrag" + Canvas2D.s(i), elapsed > tm, {t = "shot", w = "pistol"})
	fire_once(intro, "screamP1", elapsed > 24200.0, {t = "scream"})
	fire_once(intro, "screamP2", elapsed > 25800.0, {t = "scream"})
	# Scene 4 (26.5-32s): collapse — drop hum, start wind, last defender fires.
	fire_once(intro, "humOff", elapsed > 26400.0, {t = "cityHumStop"})
	fire_once(intro, "windOn", elapsed > 26500.0, {t = "windStart", intensity = 0.55})
	# Last defender's rifle (rapid-fire)
	var _t27: Array = [26700.0, 27000.0, 27300.0, 27600.0, 27900.0, 28200.0, 28500.0, 28800.0, 29100.0, 29400.0]
	for i_i: int in len(_t27):
		var i: float = i_i
		var tm: Variant = _t27[i_i]
		fire_once(intro, "lastShot" + Canvas2D.s(i), elapsed > tm, {t = "shot", w = "rifle"})
	# Fire crackles
	var _t28: Array = [27200.0, 28200.0, 29200.0, 30200.0, 31200.0]
	for i_i: int in len(_t28):
		var i: float = i_i
		var tm: Variant = _t28[i_i]
		fire_once(intro, "crack" + Canvas2D.s(i), elapsed > tm, {t = "crackle"})
	# Scene C (32-38.5s): military convoy — heli (distant air support)
	# + soft wind.
	fire_once(intro, "heliFar", elapsed > 32000.0, {t = "heliStart", intensity = 0.45})
	fire_once(intro, "heliFarOff", elapsed > 38000.0, {t = "heliStop"})
	# Scene 5 (38.5-50s): Fort Omega — title sting + wind out for the hush.
	fire_once(intro, "sting", elapsed > 43200.0, {t = "titleSting"})
	fire_once(intro, "windOff", elapsed > 47500.0, {t = "windStop"})
	# Backstop: kill any lingering loop at the very end.
	if elapsed >= INTRO_DURATION:
		fire_once(intro, "finalHum", true, {t = "cityHumStop"})
		fire_once(intro, "finalWind", true, {t = "windStop"})
		fire_once(intro, "finalHeli", true, {t = "heliStop"})

# ── Public entry ───────────────────────────────────────────────

static func d_intro_scene(ctx: Canvas2D, intro: Dictionary, now: float) -> void:
	var elapsed: float = now - (Js.or_(Js.g(intro, "startedAt"), now))
	schedule_intro_audio(intro, elapsed)
	var t_now: float = minf(elapsed, INTRO_DURATION - 1.0)
	var shot: Variant = find_shot(t_now)
	var shot_t: float = (t_now - Js.g(shot, "from")) / (Js.g(shot, "to") - Js.g(shot, "from"))  # 0..1
	ctx.save()
	ctx.clear_rect(0.0, 0.0, CW, CH)
	match str(Js.g(shot, "draw")):
		"cafeDrinker": d_shot_cafe_drinker(ctx, shot_t, now)
		"quietStreet": d_shot_quiet_street(ctx, shot_t, now)
		"zombieBite": d_shot_zombie_bite(ctx, shot_t, now)
		"familyFleeing": d_shot_family_fleeing(ctx, shot_t, now)
		"streetChaos": d_shot_street_chaos(ctx, shot_t, now)
		"copFiring": d_shot_cop_firing(ctx, shot_t, now)
		"policeLine": d_shot_police_line(ctx, shot_t, now)
		"copDragged": d_shot_cop_dragged(ctx, shot_t, now)
		"lastDefender": d_shot_last_defender(ctx, shot_t, now)
		"streetDead": d_shot_street_dead(ctx, shot_t, now)
		"convoyWide": d_shot_convoy_wide(ctx, shot_t, now)
		"convoyClose": d_shot_convoy_close(ctx, shot_t, now)
		"soldierAiming": d_shot_soldier_aiming(ctx, shot_t, now)
		"fortWide": d_shot_fort_wide(ctx, shot_t, now)
	# Short fade-from-black between shots that sit at scene boundaries
	# (otherwise rely on hard cuts).
	var scene_boundary := func(s: Variant) -> Variant:
		return [7000.0, 16000.0, 26500.0, 32000.0, 38500.0].has(Js.g(s, "from"))
	
	if scene_boundary.call(shot) and (shot_t < 0.1):
		ctx.fill_style = Canvas2D.rgba(0, 0, 0, 1.0 - (shot_t / 0.1))
		ctx.fill_rect(0.0, 0.0, CW, CH)
	# Banner text per shot
	d_banner_text(ctx, shot, elapsed, now)
	# Letterboxing + progress + SKIP (always screen-space)
	d_letterbox(ctx)
	d_progress_bar(ctx, minf(1.0, elapsed / INTRO_DURATION))
	d_skip_button(ctx, intro)
	ctx.restore()

