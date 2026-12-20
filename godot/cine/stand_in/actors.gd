class_name CineActors
## STAND-IN for the cinematics until the siege stage lands its ports:
## the actors the cinematics draw, ported from
##   src/render/actors/people.js  drawSoldierBody (looks, arms, death)
##   src/render/actors/zombies.js drawZombieBody (looks, poses, corpses)
##   src/render/actors/humanoid.js humanLook (every kind, not only recruit)
##   src/render/soldier.js        dSoldier
##   src/render/zombie.js         dZombie
##   src/render/background.js     dContactShadow
## Same names and inputs as the React functions (snake_case), so the
## siege versions in render/ can replace these with a mechanical change.
##
## Bodies are cached frames (SpriteCache) as in React. The arms and the
## weapon, which React draws live, are a second cached frame keyed by
## the quantised hand targets, gun angle and recoil (as People does).

const BOX_STAND := Rect2(-30, -74, 70, 80)
const BOX_ARMS := Rect2(-34, -78, 96, 88)
const BOX_DEAD := Rect2(-78, -26, 100, 36)
const ZBOX := Rect2(-34, -76, 80, 80)
const WALK_FRAMES := 10
const IDLE_FRAMES := 4
const ZFR := {walk = 10, attack = 6, idle = 4}

## Zombie types (src/data/zombies.js ZTP): hp and skin colour.
const ZTP := {
	walker = {hp = 60.0, sc = Color("#698059")},
	runner = {hp = 35.0, sc = Color("#907f52")},
	tank = {hp = 150.0, sc = Color("#466040")},
	brute = {hp = 600.0, sc = Color("#3a4632")},
	spitter = {hp = 80.0, sc = Color("#4d8040")},
}

## Melee weapon per soldier (src/data/weapons.js meleeOf): the cinematic
## soldiers carry the knife.
const WPN_RL := {rifle = 1900.0, shotgun = 2400.0, sniper = 2600.0, pistol = 1300.0}

static var _looks: Dictionary[String, Dictionary] = {}
static var _zlooks: Dictionary[String, Dictionary] = {}
static var walker_pool_offset: int = 0


# ── Human looks (humanLook) ────────────────────────────────────────

const DESERT := ["#9a8460", "#a08a62", "#8a7a58"]
const CIV_TOPS := ["#6a4430", "#3c4e6a", "#5a5a3a", "#6a2e2e", "#2e4a3a", "#7a6a4a", "#4a3a5a", "#8a8070", "#2a2a30", "#9a5a2a", "#506a7a", "#7a3a4a"]
const CIV_PANTS := ["#33415a", "#2a3448", "#4a4232", "#22222a", "#5a5048", "#3a2e24"]


static func look_of(kind: String, seed: int, extra: Dictionary = {}) -> Dictionary:
	var key := "cine|%s|%d|%s" % [kind, seed, JSON.stringify(extra) if not extra.is_empty() else ""]
	var l: Dictionary = _looks.get(key, {})
	if l.is_empty():
		l = human_look(kind, seed, extra)
		l["key"] = key
		_looks[key] = l
	return l


