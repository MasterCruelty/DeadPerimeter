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
	thigh = 12.0, shin = 12.0, torso = 19.0, neck = 3.0, headR = 7.4,
	upper = 10.5, fore = 10.0, hipW = 5.5, chest = 9.0,
}


class Leg:
	extends RefCounted
	var knee: Vector2
	var ankle: Vector2
	var shin: float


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
	var pants := Paint.shade(_c(look, "pants"), -0.14) if back else _c(look, "pants")
	var k: float = look.get("limbK", 1.0)
	var skin := _c(look, "skin")
	var shin_col := (Paint.shade(skin, -0.14) if back else skin) if look.get("shorts", false) else pants
	Paint.limb(T, G.hip.x + (-1.0 if back else 1.0), G.hip.y, 4.4 * k, L.knee.x, L.knee.y, 3.5 * k, pants)
	if look.get("ripPants", false) and not back:
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.fill_style = skin
			g.begin_path()
			g.ellipse(L.knee.x + 0.5, L.knee.y + 1.0, 2.0, 2.6, 0.3, 0.0, TAU)
			g.fill())
	Paint.limb(T, L.knee.x, L.knee.y, 3.3 * k, L.ankle.x, L.ankle.y, 2.6 * k, shin_col)
	if look.get("kneePad") != null and not back:
		Paint.blob(T, L.knee.x + 1.2, L.knee.y, 2.6, 2.9, 0.0, _c(look, "kneePad"))
	# Footwear: points along the foot direction (perpendicular to shin).
	var f := Vector2(cos(L.shin), -sin(L.shin))
	var a := L.ankle
	var toe := a + f * 8.5
	var heel := a - f * 3.0
	var n := Vector2(-f.y, f.x)   # sole normal (down)
	if look.get("barefoot", false):
		Paint.shape(T, [heel - n * 2.0, a - n * 3.0, toe - n * 1.0, toe + n * 1.4, heel + n * 1.6],
			Paint.shade(skin, -0.25) if back else skin)
		return
	var boot := Paint.shade(_c(look, "boots"), -0.2) if back else _c(look, "boots")
	Paint.shape(T, [heel - n * 3.0, a + f * 2.0 - n * 4.2, toe - n * 2.0,
		_q(toe + f + n * 0.5, toe + n * 1.8), heel + n * 1.8], boot)
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.fill_style = Paint.rgba(0, 0, 0, 0.55)
		g.begin_path()
		g.move_to(heel.x + n.x * 1.8, heel.y + n.y * 1.8)
		g.line_to(toe.x + n.x * 1.8, toe.y + n.y * 1.8)
		g.line_to(toe.x + n.x * 0.6, toe.y + n.y * 0.6)
		g.line_to(heel.x + n.x * 0.6, heel.y + n.y * 0.6)
		g.fill())


## Point in torso space (v = forward, u = up along the spine).
static func torso_point(G: Rig, v: float, u: float) -> Vector2:
	var fw := Vector2(-G.up.y, G.up.x)
	return G.hip + fw * v + G.up * u


static func torso_pts(G: Rig, look: Dictionary) -> Array:
	var belly: float = look.get("belly", 0.0)
	var chest: float = look.get("chestOut", 0.0)
	var bulk: float = look.get("bulk", 0.0)
	var P := func(v: float, u: float) -> Vector2: return torso_point(G, v, u)
	return [
		P.call(-6.0 - bulk, 1.0), P.call(6.0 + belly * 0.4, 1.0),
		_q(P.call(9.0 + belly, 6.0), P.call(8.0 + chest, 11.0)),
		P.call(7.0 + chest + bulk * 0.5, 16.0), _q(P.call(7.0 + bulk, 21.0), P.call(3.0, 21.5)),
		P.call(-6.0 - bulk, 21.0), _q(P.call(-9.0 - bulk, 16.0), P.call(-8.0 - bulk, 9.0)),
	]


