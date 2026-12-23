class_name CineExtraction
## Ending cinematic (story, timeline, texts and sounds of
## src/render/extraction.js), played after the vaccine campaign:
##
##   gold     LZ Bravo in a clear golden dawn: everybody runs aboard, the
##            case glowing green, and the Black Hawk climbs into the sun
##   silver   the same roof, cold and grey, in the rain: helmets on
##            rifles by the stairs for those who did not make it
##   bronze   the roof in smoke and ash, no sun, the case open and empty
##   failure  Highway 17 at night: the convoy burns in the rain, the vial
##            lies broken, nobody answers Command
##
## All end on a title card.

const CW := float(World.CW)
const CH := float(World.CH)
const GY := float(World.GY)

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
		fire.call("fire", off > 0.0, {t = "loopStart", n = "fire", level = 1.6, tc = 0.8})
		fire.call("night", off > 0.0, {t = "loopStart", n = "night", level = 1.6, tc = 0.8})
		fire.call("staticOff", off > CARD_AT, {t = "staticStop"})
	else:
		fire.call("heli", off > 0.0, {t = "heliStart", intensity = 0.6})
		fire.call("g1", off > 6800.0, {t = "groan", zt = "walker"})
		for i in 9:
			fire.call("step%d" % i, off > 1500.0 + i * 270.0, {t = "step", floor = "metal" if i > 5 else "street", level = 1.3})
		fire.call("roof", off > 6200.0, {t = "door", x = 200.0})
		fire.call("g2", off > 8300.0, {t = "groan", zt = "runner", x = 180.0})
		fire.call("g3", off > 9900.0, {t = "roar", x = 160.0})
		fire.call("heliAway", off > 12000.0, {t = "heliStart", intensity = 0.25})
		fire.call("heliOff", off > 13800.0, {t = "heliStop"})
	if Js.g(e, "tier") != "failure":
		CineFight.sound(e, "lz", rooftop(), off)
	fire.call("windOff", off > (EXTRACTION_DURATION - 400.0), {t = "windStop"})
	fire.call("sting", off > CARD_AT, {t = "titleSting"})

const ROOF := CH - 96.0   # the line feet stand on
const PAD_X := 560.0
const LIFT := 9800.0
const HAWK_SC := 1.22
const DOOR_X := PAD_X - 12.0

## The door gunner and what comes up the stairs. Those after the last
## burst find an empty pad.
const BURSTS := [7350.0, 7470.0, 7590.0, 8250.0, 8370.0, 8490.0, 9150.0, 9270.0, 9390.0]


static func rooftop() -> CineFight:
	return CineFight.plan("lz", func() -> CineFight:
		var F := CineFight.new()
		F.level = 0.6
		F.gun({x = DOOR_X - 20.0, y = ROOF + 16.0, sc = 0.8, w = "rifle", facing = -1.0, times = BURSTS})
		for i in 7:
			var run := i == 1 or i == 4
			F.foe({id = [2, 4, 7, 5, 23, 14, 21][i], type = "runner" if run else "walker", x = 96.0, y = ROOF + 14.0 + (i * 7) % 15, sc = 1.32, dir = 1.0, v = 0.105 if run else 0.044, at = 6350.0 + i * 620.0, hp = 3 if i < 3 else 99, stop = DOOR_X - 20.0 - i * 26.0 + 60.0 * (i % 2)})
		return F.solve())


## A soldier running with the rifle across the chest.
static func _dash(ci: CanvasItem, v: Transform2D, who: Dictionary, x: float, y: float, sc: float, d: float, carries: bool, now: float) -> void:
	var w: String = who.get("weapon", "rifle")
	var at := Vector2(3.0, 11.0)
	const TILT := 0.42
	var gun := func(c: CanvasItem, xf: Transform2D, G: Humanoid.Rig) -> void:
		var m := xf * Transform2D(TILT, G.shoulder + at) * Transform2D(0.0, -Weapons.wpt(w, "grip"))
		LivePaint.blit(c, People.gun_frame(w), m)
		LivePaint.blit(c, People.gun_part_frame(w), m)
	var o := {turn = 0.30, far = at, far_hand = "palm", far_ang = TILT, near = at + (Weapons.wpt(w, "fore") - Weapons.wpt(w, "grip")).rotated(TILT), near_hand = "fore", near_ang = TILT, over = gun}
	if carries:
		o = {turn = 0.24, near = Vector2(10.0, 14.0), near_hand = "fist"}
	CineCast.runner(ci, v, People.soldier_look(who), x, y, sc, 1.0, d / (CineCast.RUN_STEP * sc), o)
	if carries:
		_case(ci, v, x + 15.0 * sc, y - 21.0 * sc, sc * 0.9, now)