static func human_look(kind: String, seed: int, extra: Dictionary = {}) -> Dictionary:
	if kind == "recruit":
		return Humanoid.human_look(kind, seed, extra)
	var skin := Color(Humanoid.SKINS[seed % Humanoid.SKINS.size()])
	var hair := Color(Humanoid.HAIRS[(seed >> 3) % Humanoid.HAIRS.size()])
	var beard: Variant = hair if ((seed >> 6) & 3) == 1 else null
	var look := {skin = skin, hair = hair, beard = beard, boots = Color("#1d1712"), belt = Color("#221a12")}
	match kind:
		"veteran":
			var shirt := Color(Humanoid.CAMO[(seed >> 2) % Humanoid.CAMO.size()])
			var hv := (seed >> 7) % 4
			look.merge({
				beard = beard if beard != null else hair, shirt = shirt, sleeve = shirt,
				sleeves = "short" if (seed >> 9) & 1 else "long", pants = Paint.shade(shirt, -0.12),
				vest = Color(["#7a6a48", "#5a5a44", "#3a3a32"][(seed >> 5) % 3]), kneePad = Color("#2a2a24"), gloves = Color("#3a3226"),
				torsoDetail = Humanoid.camo(shirt), patch = Color("#c8b040"), eyewear = "shades" if ((seed >> 11) & 3) == 0 else null,
				headgear = Humanoid.boonie(Color("#6a6648")) if hv == 0 else Humanoid.cap(Color("#4a4a36"), Color("#2a2a20")) if hv == 1 \
					else Humanoid.beanie(Color("#3a3a2e")) if hv == 2 else Humanoid.boonie(Color("#5a5a48")),
			}, true)
		"civilian":
			var top := Color(CIV_TOPS[(seed >> 2) % CIV_TOPS.size()])
			var hg := (seed >> 4) % 7
			var style := (seed >> 8) % 5
			var torso := func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
				g.stroke_style = Paint.rgba(0, 0, 0, 0.3)
				g.line_width = 0.8
				var a: Vector2 = P.call(5.0, 2.0)
				var b: Vector2 = P.call(4.0, 20.0)
				g.begin_path()
				g.move_to(a.x, a.y)
				g.line_to(b.x, b.y)
				g.stroke()
				if style == 1:   # collar / tie
					g.fill_style = Color("#d8d8c8")
					var t: Vector2 = P.call(4.0, 20.0)
					g.fill_rect(t.x - 1.0, t.y - 5.0, 2.0, 5.0)
				if style == 2:   # apron
					g.fill_style = Paint.rgba(230, 220, 200, 0.85)
					var a2: Vector2 = P.call(-6.0, 0.0)
					var b2: Vector2 = P.call(8.0, 14.0)
					g.fill_rect(minf(a2.x, b2.x), minf(a2.y, b2.y), absf(b2.x - a2.x), absf(b2.y - a2.y))
				if style == 3:   # hi-vis stripes
					g.stroke_style = Color("#e0d040")
					g.line_width = 1.6
					for u: float in [6.0, 14.0]:
						var a3: Vector2 = P.call(-9.0, u)
						var b3: Vector2 = P.call(10.0, u)
						g.begin_path()
						g.move_to(a3.x, a3.y)
						g.line_to(b3.x, b3.y)
						g.stroke()
				if style == 4:   # scarf knot
					g.fill_style = Paint.shade(top, 0.25)
					var s1: Vector2 = P.call(2.0, 19.0)
					var s2: Vector2 = P.call(9.0, 15.0)
					g.fill_rect(minf(s1.x, s2.x), minf(s1.y, s2.y), 4.0, 4.0)
			var headgear: Callable
			if hg == 0:
				headgear = Humanoid.cap(Color(["#a04020", "#20406a", "#2a2a2a", "#6a6a2a"][(seed >> 13) % 4]), Color("#1a1a1a"))
			elif hg == 1:
				headgear = Humanoid.beanie(Color(["#5a2a2a", "#2a3a5a", "#3a3a3a"][(seed >> 13) % 3]))
			elif hg == 2:
				headgear = Humanoid.hood(Paint.shade(top, -0.15))
			else:
				headgear = Humanoid.hair_cut(hair, "long" if hg == 3 else "bald" if hg == 4 and (seed & 32) else "short")
			look.merge({
				shirt = Color("#d86a1a") if style == 3 else top, sleeves = "short" if (seed >> 6) & 1 else "long",
				pants = Color(CIV_PANTS[(seed >> 9) % CIV_PANTS.size()]), boots = Color(["#2a2018", "#1a1a1a", "#4a3a2a"][(seed >> 12) % 3]),
				vest = Paint.shade(top, -0.3) if style == 0 and (seed & 8) else null, torsoDetail = torso,
				eyewear = "glasses" if ((seed >> 10) & 7) == 0 else null, headgear = headgear,
			}, true)
		"bandit":
			look.merge({
				shirt = Color(["#3a2424", "#2a2a2e", "#3a3226", "#24303a"][(seed >> 2) % 4]), sleeves = "long", pants = Color("#1f1f24"), gloves = Color("#141414"),
				vest = Color("#2a2018") if (seed >> 5) & 1 else null,
				headgear = [Humanoid.beanie(Color("#161616")), Humanoid.hood(Color("#262626")), Humanoid.beanie(Color("#3a1414")), Humanoid.cap(Color("#141414"), Color("#0a0a0a"))][(seed >> 6) % 4],
				face = func(g: VecCanvas, R: float, _e: Dictionary) -> void:
					g.fill_style = Color("#f0e8dc")
					g.begin_path()
					g.ellipse(R * 0.52, -1.6, 1.3, 1.0, 0.0, 0.0, TAU)
					g.fill()
					g.fill_style = Color("#100808")
					g.begin_path()
					g.arc(R * 0.62, -1.5, 0.7, 0.0, TAU)
					g.fill()
					g.fill_style = Color("#7a1818")
					g.begin_path()
					g.move_to(-R * 0.3, 0.6)
					g.line_to(R + 1.6, 0.4)
					g.line_to(R * 0.7, 6.5)
					g.line_to(-R * 0.2, 6.0)
					g.fill(),
				torsoDetail = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
					g.fill_style = Paint.rgba(0, 0, 0, 0.25)
					var a: Vector2 = P.call(1.0, 3.0)
					g.fill_rect(a.x - 1.0, a.y - 16.0, 1.4, 16.0),
			}, true)
		"police":
			look.merge({
				shirt = Color("#1d2a44"), sleeves = "long", pants = Color("#1a1c24"), belt = Color("#0e0e10"), boots = Color("#0e0e10"), patch = Color("#dfb84a"),
				torsoDetail = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
					var b: Vector2 = P.call(4.0, 15.0)
					g.fill_style = Color("#dfb84a")
					g.begin_path()
					g.arc(b.x, b.y, 1.3, 0.0, TAU)
					g.fill(),
				headgear = Humanoid.cap(Color("#121a2a"), Color("#050505"), true),
			}, true)
		"guard":
			var shirt := Color(DESERT[(seed >> 2) % DESERT.size()])
			var hg2: Callable
			if extra.get("officer", false):
				hg2 = Humanoid.cap(Color("#4a4430"), Color("#1a1a14"), true)
			elif (seed >> 9) & 1:
				hg2 = Humanoid.helmet(Color("#7a6a48"), false, ((seed >> 10) & 1) == 1)
			else:
				hg2 = Humanoid.cap(Color("#7a6a48"), Color("#3a3226"))
			look.merge({
				shirt = shirt, sleeve = shirt, sleeves = "long", pants = Paint.shade(shirt, -0.12), vest = Color(["#6a5a3a", "#4a4232", "#5a5040"][(seed >> 5) % 3]),
				kneePad = Color("#3a3226"), gloves = Color("#3a3022"), torsoDetail = Humanoid.camo(shirt), armband = Color("#d8b060"), patch = Color("#d8b060"),
				mask = Color("#8a7a5a") if ((seed >> 7) & 3) == 0 else null, headgear = hg2,
			}, true)
		"swat":
			look.merge({
				shirt = Color("#1a1c22"), sleeves = "long", pants = Color("#16181e"), vest = Color("#0f1014"), gloves = Color("#0c0c0c"),
				kneePad = Color("#0c0c0e"), boots = Color("#0c0c0c"), headgear = Humanoid.helmet(Color("#121418"), false, true),
			}, true)
		_:
			return Humanoid.human_look("recruit", seed, extra)
	return look


static func actor_kind(a: Dictionary) -> String:
	return People.actor_kind(a)


static var _seeds: Dictionary[String, int] = {}


static func look_seed(s: Dictionary) -> int:
	var id: Variant = Js.nz(Js.nz(s.get("lookId"), s.get("origId")), Js.nz(s.get("id"), 0))
	var k := "%s|%s" % [s.get("name", ""), Canvas2D.s(id)]
	if not _seeds.has(k):
		_seeds[k] = Humanoid.hash_of(k)
	return _seeds[k]


# ── Rig helpers ────────────────────────────────────────────────────

static func pose_of(anim: String, frame: int) -> Dictionary:
	return People.pose_of(anim, frame)


static func anim_of(a: Dictionary, now: float, moving: bool) -> Dictionary:
	return People.anim_of(a, now, moving)


static func body_frame(look: Dictionary, anim: String, frame: int) -> SpriteCache.Frame:
	return SpriteCache.frame("h|%s|%s|%d" % [look["key"], anim, frame], BOX_STAND, func(T: VecCanvas) -> void:
		People.paint_body(T, Humanoid.rig(pose_of(anim, frame)), look))


## The rig turned by th around the feet and moved by (dx, dy)
## (rotateGeom).
static func rotate_rig(G: Humanoid.Rig, th: float, dx: float, dy: float) -> Humanoid.Rig:
	var R := func(p: Vector2) -> Vector2: return p.rotated(th) + Vector2(dx, dy)
	var leg := func(L: Humanoid.Leg) -> Humanoid.Leg:
		var l := Humanoid.Leg.new()
		l.knee = R.call(L.knee)
		l.ankle = R.call(L.ankle)
		l.shin = L.shin - th
		return l
	var g := Humanoid.Rig.new()
	g.d = G.d
	g.lean = G.lean
	g.hip = R.call(G.hip)
	g.neck = R.call(G.neck)
	g.shoulder = R.call(G.shoulder)
	g.head_c = R.call(G.head_c)
	g.up = G.up.rotated(th)
	g.head_ang = G.head_ang + th
	g.leg_f = leg.call(G.leg_f)
	g.leg_b = leg.call(G.leg_b)
	return g