static func paint_torso(T: VecCanvas, G: Rig, look: Dictionary) -> void:
	var pts := torso_pts(G, look)
	var P := func(v: float, u: float) -> Vector2: return torso_point(G, v, u)
	Paint.shape(T, pts, _c(look, "shirt"))
	# Clothing details clipped to the torso silhouette.
	var td: Variant = look.get("torsoDetail")
	if td is Callable:
		Paint.detail(T, func(g: VecCanvas) -> void:
			Paint.path(g, pts)
			g.clip()
			(td as Callable).call(g, P, G))
	if look.get("vest") != null:
		# Plate carrier: front + back panels, pouches, shoulder strap.
		var vest := _c(look, "vest")
		var chest: float = look.get("chestOut", 0.0)
		Paint.shape(T, [P.call(-7.5, 7.0), P.call(8.5 + chest, 7.0), P.call(8.0 + chest, 19.0), P.call(3.0, 20.5), P.call(-7.0, 20.0)], vest)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.fill_style = Paint.shade(vest, -0.3)
			for vu: Vector2 in [Vector2(1.5, 8.2), Vector2(5.2, 8.2)]:
				var a: Vector2 = P.call(vu.x, vu.y)
				var b: Vector2 = P.call(vu.x + 3.2, vu.y + 5.2)
				g.fill_rect(minf(a.x, b.x), minf(a.y, b.y), absf(b.x - a.x) + 0.5, absf(b.y - a.y) + 0.5)
			g.stroke_style = Paint.shade(vest, -0.45)
			g.line_width = 0.8
			var s1: Vector2 = P.call(-5.0, 20.0)
			var s2: Vector2 = P.call(-3.0, 7.0)
			g.begin_path()
			g.move_to(s1.x, s1.y)
			g.line_to(s2.x, s2.y)
			g.stroke()
			# Molle stitching
			g.stroke_style = Paint.rgba(0, 0, 0, 0.25)
			var u := 9.0
			while u < 19.0:
				var m0: Vector2 = P.call(-6.0, u)
				var m1: Vector2 = P.call(7.0, u)
				g.begin_path()
				g.move_to(m0.x, m0.y)
				g.line_to(m1.x, m1.y)
				g.stroke()
				u += 2.5
			if look.get("patch") != null:
				var c: Vector2 = P.call(-4.0, 15.0)
				g.fill_style = _c(look, "patch")
				g.fill_rect(c.x - 1.5, c.y - 1.5, 3.0, 3.0))
	if look.get("belt") != null:
		Paint.shape(T, [P.call(-6.5, 1.5), P.call(7.0, 1.5), P.call(7.0, 4.0), P.call(-6.5, 4.0)], _c(look, "belt"), true)
		Paint.detail(T, func(g: VecCanvas) -> void:
			var k: Vector2 = P.call(5.0, 2.75)
			g.fill_style = Color("#8a7a50")
			g.fill_rect(k.x - 1.0, k.y - 1.0, 2.0, 2.0))


