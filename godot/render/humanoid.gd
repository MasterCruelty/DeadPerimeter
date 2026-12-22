class_name Humanoid
## Humanoid rig (port of src/render/actors/humanoid.js): forward
## kinematics for legs / torso / head, two-bone IK for arms, the part
## painters shared by soldiers, survivors and zombies, the looks and the
## poses. Actor-local space: feet at the origin, facing +x, y down.
##
## Every look of the React table: recruit, veteran, civilian, bandit,
## police, guard (the Compact), swat, knifeman, gunman.

## Body dimensions (logical px at lane scale 1).
const BODY := {
	thigh = 12.0, shin = 12.0, torso = 19.0, neck = 3.6, headR = 6.6,
	upper = 10.5, fore = 10.0, hipW = 5.5, chest = 9.0,
}


class Leg:
	extends RefCounted
	var knee: Vector2
	var ankle: Vector2
	var shin: float
	## Foot angle (as shin: 0 = flat on the ground); INF = follow the shin.
	var foot: float = INF


class Arm:
	extends RefCounted
	var elbow: Vector2
	var hand: Vector2

	static func of(e: Vector2, h: Vector2) -> Arm:
		var a := Arm.new()
		a.elbow = e
		a.hand = h
		return a


## Joint positions of a pose (rigGeom in the React code).
class Rig:
	extends RefCounted
	var hip: Vector2
	var lean: float
	var up: Vector2
	var neck: Vector2
	var shoulder: Vector2
	var head_c: Vector2
	var head_ang: float
	var leg_f: Leg
	var leg_b: Leg
	var d: Dictionary


static func _down(t: float) -> Vector2:
	return Vector2(sin(t), cos(t))


## pose = {lean, head, legF: Vector2(thigh, knee), legB, drop, hx, swing}
static func rig(pose: Dictionary, D: Dictionary = BODY) -> Rig:
	var lf: Vector2 = pose["legF"]
	var lb: Vector2 = pose["legB"]
	var thigh: float = D["thigh"]
	var shin: float = D["shin"]
	var vert := func(t: float, k: float) -> float: return thigh * cos(t) + shin * cos(t - k)
	var hip_y := -maxf(vert.call(lf.x, lf.y), vert.call(lb.x, lb.y)) + float(pose.get("drop", 0.0))
	var G := Rig.new()
	G.d = D
	G.hip = Vector2(float(pose.get("hx", 0.0)), hip_y)
	var leg := func(t: float, k: float) -> Leg:
		var l := Leg.new()
		l.knee = G.hip + _down(t) * thigh
		l.ankle = l.knee + _down(t - k) * shin
		l.shin = t - k
		# A foot near the ground lies on it: heel first when it lands, on
		# the toes when it leaves; a lifted foot hangs from the shin.
		var lift := clampf((float(pose.get("drop", 0.0)) - l.ankle.y) / 6.0, 0.0, 1.0)
		var planted := l.shin * (0.4 if l.shin > 0.0 else 0.22)
		l.foot = lerpf(planted, l.shin * 0.9 - 0.15, lift) + float(pose.get("toe", 0.0)) * lift
		return l
	G.leg_f = leg.call(lf.x, lf.y)
	G.leg_b = leg.call(lb.x, lb.y)
	G.lean = float(pose.get("lean", 0.0))
	G.up = Vector2(sin(G.lean), -cos(G.lean))
	G.neck = G.hip + G.up * float(D["torso"])
	G.shoulder = Vector2(G.neck.x - G.up.x * 3.0 - 1.0, G.neck.y - G.up.y * 3.0)
	G.head_ang = G.lean + float(pose.get("head", 0.0))
	var reach: float = D["neck"] + D["headR"]
	G.head_c = Vector2(G.neck.x + sin(G.head_ang) * reach, G.neck.y - cos(G.head_ang) * reach)
	return G


## Two-bone IK: elbow position so the hand reaches t. bend = +1 bends
## the elbow downward / backward (natural for arms in side view).
static func ik(s: Vector2, t: Vector2, l1: float, l2: float, bend: float = 1.0) -> Arm:
	var dv := t - s
	var d := dv.length()
	var mx := l1 + l2 - 0.01
	if d > mx:
		dv *= mx / d
		d = mx
	d = maxf(d, 0.0001)
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var ang := atan2(dv.y, dv.x) + a * bend
	return Arm.of(s + Vector2(cos(ang), sin(ang)) * l1, s + dv)


## FK arm: shoulder angle (0 = hanging, + forward/up) and elbow bend.
static func fk_arm(G: Rig, sh: float, el: float) -> Arm:
	var e := G.shoulder + _down(sh) * float(G.d["upper"])
	return Arm.of(e, e + _down(sh + el) * float(G.d["fore"]))


static func _q(c: Vector2, p: Vector2) -> Vector4:
	return Vector4(c.x, c.y, p.x, p.y)


static func _c(look: Dictionary, key: String) -> Color:
	return look[key]


# ── Part painters ──────────────────────────────────────────────────

static func paint_leg(T: VecCanvas, G: Rig, L: Leg, look: Dictionary, back: bool) -> void:
	var pants := Paint.shade(_c(look, "pants"), -0.22) if back else _c(look, "pants")
	var k: float = look.get("limbK", 1.0)
	var skin := Paint.shade(_c(look, "skin"), -0.2) if back else _c(look, "skin")
	var bare: bool = look.get("shorts", false)
	T.z = 1.0 if back else 5.0
	var hip := G.hip + Vector2(-0.8 if back else 0.8, 0.0)
	var th := (L.knee - hip).normalized()
	var sh := (L.ankle - L.knee).normalized()
	# Forward side of each bone: the thigh bulges in front, the calf behind.
	var tf := Vector2(th.y, -th.x)
	var sf := Vector2(sh.y, -sh.x)
	var mid := hip.lerp(L.knee, 0.45) + tf * 0.5 * k
	var calf := L.knee.lerp(L.ankle, 0.36) - sf * 0.8 * k
	var boots: bool = not look.get("barefoot", false)
	var thigh: Array[Vector3] = [Vector3(hip.x, hip.y, 4.5 * k), Vector3(mid.x, mid.y, 4.2 * k), Vector3(L.knee.x, L.knee.y, 3.1 * k)]
	var shin: Array[Vector3] = [Vector3(L.knee.x, L.knee.y, 3.0 * k), Vector3(calf.x, calf.y, 3.05 * k), Vector3(L.ankle.x, L.ankle.y, 2.2 * k)]
	if not boots:
		_foot(T, L, look, back, skin)
	Paint.contour(T, thigh)
	Paint.contour(T, shin)
	for i in 2:
		Paint.limb(T, shin[i].x, shin[i].y, shin[i].z, shin[i + 1].x, shin[i + 1].y, shin[i + 1].z, skin if bare else pants, false)
	if bare:
		# Shorts end above the knee with a loose hem.
		var hem := hip.lerp(L.knee, 0.8)
		Paint.limb(T, mid.x, mid.y, 3.6 * k, L.knee.x, L.knee.y, 3.0 * k, skin, false)
		Paint.limb(T, hip.x, hip.y, 4.5 * k, hem.x, hem.y, 4.1 * k, pants, false)
	else:
		for i in 2:
			Paint.limb(T, thigh[i].x, thigh[i].y, thigh[i].z, thigh[i + 1].x, thigh[i + 1].y, thigh[i + 1].z, pants, false)
		Paint.folds(T, hip.lerp(L.knee, 0.34), th, 3.6 * k, pants, 2, 2.0)
		Paint.folds(T, L.knee - th * 0.6 - tf * 0.8, th, 2.8 * k, pants, 2, 1.5)
		Paint.folds(T, L.knee.lerp(L.ankle, 0.66), sh, 2.5 * k, pants, 2, 1.4)
	if look.get("ripPants", false):
		_torn_trousers(T, L, look, skin, sh, sf, k, back)
	if look.get("kneePad") != null and not back:
		var kp := _c(look, "kneePad")
		var c := L.knee + (tf + sf).normalized() * 1.3 * k
		Paint.plate(T, [c - th * 2.7 - tf * 1.2, _q(c - th * 2.9 + tf * 1.6, c + tf * 1.9), _q(c + sh * 2.9 + sf * 1.6, c + sh * 2.7 - sf * 1.2)], kp, 3.4)
		Paint.line(T, [c - tf * 2.6 - th * 0.4, c - tf * 5.0 - th * 0.2] as Array[Vector2], Color(Paint.shade(kp, -0.4), 0.9), 0.8)
	if look.get("holster", false) and not back:
		# Drop-leg holster with its two straps.
		var hc := hip.lerp(L.knee, 0.52) + tf * 0.4
		for o: float in [-1.6, 1.4]:
			var sc := hc + th * o
			Paint.line(T, [sc - tf * 4.0, sc + tf * 4.2] as Array[Vector2], Color("#1a1812"), 0.9)
		Paint.plate(T, [hc - th * 2.8 - tf * 1.6, hc - th * 2.8 + tf * 1.6, hc + th * 3.0 + tf * 1.1, hc + th * 3.0 - tf * 1.2], Color("#26231c"), 5.0)
		Paint.line(T, [hc - th * 2.8 - tf * 0.4, hc - th * 4.6 - tf * 1.0] as Array[Vector2], Color("#101010"), 1.6)
	T.z = 1.5 if back else 5.5
	if boots:
		_foot(T, L, look, back, skin)
	if boots and not bare and not look.get("ripPants", false):
		# Trouser leg bloused over the boot top.
		var bt := L.knee.lerp(L.ankle, 0.56)
		Paint.limb(T, bt.x - sh.x, bt.y - sh.y, 2.75 * k, bt.x + sh.x * 0.6, bt.y + sh.y * 0.6, 2.6 * k, pants, false)
		Paint.line(T, [bt + sh * 2.6 - sf * 2.3 * k, bt + sh * 3.0 + sf * 2.3 * k] as Array[Vector2], Paint.INNER, 0.7)
	T.z = 0.0