static func corpse_frame(look: Dictionary) -> SpriteCache.Frame:
	return SpriteCache.frame("hd|%s" % look["key"], BOX_DEAD, func(T: VecCanvas) -> void:
		var G0 := Humanoid.rig(Humanoid.corpse_pose())
		var aF := Humanoid.fk_arm(G0, 2.75, 0.25)
		var aB := Humanoid.fk_arm(G0, -0.12, 0.15)
		var G := rotate_rig(G0, -PI / 2.0, 0.0, -8.0)
		var R := func(p: Vector2) -> Vector2: return p.rotated(-PI / 2.0) + Vector2(0.0, -8.0)
		Paint.detail(T, func(g: VecCanvas) -> void:
			var c: Vector2 = R.call(Vector2(0, -30))
			g.fill_style = g.radial_gradient(c.x, c.y + 4.0, 1.0, c.x, c.y + 4.0, 22.0) \
				.add_stop(0.0, Paint.rgba(90, 6, 6, 0.75)).add_stop(1.0, Paint.rgba(60, 4, 4, 0.0))
			g.begin_path()
			g.ellipse(c.x, c.y + 5.0, 24.0, 5.0, 0.0, 0.0, TAU)
			g.fill())
		Humanoid.paint_arm(T, G, Humanoid.Arm.of(R.call(aB.elbow), R.call(aB.hand)), look, true)
		People.paint_body(T, G, look)
		Humanoid.paint_arm(T, G, Humanoid.Arm.of(R.call(aF.elbow), R.call(aF.hand)), look, false))


## Knife (and the heavier melee weapons) in a hand pointing along ang.
static func paint_knife(T: VecCanvas, hand: Vector2, ang: float) -> void:
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.translate(hand.x, hand.y)
		g.rotate(ang)
		g.fill_style = Color("#3a1a08")
		g.fill_rect(-4.0, -1.4, 5.0, 2.8)
		g.fill_style = Color("#7a7a82")
		g.fill_rect(1.0, -2.0, 1.2, 4.0)
		g.fill_style = g.linear_gradient(0.0, -1.5, 0.0, 1.5).add_stop(0.0, Color("#e8eaf0")).add_stop(1.0, Color("#8a8c96"))
		g.begin_path()
		g.move_to(2.0, -1.3)
		g.line_to(14.0, -0.4)
		g.line_to(16.0, 0.4)
		g.line_to(2.0, 1.4)
		g.fill())


static func _q(v: Vector2, step: float = 0.5) -> Vector2:
	return Vector2(snappedf(v.x, step), snappedf(v.y, step))


## Frame with both arms (and the weapon): far arm, gun, near arm.
static func _arms_frame(look: Dictionary, anim: String, frame: int, far_t: Vector2, near_t: Vector2, ik: bool, w: String,
		anchor: Vector2, tilt: float, rcl: float, knife: float, mag: Vector4) -> SpriteCache.Frame:
	far_t = _q(far_t)
	near_t = _q(near_t)
	anchor = _q(anchor, 0.25)
	tilt = snappedf(tilt, 0.02)
	rcl = snappedf(rcl, 0.5)
	knife = snappedf(knife, 0.05) if not is_nan(knife) else NAN
	var key := "ca|%s|%s|%d|%s|%s|%d|%s|%s|%.2f|%.1f|%s|%s" % [look["key"], anim, frame, far_t, near_t, int(ik), w, anchor, tilt, rcl, Canvas2D.s(knife), mag]
	return SpriteCache.frame(key, BOX_ARMS, func(T: VecCanvas) -> void:
		var G := Humanoid.rig(pose_of(anim, frame))
		var D := Humanoid.BODY
		var far_arm: Humanoid.Arm
		var near_arm: Humanoid.Arm
		if ik:
			far_arm = Humanoid.ik(G.shoulder + Vector2(-1.5, 0.5), far_t, D["upper"], D["fore"], 1.0)
			near_arm = Humanoid.ik(G.shoulder + Vector2(1.0, 1.0), near_t, D["upper"], D["fore"], 1.0)
		else:
			# FK: targets carry (shoulder angle, elbow bend).
			far_arm = Humanoid.fk_arm(G, far_t.x, far_t.y)
			near_arm = Humanoid.fk_arm(G, near_t.x, near_t.y)
		Humanoid.paint_arm(T, G, far_arm, look, true)
		if w != "":
			T.save()
			T.translate(anchor.x, anchor.y)
			T.rotate(tilt)
			Weapons.draw(T, w, rcl)
			T.restore()
		if mag.w > 0.0:
			# spent magazine tumbling away
			T.save()
			T.translate(mag.x, mag.y)
			T.rotate(mag.z)
			T.fill_style = Color("#252018")
			T.fill_rect(-1.6, -3.5, 3.2, 7.0)
			T.fill_style = Color("#3a3028")
			T.fill_rect(-1.2, -3.0, 2.4, 1.4)
			T.restore()
		Humanoid.paint_arm(T, G, near_arm, look, false)
		if not is_nan(knife):
			paint_knife(T, near_arm.hand, knife), 1.5)


# ── Soldier body (drawSoldierBody) ─────────────────────────────────