## The dawn of each tier.
const MOODS := {
	gold = {
		sky = [Color("#2a2a56"), Color("#7a4a72"), Color("#e08a58"), Color("#ffdc92")], sun = Color(1.0, 0.86, 0.56), haze = Color(1.0, 0.72, 0.44), far = Color("#8a5a5c"), near = Color("#40303c"), rim = Color(1.0, 0.80, 0.50, 0.7),
		cloud = Color(0.98, 0.62, 0.46), ambient = 0.84, tint = Vector3(1.0, 0.88, 0.80), sat = 1.06, light = Vector3(1.0, 0.78, 0.46), k = 1.25, roof = Color("#5c5450"),
	},
	silver = {
		sky = [Color("#1c2836"), Color("#3c4c5e"), Color("#7c8c98"), Color("#c6d0d2")], sun = Color(0.90, 0.95, 1.0), haze = Color(0.70, 0.78, 0.84), far = Color("#55636f"), near = Color("#272f3a"), rim = Color(0.86, 0.93, 1.0, 0.5),
		cloud = Color(0.50, 0.56, 0.62), ambient = 0.74, tint = Vector3(0.84, 0.92, 1.0), sat = 0.70, light = Vector3(0.82, 0.90, 1.0), k = 0.7, roof = Color("#50545a"),
	},
	bronze = {
		sky = [Color("#1e1612"), Color("#46301f"), Color("#7e5432"), Color("#a87444")], sun = Color(0.95, 0.52, 0.26), haze = Color(0.60, 0.40, 0.25), far = Color("#5c4230"), near = Color("#2a1f1a"), rim = Color(0.90, 0.60, 0.36, 0.4),
		cloud = Color(0.40, 0.27, 0.19), ambient = 0.62, tint = Vector3(1.0, 0.82, 0.66), sat = 0.82, light = Vector3(1.0, 0.58, 0.32), k = 0.6, roof = Color("#4a4038"),
	},
}
const SUN := Vector2(716.0, 268.0)


# ── The roof ───────────────────────────────────────────────────────

static func _far(p: Scenery.Pen, M: Dictionary, k: int) -> void:
	var base := 420.0
	if k == 0:
		Skyline.row(p, 71, -90, 1220, base, CineSets.pal(M["far"], Color(M["far"] * 0.86, 1), M["rim"], 0.0, 0), {w0 = 26.0, w1 = 62.0, h0 = 50.0, h1 = 200.0, gap = 26.0, wave = 0.012}, [[690, 800]])
		Skyline.crane(p, 420, base, 190, 78, Color(M["far"] * 0.86, 1), M["rim"])
		p.vgrad(-80, base - 190, 1300, 192, Color(M["haze"], 0), Color(M["haze"], 0.85))
	else:
		Skyline.row(p, 29, -90, 1320, base, CineSets.pal(M["near"], Color(M["near"] * 0.7, 1), M["rim"], 0.0, 2), {w0 = 56.0, w1 = 110.0, h0 = 20.0, h1 = 128.0, gap = 60.0, wave = 0.013})
		p.vgrad(-80, base - 90, 1400, 92, Color(M["haze"], 0), Color(M["haze"], 0.6))


const INK := Color(0.030, 0.028, 0.032)