## Boot or bare foot, set on the leg's foot angle.
static func _foot(T: VecCanvas, L: Leg, look: Dictionary, back: bool, skin: Color) -> void:
	var fa := L.shin if L.foot == INF else L.foot
	var lk: float = look.get("limbK", 1.0)
	var k := 0.5 + 0.5 * lk
	var f := Vector2(cos(fa), -sin(fa)) * k
	var a := L.ankle
	var n := Vector2(-f.y, f.x)   # sole normal (down)
	if look.get("barefoot", false):
		Paint.shape(T, [a - f * 2.6 - n * 0.6, a - n * 2.2 - f * 1.4, a - n * 2.0 + f * 1.4, _q(a + f * 4.0 - n * 0.6, a + f * 7.2 + n * 0.7),
			a + f * 7.2 + n * 1.9, a + f * 2.0 + n * 1.5, a - f * 2.6 + n * 1.9], Paint.shade(skin, -0.12))
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.stroke_style = Paint.INNER
			g.line_width = 0.45
			for i in 3:
				var t := a + f * (5.4 + i * 0.7) + n * (0.3 + i * 0.25)
				_seg(g, t, t + f * 1.0 + n * 0.9))
		return
	var boot := Paint.shade(_c(look, "boots"), -0.25) if back else _c(look, "boots")
	var sh := Vector2(sin(L.shin), cos(L.shin))
	var sf := Vector2(sh.y, -sh.x)
	var top := a - sh * 5.2
	# Shaft, heel, instep and toe cap in one outline.
	sf *= lk
	Paint.shape(T, [top - sf * 2.6, top + sf * 2.7, _q(a + sf * 2.4 - sh * 1.0, a + f * 3.4 - n * 1.3),
		_q(a + f * 7.4 - n * 1.5, a + f * 7.5 + n * 0.9), a + f * 7.3 + n * 1.5, a - f * 2.9 + n * 1.5, _q(a - f * 3.4 - n * 1.0, a - sf * 2.4 - sh * 1.6)], boot)
	Paint.detail(T, func(g: VecCanvas) -> void:
		# Rubber sole with a heel step.
		g.fill_style = Paint.shade(boot, -0.55)
		g.begin_path()
		for q: Vector2 in [a - f * 3.1 + n * 0.8, a + f * 7.6 + n * 0.9, a + f * 7.2 + n * 2.0, a + f * 0.6 + n * 2.0, a + f * 0.2 + n * 1.6, a - f * 0.4 + n * 2.0, a - f * 3.0 + n * 2.0]:
			g.line_to(q.x, q.y)
		g.fill()
		g.stroke_style = Color(Paint.shade(boot, 0.35), 0.7)
		g.line_width = 0.4
		_seg(g, a - f * 2.8 + n * 0.7, a + f * 7.2 + n * 0.8)
		# Laces and a scuffed toe cap.
		for i in 3:
			var t := a - sh * (3.2 - i * 1.5) + sf * 2.1 + f * (0.9 if i == 2 else 0.0)
			_seg(g, t, t - sf * 1.5 + sh * 0.4)
		g.fill_style = Color(Paint.shade(boot, 0.35), 0.35)
		g.begin_path()
		g.ellipse(a.x + f.x * 5.8 - n.x * 0.5, a.y + f.y * 5.8 - n.y * 0.5, 1.6, 0.6, -fa, 0.0, TAU)
		g.fill())


## Trousers of the dead: a hole at the knee, a shredded hem that swings
## with the step, the shin showing through.
static func _torn_trousers(T: VecCanvas, L: Leg, look: Dictionary, skin: Color, sh: Vector2, sf: Vector2, k: float, back: bool) -> void:
	var pants := Paint.shade(_c(look, "pants"), -0.22) if back else _c(look, "pants")
	Paint.detail(T, func(g: VecCanvas) -> void:
		if not back:
			var c := L.knee + sf * 0.8
			g.fill_style = Paint.shade(skin, -0.15)
			g.begin_path()
			for q: Vector2 in [c - sh * 2.6 + sf * 1.0, c - sh * 1.0 + sf * 1.9, c + sh * 1.4 + sf * 1.7, c + sh * 2.8, c + sh * 1.2 - sf * 1.4, c - sh * 1.2 - sf * 0.9]:
				g.line_to(q.x, q.y)
			g.fill()
			g.stroke_style = Paint.rgba(74, 10, 8, 0.75)
			g.line_width = 0.7
			_seg(g, c - sh * 1.2 + sf * 0.9, c + sh * 0.9 + sf * 0.2)
			_seg(g, c - sh * 0.2 + sf * 1.4, c + sh * 1.8 + sf * 0.8)
			g.stroke_style = Color(Paint.shade(pants, 0.35), 0.7)
			g.line_width = 0.4
			_seg(g, c - sh * 2.4 - sf * 0.6, c - sh * 0.4 + sf * 1.6)
		# Bare shin under the shredded hem.
		var h := L.knee.lerp(L.ankle, 0.5)
		if not look.get("barefoot", false):
			h = L.knee.lerp(L.ankle, 0.36)
		g.fill_style = skin
		g.begin_path()
		var low := L.ankle if look.get("barefoot", false) else L.ankle - sh * 4.6
		for q: Vector2 in [h - sf * 2.3 * k, h + sf * 2.3 * k, low + sf * 1.9 * k, low - sf * 1.9 * k]:
			g.line_to(q.x, q.y)
		g.fill()
		g.fill_style = Paint.shade(pants, -0.12)
		g.begin_path()
		var w := 2.9 * k
		var pts: Array[Vector2] = [h - sf * w - sh * 1.2, h + sf * w - sh * 1.2, h + sf * w + sh * 2.0, h + sf * 1.4 + sh * 0.4, h + sf * 0.5 + sh * 3.4, h - sf * 0.6 + sh * 0.6, h - sf * 1.6 + sh * 4.2, h - sf * w * 0.9 + sh * 0.8]
		for q in pts:
			g.line_to(q.x, q.y)
		g.fill())


## Point in torso space (v = forward, u = up along the spine).
static func torso_point(G: Rig, v: float, u: float) -> Vector2:
	var fw := Vector2(-G.up.y, G.up.x)
	return G.hip + fw * v + G.up * u


static func torso_pts(G: Rig, look: Dictionary) -> Array:
	var belly: float = look.get("belly", 0.0)
	var chest: float = look.get("chestOut", 0.0)
	var bulk: float = look.get("bulk", 0.0)
	var hunch: float = look.get("hunch", 0.0)
	var P := func(v: float, u: float) -> Vector2: return torso_point(G, v, u)
	return [
		P.call(-5.2 - bulk * 0.7, 0.4), P.call(5.0 + belly * 0.5 + bulk * 0.3, 0.4),
		_q(P.call(6.8 + belly * 1.2 + bulk * 0.3, 4.5), P.call(6.6 + belly + chest * 0.6 + bulk * 0.3, 9.5)),
		_q(P.call(7.8 + chest * 1.2 + bulk * 0.4, 13.0), P.call(7.0 + chest + bulk * 0.4, 16.5)),
		_q(P.call(5.6 + bulk * 0.5 + chest * 0.5, 20.6), P.call(2.4, 21.6)), P.call(-1.6, 22.2 + hunch * 0.4),
		_q(P.call(-6.6 - bulk - hunch, 21.8 + hunch * 0.5), P.call(-7.8 - bulk - hunch, 16.0)),
		_q(P.call(-8.2 - bulk - hunch * 0.4, 9.5), P.call(-6.0 - bulk * 0.8, 5.0)),
	]


## Pack on the back, behind the torso: "assault", "radio", "roll", "bag".
static func _paint_pack(T: VecCanvas, G: Rig, look: Dictionary) -> void:
	var P := func(v: float, u: float) -> Vector2: return torso_point(G, v, u)
	var col: Color = look.get("packCol", Color("#3c3a2a"))
	T.z = 1.0
	match str(look["pack"]):
		"radio":
			Paint.line(T, [P.call(-10.5, 17.0), P.call(-12.0, 27.0), P.call(-15.5, 37.0)] as Array[Vector2], Paint.OUTLINE, 1.1)
			Paint.line(T, [P.call(-10.5, 17.0), P.call(-12.0, 27.0), P.call(-15.5, 37.0)] as Array[Vector2], Color("#4a4e4a"), 0.45)
			Paint.shape(T, [P.call(-6.0, 5.0), P.call(-6.0, 18.5), P.call(-12.4, 18.0), P.call(-12.6, 5.6)], Color("#3a3f36"))
			Paint.plate(T, [P.call(-7.2, 13.6), P.call(-7.2, 17.2), P.call(-11.6, 17.0), P.call(-11.6, 13.6)], Color("#22251f"), 5.0)
			Paint.detail(T, func(g: VecCanvas) -> void:
				g.fill_style = Color("#c8a040")
				for v: float in [-8.4, -10.0]:
					var c: Vector2 = P.call(v, 15.4)
					g.begin_path()
					g.arc(c.x, c.y, 0.55, 0.0, TAU)
					g.fill())
		"roll":
			var a: Vector2 = P.call(-8.6, 5.6)
			Paint.shape(T, [P.call(-6.0, 8.0), P.call(-6.0, 18.6), _q(P.call(-12.4, 19.0), P.call(-12.0, 12.0)), P.call(-11.0, 7.6)], col)
			Paint.blob(T, a.x, a.y, 3.2, 3.2, 0.0, Paint.mix(col, Color("#6a6450"), 0.5))
			Paint.detail(T, func(g: VecCanvas) -> void:
				g.stroke_style = Paint.INNER
				g.line_width = 0.5
				g.begin_path()
				g.arc(a.x, a.y, 1.8, 0.0, TAU)
				g.stroke()
				g.begin_path()
				g.arc(a.x, a.y, 0.7, 0.0, TAU)
				g.stroke())
		"bag":
			Paint.shape(T, [P.call(-4.0, 2.0), P.call(-5.0, 8.5), P.call(-10.4, 8.0), _q(P.call(-12.0, 2.0), P.call(-9.0, -0.6)), P.call(-5.0, -0.4)], col)
			Paint.line(T, [P.call(-5.2, 5.6), P.call(-10.8, 5.0)] as Array[Vector2], Paint.INNER, 0.6)
		_:
			Paint.shape(T, [P.call(-6.0, 4.0), P.call(-6.0, 19.6), _q(P.call(-10.0, 20.8), P.call(-12.2, 17.0)), _q(P.call(-13.6, 10.0), P.call(-12.0, 4.4))], col)
			Paint.plate(T, [P.call(-9.4, 5.4), P.call(-9.4, 11.4), P.call(-13.0, 11.0), P.call(-13.0, 5.8)], Paint.shade(col, -0.08), 5.5)
			Paint.line(T, [P.call(-7.0, 14.4), P.call(-12.6, 13.8)] as Array[Vector2], Paint.INNER, 0.7)
	T.z = 0.0