## Draws in actor-local space (the caller translated to the feet and
## applied lane scale and facing). Returns {anchor, tilt, rcl} for armed
## soldiers (where the gun sits), else {}.
static func draw_soldier_body(ctx: Canvas2D, s: Dictionary, now: float) -> Dictionary:
	var seed := look_seed(s)
	var extra := {}
	if s.get("jacket") != null:
		extra["jacket"] = s["jacket"] if s["jacket"] is Color else Color(s["jacket"])
	if s.get("colonel", false):
		extra["officer"] = true
	var look := look_of(actor_kind(s), seed, extra)
	var state: String = s.get("state", "idle")
	if state == "dead":
		var dead_at: float = Js.nz(s.get("deadAt"), 0.0)
		var dp := minf(1.0, (now - dead_at) / 480.0) if dead_at != 0.0 else 1.0
		if dp < 1.0:
			var ease := 1.0 - pow(1.0 - dp, 2.5)
			ctx.save()
			ctx.rotate(-ease * PI / 2.0)
			ctx.blit(body_frame(look, "idle", 0))
			ctx.restore()
		else:
			ctx.blit(corpse_frame(look))
		return {}
	var is_walk := state == "walk"
	var is_shoot := state == "shoot"
	var is_rl := state == "reload"
	var is_knife: bool = state == "knife" or s.get("knifeReady", false)
	var since_shot := now - float(Js.nz(s.get("shootAt"), -1e9))
	var aim_k := 1.0 if is_shoot else clampf(1.0 - (since_shot - 1300.0) / 250.0, 0.0, 1.0)
	var a := s.duplicate()
	a["_aim"] = not is_walk and not is_knife and not is_rl and aim_k > 0.5
	var am := anim_of(a, now, is_walk)
	var anim: String = am["anim"]
	var frame: int = am["frame"]
	var pose := pose_of(anim, frame)
	var G := Humanoid.rig(pose)

	if s.get("unarmed", false):
		# Rescuable civilians: wave for help while waiting, swing arms
		# while following.
		var wave := sin(now / 160.0 + float(s.get("walkPhase", 0.0)))
		var swing: float = pose.get("swing", 0.0)
		var near := Vector2(swing * 0.55, -0.45) if is_walk else Vector2(2.75 + wave * 0.25, 0.35)
		var far := Vector2(-swing * 0.55, -0.45) if is_walk else Vector2(2.55 - wave * 0.2, 0.3)
		near = _q(near, 0.05)
		far = _q(far, 0.05)
		# Far arm behind the body, near arm in front: two frames.
		ctx.blit(_arm_only(look, anim, frame, far, true))
		ctx.blit(body_frame(look, anim, frame))
		ctx.blit(_arm_only(look, anim, frame, near, false))
		return {}

	var w: String = s.get("weapon", "rifle")
	var D := Humanoid.BODY
	var is_pistol := Weapons.base_of(w) == "pistol"
	var rcl := maxf(0.0, 1.0 - (now - float(Js.nz(s.get("shootAt"), 0.0))) / 185.0) * 3.0 if is_shoot else 0.0
	var wrl: float = WPN_RL.get(Weapons.base_of(w), 1900.0)
	var rlp := minf(1.0, (now - float(Js.nz(s.get("reloadStart"), 0.0))) / wrl) if is_rl else 0.0
	var rl_tilt := 0.0
	if is_rl:
		rl_tilt = rlp / 0.2 if rlp < 0.2 else (1.0 - rlp) / 0.15 if rlp > 0.85 else 1.0
	var low_ready := 0.62 if is_pistol else 0.36
	var tilt := (1.0 - aim_k) * low_ready + rl_tilt * (0.4 if is_pistol else 0.32)
	if is_shoot:
		tilt -= rcl * (0.09 if is_pistol else 0.02)
	var butt := Weapons.wpt(w, "butt")
	var pivot: Vector2
	if is_pistol:
		var reach := 13.0 - (1.0 - aim_k) * 3.0 - rl_tilt * 4.0
		pivot = Vector2(G.shoulder.x + reach, G.shoulder.y - 2.0 + (1.0 - aim_k) * 5.0 + rl_tilt * 3.0)
	else:
		pivot = Vector2(G.shoulder.x + 1.5 - rl_tilt * 2.0, G.shoulder.y - 2.5 + rl_tilt * 2.0)
	var c := cos(tilt)
	var sn := sin(tilt)
	var to_world := func(p: Vector2) -> Vector2:
		var x := p.x - butt.x - rcl
		var y := p.y - butt.y
		return Vector2(pivot.x + x * c - y * sn, pivot.y + x * sn + y * c)
	var origin: Vector2 = to_world.call(Vector2.ZERO)
	var anchor := origin + Vector2(rcl * c, rcl * sn)
	var far_t: Vector2
	var near_t: Vector2
	var knife_ang := NAN
	if is_knife:
		var kf := maxf(0.0, 1.0 - (now - float(Js.nz(s.get("shootAt"), 0.0))) / 300.0) if state == "knife" else 0.0
		near_t = Vector2(G.shoulder.x + 9.0 + kf * 9.0, G.shoulder.y + 9.0 - kf * 5.0)
		far_t = Vector2(G.shoulder.x + 6.0, G.shoulder.y + 13.0)
		knife_ang = -0.5 + kf * 0.5
	else:
		far_t = to_world.call(Weapons.wpt(w, "grip"))
		var fore := Weapons.wpt(w, "fore")
		if w == "shotgun" and since_shot > 120.0 and since_shot < 520.0:
			fore.x -= sin(((since_shot - 120.0) / 400.0) * PI) * 5.0
		near_t = to_world.call(fore)
		if is_rl and rlp > 0.22 and rlp < 0.82:
			var k := (rlp - 0.22) / 0.6
			var ws: float = Weapons.WSCALE.get(w, 0.5)
			var well: Vector2 = to_world.call(Weapons.wpt(w, "grip") if is_pistol else Vector2(16.0, 12.0) * ws)
			var pouch := Vector2(G.hip.x + 7.0, G.hip.y - 5.0)
			var t := k * 2.0 if k < 0.5 else (1.0 - k) * 2.0
			near_t = well + (pouch - well) * t
	var mag := Vector4.ZERO
	if is_rl and rlp > 0.25 and rlp < 0.55:
		var ws2: float = Weapons.WSCALE.get(w, 0.5)
		var m0: Vector2 = to_world.call(Vector2(16.0, 12.0) * ws2)
		mag = Vector4(m0.x, m0.y + (rlp - 0.25) / 0.3 * 28.0, (rlp - 0.25) * 6.0, 1.0)
	ctx.blit(body_frame(look, anim, frame))
	ctx.blit(_arms_frame(look, anim, frame, far_t, near_t, true, "" if is_knife else w, anchor, tilt, rcl, knife_ang, mag))
	return {anchor = anchor, tilt = tilt, rcl = rcl, G = G}


static func _arm_only(look: Dictionary, anim: String, frame: int, fk: Vector2, back: bool) -> SpriteCache.Frame:
	var key := "cu|%s|%s|%d|%s|%d" % [look["key"], anim, frame, fk, int(back)]
	return SpriteCache.frame(key, BOX_ARMS, func(T: VecCanvas) -> void:
		var G := Humanoid.rig(pose_of(anim, frame))
		Humanoid.paint_arm(T, G, Humanoid.fk_arm(G, fk.x, fk.y), look, back), 1.5)


# ── dSoldier / dZombie / dContactShadow ────────────────────────────

## Soft contact shadow under a character's feet.
static func d_contact_shadow(ctx: Canvas2D, x: float, y: float, sc: float = 1.0, w: float = 16.0) -> void:
	# A retained group per width, placed and scaled.
	var m := ctx.get_transform()
	ctx.translate(x, y)
	ctx.scale(sc, sc * 0.28)
	ctx.group("shadow|%d" % int(w), func(g: Canvas2D) -> void:
		g.fill_style = g.radial_gradient(0.0, 0.0, 0.0, 0.0, 0.0, w) \
			.add_stop(0.0, Canvas2D.rgba(0, 0, 0, 0.55)).add_stop(1.0, Canvas2D.rgba(0, 0, 0, 0))
		g.fill_rect(-w, -w, w * 2.0, w * 2.0))
	ctx.set_transform_matrix(m)