static func _roof(p: Scenery.Pen, M: Dictionary, tier: String) -> void:
	var col: Color = M["roof"]
	var rim: Color = M["rim"]
	# Parapet behind, then the roof itself in felt sheets.
	p.rect(-80, ROOF - 48, 1080, 26, INK)
	p.surf(Scenery.CONCRETE, -80, ROOF - 46, 1080, 24, Color(col * 1.1, 1))
	p.rect(-80, ROOF - 49, 1080, 5, Color(col * 1.35, 1))
	p.rect(-80, ROOF - 49, 1080, 1.4, rim)
	p.surf(Scenery.ASPHALT, -80, ROOF - 22, 1080, 170, Color(col * 0.9, 1))
	p.vgrad(-80, ROOF - 22, 1080, 14, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
	var x := -60.0
	while x < 1000:
		p.line(x, ROOF - 22, x - 60, 580, 1.0, Color(0, 0, 0, 0.32))
		p.line(x + 1.4, ROOF - 22, x - 58.6, 580, 0.7, Color(1, 1, 1, 0.07))
		x += 74.0
	# The pad: ring, H, worn by weather.
	for r: Array in [[186.0, 6.0], [172.0, 1.6]]:
		var pts := PackedVector2Array()
		for i in 49:
			var a := TAU * i / 48.0
			pts.append(Vector2(PAD_X + cos(a) * float(r[0]), ROOF + 24 + sin(a) * float(r[0]) * 0.20))
		p.path(pts, r[1], Color(0.92, 0.76, 0.26, 0.75))
	for q: Array in [[-46, 6, 13, 38], [33, 6, 13, 38], [-34, 21, 68, 8]]:
		p.poly(PackedVector2Array([Vector2(PAD_X + float(q[0]) + 4, ROOF + float(q[1])), Vector2(PAD_X + float(q[0]) + float(q[2]) + 4, ROOF + float(q[1])), Vector2(PAD_X + float(q[0]) + float(q[2]) - 2, ROOF + float(q[1]) + float(q[3])), Vector2(PAD_X + float(q[0]) - 2, ROOF + float(q[1]) + float(q[3]))]), Color(0.92, 0.92, 0.86, 0.62), false)
	for i in 40:
		p.ell(PAD_X - 180 + CineAir.rnd(i, 1) * 360, ROOF - 6 + CineAir.rnd(i, 2) * 66, 3 + 9 * CineAir.rnd(i, 3), 1.4, Color(col * 0.75, 0.55))
	# Stairhead.
	p.glow(100, ROOF - 14, 110, 12, Color(0, 0, 0, 0.7), false)
	p.rect(24, ROOF - 136, 140, 120, INK)
	p.surf(Scenery.BRICK, 26, ROOF - 134, 136, 118, Color("#6a4a3c") * Color(M["ambient"], M["ambient"], M["ambient"], 1))
	p.rect(16, ROOF - 146, 156, 13, INK)
	p.surf(Scenery.CONCRETE, 18, ROOF - 144, 152, 10, Color(col * 1.2, 1))
	p.rect(18, ROOF - 144, 152, 1.4, rim)
	p.vgrad(160, ROOF - 134, 3, 118, rim, Color(rim, 0.1))
	p.rect(66, ROOF - 102, 62, 86, INK)
	p.vgrad(69, ROOF - 99, 56, 83, Color("#0b0808"), Color("#1c100c"))
	for i in 5:
		p.rect(69, ROOF - 30 + i * 3.0, 56, 1.0, Color(0.4, 0.26, 0.18, 0.5))
	# The door hangs open; the lamp over it.
	p.poly(PackedVector2Array([Vector2(126, ROOF - 101), Vector2(152, ROOF - 94), Vector2(152, ROOF - 8), Vector2(126, ROOF - 16)]), INK)
	p.surf_poly(Scenery.STEEL, PackedVector2Array([Vector2(128, ROOF - 98), Vector2(150, ROOF - 92), Vector2(150, ROOF - 11), Vector2(128, ROOF - 18)]), Color("#54605a"))
	p.rect(86, ROOF - 116, 24, 9, INK)
	p.rect(88, ROOF - 114, 20, 5, Color(1.0, 0.28, 0.18))
	p.text(98, ROOF - 122, "EXIT", 7, Color(1.0, 0.45, 0.32, 0.9))
	# Plant to the right: a fan housing, ducts, a mast.
	p.glow(850, ROOF - 16, 90, 10, Color(0, 0, 0, 0.7), false)
	p.rect(794, ROOF - 76, 92, 58, INK)
	p.surf(Scenery.STEEL, 796, ROOF - 74, 88, 54, Color(col * 1.15, 1))
	p.rect(796, ROOF - 74, 88, 1.4, rim)
	for i in 9:
		p.rect(804 + i * 8.4, ROOF - 62, 4.4, 34, Color(0, 0, 0, 0.55))
	p.rect(812, ROOF - 92, 50, 17, INK)
	p.surf(Scenery.STEEL, 814, ROOF - 90, 46, 15, Color(col * 1.0, 1))
	p.rect(905, ROOF - 210, 4, 190, INK)
	p.rect(905.6, ROOF - 210, 1.2, 190, rim)
	for y: float in [190.0, 160.0, 130.0]:
		p.line(890, ROOF - y, 924, ROOF - y, 1.6, INK)
	p.line(907, ROOF - 205, 960, ROOF - 30, 0.8, INK)
	p.line(907, ROOF - 205, 850, ROOF - 76, 0.8, INK)
	for q: Array in [[232, 26], [300, 18]]:
		p.rect(q[0], ROOF - 22 - float(q[1]), 15, float(q[1]) + 6, INK)
		p.surf(Scenery.STEEL, float(q[0]) + 1, ROOF - 21 - float(q[1]), 13, float(q[1]) + 4, Color(col * 1.1, 1))
		p.ell(float(q[0]) + 7.5, ROOF - 22 - float(q[1]), 12, 4, INK)
		p.ell(float(q[0]) + 7.5, ROOF - 23 - float(q[1]), 11, 3, Color(col * 1.25, 1))
	StreetArt.litter(p, -60, 960, ROOF - 10, 540, 60, 6)
	if tier != "gold":
		var sky := Color(M["sky"][2])
		for q: Array in [[260, ROOF + 26, 70, 7], [420, ROOF + 60, 96, 9], [720, ROOF + 56, 84, 8]]:
			if tier == "silver":
				StreetArt.puddle(p, q[0], q[1], q[2], q[3], int(q[0]), sky, 0.0)
	if tier == "bronze":
		# The case, forced open, nothing in it.
		var c := Vector2(300, ROOF + 30)
		p.glow(c.x, c.y + 4, 40, 7, Color(0, 0, 0, 0.7), false)
		p.poly(PackedVector2Array([c + Vector2(-26, -4), c + Vector2(20, -6), c + Vector2(28, 8), c + Vector2(-22, 11)]), INK)
		p.poly(PackedVector2Array([c + Vector2(-23, -2.6), c + Vector2(18.6, -4.4), c + Vector2(25, 6.6), c + Vector2(-20, 9)]), Color("#9aa0a4"))
		p.poly(PackedVector2Array([c + Vector2(-18, -1), c + Vector2(15, -2.6), c + Vector2(19, 4.6), c + Vector2(-16, 6.4)]), Color("#1a1c1c"))
		p.poly(PackedVector2Array([c + Vector2(-26, -4), c + Vector2(20, -6), c + Vector2(13, -27), c + Vector2(-32, -24)]), INK)
		p.poly(PackedVector2Array([c + Vector2(-24, -5.4), c + Vector2(17.6, -7.2), c + Vector2(11.4, -25), c + Vector2(-29.6, -22.4)]), Color("#7a8084"))
		for i in 7:
			p.line(c.x + 34 + i * 7, c.y + 3 - i % 3 * 4, c.x + 38 + i * 7, c.y + 1 - i % 2 * 3, 1.2, Color(0.72, 0.86, 0.80, 0.8))


## A helmet on a rifle: one for each who is not here (silver).
static func _cross(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float) -> void:
	var xf := CineCast.at(v, x, y, sc)
	ci.draw_set_transform_matrix(v)
	Fx.contact_shadow(ci, x, y + 1, sc, 12.0)
	LivePaint.blit(ci, People.weapon_frame("rifle"), xf * Transform2D(PI / 2.0 + 0.04, Vector2(0, -28)))
	var f := SpriteCache.frame("cine|helmet", Rect2(-14, -14, 28, 24), func(g: VecCanvas) -> void:
		Paint.shape(g, [Vector2(-9, 4), Vector4(-10, -9, 0, -9.6), Vector4(10, -9, 9.4, 4), Vector4(0, 6.4, -9, 4)], Color("#4a5234"))
		Paint.line(g, [Vector2(-9, 2.6), Vector2(0, 4.6), Vector2(9, 2.6)] as Array[Vector2], Paint.INNER, 0.9)
		Paint.line(g, [Vector2(-7, 4.4), Vector2(-5.4, 9)] as Array[Vector2], Color("#2a2a20"), 0.8), 2.2, true)
	LivePaint.blit(ci, f, xf * Transform2D(0.10, Vector2(1, -45)))
	var b := SpriteCache.frame("cine|boots", Rect2(-14, -12, 28, 14), func(g: VecCanvas) -> void:
		for q: float in [-6.0, 4.0]:
			Paint.shape(g, [Vector2(q - 3, -9), Vector2(q + 1.6, -9), Vector2(q + 2, -4), Vector4(q + 7, -3.6, q + 7, 0), Vector2(q - 3.4, 0)], Color("#2a2018")), 2.0, true)
	LivePaint.blit(ci, b, xf)
	ci.draw_set_transform_matrix(v)


## The sample in its case, carried: the green of the vial shows.
static func _case(ci: CanvasItem, v: Transform2D, x: float, y: float, sc: float, now: float) -> void:
	var f := SpriteCache.frame("cine|case", Rect2(-13, -12, 26, 22), func(g: VecCanvas) -> void:
		Props.part(g, Props._pts([-3.4, -8, -2.6, -10.4, 2.6, -10.4, 3.4, -8]), Color("#33383c"), 2.0, 0.8)
		Props.box(g, -10, -8, 20, 14, Color("#c4c9cc"), 4.0, 1.0)
		Props.flat(g, -10, -1.6, 20, 0.8, Color(0, 0, 0, 0.45))
		Props.box(g, -5, -5.6, 10, 5, Color("#58f07c"), 5.0, 0.7), 2.4, true)
	LivePaint.blit(ci, f, CineCast.at(v, x, y, sc, 1.0, 0.08 * sin(now / 130.0)))
	ci.draw_set_transform_matrix(v)
	Fx.glow(ci, Vector2(x, y - 2), 30 * sc, [[0.0, Color(0.4, 1, 0.55, 0.55)], [1.0, Color(0.2, 1, 0.4, 0)]], Color(1, 1, 1, 0.75 + 0.25 * sin(now / 200.0)))


## The Black Hawk on the pad, then climbing away towards the sun.
static func _hawk_at(off: float) -> Dictionary:
	var rest := Vector2(PAD_X, ROOF - 32.0)
	if off < LIFT:
		return {p = rest + Vector2(0, 0.5 * sin(off / 45.0)), tilt = 0.0, sc = HAWK_SC, low = 1.0}
	var t := (off - LIFT) / 1000.0
	var up := 16.0 * t + 19.0 * t * t
	var fwd := pow(maxf(0.0, t - 1.0), 2.0) * 34.0
	var sc := HAWK_SC * lerpf(1.0, 0.34, CineAir.ease((t - 1.2) / 4.6))
	# Up, then away into the light: smaller, curving to the sun.
	var p := Vector2(rest.x + fwd, rest.y - up).lerp(Vector2(SUN.x + 6.0, SUN.y - 58.0), CineAir.ease((t - 1.6) / 4.4))
	return {p = p, tilt = 0.16 * CineAir.ease((t - 0.8) / 1.4), sc = sc, low = clampf(1.0 - up / 180.0, 0.0, 1.0)}


static func _landing(st: CineStage, e: Dictionary, off: float, now: float) -> void:
	var tier: String = e["tier"] if MOODS.has(e["tier"]) else "gold"
	var M: Dictionary = MOODS[tier]
	var rise := minf(1.0, 0.25 + off / 15000.0)
	var H := _hawk_at(off)
	var hp: Vector2 = H["p"]
	var up := CineAir.ease((off - LIFT - 300.0) / 3600.0)
	var a := CineAir.ease(off / 5200.0)
	st.camera(Vector2(lerpf(lerpf(352, 474, a), 506, up), lerpf(lerpf(334, 322, a), 270, up)), lerpf(lerpf(1.30, 1.12, a), 1.03, up))
	st.handheld(now, lerpf(1.6, 0.6, up))
	var sun := SUN + Vector2(0, 46.0 * (1.0 - rise))
	var sun_col: Color = M["sun"]
	st.far("lz" + tier)
	st.plate("lz|sky|" + tier, Rect2(-40, -40, 980, 480), func(p: Scenery.Pen) -> void:
		CineSets.sky(p, Rect2(-40, -40, 980, 470), M["sky"])
		if tier == "gold":
			CineSets.stars(p, Rect2(-40, -40, 980, 170), 60, 5, 0.6), 0.05, 0.6)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		var k := 0.45 + 0.55 * rise
		Scenery.light(ci, sun, 460, 300, Color(sun_col, 0.34 * k))
		Scenery.light(ci, sun, 170, 150, Color(sun_col, (0.55 if tier != "bronze" else 0.40) * k))
		if tier == "gold":
			ci.draw_circle(sun, 27, Color(1.0, 0.95, 0.80))
		elif tier == "silver":
			ci.draw_circle(sun, 22, Color(0.94, 0.97, 1.0, 1.0))
		else:
			ci.draw_circle(sun, 21, Color(0.92, 0.50, 0.26))
		var cl: Color = M["cloud"]
		CineAir.bank(ci, Rect2(-40, 10, 980, 210), now, 800, 7, cl, 0.55 if tier == "gold" else 0.95, Scenery.CLOUDS)
		CineAir.bank(ci, Rect2(-40, 170, 980, 130), now + 7e4, 560, 12, cl, 0.45 if tier == "gold" else 0.8, Scenery.CLOUDS)
		if tier == "gold":
			for i in 7:
				# Birds, far off: the first morning with any.
				var q := Vector2(330 + i * 21 + off * 0.012, 176 + absf(i - 3.0) * 7 + sin(now / 800.0 + i) * 3)
				var w := sin(now / 170.0 + i) * 3.0
				ci.draw_polyline(PackedVector2Array([q + Vector2(-6, -w), q, q + Vector2(6, -w)]), Color(0.20, 0.11, 0.14, 0.9), 1.3, true), 0.08)
	st.plate("lz|far|" + tier, Rect2(-80, 170, 1300, 252), func(p: Scenery.Pen) -> void: _far(p, M, 0), 0.16, 0.8)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for i in (2 if tier == "gold" else 4):
			var x := 130.0 + i * 210.0
			var c2: Color = Color(M["near"]) * 0.9
			Scenery.smoke(ci, Vector2(x, 400), Vector2(x + 70, 20), 22, 120, 80, now, i * 1.3, Color(c2.r, c2.g, c2.b, 0.6), Color(c2.r, c2.g, c2.b, 0.7)), 0.24)
	st.plate("lz|near|" + tier, Rect2(-80, 270, 1400, 152), func(p: Scenery.Pen) -> void: _far(p, M, 1), 0.34, 0.9)
	st.near()
	if off > LIFT + 2600.0:
		# Far enough to be part of the sky.
		st.act(func(ci: CanvasItem, v: Transform2D) -> void: CineVehicles.hawk(ci, v, hp.x, hp.y, H["sc"], H["tilt"], now, false))
	st.plate("lz|roof|" + tier, Rect2(-80, ROOF - 230, 1080, 330), func(p: Scenery.Pen) -> void: _roof(p, M, tier), 1.0, 1.1)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		for i in 10:
			var an := TAU * i / 10.0
			var on := 1.0 if (int(now / 260.0) + i) % 5 == 0 else 0.25
			var q := Vector2(PAD_X + cos(an) * 200.0, ROOF + 24 + sin(an) * 41.0)
			ci.draw_rect(Rect2(q.x - 2, q.y - 3, 4, 3), Color(0.4, 1.0, 0.5))
			Scenery.light(ci, q, 18, 12, Color(0.3, 1.0, 0.45, 0.7 * on))
		Scenery.light(ci, Vector2(98, ROOF - 111), 44, 30, Color(1.0, 0.25, 0.15, 0.6))
		if tier == "gold":
			CineAir.shafts(ci, sun, 760, now, Color(1.0, 0.80, 0.48, 0.17 * rise))
		# Low sun raking over the felt.
		Scenery.light(ci, Vector2(sun.x, ROOF + 10), 300, 34, Color(sun_col, 0.34 * rise)))
	var crew: Array = e["crew"]
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		Fx.glow_ellipse(ci, Vector2(hp.x if off < LIFT + 2600.0 else PAD_X, ROOF + 22), 210, 17, Fx.SHADOW, Color(1, 1, 1, H["low"]))
		if tier == "silver":
			for i in 3:
				_cross(ci, v, 200.0 + i * 46.0, ROOF + 8.0, 1.25)
		var aboard: Array = []
		for i in crew.size():
			if 120.0 + (off - 700.0 - i * 650.0) * 0.16 >= DOOR_X:
				aboard.append(CineCast.who(str(crew[i].get("name")), crew[i]))
		if off < LIFT + 2600.0:
			CineVehicles.hawk(ci, v, hp.x, hp.y, H["sc"], H["tilt"], now, off < LIFT + 600.0, 1.0, aboard.slice(-3))
			var shot := CineFight.last_round(rooftop().guns[0], off)
			var age := off - float(shot.get("t", -1e9))
			if age < 260.0:
				var m := hp + Vector2(-52.0, 0.0) * float(H["sc"])
				if age < 80.0:
					ci.draw_set_transform_matrix(CineCast.at(v, m.x, m.y, 1.0, -1.0))
					Fx.muzzle_flash(ci, 0.0, 0.0, 17.0, 1.0 - age / 80.0, "rifle", floorf(off - age))
				CineFight.tracer(ci, v, m, shot["to"], age)
		# From the stairs to the door, bent under the rotor.
		for i in range(crew.size() - 1, -1, -1):
			var start := 700.0 + i * 650.0
			var d := (off - start) * 0.16
			var x := 120.0 + d
			if off < start or x >= DOOR_X:
				continue
			var in_ := CineAir.ease((x - DOOR_X + 34.0) / 34.0)
			_dash(ci, v, CineCast.who(str((crew[i] as Dictionary).get("name")), crew[i]), x, ROOF + 16.0 + (i % 2) * 5.0 - 18.0 * in_, lerpf(1.32, 0.92, in_), d, i == 0 and e["vaccine"], now)
		CineFight.play(ci, v, rooftop().cast(off, now, false)), 1.0, 1.5)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void: CineAir.downwash(ci, v, now, PAD_X, ROOF + 18.0, H["low"], Color(M["haze"]) * Color(0.72, 0.72, 0.74)))
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		if tier == "silver":
			CineAir.rain(ci, now, 110, 0.10, Color(0.84, 0.90, 0.96), 0.30, 0.3)
			CineAir.rain(ci, now + 5e3, 40, 0.12, Color(0.90, 0.95, 1.0), 0.26, 1.0)
		elif tier == "bronze":
			CineAir.bank(ci, Rect2(-20, 250, 940, 250), now, 560, 60, Color(0.46, 0.31, 0.20), 0.50, Scenery.CLOUDS)
			CineAir.ash(ci, now, 120, Color(0.64, 0.50, 0.40), 0.7, 90.0)
		else:
			CineAir.ash(ci, now, 46, Color(1.0, 0.84, 0.56), 0.6, -26.0), 0.0)
	st.grade({ambient = lerpf(float(M["ambient"]) * 0.74, float(M["ambient"]) * 0.94, rise), tint = M["tint"], moon = 0.0, scatter = 0.30, vignette = 0.46 if tier == "gold" else 0.6, sat = M["sat"], bloom = 0.55, threshold = 0.74})
	st.light(sun, 640, 0.55 * float(M["k"]) * (0.4 + 0.6 * rise), M["light"], 0.16)
	st.light(Vector2(760, ROOF - 150), 420, 0.5 * float(M["k"]), M["light"])
	st.light(Vector2(98, ROOF - 104), 150, 0.6, Vector3(1.0, 0.25, 0.16))
	if off < LIFT + 600.0:
		st.light(hp + Vector2(-10, 4), 120, 0.7, Lighting.WARM)
	var burst := off - float(CineFight.last_round(rooftop().guns[0], off).get("t", -1e9))
	if burst < 95.0:
		st.light(hp + Vector2(-60, 0), 200, 1.1 * CineIntroFall.flash_k(burst), Lighting.MUZZLE)
	if e["vaccine"] and off > 700.0 and 120.0 + (off - 700.0) * 0.16 < DOOR_X:
		st.light(Vector2(133.0 + (off - 700.0) * 0.16, ROOF - 30), 110, 0.9, Vector3(0.35, 1.0, 0.5))