static func paint_torso(T: VecCanvas, G: Rig, look: Dictionary) -> void:
	var pts := torso_pts(G, look)
	var P := func(v: float, u: float) -> Vector2: return torso_point(G, v, u)
	if look.get("pack") != null:
		_paint_pack(T, G, look)
	T.z = 4.0
	if look.has("pants"):
		# Seat of the trousers joining both legs under the belt.
		var bulk: float = look.get("bulk", 0.0) * 0.6 + float(look.get("belly", 0.0)) * 0.2
		Paint.shape(T, [P.call(-5.0 - bulk, 3.0), P.call(5.0 + bulk, 3.0), _q(P.call(5.6 + bulk, 0.0), P.call(3.2, -3.4)), P.call(-3.4, -3.2), _q(P.call(-6.2 - bulk, -1.6), P.call(-5.0 - bulk, 3.0))], _c(look, "pants"), false, false)
	var shirt := _c(look, "shirt")
	Paint.shape(T, pts, shirt)
	# Clothing details clipped to the torso silhouette.
	Paint.detail(T, func(g: VecCanvas) -> void:
		Paint.path(g, pts)
		g.clip()
		var td: Variant = look.get("torsoDetail")
		if td is Callable:
			(td as Callable).call(g, P, G)
		# Creases pulling from the armpit and gathering over the belt.
		for c: Array in [[-4.6, 13.0, -0.6, 8.6, 3.4, 7.6], [-5.6, 9.0, -2.6, 5.0, 1.6, 4.4], [6.0, 7.4, 3.4, 4.6, 0.2, 5.0], [-6.4, 4.8, -4.0, 3.0, -1.0, 3.2]]:
			var c0: Vector2 = P.call(float(c[0]), float(c[1]))
			var c1: Vector2 = P.call(float(c[2]), float(c[3]))
			var c2: Vector2 = P.call(float(c[4]), float(c[5]))
			g.stroke_style = Paint.rgba(0, 0, 0, 0.26)
			g.line_width = 0.7
			g.begin_path()
			g.move_to(c0.x, c0.y)
			g.quad_to(c1.x, c1.y, c2.x, c2.y)
			g.stroke()
		# Shade under the arm and along the back.
		var s0: Vector2 = P.call(-8.0, 10.0)
		var s1: Vector2 = P.call(1.0, 10.0)
		g.fill_style = g.linear_gradient(s0.x, s0.y, s1.x, s1.y).add_stop(0.0, Paint.rgba(0, 0, 0, 0.34)).add_stop(1.0, Paint.rgba(0, 0, 0, 0.0))
		g.fill_rect(s0.x - 14.0, s0.y - 18.0, 26.0, 36.0))
	if look.get("vest") != null:
		_paint_carrier(T, G, look)
	if look.get("belt") != null:
		T.z = 5.0
		var bk: float = look.get("bulk", 0.0) * 0.8
		var by: float = look.get("belly", 0.0) * 0.6
		Paint.plate(T, [P.call(-5.8 - bk, 1.2), P.call(5.6 + bk * 0.4 + by, 1.2), P.call(5.9 + bk * 0.4 + by, 3.6), P.call(-5.9 - bk, 3.6)], _c(look, "belt"), 5.0)
		Paint.detail(T, func(g: VecCanvas) -> void:
			var k: Vector2 = P.call(4.2 + by, 2.4)
			g.fill_style = Color("#8a7a50")
			g.fill_rect(k.x - 0.9, k.y - 0.9, 1.8, 1.8)
			g.fill_style = Color("#3a3222")
			g.fill_rect(k.x - 0.35, k.y - 0.4, 0.7, 0.8))
	# Collar opening at the throat.
	if look.get("collar", true):
		T.z = 6.0
		Paint.plate(T, [P.call(-3.4, 20.6), P.call(-2.8, 23.0), _q(P.call(0.6, 21.6), P.call(3.4, 21.6)), P.call(3.6, 19.6), _q(P.call(0.0, 20.0), P.call(-3.4, 20.6))], Paint.shade(shirt, -0.1), 6.0, 0.4)
	if look.get("scarf") != null:
		T.z = 7.0
		var sc := _c(look, "scarf")
		Paint.shape(T, [P.call(-4.4, 20.4), P.call(-3.6, 24.0), _q(P.call(1.0, 24.6), P.call(4.4, 22.6)), P.call(4.8, 19.6), P.call(3.6, 15.4), P.call(1.8, 18.6)], sc)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.stroke_style = Color(Paint.shade(sc, -0.45), 0.7)
			g.line_width = 0.5
			for v: Array in [[-3.6, 22.4, 3.8, 21.4], [-3.8, 21.2, 4.2, 20.0], [2.6, 18.6, 3.8, 16.2]]:
				_seg(g, P.call(float(v[0]), float(v[1])), P.call(float(v[2]), float(v[3]))))
	T.z = 0.0


## Plate carrier: side band, front plate, shoulder strap, magazine
## pouches standing off the belly, webbing, a radio on some.
static func _paint_carrier(T: VecCanvas, G: Rig, look: Dictionary) -> void:
	var P := func(v: float, u: float) -> Vector2: return torso_point(G, v, u)
	var vest := _c(look, "vest")
	var chest: float = look.get("chestOut", 0.0)
	var bulk: float = look.get("bulk", 0.0)
	T.z = 5.0
	# Side band under the arm.
	Paint.plate(T, [P.call(-7.4 - bulk, 7.0), P.call(4.0, 6.4), P.call(4.0, 12.4), P.call(-7.8 - bulk, 12.6)], Paint.shade(vest, -0.16), 5.0)
	# Back and front plates.
	Paint.plate(T, [P.call(-6.4 - bulk, 6.6), P.call(-8.9 - bulk, 7.6), P.call(-8.8 - bulk, 18.4), P.call(-5.4 - bulk, 20.4), P.call(-4.6, 18.0)], vest, 5.5, 0.8)
	Paint.plate(T, [P.call(2.0, 6.2), P.call(7.9 + chest, 6.8), _q(P.call(9.2 + chest, 12.0), P.call(8.2 + chest, 16.6)), P.call(5.6 + chest * 0.5, 19.4), P.call(1.6, 18.0)], vest, 7.0, 0.8)
	# Strap over the shoulder.
	Paint.plate(T, [P.call(-5.6, 19.0), P.call(-4.6, 22.4), P.call(1.0, 22.8), P.call(4.6, 19.0), P.call(3.0, 18.0), P.call(0.4, 20.8), P.call(-3.4, 20.6)], Paint.shade(vest, 0.06), 7.0)
	Paint.detail(T, func(g: VecCanvas) -> void:
		# Webbing: rows of stitched loops.
		g.line_width = 0.5
		for u: float in [8.6, 10.8, 13.0, 15.2]:
			g.stroke_style = Paint.rgba(0, 0, 0, 0.3)
			_seg(g, P.call(2.4, u), P.call(7.8 + chest, u + 0.2))
			g.stroke_style = Color(Paint.shade(vest, 0.3), 0.35)
			_seg(g, P.call(2.4, u + 0.5), P.call(7.8 + chest, u + 0.7)))
	# Magazine pouches with flaps, past the belly line.
	var pc := Paint.shade(vest, -0.08)
	for i in 2:
		var v0 := 1.6 + i * 3.5 + chest * 0.7
		Paint.plate(T, [P.call(v0, 5.2), P.call(v0 + 3.2, 5.2), P.call(v0 + 3.4, 10.6), P.call(v0 + 0.1, 10.6)], pc, 9.0)
		Paint.plate(T, [P.call(v0 - 0.1, 8.6), P.call(v0 + 3.5, 8.6), P.call(v0 + 3.5, 10.9), P.call(v0, 10.9)], Paint.shade(vest, 0.1), 9.5)
	if look.get("handset", false):
		var h: Vector2 = P.call(3.4, 17.4)
		Paint.line(T, [h, h + Vector2(-1.6, 3.0), P.call(-5.0, 14.0)] as Array[Vector2], Color("#15160f"), 0.6)
		Paint.plate(T, [P.call(2.4, 13.6), P.call(5.0, 13.8), P.call(5.0, 17.8), P.call(2.4, 17.6)], Color("#20221e"), 9.0)
	T.z = 0.0


