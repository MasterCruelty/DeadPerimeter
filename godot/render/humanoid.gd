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
	## Where the arm starts; INF = the rig's shoulder.
	var root: Vector2 = Vector2.INF

	func from(G: Rig) -> Vector2:
		return G.shoulder if root == Vector2.INF else root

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
	var arm := Arm.of(s + Vector2(cos(ang), sin(ang)) * l1, s + dv)
	arm.root = s
	return arm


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
	var shin: Array[Vector3] = [Vector3(L.knee.x, L.knee.y, 3.0 * k), Vector3(calf.x, calf.y, 3.05 * k), Vector3(L.ankle.x, L.ankle.y, 2.2 * k if k < 1.1 else 1.2 + k)]
	if not boots:
		_foot(T, L, look, back, skin)
	var dt := Paint.contour(T, thigh)
	var ds := Paint.contour(T, shin)
	for i in 2:
		Paint.limb(T, shin[i].x, shin[i].y, shin[i].z, shin[i + 1].x, shin[i + 1].y, shin[i + 1].z, skin if bare or (i == 1 and not boots and look.get("ripPants", false)) else pants, false, ds[i])
	if bare:
		# Shorts end above the knee with a loose hem.
		var hem := hip.lerp(L.knee, 0.8)
		Paint.limb(T, mid.x, mid.y, 3.6 * k, L.knee.x, L.knee.y, 3.0 * k, skin, false)
		Paint.limb(T, hip.x, hip.y, 4.5 * k, hem.x, hem.y, 4.1 * k, pants, false)
	else:
		for i in 2:
			Paint.limb(T, thigh[i].x, thigh[i].y, thigh[i].z, thigh[i + 1].x, thigh[i + 1].y, thigh[i + 1].z, pants, false, dt[i])
		# The more the knee bends, the deeper the creases behind it.
		var bend := clampf(absf(th.angle_to(sh)) / 1.2, 0.0, 1.0)
		Paint.folds(T, hip.lerp(L.knee, 0.26), th, 3.6 * k, pants, 2, 1.8)
		Paint.folds(T, L.knee.lerp(L.ankle, 0.66), sh, 2.5 * k, pants, 2, 1.4)
		_leg_cloth(T, hip, L, look, pants, k, back, bend)
	if look.get("ripPants", false):
		_torn_trousers(T, L, look, skin, sh, sf, k, back)
	if look.get("kneePad") != null and not back:
		var kp := _c(look, "kneePad")
		var c := L.knee + (tf + sf).normalized() * 1.3 * k
		Paint.plate(T, [c - th * 2.7 - tf * 1.2, _q(c - th * 2.9 + tf * 1.6, c + tf * 1.9), _q(c + sh * 2.9 + sf * 1.6, c + sh * 2.7 - sf * 1.2)], kp, 3.4)
		for o: float in [-1.3, 1.0]:
			Paint.line(T, [c - tf * 1.6 + th * o, c - tf * 4.6 + th * (o + 0.2)] as Array[Vector2], Color(Paint.shade(kp, -0.45), 0.95), 0.75)
		# Hard cap on the pad, scraped.
		Paint.plate(T, [c - th * 1.4 + tf * 0.2, _q(c - th * 1.4 + tf * 1.6, c + tf * 1.5), _q(c + sh * 1.6 + sf * 1.3, c + sh * 1.4 + sf * 0.1)], Paint.shade(kp, 0.14), 4.2, 0.3)
		Paint.line(T, [c - th * 0.7 + tf * 0.9, c + sh * 0.6 + sf * 0.8] as Array[Vector2], Color(Paint.shade(kp, 0.6), 0.6), 0.35)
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


## Seam, thigh pocket, creases fanning from the back of the knee, and
## the dirt a leg picks up near the ground.
static func _leg_cloth(T: VecCanvas, hip: Vector2, L: Leg, look: Dictionary, pants: Color, k: float, back: bool, bend: float) -> void:
	var th := (L.knee - hip).normalized()
	var sh := (L.ankle - L.knee).normalized()
	var tf := Vector2(th.y, -th.x)
	var sf := Vector2(sh.y, -sh.x)
	Paint.detail(T, func(g: VecCanvas) -> void:
		var pit := L.knee - (tf + sf).normalized() * 2.5 * k
		for i in 3:
			var d := (th * (i - 1) * 1.5 + (tf + sf).normalized() * (2.4 + 1.8 * bend)) * k
			_curve(g, pit, pit + d * 0.5 + th * 0.5, pit + d, Color(Paint.shade(pants, -0.6), 0.3 + 0.4 * bend), 0.6)
		if look.get("jeans", false):
			# Worn pale down the thigh, one knee patched in tartan.
			var w0 := hip.lerp(L.knee, 0.2) + tf * 1.6 * k
			var w1 := hip.lerp(L.knee, 0.86) + tf * 1.4 * k
			_curve(g, w0, w0.lerp(w1, 0.5) + tf * 0.7, w1, Color(Paint.shade(pants, 0.45), 0.35), 2.0 * k)
			if not back and look.get("jeanPatch") != null:
				var c := hip.lerp(L.knee, 0.52) - tf * 0.8 * k
				_fill(g, [c - th * 2.2 - tf * 1.9, c - th * 2.0 + tf * 1.7, c + th * 2.0 + tf * 1.6, c + th * 2.2 - tf * 1.7], look["jeanPatch"])
				g.stroke_style = Color("#d0c096", 0.55)
				g.line_width = 0.45
				for o: float in [-0.9, 0.7]:
					_seg(g, c + th * o * 1.4 - tf * 1.7, c + th * o * 1.4 + tf * 1.6)
					_seg(g, c - th * 2.0 + tf * o, c + th * 2.0 + tf * o)
		if not back:
			# Double-stitched side seam.
			var a := hip + th * 1.0 - tf * 0.5
			var b := L.knee - tf * 0.3 - th * 1.0
			_curve(g, a, a.lerp(b, 0.5) - tf * 0.5, b, Color(Paint.shade(pants, -0.5), 0.4), 0.35)
		var foot := L.ankle
		g.fill_style = g.linear_gradient(foot.x, foot.y, foot.x - sh.x * 9.0, foot.y - sh.y * 9.0).add_stop(0.0, Paint.rgba(38, 28, 16, 0.6)).add_stop(1.0, Paint.rgba(38, 28, 16, 0.0))
		g.begin_path()
		for q: Vector2 in [foot - sf * 2.0 * k, foot + sf * 2.0 * k, L.knee.lerp(foot, 0.3) + sf * 2.6 * k, L.knee.lerp(foot, 0.3) - sf * 3.2 * k]:
			g.line_to(q.x, q.y)
		g.fill())
	if look.get("cargo", false) and not back and not look.get("holster", false):
		var c := hip.lerp(L.knee, 0.56) - tf * 0.5 * k
		Paint.plate(T, [c - th * 2.2 - tf * 2.1, c - th * 2.2 + tf * 2.0, c + th * 2.4 + tf * 1.9, c + th * 2.4 - tf * 2.0], Paint.shade(pants, -0.06), 1.4, 0.35)
		Paint.plate(T, [c - th * 2.5 - tf * 2.3, c - th * 2.5 + tf * 2.2, c - th * 0.7 + tf * 2.2, c - th * 0.7 - tf * 2.3], Paint.shade(pants, 0.05), 1.8, 0.35)


## Boot or bare foot, set on the leg's foot angle.
static func _foot(T: VecCanvas, L: Leg, look: Dictionary, back: bool, skin: Color) -> void:
	var fa := L.shin if L.foot == INF else L.foot
	var lk: float = look.get("limbK", 1.0)
	# Boots grow less than the leg in them; bare feet keep up with it.
	var k := lk * 0.98 if look.get("barefoot", false) and lk > 1.3 else 0.5 + 0.5 * lk
	var f := Vector2(cos(fa), -sin(fa)) * k
	var a := L.ankle
	var n := Vector2(-f.y, f.x)   # sole normal (down)
	if look.get("barefoot", false):
		# Heel, arch, ball, and the toes one behind the other.
		Paint.shape(T, [a - f * 1.6 - n * 2.2, a - n * 2.4 + f * 1.3, _q(a + f * 3.0 - n * 1.0, a + f * 5.4 - n * 0.1),
			_q(a + f * 6.6 + n * 0.4, a + f * 6.2 + n * 1.8), a + f * 4.0 + n * 1.9, _q(a + f * 1.6 + n * 1.0, a - f * 0.4 + n * 1.8), a - f * 2.4 + n * 1.9, _q(a - f * 3.6 + n * 0.4, a - f * 1.6 - n * 2.2)], Paint.shade(skin, -0.1))
		for i in 3:
			var t := a + f * (6.4 - i * 0.75) + n * (1.2 - i * 0.55)
			Paint.blob(T, t.x, t.y, 0.85 * k, 0.7 * k, 0.0, Paint.shade(skin, -0.04 - i * 0.08), false, i == 0)
			Paint.line(T, [t + f * 0.35 - n * 0.2, t + f * 0.75] as Array[Vector2], Color("#2a2018"), 0.5 * k)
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
		# Tread cut into the sole.
		g.stroke_style = Paint.rgba(0, 0, 0, 0.7)
		for i in 4:
			var tr := a + f * (2.0 + i * 1.3) + n * 1.5
			_seg(g, tr, tr + n * 0.55)
		# Tongue, crossed laces, the seam of the toe cap and its scuffs.
		g.stroke_style = Color(Paint.shade(boot, -0.6), 0.9)
		g.line_width = 0.45
		_curve(g, top + sf * 1.2, a + sf * 1.0 - sh * 1.2, a + f * 3.2 - n * 0.7, Color(Paint.shade(boot, -0.6), 0.9), 0.45)
		_curve(g, a + f * 4.7 - n * 1.3, a + f * 5.5, a + f * 4.8 + n * 0.8, Color(Paint.shade(boot, -0.6), 0.8), 0.4)
		_curve(g, a - f * 2.6 - n * 0.6, a - f * 1.4 - n * 0.7, a - f * 0.8 + n * 0.8, Color(Paint.shade(boot, -0.6), 0.7), 0.4)
		g.stroke_style = Color("#a89878", 0.75) if not back else Color("#7a6c54", 0.7)
		g.line_width = 0.4
		for i in 4:
			var t := a - sh * (3.9 - i * 1.35) + sf * 2.35 + f * (0.4 * i if i > 1 else 0.0)
			_seg(g, t, t - sf * 1.3 + sh * (0.7 if i % 2 else -0.2))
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
		"tank":
			# Firefighter's air bottle on its frame.
			Paint.shape(T, [P.call(-6.6, 3.6), Vector4((P.call(-6.6, 21.0) as Vector2).x, (P.call(-6.6, 21.0) as Vector2).y, (P.call(-9.4, 21.4) as Vector2).x, (P.call(-9.4, 21.4) as Vector2).y), _q(P.call(-12.6, 21.0), P.call(-12.6, 17.0)), P.call(-12.4, 5.0), _q(P.call(-10.0, 2.4), P.call(-6.6, 3.6))], col)
			for u: float in [8.0, 15.0]:
				Paint.line(T, [P.call(-6.4, u), P.call(-12.6, u)] as Array[Vector2], Color("#1a1a16"), 1.3)
			Paint.line(T, [P.call(-9.4, 21.2), P.call(-9.6, 23.4)] as Array[Vector2], Color("#5a5e62"), 1.6)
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
		"medkit":
			Paint.shape(T, [P.call(-6.0, 5.0), P.call(-6.0, 19.0), _q(P.call(-9.0, 20.4), P.call(-12.4, 18.4)), P.call(-12.6, 5.4)], Color("#8a8468"))
			Paint.line(T, [P.call(-6.4, 14.8), P.call(-12.4, 14.6)] as Array[Vector2], Paint.INNER, 0.7)
			Paint.plate(T, [P.call(-7.0, 6.4), P.call(-7.0, 13.2), P.call(-12.0, 13.2), P.call(-12.0, 6.4)], Color("#d2cdbc"), 5.5, 0.5)
			Paint.line(T, [P.call(-9.5, 7.6), P.call(-9.5, 12.0)] as Array[Vector2], Color("#b4281f"), 1.2)
			Paint.line(T, [P.call(-7.8, 9.8), P.call(-11.2, 9.8)] as Array[Vector2], Color("#b4281f"), 1.2)
		"tools":
			# A shovel through the straps, a bag of tools under it.
			Paint.line(T, [P.call(-9.6, 0.0), P.call(-10.6, 27.0)] as Array[Vector2], Paint.OUTLINE, 2.2)
			Paint.line(T, [P.call(-9.6, 0.0), P.call(-10.6, 27.0)] as Array[Vector2], Color("#8a6a42"), 1.2)
			Paint.plate(T, [P.call(-7.8, 25.0), P.call(-8.0, 31.0), _q(P.call(-10.6, 35.4), P.call(-13.4, 31.0)), P.call(-13.2, 25.0)], Color("#6e767a"), 6.0, 0.6)
			Paint.shape(T, [P.call(-6.0, 4.6), P.call(-6.0, 17.0), P.call(-12.6, 16.6), P.call(-12.8, 5.0)], Color("#6a5434"))
			for u: float in [8.4, 12.8]:
				Paint.line(T, [P.call(-6.2, u), P.call(-12.6, u)] as Array[Vector2], Color("#231a10"), 1.1)
			Paint.line(T, [P.call(-7.8, 16.4), P.call(-7.4, 21.0)] as Array[Vector2], Color("#b8bcbe"), 1.2)
		"ammo":
			# Belt box, the belt over its lip.
			Paint.shape(T, [P.call(-6.0, 4.0), P.call(-6.0, 17.6), P.call(-13.2, 17.4), P.call(-13.4, 4.4)], Color("#4a5236"))
			Paint.plate(T, [P.call(-5.6, 16.4), P.call(-5.6, 19.0), P.call(-13.6, 18.8), P.call(-13.6, 16.2)], Color("#3a4129"), 6.0, 0.5)
			Paint.line(T, [P.call(-7.4, 11.0), P.call(-11.8, 11.0)] as Array[Vector2], Color("#d0b458", 0.9), 0.9)
			for i in 5:
				Paint.line(T, [P.call(-6.6 - i * 1.4, 18.6), P.call(-6.6 - i * 1.4, 21.4 - 0.3 * i)] as Array[Vector2], Color("#c89a44"), 0.9)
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
			_curve(g, c0, c1, c2, Paint.rgba(0, 0, 0, 0.3), 0.75)
			var lip := G.up * -0.6
			_curve(g, c0 + lip, c1 + lip, c2 + lip, Color(Paint.shade(shirt, 0.35), 0.3), 0.45)
		if look.get("placket", false):
			_shirt_front(g, P, shirt)
		# Shade under the arm and along the back.
		var s0: Vector2 = P.call(-8.0, 10.0)
		var s1: Vector2 = P.call(1.0, 10.0)
		g.fill_style = g.linear_gradient(s0.x, s0.y, s1.x, s1.y).add_stop(0.0, Paint.rgba(0, 0, 0, 0.34)).add_stop(1.0, Paint.rgba(0, 0, 0, 0.0))
		g.fill_rect(s0.x - 14.0, s0.y - 18.0, 26.0, 36.0))
	if look.get("vest") != null:
		_paint_carrier(T, G, look)
	if look.get("gear", "") != "":
		_paint_gear(T, G, look)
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
		if look.get("beltKit", false):
			# Bottle and a small pouch hanging at the hip.
			var bk2: float = look.get("bulk", 0.0) * 0.7
			Paint.shape(T, [P.call(-6.2 - bk2, 2.6), P.call(-2.9 - bk2, 2.6), _q(P.call(-2.5 - bk2, -2.0), P.call(-3.2 - bk2, -2.8)), _q(P.call(-5.0 - bk2, -3.4), P.call(-6.2 - bk2, -2.4))], Paint.shade(_c(look, "packCol") if look.has("packCol") else shirt, 0.08))
			Paint.line(T, [P.call(-6.1 - bk2, 0.6), P.call(-2.8 - bk2, 0.6)] as Array[Vector2], Paint.INNER, 0.7)
			Paint.line(T, [P.call(-4.5 - bk2, 2.6), P.call(-4.6 - bk2, -2.6)] as Array[Vector2], Paint.INNER, 0.5)
	T.z = 0.0