## dSoldier: a soldier on its lane. Returns the muzzle in world space
## (Vector2), or null.
static func d_soldier(ctx: Canvas2D, s: Dictionary, now: float, selected: bool = false) -> Variant:
	var lane := int(s.get("lane", 0))
	var ly := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	var x: float = s.get("x", 0.0)
	var facing: float = s.get("facing", 1.0)
	var state: String = s.get("state", "idle")
	d_contact_shadow(ctx, x, ly + 1.0, sc, 26.0 if state == "dead" else 15.0)
	ctx.save()
	ctx.translate(x, ly)
	ctx.scale(sc * facing, sc)
	var R := draw_soldier_body(ctx, s, now)
	var muzzle: Variant = null
	var w: String = s.get("weapon", "rifle")
	if not R.is_empty():
		var m := Weapons.wpt(w, "muzzle")
		var tilt: float = R["tilt"]
		var rcl: float = R["rcl"]
		var anchor: Vector2 = R["anchor"]
		var c := cos(tilt)
		var sn := sin(tilt)
		var lx := anchor.x + (m.x - rcl) * c - m.y * sn
		var lyy := anchor.y + (m.x - rcl) * sn + m.y * c
		muzzle = Vector2(x + lx * sc * facing, ly + lyy * sc)
		var shoot_at: float = Js.nz(s.get("shootAt"), 0.0)
		if state == "shoot" and now - shoot_at < 90.0:
			# Muzzle flash at the end of the barrel, in weapon space.
			var fa := 1.0 - (now - shoot_at) / 90.0
			var mx := m.x - rcl
			var my := m.y
			var fr := 10.0 if Weapons.base_of(w) == "pistol" else 15.0
			ctx.save()
			ctx.translate(anchor.x, anchor.y)
			ctx.rotate(tilt)
			ctx.global_alpha = fa
			ctx.fill_style = ctx.radial_gradient(mx, my, 0.0, mx, my, fr) \
				.add_stop(0.0, Canvas2D.rgba(255, 230, 80, 1)).add_stop(0.4, Canvas2D.rgba(255, 100, 0, 0.7)).add_stop(1.0, Canvas2D.rgba(255, 50, 0, 0))
			ctx.begin_path()
			ctx.ellipse(mx + fr * 0.35, my, fr, fr * 0.6, 0.0, 0.0, TAU)
			ctx.fill()
			ctx.fill_style = Color("#fff6d0")
			ctx.begin_path()
			ctx.move_to(mx, my - 2.0)
			ctx.line_to(mx + fr * 1.1, my)
			ctx.line_to(mx, my + 2.0)
			ctx.fill()
			for sp in 4:
				var ang := (sp - 1.5) * 0.5 + (fa - 0.5) * 0.3
				ctx.fill_style = C.muz
				ctx.fill_rect(mx + cos(ang) * fr * 0.8, my + sin(ang) * fr * 0.8, 1.5, 1.5)
			ctx.restore()
	ctx.restore()
	if state == "dead":
		return null
	var hp: float = s.get("hp", 100.0)
	var max_hp: float = s.get("maxHp", 100.0)
	if hp < max_hp:
		var bary := ly - roundf(70.0 * sc)
		ctx.fill_style = Color("#1a1a1a")
		ctx.fill_rect(x - 18.0, bary, 36.0, 4.0)
		ctx.fill_style = Color("#44bb44") if hp > 60.0 else C.wrn if hp > 30.0 else C.dng
		ctx.fill_rect(x - 18.0, bary, 36.0 * (hp / max_hp), 4.0)
	return muzzle


## Zombie look per type and variant (zombieLook).
static var _zlook_ids: Dictionary[String, Dictionary] = {}


static func zombie_look(type: String, z: Dictionary) -> Dictionary:
	var idk := "%s|%s|%d" % [type, z.get("id", 0), walker_pool_offset]
	var hit: Dictionary = _zlook_ids.get(idk, {})
	if not hit.is_empty():
		return hit
	hit = _zombie_look(type, z)
	_zlook_ids[idk] = hit
	return hit


static func _zombie_look(type: String, z: Dictionary) -> Dictionary:
	var base: Color = (ZTP.get(type, ZTP["walker"]) as Dictionary)["sc"]
	var id := str(z.get("id", 0))
	var v := 0
	if type == "walker":
		v = (walker_pool_offset + Humanoid.hash_of("w" + id) % 8) % 24
	elif type == "runner":
		v = Humanoid.hash_of("r" + id) % 3
	var key := "%s|%d" % [type, v]
	var l: Dictionary = _zlooks.get(key, {})
	if not l.is_empty():
		return l
	if type == "walker":
		l = _walker_look(v, base)
	elif type == "runner":
		var skin := Paint.mix(base, Color("#c0b080"), 0.15)
		var R: Dictionary = [
			{shirt = "#8a8a7a", pants = "#3a3a44", shorts = true, sleeves = "none", hair = ["#1a1208", "short"]},
			{shirt = "#c83a3a", pants = "#22242a", shorts = true, sleeves = "short", hair = ["#5a3a1a", "long"]},
			{shirt = "#3a4a5a", pants = "#2a2a30", shorts = false, sleeves = "long", hair = ["#141414", "bald"]},
		][v]
		l = {
			skin = skin, shirt = Color(R["shirt"]), sleeves = R["sleeves"], pants = Color(R["pants"]), shorts = R["shorts"], boots = Color("#2a2a2a"), ripPants = false,
			torsoDetail = Zombies.rags({skin = skin, tears = [[4, 12, 3, 4]], ribs = v == 0}), headgear = _hair_for(Color(R["hair"][0]), R["hair"][1]),
			face = Zombies.face(Color("#ffcc22")), pose = {lean = 0.42, head = 0.15},
		}
	elif type == "spitter":
		var skin2 := Paint.mix(base, Color("#7ab060"), 0.2)
		l = {
			skin = skin2, shirt = Color("#3a4a3a"), sleeves = "short", pants = Color("#2a2a22"), boots = Color("#1a1a14"), barefoot = true,
			torsoDetail = Zombies.rags({skin = skin2, tears = [[2, 10, 4, 3]]}), headgear = _hair_for(Color("#1a1a10"), "bald"), face = Zombies.face(Color("#c8ff40")),
			sac = true, pose = {lean = 0.36, head = 0.1},
		}
	elif type == "tank":
		var skin3 := Paint.mix(base, Color("#5a6a4a"), 0.2)
		var rg := Zombies.rags({skin = skin3, tears = [[5, 6, 3, 3], [-5, 12, 3, 4]]})
		l = {
			skin = skin3, shirt = Color("#3a3426"), sleeves = "long", pants = Color("#2e2a20"), boots = Color("#141210"), limbK = 1.35, bulk = 3.0, belly = 4.0, chestOut = 2.0,
			torsoDetail = func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
				rg.call(g, P, G)
				g.stroke_style = Color("#c8b030")
				g.line_width = 1.6
				for u: float in [4.0, 15.0]:
					var a: Vector2 = P.call(-10.0, u)
					var b: Vector2 = P.call(11.0, u)
					g.begin_path()
					g.move_to(a.x, a.y)
					g.line_to(b.x, b.y)
					g.stroke(),
			headgear = _hair_for(Color("#1a1208"), "bald"), face = Zombies.face(Color("#ff7a1c")), skullShape = Vector2(7.2, 7.4),
			pose = {lean = 0.18, head = 0.35},
		}
	else:   # brute (the named mini-boss outfits are not used by the cinematics)
		var skin4 := Paint.mix(base, Color("#4a5a3c"), 0.15)
		l = {
			skin = skin4, shirt = skin4, sleeves = "none", pants = Color("#1e1a14"), boots = Color("#100e0c"), barefoot = true, limbK = 1.55, bulk = 4.0, belly = 3.0, chestOut = 4.0,
			torsoDetail = func(g: VecCanvas, P: Callable, _G: Humanoid.Rig) -> void:
				g.fill_style = Paint.rgba(140, 40, 40, 0.6)
				var m: Vector2 = P.call(4.0, 12.0)
				g.begin_path()
				g.ellipse(m.x, m.y, 4.0, 6.0, 0.3, 0.0, TAU)
				g.fill()
				var b: Vector2 = P.call(1.0, 3.0)
				g.fill_style = Paint.rgba(100, 8, 8, 0.6)
				g.begin_path()
				g.ellipse(b.x, b.y, 5.0, 2.5, 0.0, 0.0, TAU)
				g.fill(),
			headgear = _hair_for(Color("#000000"), "bald"), face = Zombies.face(Color("#ff2a10")), skullShape = Vector2(6.4, 6.8), spikes = true,
			pose = {lean = 0.26, head = 0.45},
		}
	l["key"] = key
	_zlooks[key] = l
	return l