## Face in profile around the head centre, in units of R: nose, brow and
## jaw vary with the person.
static func _head_pts(L: Callable, R: float, look: Dictionary) -> Array:
	var sk: Vector2 = look.get("skullShape", Vector2(R * 0.95, R * 1.08))
	var sx := sk.x / 0.95
	var sy := sk.y / 1.08
	var nose: float = look.get("nose", 1.0)
	var jaw: float = look.get("jaw", 1.0)
	var drop: float = look.get("jawDrop", 0.0)
	var p := func(x: float, y: float) -> Vector2: return L.call(x * sx, y * sy)
	return [
		p.call(-0.5, 0.86), _q(p.call(-1.12, 0.5), p.call(-1.02, -0.18)), _q(p.call(-0.98, -1.04), p.call(0.02, -1.07)),
		_q(p.call(0.78, -1.04), p.call(0.9, -0.42)), _q(p.call(0.98, -0.3), p.call(0.88, -0.08)),
		_q(p.call(1.02, 0.1), p.call(0.93 + 0.25 * nose, 0.27)), p.call(0.93, 0.38), p.call(0.99, 0.52), p.call(0.92, 0.6), p.call(0.96 - drop * 0.3, 0.7 + drop),
		_q(p.call(0.92 + 0.06 * jaw - drop * 0.4, 1.02 + drop), p.call(0.64 - drop * 0.4, 1.08 + drop)), _q(p.call(0.18, 1.08 * minf(jaw, 1.05) + drop * 0.5), p.call(-0.12, 0.72)),
	]


## Head: neck, profile, face, then headgear from the look.
static func paint_head(T: VecCanvas, G: Rig, look: Dictionary, expr: Dictionary = {}) -> void:
	var h := G.head_c
	var R: float = G.d["headR"]
	var a := G.head_ang
	var skin := _c(look, "skin")
	var neck_col: Color = look.get("neckCol", skin)
	var nk: float = look.get("neckK", 1.0)
	T.z = 3.5
	Paint.limb(T, G.neck.x - 0.4, G.neck.y + 1.6, 2.9 * nk, h.x - sin(a) * R * 0.5 - 1.2, h.y + cos(a) * R * 0.5, 2.6 * nk, Paint.shade(neck_col, -0.18))
	T.z = 5.0
	var L := _head_space(h.x, h.y, a)
	Paint.shape(T, _head_pts(L, R, look), skin)
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.save()
		Paint.path(g, _head_pts(L, R, look))
		g.clip()
		g.translate(h.x, h.y)
		g.rotate(a)
		# Cheekbone, eye socket and jaw modelled in soft shade.
		g.fill_style = g.radial_gradient(R * 0.1, R * 1.1, 0.0, R * 0.1, R * 1.0, R * 0.95).add_stop(0.0, Color(Paint.shade(skin, -0.55), 0.75)).add_stop(1.0, Color(Paint.shade(skin, -0.5), 0.0))
		g.fill_rect(-R * 1.4, 0.0, R * 3.0, R * 1.6)
		g.fill_style = g.radial_gradient(R * 0.62, -R * 0.12, 0.0, R * 0.62, -R * 0.12, R * 0.42).add_stop(0.0, Color(Paint.shade(skin, -0.5), 0.6)).add_stop(1.0, Color(Paint.shade(skin, -0.4), 0.0))
		g.fill_rect(R * 0.1, -R * 0.6, R, R)
		g.fill_style = Color(Paint.shade(skin, 0.3), 0.3)
		g.begin_path()
		g.ellipse(R * 0.45, R * 0.26, R * 0.26, R * 0.16, -0.3, 0.0, TAU)
		g.fill()
		# Shade of the headgear on the brow.
		if look.get("headgear") is Callable and look.get("browShade", true):
			g.fill_style = g.linear_gradient(0.0, -R * 0.55, 0.0, 0.0).add_stop(0.0, Paint.rgba(0, 0, 0, 0.55)).add_stop(1.0, Paint.rgba(0, 0, 0, 0.0))
			g.fill_rect(-R * 1.4, -R * 0.55, R * 3.0, R * 0.55)
		g.restore()
		g.translate(h.x, h.y)
		g.rotate(a)
		# ear
		g.fill_style = Paint.shade(skin, -0.14)
		g.begin_path()
		g.ellipse(-R * 0.2, R * 0.08, R * 0.17, R * 0.27, 0.15, 0.0, TAU)
		g.fill()
		g.stroke_style = Color(Paint.shade(skin, -0.55), 0.8)
		g.line_width = 0.45
		g.stroke()
		var face: Variant = look.get("face")
		if face is Callable:
			(face as Callable).call(g, R, expr)
		else:
			_paint_face(g, R, look, skin)
		# Lower-face mask (balaclava / bandana / shemagh)
		if look.get("mask") != null:
			var mask := _c(look, "mask")
			g.fill_style = mask
			g.begin_path()
			g.move_to(-R * 0.62, R * 0.04)
			g.quad_to(R * 0.3, R * 0.2, R * 1.16, R * 0.06)
			g.line_to(R * 1.12, R * 0.6)
			g.quad_to(R * 0.8, R * 1.22, R * 0.1, R * 1.12)
			g.line_to(-R * 0.5, R * 0.86)
			g.close_path()
			g.fill()
			g.stroke_style = Paint.OUTLINE
			g.line_width = 0.6
			g.stroke()
			g.stroke_style = Color(Paint.shade(mask, -0.5), 0.6)
			g.line_width = 0.5
			for y: float in [0.36, 0.62, 0.86]:
				g.begin_path()
				g.move_to(-R * 0.4, R * (y + 0.05))
				g.quad_to(R * 0.4, R * (y + 0.14), R * 1.05, R * (y - 0.08))
				g.stroke()
		_paint_eyewear(g, R, look))
	var hg: Variant = look.get("headgear")
	if hg is Callable:
		T.z = 6.0
		if look.get("nape", false):
			# Hair showing under a hat: nape and sideburn.
			Paint.detail(T, func(g: VecCanvas) -> void:
				g.save()
				Paint.path(g, _head_pts(L, R, look))
				g.clip()
				g.translate(h.x, h.y)
				g.rotate(a)
				g.fill_style = _c(look, "hair")
				g.begin_path()
				g.move_to(-R * 1.4, -R * 0.8)
				g.line_to(R * 0.16, -R * 0.8)
				g.line_to(R * 0.1, R * 0.12)
				g.line_to(-R * 0.02, -R * 0.12)
				g.line_to(-R * 0.4, -R * 0.12)
				g.quad_to(-R * 0.44, R * 0.4, -R * 0.62, R * 0.62)
				g.line_to(-R * 1.4, R * 0.5)
				g.fill()
				g.restore())
		(hg as Callable).call(T, G, h.x, h.y, R, a)
	T.z = 0.0


static func _paint_face(g: VecCanvas, R: float, look: Dictionary, skin: Color) -> void:
	var hair: Color = look.get("hair", Color("#2a1a10"))
	# Stubble or beard following the jaw.
	if look.get("beard") != null:
		var beard := _c(look, "beard")
		g.fill_style = beard
		g.begin_path()
		g.move_to(-R * 0.1, R * 0.12)
		g.line_to(R * 0.1, R * 0.5)
		g.quad_to(R * 0.5, R * 0.36, R * 0.98, R * 0.44)
		g.line_to(R * 0.97, R * 0.7)
		g.quad_to(R * 1.0, R * 1.2, R * 0.58, R * 1.18)
		g.quad_to(R * 0.05, R * 1.12, -R * 0.2, R * 0.7)
		g.close_path()
		g.fill()
		g.stroke_style = Color(Paint.shade(beard, 0.3), 0.5)
		g.line_width = 0.4
		for i in 4:
			_seg(g, Vector2(R * (0.14 + i * 0.2), R * 0.66), Vector2(R * (0.2 + i * 0.2), R * 1.0))
	elif look.get("stubble", false):
		g.fill_style = Color(hair, 0.28)
		g.begin_path()
		g.move_to(-R * 0.05, R * 0.4)
		g.quad_to(R * 0.5, R * 0.5, R * 0.95, R * 0.42)
		g.line_to(R * 0.94, R * 0.9)
		g.quad_to(R * 0.4, R * 1.2, -R * 0.08, R * 0.76)
		g.fill()
	# Eye: lid, white, iris; brow.
	g.fill_style = Color("#d8d0c4")
	g.begin_path()
	g.move_to(R * 0.48, -R * 0.14)
	g.quad_to(R * 0.66, -R * 0.32, R * 0.84, -R * 0.14)
	g.quad_to(R * 0.66, -R * 0.04, R * 0.48, -R * 0.14)
	g.fill()
	g.fill_style = Color("#20160e")
	g.begin_path()
	g.arc(R * 0.7, -R * 0.16, R * 0.095, 0.0, TAU)
	g.fill()
	g.stroke_style = Color(Paint.shade(skin, -0.75), 0.95)
	g.line_width = 0.55
	g.line_cap = "round"
	g.begin_path()
	g.move_to(R * 0.44, -R * 0.12)
	g.quad_to(R * 0.64, -R * 0.34, R * 0.86, -R * 0.18)
	g.stroke()
	g.stroke_style = Paint.shade(hair, -0.1)
	g.line_width = 0.95
	g.begin_path()
	g.move_to(R * 0.4, -R * 0.42)
	g.quad_to(R * 0.66, -R * 0.52, R * 0.92, -R * 0.36)
	g.stroke()
	# Nostril, nose wing, mouth.
	g.stroke_style = Color(Paint.shade(skin, -0.6), 0.85)
	g.line_width = 0.5
	g.begin_path()
	g.arc(R * 0.92, R * 0.24, R * 0.11, 1.2, 3.6)
	g.stroke()
	if look.get("beard") == null:
		g.stroke_style = Color(Paint.shade(skin, -0.65), 0.9)
		g.line_width = 0.6
		g.begin_path()
		g.move_to(R * 0.62, R * 0.64)
		g.quad_to(R * 0.8, R * 0.58, R * 0.95, R * 0.6)
		g.stroke()
	if look.get("scar", false):
		g.stroke_style = Color(Paint.mix(skin, Color("#e8c0b0"), 0.6), 0.9)
		g.line_width = 0.5
		_seg(g, Vector2(R * 0.3, -R * 0.1), Vector2(R * 0.52, R * 0.5))