## Collar, scarf: they stand in front of the neck, so they are painted
## after it (paint_neck).
static func paint_collar(T: VecCanvas, G: Rig, look: Dictionary) -> void:
	var P := func(v: float, u: float) -> Vector2: return torso_point(G, v, u)
	if look.get("collar", true):
		var shirt := _c(look, "shirt")
		T.z = 6.0
		# Stand of the collar round the nape, its wing open at the throat.
		Paint.plate(T, [P.call(-4.6, 20.2), _q(P.call(-4.9, 23.4), P.call(-4.0, 25.4)), _q(P.call(-1.6, 24.2), P.call(0.8, 22.8)), P.call(3.8, 21.4), P.call(3.8, 19.2), _q(P.call(0.0, 19.6), P.call(-4.6, 20.2))], Paint.shade(shirt, -0.1), 6.0, 0.45)
		Paint.plate(T, [P.call(0.4, 22.9), P.call(3.9, 21.5), P.call(5.6, 18.2), P.call(3.0, 17.8), P.call(1.4, 19.8)], Paint.shade(shirt, 0.08), 6.6, 0.4)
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


## Shirt or jacket front: placket with buttons, breast pocket, hem.
static func _shirt_front(g: VecCanvas, P: Callable, col: Color) -> void:
	var dk := Color(Paint.shade(col, -0.55), 0.65)
	_curve(g, P.call(4.6, 20.4), P.call(6.6, 12.0), P.call(5.2, 1.0), dk, 0.6)
	_curve(g, P.call(5.8, 19.4), P.call(7.6, 12.0), P.call(6.2, 1.0), Color(Paint.shade(col, 0.3), 0.35), 0.5)
	g.fill_style = Color(Paint.shade(col, 0.5), 0.8)
	for u: float in [16.6, 12.8, 9.0, 5.4]:
		var b: Vector2 = P.call(6.0, u)
		g.begin_path()
		g.arc(b.x, b.y, 0.38, 0.0, TAU)
		g.fill()
	_fill(g, [P.call(0.6, 15.6), P.call(4.4, 15.4), P.call(4.5, 11.4), P.call(2.6, 10.8), P.call(0.8, 11.5)], Color(Paint.shade(col, -0.12), 0.8))
	g.stroke_style = dk
	g.line_width = 0.4
	g.stroke()
	_seg(g, P.call(0.6, 14.2), P.call(4.4, 14.0))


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
	Paint.detail(T, func(g: VecCanvas) -> void:
		# Buckle and slack of the side strap; stitching round the plate.
		g.fill_style = Color("#14140f")
		var b0: Vector2 = P.call(0.6, 9.4)
		g.fill_rect(b0.x - 0.9, b0.y - 1.0, 1.8, 2.0)
		_curve(g, P.call(-0.4, 9.4), P.call(-2.6, 9.0), P.call(-6.8 - bulk, 9.8), Paint.rgba(0, 0, 0, 0.45), 1.0)
		_curve(g, P.call(5.0 + chest * 0.5, 18.4), P.call(7.6 + chest, 16.4), P.call(8.0 + chest, 11.0), Color(Paint.shade(vest, 0.45), 0.4), 0.35)
		# Name tape.
		_fill(g, [P.call(2.7, 16.4), P.call(6.9 + chest, 16.4), P.call(7.1 + chest, 14.9), P.call(2.7, 14.9)], Color(Paint.mix(vest, Color("#b0a47c"), 0.55), 0.95))
		g.stroke_style = Paint.rgba(20, 18, 12, 0.8)
		g.line_width = 0.5
		_seg(g, P.call(3.4, 15.6), P.call(6.0 + chest, 15.6)))
	var pc := Paint.shade(vest, -0.08)
	match str(look.get("kit", "mags")):
		"nades":
			# One magazine pouch and two round grenades.
			_pouch(T, P, 1.4 + chest * 0.7, 3.2, 5.2, 10.6, pc, vest)
			for i in 2:
				var c: Vector2 = P.call(6.2 + chest + i * 0.5, 6.6 + i * 3.7)
				Paint.blob(T, c.x, c.y, 1.7, 1.9, 0.0, Color("#3e4a2a"))
				Paint.line(T, [c + Vector2(-0.8, -1.9), c + Vector2(0.9, -2.2), c + Vector2(1.5, -0.8)] as Array[Vector2], Color("#8a8c84"), 0.7)
		"medic":
			_pouch(T, P, 1.4 + chest * 0.7, 6.6, 4.8, 11.4, Color("#5a5240"), Color("#6a6048"))
			Paint.detail(T, func(g: VecCanvas) -> void:
				var c: Vector2 = P.call(4.8 + chest * 0.7, 7.0)
				g.fill_style = Color("#2e6a44")
				g.begin_path()
				g.arc(c.x, c.y, 1.75, 0.0, TAU)
				g.fill()
				g.fill_style = Color("#e6e2d4")
				g.fill_rect(c.x - 0.4, c.y - 1.2, 0.8, 2.4)
				g.fill_rect(c.x - 1.2, c.y - 0.4, 2.4, 0.8))
		"shells":
			# A bandolier of shotgun shells across the chest.
			for i in 7:
				var t := i / 6.0
				var c: Vector2 = P.call(lerpf(-3.0, 8.2 + chest, t), lerpf(16.4, 6.6, t))
				Paint.plate(T, [c + Vector2(-0.8, -1.3), c + Vector2(0.8, -1.3), c + Vector2(0.8, 1.3), c + Vector2(-0.8, 1.3)], Color("#8a2a1c"), 9.0, 0.35)
				Paint.line(T, [c + Vector2(-0.5, 1.0), c + Vector2(0.5, 1.0)] as Array[Vector2], Color("#d0a048"), 0.7)
		_:
			for i in 2:
				_pouch(T, P, 1.6 + i * 3.5 + chest * 0.7, 3.2, 5.2, 10.6, pc, vest)
	if look.get("handset", false):
		var h: Vector2 = P.call(3.4, 17.4)
		Paint.line(T, [h, h + Vector2(-1.6, 3.0), P.call(-5.0, 14.0)] as Array[Vector2], Color("#15160f"), 0.6)
		Paint.plate(T, [P.call(2.4, 13.6), P.call(5.0, 13.8), P.call(5.0, 17.8), P.call(2.4, 17.6)], Color("#20221e"), 9.0)
	T.z = 0.0


## A pouch with its flap, a snap and the shadow under the flap.
static func _pouch(T: VecCanvas, P: Callable, v0: float, w: float, u0: float, u1: float, col: Color, flap: Color) -> void:
	Paint.plate(T, [P.call(v0, u0), P.call(v0 + w, u0), P.call(v0 + w + 0.2, u1), P.call(v0 + 0.1, u1)], col, 9.0)
	var m := u1 - (u1 - u0) * 0.38
	Paint.plate(T, [P.call(v0 - 0.1, m), P.call(v0 + w * 0.5, m - 0.6), P.call(v0 + w + 0.3, m), P.call(v0 + w + 0.3, u1 + 0.3), P.call(v0, u1 + 0.3)], Paint.shade(flap, 0.1), 9.5)
	Paint.detail(T, func(g: VecCanvas) -> void:
		var c: Vector2 = P.call(v0 + w * 0.5, m + 0.4)
		g.fill_style = Color("#15150f")
		g.begin_path()
		g.arc(c.x, c.y, 0.42, 0.0, TAU)
		g.fill())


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
	if look.get("dead", false):
		# A skull with skin on it: brow over a pit, no nose, bared gums, the
		# cheek gone behind them. Without its jaw it ends at the upper teeth.
		var top := [p.call(-0.56, 0.52), _q(p.call(-1.14, 0.36), p.call(-1.06, -0.24)), _q(p.call(-1.0, -1.08), p.call(0.0, -1.1)),
			_q(p.call(0.84, -1.08), p.call(0.98, -0.46)), _q(p.call(1.04, -0.32), p.call(0.86, -0.22)), _q(p.call(0.82, 0.02), p.call(1.0, 0.14)), p.call(0.88, 0.3), _q(p.call(1.06, 0.36), p.call(1.06, 0.56))]
		if look.get("nojaw", false):
			return top + [p.call(0.6, 0.66), _q(p.call(0.3, 0.6), p.call(0.1, 0.84)), p.call(-0.26, 0.8)]
		return top + [p.call(0.94, 0.6), p.call(1.0 - drop * 0.35, 0.72 + drop), _q(p.call(1.02 * jaw - drop * 0.5, 1.06 + drop), p.call(0.66 - drop * 0.4, 1.1 + drop)), _q(p.call(0.3, 1.06 + drop * 0.7), p.call(-0.14, 0.62 + drop * 0.2))]
	return [
		p.call(-0.5, 0.86), _q(p.call(-1.12, 0.5), p.call(-1.02, -0.18)), _q(p.call(-0.98, -1.04), p.call(0.02, -1.07)),
		_q(p.call(0.78, -1.04), p.call(0.9, -0.42)), _q(p.call(0.98, -0.3), p.call(0.88, -0.08)),
		_q(p.call(1.02, 0.1), p.call(0.93 + 0.25 * nose, 0.27)), p.call(0.93, 0.38), p.call(0.99, 0.52), p.call(0.92, 0.6), p.call(0.96 - drop * 0.3, 0.7 + drop),
		_q(p.call(0.92 + 0.06 * jaw - drop * 0.4, 1.02 + drop), p.call(0.64 - drop * 0.4, 1.08 + drop)), _q(p.call(0.18, 1.08 * minf(jaw, 1.05) + drop * 0.5), p.call(-0.12, 0.72)),
	]


## Head: neck, profile, face, then headgear from the look.
static func paint_head(T: VecCanvas, G: Rig, look: Dictionary, expr: Dictionary = {}) -> void:
	paint_neck(T, G, look)
	paint_collar(T, G, look)
	if not look.has("key"):
		paint_skull(T, G, look, expr)
		return
	T.save()
	T.translate(G.head_c.x, G.head_c.y)
	T.rotate(G.head_ang)
	T.stamp("skull|%s|%s|%s" % [look["key"], look.get("nojaw", false), expr], func(g: VecCanvas) -> void:
		var H := Rig.new()
		H.d = G.d
		paint_skull(g, H, look, expr))
	T.restore()


static func paint_neck(T: VecCanvas, G: Rig, look: Dictionary) -> void:
	var h := G.head_c
	var R: float = G.d["headR"]
	var a := G.head_ang
	var skin := _c(look, "skin")
	var neck_col: Color = look.get("neckCol", skin)
	var nk: float = look.get("neckK", 1.0)
	T.z = 3.5
	Paint.limb(T, G.neck.x - 0.4, G.neck.y + 1.6, 2.9 * nk, h.x - sin(a) * R * 0.5 - 1.2, h.y + cos(a) * R * 0.5, 2.6 * nk, Paint.shade(neck_col, -0.18))
	# The tendon that turns the head, and the jaw's shadow.
	Paint.line(T, [Vector2(h.x - sin(a) * R * 0.4 - 2.2, h.y + cos(a) * R * 0.7), G.neck + Vector2(1.4, -0.6)] as Array[Vector2], Color(Paint.shade(neck_col, -0.6), 0.45), 0.7)
	T.z = 0.0