# ── Highway 17 ─────────────────────────────────────────────────────

static func _road(p: Scenery.Pen) -> void:
	CineIntroFort._highway(p)


static func _highway(st: CineStage, e: Dictionary, off: float, now: float) -> void:
	var a := CineAir.ease(off / 15500.0)
	st.camera(Vector2(lerpf(520, 392, a), lerpf(292, 338, a)), lerpf(1.04, 1.28, a))
	st.handheld(now, 0.7)
	# A storm over the city, far lightning.
	var u := fposmod(now, 5300.0)
	var bolt := maxf(maxf(0.0, 1.0 - absf(u - 160.0) / 90.0), 0.7 * maxf(0.0, 1.0 - absf(u - 390.0) / 120.0))
	st.far("hw")
	CineIntroFort._road_sky(st, "hw", 392, now)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.bank(ci, Rect2(-40, -20, 980, 250), now, 700, 18, Color(0.13, 0.15, 0.22), 1.0, Scenery.CLOUDS)
		Scenery.light(ci, Vector2(250, 150), 420, 220, Color(0.6, 0.7, 1.0, 0.5 * bolt)), 0.07)
	CineIntroFort._road_city(st, "hw", 392, 0.0)
	st.near()
	st.plate("hw|road", Rect2(-120, 120, 1160, 450), _road, 1.0, 1.0, Vector2(40, 0))
	var W := Vector2(618, 448)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.fire_glow(ci, W + Vector2(-20, -60), 330, 190, now, 0.55)
		CineAir.fire_row(ci, W.x - 104, W.x + 40, W.y - 66, 130, now, 1.0, 6)
		Scenery.smoke(ci, W + Vector2(-30, -90), W + Vector2(130, -480), 80, 300, 150, now, 1.0, Color(0.52, 0.20, 0.08, 0.85), Color(0.06, 0.05, 0.06, 0.9))
		Scenery.light(ci, W + Vector2(-10, 26), 260, 22, Color(1.0, 0.45, 0.15, 0.45 * CineAir.flick(now))))
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		CineVehicles.wreck(ci, v, W.x, W.y, 1.42, -0.03)
		CineCast.soldier(ci, v, CineCast.who("Omega", {id = 7, state = "dead", weapon = "rifle"}), 800, 466, 1.5, now), 1.0, 1.5)
	st.back(func(ci: CanvasItem, v: Transform2D) -> void:
		ci.draw_set_transform_matrix(v)
		CineAir.fire_row(ci, W.x - 92, W.x - 6, W.y - 32, 58, now, 5.0, 4)
		CineAir.splashes(ci, now, 60, 412, 540, Color(0.8, 0.86, 1.0), 0.5))
	# They drift past; nobody here is worth stopping for.
	st.act(func(ci: CanvasItem, v: Transform2D) -> void:
		for i in 6:
			var gone := off * (0.036 + 0.001 * (i % 3))
			var x := CW + 20.0 + i * 118.0 - gone
			if x > -80.0 and x < CW + 90.0:
				CineCast.zombie(ci, v, [2, 7, 5, 14, 9, 21][i], "tank" if i == 4 else "walker", x, 470.0 + (i * 2 % 3) * 11.0, 1.55 + 0.08 * (i * 2 % 3), now, {facing = -1.0, dist = gone}), 1.0, 1.5)
	# In front of everything: what they died for.
	st.act(func(ci: CanvasItem, v: Transform2D) -> void: _vial(ci, v, Vector2(318, 474), now), 1.05, 3.0)
	st.plain(func(ci: CanvasItem, v: Transform2D) -> void:
		CineAir.puffs(ci, v, now, 6, -160, 1060, 520, 580, 90, 6400, Color(0.13, 0.11, 0.13, 0.55)), 1.3)
	st.back(func(ci: CanvasItem, _v: Transform2D) -> void:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		CineAir.rain(ci, now, 130, 0.20, Color(0.78, 0.84, 1.0), 0.28, 0.35)
		CineAir.rain(ci, now + 5e3, 46, 0.24, Color(0.86, 0.90, 1.0), 0.26, 1.0)
		CineAir.embers(ci, Rect2(380, 40, 460, 430), now, 40, 1.2, 0.9), 0.0)
	st.grade({ambient = 0.40 + 0.35 * bolt, tint = Vector3(0.72, 0.78, 1.0), moon = 0.5, scatter = 0.40, vignette = 0.68, sat = 0.92, bloom = 0.75})
	st.light(W + Vector2(-30, -80), 520, 1.5 * CineAir.flick(now), Lighting.FIRE)
	st.light(Vector2(318, 462), 190, 0.85 + 0.15 * sin(now / 300.0), Vector3(0.30, 1.0, 0.45), 1.05)