static func _paint_eyewear(g: VecCanvas, R: float, look: Dictionary) -> void:
	var eyewear: Variant = look.get("eyewear")
	if eyewear == null:
		return
	var dark: bool = eyewear == "shades"
	g.fill_style = Color("#101216") if dark else Paint.rgba(170, 200, 220, 0.35)
	g.begin_path()
	g.move_to(R * 0.36, -R * 0.36)
	g.line_to(R * 1.0, -R * 0.38)
	g.quad_to(R * 1.06, -R * 0.02, R * 0.78, R * 0.04)
	g.quad_to(R * 0.44, R * 0.06, R * 0.36, -R * 0.36)
	g.fill()
	g.stroke_style = Color("#08090c") if dark else Color("#2a2420")
	g.line_width = 0.55
	g.stroke()
	_seg(g, Vector2(R * 0.36, -R * 0.28), Vector2(-R * 0.16, -R * 0.14))
	if dark:
		g.stroke_style = Paint.rgba(150, 185, 215, 0.7)
		g.line_width = 0.5
		_seg(g, Vector2(R * 0.6, -R * 0.28), Vector2(R * 0.5, -R * 0.1))


## Upper arm in bone space: shoulder at the origin, elbow at (len, 0).
static func paint_upper(T: VecCanvas, look: Dictionary, back: bool, bone: float = 10.5) -> void:
	var sleeve_base: Color = look.get("sleeve", look["shirt"])
	var sleeve := Paint.shade(sleeve_base, -0.24) if back else sleeve_base
	var skin := Paint.shade(_c(look, "skin"), -0.24) if back else _c(look, "skin")
	var kind: String = look.get("sleeves", "long")
	var k: float = look.get("limbK", 1.0)
	T.z = 1.0 if back else 10.0
	var js: Array[Vector3] = [Vector3(0.0, 0.0, 3.35 * k), Vector3(bone * 0.42, -0.25 * k, 2.95 * k), Vector3(bone, 0.0, 2.35 * k)]
	Paint.tube(T, js, sleeve if kind == "long" else skin)
	if kind == "none":
		# Bare shoulder: the seam of the vest and the muscle under the skin.
		Paint.line(T, [Vector2(bone * 0.3, 1.6 * k), Vector2(bone * 0.6, 1.0 * k)] as Array[Vector2], Color(Paint.shade(skin, -0.5), 0.6), 0.6)
	elif kind == "short":
		Paint.shape(T, [Vector2(-1.0, -3.4 * k), Vector2(bone * 0.62, -3.5 * k), Vector2(bone * 0.66, 3.3 * k), Vector2(-1.0, 3.3 * k), _q(Vector2(-4.2 * k, 0.0), Vector2(-1.0, -3.4 * k))], sleeve, false, false)
		Paint.line(T, [Vector2(bone * 0.62, -3.5 * k), Vector2(bone * 0.66, 3.3 * k)] as Array[Vector2], Paint.OUTLINE, 0.7)
		Paint.folds(T, Vector2(bone * 0.34, 0.4), Vector2.RIGHT, 2.8 * k, sleeve, 2, 2.2)
	else:
		Paint.folds(T, Vector2(bone * 0.26, 0.6), Vector2.RIGHT, 2.9 * k, sleeve, 2, 2.2)
		Paint.folds(T, Vector2(bone * 0.8, 0.0), Vector2.RIGHT, 2.3 * k, sleeve, 3, 1.4)
	if look.get("armband") != null and kind != "none":
		var band := Paint.shade(_c(look, "armband"), -0.2) if back else _c(look, "armband")
		Paint.plate(T, [Vector2(bone * 0.3, -3.4 * k), Vector2(bone * 0.56, -3.2 * k), Vector2(bone * 0.56, 3.1 * k), Vector2(bone * 0.3, 3.3 * k)], band, 3.0)
	elif look.get("patch") != null and kind != "none" and not back:
		Paint.plate(T, [Vector2(1.6, -1.6), Vector2(4.0, -1.6), Vector2(4.0, 0.9), Vector2(1.6, 0.9)], _c(look, "patch"), 3.2, 0.35)
	T.z = 0.0


## Forearm and hand in bone space: elbow at the origin, wrist at (len, 0).
static func paint_fore(T: VecCanvas, look: Dictionary, back: bool, claw: bool = false, bone: float = 10.0) -> void:
	var sleeve_base: Color = look.get("sleeve", look["shirt"])
	var sleeve := Paint.shade(sleeve_base, -0.24) if back else sleeve_base
	var skin := Paint.shade(_c(look, "skin"), -0.24) if back else _c(look, "skin")
	var k: float = look.get("limbK", 1.0)
	var long: bool = look.get("sleeves", "long") == "long"
	var hand := skin
	if look.get("gloves") != null:
		hand = Paint.shade(_c(look, "gloves"), -0.24) if back else _c(look, "gloves")
	T.z = 2.0 if back else 11.0
	var js: Array[Vector3] = [Vector3(0.0, 0.0, 2.35 * k), Vector3(bone * 0.32, -0.3 * k, 2.5 * k), Vector3(bone * 0.92, 0.0, 1.65 * k)]
	if claw:
		_paint_claw(T, Vector2(bone, 0.0), hand, k, look)
	else:
		_paint_fist(T, Vector2(bone, 0.0), hand, look.get("gloves") != null)
	Paint.tube(T, js, sleeve if long else skin, true)
	if long:
		var ragged: bool = look.get("ragged", false)
		Paint.folds(T, Vector2(bone * 0.16, 0.0), Vector2.RIGHT, 2.2 * k, sleeve, 2, 1.5)
		Paint.folds(T, Vector2(bone * 0.6, 0.0), Vector2.RIGHT, 1.9 * k, sleeve, 2, 1.8)
		if ragged:
			Paint.detail(T, func(g: VecCanvas) -> void:
				g.fill_style = skin
				g.begin_path()
				for q: Vector2 in [Vector2(bone * 0.66, -2.0 * k), Vector2(bone * 0.74, -0.6), Vector2(bone * 0.62, 0.2), Vector2(bone * 0.8, 0.9), Vector2(bone * 0.68, 2.0 * k), Vector2(bone, 1.6 * k), Vector2(bone, -1.6 * k)]:
					g.line_to(q.x, q.y)
				g.fill())
		else:
			Paint.plate(T, [Vector2(bone * 0.8, -1.95 * k), Vector2(bone * 0.95, -1.85 * k), Vector2(bone * 0.95, 1.85 * k), Vector2(bone * 0.8, 1.95 * k)], Paint.shade(sleeve, -0.12), 2.0, 0.4)
	else:
		# Rolled or missing sleeve: tendon line, a watch on some wrists.
		Paint.line(T, [Vector2(bone * 0.3, 0.9 * k), Vector2(bone * 0.8, 0.4 * k)] as Array[Vector2], Color(Paint.shade(skin, -0.45), 0.55), 0.5)
		if look.get("gloves") == null and look.get("watch", false) and not claw:
			Paint.plate(T, [Vector2(bone * 0.8, -1.9), Vector2(bone * 0.92, -1.8), Vector2(bone * 0.92, 1.8), Vector2(bone * 0.8, 1.9)], Color("#14161a"), 2.4, 0.35)
	if look.get("elbowPad", false) and not back:
		Paint.plate(T, [Vector2(-2.2, -0.6), _q(Vector2(-2.8, 2.6), Vector2(1.2, 2.7)), Vector2(2.6, 1.4), Vector2(0.4, 0.2)], look.get("kneePad", Color("#2a2a24")), 3.0)
	T.z = 0.0


static func _paint_fist(T: VecCanvas, c: Vector2, col: Color, glove: bool) -> void:
	Paint.shape(T, [c + Vector2(-1.4, -1.7), _q(c + Vector2(1.4, -2.3), c + Vector2(2.5, -1.0)), _q(c + Vector2(3.0, 0.6), c + Vector2(2.0, 1.9)), _q(c + Vector2(0.2, 2.5), c + Vector2(-1.4, 1.6))], col)
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.stroke_style = Color(Paint.shade(col, -0.6), 0.75)
		g.line_width = 0.42
		g.line_cap = "round"
		for i in 3:
			_seg(g, c + Vector2(0.7 + i * 0.55, 1.9 - i * 0.35), c + Vector2(1.0 + i * 0.5, 0.2 - i * 0.2))
		g.stroke_style = Color(Paint.shade(col, 0.3), 0.6)
		_seg(g, c + Vector2(-0.8, -1.3), c + Vector2(1.6, -1.4))
		if glove:
			g.fill_style = Color(Paint.shade(col, -0.45), 0.9)
			g.fill_rect(c.x + 0.9, c.y - 1.7, 1.3, 0.9))


## Splayed, clawed hand of the dead.
static func _paint_claw(T: VecCanvas, c: Vector2, col: Color, k: float, look: Dictionary) -> void:
	var nail: Color = look.get("nail", Color("#2a2018"))
	var tone := Paint.shade(col, -0.08)
	for i: int in [-1, 0, 1, 2]:
		var fa := -0.62 + (i + 1) * 0.42
		var b := c + Vector2(cos(fa), sin(fa)) * 1.4 * k
		var m := b + Vector2(cos(fa), sin(fa)) * 2.3 * k
		var tip := m + Vector2(cos(fa + 0.55), sin(fa + 0.55)) * 2.5 * k
		Paint.line(T, [b, m, tip] as Array[Vector2], Paint.OUTLINE, 1.5 * k + 0.95)
		Paint.line(T, [m, tip, tip + Vector2(cos(fa + 0.9), sin(fa + 0.9)) * 0.9 * k] as Array[Vector2], nail, 0.8)
		Paint.line(T, [b, m, tip] as Array[Vector2], tone, 1.35 * k)
	Paint.blob(T, c.x, c.y, 2.3 * k, 1.9 * k, 0.0, col, false, false)