## The head without its neck: the part People keeps as a frame of its own
## (one per mood) and turns live.
static func paint_skull(T: VecCanvas, G: Rig, look: Dictionary, expr: Dictionary = {}) -> void:
	var h := G.head_c
	var R: float = G.d["headR"]
	var a := G.head_ang
	var skin := _c(look, "skin")
	if expr.get("mood", "") == "shout":
		look = look.merged({jawDrop = float(look.get("jawDrop", 0.0)) + 0.12}, true)
	elif look.get("dead", false):
		look = look.merged({jawDrop = float(look.get("jawDrop", 0.0)) + 0.32 * float(expr.get("open", 0.3))}, true)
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
		# Ear: rim, hollow, lobe.
		_fill(g, [Vector2(-R * 0.3, R * 0.3), _q(Vector2(-R * 0.48, -R * 0.24), Vector2(-R * 0.16, -R * 0.24)), _q(Vector2(R * 0.04, -R * 0.18), Vector2(-R * 0.06, R * 0.1)), _q(Vector2(-R * 0.1, R * 0.42), Vector2(-R * 0.3, R * 0.3))], Paint.shade(skin, -0.08))
		g.stroke_style = Color(Paint.shade(skin, -0.6), 0.8)
		g.line_width = R * 0.06
		g.stroke()
		_curve(g, Vector2(-R * 0.28, 0.0), Vector2(-R * 0.22, -R * 0.18), Vector2(-R * 0.1, -R * 0.08), Color(Paint.shade(skin, -0.65), 0.75), R * 0.07)
		_curve(g, Vector2(-R * 0.1, -R * 0.08), Vector2(-R * 0.1, R * 0.08), Vector2(-R * 0.22, R * 0.14), Color(Paint.shade(skin, -0.65), 0.6), R * 0.06)
		var face: Variant = look.get("face")
		if face is Callable:
			(face as Callable).call(g, R, expr)
		else:
			_paint_face(g, R, look, skin, expr)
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
			match str(look.get("print", "")):
				"teeth":
					# A jaw painted on the cloth.
					var bone := Color("#d8d0b8", 0.9)
					_fill(g, [Vector2(0.2, 0.42) * R, _q(Vector2(0.7, 0.36) * R, Vector2(1.08, 0.3) * R), Vector2(1.05, 0.72) * R, _q(Vector2(0.7, 0.84) * R, Vector2(0.24, 0.8) * R)], bone)
					g.stroke_style = Color("#14100c", 0.9)
					g.line_width = R * 0.06
					_curve(g, Vector2(0.2, 0.62) * R, Vector2(0.66, 0.6) * R, Vector2(1.08, 0.5) * R, Color("#14100c", 0.9), R * 0.08)
					for i in 5:
						_seg(g, Vector2(0.34 + i * 0.15, 0.4 - i * 0.02) * R, Vector2(0.36 + i * 0.145, 0.8 - i * 0.03) * R)
				"stripe":
					_curve(g, Vector2(-0.4, 0.5) * R, Vector2(0.4, 0.62) * R, Vector2(1.08, 0.44) * R, Color("#d0c8b0", 0.75), R * 0.13)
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


## Moods a face can have (the frames of People.head_frame): what the
## brow, the lids and the mouth do.
const MOODS := ["calm", "aim", "shout", "shut", "blink"]


## Fills a closed path of points (as Paint.path) in one colour.
static func _fill(g: VecCanvas, pts: Array, col: Color) -> void:
	Paint.path(g, pts)
	g.fill_style = col
	g.fill()


static func _curve(g: VecCanvas, a: Vector2, c: Vector2, b: Vector2, col: Color, w: float) -> void:
	g.stroke_style = col
	g.line_width = w
	g.line_cap = "round"
	g.begin_path()
	g.move_to(a.x, a.y)
	g.quad_to(c.x, c.y, b.x, b.y)
	g.stroke()


## A face in profile: planes of light, eye, brow, nose, mouth, then what
## the person carries on it (beard, age, scars, paint, a plaster).
static func _paint_face(g: VecCanvas, R: float, look: Dictionary, skin: Color, expr: Dictionary = {}) -> void:
	var hair: Color = look.get("hair", Color("#2a1a10"))
	var mood: String = expr.get("mood", "calm")
	var soft: bool = look.get("soft", false)
	var age: int = look.get("age", 0)
	var dk := Paint.shade(skin, -0.6)
	var lt := Paint.shade(skin, 0.34)
	var nose: float = look.get("nose", 1.0)
	var p := func(x: float, y: float) -> Vector2: return Vector2(x * R, y * R)
	var q := func(cx: float, cy: float, x: float, y: float) -> Vector4: return Vector4(cx * R, cy * R, x * R, y * R)
	# Hollow of the cheek under a lit cheekbone, a warm nose and cheek.
	_fill(g, [p.call(0.06, 0.34), q.call(0.36, 0.3, 0.62, 0.44), q.call(0.6, 0.66, 0.42, 0.84), q.call(0.16, 0.76, 0.06, 0.34)], Color(dk, 0.14 if soft else 0.24))
	_fill(g, [p.call(0.2, 0.2), q.call(0.5, 0.02, 0.84, 0.18), q.call(0.6, 0.36, 0.2, 0.2)], Color(lt, 0.42))
	_fill(g, [p.call(0.5, 0.3), q.call(0.6, 0.12, 0.82, 0.24), q.call(0.76, 0.44, 0.5, 0.3)], Color(0.72, 0.2, 0.12, 0.2 if soft else 0.14))
	_curve(g, p.call(0.9, -0.12), p.call(0.98, 0.02), p.call(0.9 + 0.2 * nose, 0.22), Color(lt, 0.7), R * 0.075)
	# Under the nose and the lip, and the jaw's edge.
	_fill(g, [p.call(0.86, 0.36), p.call(0.92 + 0.2 * nose, 0.31), p.call(0.97, 0.42), p.call(0.84, 0.48)], Color(dk, 0.5))
	_curve(g, p.call(-0.16, 0.5), p.call(0.02, 0.94), p.call(0.56, 0.98), Color(dk, 0.18 if soft else 0.34), R * 0.09)
	if look.get("beard") != null:
		_paint_beard(g, R, look["beard"], look.get("beardStyle", 0))
	elif look.get("stubble", false):
		_fill(g, [p.call(-0.1, 0.4), q.call(0.12, 0.74, 0.5, 0.56), q.call(0.8, 0.42, 0.97, 0.46), p.call(0.93, 0.92), q.call(0.5, 1.2, -0.08, 0.76)], Color(hair, 0.3))
		g.stroke_style = Color(Paint.shade(hair, -0.3), 0.55)
		g.line_width = R * 0.045
		for i in 9:
			var c: Vector2 = p.call(0.1 + (i % 5) * 0.18 + (i / 5) * 0.07, 0.74 + (i / 5) * 0.17)
			_seg(g, c, c + Vector2(0.03, 0.08) * R)
	if age > 0:
		# Crow's feet, the fold from nose to mouth, a lined brow.
		_curve(g, p.call(0.74, 0.36), p.call(0.62, 0.46), p.call(0.6, 0.64), Color(dk, 0.6), R * 0.06)
		_seg(g, p.call(0.36, -0.12), p.call(0.22, -0.18))
		_seg(g, p.call(0.36, -0.06), p.call(0.24, -0.02))
		if age > 1:
			_curve(g, p.call(0.5, 0.04), p.call(0.62, 0.1), p.call(0.8, 0.04), Color(dk, 0.55), R * 0.055)
			for y: float in [-0.62, -0.74]:
				_curve(g, p.call(0.44, y), p.call(0.64, y - 0.05), p.call(0.84, y + 0.04), Color(dk, 0.45), R * 0.05)
	match str(look.get("paint", "")):
		# Face paint: two slanted bands, or a dark half.
		"bands":
			_fill(g, [p.call(0.1, 0.06), p.call(0.94, 0.02), p.call(0.92, 0.12), p.call(0.1, 0.22)], Color("#1c2416", 0.8))
			_fill(g, [p.call(0.14, 0.36), p.call(0.84, 0.46), p.call(0.8, 0.56), p.call(0.16, 0.5)], Color("#3a4a26", 0.75))
		"smear":
			# Red dragged across the eyes with two fingers.
			_fill(g, [p.call(-0.02, -0.26), q.call(0.5, -0.4, 1.0, -0.3), p.call(0.92, 0.0), q.call(0.5, 0.06, 0.02, 0.04)], Color("#7a1a14", 0.62))
			_fill(g, [p.call(0.16, 0.1), p.call(0.6, 0.14), p.call(0.34, 0.24)], Color("#7a1a14", 0.5))
		"half":
			_fill(g, [p.call(-0.02, -0.4), p.call(0.94, -0.44), p.call(1.0, 0.04), q.call(0.5, 0.2, 0.0, 0.1)], Color("#20281a", 0.7))
	_paint_eye(g, R, look, skin, mood)
	# Nostril and nose wing.
	_curve(g, p.call(0.8, 0.34), p.call(0.78, 0.2), p.call(0.92, 0.2), Color(dk, 0.75), R * 0.07)
	_fill(g, [p.call(0.9, 0.31), q.call(0.98, 0.24, 1.03, 0.31), q.call(0.97, 0.36, 0.9, 0.31)], Color(Paint.shade(skin, -0.82), 0.9))
	_paint_mouth(g, R, look, skin, mood)
	match int(look.get("scarKind", 0)):
		1:   # across the eye
			_curve(g, p.call(0.44, -0.62), p.call(0.5, -0.1), p.call(0.6, 0.42), Color(Paint.mix(skin, Color("#f2cabc"), 0.7), 0.95), R * 0.085)
			_seg(g, p.call(0.42, 0.06), p.call(0.62, 0.02))
		2:   # along the cheek, stitched
			_curve(g, p.call(0.08, 0.2), p.call(0.3, 0.42), p.call(0.66, 0.44), Color(Paint.mix(skin, Color("#8a3a30"), 0.6), 0.95), R * 0.08)
			for i in 3:
				var c: Vector2 = p.call(0.2 + i * 0.15, 0.3 + i * 0.05)
				_seg(g, c + Vector2(0.03, -0.08) * R, c + Vector2(-0.03, 0.09) * R)
		3:   # burnt cheek
			_fill(g, [p.call(-0.04, 0.24), q.call(0.26, 0.1, 0.44, 0.34), q.call(0.4, 0.66, 0.12, 0.72), q.call(-0.06, 0.56, -0.04, 0.24)], Color(Paint.mix(skin, Color("#a04a3c"), 0.6), 0.6))
	if look.get("plaster", false):
		_fill(g, [p.call(0.24, 0.12), p.call(0.6, 0.2), p.call(0.57, 0.36), p.call(0.21, 0.28)], Color("#d8c8a4"))
		_fill(g, [p.call(0.36, 0.15), p.call(0.47, 0.175), p.call(0.44, 0.33), p.call(0.33, 0.305)], Color("#b8a47c"))
	if look.get("grime", 0) > 0:
		# Soot wiped across the cheek, a dried cut on the brow.
		_fill(g, [p.call(-0.06, 0.06), q.call(0.2, 0.0, 0.42, 0.12), q.call(0.22, 0.2, 0.04, 0.4), q.call(-0.12, 0.3, -0.06, 0.06)], Paint.rgba(24, 18, 12, 0.3))
		if look["grime"] > 1:
			_fill(g, [p.call(0.36, -0.5), p.call(0.5, -0.46), p.call(0.46, -0.3), p.call(0.41, 0.1), p.call(0.37, -0.28)], Paint.rgba(96, 14, 10, 0.8))


static func _paint_eye(g: VecCanvas, R: float, look: Dictionary, skin: Color, mood: String) -> void:
	var hair: Color = look.get("hair", Color("#2a1a10"))
	var soft: bool = look.get("soft", false)
	var lid := Color(Paint.shade(skin, -0.82), 0.95)
	var p := func(x: float, y: float) -> Vector2: return Vector2(x * R, y * R)
	var q := func(cx: float, cy: float, x: float, y: float) -> Vector4: return Vector4(cx * R, cy * R, x * R, y * R)
	# How far the lid is up, and the slant of the brow (+ = angry).
	var up: float = {calm = 0.32, aim = 0.21, shout = 0.36, shut = 0.0}.get(mood, 0.32)
	var slant: float = {calm = 0.0, aim = 0.11, shout = 0.13, shut = 0.06}.get(mood, 0.0)
	_fill(g, [p.call(0.36, -0.2), q.call(0.62, -0.5, 0.92, -0.3), q.call(0.94, 0.0, 0.66, 0.06), q.call(0.42, 0.02, 0.36, -0.2)], Color(Paint.shade(skin, -0.55), 0.42))
	if mood == "shut" or mood == "blink":
		_curve(g, p.call(0.44, -0.12), p.call(0.64, -0.02), p.call(0.86, -0.12), lid, R * 0.1)
		_curve(g, p.call(0.4, -0.02), p.call(0.5, 0.06), p.call(0.66, 0.06), Color(lid, 0.5), R * 0.05)
	else:
		_fill(g, [p.call(0.45, -0.12), q.call(0.64, -0.12 - up, 0.87, -0.15), q.call(0.68, 0.0, 0.45, -0.12)], Color("#e6e0d4"))
		g.save()
		Paint.path(g, [p.call(0.45, -0.12), q.call(0.64, -0.12 - up, 0.87, -0.15), q.call(0.68, 0.02, 0.45, -0.12)])
		g.clip()
		g.fill_style = look.get("eyeCol", Color("#4a3018"))
		g.begin_path()
		g.arc(R * 0.72, -R * 0.15, R * 0.115, 0.0, TAU)
		g.fill()
		g.fill_style = Color("#0a0806")
		g.begin_path()
		g.arc(R * 0.735, -R * 0.15, R * 0.06, 0.0, TAU)
		g.fill()
		g.restore()
		g.fill_style = Color(1, 1, 1, 0.9)
		g.fill_rect(R * 0.735, -R * 0.215, R * 0.05, R * 0.05)
		_curve(g, p.call(0.42, -0.1), p.call(0.63, -0.14 - up), p.call(0.89, -0.17), lid, R * (0.11 if soft else 0.085))
		_curve(g, p.call(0.5, -0.05), p.call(0.66, 0.03), p.call(0.84, -0.08), Color(lid, 0.5), R * 0.045)
		if soft:
			_seg(g, p.call(0.44, -0.12), p.call(0.33, -0.22))
	var bw: float = look.get("browK", 1.0) * (0.6 if soft else 1.0)
	_fill(g, [p.call(0.32, -0.38 - slant * 0.5), q.call(0.6, -0.56 - slant * 0.3, 0.96, -0.36 + slant), p.call(0.94, -0.28 + slant), q.call(0.62, -0.56 + 0.17 * bw, 0.32, -0.38 - slant * 0.5)], Paint.shade(look.get("browCol", hair), -0.15))