## Head: neck, skull, face, then headgear from the look.
static func paint_head(T: VecCanvas, G: Rig, look: Dictionary, expr: Dictionary = {}) -> void:
	var h := G.head_c
	var R: float = G.d["headR"]
	var a := G.head_ang
	var skin := _c(look, "skin")
	var neck_col: Color = look.get("neckCol", skin)
	Paint.limb(T, G.neck.x, G.neck.y + 1.0, 2.6, h.x - sin(a) * R * 0.6, h.y + cos(a) * R * 0.6, 2.4, neck_col)
	var skull: Vector2 = look.get("skullShape", Vector2(R * 0.95, R * 1.08))
	Paint.blob(T, h.x, h.y, skull.x, skull.y, a, skin)
	Paint.detail(T, func(g: VecCanvas) -> void:
		g.translate(h.x, h.y)
		g.rotate(a)
		# jaw / chin shadow
		g.fill_style = Paint.shade(skin, -0.35)
		g.begin_path()
		g.ellipse(2.5, 5.5, 4.2, 2.0, 0.15, 0.0, TAU)
		g.fill()
		# nose
		g.fill_style = Paint.shade(skin, -0.12)
		g.begin_path()
		g.move_to(R * 0.85, -1.5)
		g.line_to(R + 1.6, 1.4)
		g.line_to(R * 0.85, 2.2)
		g.fill()
		# ear
		g.fill_style = Paint.shade(skin, -0.25)
		g.begin_path()
		g.ellipse(-1.5, 0.5, 1.6, 2.4, 0.0, 0.0, TAU)
		g.fill()
		var face: Variant = look.get("face")
		if face is Callable:
			(face as Callable).call(g, R, expr)
		else:
			# eye + brow
			g.fill_style = Color("#f0e8dc")
			g.begin_path()
			g.ellipse(R * 0.52, -1.6, 1.4, 1.1, 0.0, 0.0, TAU)
			g.fill()
			g.fill_style = Color("#1a1410")
			g.begin_path()
			g.arc(R * 0.62, -1.5, 0.75, 0.0, TAU)
			g.fill()
			g.stroke_style = Paint.shade(look.get("hair", Color("#2a1a10")), -0.2)
			g.line_width = 1.1
			g.begin_path()
			g.move_to(R * 0.25, -3.6)
			g.line_to(R * 0.85, -3.2)
			g.stroke()
			# mouth
			g.stroke_style = Paint.shade(skin, -0.45)
			g.line_width = 0.8
			g.begin_path()
			g.move_to(R * 0.55, 3.6)
			g.line_to(R * 0.9, 3.4)
			g.stroke()
			if look.get("beard") != null:
				g.fill_style = _c(look, "beard")
				g.begin_path()
				g.move_to(-0.5, 1.5)
				g.quad_to(R * 0.2, 7.5, R * 0.95, 4.6)
				g.line_to(R * 0.95, 3.6)
				g.quad_to(R * 0.4, 5.0, 0.0, 1.0)
				g.fill()
		# Lower-face mask (balaclava / bandana / shemagh)
		if look.get("mask") != null:
			g.fill_style = _c(look, "mask")
			g.begin_path()
			g.move_to(-R * 0.6, 0.2)
			g.line_to(R + 1.4, 0.0)
			g.line_to(R + 0.6, 4.2)
			g.quad_to(R * 0.5, 7.4, -R * 0.2, 6.4)
			g.close_path()
			g.fill()
			g.stroke_style = Paint.rgba(0, 0, 0, 0.25)
			g.line_width = 0.6
			g.begin_path()
			g.move_to(R * 0.1, 2.4)
			g.line_to(R + 0.8, 2.2)
			g.stroke()
		# Glasses / sunglasses
		var eyewear: Variant = look.get("eyewear")
		if eyewear != null:
			var dark: bool = eyewear == "shades"
			g.fill_style = Color("#0c0c10") if dark else Paint.rgba(170, 200, 220, 0.35)
			g.fill_rect(R * 0.22, -2.9, R * 0.8, 2.4)
			g.stroke_style = Color("#0c0c10") if dark else Color("#2a2420")
			g.line_width = 0.7
			g.stroke_rect(R * 0.22, -2.9, R * 0.8, 2.4)
			g.begin_path()
			g.move_to(R * 0.22, -1.8)
			g.line_to(-1.2, -1.2)
			g.stroke()
			if dark:
				g.fill_style = Paint.rgba(160, 190, 220, 0.5)
				g.fill_rect(R * 0.5, -2.6, R * 0.2, 0.7))
	var hg: Variant = look.get("headgear")
	if hg is Callable:
		(hg as Callable).call(T, G, h.x, h.y, R, a)


static func paint_arm(T: VecCanvas, G: Rig, arm: Arm, look: Dictionary, back: bool, claw: bool = false) -> void:
	var sleeve_base: Color = look.get("sleeve", look["shirt"])
	var sleeve := Paint.shade(sleeve_base, -0.16) if back else sleeve_base
	var skin := Paint.shade(_c(look, "skin"), -0.2) if back else _c(look, "skin")
	var s := G.shoulder
	var long_sleeve: bool = look.get("sleeves", "long") != "none"
	var k: float = look.get("limbK", 1.0)
	Paint.limb(T, s.x, s.y, 2.9 * k, arm.elbow.x, arm.elbow.y, 2.5 * k, sleeve if long_sleeve else skin)
	if look.get("armband") != null and long_sleeve:
		var a0 := s.lerp(arm.elbow, 0.32)
		var a1 := s.lerp(arm.elbow, 0.5)
		Paint.limb(T, a0.x, a0.y, 3.05 * k, a1.x, a1.y, 2.85 * k, Paint.shade(_c(look, "armband"), -0.2) if back else _c(look, "armband"))
	var fore_col := sleeve if look.get("sleeves", "long") == "long" else skin
	Paint.limb(T, arm.elbow.x, arm.elbow.y, 2.4 * k, arm.hand.x, arm.hand.y, 2.0 * k, fore_col)
	var hand_col := skin
	if look.get("gloves") != null:
		hand_col = Paint.shade(_c(look, "gloves"), -0.2) if back else _c(look, "gloves")
	if claw:
		# Clawed, splayed zombie hand
		var hp := arm.hand
		var d := atan2(arm.hand.y - arm.elbow.y, arm.hand.x - arm.elbow.x)
		Paint.blob(T, hp.x, hp.y, 2.6 * k, 2.2 * k, d, hand_col)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.stroke_style = Paint.shade(hand_col, -0.35)
			g.line_width = 1.0
			g.line_cap = "round"
			for i in range(-1, 2):
				var fa := d + i * 0.45
				g.begin_path()
				g.move_to(hp.x + cos(fa) * 2.0, hp.y + sin(fa) * 2.0)
				g.line_to(hp.x + cos(fa) * 5.2, hp.y + sin(fa) * 5.2 + 0.8)
				g.stroke())
	else:
		Paint.blob(T, arm.hand.x, arm.hand.y, 2.2, 2.0, 0.0, hand_col)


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
		var spots := [[-4, 4, 3], [3, 9, 2.6], [-2, 15, 3.2], [5, 17, 2], [-6, 11, 2.4], [1, 3, 2]]
		for i in spots.size():
			var sp: Array = spots[i]
			var c: Vector2 = P.call(float(sp[0]), float(sp[1]))
			var r: float = sp[2]
			g.fill_style = Paint.shade(base, -0.28) if i % 2 else Paint.shade(base, 0.12)
			g.begin_path()
			g.ellipse(c.x, c.y, r * 1.3, r * 0.8, float(i), 0.0, TAU)
			g.fill()