static func paint_arm(T: VecCanvas, G: Rig, arm: Arm, look: Dictionary, back: bool, claw: bool = false) -> void:
	var s := G.shoulder
	var u := arm.elbow - s
	var f := arm.hand - arm.elbow
	T.save()
	T.translate(s.x, s.y)
	T.rotate(u.angle())
	paint_upper(T, look, back, u.length())
	T.restore()
	T.save()
	T.translate(arm.elbow.x, arm.elbow.y)
	T.rotate(f.angle())
	paint_fore(T, look, back, claw, f.length())
	T.restore()


# ── Looks ──────────────────────────────────────────────────────────

## Deterministic hash (31x + c over UTF-16 units, 32-bit wrap) so a name
## always gets the same face, as in the React build.
static func hash_of(s: String) -> int:
	var h := 0
	for i in s.length():
		h = (h * 31 + s.unicode_at(i)) & 0xFFFFFFFF
	if h >= 0x80000000:
		h -= 0x100000000
	return absi(h) & 0x7fffffff


const SKINS := ["#d6a283", "#c48b6a", "#a8724f", "#8a5a3c", "#6e4630", "#e0b296"]
const HAIRS := ["#1e140c", "#3a2414", "#5a3a1e", "#141414", "#7a5a34"]
const CAMO := ["#4b5a3a", "#55603f", "#465436", "#5a5a42", "#6a5e44", "#4a5048", "#5e5236"]


static func camo(base: Color) -> Callable:
	return func(g: VecCanvas, P: Callable, _G: Rig) -> void:
		# Three overlapping tones of broken, slanted patches.
		var spots := [[-5, 3, 3.4, 0], [3, 5, 3.0, 1], [-2, 8, 3.6, 2], [6, 10, 2.8, 0], [-6, 12, 3.0, 1], [1, 13, 3.4, 0], [-3, 17, 3.2, 2], [5, 16, 2.8, 1], [0, 20, 3.0, 0], [2, 1, 2.6, 2]]
		for sp: Array in spots:
			var c: Vector2 = P.call(float(sp[0]), float(sp[1]))
			var r: float = sp[2]
			g.fill_style = [Paint.shade(base, -0.3), Paint.shade(base, 0.12), Color(Paint.mix(base, Color("#4a3a26"), 0.5), 0.8)][int(sp[3])]
			g.begin_path()
			for i in 7:
				var t := i / 7.0 * TAU
				var rr := r * (0.65 if i % 2 else 1.1)
				g.line_to(c.x + cos(t + r) * rr * 1.2, c.y + sin(t + r) * rr * 0.6)
			g.close_path()
			g.fill()


## Local -> actor space for headgear around the head centre.
static func _head_space(hx: float, hy: float, a: float) -> Callable:
	var c := cos(a)
	var s := sin(a)
	return func(x: float, y: float) -> Vector2: return Vector2(hx + x * c - y * s, hy + x * s + y * c)


static func helmet(col: Color, nvg: bool = false, goggles: bool = false) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		# Chin strap under the shell.
		Paint.line(T, [P.call(-0.55, 0.1), P.call(-0.1, 0.72), P.call(0.55, 1.12)] as Array[Vector2], Color("#15130f"), 0.9)
		Paint.line(T, [P.call(0.3, -0.3), P.call(0.42, 0.5), P.call(0.55, 1.12)] as Array[Vector2], Color("#15130f"), 0.7)
		# Shell: down over the nape and the ear, cut up in front of it.
		Paint.shape(T, [P.call(-1.26, 0.22), _q(P.call(-1.42, -1.34), P.call(0.0, -1.42)), _q(P.call(1.04, -1.4), P.call(1.14, -0.56)),
			P.call(1.3, -0.44), P.call(1.24, -0.32), P.call(0.34, -0.36), _q(P.call(0.12, 0.08), P.call(-0.34, 0.16)), P.call(-0.86, 0.4)], col)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.save()
			Paint.path(g, [P.call(-1.26, 0.22), _q(P.call(-1.42, -1.34), P.call(0.0, -1.42)), _q(P.call(1.04, -1.4), P.call(1.14, -0.56)),
				P.call(1.3, -0.44), P.call(1.24, -0.32), P.call(0.34, -0.36), _q(P.call(0.12, 0.08), P.call(-0.34, 0.16)), P.call(-0.86, 0.4)])
			g.clip()
			g.translate(hx, hy)
			g.rotate(a)
			# Cloth cover: worn patches, seam.
			for b: Array in [[-0.7, -0.75, 0.42, 0.22, 0.5, -0.24], [0.15, -1.1, 0.46, 0.2, -0.1, 0.14], [0.6, -0.72, 0.3, 0.18, 0.4, -0.24], [-0.25, -0.5, 0.36, 0.16, 0.1, 0.14], [-1.0, -0.1, 0.3, 0.2, 0.9, 0.12]]:
				g.fill_style = Color(Paint.shade(col, b[5]), 0.75)
				g.begin_path()
				g.ellipse(float(b[0]) * R, float(b[1]) * R, float(b[2]) * R, float(b[3]) * R, b[4], 0.0, TAU)
				g.fill()
			# Elastic band.
			g.stroke_style = Color(Paint.shade(col, -0.5), 0.95)
			g.line_width = R * 0.17
			g.begin_path()
			g.move_to(-R * 1.3, -R * 0.16)
			g.quad_to(0.0, -R * 0.5, R * 1.3, -R * 0.56)
			g.stroke()
			g.stroke_style = Color(Paint.shade(col, 0.35), 0.6)
			g.line_width = 0.45
			g.begin_path()
			g.move_to(-R * 0.86, -R * 1.0)
			g.quad_to(-R * 0.1, -R * 1.42, R * 0.66, -R * 1.1)
			g.stroke()
			g.restore())
		if nvg:
			Paint.plate(T, [P.call(0.86, -1.02), P.call(1.24, -0.86), P.call(1.2, -0.58), P.call(0.94, -0.62)], Color("#16181a"), 8.0)
			Paint.plate(T, [P.call(1.12, -1.28), P.call(1.62, -1.12), P.call(1.54, -0.8), P.call(1.1, -0.92)], Color("#22262a"), 9.0)
			Paint.line(T, [P.call(1.62, -1.08), P.call(1.56, -0.84)] as Array[Vector2], Color("#4a8a5a"), 0.8)
		if goggles:
			Paint.plate(T, [P.call(-0.7, -0.86), P.call(0.1, -1.06), P.call(0.98, -0.98), P.call(1.06, -0.66), P.call(0.1, -0.7), P.call(-0.7, -0.6)], Color("#1c1f22"), 8.0)
			Paint.plate(T, [P.call(0.2, -1.02), P.call(0.94, -0.95), P.call(1.0, -0.7), P.call(0.22, -0.74)], Color("#4a7484"), 8.6, 0.35)
			Paint.line(T, [P.call(0.4, -0.96), P.call(0.32, -0.8)] as Array[Vector2], Paint.rgba(200, 230, 240, 0.8), 0.5)


static func cap(col: Color, visor: Color = Color("#1a1a1a"), badge: bool = false) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		Paint.shape(T, [P.call(-1.1, -0.02), _q(P.call(-1.2, -1.12), P.call(-0.1, -1.24)), _q(P.call(0.92, -1.26), P.call(1.04, -0.48)), _q(P.call(0.0, -0.44), P.call(-1.1, -0.02))], col)
		Paint.shape(T, [P.call(0.6, -0.56), _q(P.call(1.3, -0.66), P.call(1.92, -0.26)), P.call(1.86, -0.14), _q(P.call(1.2, -0.34), P.call(0.6, -0.34))], visor)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.translate(hx, hy)
			g.rotate(a)
			g.stroke_style = Color(Paint.shade(col, -0.5), 0.7)
			g.line_width = 0.5
			g.begin_path()
			g.move_to(-R * 0.1, -R * 1.22)
			g.quad_to(R * 0.24, -R * 0.9, R * 0.2, -R * 0.44)
			g.stroke()
			g.begin_path()
			g.move_to(-R * 1.08, -R * 0.2)
			g.quad_to(0.0, -R * 0.62, R * 1.02, -R * 0.6)
			g.stroke()
			g.fill_style = Paint.shade(col, -0.35)
			g.begin_path()
			g.arc(-R * 0.1, -R * 1.24, 0.6, 0.0, TAU)
			g.fill()
			if badge:
				g.fill_style = Color("#c89a38")
				g.begin_path()
				g.ellipse(R * 0.8, -R * 0.82, 1.1, 1.4, 0.2, 0.0, TAU)
				g.fill())


static func boonie(col: Color) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		Paint.shape(T, [P.call(-1.06, -0.3), _q(P.call(-1.06, -1.3), P.call(-0.3, -1.3)), _q(P.call(0.2, -1.2), P.call(0.6, -1.28)), _q(P.call(1.04, -1.2), P.call(1.04, -0.42))], col)
		# Soft brim: droops behind, curls in front.
		Paint.shape(T, [P.call(-1.1, -0.46), P.call(1.06, -0.6), _q(P.call(1.6, -0.56), P.call(1.8, -0.2)), _q(P.call(1.2, -0.3), P.call(0.4, -0.28)), _q(P.call(-0.8, -0.14), P.call(-1.74, 0.34)), _q(P.call(-1.62, -0.2), P.call(-1.1, -0.46))], Paint.shade(col, -0.08))
		Paint.line(T, [P.call(-1.04, -0.5), P.call(1.02, -0.64)] as Array[Vector2], Color(Paint.shade(col, -0.5), 0.9), 1.1)
		Paint.line(T, [P.call(-0.7, -1.02), P.call(-0.2, -1.16)] as Array[Vector2], Color(Paint.shade(col, 0.35), 0.6), 0.5)