static func _paint_mouth(g: VecCanvas, R: float, look: Dictionary, skin: Color, mood: String) -> void:
	var p := func(x: float, y: float) -> Vector2: return Vector2(x * R, y * R)
	var q := func(cx: float, cy: float, x: float, y: float) -> Vector4: return Vector4(cx * R, cy * R, x * R, y * R)
	var dk := Color(Paint.shade(skin, -0.78), 0.95)
	var lip: Color = look.get("lip", Paint.mix(Paint.shade(skin, -0.2), Color("#9a4038"), 0.4))
	if mood == "shout" or mood == "shut":
		var o := 0.1 if mood == "shout" else 0.0
		_fill(g, [p.call(0.54, 0.62), q.call(0.76, 0.5, 0.99, 0.54), p.call(0.95, 0.76 + o), q.call(0.7, 0.92 + o, 0.54, 0.62)], Color("#2a0a08"))
		_fill(g, [p.call(0.62, 0.58), q.call(0.8, 0.52, 0.98, 0.55), p.call(0.96, 0.63), p.call(0.64, 0.66)], Color("#e4dcc8"))
		if mood == "shut":
			_fill(g, [p.call(0.62, 0.72), p.call(0.94, 0.66), p.call(0.93, 0.74), p.call(0.68, 0.78)], Color("#d4ccb6"))
		else:
			_fill(g, [p.call(0.66, 0.8), q.call(0.8, 0.7, 0.92, 0.76), q.call(0.8, 0.88, 0.66, 0.8)], Color("#8a3430"))
		return
	var tight := mood == "aim"
	var full := 1.5 if look.get("soft", false) else 1.0
	_fill(g, [p.call(0.62, 0.63), q.call(0.8, 0.53, 1.0, 0.55), p.call(0.98, 0.61), q.call(0.8, 0.62, 0.62, 0.63)], Color(lip, 0.75))
	_fill(g, [p.call(0.64, 0.63), p.call(0.98, 0.61), q.call(0.98, 0.6 + 0.11 * full, 0.84, 0.62 + 0.1 * full), q.call(0.7, 0.7, 0.64, 0.63)], Color(Paint.shade(lip, 0.14), 0.8))
	_curve(g, p.call(0.54, 0.68 if tight else 0.65), p.call(0.78, 0.6), p.call(0.98, 0.605), dk, R * 0.075)
	if tight:
		_seg(g, p.call(0.5, 0.6), p.call(0.54, 0.72))


## Beards: full, goatee, moustache, long.
static func _paint_beard(g: VecCanvas, R: float, beard: Color, style: int) -> void:
	var p := func(x: float, y: float) -> Vector2: return Vector2(x * R, y * R)
	var q := func(cx: float, cy: float, x: float, y: float) -> Vector4: return Vector4(cx * R, cy * R, x * R, y * R)
	var hi := Color(Paint.shade(beard, 0.34), 0.7)
	var lo := Color(Paint.shade(beard, -0.5), 0.7)
	if style != 2:
		var pts: Array
		match style:
			1: pts = [p.call(0.5, 0.74), q.call(0.7, 0.64, 0.98, 0.7), q.call(1.06, 1.02, 0.84, 1.24), q.call(0.6, 1.24, 0.5, 0.74)]
			3: pts = [p.call(-0.14, 0.14), p.call(0.04, 0.16), q.call(0.12, 0.52, 0.5, 0.52), p.call(1.0, 0.5), q.call(1.1, 1.0, 0.94, 1.5), p.call(0.8, 1.42), p.call(0.68, 1.74), p.call(0.52, 1.46), p.call(0.34, 1.56), q.call(0.1, 1.1, -0.14, 0.7)]
			_: pts = [p.call(-0.14, 0.12), p.call(0.04, 0.14), q.call(0.12, 0.5, 0.5, 0.5), p.call(1.0, 0.48), q.call(1.08, 0.96, 0.88, 1.2), p.call(0.72, 1.16), p.call(0.6, 1.28), p.call(0.44, 1.14), q.call(0.1, 1.06, -0.16, 0.68)]
		_fill(g, pts, beard)
		var n := 4 if style == 1 else 6
		for i in n:
			var t := (0.56 if style == 1 else 0.1) + i * (0.11 if style == 1 else 0.15)
			var y := 0.62 + 0.08 * (i % 2)
			_curve(g, p.call(t, y + (0.12 if i < 2 else 0.2)), p.call(t + 0.02, y + 0.3), p.call(t + 0.1, y + (0.76 if style == 3 else 0.32 if style == 1 else 0.46)), hi if i % 2 else lo, R * 0.05)
	# Moustache over the lip.
	_fill(g, [p.call(1.0, 0.45), q.call(0.76, 0.42, 0.52, 0.66), q.call(0.48, 0.78, 0.56, 0.8), q.call(0.7, 0.62, 1.0, 0.56)], Paint.shade(beard, 0.06))
	_curve(g, p.call(0.96, 0.48), p.call(0.76, 0.48), p.call(0.58, 0.7), hi, R * 0.045)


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
	var js: Array[Vector3] = [Vector3(0.0, 0.0, 3.3 * k), Vector3(bone * 0.26, -0.3 * k, 3.15 * k), Vector3(bone * 0.66, 0.05 * k, 2.5 * k), Vector3(bone, 0.0, 2.15 * k)]
	Paint.tube(T, js, sleeve if kind == "long" else skin)
	if kind == "none":
		# Bare shoulder: the seam of the vest and the muscle under the skin.
		Paint.line(T, [Vector2(bone * 0.3, 1.6 * k), Vector2(bone * 0.6, 1.0 * k)] as Array[Vector2], Color(Paint.shade(skin, -0.5), 0.6), 0.6)
	elif kind == "short":
		Paint.shape(T, [Vector2(-1.0, -3.4 * k), Vector2(bone * 0.62, -3.5 * k), Vector2(bone * 0.66, 3.3 * k), Vector2(-1.0, 3.3 * k), _q(Vector2(-3.7 * k, 3.7 * k), Vector2(-3.8 * k, 0.0)), _q(Vector2(-3.7 * k, -3.8 * k), Vector2(-1.0, -3.6 * k))], sleeve, false, false)
		Paint.line(T, [Vector2(bone * 0.62, -3.5 * k), Vector2(bone * 0.66, 3.3 * k)] as Array[Vector2], Paint.OUTLINE, 0.7)
		Paint.folds(T, Vector2(bone * 0.34, 0.4), Vector2.RIGHT, 2.8 * k, sleeve, 2, 2.2)
	else:
		Paint.folds(T, Vector2(bone * 0.26, 0.6), Vector2.RIGHT, 2.9 * k, sleeve, 2, 2.2)
		Paint.folds(T, Vector2(bone * 0.8, 0.0), Vector2.RIGHT, 2.3 * k, sleeve, 3, 1.4)
	if look.get("shoulder", "") != "" and not back:
		_paint_shoulder(T, look["shoulder"], k)
	if look.get("armband") != null and kind != "none":
		var band := Paint.shade(_c(look, "armband"), -0.2) if back else _c(look, "armband")
		Paint.plate(T, [Vector2(bone * 0.3, -3.4 * k), Vector2(bone * 0.56, -3.2 * k), Vector2(bone * 0.56, 3.1 * k), Vector2(bone * 0.3, 3.3 * k)], band, 3.0)
		if look.has("band") and not back:
			_band_mark(T, str(look["band"]), Vector2(bone * 0.43, 0.0), k)
	elif look.get("patch") != null and kind != "none" and not back:
		_unit_patch(T, Vector2(2.6, -0.4), look["patch"], look.get("unit", 0))
		var rank: int = look.get("rank", 0)
		if rank > 0:
			Paint.detail(T, func(g: VecCanvas) -> void:
				# Chevrons under the patch, points towards the shoulder.
				g.stroke_style = Color("#c8b472")
				g.line_width = 0.55
				g.line_join = "miter"
				for i in rank:
					var x := 5.0 + i * 1.05
					g.begin_path()
					g.move_to(x + 0.8, -1.7)
					g.line_to(x, -0.3)
					g.line_to(x + 0.8, 1.1)
					g.stroke())
	T.z = 0.0


## Sleeve patch of one of the fort's squads (shoulder towards -x):
## tower, wave, sun, crossed bars.
static func _unit_patch(T: VecCanvas, c: Vector2, col: Color, unit: int) -> void:
	Paint.plate(T, [c + Vector2(-1.7, -1.6), c + Vector2(0.6, -1.7), _q(c + Vector2(2.2, -1.2), c + Vector2(2.3, 0.0)), _q(c + Vector2(2.2, 1.2), c + Vector2(0.6, 1.7)), c + Vector2(-1.7, 1.6)], col, 3.2, 0.4)
	Paint.detail(T, func(g: VecCanvas) -> void:
		var hi := Color(Paint.mix(col, Color("#e8dcae"), 0.75), 0.95)
		g.stroke_style = hi
		g.fill_style = hi
		g.line_width = 0.5
		match unit % 4:
			0:
				g.fill_rect(c.x - 1.0, c.y - 0.55, 2.0, 1.1)
				g.fill_rect(c.x - 1.0, c.y - 0.95, 0.6, 1.9)
			1:
				_curve(g, c + Vector2(-0.6, -1.0), c + Vector2(0.4, 0.0), c + Vector2(-0.6, 1.0), hi, 0.5)
				_curve(g, c + Vector2(0.5, -1.0), c + Vector2(1.5, 0.0), c + Vector2(0.5, 1.0), hi, 0.5)
			2:
				g.begin_path()
				g.arc(c.x + 0.1, c.y, 0.8, 0.0, TAU)
				g.fill()
			_:
				_seg(g, c + Vector2(-0.9, -0.9), c + Vector2(1.2, 0.9))
				_seg(g, c + Vector2(-0.9, 0.9), c + Vector2(1.2, -0.9))
		g.line_width = 1.0)


## Forearm and hand in bone space: elbow at the origin, wrist at (len, 0).
## hand "none" leaves the hand to paint_hand, set on the thing it holds.
static func paint_fore(T: VecCanvas, look: Dictionary, back: bool, claw: bool = false, bone: float = 10.0, hand: String = "fist") -> void:
	var sleeve_base: Color = look.get("sleeve", look["shirt"])
	var sleeve := Paint.shade(sleeve_base, -0.24) if back else sleeve_base
	var skin := Paint.shade(_c(look, "skin"), -0.24) if back else _c(look, "skin")
	var k: float = look.get("limbK", 1.0)
	var long: bool = look.get("sleeves", "long") == "long"
	var hcol := hand_col(look, back) if not claw else skin
	T.z = 2.0 if back else 11.0
	var js: Array[Vector3] = [Vector3(0.0, 0.0, 2.15 * k), Vector3(bone * 0.28, -0.35 * k, 2.4 * k), Vector3(bone * 0.62, -0.1 * k, 1.95 * k), Vector3(bone * 0.92, 0.0, 1.5 * k)]
	if claw:
		_paint_claw(T, Vector2(bone, 0.0), hcol, k, look)
	else:
		# The wrist, or the glove's cuff.
		Paint.tube(T, [Vector3(bone * 0.8, 0.0, 1.5), Vector3(bone * 0.98, 0.0, 1.45)] as Array[Vector3], hcol)
		if hand != "none":
			T.save()
			T.translate(bone, 0.0)
			paint_hand(T, look, hand, back)
			T.restore()
			T.z = 2.0 if back else 11.0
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
	if look.get("taped", false):
		# Duct tape wound round the forearm over a strip of tin.
		Paint.plate(T, [Vector2(bone * 0.2, -2.7 * k), Vector2(bone * 0.72, -2.3 * k), Vector2(bone * 0.7, 0.4), Vector2(bone * 0.22, 0.6)], Color("#6a5e4c") if not back else Color("#4c4436"), 2.6, 0.5)
		for x: float in [0.26, 0.42, 0.62]:
			Paint.plate(T, [Vector2(bone * x, -2.75 * k), Vector2(bone * x + 1.1, -2.65 * k), Vector2(bone * x + 0.8, 2.35 * k), Vector2(bone * x - 0.3, 2.4 * k)], Color("#8c9092") if not back else Color("#64686a"), 3.0, 0.3)
	if look.get("elbowPad", false) and not back:
		Paint.plate(T, [Vector2(-2.2, -0.6), _q(Vector2(-2.8, 2.6), Vector2(1.2, 2.7)), Vector2(2.6, 1.4), Vector2(0.4, 0.2)], look.get("kneePad", Color("#2a2a24")), 3.0)
	T.z = 0.0


## A finger: outlined chain of joints.
static func _finger(T: VecCanvas, pts: Array[Vector2], w: float, col: Color) -> void:
	Paint.line(T, pts, Paint.OUTLINE, w + 0.8)
	Paint.line(T, pts, col, w)
	Paint.line(T, [pts[0] + Vector2(0.0, -w * 0.22), pts[pts.size() - 1] + Vector2(0.0, -w * 0.22)] as Array[Vector2], Color(Paint.shade(col, 0.3), 0.45), w * 0.3)


static func hand_col(look: Dictionary, back: bool) -> Color:
	var c: Color = look["gloves"] if look.get("gloves") != null else look["skin"]
	return Paint.shade(c, -0.2) if back else c