const ARCHETYPES := [
	{shirts = ["#b8b2a0", "#8a8678", "#a89a7a"], pants = ["#3a4a66", "#2a3448"], tears = [[3, 8, 3.5, 2.6], [-3, 15, 2.6, 3]], ribs = true},   # tee
	{shirts = ["#7a2a24", "#2a4a7a", "#4a5a2a"], pants = ["#4a3a28", "#33333a"], stripes = "#20101073"},   # plaid
	{shirts = ["#4a7a6a", "#4a6a8a"], pants = "same", barefoot = true},   # scrubs
	{shirts = ["#24262c", "#3a3a44"], pants = "same", suit = true},   # office
	{shirts = ["#1d2a44"], pants = ["#1a1c24"], hat = "cop", badge = true},   # cop
	{shirts = ["#d86a1a", "#c8b020"], pants = ["#3a3a44", "#4a3e2e"], hat = "construction", hivis = true},   # construction
	{shirts = ["#4b5a3a", "#5a5a42"], pants = "same", hat = "soldier", camo = true},   # soldier
	{shirts = ["#6a5a3a"], pants = ["#4a3e2a"], hat = "fire", hivis = true, coat = true},   # firefighter
	{shirts = ["#d8d4c8"], pants = ["#2a2a2a", "#3a3a44"], apron = true},   # cook
	{shirts = ["#6a6a66", "#3a3a3a", "#5a3a5a"], pants = ["#2c2c34", "#33415a"], hood = true},   # hoodie
]
const HAIR_COLS := ["#2a1c10", "#5a3a1a", "#141414", "#7a6040", "#8a8a80", "#3a2410"]
const ZSKINS := ["#8a8a6a", "#6a7a5a", "#7a8a6a", "#5a6a50", "#8a8270", "#6a7058"]


static func _walker_look(v: int, base: Color) -> Dictionary:
	var A: Dictionary = ARCHETYPES[v % ARCHETYPES.size()]
	var r := Humanoid.hash_of("wv%d" % v)
	var shirts: Array = A["shirts"]
	var shirt := Color(shirts[r % shirts.size()])
	var pants := shirt if A["pants"] is String else Color((A["pants"] as Array)[(r >> 3) % (A["pants"] as Array).size()])
	var style: String = ["short", "long", "bald", "short"][(r >> 5) & 3]
	var tears: Array = A.get("tears", [[[3, 8, 3.5, 2.6], [-3, 15, 2.6, 3]], [[-2, 9, 2.4, 3.2]], [[4, 12, 3, 4], [-4, 5, 2, 2]], [[1, 16, 3.4, 2.4]]][(r >> 8) & 3])
	var tint := (r >> 13) % 6
	var skin := Paint.mix(base, Color(ZSKINS[tint]), 0.35)
	var rags := Zombies.rags({skin = skin, tears = tears, ribs = A.get("ribs", false)})
	var detail := func(g: VecCanvas, P: Callable, G: Humanoid.Rig) -> void:
		if A.has("stripes"):
			g.stroke_style = Color(A["stripes"])
			g.line_width = 1.1
			var u := 3.0
			while u < 22.0:
				_seg(g, P.call(-10.0, u), P.call(10.0, u))
				u += 3.2
			g.stroke_style = Paint.rgba(0, 0, 0, 0.25)
			var vv := -8.0
			while vv < 10.0:
				_seg(g, P.call(vv, 0.0), P.call(vv, 22.0))
				vv += 4.0
		if A.get("suit", false):
			var a: Vector2 = P.call(3.0, 21.0)
			var b: Vector2 = P.call(6.0, 12.0)
			var c: Vector2 = P.call(8.0, 21.0)
			g.fill_style = Color("#d8d4c8")
			g.begin_path()
			g.move_to(a.x, a.y)
			g.line_to(b.x, b.y)
			g.line_to(c.x, c.y)
			g.fill()
			g.stroke_style = Color("#7a1414")
			g.line_width = 1.6
			_seg(g, P.call(5.5, 19.0), P.call(6.5, 9.0))
		rags.call(g, P, G)
		if A.get("hivis", false):
			g.stroke_style = Color("#d8d070") if A.get("coat", false) else Color("#e8e060")
			g.line_width = 1.7
			for u2: float in [6.0, 15.0]:
				_seg(g, P.call(-10.0, u2), P.call(11.0, u2))
		if A.get("apron", false):
			g.fill_style = Paint.rgba(240, 236, 224, 0.9)
			var a2: Vector2 = P.call(-6.0, 0.0)
			var b2: Vector2 = P.call(8.0, 16.0)
			g.fill_rect(minf(a2.x, b2.x), minf(a2.y, b2.y), absf(b2.x - a2.x), absf(b2.y - a2.y))
			g.fill_style = Paint.rgba(120, 10, 10, 0.55)
			var c2: Vector2 = P.call(2.0, 7.0)
			g.begin_path()
			g.ellipse(c2.x, c2.y, 4.0, 3.0, 0.4, 0.0, TAU)
			g.fill()
		if A.get("badge", false):
			var c3: Vector2 = P.call(4.0, 15.0)
			g.fill_style = Color("#dfb84a")
			g.begin_path()
			g.arc(c3.x, c3.y, 1.3, 0.0, TAU)
			g.fill()
		if A.get("camo", false):
			g.fill_style = Paint.rgba(30, 36, 20, 0.35)
			for vu: Vector2 in [Vector2(2, 6), Vector2(-4, 12), Vector2(5, 17)]:
				var c4: Vector2 = P.call(vu.x, vu.y)
				g.begin_path()
				g.ellipse(c4.x, c4.y, 3.0, 1.8, 0.5, 0.0, TAU)
				g.fill()
	var hat: Variant = null
	match A.get("hat", ""):
		"cop": hat = Humanoid.cap(Color("#121a2a"), Color("#050505"), true)
		"construction": hat = Humanoid.helmet(Color("#d8b020"))
		"soldier": hat = Humanoid.helmet(Color("#3a4628"))
		"fire": hat = Humanoid.helmet(Color("#a0281a"))
	var headgear: Callable
	if hat != null:
		headgear = hat
	elif A.get("hood", false):
		headgear = Humanoid.beanie(Paint.mix(shirt, Color.BLACK, 0.2))
	else:
		headgear = _hair_for(Color(HAIR_COLS[(r >> 10) % HAIR_COLS.size()]), style)
	var long: bool = A.get("suit", false) or A.get("coat", false) or A.get("badge", false) or A.get("hood", false)
	return {
		skin = skin, shirt = shirt, sleeves = "long" if long else "short", pants = pants, boots = Color("#2a2018"), barefoot = A.get("barefoot", false),
		ripPants = true, torsoDetail = detail, headgear = headgear, face = Zombies.face(),
		pose = {lean = 0.22, head = 0.28, reach = v % 2 == 0},
	}