static func beanie(col: Color) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		Paint.shape(T, [P.call(-1.1, -0.1), _q(P.call(-1.32, -1.3), P.call(-0.16, -1.34)), _q(P.call(1.0, -1.34), P.call(1.02, -0.5))], col)
		Paint.plate(T, [P.call(-1.16, 0.08), P.call(-1.18, -0.26), _q(P.call(0.0, -0.62), P.call(1.06, -0.72)), P.call(1.06, -0.4), _q(P.call(0.0, -0.28), P.call(-1.16, 0.08))], Paint.shade(col, -0.12), 7.0, 0.6)
		Paint.detail(T, func(g: VecCanvas) -> void:
			# Knit ribs.
			g.stroke_style = Color(Paint.shade(col, -0.45), 0.55)
			g.line_width = 0.45
			for i in 6:
				var t := -0.86 + i * 0.34
				_seg(g, P.call(t, -0.36 - i * 0.05), P.call(t * 0.7, -1.16)))


static func hood(col: Color) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		Paint.shape(T, [P.call(-0.9, 1.3), _q(P.call(-1.24, 0.5), P.call(-1.28, -0.3)), _q(P.call(-1.3, -1.02), P.call(-0.5, -1.22)), _q(P.call(0.5, -1.42), P.call(1.06, -0.56)),
			_q(P.call(0.6, -0.62), P.call(0.34, -0.2)), _q(P.call(0.14, 0.5), P.call(0.3, 1.2)), _q(P.call(-0.3, 1.55), P.call(-0.9, 1.3))], col)
		# Dark opening edge and a fold falling to the nape.
		Paint.line(T, [P.call(1.08, -0.52), P.call(0.56, -0.5), P.call(0.28, -0.1), P.call(0.16, 0.5), P.call(0.28, 1.1)] as Array[Vector2], Color(Paint.shade(col, -0.6), 0.9), 0.9)
		Paint.line(T, [P.call(-0.3, -1.1), P.call(-0.8, -0.4), P.call(-0.8, 0.6)] as Array[Vector2], Color(Paint.shade(col, -0.45), 0.6), 0.6)


static func hair_cut(col: Color, style: String) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		if style == "bald":
			return
		var L := _head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		if style == "long":
			Paint.shape(T, [P.call(-0.7, 1.3), _q(P.call(-1.5, 0.6), P.call(-1.18, -0.3)), _q(P.call(-1.06, -1.3), P.call(0.1, -1.24)), _q(P.call(0.86, -1.18), P.call(0.94, -0.5)),
				_q(P.call(0.5, -0.72), P.call(0.24, -0.46)), _q(P.call(-0.1, 0.0), P.call(-0.36, 0.34)), _q(P.call(-0.3, 0.8), P.call(-0.7, 1.3))], col)
		else:
			Paint.shape(T, [P.call(-0.72, 0.5), _q(P.call(-1.16, 0.2), P.call(-1.08, -0.3)), _q(P.call(-1.0, -1.2), P.call(0.06, -1.22)), _q(P.call(0.84, -1.2), P.call(0.95, -0.52)),
				_q(P.call(0.5, -0.76), P.call(0.16, -0.56)), P.call(0.06, -0.18), P.call(-0.3, -0.2), _q(P.call(-0.4, 0.2), P.call(-0.72, 0.5))], col)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.line_cap = "round"
			g.line_width = 0.45
			for i in 5:
				g.stroke_style = Color(Paint.shade(col, 0.34 if i % 2 else -0.4), 0.55)
				var t := -0.75 + i * 0.3
				var p0: Vector2 = P.call(t + 0.2, -1.04 + absf(t) * 0.24)
				var p1: Vector2 = P.call(t - 0.12, -0.66 + (0.4 if i == 0 else 0.0))
				_seg(g, p0, p1))


const DESERT := ["#9a8460", "#a08a62", "#8a7a58"]
const CIV_TOPS := ["#6a4430", "#3c4e6a", "#5a5a3a", "#6a2e2e", "#2e4a3a", "#7a6a4a", "#4a3a5a", "#8a8070", "#2a2a30", "#9a5a2a", "#506a7a", "#7a3a4a"]
const CIV_PANTS := ["#33415a", "#2a3448", "#4a4232", "#22222a", "#5a5048", "#3a2e24"]


## Two corners of a torso-space rectangle, filled as the React code's
## fillRect(min, min, |dx|, |dy|).
static func _rect_pp(g: VecCanvas, a: Vector2, b: Vector2) -> void:
	g.fill_rect(minf(a.x, b.x), minf(a.y, b.y), absf(b.x - a.x), absf(b.y - a.y))


## A torso-space rectangle that leans with the body (an apron, a stripe).
static func _patch(g: VecCanvas, P: Callable, v0: float, u0: float, v1: float, u1: float) -> void:
	g.begin_path()
	for q: Vector2 in [P.call(v0, u0), P.call(v1, u0), P.call(v1, u1), P.call(v0, u1)]:
		g.line_to(q.x, q.y)
	g.close_path()
	g.fill()


static func _seg(g: VecCanvas, a: Vector2, b: Vector2) -> void:
	g.begin_path()
	g.move_to(a.x, a.y)
	g.line_to(b.x, b.y)
	g.stroke()


static func _civ_torso(top: Color, style: int) -> Callable:
	return func(g: VecCanvas, P: Callable, _G: Rig) -> void:
		g.stroke_style = Paint.rgba(0, 0, 0, 0.3)
		g.line_width = 0.8
		_seg(g, P.call(5.0, 2.0), P.call(4.0, 20.0))
		if style == 1:
			g.fill_style = Color("#d8d8c8")
			var t: Vector2 = P.call(4.0, 20.0)
			g.fill_rect(t.x - 1.0, t.y - 5.0, 2.0, 5.0)
		if style == 2:
			g.fill_style = Paint.rgba(230, 220, 200, 0.85)
			_patch(g, P, -3.0, 0.0, 9.0, 14.0)
		if style == 3:
			g.stroke_style = Color("#e0d040")
			g.line_width = 1.6
			for u: float in [6.0, 14.0]:
				_seg(g, P.call(-9.0, u), P.call(10.0, u))
		if style == 4:
			g.fill_style = Paint.shade(top, 0.25)
			var s1: Vector2 = P.call(2.0, 19.0)
			var s2: Vector2 = P.call(9.0, 15.0)
			g.fill_rect(minf(s1.x, s2.x), minf(s1.y, s2.y), 4.0, 4.0)


static func _bandit_face(g: VecCanvas, R: float, _expr: Dictionary) -> void:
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
	g.fill()