## Hand shapes, in the space of what is held: the point held at the
## origin, the barrel or handle along +x.
## Near hand, seen from its back, on what it holds:
##   grip     round a pistol grip, the finger straight along the frame
##   trigger  the same with the finger on the trigger
##   wrist    over the small of a straight stock, thumb across it
##   fist     round a handle
##   fore     under a fore-end (a figure that holds its gun in the left)
## Far hand, in two halves with the gun between them:
##   under    the palm a fore-end rests on         tips   its fingers over the near side
##   palm     behind a grip                        clasp  its fingers over the other hand
##   wrap     fingers and trigger finger of a hand behind a grip
## Either: open, fingers a little curled.
static func paint_hand(T: VecCanvas, look: Dictionary, kind: String, back: bool = false) -> void:
	var col := hand_col(look, back)
	var glove: bool = look.get("gloves") != null
	T.z = 2.0 if back else 12.0
	match kind:
		"palm":
			Paint.shape(T, [Vector2(-2.2, -1.9), _q(Vector2(0.2, -2.7), Vector2(1.7, -1.7)), _q(Vector2(2.5, 0.6), Vector2(1.5, 2.6)), _q(Vector2(-0.6, 3.0), Vector2(-1.9, 1.6))], col)
		"wrap":
			for i in 3:
				var y := -0.5 + i * 1.3
				_finger(T, [Vector2(2.1 - i * 0.1, y - 0.1), Vector2(0.9, y + 0.15), Vector2(-0.4 + i * 0.12, y + 0.35)] as Array[Vector2], 1.05, col)
			# Trigger finger, straight along the frame.
			_finger(T, [Vector2(0.4, -1.75), Vector2(2.0, -1.9), Vector2(3.1, -1.6)] as Array[Vector2], 0.95, col)
		"grip", "trigger":
			# Back of the hand behind the grip, three fingers round its front.
			for i: int in [2, 1, 0]:
				var y := -0.55 + i * 1.22
				_finger(T, [Vector2(0.2, y), Vector2(1.7 - i * 0.12, y - 0.1), Vector2(2.6 - i * 0.22, y + 0.25)] as Array[Vector2], 1.1, col)
			if kind == "grip":
				_finger(T, [Vector2(0.2, -1.75), Vector2(2.2, -2.15), Vector2(4.1, -2.1)] as Array[Vector2], 1.0, col)
			else:
				_finger(T, [Vector2(0.2, -1.75), Vector2(2.2, -1.95), Vector2(3.2, -1.2)] as Array[Vector2], 1.0, col)
			Paint.shape(T, [Vector2(-2.1, -0.9), _q(Vector2(-1.5, -2.6), Vector2(-0.2, -2.45)), _q(Vector2(1.1, -2.2), Vector2(1.05, -0.6)), _q(Vector2(1.1, 1.3), Vector2(0.3, 2.3)), _q(Vector2(-1.2, 3.1), Vector2(-2.5, 2.3)), _q(Vector2(-2.9, 0.8), Vector2(-2.1, -0.9))], col)
			Paint.detail(T, func(g: VecCanvas) -> void:
				# Knuckles, and the web of the thumb going over the tang.
				for i in 3:
					var y := -0.9 + i * 1.2
					_curve(g, Vector2(1.05, y - 0.35), Vector2(0.4, y), Vector2(1.0, y + 0.4), Color(Paint.shade(col, -0.6), 0.65), 0.4)
				_curve(g, Vector2(-1.9, -1.9), Vector2(-0.8, -2.3), Vector2(0.4, -1.9), Color(Paint.shade(col, 0.35), 0.5), 0.45))
		"wrist":
			for i: int in [2, 1, 0]:
				var x := 1.7 - i * 1.0
				_finger(T, [Vector2(x - 0.6, 0.2 + i * 0.15), Vector2(x + 0.3, 1.6 + i * 0.1), Vector2(x - 0.1, 2.5 + i * 0.1)] as Array[Vector2], 1.1, col)
			_finger(T, [Vector2(0.6, -0.5), Vector2(2.6, -0.1), Vector2(4.1, 0.9)] as Array[Vector2], 1.0, col)
			Paint.shape(T, [Vector2(-2.8, 0.6), _q(Vector2(-2.9, -1.7), Vector2(-1.0, -2.0)), _q(Vector2(1.2, -2.2), Vector2(2.0, -0.6)), _q(Vector2(2.0, 0.9), Vector2(0.9, 1.3)), _q(Vector2(-0.8, 2.0), Vector2(-1.9, 1.8)), Vector2(-2.8, 0.6)], col)
			_finger(T, [Vector2(-1.2, -1.2), Vector2(-0.2, -2.2), Vector2(1.0, -2.5)] as Array[Vector2], 1.1, col)
		"under":
			Paint.shape(T, [Vector2(-2.9, -0.6), Vector2(2.7, -0.6), _q(Vector2(3.2, 1.4), Vector2(2.0, 2.3)), _q(Vector2(0.0, 3.0), Vector2(-1.8, 2.5)), _q(Vector2(-3.2, 1.6), Vector2(-2.9, -0.6))], col)
			_finger(T, [Vector2(-1.4, -0.8), Vector2(0.2, -2.6), Vector2(1.6, -3.4)] as Array[Vector2], 1.0, col)
		"tips":
			# Four fingers coming up from the palm, the first the furthest.
			for i in 4:
				var x := 2.25 - i * 1.2
				var up: float = [-1.35, -1.75, -1.6, -1.0][i]
				_finger(T, [Vector2(x - 0.25, 1.9), Vector2(x + 0.1, 0.2), Vector2(x - 0.05, up)] as Array[Vector2], 1.1, col)
		"clasp":
			for i: int in [2, 1, 0]:
				var y := -0.1 + i * 1.2
				_finger(T, [Vector2(3.0 - i * 0.2, y), Vector2(2.0 - i * 0.2, y + 0.2), Vector2(0.9 - i * 0.1, y + 0.3)] as Array[Vector2], 1.05, col)
		"fore":
			Paint.shape(T, [Vector2(-2.8, 0.2), _q(Vector2(-2.4, -1.4), Vector2(-0.4, -1.3)), Vector2(1.6, -1.1), _q(Vector2(3.0, -0.4), Vector2(2.7, 1.0)), _q(Vector2(1.9, 2.5), Vector2(0.0, 2.4)), _q(Vector2(-2.4, 2.2), Vector2(-2.8, 0.2))], col)
			# Knuckles rolling under, thumb up along the side.
			Paint.detail(T, func(g: VecCanvas) -> void:
				for i in 3:
					var x := -0.6 + i * 1.05
					_curve(g, Vector2(x, 2.2 - i * 0.12), Vector2(x + 0.4, 1.4), Vector2(x + 0.2, 0.6), Color(Paint.shade(col, -0.65), 0.7), 0.42)
				_curve(g, Vector2(-1.6, -0.5), Vector2(0.4, -0.2), Vector2(2.0, 0.0), Color(Paint.shade(col, 0.35), 0.5), 0.5))
			_finger(T, [Vector2(-1.4, -0.7), Vector2(0.6, -1.7), Vector2(2.3, -1.9)] as Array[Vector2], 1.15, col)
		"cup":
			Paint.shape(T, [Vector2(-2.4, -0.4), _q(Vector2(-1.8, -2.0), Vector2(0.0, -1.7)), _q(Vector2(1.9, -1.6), Vector2(2.0, 0.2)), _q(Vector2(1.9, 2.9), Vector2(-0.2, 2.9)), _q(Vector2(-2.3, 2.6), Vector2(-2.4, -0.4))], col)
			for i in 3:
				var y := -0.2 + i * 1.15
				_finger(T, [Vector2(-0.4, y + 0.2), Vector2(1.2, y), Vector2(2.2, y - 0.1)] as Array[Vector2], 0.95, col)
			_finger(T, [Vector2(-1.2, -1.0), Vector2(0.6, -1.9), Vector2(2.4, -2.1)] as Array[Vector2], 1.0, col)
		"open":
			for i: int in [2, 1, 0]:
				var y := -0.5 + i * 0.95
				_finger(T, [Vector2(1.0, y), Vector2(2.9 - i * 0.25, y + 0.3), Vector2(4.2 - i * 0.45, y + 1.0 + i * 0.12)] as Array[Vector2], 1.1, col)
			Paint.shape(T, [Vector2(-1.8, -1.6), _q(Vector2(0.6, -2.2), Vector2(1.9, -1.2)), Vector2(1.7, 1.7), _q(Vector2(0.0, 2.3), Vector2(-1.8, 1.5))], col)
			_finger(T, [Vector2(-0.4, -1.1), Vector2(1.2, -2.3), Vector2(2.4, -2.4)] as Array[Vector2], 1.1, col)
		_:
			Paint.shape(T, [Vector2(-1.7, -2.1), _q(Vector2(0.4, -2.9), Vector2(1.9, -2.0)), _q(Vector2(2.5, 0.2), Vector2(1.8, 2.2)), _q(Vector2(0.0, 2.9), Vector2(-1.7, 2.0)), _q(Vector2(-2.3, 0.0), Vector2(-1.7, -2.1))], col)
			Paint.detail(T, func(g: VecCanvas) -> void:
				for i in 3:
					var x := -0.75 + i * 0.85
					_curve(g, Vector2(x, 2.3), Vector2(x + 0.3, 1.0), Vector2(x + 0.05, -0.4), Color(Paint.shade(col, -0.65), 0.75), 0.42))
			_finger(T, [Vector2(-1.2, -1.2), Vector2(0.4, -1.5), Vector2(1.7, -0.8)] as Array[Vector2], 1.05, col)
	if glove and kind in ["fore", "cup", "fist", "grip", "trigger", "wrist"]:
		# Hard knuckle guard and the cuff's strap.
		Paint.plate(T, [Vector2(-1.5, 0.0), Vector2(0.9, 0.1), Vector2(0.8, 1.2), Vector2(-1.3, 1.1)] if kind == "fore" else [Vector2(-1.2, -1.4), Vector2(0.4, -1.5), Vector2(0.5, 1.3), Vector2(-0.8, 1.5)] if kind in ["grip", "trigger"] else [Vector2(-1.6, -1.0), Vector2(0.6, -1.1), Vector2(0.9, 0.1), Vector2(-1.5, 0.3)] if kind == "wrist" else [Vector2(-1.3, -0.4), Vector2(0.2, -0.6), Vector2(0.3, 0.7), Vector2(-1.2, 0.8)], Paint.shade(col, -0.35), 2.0, 0.3)
	T.z = 0.0


## Splayed, clawed hand of the dead.
static func _paint_claw(T: VecCanvas, c: Vector2, col: Color, k: float, look: Dictionary) -> void:
	var nail: Color = look.get("nail", Color("#2a2018"))
	var tone := Paint.shade(col, -0.06)
	var fk := minf(k, 1.0 + (k - 1.0) * 0.72)
	for i: int in [-1, 0, 1, 2]:
		# Two bones thinning to a hooked nail, each finger its own length.
		var fa := -0.7 + (i + 1) * 0.36
		var l: float = [2.2, 2.9, 2.8, 2.3][i + 1]
		var b := c + Vector2(cos(fa) * 1.5, sin(fa) * 2.0) * k
		var m := b + Vector2(cos(fa), sin(fa)) * l * 0.95 * k
		var tip := m + Vector2(cos(fa + 0.75), sin(fa + 0.75)) * l * 0.85 * k
		var claw := tip + Vector2(cos(fa + 1.25), sin(fa + 1.25)) * 1.7 * fk
		Paint.line(T, [b, m] as Array[Vector2], Paint.OUTLINE, 1.45 * fk + 0.9)
		Paint.line(T, [m, tip] as Array[Vector2], Paint.OUTLINE, 1.05 * fk + 0.9)
		Paint.line(T, [tip, claw] as Array[Vector2], nail, 0.8 * fk)
		Paint.line(T, [m, tip] as Array[Vector2], Paint.shade(tone, -0.22), 1.05 * fk)
		Paint.line(T, [b, m] as Array[Vector2], tone, 1.45 * fk)
		Paint.line(T, [m - Vector2(0.2, 0.3) * fk, m + Vector2(0.2, -0.2) * fk] as Array[Vector2], Color(Paint.shade(col, 0.35), 0.6), 0.6 * fk)
	Paint.shape(T, [c + Vector2(-2.2, -1.5) * k, _q(c + Vector2(0.4, -2.4) * k, c + Vector2(1.8, -1.4) * k), _q(c + Vector2(2.5, 0.6) * k, c + Vector2(1.6, 2.1) * k), _q(c + Vector2(-0.4, 2.3) * k, c + Vector2(-2.2, 1.4) * k)], col, false, false)
	Paint.detail(T, func(g: VecCanvas) -> void:
		for i in 3:
			var y := -1.0 + i * 0.95
			_curve(g, c + Vector2(-1.4, y * 0.6) * k, c + Vector2(0.0, y) * k, c + Vector2(1.6, y * 1.2) * k, Color(Paint.shade(col, -0.55), 0.5), 0.45))


## An arm's bone: the same drawing in every pose, so it is stamped when
## the look has a name to know it by.
static func _bone(T: VecCanvas, part: String, look: Dictionary, back: bool, l: float, painter: Callable) -> void:
	if look.has("key"):
		T.stamp("%s|%s|%d|%.1f|%.2f" % [part, look["key"], int(back), l, look.get("limbK", 1.0)], painter)
	else:
		painter.call(T)


static func paint_arm(T: VecCanvas, G: Rig, arm: Arm, look: Dictionary, back: bool, claw: bool = false, hand: String = "fist") -> void:
	var s := arm.from(G)
	var u := arm.elbow - s
	var f := arm.hand - arm.elbow
	T.save()
	T.translate(s.x, s.y)
	T.rotate(u.angle())
	_bone(T, "au", look, back, u.length(), func(g: VecCanvas) -> void: paint_upper(g, look, back, u.length()))
	T.restore()
	T.save()
	T.translate(arm.elbow.x, arm.elbow.y)
	T.rotate(f.angle())
	_bone(T, "af%d%s" % [int(claw), hand], look, back, f.length(), func(g: VecCanvas) -> void: paint_fore(g, look, back, claw, f.length(), hand))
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