static func _seg(g: VecCanvas, a: Vector2, b: Vector2) -> void:
	g.begin_path()
	g.move_to(a.x, a.y)
	g.line_to(b.x, b.y)
	g.stroke()


## Zombie hair (hairFor).
static func _hair_for(col: Color, style: String) -> Callable:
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
		var c := cos(a)
		var s := sin(a)
		var L := func(x: float, y: float) -> Vector2: return Vector2(hx + x * c - y * s, hy + x * s + y * c)
		var q := func(p1: Vector2, p2: Vector2) -> Vector4: return Vector4(p1.x, p1.y, p2.x, p2.y)
		var pts: Array
		if style == "long":
			pts = [L.call(-R - 1.0, 6.0), q.call(L.call(-R - 1.6, -R - 0.8), L.call(0.0, -R - 1.6)), L.call(R * 0.7, -R * 0.75), L.call(R * 0.2, -R * 0.4),
				L.call(-R * 0.2, -R * 0.6), L.call(-R * 0.5, 3.0), L.call(-R + 0.6, 8.0)]
		else:
			pts = [L.call(-R - 0.5, 0.0), q.call(L.call(-R - 0.8, -R - 0.6), L.call(0.5, -R - 1.4)), L.call(R * 0.45, -R * 0.85), L.call(R * 0.1, -R * 0.55),
				L.call(-R * 0.3, -R * 0.75), L.call(-R * 0.6, -0.5)]
		Paint.shape(T, pts, col)


## Pose and arms of a zombie animation frame (poseFor).
static func _zpose(type: String, look: Dictionary, anim: String, f: int) -> Dictionary:
	var n: int = ZFR.get(anim, 1)
	var p := float(f) / n
	var w := p * TAU
	var P: Dictionary = look["pose"]
	var lean: float = P["lean"]
	var head: float = P["head"]
	var pose: Dictionary
	var open := 0.35
	if anim == "walk":
		if type == "runner":
			pose = Humanoid.walk_pose(p, {stride = 0.8, knee = 1.3, lean = lean, head = head})
		else:
			pose = Humanoid.walk_pose(p, {stride = 0.35 if type == "brute" or type == "tank" else 0.42, knee = 0.7, lean = lean, head = head})
			var lb: Vector2 = pose["legB"]
			pose["legB"] = Vector2(lb.x, lb.y * 0.4)   # dragging back leg
	elif anim == "attack":
		pose = Humanoid.stand_pose(p, {lean = lean + 0.12 + sin(w) * 0.05, head = head - 0.2, legF = Vector2(0.4, 0.5), legB = Vector2(-0.32, 0.15)})
		open = 0.9
	else:
		pose = Humanoid.stand_pose(p, {lean = lean + 0.05, head = head + 0.15, legF = Vector2(0.12, 0.15), legB = Vector2(-0.1, 0.1)})
		open = 0.2
	var G := Humanoid.rig(pose)
	var swing: float = pose.get("swing", 0.0)
	var arm_f: Humanoid.Arm
	var arm_b: Humanoid.Arm
	if anim == "attack":
		arm_f = Humanoid.fk_arm(G, 1.75 + sin(w) * 0.35, -0.35)
		arm_b = Humanoid.fk_arm(G, 1.55 + sin(w + PI) * 0.35, -0.25)
	elif anim == "walk" and type == "runner":
		arm_f = Humanoid.fk_arm(G, swing * -0.9 + 0.2, -1.4)
		arm_b = Humanoid.fk_arm(G, swing * 0.9 + 0.2, -1.4)
	elif anim == "walk":
		arm_f = Humanoid.fk_arm(G, 1.3 + sin(w) * 0.12, -0.25)
		arm_b = Humanoid.fk_arm(G, 1.1 + sin(w + 1.0) * 0.12, -0.2) if P.get("reach", false) else Humanoid.fk_arm(G, 0.15 - swing * 0.25, 0.25)
	else:
		arm_f = Humanoid.fk_arm(G, 0.45 + sin(w) * 0.06, 0.15)
		arm_b = Humanoid.fk_arm(G, 0.3, 0.25)
	return {G = G, armF = arm_f, armB = arm_b, open = open, w = w}