## The broken case and the vial, its green running into the water.
static func _vial(ci: CanvasItem, v: Transform2D, p: Vector2, now: float) -> void:
	var pulse := 0.75 + 0.25 * sin(now / 300.0)
	ci.draw_set_transform_matrix(v)
	Fx.glow_ellipse(ci, p + Vector2(18, 6), 108, 17, [[0.0, Color(0.30, 0.95, 0.42, 0.75)], [0.55, Color(0.16, 0.70, 0.30, 0.50)], [0.8, Color(0.08, 0.40, 0.18, 0.32)], [1.0, Color(0.02, 0.2, 0.08, 0.0)]], Color(1, 1, 1, pulse))
	var f := SpriteCache.frame("cine|vial", Rect2(-46, -30, 120, 46), func(g: VecCanvas) -> void:
		# Case on its side, lid torn; foam; the vial in two.
		Props.part(g, Props._pts([-40, -20, -6, -24, 0, -2, 2, 6, -36, 8]), Color("#aab0b4"), 4.0, 1.2)
		Props.part(g, Props._pts([-34, -15, -10, -18, -4, 1, -30, 3]), Color("#16181a"), 2.0, 0.8)
		Props.part(g, Props._pts([-6, -24, 12, -14, 18, 0, 2, 6]), Color("#858b90"), 5.0, 1.0)
		Props.dot(g, -20, -20.6, 1.8, INK)
		Paint.detail(g, func(t: VecCanvas) -> void:
			t.fill_style = Color(0.42, 1.0, 0.56, 0.95)
			t.begin_path()
			for q: Vector2 in [Vector2(20, -1), Vector2(38, -5), Vector2(39.6, 1), Vector2(22, 5)]:
				t.line_to(q.x, q.y)
			t.fill()
			t.stroke_style = Color(0.86, 1.0, 0.92, 0.9)
			t.line_width = 1.0
			t.stroke()
			t.fill_style = Color("#c8ccd0")
			t.fill_rect(15, -0.6, 5.4, 6.2)
			for q: Array in [[46, -2, 5], [52, 3, 4], [44, 5, 3], [58, -1, 3], [62, 5, 4]]:
				t.fill_style = Color(0.80, 1.0, 0.88, 0.85)
				t.begin_path()
				t.move_to(q[0], q[1])
				t.line_to(float(q[0]) + float(q[2]), float(q[1]) - 1.6)
				t.line_to(float(q[0]) + float(q[2]) * 0.6, float(q[1]) + 1.8)
				t.fill()), 2.0, true)
	LivePaint.blit(ci, f, CineCast.at(v, p.x, p.y, 1.55))
	ci.draw_set_transform_matrix(v)