## Scrambles a hash. hash_of of "x7" and "x8" differ by one, so what is
## picked from them runs in step; after this neighbours have nothing in
## common.
static func scatter(n: int) -> int:
	n = n & 0xFFFFFFFF
	for i in 2:
		n = ((n ^ (n >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
	return (n ^ (n >> 16)) & 0x7FFFFFFF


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


## mark: 0 plain, 1 kill tallies, 2 leaves under the band, 3 a taped
## stripe, 4 scratched with a dent.
static func helmet(col: Color, nvg: bool = false, goggles: bool = false, mark: int = 0) -> Callable:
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
			# Rim, screws, chin strap anchor; the back in shade.
			_curve(g, Vector2(-1.2, 0.34) * R, Vector2(-0.5, 0.12) * R, Vector2(0.3, -0.42) * R, Color(Paint.shade(col, 0.3), 0.4), R * 0.06)
			_curve(g, Vector2(0.34, -0.42) * R, Vector2(0.8, -0.42) * R, Vector2(1.3, -0.36) * R, Color(Paint.shade(col, -0.6), 0.8), R * 0.09)
			g.fill_style = Color(Paint.shade(col, -0.65), 0.9)
			for c: Vector2 in [Vector2(-0.62, -0.12), Vector2(0.18, -0.6)]:
				g.begin_path()
				g.arc(c.x * R, c.y * R, R * 0.06, 0.0, TAU)
				g.fill()
			g.fill_style = g.linear_gradient(-R * 1.3, 0.0, -R * 0.3, 0.0).add_stop(0.0, Paint.rgba(0, 0, 0, 0.36)).add_stop(1.0, Paint.rgba(0, 0, 0, 0.0))
			g.fill_rect(-R * 1.5, -R * 1.5, R * 1.3, R * 2.0)
			match mark:
				1:
					g.stroke_style = Color("#d8d2bc", 0.9)
					g.line_width = R * 0.07
					for i in 4:
						_seg(g, Vector2(-0.66 + i * 0.15, -0.86) * R, Vector2(-0.7 + i * 0.15, -0.54) * R)
					_seg(g, Vector2(-0.8, -0.6) * R, Vector2(-0.1, -0.8) * R)
				3:
					_fill(g, [Vector2(-0.34, -1.5) * R, Vector2(-0.08, -1.5) * R, Vector2(0.0, -0.4) * R, Vector2(-0.26, -0.36) * R], Color("#b8b2a0", 0.85))
				4:
					g.stroke_style = Color("#a8a69a", 0.65)
					g.line_width = R * 0.05
					_seg(g, Vector2(-0.3, -1.16) * R, Vector2(0.24, -0.94) * R)
					_seg(g, Vector2(-0.16, -1.2) * R, Vector2(0.3, -1.08) * R)
					_curve(g, Vector2(-0.8, -0.8) * R, Vector2(-0.6, -0.66) * R, Vector2(-0.46, -0.86) * R, Paint.rgba(0, 0, 0, 0.6), R * 0.09)
				5:
					# White disc, red cross.
					g.fill_style = Color("#d8d4c6")
					g.begin_path()
					g.arc(-R * 0.12, -R * 0.84, R * 0.4, 0.0, TAU)
					g.fill()
					g.stroke_style = Color("#b4281f")
					g.line_width = R * 0.17
					_seg(g, Vector2(-0.38, -0.84) * R, Vector2(0.14, -0.84) * R)
					_seg(g, Vector2(-0.12, -1.1) * R, Vector2(-0.12, -0.58) * R)
			g.restore())
		if mark == 2:
			for i in 5:
				var b: Vector2 = P.call(-1.0 + i * 0.42, -0.3 - i * 0.05)
				var e: Vector2 = P.call(-1.3 + i * 0.46, -0.98 - 0.42 * (i % 2) - 0.12 * i)
				var m := b.lerp(e, 0.5) + (e - b).orthogonal().normalized() * R * 0.2
				var m2 := b.lerp(e, 0.5) - (e - b).orthogonal().normalized() * R * 0.2
				Paint.plate(T, [b, _q(m, e), _q(m2, b)], [Color("#4e6a2c"), Color("#66763a"), Color("#3c5426")][i % 3], 7.5, 0.35)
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
			# Stitched panel and eyelets.
			_curve(g, Vector2(-0.8, -0.9) * R, Vector2(-0.5, -0.6) * R, Vector2(-0.56, -0.24) * R, Color(Paint.shade(col, -0.5), 0.45), 0.4)
			_curve(g, Vector2(-0.6, -1.06) * R, Vector2(0.1, -1.2) * R, Vector2(0.7, -0.98) * R, Color(Paint.shade(col, 0.4), 0.5), 0.6)
			_curve(g, Vector2(0.9, -0.5) * R, Vector2(1.36, -0.5) * R, Vector2(1.8, -0.24) * R, Color(Paint.shade(visor, 0.5), 0.45), 0.5)
			if badge:
				_badge(g, Vector2(0.72, -0.86) * R, 0.24 * R))


## Metal cap badge: a tower on a shield, the mark of whoever holds a wall.
static func _badge(g: VecCanvas, c: Vector2, r: float) -> void:
	_fill(g, [c + Vector2(-0.9, -1.0) * r, c + Vector2(0.9, -1.0) * r, _q(c + Vector2(1.0, 0.7) * r, c + Vector2(0.0, 1.4) * r), _q(c + Vector2(-1.0, 0.7) * r, c + Vector2(-0.9, -1.0) * r)], Color("#6a4c14"))
	_fill(g, [c + Vector2(-0.6, -0.8) * r, c + Vector2(0.6, -0.8) * r, _q(c + Vector2(0.7, 0.5) * r, c + Vector2(0.0, 1.0) * r), _q(c + Vector2(-0.7, 0.5) * r, c + Vector2(-0.6, -0.8) * r)], Color("#d8ae4c"))
	g.fill_style = Color("#6a4c14")
	g.fill_rect(c.x - r * 0.22, c.y - r * 0.45, r * 0.44, r * 0.9)


## Service cap of the officers: stiff crown rising in front, band, short
## polished visor.
static func peaked(col: Color, band: Color) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
		Paint.shape(T, [P.call(-1.06, -0.4), _q(P.call(-1.5, -0.9), P.call(-1.3, -1.12)), _q(P.call(-0.2, -1.2), P.call(0.7, -1.72)), _q(P.call(1.3, -1.72), P.call(1.26, -1.16)), P.call(1.04, -0.62)], col)
		Paint.plate(T, [P.call(-1.1, -0.02), P.call(-1.1, -0.5), _q(P.call(0.0, -0.74), P.call(1.06, -0.84)), P.call(1.06, -0.42), _q(P.call(0.0, -0.36), P.call(-1.1, -0.02))], band, 7.0, 0.6)
		Paint.shape(T, [P.call(0.78, -0.5), _q(P.call(1.4, -0.52), P.call(1.7, -0.06)), _q(P.call(1.2, -0.3), P.call(0.8, -0.32))], Color("#0c0c0e"))
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.translate(hx, hy)
			g.rotate(a)
			_curve(g, Vector2(-1.0, -0.98) * R, Vector2(0.0, -1.1) * R, Vector2(0.9, -1.5) * R, Color(Paint.shade(col, 0.4), 0.5), 0.6)
			_curve(g, Vector2(0.3, -0.46) * R, Vector2(0.8, -0.5) * R, Vector2(1.06, -0.46) * R, Color("#d0a850"), 0.8)
			_badge(g, Vector2(0.98, -1.12) * R, 0.24 * R))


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


## Outline (units of R) and lock lines [from, bend, to] of each cut.
const HAIR := {
	short = [[[-0.72, 0.5], [-1.16, 0.2, -1.08, -0.3], [-1.08, -1.2, -0.1, -1.24], [0.4, -1.34, 0.72, -1.06], [0.98, -0.84, 0.95, -0.52], [0.62, -0.84, 0.2, -0.6], [0.06, -0.18], [-0.3, -0.2], [-0.4, 0.2, -0.72, 0.5]],
		[[-0.2, -1.12, 0.3, -1.1, 0.78, -0.78], [-0.4, -1.04, 0.1, -0.92, 0.5, -0.76], [-0.6, -0.9, -0.2, -0.8, 0.12, -0.6], [-0.84, -0.6, -0.6, -0.4, -0.34, -0.3], [-0.96, -0.2, -0.8, 0.0, -0.56, 0.16]]],
	quiff = [[[-0.7, 0.46], [-1.12, 0.1, -1.06, -0.36], [-1.0, -1.1, -0.2, -1.24], [0.3, -1.66, 0.98, -1.34], [1.24, -1.08, 0.96, -0.56], [0.7, -0.84, 0.2, -0.62], [0.08, -0.16], [-0.3, -0.18], [-0.4, 0.2, -0.7, 0.46]],
		[[0.1, -0.76, 0.3, -1.3, 0.98, -1.24], [0.3, -0.78, 0.5, -1.1, 1.06, -1.06], [-0.2, -0.74, 0.0, -1.2, 0.5, -1.36], [-0.8, -0.7, -0.6, -1.0, -0.1, -1.14], [-0.94, -0.2, -0.8, -0.1, -0.5, 0.1]]],
	buzz = [[[-0.66, 0.42], [-1.08, 0.1, -1.02, -0.34], [-0.94, -1.1, 0.04, -1.13], [0.78, -1.1, 0.92, -0.56], [0.5, -0.78, 0.18, -0.58], [0.08, -0.2], [-0.32, -0.2], [-0.4, 0.14, -0.66, 0.42]], []],
	curly = [[[-0.76, 0.52], [-1.36, 0.4, -1.2, -0.04], [-1.52, -0.42, -1.2, -0.72], [-1.24, -1.2, -0.76, -1.22], [-0.5, -1.62, -0.06, -1.42], [0.36, -1.66, 0.6, -1.26], [1.1, -1.24, 1.0, -0.8], [1.12, -0.5, 0.84, -0.5], [0.6, -0.4, 0.42, -0.62], [0.2, -0.4, 0.08, -0.14], [-0.3, -0.16], [-0.42, 0.2, -0.76, 0.52]],
		[[-1.0, -0.5, -0.8, -0.76, -0.64, -0.5], [-0.5, -1.0, -0.26, -1.2, -0.1, -0.94], [0.1, -1.2, 0.36, -1.3, 0.44, -1.0], [-0.9, 0.0, -0.7, -0.2, -0.54, 0.04], [0.4, -0.8, 0.6, -0.98, 0.76, -0.72]]],
	mohawk = [[[-0.96, -0.1], [-1.36, -0.34], [-1.1, -0.6], [-1.42, -1.06], [-0.92, -1.06], [-0.86, -1.56], [-0.4, -1.32], [-0.1, -1.74], [0.16, -1.36], [0.6, -1.6], [0.62, -1.18], [1.0, -1.1], [0.86, -0.74], [0.3, -1.0, -0.3, -0.92], [-0.8, -0.7, -0.96, -0.1]],
		[[-0.5, -0.94, -0.5, -1.2, -0.76, -1.38], [0.0, -0.98, 0.02, -1.2, -0.08, -1.52], [0.4, -0.98, 0.44, -1.14, 0.54, -1.4], [-0.86, -0.62, -1.0, -0.8, -1.2, -0.92]]],
	long = [[[-0.7, 1.34], [-1.5, 0.7, -1.2, -0.3], [-1.08, -1.32, 0.1, -1.27], [0.9, -1.2, 0.98, -0.46], [0.62, -0.74, 0.3, -0.5], [0.12, 0.1, -0.1, 0.5], [-0.12, 1.0, -0.36, 1.2], [-0.44, 0.96], [-0.5, 1.26, -0.7, 1.34]],
		[[0.1, -1.14, -0.7, -0.8, -0.86, 0.9], [0.3, -1.1, -0.4, -0.6, -0.6, 1.0], [0.5, -1.02, 0.0, -0.6, -0.36, 0.8], [-0.4, -1.12, -1.06, -0.6, -1.06, 0.3], [0.7, -0.9, 0.4, -0.7, 0.16, -0.3]]],
	bun = [[[-0.6, 0.4], [-0.96, 0.3, -1.04, 0.0], [-1.66, 0.1, -1.62, -0.42], [-1.54, -0.92, -1.06, -0.66], [-0.8, -1.26, 0.04, -1.24], [0.84, -1.2, 0.96, -0.48], [0.6, -0.8, 0.22, -0.58], [0.08, -0.1], [-0.28, -0.16], [-0.36, 0.1, -0.6, 0.4]],
		[[0.6, -0.96, -0.2, -0.9, -0.98, -0.44], [0.3, -0.76, -0.3, -0.6, -1.0, -0.26], [-1.5, -0.4, -1.3, -0.74, -1.12, -0.4], [-0.4, 0.0, -0.7, -0.04, -1.0, -0.14]]],
	pony = [[[-0.6, 0.4], [-0.92, 0.2, -1.0, -0.12], [-1.3, 0.1, -1.24, 0.7], [-1.26, 1.2, -1.58, 1.56], [-1.92, 1.0, -1.72, 0.3], [-1.6, -0.5, -1.02, -0.56], [-0.8, -1.26, 0.04, -1.24], [0.84, -1.2, 0.96, -0.48], [0.7, -0.7, 0.5, -0.66], [0.3, -0.3, 0.1, 0.04], [-0.28, -0.16], [-0.36, 0.1, -0.6, 0.4]],
		[[0.6, -0.96, -0.2, -0.9, -0.96, -0.4], [0.3, -0.76, -0.3, -0.6, -0.96, -0.24], [-1.2, -0.3, -1.6, 0.3, -1.5, 1.2], [-0.4, 0.0, -0.7, -0.04, -0.96, -0.12]]],
}


## A point list in units of R (2 numbers = line, 4 = curve) in head space.
static func _hpts(L: Callable, R: float, pts: Array) -> Array:
	var o: Array = []
	for e: Array in pts:
		var a: Vector2 = L.call(float(e[0]) * R, float(e[1]) * R)
		if e.size() == 2:
			o.append(a)
		else:
			o.append(_q(a, L.call(float(e[2]) * R, float(e[3]) * R)))
	return o