## The look table (humanLook). `kind` comes from the actor; `seed` picks
## variants. extra: {jacket, helmet, officer, color, cap}.
static func human_look(kind: String, seed: int, extra: Dictionary = {}) -> Dictionary:
	var skin := Color(SKINS[seed % SKINS.size()])
	var hair := Color(HAIRS[(seed >> 3) % HAIRS.size()])
	var beard: Variant = hair if ((seed >> 6) & 3) == 1 else null
	# A second hash of the seed gives each person a build and small habits
	# of their own without touching what the seed already decided.
	var h2 := hash_of("build%d" % seed)
	var look := {skin = skin, hair = hair, beard = beard, boots = Color("#1d1712"), belt = Color("#221a12"),
		limbK = [0.94, 1.0, 1.0, 1.08][h2 % 4], bulk = [-0.5, 0.0, 0.5, 1.3][(h2 >> 2) % 4], nose = 0.75 + ((h2 >> 4) % 5) * 0.14, jaw = 0.9 + ((h2 >> 7) % 4) * 0.07,
		stubble = (h2 >> 9) % 3 == 0, scar = (h2 >> 11) % 6 == 0, watch = (h2 >> 13) % 3 == 0, nape = (h2 >> 26) % 5 > 0}
	match kind:
		"veteran":
			var shirt := Color(CAMO[(seed >> 2) % CAMO.size()])
			var hv := (seed >> 7) % 4
			look.merge({
				bulk = maxf(0.6, look["bulk"]), scarf = Color(["#6a5e44", "#4a4a3a", "#5e4a38"][(h2 >> 15) % 3]), pack = ["roll", "assault", "roll"][(h2 >> 17) % 3], packCol = Color("#4a4230"), holster = (h2 >> 19) % 2 == 0,
				beard = beard if beard != null else hair, shirt = shirt, sleeve = shirt, sleeves = "short" if (seed >> 9) & 1 else "long",
				pants = Paint.shade(shirt, -0.12), vest = Color(["#7a6a48", "#5a5a44", "#3a3a32"][(seed >> 5) % 3]),
				kneePad = Color("#2a2a24"), gloves = Color("#3a3226"), torsoDetail = camo(shirt), patch = Color("#c8b040"),
				eyewear = "shades" if ((seed >> 11) & 3) == 0 else null,
				headgear = boonie(Color("#6a6648")) if hv == 0 else cap(Color("#4a4a36"), Color("#2a2a20")) if hv == 1 else beanie(Color("#3a3a2e")) if hv == 2 else boonie(Color("#5a5a48")),
			}, true)
		"civilian":
			var top := Color(CIV_TOPS[(seed >> 2) % CIV_TOPS.size()])
			var hg := (seed >> 4) % 7
			var style := (seed >> 8) % 5
			var head: Callable
			if hg == 0:
				head = cap(Color(["#a04020", "#20406a", "#2a2a2a", "#6a6a2a"][(seed >> 13) % 4]), Color("#1a1a1a"))
			elif hg == 1:
				head = beanie(Color(["#5a2a2a", "#2a3a5a", "#3a3a3a"][(seed >> 13) % 3]))
			elif hg == 2:
				head = hood(Paint.shade(top, -0.15))
			else:
				head = hair_cut(hair, "long" if hg == 3 else "bald" if hg == 4 and (seed & 32) else "short")
			look.merge({
				shirt = Color("#d86a1a") if style == 3 else top, sleeves = "short" if (seed >> 6) & 1 else "long",
				pants = Color(CIV_PANTS[(seed >> 9) % CIV_PANTS.size()]), boots = Color(["#2a2018", "#1a1a1a", "#4a3a2a"][(seed >> 12) % 3]),
				vest = Paint.shade(top, -0.3) if style == 0 and (seed & 8) else null, torsoDetail = _civ_torso(top, style),
				eyewear = "glasses" if ((seed >> 10) & 7) == 0 else null, headgear = head, browShade = hg <= 2, nape = hg <= 1,
				belt = null if style == 2 else Color("#2a2018"), pack = "bag" if (h2 >> 15) % 4 == 0 else null, packCol = Color(["#5a4632", "#3a4456", "#4a3030"][(h2 >> 17) % 3]),
			}, true)
		"bandit":
			look.merge({
				shirt = Color(["#3a2424", "#2a2a2e", "#3a3226", "#24303a"][(seed >> 2) % 4]), sleeves = "long", pants = Color("#1f1f24"), gloves = Color("#141414"),
				vest = Color("#2a2018") if (seed >> 5) & 1 else null,
				headgear = [beanie(Color("#161616")), hood(Color("#262626")), beanie(Color("#3a1414")), cap(Color("#141414"), Color("#0a0a0a"))][(seed >> 6) % 4],
				face = _bandit_face,
				torsoDetail = func(g: VecCanvas, P: Callable, _G: Rig) -> void:
					g.fill_style = Paint.rgba(0, 0, 0, 0.25)
					var a: Vector2 = P.call(1.0, 3.0)
					g.fill_rect(a.x - 1.0, a.y - 16.0, 1.4, 16.0),
			}, true)
		"police":
			look.merge({
				shirt = Color("#1d2a44"), sleeves = "long", pants = Color("#1a1c24"), belt = Color("#0e0e10"), boots = Color("#0e0e10"), patch = Color("#dfb84a"),
				torsoDetail = func(g: VecCanvas, P: Callable, _G: Rig) -> void:
					var b: Vector2 = P.call(4.0, 15.0)
					g.fill_style = Color("#dfb84a")
					g.begin_path()
					g.arc(b.x, b.y, 1.3, 0.0, TAU)
					g.fill(),
				headgear = cap(Color("#121a2a"), Color("#050505"), true),
			}, true)
		"guard":
			var shirt2 := Color(DESERT[(seed >> 2) % DESERT.size()])
			var hgear: Callable
			if extra.get("officer", false):
				hgear = cap(Color("#4a4430"), Color("#1a1a14"), true)
			elif (seed >> 9) & 1:
				hgear = helmet(Color("#7a6a48"), false, ((seed >> 10) & 1) == 1)
			else:
				hgear = cap(Color("#7a6a48"), Color("#3a3226"))
			look.merge({
				shirt = shirt2, sleeve = shirt2, sleeves = "long", pants = Paint.shade(shirt2, -0.12),
				vest = Color(["#6a5a3a", "#4a4232", "#5a5040"][(seed >> 5) % 3]), kneePad = Color("#3a3226"), gloves = Color("#3a3022"),
				torsoDetail = camo(shirt2), armband = Color("#d8b060"), patch = Color("#d8b060"),
				mask = Color("#8a7a5a") if ((seed >> 7) & 3) == 0 else null, headgear = hgear,
				scarf = null if extra.get("officer", false) else Color("#b09a68"), pack = null if extra.get("officer", false) else [null, "assault", "radio"][(h2 >> 15) % 3], packCol = Color("#6e6040"),
				elbowPad = (h2 >> 17) % 2 == 0, holster = extra.get("officer", false),
			}, true)
		"swat":
			look.merge({
				shirt = Color("#1a1c22"), sleeves = "long", pants = Color("#16181e"), vest = Color("#0f1014"), gloves = Color("#0c0c0c"),
				kneePad = Color("#0c0c0e"), boots = Color("#0c0c0c"), headgear = helmet(Color("#121418"), false, true),
				elbowPad = true, holster = true, bulk = 1.4, mask = Color("#15161a"), handset = true,
			}, true)
		"knifeman":
			var kc: Color = Color(extra["color"]) if extra.get("color") else Color("#7a5a3a")
			look.merge({
				shirt = kc, sleeves = "long", pants = Color("#1a2238"), boots = Color("#0a0a0a"), headgear = hood(Paint.shade(kc, -0.15)),
				torsoDetail = func(g: VecCanvas, P: Callable, _G: Rig) -> void:
					g.fill_style = Paint.rgba(0, 0, 0, 0.22)
					_patch(g, P, -2.0, 6.0, 6.0, 11.0),
			}, true)
		"gunman":
			var gc: Color = Color(extra["color"]) if extra.get("color") else Color("#3a4858")
			look.merge({
				shirt = gc, sleeves = "long", pants = Color("#22242a"), boots = Color("#0e0e0e"), gloves = Color("#1a1a1a"),
				headgear = cap(Color(extra["cap"]) if extra.get("cap") else Color("#1f1f1f"), Color("#0e0e0e")),
			}, true)
		_:
			var shirt3: Color = Color(extra["jacket"]) if extra.get("jacket") else Color(CAMO[(seed >> 2) % CAMO.size()])
			var hv3 := (seed >> 7) % 10
			var lid: Color = Color(extra["helmet"]) if extra.get("helmet") else Color(["#3a4628", "#4a4a34", "#2e3626"][(seed >> 11) % 3])
			var hg3: Callable
			if hv3 < 6:
				hg3 = helmet(lid, ((seed >> 5) & 3) == 0, ((seed >> 5) & 3) == 1)
			elif hv3 == 6:
				hg3 = boonie(Color("#5a5e40"))
			elif hv3 == 7:
				hg3 = cap(Paint.shade(shirt3, -0.2), Color("#1a1a14"))
			elif hv3 == 8:
				hg3 = beanie(Color("#2a2e24"))
			else:
				hg3 = hair_cut(hair, "short")
			look.merge({
				shirt = shirt3, sleeve = shirt3, sleeves = "short" if ((seed >> 9) & 3) == 0 else "long",
				pants = Paint.shade(shirt3, -0.15),
				vest = Color(["#3e4632", "#4a4430", "#2a2c26"][(seed >> 13) % 3]), kneePad = Color("#2a3022"),
				gloves = Color("#262a20") if (seed >> 10) & 1 else null,
				torsoDetail = camo(shirt3), patch = Color("#56683a"),
				mask = Color("#2a2a26") if ((seed >> 14) & 7) == 0 else null,
				eyewear = "shades" if ((seed >> 15) & 7) == 1 else null, headgear = hg3, browShade = hv3 != 9, nape = hv3 != 9 and look["nape"],
				pack = [null, "assault", "radio", "roll", null][(h2 >> 15) % 5], packCol = Paint.shade(shirt3, -0.22), holster = (h2 >> 18) % 3 == 0,
				elbowPad = (h2 >> 20) % 3 == 0, handset = (h2 >> 22) % 3 == 0, scarf = Color(["#5a5a42", "#6a5a40"][(h2 >> 24) % 2]) if (h2 >> 25) % 5 == 0 else null,
			}, true)
	return look


# ── Poses ──────────────────────────────────────────────────────────

## Walk cycle sampled at phase p in [0, 1).
static func walk_pose(p: float, o: Dictionary = {}) -> Dictionary:
	var w := p * TAU
	var stride: float = o.get("stride", 0.5)
	var knee: float = o.get("knee", 0.9)
	return {
		lean = float(o.get("lean", 0.06)) + sin(w * 2.0) * 0.02,
		head = float(o.get("head", 0.0)),
		legF = Vector2(sin(w) * stride, maxf(0.0, sin(w + 1.6)) * knee + 0.08),
		legB = Vector2(-sin(w) * stride, maxf(0.0, sin(w + 1.6 + PI)) * knee + 0.08),
		drop = absf(cos(w)) * -1.2 + 1.2,
		swing = sin(w),
	}


static func stand_pose(p: float = 0.0, o: Dictionary = {}) -> Dictionary:
	var b := sin(p * TAU)
	return {
		lean = float(o.get("lean", 0.07)) + b * 0.012,
		head = float(o.get("head", 0.0)) + b * 0.02,
		legF = o.get("legF", Vector2(0.34, 0.42)), legB = o.get("legB", Vector2(-0.3, 0.1)),
		drop = 0.4 + b * 0.4,
		swing = 0.0,
	}


## Kneeling firing position (rooftop sniper behind sandbags).
static func kneel_pose(p: float = 0.0) -> Dictionary:
	var b := sin(p * TAU)
	return {lean = 0.16 + b * 0.01, head = 0.05, legF = Vector2(1.25, 1.35), legB = Vector2(0.12, 1.62), drop = 0.3 + b * 0.3, swing = 0.0}


## Dodge roll: tucked into a ball, knees to the chest, back rounded.
static func roll_pose() -> Dictionary:
	return {lean = 0.95, head = 0.55, legF = Vector2(2.0, 2.4), legB = Vector2(1.7, 2.5), drop = 2.0, swing = 0.0}


## Relaxed pose used for corpses (rendered rotated onto the ground).
static func corpse_pose() -> Dictionary:
	return {lean = 0.0, head = 0.12, legF = Vector2(0.1, 0.16), legB = Vector2(-0.06, 0.04), drop = 0.0, swing = 0.0}