# ── Public entry ───────────────────────────────────────────────────

static func draw(st: CineStage, e: Dictionary, now: float) -> void:
	var off: float = maxf(0.0, now - float(e["startedAt"]))
	schedule_audio(e, off)
	var fail: bool = e["tier"] == "failure"
	if fail:
		_highway(st, e, off, now)
	else:
		_landing(st, e, off, now)
	var g := st.hud
	var card: Dictionary = CARDS.get(e["tier"], CARDS["gold"])
	var col: Color = card["color"]
	CineTitles.caption(g, I18n.t("HIGHWAY 17 · 05:41") if fail else I18n.t("LZ BRAVO · ROOFTOP · 05:52"), I18n.t("DAY {day} · OPERATION VACCINE", {day = e.get("day", 0)}), PALE, Color("#c2c4b4"), off - 200.0, 4000.0)
	var cur: Dictionary = {}
	for l: Dictionary in e["script"]:
		if off >= float(l["at"]):
			cur = l
	if not cur.is_empty() and off < CARD_AT:
		var since := off - float(cur["at"])
		var c := Color("#ff9a70") if cur["speaker"] == "Command" else Color("#8aff8a") if cur["speaker"] == "Omega" else Color("#9ad0ff")
		CineTitles.radio_line(g, "◉ " + I18n.t(cur["speaker"]).to_upper(), I18n.t(cur["text"]), c, since, clampf(minf(since / 160.0, (4200.0 - since) / 300.0), 0.0, 1.0))
	if off > CARD_AT:
		var t := off - CARD_AT
		CineTitles.black(g, 0.80 * minf(1.0, t / 1200.0))
		var n: int = int(e.get("survivors", 0))
		CineTitles.card(g, I18n.t(card["title"]), CH / 2.0 - 16.0, 38.0, col, Color(col * 0.62, 1.0), t, [
			[I18n.t(card["sub"]), 14.0, Color("#dcdccc"), 500.0, CH / 2.0 + 30.0],
			[I18n.t("FORT OMEGA · 30 WAVES HELD · {n} SURVIVOR", {n = n}) if n == 1 else I18n.t("FORT OMEGA · 30 WAVES HELD · {n} SURVIVORS", {n = n}), 11.0, Color("#a6a694"), 1300.0, CH / 2.0 + 58.0]], fail)
	CineTitles.letterbox(g, off)
	CineTitles.progress(g, off / float(e["durMs"]), Color(col, 0.75))
	CineTitles.text(g, I18n.t("[SPACE / TAP] to continue"), CW / 2.0, CH - 20.0, 10.0, Color("#8c8c84"), 1.0, "center", 0.0, false)


const PALE := Color("#e6e6d6")