static func hair_cut(col: Color, style: String) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		if style == "bald" or not HAIR.has(style):
			return
		var L := _head_space(hx, hy, a)
		var pts := _hpts(L, R, HAIR[style][0])
		if style == "buzz":
			# Cropped to the skull: colour over skin, no edge.
			Paint.detail(T, func(g: VecCanvas) -> void:
				_fill(g, pts, Color(col, 0.78))
				# Temple fade and the outline of the skull.
				_curve(g, pts[1] if pts[1] is Vector2 else Vector2(pts[1].z, pts[1].w), Vector2(pts[2].x, pts[2].y), Vector2(pts[2].z, pts[2].w), Paint.OUTLINE, 0.7)
				_curve(g, L.call(-R * 0.5, -R * 0.96), L.call(0.0, -R * 1.1), L.call(R * 0.5, -R * 0.94), Color(Paint.shade(col, 0.5), 0.4), 0.7))
			return
		Paint.shape(T, pts, col)
		Paint.detail(T, func(g: VecCanvas) -> void:
			Paint.path(g, pts)
			g.clip()
			# Mass in shadow at the nape, a band of shine over the crown.
			var n: Vector2 = L.call(-R * 1.0, R * 0.3)
			g.fill_style = g.radial_gradient(n.x, n.y, 0.0, n.x, n.y, R * 1.2).add_stop(0.0, Color(Paint.shade(col, -0.6), 0.75)).add_stop(1.0, Color(Paint.shade(col, -0.6), 0.0))
			g.fill_rect(n.x - R * 1.4, n.y - R * 1.4, R * 2.8, R * 2.8)
			var i := 0
			for l: Array in HAIR[style][1]:
				var p0: Vector2 = L.call(float(l[0]) * R, float(l[1]) * R)
				var c: Vector2 = L.call(float(l[2]) * R, float(l[3]) * R)
				var p1: Vector2 = L.call(float(l[4]) * R, float(l[5]) * R)
				var off := Vector2(0.03, -0.09) * R
				_curve(g, p0, c, p1, Color(Paint.shade(col, -0.55), 0.8), R * 0.075)
				_curve(g, p0 + off, c + off, p1 + off, Color(Paint.shade(col, 0.24 if i < 3 else 0.14), 0.5), R * 0.1)
				i += 1)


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
			# Canvas apron: bib, neck strap, pocket, old stains.
			g.fill_style = Color("#b8aa8c")
			_fill(g, [P.call(-3.4, -2.0), _q(P.call(-3.0, 6.6), P.call(0.0, 9.0)), _q(P.call(1.6, 11.0), P.call(1.8, 15.8)), P.call(12.0, 15.6), P.call(12.0, -2.0)], Color("#b8aa8c"))
			_curve(g, P.call(2.0, 15.4), P.call(1.4, 19.0), P.call(-2.4, 22.0), Color("#8a7c60"), 1.0)
			_curve(g, P.call(-2.0, 7.4), P.call(-5.0, 8.2), P.call(-9.0, 7.4), Color("#8a7c60"), 0.9)
			g.stroke_style = Paint.rgba(60, 48, 30, 0.6)
			g.line_width = 0.5
			_curve(g, P.call(-3.4, -2.0), P.call(-3.0, 6.6), P.call(0.0, 9.0), Paint.rgba(60, 48, 30, 0.6), 0.6)
			_curve(g, P.call(0.0, 9.0), P.call(1.6, 11.0), P.call(1.8, 15.8), Paint.rgba(60, 48, 30, 0.6), 0.6)
			_seg(g, P.call(0.6, 6.4), P.call(6.6, 6.6))
			_fill(g, [P.call(3.0, 11.4), _q(P.call(6.0, 12.6), P.call(6.4, 9.8)), _q(P.call(4.0, 8.6), P.call(3.0, 11.4))], Paint.rgba(90, 40, 20, 0.3))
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
	# A third one for the face: what makes this person this person.
	var h3 := hash_of("face%d" % seed)
	var vet := kind == "veteran" or bool(extra.get("officer", false))
	var short_hair: String = ["short", "quiff", "buzz", "curly", "short", "mohawk" if kind in ["recruit", "bandit"] else "quiff", "buzz"][h3 % 7]
	var long_hair: String = ["long", "bun", "pony"][h3 % 3]
	look.merge({seed = seed,
		eyeCol = Color(["#4a3018", "#3a2412", "#4a6a7a", "#4e6236", "#5a4420"][(h3 >> 3) % 5]), browK = 0.75 + ((h3 >> 5) % 4) * 0.22,
		age = clampi([0, 0, 1, 1, 2][(h3 >> 7) % 5] + (1 if vet else 0), 0, 2), beardStyle = [0, 1, 2, 3, 0][(h3 >> 10) % 5],
		scarKind = 1 + (h3 >> 13) % 3 if (h2 >> 11) % (3 if vet else 6) == 0 else 0, plaster = (h3 >> 15) % 9 == 0, grime = (h3 >> 17) % 3,
		stance = (h3 >> 19) % 4, rank = 3 if vet else [0, 0, 1, 2][(h3 >> 21) % 4], unit = (h3 >> 23) % 4, cargo = (h3 >> 25) % 3 > 0, beltKit = (h3 >> 26) % 2 == 0,
		kit = ["mags", "nades", "mags", "medic", "shells"][(h3 >> 9) % 5]}, true)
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
				head = hair_cut(hair, long_hair if hg == 3 else "bald" if hg == 4 and (seed & 32) else short_hair)
				look["soft"] = hg == 3 and beard == null
				if look["soft"]:
					look.merge({stubble = false, jaw = 0.86, nose = 0.74, bulk = minf(0.0, look["bulk"]), limbK = 0.92}, true)
			look.merge({
				shirt = Color("#d86a1a") if style == 3 else top, sleeves = "short" if (seed >> 6) & 1 else "long",
				pants = Color(CIV_PANTS[(seed >> 9) % CIV_PANTS.size()]), boots = Color(["#2a2018", "#1a1a1a", "#4a3a2a"][(seed >> 12) % 3]),
				vest = Paint.shade(top, -0.3) if style == 0 and (seed & 8) else null, torsoDetail = _civ_torso(top, style),
				eyewear = "glasses" if ((seed >> 10) & 7) == 0 else null, headgear = head, browShade = hg <= 2, nape = hg <= 1, placket = style in [0, 1, 4], cargo = false, beltKit = false, kit = "mags",
				belt = null if style == 2 else Color("#2a2018"), pack = "bag" if (h2 >> 15) % 4 == 0 else null, packCol = Color(["#5a4632", "#3a4456", "#4a3030"][(h2 >> 17) % 3]),
			}, true)
		"bandit":
			look.merge({
				shirt = Color(["#3a2424", "#2a2a2e", "#3a3226", "#24303a"][(seed >> 2) % 4]), sleeves = "long", pants = Color("#1f1f24"), gloves = Color("#141414"),
				vest = null,
				headgear = [beanie(Color("#161616")), hood(Color("#262626")), beanie(Color("#3a1414")), cap(Color("#141414"), Color("#0a0a0a"))][(seed >> 6) % 4],
				mask = Color(["#7a1818", "#2c3440", "#5a4a2a"][(h3 >> 4) % 3]), grime = 2,
			}, true)
			_raider(look, h3)
		"police":
			look.merge({
				shirt = Color("#1d2a44"), sleeves = "long", pants = Color("#1a1c24"), belt = Color("#0e0e10"), boots = Color("#0e0e10"), patch = Color("#2c4a8a"), placket = true, handset = true, radio = true,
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
				elbowPad = true, holster = true, bulk = 1.4, mask = Color("#15161a"), handset = true, kit = "nades",
			}, true)
		"knifeman":
			var kc: Color = Color(extra["color"]) if extra.get("color") else Color("#7a5a3a")
			look.merge({
				shirt = kc, sleeves = "long", pants = Color("#1a2238"), boots = Color("#0a0a0a"), headgear = hood(Paint.shade(kc, -0.15)), stubble = true, grime = 2,
			}, true)
			_raider(look, h3)
			look["mask"] = Color(["#3a3a3c", "#6a2a20", "#4a4a34"][(scatter(h3) >> 14) % 3]) if (scatter(h3) >> 3) % 2 == 0 else null
		"gunman":
			var gc: Color = Color(extra["color"]) if extra.get("color") else Color("#3a4858")
			look.merge({
				shirt = gc, sleeves = "long", pants = Color("#22242a"), boots = Color("#0e0e0e"), gloves = Color("#1a1a1a"),
				headgear = cap(Color(extra["cap"]) if extra.get("cap") else Color("#1f1f1f"), Color("#0e0e0e")),
			}, true)
			_raider(look, h3)
			look["mask"] = Color(["#7a2a1c", "#2e3a46", "#8a8272"][(scatter(h3) >> 14) % 3]) if (scatter(h3) >> 3) % 3 > 0 else null
		_:
			var shirt3: Color = Color(extra["jacket"]) if extra.get("jacket") else Color(CAMO[(seed >> 2) % CAMO.size()])
			var hv3 := (seed >> 7) % 10
			var lid: Color = Color(extra["helmet"]) if extra.get("helmet") else Color(["#3a4628", "#4a4a34", "#2e3626"][(seed >> 11) % 3])
			var hg3: Callable
			if hv3 < 6:
				hg3 = helmet(lid, ((seed >> 5) & 3) == 0, ((seed >> 5) & 3) == 1, [0, 1, 2, 3, 4, 2][(h3 >> 12) % 6])
			elif hv3 == 6:
				hg3 = boonie(Color("#5a5e40"))
			elif hv3 == 7:
				hg3 = cap(Paint.shade(shirt3, -0.2), Color("#1a1a14"))
			elif hv3 == 8:
				hg3 = beanie(Color("#2a2e24"))
			else:
				hg3 = hair_cut(hair, short_hair)
			look.merge({
				shirt = shirt3, sleeve = shirt3, sleeves = "short" if ((seed >> 9) & 3) == 0 else "long",
				pants = Paint.shade(shirt3, -0.15),
				vest = Color(["#3e4632", "#4a4430", "#2a2c26"][(seed >> 13) % 3]), kneePad = Color("#2a3022"),
				gloves = Color("#262a20") if (seed >> 10) & 1 else null,
				torsoDetail = camo(shirt3), patch = Color(["#56683a", "#7a3a2a", "#38566a", "#7a6428"][(h3 >> 23) % 4]), paint = ["", "", "bands", "", "half", ""][(h3 >> 16) % 6],
				mask = Color("#2a2a26") if ((seed >> 14) & 7) == 0 else null,
				eyewear = "shades" if ((seed >> 15) & 7) == 1 else null, headgear = hg3, browShade = hv3 != 9, nape = hv3 != 9 and look["nape"],
				pack = [null, "assault", "radio", "roll", null][(h2 >> 15) % 5], packCol = Paint.shade(shirt3, -0.22), holster = (h2 >> 18) % 3 == 0,
				elbowPad = (h2 >> 20) % 3 == 0, handset = (h2 >> 22) % 3 == 0, scarf = Color(["#5a5a42", "#6a5a40"][(h2 >> 24) % 2]) if (h2 >> 25) % 5 == 0 else null,
			}, true)
	if extra.has("role"):
		_role_kit(look, str(extra["role"]), int(extra.get("tier", 0)))
	if extra.get("woman", false):
		look.merge({beard = null, stubble = false, soft = true, jaw = 0.86, nose = 0.74, bulk = minf(0.0, look["bulk"]), limbK = 0.94}, true)
		if kind == "civilian":
			look.merge({headgear = hair_cut(hair, long_hair), browShade = false, nape = false}, true)
		else:
			# Tied up under the helmet or the hat.
			var tied := hair_cut(hair, "bun" if h3 % 2 == 0 else "pony")
			var hat: Callable = look["headgear"]
			look["headgear"] = tied if kind == "recruit" and not look["browShade"] else both(tied, hat)
			look["nape"] = false
	return look


## The colours of the four trades, on the arm and on the kit.
const ROLE_BAND := {medic = "#d6d0c0", engineer = "#c88a2c", gunner = "#9a3c28", scout = "#4a7058"}


## What a soldier's role and level put on them, over the person they are
## (People.gear_tier): the band and the bag, then the headgear, then pads,
## chevrons and what is worn on the chest.
static func _role_kit(look: Dictionary, role: String, tier: int) -> void:
	var cloth: Color = look["shirt"]
	look.merge({armband = Color(ROLE_BAND[role]), band = role, pack = {medic = "medkit", engineer = "tools", gunner = "ammo", scout = "radio"}[role], packCol = Paint.shade(cloth, -0.22)}, true)
	if tier >= 1:
		var hat: Callable
		match role:
			"medic": hat = helmet(Color("#4a4e3a"), false, false, 5)
			"engineer": hat = both(helmet(Color("#6a5a34"), false, true), _head_lamp)
			"gunner": hat = helmet(Color("#33382a"), false, true, 3)
			_: hat = both(boonie(Color("#4e5636")), _leaves)
		look.merge({headgear = hat, browShade = true, rank = maxi(int(look.get("rank", 0)), tier), elbowPad = true}, true)
	if tier >= 2:
		look.merge({
			shoulder = "plate" if role != "scout" else "shawl", kneePad = Color("#1e2218"), holster = true, gloves = Color("#262a20"), rank = 3,
			kit = {medic = "medic", engineer = "shells", gunner = "shells", scout = "mags"}[role],
			vest = Color({medic = "#565844", engineer = "#5e4e30", gunner = "#2a2e26", scout = "#46503a"}[role])}, true)
		if role == "gunner":
			look["gear"] = "belts"
		elif role == "scout":
			look["scarf"] = Color("#5a6440")