## Local -> actor space for headgear around the head centre.
static func _head_space(hx: float, hy: float, a: float) -> Callable:
	var c := cos(a)
	var s := sin(a)
	return func(x: float, y: float) -> Vector2: return Vector2(hx + x * c - y * s, hy + x * s + y * c)


static func helmet(col: Color, nvg: bool = false, goggles: bool = false) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		# Dome that stops above the brow, with a short front lip.
		Paint.shape(T, [L.call(-R - 1.4, 0.5), _q(L.call(-R - 1.4, -R - 2.2), L.call(0.5, -R - 2.6)),
			_q(L.call(R + 2.0, -R - 1.4), L.call(R + 1.6, -3.4)), L.call(R + 2.8, -2.8),
			L.call(R * 0.2, -3.2), L.call(-R * 0.5, -1.2), L.call(-R - 1.8, 1.2)], col)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.translate(hx, hy)
			g.rotate(a)
			# helmet band + cover texture
			g.fill_style = Paint.shade(col, -0.35)
			g.begin_path()
			g.move_to(-R - 1.2, -2.2)
			g.line_to(R + 1.6, -4.6)
			g.line_to(R + 1.6, -3.4)
			g.line_to(-R - 1.4, -0.6)
			g.fill()
			g.stroke_style = Paint.rgba(0, 0, 0, 0.22)
			g.line_width = 0.6
			var i := -R
			while i < R:
				g.begin_path()
				g.move_to(i, -R - 1.5)
				g.line_to(i + 2.0, -4.0)
				g.stroke()
				i += 2.4
			# chin strap
			g.stroke_style = Color("#141210")
			g.line_width = 0.9
			g.begin_path()
			g.move_to(-1.0, 0.5)
			g.quad_to(2.0, 7.0, 4.5, 6.0)
			g.stroke()
			if nvg:
				g.fill_style = Color("#16181a")
				g.fill_rect(R - 1.0, -R + 0.5, 3.5, 2.5)
			if goggles:
				g.fill_style = Color("#22262a")
				g.fill_rect(-R + 1.0, -R - 1.2, R * 1.7, 2.2)
				g.fill_style = Paint.rgba(120, 180, 200, 0.6)
				g.fill_rect(R * 0.15, -R - 0.9, R * 0.55, 1.6))


static func cap(col: Color, visor: Color = Color("#1a1a1a"), badge: bool = false) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		Paint.shape(T, [L.call(-R - 0.5, -1.5), _q(L.call(-R, -R - 1.5), L.call(1.0, -R - 2.0)),
			_q(L.call(R + 1.0, -R - 1.0), L.call(R + 0.8, -2.0)), L.call(-R - 0.5, -1.5)], col)
		Paint.shape(T, [L.call(R * 0.2, -3.2), L.call(R + 6.5, -2.2), L.call(R + 6.2, -0.9), L.call(R * 0.2, -1.6)], visor)
		if badge:
			Paint.detail(T, func(g: VecCanvas) -> void:
				g.translate(hx, hy)
				g.rotate(a)
				g.fill_style = Color("#dfb84a")
				g.begin_path()
				g.ellipse(R * 0.6, -R * 0.75, 1.4, 1.8, 0.0, 0.0, TAU)
				g.fill())


static func boonie(col: Color) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		Paint.shape(T, [L.call(-R - 0.5, -2.0), _q(L.call(-R + 1.0, -R - 2.5), L.call(1.0, -R - 3.0)),
			_q(L.call(R, -R - 2.0), L.call(R, -2.0))], col)
		Paint.shape(T, [L.call(-R - 4.5, -0.4), L.call(R + 4.8, -1.4), L.call(R + 4.2, 0.6), L.call(-R - 4.2, 1.3)], Paint.shade(col, -0.1))