static func _paint_zombie(T: VecCanvas, look: Dictionary, Z: Dictionary) -> void:
	var G: Humanoid.Rig = Z["G"]
	var w: float = Z["w"]
	Humanoid.paint_arm(T, G, Z["armB"], look, true, true)
	Humanoid.paint_leg(T, G, G.leg_b, look, true)
	Humanoid.paint_torso(T, G, look)
	if look.get("spikes", false):
		# bone spurs along the back
		for i in 4:
			var u := 8.0 + i * 3.6
			var fw := Vector2(-G.up.y, G.up.x)
			var b := G.hip - fw * 8.0 + G.up * u
			var tip := b - fw * 5.0 + G.up * 2.0
			Paint.shape(T, [b + G.up * 1.5, tip, b - G.up * 1.5], Color("#d8ccae"))
	Humanoid.paint_leg(T, G, G.leg_f, look, false)
	Humanoid.paint_head(T, G, look, {open = Z["open"]})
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
			g.fill())
	Humanoid.paint_arm(T, G, Z["armF"], look, false, true)


static func _zres(type: String) -> float:
	return 1.9 if type == "brute" else 1.6 if type == "tank" else 1.3


static func zombie_frame(type: String, look: Dictionary, anim: String, f: int) -> SpriteCache.Frame:
	return SpriteCache.frame("z|%s|%s|%d" % [look["key"], anim, f], ZBOX, func(T: VecCanvas) -> void:
		_paint_zombie(T, look, _zpose(type, look, anim, f)), _zres(type))


static func zombie_corpse(type: String, look: Dictionary) -> SpriteCache.Frame:
	return SpriteCache.frame("zd|%s" % look["key"], BOX_DEAD, func(T: VecCanvas) -> void:
		var G0 := Humanoid.rig(Humanoid.corpse_pose())
		var aF := Humanoid.fk_arm(G0, 2.6, 0.3)
		var aB := Humanoid.fk_arm(G0, -0.15, 0.2)
		var G := rotate_rig(G0, -PI / 2.0, 0.0, -8.0)
		var R := func(p: Vector2) -> Vector2: return p.rotated(-PI / 2.0) + Vector2(0.0, -8.0)
		Paint.detail(T, func(g: VecCanvas) -> void:
			var ctr: Vector2 = R.call(Vector2(0, -30))
			g.fill_style = g.radial_gradient(ctr.x, ctr.y + 5.0, 1.0, ctr.x, ctr.y + 5.0, 24.0) \
				.add_stop(0.0, Paint.rgba(70, 6, 4, 0.8)).add_stop(1.0, Paint.rgba(50, 4, 4, 0.0))
			g.begin_path()
			g.ellipse(ctr.x, ctr.y + 5.0, 26.0, 5.5, 0.0, 0.0, TAU)
			g.fill())
		_paint_zombie(T, look, {G = G, armF = Humanoid.Arm.of(R.call(aF.elbow), R.call(aF.hand)),
			armB = Humanoid.Arm.of(R.call(aB.elbow), R.call(aB.hand)), open = 0.7, w = 0.0}), 1.9 if type == "brute" else 1.3)


## drawZombieBody: zombie-local space (the caller translated to the
## feet and applied lane scale, type scale and facing).
static func draw_zombie_body(ctx: Canvas2D, z: Dictionary, now: float) -> void:
	var type: String = z.get("type", "walker")
	var look := zombie_look(type, z)
	var state: String = z.get("state", "walk")
	if state == "dead":
		var dp := minf(1.0, (now - float(Js.nz(z.get("deadAt"), 0.0))) / 480.0)
		if dp < 1.0:
			var ease := 1.0 - pow(1.0 - dp, 2.5)
			ctx.save()
			ctx.rotate(-ease * PI / 2.0)
			ctx.blit(zombie_frame(type, look, "idle", 0))
			ctx.restore()
		else:
			ctx.blit(zombie_corpse(type, look))
		return
	var anim := "attack" if state == "attack" else "walk" if state == "walk" else "idle"
	var speed := 260.0 if anim == "attack" else 230.0 if type == "runner" else 420.0 if anim == "walk" else 900.0
	var p := fposmod((now / speed + float(z.get("walkPhase", 0.0))) / TAU, 1.0)
	var n: int = ZFR[anim]
	ctx.blit(zombie_frame(type, look, anim, int(p * n) % n))


## dZombie: a zombie on its lane.
static func d_zombie(ctx: Canvas2D, z: Dictionary, now: float) -> void:
	var lane := int(z.get("lane", 0))
	var ly := World.lane_y(lane)
	var sc := World.lane_sc(lane)
	var type: String = z.get("type", "walker")
	var boss: bool = z.get("boss", false)
	var bulk := 1.95 if boss else 1.7 if type == "brute" else 1.35 if type == "tank" else 1.0
	var x: float = z.get("x", 0.0)
	var state: String = z.get("state", "walk")
	d_contact_shadow(ctx, x, ly + 1.0, sc * bulk, 26.0 if state == "dead" else 15.0)
	var m := ctx.get_transform()
	ctx.translate(x, ly)
	ctx.scale(sc * bulk * float(z.get("facing", -1.0)), sc * bulk)
	draw_zombie_body(ctx, z, now)
	ctx.set_transform_matrix(m)
	if state == "dead":
		return
	var hp: float = z.get("hp", 1.0)
	var max_hp: float = z.get("maxHp", hp)
	if hp < max_hp and not boss:
		var mul := 1.7 if type == "brute" else 1.35 if type == "tank" else 1.0
		var bary := ly - roundf(70.0 * sc * mul)
		var w := 60.0 if type == "brute" else 36.0
		ctx.fill_style = Color("#1a1a1a")
		ctx.fill_rect(x - w / 2.0, bary, w, 4.0)
		ctx.fill_style = Color("#cc4400") if type == "brute" else C.dng
		ctx.fill_rect(x - w / 2.0, bary, w * (hp / max_hp), 4.0)


## Feet-anchored draw of an actor at any position and scale (dSpriteAt
## in intro.js / defeat.js). fn: d_soldier or d_zombie. Returns the
## soldier's muzzle on screen (Vector2) or null.
static func sprite_at(fn: Callable, ctx: Canvas2D, entity: Dictionary, screen_x: float, foot_y: float, sc: float, now: float) -> Variant:
	var m0 := ctx.get_transform()
	ctx.translate(screen_x, foot_y - World.GY * sc)
	ctx.scale(sc, sc)
	# The cinematics build their actors every frame: reuse the record
	# unless it is a constant.
	var e := entity.duplicate() if entity.is_read_only() else entity
	e["x"] = 0.0
	e["lane"] = 0
	var m: Variant = fn.call(ctx, e, now)
	ctx.set_transform_matrix(m0)
	if m is Vector2:
		var mv: Vector2 = m
		return Vector2(screen_x + mv.x * sc, foot_y - World.GY * sc + mv.y * sc)
	return null