## Lamp clipped to the front of a helmet.
static func _head_lamp(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
	var L := _head_space(hx, hy, a)
	var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
	Paint.plate(T, [P.call(0.98, -1.2), P.call(1.4, -1.1), P.call(1.36, -0.72), P.call(0.96, -0.78)], Color("#2a2c2e"), 9.0, 0.5)
	Paint.line(T, [P.call(1.42, -1.04), P.call(1.38, -0.78)] as Array[Vector2], Color("#ffe6a4"), 1.3)


## Twigs stuck in the band of a hat.
static func _leaves(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
	var L := _head_space(hx, hy, a)
	var P := func(x: float, y: float) -> Vector2: return L.call(x * R, y * R)
	for i in 5:
		var b: Vector2 = P.call(-0.86 + i * 0.36, -0.5 - i * 0.03)
		var e: Vector2 = P.call(-1.24 + i * 0.44, -1.1 - 0.4 * ((i + 1) % 2))
		var n := (e - b).orthogonal().normalized() * R * 0.18
		Paint.plate(T, [b, _q(b.lerp(e, 0.5) + n, e), _q(b.lerp(e, 0.5) - n, b)], [Color("#4e6a2c"), Color("#7a7038"), Color("#3c5426")][i % 3], 7.5, 0.35)


const TEES := ["#8a8478", "#7a3428", "#3a5a5e", "#a08a4a", "#4a4a50"]


static func both(a: Callable, b: Callable) -> Callable:
	return func(T: VecCanvas, G: Rig, hx: float, hy: float, R: float, ang: float) -> void:
		a.call(T, G, hx, hy, R, ang)
		b.call(T, G, hx, hy, R, ang)


## A raider's outfit over the kind's own colours: street clothes, patched,
## with whatever was at hand strapped on as armour. `gear` on the chest
## (road sign, hockey pads, studded waistcoat, chain), `shoulder` (tyre,
## nailed plank), taped forearms, one skater's knee pad, loot in a bag.
static func _raider(look: Dictionary, h3: int) -> void:
	h3 = scatter(h3)
	var shirt: Color = look["shirt"]
	look.merge({
		torsoDetail = _open_jacket(shirt, Color(TEES[(h3 >> 5) % 5])), collar = true, cargo = false, beltKit = (h3 >> 26) % 2 == 0, handset = false, rank = 0, patch = null,
		pants = Color(["#34425a", "#3a3a40", "#4a4030", "#2c3648"][(h3 >> 8) % 4]), jeans = true, jeanPatch = [null, Color("#7a3a2c"), Color("#3a4a3a"), null, Color("#8a7040")][(h3 >> 9) % 5], boots = Color(["#2a221a", "#5a2a22", "#3a3e44", "#6a5a40"][(h3 >> 11) % 4]),
		gear = ["sign", "pads", "studs", "chain"][(h3 >> 7) % 4], shoulder = ["tyre", "nails", "tyre", ""][(h3 >> 15) % 4], taped = (h3 >> 17) % 3 > 0,
		kneePad = Color(["#8a2e24", "#2a4a6a", "#1e1e20"][(h3 >> 19) % 3]), gloves = Color("#2e241a") if (h3 >> 21) % 2 == 0 else null,
		pack = ["bag", "assault", "bag", null][(h3 >> 22) % 4], packCol = Color(["#5a4a34", "#4a2e2a", "#3a4450"][(h3 >> 24) % 3]),
		print = ["teeth", "", "stripe"][(h3 >> 12) % 3], paint = ["", "smear", ""][(h3 >> 18) % 3], scarf = Color(["#6a3a2a", "#4a4a3a"][(h3 >> 25) % 2]) if (h3 >> 20) % 3 == 0 else null}, true)
	if (h3 >> 23) % 3 == 0:
		look["headgear"] = both(look["headgear"], Portrait.goggles_up)


## Jacket worn open over a T-shirt: zip, torn pocket, a patch sewn on.
static func _open_jacket(col: Color, tee: Color) -> Callable:
	return func(g: VecCanvas, P: Callable, _G: Rig) -> void:
		_fill(g, [P.call(1.8, 22.4), _q(P.call(3.4, 12.0), P.call(2.4, -1.0)), P.call(12.0, -1.0), P.call(12.0, 22.4)], tee)
		_curve(g, P.call(4.4, 16.0), P.call(6.0, 12.0), P.call(4.6, 6.0), Color(Paint.shade(tee, -0.5), 0.5), 0.7)
		_fill(g, [P.call(4.6, 15.0), P.call(7.8, 14.4), P.call(7.4, 12.6), P.call(4.8, 13.0)], Color(Paint.shade(tee, 0.5), 0.55))
		_curve(g, P.call(1.8, 22.4), P.call(3.4, 12.0), P.call(2.4, -1.0), Color("#0e0e0c"), 1.3)
		_curve(g, P.call(2.3, 22.0), P.call(3.9, 12.0), P.call(2.9, -1.0), Color("#a8a294", 0.8), 0.45)
		_seg(g, P.call(-3.2, 9.6), P.call(1.0, 8.4))
		g.stroke_style = Color(Paint.shade(col, -0.6), 0.8)
		g.line_width = 0.6
		_seg(g, P.call(-3.0, 9.0), P.call(1.2, 7.8))
		# A square of other cloth over a tear, big stitches.
		_fill(g, [P.call(-5.6, 6.0), P.call(-1.8, 5.4), P.call(-1.6, 2.0), P.call(-5.4, 2.4)], Paint.mix(col, Color("#8a6a4a"), 0.45))
		g.stroke_style = Color("#c8bc9a", 0.8)
		g.line_width = 0.4
		for i in 4:
			_seg(g, P.call(-5.2 + i * 1.1, 6.5 - i * 0.15), P.call(-4.9 + i * 1.1, 5.2 - i * 0.15))
		_fill(g, [P.call(5.0, 9.0), _q(P.call(9.0, 8.4), P.call(8.0, 4.0)), _q(P.call(5.0, 3.4), P.call(5.0, 9.0))], Paint.rgba(40, 24, 14, 0.4))


## Scrap armour on the chest.
static func _paint_gear(T: VecCanvas, G: Rig, look: Dictionary) -> void:
	var P := func(v: float, u: float) -> Vector2: return torso_point(G, v, u)
	T.z = 7.0
	match str(look["gear"]):
		"sign":
			# A road sign wired on, shot at, its bar half scraped off.
			for u: float in [15.4, 8.0]:
				Paint.line(T, [P.call(-7.8, u + 1.0), P.call(1.0, u), P.call(8.0, u)] as Array[Vector2], Color("#14140f"), 1.3)
				Paint.line(T, [P.call(-7.6, u + 1.2), P.call(1.0, u + 0.2)] as Array[Vector2], Color("#7a7c78", 0.7), 0.4)
			Paint.plate(T, [P.call(-0.6, 9.2), P.call(1.8, 5.6), P.call(7.0, 5.4), P.call(9.2, 8.6), P.call(9.0, 14.4), P.call(6.6, 17.6), P.call(1.8, 17.8), P.call(-0.6, 14.8)], Color("#b08a2c"), 9.0, 0.8)
			Paint.detail(T, func(g: VecCanvas) -> void:
				_fill(g, [P.call(0.6, 12.8), P.call(8.4, 12.6), P.call(8.4, 10.4), P.call(5.6, 10.8), P.call(4.4, 10.2), P.call(0.6, 10.6)], Color("#1c1a14", 0.9))
				_curve(g, P.call(0.4, 14.6), P.call(2.0, 16.8), P.call(6.4, 16.8), Color("#f0dca0", 0.6), 0.6)
				_fill(g, [P.call(1.8, 5.8), P.call(7.0, 5.6), P.call(8.8, 8.4), _q(P.call(5.0, 8.4), P.call(1.8, 5.8))], Color("#5a2c14", 0.75))
				for h: Vector2 in [Vector2(3.0, 15.0), Vector2(7.2, 9.0)]:
					var c: Vector2 = P.call(h.x, h.y)
					g.fill_style = Color("#d8d4c4")
					g.begin_path()
					g.arc(c.x, c.y, 0.95, 0.0, TAU)
					g.fill()
					g.fill_style = Color("#0a0a08")
					g.begin_path()
					g.arc(c.x, c.y, 0.55, 0.0, TAU)
					g.fill())
		"pads":
			# Hockey chest protector, grey with dirt.
			var pad := Color("#a8a290")
			Paint.plate(T, [P.call(-7.4, 11.0), P.call(0.6, 10.2), P.call(0.6, 13.4), P.call(-7.8, 14.4)], Color("#2a2a2c"), 6.0)
			for i in 3:
				var u := 5.6 + i * 4.0
				Paint.plate(T, [P.call(0.4, u), P.call(8.0 - i * 0.2, u), _q(P.call(9.6, u + 2.0), P.call(8.2 - i * 0.6, u + 3.7)), P.call(0.6, u + 3.7)], Paint.shade(pad, -0.05 * i), 8.0 + i * 0.4, 0.6)
				Paint.line(T, [P.call(1.2, u + 3.0), P.call(7.4 - i * 0.4, u + 3.0)] as Array[Vector2], Color(1, 1, 1, 0.3), 0.5)
			Paint.line(T, [P.call(1.0, 11.4), P.call(8.2, 11.4)] as Array[Vector2], Color("#8a2a20"), 1.4)
			Paint.plate(T, [P.call(-5.6, 18.4), P.call(-4.4, 22.4), P.call(1.4, 22.6), P.call(5.4, 18.4), P.call(3.0, 17.2), P.call(-3.0, 17.6)], pad, 8.0, 0.6)
			Paint.detail(T, func(g: VecCanvas) -> void: _fill(g, [P.call(2.0, 9.0), _q(P.call(7.0, 10.0), P.call(8.0, 6.0)), _q(P.call(4.0, 5.0), P.call(2.0, 9.0))], Paint.rgba(50, 34, 18, 0.45)))
		"belts":
			# Two belts of rounds, crossed.
			for s: float in [1.0, -1.0]:
				var a: Vector2 = P.call(-4.6 * s + 1.4, 21.0)
				var b: Vector2 = P.call(6.4 * s + 1.4, 5.0)
				Paint.line(T, [a, b] as Array[Vector2], Color("#17160f"), 2.6)
				var n := (b - a).orthogonal().normalized() * 1.0
				for i in 11:
					var q := a.lerp(b, (i + 0.5) / 11.0)
					Paint.line(T, [q - n, q + n * 0.7] as Array[Vector2], Color("#c89a44"), 0.75)
		"studs":
			# Leather waistcoat, studs along the edges, a mark painted on it.
			var hide := Color("#2e2018")
			Paint.plate(T, [P.call(-8.6, 2.6), P.call(1.6, 2.6), _q(P.call(2.8, 12.0), P.call(2.0, 20.4)), P.call(-1.0, 22.6), P.call(-5.0, 21.8), _q(P.call(-9.8, 12.0), P.call(-8.6, 2.6))], hide, 6.0, 0.7)
			Paint.plate(T, [P.call(6.2, 3.4), P.call(8.6, 4.0), _q(P.call(9.6, 11.0), P.call(8.0, 17.0)), P.call(6.4, 18.8), _q(P.call(7.4, 11.0), P.call(6.2, 3.4))], hide, 7.0, 0.6)
			Paint.detail(T, func(g: VecCanvas) -> void:
				_curve(g, P.call(-7.8, 6.0), P.call(-8.8, 13.0), P.call(-5.6, 20.0), Color(Paint.shade(hide, 0.45), 0.6), 0.7)
				g.fill_style = Color("#c4c6c2")
				for i in 7:
					for c: Vector2 in [P.call(1.0 + 0.5 * sin(i * 0.5), 4.2 + i * 2.5)]:
						g.begin_path()
						g.arc(c.x, c.y, 0.5, 0.0, TAU)
						g.fill()
				var m: Vector2 = P.call(-3.4, 13.4)
				g.stroke_style = Color("#c8bfa8", 0.85)
				g.line_width = 0.8
				g.begin_path()
				g.arc(m.x, m.y, 2.3, 0.4, 5.6)
				g.stroke()
				_seg(g, m + Vector2(-1.5, 1.6), m + Vector2(1.7, -1.8)))
		"chain":
			for i in 11:
				var t := i / 10.0
				var a: Vector2 = P.call(lerpf(-4.8, 8.2, t), lerpf(21.4, 4.6, t) - 1.8 * sin(t * PI))
				var b: Vector2 = P.call(lerpf(-4.8, 8.2, t + 0.09), lerpf(21.4, 4.6, t + 0.09) - 1.8 * sin((t + 0.09) * PI))
				Paint.line(T, [a, b] as Array[Vector2], Paint.OUTLINE, 2.4 if i % 2 else 1.7)
				Paint.line(T, [a, b] as Array[Vector2], Color("#9a9e9e") if i % 2 else Color("#62666a"), 1.3 if i % 2 else 0.8)
			var c: Vector2 = P.call(7.0, 5.4)
			Paint.plate(T, [c + Vector2(-1.5, -1.0), c + Vector2(1.5, -1.0), c + Vector2(1.5, 1.8), c + Vector2(-1.5, 1.8)], Color("#a8883c"), 9.0, 0.5)
	T.z = 0.0


## The sign of the trade on the arm band.
static func _band_mark(T: VecCanvas, role: String, c: Vector2, k: float) -> void:
	Paint.detail(T, func(g: VecCanvas) -> void:
		match role:
			"medic":
				g.stroke_style = Color("#b02a22")
				g.line_width = 0.95
				_seg(g, c + Vector2(-1.1, 0) * k, c + Vector2(1.1, 0) * k)
				_seg(g, c + Vector2(0, -1.5) * k, c + Vector2(0, 1.5) * k)
			"engineer":
				g.stroke_style = Color("#1c1810")
				g.line_width = 0.7
				for i in 3:
					_seg(g, c + Vector2(-1.1, -2.6 + i * 2.0) * k, c + Vector2(1.1, -1.2 + i * 2.0) * k)
			"gunner":
				g.stroke_style = Color("#e0b050")
				g.line_width = 0.8
				for i in 2:
					_seg(g, c + Vector2(-0.6 + i * 1.2, -1.7) * k, c + Vector2(-0.6 + i * 1.2, 1.7) * k)
			"scout":
				g.stroke_style = Color("#d8dcc0")
				g.line_width = 0.6
				g.begin_path()
				g.arc(c.x, c.y, 1.15 * k, 0.0, TAU)
				g.stroke()
	)


## Shoulder guard of a raider, in the upper arm's space.
static func _paint_shoulder(T: VecCanvas, kind: String, k: float) -> void:
	T.z = 12.0
	if kind == "plate":
		# Soft armour over the shoulder.
		Paint.plate(T, [Vector2(-3.6, -2.4) * k, _q(Vector2(-2.0, -4.9) * k, Vector2(2.6, -4.2) * k), Vector2(3.0, 0.6) * k, _q(Vector2(0.4, 3.0) * k, Vector2(-3.2, 2.2) * k)], Color("#3c4232"), 5.0, 0.7)
		Paint.line(T, [Vector2(-2.6, -2.8) * k, Vector2(2.0, -3.1) * k] as Array[Vector2], Color("#7a8268", 0.7), 0.5)
	elif kind == "shawl":
		# Strips of net and burlap.
		for i in 5:
			var x := (-3.4 + i * 1.5) * k
			Paint.plate(T, [Vector2(x, -4.2 * k), Vector2(x + 2.0 * k, -4.3 * k), Vector2(x + 1.6 * k, (1.6 + i % 2) * k), Vector2(x + 0.5 * k, (0.8 + i % 3) * k)], [Color("#4e5a30"), Color("#6a6440"), Color("#3a4426")][i % 3], 4.0 + i * 0.3, 0.4)
	elif kind == "tyre":
		Paint.shape(T, [Vector2(-3.4, -2.6) * k, _q(Vector2(-1.6, -5.2) * k, Vector2(3.6, -4.3) * k), _q(Vector2(5.6, -0.6) * k, Vector2(4.0, 3.2) * k), _q(Vector2(-0.6, 4.4) * k, Vector2(-3.4, 2.6) * k), _q(Vector2(-4.8, 0.0) * k, Vector2(-3.4, -2.6) * k)], Color("#26272a"))
		Paint.detail(T, func(g: VecCanvas) -> void:
			for i in 4:
				var x := (-2.4 + i * 1.8) * k
				_curve(g, Vector2(x, -3.9 * k), Vector2(x + 1.3 * k, 0.0), Vector2(x, 3.3 * k), Color(0, 0, 0, 0.8), 0.7)
				_curve(g, Vector2(x + 0.6, -3.9 * k), Vector2(x + 1.3 * k + 0.6, 0.0), Vector2(x + 0.6, 3.3 * k), Color("#74787c", 0.45), 0.4)
			_seg(g, Vector2(-3.8, 0.0) * k, Vector2(4.6, -0.4) * k))
		Paint.line(T, [Vector2(4.2, 2.9) * k, Vector2(4.9, -3.2) * k] as Array[Vector2], Color("#6a4c2c"), 1.0)
	elif kind == "nails":
		for x: float in [-1.6, 0.8, 3.0]:
			Paint.line(T, [Vector2(x, -3.0) * k, Vector2(x - 0.5, -6.4) * k] as Array[Vector2], Paint.OUTLINE, 1.5)
			Paint.line(T, [Vector2(x, -3.0) * k, Vector2(x - 0.5, -6.2) * k] as Array[Vector2], Color("#b0b4b6"), 0.7)
		Paint.plate(T, [Vector2(-3.4, -3.9) * k, Vector2(4.8, -3.7) * k, Vector2(4.6, 0.6) * k, Vector2(-3.2, 0.2) * k], Color("#7a5a38"), 3.0, 0.7)
		Paint.line(T, [Vector2(-2.6, -2.2) * k, Vector2(4.0, -2.0) * k] as Array[Vector2], Color("#3a2614", 0.6), 0.5)
		Paint.line(T, [Vector2(-0.4, -3.8) * k, Vector2(0.0, 3.2) * k] as Array[Vector2], Color("#8e9294"), 1.5)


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