static func beanie(col: Color) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		Paint.shape(T, [L.call(-R - 0.8, -0.5), _q(L.call(-R, -R - 3.0), L.call(0.5, -R - 3.5)),
			_q(L.call(R + 0.8, -R - 2.0), L.call(R + 0.8, -2.0))], col)
		Paint.detail(T, func(g: VecCanvas) -> void:
			g.translate(hx, hy)
			g.rotate(a)
			g.fill_style = Paint.shade(col, -0.3)
			g.fill_rect(-R - 0.8, -3.2, 2.0 * R + 1.6, 1.8))


static func hood(col: Color) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		var L := _head_space(hx, hy, a)
		Paint.shape(T, [L.call(-R - 2.5, 6.0), _q(L.call(-R - 3.0, -R - 2.0), L.call(0.0, -R - 3.0)),
			_q(L.call(R + 1.5, -R - 1.0), L.call(R + 1.0, -1.0)), L.call(R * 0.2, -R * 0.4),
			L.call(-R * 0.3, 4.0), L.call(-R - 1.0, 7.0)], col)


static func hair_cut(col: Color, style: String) -> Callable:
	return func(T: VecCanvas, _G: Rig, hx: float, hy: float, R: float, a: float) -> void:
		if style == "bald":
			return
		var L := _head_space(hx, hy, a)
		if style == "long":
			Paint.shape(T, [L.call(-R - 1.2, 5.0), _q(L.call(-R - 1.5, -R - 1.0), L.call(1.0, -R - 1.6)),
				L.call(R * 0.8, -R * 0.6), L.call(R * 0.1, -R * 0.55), L.call(-R * 0.4, 3.0), L.call(-R + 0.5, 6.5)], col)
		else:
			Paint.shape(T, [L.call(-R - 0.5, 0.5), _q(L.call(-R - 0.8, -R - 0.6), L.call(1.0, -R - 1.4)),
				L.call(R * 0.75, -R * 0.65), L.call(R * 0.1, -R * 0.62), L.call(-R * 0.5, -1.0)], col)


const DESERT := ["#9a8460", "#a08a62", "#8a7a58"]
const CIV_TOPS := ["#6a4430", "#3c4e6a", "#5a5a3a", "#6a2e2e", "#2e4a3a", "#7a6a4a", "#4a3a5a", "#8a8070", "#2a2a30", "#9a5a2a", "#506a7a", "#7a3a4a"]
const CIV_PANTS := ["#33415a", "#2a3448", "#4a4232", "#22222a", "#5a5048", "#3a2e24"]


## Two corners of a torso-space rectangle, filled as the React code's
## fillRect(min, min, |dx|, |dy|).
static func _rect_pp(g: VecCanvas, a: Vector2, b: Vector2) -> void:
	g.fill_rect(minf(a.x, b.x), minf(a.y, b.y), absf(b.x - a.x), absf(b.y - a.y))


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
			_rect_pp(g, P.call(-6.0, 0.0), P.call(8.0, 14.0))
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
	var look := {skin = skin, hair = hair, beard = beard, boots = Color("#1d1712"), belt = Color("#221a12")}
	match kind:
		"veteran":
			var shirt := Color(CAMO[(seed >> 2) % CAMO.size()])
			var hv := (seed >> 7) % 4
			look.merge({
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
				eyewear = "glasses" if ((seed >> 10) & 7) == 0 else null, headgear = head,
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
			}, true)
		"swat":
			look.merge({
				shirt = Color("#1a1c22"), sleeves = "long", pants = Color("#16181e"), vest = Color("#0f1014"), gloves = Color("#0c0c0c"),
				kneePad = Color("#0c0c0e"), boots = Color("#0c0c0c"), headgear = helmet(Color("#121418"), false, true),
			}, true)
		"knifeman":
			var kc: Color = Color(extra["color"]) if extra.get("color") else Color("#7a5a3a")
			look.merge({
				shirt = kc, sleeves = "long", pants = Color("#1a2238"), boots = Color("#0a0a0a"), headgear = hood(Paint.shade(kc, -0.15)),
				torsoDetail = func(g: VecCanvas, P: Callable, _G: Rig) -> void:
					g.fill_style = Paint.rgba(0, 0, 0, 0.22)
					_rect_pp(g, P.call(-2.0, 6.0), P.call(6.0, 11.0)),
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
				torsoDetail = camo(shirt3), patch = Color("#6a8a40"),
				mask = Color("#2a2a26") if ((seed >> 14) & 7) == 0 else null,
				eyewear = "shades" if ((seed >> 15) & 7) == 1 else null, headgear = hg3,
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
