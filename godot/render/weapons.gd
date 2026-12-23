class_name Weapons
## Weapon sprites (port of src/render/weapons.js), drawn in weapon-local
## "art units" (pistol grip near the origin, muzzle towards +x) and
## scaled per weapon by WSCALE so the guns are in proportion with a
## ~60 px soldier.
##
## Style: dark outline, metallic / polymer / wood fills with a top-lit
## gradient and a thin specular edge, matching the shaded actors.

const WSCALE := {rifle = 0.42, shotgun = 0.44, sniper = 0.4, pistol = 0.34, ak = 0.42, smg = 0.42, revolver = 0.36, hunting = 0.4, dbarrel = 0.44}

## Reference points in art units, used by the actor rig and the muzzle
## flash / light code: butt (end of the stock, on the shoulder), grip
## (trigger hand), fore (support hand), muzzle.
const WPOINTS := {
	rifle = {butt = Vector2(-25, -1), grip = Vector2(5, 9), fore = Vector2(24, -4), muzzle = Vector2(69, -7.5)},
	shotgun = {butt = Vector2(-26, 0), grip = Vector2(9, 10), fore = Vector2(21, 2), muzzle = Vector2(50, -10)},
	sniper = {butt = Vector2(-30, -1), grip = Vector2(-1, 8), fore = Vector2(18, -1), muzzle = Vector2(78, -4)},
	pistol = {butt = Vector2(-4, 6), grip = Vector2(2.5, 9), fore = Vector2(3.5, 11), muzzle = Vector2(42, -9)},
	ak = {butt = Vector2(-27, -1), grip = Vector2(5, 9), fore = Vector2(25.5, -1.5), muzzle = Vector2(68, -7)},
	smg = {butt = Vector2(-19, -2), grip = Vector2(4, 9), fore = Vector2(25, 2.5), muzzle = Vector2(44, -6)},
	revolver = {butt = Vector2(-4, 6), grip = Vector2(2.5, 9), fore = Vector2(3.5, 11), muzzle = Vector2(44, -8)},
	hunting = {butt = Vector2(-31, -1), grip = Vector2(-1, 8), fore = Vector2(20, 1.5), muzzle = Vector2(78, -4)},
	dbarrel = {butt = Vector2(-26, 0), grip = Vector2(9, 10), fore = Vector2(22, 2), muzzle = Vector2(54, -8)},
}

const OUT := Color(6.0 / 255.0, 6.0 / 255.0, 5.0 / 255.0, 0.95)
const METAL: Array[Color] = [Color("#6a6f76"), Color("#34383d"), Color("#15171a")]
const POLY: Array[Color] = [Color("#484b4c"), Color("#28292a"), Color("#101111")]
const TAN: Array[Color] = [Color("#8a7a58"), Color("#5e5038"), Color("#3a3020")]
const RUST: Array[Color] = [Color("#7a4a34"), Color("#4c2a1e"), Color("#24140e")]
const RED: Array[Color] = [Color("#b04030"), Color("#7a2018"), Color("#40100c")]
const BRASS: Array[Color] = [Color("#e0b45a"), Color("#a87a2c"), Color("#5a3e14")]
const BRIGHT: Array[Color] = [Color("#aeb4ba"), Color("#70757c"), Color("#34373c")]
const WOOD: Array[Color] = [Color("#a06a36"), Color("#6e431f"), Color("#38210e")]


## A reference point of weapon `w`, scaled to actor units.
static func wpt(w: String, k: String) -> Vector2:
	var pts: Dictionary = WPOINTS.get(w, WPOINTS["rifle"])
	return pts[k] * float(WSCALE.get(w, WSCALE["rifle"]))


## Handling class of a gun (WPN[w].base in the React data): found guns
## handle like the standard weapon of their class.
const BASE := {ak = "rifle", smg = "rifle", revolver = "pistol", hunting = "sniper", dbarrel = "shotgun"}


static func base_of(w: String) -> String:
	return BASE.get(w, w)


## The part that moves when the gun cycles (slide, bolt, pump) and how
## far back it goes, in actor units. Guns not listed have none.
const TRAVEL := {rifle = 2.6, ak = 3.2, smg = 2.8, pistol = 3.4, shotgun = 5.0, sniper = 3.6, hunting = 3.6}
## Where the magazine (or the loading gate) is, in art units.
const WELL := {rifle = Vector2(17, 13), ak = Vector2(20, 13), smg = Vector2(16, 12), pistol = Vector2(2.5, 19), sniper = Vector2(1, 8), hunting = Vector2(6, -4), shotgun = Vector2(4, 3), dbarrel = Vector2(12, -9), revolver = Vector2(18, -3)}
## Guns fed by a box magazine that drops free.
const BOX_FED: Array[String] = ["rifle", "ak", "smg", "pistol", "sniper"]
## Handle of the bolt, for the hand that works it.
const BOLT := {sniper = Vector2(3, -2), hunting = Vector2(3, -1)}


## How far back the moving part is (0..1), `since` ms after the shot. The
## automatics cycle in the flash of the shot, the pump and the bolts are
## worked by hand after it.
static func action(w: String, since: float) -> float:
	match w:
		"rifle", "ak", "smg", "pistol":
			if since >= 0.0 and since < 100.0:
				return sin(pow(since / 100.0, 0.6) * PI)
		"shotgun":
			if since > 120.0 and since < 520.0:
				return sin(((since - 120.0) / 400.0) * PI)
		"sniper", "hunting":
			if since > 330.0 and since < 730.0:
				return sin(((since - 330.0) / 400.0) * PI)
	return 0.0


## How far the hand is on the bolt handle (0..1) after a shot.
static func bolt_reach(w: String, since: float) -> float:
	if not BOLT.has(w):
		return 0.0
	return smoothstep(190.0, 320.0, since) * (1.0 - smoothstep(740.0, 880.0, since))


## Draws weapon `w` with its origin at the current transform, slid back
## by `rcl` (recoil).
static func draw(T: VecCanvas, w: String, rcl: float = 0.0) -> void:
	T.save()
	T.translate(-rcl, 0.0)
	paint(T, w)
	T.save()
	paint_moving(T, w)
	T.restore()
	T.restore()


## The gun without its moving part; mag = false: magazine out, action or
## cylinder open (a reload).
static func paint(T: VecCanvas, w: String, mag: bool = true) -> void:
	T.save()
	var k: float = WSCALE.get(w, WSCALE["rifle"])
	T.scale(k, k)
	if mag and w in BOX_FED:
		_mag(T, w)
	match w:
		"pistol": _pistol(T)
		"sniper": _sniper(T)
		"shotgun": _shotgun(T)
		"ak": _ak(T)
		"smg": _smg(T)
		"revolver": _revolver(T, mag)
		"hunting": _hunting(T)
		"dbarrel": _dbarrel(T, mag)
		_: _rifle(T)
	T.restore()


## The magazine alone, its middle at the origin.
static func paint_mag(T: VecCanvas, w: String) -> void:
	T.save()
	var k: float = WSCALE.get(w, WSCALE["rifle"])
	T.scale(k, k)
	if w in BOX_FED:
		var c: Vector2 = WELL[w]
		T.translate(-c.x, -c.y)
		_mag(T, w)
	else:
		# A pair of loose rounds.
		var shell := w in ["shotgun", "dbarrel"]
		for i in 2:
			var y := -2.6 + i * 4.4
			_part(T, [Vector2(-4, y), Vector2(4, y), Vector2(4, y + 3.6), Vector2(-4, y + 3.6)], RED if shell else BRASS, y, y + 3.6)
			_part(T, [Vector2(-6, y), Vector2(-3, y), Vector2(-3, y + 3.6), Vector2(-6, y + 3.6)], BRASS, y, y + 3.6)
	T.restore()


static func _mag(T: VecCanvas, w: String) -> void:
	match w:
		"pistol":
			_part(T, [Vector2(-3.4, 14), Vector2(7.6, 14), Vector2(8.6, 21), Vector2(-3.0, 21)], METAL, 14, 21)
		"sniper":
			_part(T, [Vector2(-3, 0), Vector2(6, 0), Vector2(5.6, 9), Vector2(-2.6, 9)], POLY, 0, 9)
			_line(T, -2, 6.4, 5, 6.4, Color(1, 1, 1, 0.16))
		"ak":
			_part(T, [Vector2(12, 0), Vector2(20, 0), Vector4(24, 9, 30, 18), Vector2(22, 22.5), Vector4(15, 12, 12, 0)], RUST, 0, 22)
			for i in 3:
				_line(T, 13.4 + i * 2.0, 5.0 + i * 4.6, 21.0 + i * 2.5, 3.0 + i * 4.6, Color(0, 0, 0, 0.42), 1.1)
			_line(T, 13.4, 2.0, 22.0, 20.0, Color(1, 0.8, 0.6, 0.3), 0.9)
		"smg":
			_part(T, [Vector2(11, 0), Vector2(17.4, 0), Vector4(20, 9, 23, 19), Vector2(17, 21), Vector4(13.4, 10, 11, 0)], METAL, 0, 21)
			for i in 3:
				_line(T, 13.0 + i * 1.4, 6.0 + i * 4.4, 18.6 + i * 1.4, 4.6 + i * 4.4, Color(0, 0, 0, 0.5), 1.0)
		_:
			_part(T, [Vector2(11, 0), Vector2(20, 0), Vector4(21.4, 10, 23, 20), Vector2(14, 22), Vector4(12.4, 11, 11, 0)], TAN, 0, 22)
			for i in 3:
				_line(T, 12.4 + i * 0.7, 6.0 + i * 4.6, 20.6 + i * 0.7, 5.0 + i * 4.6, Color(0, 0, 0, 0.36), 1.1)
			_line(T, 12.6, 2.4, 14.6, 20.0, Color(1, 1, 1, 0.2), 0.9)


## Slide, bolt or pump at rest, in actor units at the gun's origin.
static func paint_moving(T: VecCanvas, w: String) -> void:
	if not TRAVEL.has(w):
		return
	var k: float = WSCALE[w]
	T.scale(k, k)
	match w:
		"pistol":
			_part(T, [Vector2(-5.0, -14.0), Vector2(27.0, -14.0), Vector2(29.0, -11.5), Vector2(29.0, -5.0), Vector2(-5.0, -5.0)], METAL, -14.0, -5.0)
			for i in 5:
				_line(T, -3.4 + i * 1.8, -12.0, -4.2 + i * 1.8, -6.2, Color(0, 0, 0, 0.6), 0.9)
			_dark(T, 10.0, -12.0, 9.0, 4.0)
			_line(T, 10.4, -8.2, 18.6, -8.2, Color("#b08a40"), 0.9)
			_spec(T, -4.0, -13.2, 26.0, 0.6)
			_line(T, 24.0, -11.0, 28.0, -11.0, Color(0, 0, 0, 0.5), 0.8)
			T.fill_style = Color("#14150f")
			T.fill_rect(-3.4, -16.4, 3.0, 2.6)
			T.fill_rect(23.6, -16.6, 2.0, 2.8)
			T.fill_style = Color("#e8f0d8")
			T.fill_rect(24.0, -16.2, 1.2, 1.2)
		"shotgun":
			_part(T, [Vector2(15.0, -6.0), Vector2(33.0, -6.0), Vector4(34.6, -1.0, 33.0, 4.4), Vector2(16.0, 4.4), Vector4(14.4, -1.0, 15.0, -6.0)], WOOD, -6.0, 4.4)
			for i in 6:
				_line(T, 17.6 + i * 2.7, -4.8, 17.6 + i * 2.7, 3.4, Color(0.1, 0.05, 0.02, 0.6), 1.1)
				_line(T, 18.7 + i * 2.7, -4.8, 18.7 + i * 2.7, 0.0, Color(1, 0.85, 0.6, 0.22), 0.7)
		"sniper", "hunting":
			# Bolt body and its bent handle.
			var x0 := -4.0 if w == "sniper" else -2.0
			_part(T, [Vector2(x0 - 5.0, -6.4), Vector2(x0 + 6.0, -6.4), Vector2(x0 + 6.0, -3.6), Vector2(x0 - 5.0, -3.6)], BRIGHT, -6.4, -3.6)
			_line(T, 2.0, -5.0, 3.0, -1.6, Color("#0a0a0a"), 3.4)
			_line(T, 2.0, -5.0, 3.0, -1.6, Color("#9a9ea4"), 1.9)
			_ball(T, 3.2, -0.8, 2.1, Color("#2a2c30"))
		"ak":
			_part(T, [Vector2(4.0, -9.8), Vector2(17.0, -9.8), Vector2(17.0, -6.6), Vector2(4.0, -6.6)], BRIGHT, -9.8, -6.6)
			_line(T, 15.0, -8.0, 16.4, -5.4, Color("#0a0a0a"), 3.0)
			_line(T, 15.0, -8.0, 16.4, -5.4, Color("#8c9096"), 1.6)
		"smg":
			_part(T, [Vector2(7.0, -9.4), Vector2(15.0, -9.4), Vector2(15.0, -6.4), Vector2(7.0, -6.4)], BRIGHT, -9.4, -6.4)
		_:
			_part(T, [Vector2(7.0, -12.6), Vector2(15.5, -12.6), Vector2(15.5, -9.4), Vector2(7.0, -9.4)], BRIGHT, -12.6, -9.4)


static func _line(T: VecCanvas, x0: float, y0: float, x1: float, y1: float, col: Color, w: float = 0.9) -> void:
	T.stroke_style = col
	T.line_width = w
	T.line_cap = "round"
	T.begin_path()
	T.move_to(x0, y0)
	T.line_to(x1, y1)
	T.stroke()


## A recess: port, slot, vent.
static func _dark(T: VecCanvas, x: float, y: float, w: float, h: float) -> void:
	T.fill_style = Color("#070808")
	T.fill_rect(x, y, w, h)
	T.fill_style = Paint.rgba(200, 206, 212, 0.25)
	T.fill_rect(x, y + h, w, 0.7)


static func _ball(T: VecCanvas, x: float, y: float, r: float, col: Color) -> void:
	T.fill_style = Color("#0a0a0a")
	T.begin_path()
	T.arc(x, y, r + 0.8, 0.0, TAU)
	T.fill()
	T.fill_style = T.radial_gradient(x - r * 0.4, y - r * 0.5, 0.0, x, y, r).add_stop(0.0, Paint.shade(col, 0.55)).add_stop(1.0, col)
	T.begin_path()
	T.arc(x, y, r, 0.0, TAU)
	T.fill()


static func _pin(T: VecCanvas, x: float, y: float) -> void:
	T.fill_style = Paint.rgba(0, 0, 0, 0.7)
	T.begin_path()
	T.arc(x, y, 1.0, 0.0, TAU)
	T.fill()
	T.fill_style = Paint.rgba(200, 206, 212, 0.55)
	T.begin_path()
	T.arc(x - 0.2, y - 0.3, 0.5, 0.0, TAU)
	T.fill()


static func _guard(T: VecCanvas, x: float, y: float, len: float = 9.0) -> void:
	# Trigger guard and trigger.
	T.stroke_style = Color("#0c0d0e")
	T.line_width = 1.7
	T.begin_path()
	T.move_to(x, y)
	T.quad_to(x + 0.6, y + 6.4, x - len * 0.4, y + 6.2)
	T.line_to(x - len, y + 5.0)
	T.stroke()
	_line(T, x - len * 0.42, y, x - len * 0.32, y + 3.8, Color("#8a8e94"), 1.1)


## Long grain lines and a varnish light along a wooden part.
static func _grain(T: VecCanvas, pts: Array[Vector2]) -> void:
	for i in pts.size() / 2:
		var a := pts[i * 2]
		var b := pts[i * 2 + 1]
		T.stroke_style = Color(0.16, 0.07, 0.02, 0.5)
		T.line_width = 0.7
		T.begin_path()
		T.move_to(a.x, a.y)
		T.quad_to((a.x + b.x) / 2.0, (a.y + b.y) / 2.0 + 1.3, b.x, b.y)
		T.stroke()


## A part filled with a vertical gradient (top light -> bottom dark).
static func _part(T: VecCanvas, pts: Array, mat: Array[Color], y0: float, y1: float, outline: bool = true) -> void:
	Paint.path(T, pts)
	T.z = 9.0
	T.relief_volume(Vector2(0.0, y0), Vector2(0.0, y1), (y1 - y0) * 0.2)
	T.z = 0.0
	if outline:
		T.stroke_style = OUT
		T.line_width = 1.6
		T.line_join = "round"
		T.stroke()
	T.fill_style = T.linear_gradient(0.0, y0, 0.0, y1).add_stop(0.0, Paint.shade(mat[0], 0.22)).add_stop(0.12, mat[0]).add_stop(0.5, mat[1]).add_stop(1.0, mat[2])
	T.fill()


static func _spec(T: VecCanvas, x0: float, y: float, x1: float, a: float = 0.35) -> void:
	T.stroke_style = Paint.rgba(230, 235, 240, a)
	T.line_width = 0.7
	T.begin_path()
	T.move_to(x0, y)
	T.line_to(x1, y)
	T.stroke()


# ── Art ─────────────────────────────────────────────────────────

static func _rifle(T: VecCanvas) -> void:
	# Carbine: collapsible stock on a buffer tube, flat-top receiver with a
	# dot sight, railed fore-end, gas block with the front sight.
	_part(T, [Vector2(-14.0, -7.0), Vector2(0.0, -7.0), Vector2(0.0, -2.4), Vector2(-14.0, -2.4)], METAL, -7.0, -2.4)
	for i in 3:
		_line(T, -10.0 + i * 3.0, -3.0, -10.0 + i * 3.0, -4.4, Color(0, 0, 0, 0.6))
	_part(T, [Vector2(-25.5, -7.6), Vector2(-11.0, -8.4), Vector2(-9.6, -4.4), Vector2(-12.0, -1.0), Vector2(-15.0, 0.4), Vector2(-22.0, 6.4), Vector2(-26.0, 6.4)], POLY, -8.4, 6.4)
	_line(T, -23.4, -4.0, -13.4, -4.4, Color(0, 0, 0, 0.55), 1.1)
	_line(T, -25.0, -5.6, -25.0, 5.0, Color(1, 1, 1, 0.16), 1.2)
	_part(T, [Vector2(0.6, 1.0), Vector2(8.6, 1.0), Vector2(6.0, 15.0), Vector4(3.0, 17.6, -1.0, 15.6), Vector2(0.0, 8.0)], POLY, 1.0, 17.0)
	for i in 4:
		_line(T, 0.8, 6.0 + i * 2.3, 5.6, 6.6 + i * 2.3, Color(0, 0, 0, 0.42))
	_guard(T, 11.6, 1.4, 6.0)
	_part(T, [Vector2(-2.0, -8.6), Vector2(21.6, -8.6), Vector2(21.6, 1.0), Vector2(20.0, 3.2), Vector2(10.6, 3.2), Vector2(9.0, 1.8), Vector2(-1.0, 1.8)], METAL, -8.6, 3.2)
	_part(T, [Vector2(-3.0, -14.6), Vector2(23.0, -14.6), Vector2(23.0, -8.4), Vector2(-1.0, -8.4)], METAL, -14.6, -8.4)
	_dark(T, 7.0, -12.8, 8.6, 3.6)
	_part(T, [Vector2(22.0, -14.6), Vector2(42.0, -14.0), Vector2(42.0, -5.0), Vector2(22.0, -4.4)], POLY, -14.6, -4.4)
	for i in 5:
		_dark(T, 24.4 + i * 3.4, -11.0, 2.0, 2.6)
		_line(T, 24.6 + i * 3.4, -6.2, 26.4 + i * 3.4, -6.2, Color(1, 1, 1, 0.14), 1.0)
	T.fill_style = Color("#0d0e0f")
	for i in 13:
		T.fill_rect(-1.6 + i * 3.3, -16.4, 2.0, 2.2)
	_part(T, [Vector2(42.0, -9.4), Vector2(63.0, -9.0), Vector2(63.0, -6.0), Vector2(42.0, -5.8)], METAL, -9.4, -5.8)
	_part(T, [Vector2(48.0, -11.4), Vector2(50.0, -17.4), Vector2(52.4, -17.4), Vector2(54.4, -11.4), Vector2(54.4, -5.0), Vector2(48.0, -5.0)], METAL, -17.4, -5.0)
	_part(T, [Vector2(62.0, -10.6), Vector2(69.0, -10.6), Vector2(69.0, -4.4), Vector2(62.0, -4.4)], METAL, -10.6, -4.4)
	_dark(T, 63.8, -9.2, 1.2, 3.2)
	_dark(T, 66.4, -9.2, 1.2, 3.2)
	# Dot sight on its riser.
	_part(T, [Vector2(7.0, -18.0), Vector2(17.0, -18.0), Vector2(17.6, -15.6), Vector2(6.4, -15.6)], METAL, -18.0, -15.6)
	_part(T, [Vector2(6.0, -24.0), Vector2(18.0, -24.6), Vector2(19.0, -17.6), Vector2(6.0, -18.0)], POLY, -24.6, -17.6)
	T.fill_style = Color("#c8402c")
	T.fill_rect(17.2, -22.8, 1.3, 3.6)
	_line(T, 7.4, -23.0, 16.0, -23.4, Color(1, 1, 1, 0.4))
	_spec(T, -1.0, -13.8, 22.0, 0.5)
	_line(T, 43.0, -8.8, 62.0, -8.4, Color(1, 1, 1, 0.42), 0.8)
	for q: Vector2 in [Vector2(1.6, -3.4), Vector2(18.4, -5.4)]:
		_pin(T, q.x, q.y)
	_line(T, -1.4, 1.0, 8.0, 1.0, Color(1, 1, 1, 0.2))


static func _pistol(T: VecCanvas) -> void:
	# Polymer frame, stippled grip; the slide is the moving part.
	_part(T, [Vector2(26.0, -11.4), Vector2(42.0, -11.0), Vector2(42.0, -7.0), Vector2(26.0, -6.6)], BRIGHT, -11.4, -6.6)
	_line(T, 38.4, -10.8, 38.4, -7.2, Color(0, 0, 0, 0.5), 0.9)
	_line(T, 41.0, -10.4, 41.0, -7.6, Color("#050505"), 1.4)
	_part(T, [Vector2(-3.4, -1.0), Vector2(9.0, -1.0), Vector2(8.4, 8.0), Vector2(8.8, 18.6), Vector2(-2.6, 19.0), Vector4(-6.0, 9.0, -4.6, 2.0)], POLY, -1.0, 19.0)
	for y in 4:
		for x in 3:
			_line(T, -1.6 + x * 3.0 + (y % 2) * 1.2, 6.0 + y * 3.0, -0.8 + x * 3.0 + (y % 2) * 1.2, 6.8 + y * 3.0, Color(1, 1, 1, 0.24), 0.9)
	_guard(T, 17.0, 0.2, 9.0)
	_part(T, [Vector2(-7.0, -6.0), Vector2(-3.0, -5.6), Vector2(26.0, -5.6), Vector2(26.0, -1.0), Vector2(18.0, 0.6), Vector2(-3.0, 1.0)], POLY, -6.0, 1.0)
	_pin(T, 11.0, -2.2)
	for i in 3:
		_dark(T, 19.4 + i * 2.2, -1.6, 1.1, 1.2)


static func _sniper(T: VecCanvas) -> void:
	# Precision rifle: thumbhole stock with a cheek rest, long fluted
	# barrel, can, big scope.
	_part(T, [Vector2(-28.0, -9.0), Vector2(-14.0, -10.0), Vector2(-14.0, -6.0), Vector2(-28.0, -5.0)], POLY, -10.0, -5.0)
	_part(T, [Vector2(-30.5, -6.4), Vector2(-12.0, -7.6), Vector2(16.0, -5.0), Vector2(30.0, -4.0), Vector2(30.0, 0.6), Vector2(8.0, 2.2), Vector2(-3.4, 2.0), Vector2(-3.0, 13.0), Vector4(-5.4, 16.4, -9.0, 13.6), Vector2(-10.0, 4.6), Vector2(-17.0, 3.0), Vector2(-22.0, 6.6), Vector2(-30.5, 6.6)], WOOD, -7.6, 15.0)
	_dark(T, -16.6, -2.6, 6.4, 3.0)
	_grain(T, [Vector2(-29.0, 2.0), Vector2(-18.0, 1.6), Vector2(-28.0, -3.0), Vector2(-18.0, -3.4), Vector2(10.0, -1.6), Vector2(28.0, -1.8)])
	_part(T, [Vector2(-32.0, -6.6), Vector2(-29.6, -6.6), Vector2(-29.6, 6.8), Vector2(-32.0, 6.8)], POLY, -6.6, 6.8)
	_guard(T, 8.0, 1.8, 8.0)
	_part(T, [Vector2(-12.0, -8.4), Vector2(16.0, -8.4), Vector2(16.0, -3.0), Vector2(-12.0, -3.0)], METAL, -8.4, -3.0)
	_dark(T, 4.0, -7.4, 8.0, 2.6)
	_part(T, [Vector2(16.0, -7.4), Vector2(64.0, -6.4), Vector2(64.0, -2.4), Vector2(16.0, -1.8)], METAL, -7.4, -1.8)
	_line(T, 26.0, -4.2, 58.0, -4.0, Color(0, 0, 0, 0.55), 1.0)
	_line(T, 17.0, -6.6, 63.0, -5.7, Color(1, 1, 1, 0.42), 0.8)
	_part(T, [Vector2(63.0, -8.4), Vector2(78.0, -8.4), Vector2(78.0, 0.4), Vector2(63.0, 0.4)], POLY, -8.4, 0.4)
	for i in 3:
		_line(T, 66.4 + i * 3.6, -7.4, 66.4 + i * 3.6, -0.6, Color(0, 0, 0, 0.5), 1.0)
	# Folded bipod under the fore-end.
	_line(T, 28.0, 0.6, 46.0, 2.6, Color("#0a0b0c"), 2.6)
	_line(T, 28.0, 0.6, 46.0, 2.6, Color("#4a4e53"), 1.2)
	_scope(T, -9.0, 22.0, -19.4)


## A scope from x0 to x1 with its axis at y, rings and turrets.
static func _scope(T: VecCanvas, x0: float, x1: float, y: float) -> void:
	var m := (x0 + x1) / 2.0
	for x: float in [x0 + 8.0, x1 - 11.0]:
		_part(T, [Vector2(x, y), Vector2(x + 3.4, y), Vector2(x + 3.8, -8.0), Vector2(x - 0.4, -8.0)], METAL, y, -8.0)
	_part(T, [Vector2(x0, y - 3.6), Vector2(x0 + 4.4, y - 3.4), Vector2(x0 + 7.0, y - 2.2), Vector2(x1 - 9.0, y - 2.2), Vector2(x1 - 5.0, y - 4.4), Vector2(x1, y - 4.4), Vector2(x1, y + 4.4), Vector2(x1 - 5.0, y + 4.4), Vector2(x1 - 9.0, y + 2.2), Vector2(x0 + 7.0, y + 2.2), Vector2(x0 + 4.4, y + 3.4), Vector2(x0, y + 3.6)], METAL, y - 4.4, y + 4.4)
	_part(T, [Vector2(m - 2.0, y - 5.4), Vector2(m + 2.0, y - 5.4), Vector2(m + 2.0, y - 2.0), Vector2(m - 2.0, y - 2.0)], POLY, y - 5.4, y - 2.0)
	_line(T, x1 - 0.9, y - 3.2, x1 - 0.9, y + 3.2, Color("#7ac0e0"), 1.5)
	_line(T, x0 + 6.0, y - 1.4, x1 - 9.0, y - 1.4, Color(1, 1, 1, 0.5), 0.8)
	_line(T, x1 - 4.6, y - 3.4, x1 - 2.0, y - 3.4, Color(1, 1, 1, 0.5), 0.8)


static func _shotgun(T: VecCanvas) -> void:
	# Pump gun: round receiver, barrel over the magazine tube, shell
	# holder on the side.
	_part(T, [Vector2(-26.5, -5.6), Vector2(-6.0, -10.6), Vector2(-4.0, -4.0), Vector2(-1.0, 3.0), Vector2(5.0, 4.0), Vector4(9.0, 9.0, 6.0, 16.0), Vector4(2.0, 18.0, 0.6, 14.0), Vector2(-3.0, 7.0), Vector2(-12.0, 4.6), Vector2(-26.5, 7.4)], WOOD, -10.6, 14.0)
	_grain(T, [Vector2(-25.0, 3.0), Vector2(-9.0, 1.0), Vector2(-25.0, -1.4), Vector2(-10.0, -4.4)])
	_part(T, [Vector2(-28.6, -6.0), Vector2(-26.0, -6.0), Vector2(-26.0, 7.8), Vector2(-28.6, 7.8)], POLY, -6.0, 7.8)
	_guard(T, 15.0, 3.4, 9.0)
	_part(T, [Vector2(13.0, -13.0), Vector2(50.0, -12.6), Vector2(50.0, -7.8), Vector2(13.0, -7.4)], METAL, -13.0, -7.4)
	_part(T, [Vector2(13.0, -7.0), Vector2(44.0, -7.0), Vector2(46.0, -5.6), Vector2(46.0, -3.0), Vector2(44.0, -1.6), Vector2(13.0, -1.6)], METAL, -7.0, -1.6)
	_part(T, [Vector2(40.0, -13.4), Vector2(42.6, -13.4), Vector2(42.6, -1.2), Vector2(40.0, -1.2)], METAL, -13.4, -1.2)
	_part(T, [Vector2(-7.0, -11.6), Vector4(-5.0, -14.0, 0.0, -14.0), Vector2(14.6, -14.0), Vector2(14.6, 3.6), Vector2(-3.0, 3.6), Vector2(-7.0, -2.0)], METAL, -14.0, 3.6)
	_dark(T, 4.0, -11.8, 8.4, 3.6)
	for i in 4:
		_part(T, [Vector2(-3.0 + i * 3.6, -5.6), Vector2(-0.6 + i * 3.6, -5.6), Vector2(-0.6 + i * 3.6, 1.6), Vector2(-3.0 + i * 3.6, 1.6)], RED, -5.6, 1.6)
		_line(T, -2.4 + i * 3.6, 1.0, -1.2 + i * 3.6, 1.0, Color("#e0b45a"), 1.5)
	_spec(T, -4.0, -13.2, 13.6, 0.5)
	_line(T, 15.0, -12.2, 49.0, -11.9, Color(1, 1, 1, 0.45), 0.8)
	_line(T, 49.0, -11.6, 49.0, -8.8, Color("#050505"), 1.4)
	_ball(T, 47.6, -14.2, 0.9, Color("#e0b040"))


static func _ak(T: VecCanvas) -> void:
	# Stamped receiver, laminated wood, gas tube, hooded front sight,
	# slanted brake.
	_part(T, [Vector2(-28.0, -4.6), Vector2(-7.0, -9.6), Vector2(-5.0, -8.0), Vector2(-5.0, 0.6), Vector2(-14.0, 2.4), Vector2(-28.0, 8.0)], WOOD, -9.6, 8.0)
	_grain(T, [Vector2(-27.0, 4.6), Vector2(-9.0, -1.0), Vector2(-27.0, 1.0), Vector2(-9.0, -4.0)])
	_line(T, -28.0, -4.0, -28.0, 7.6, Color("#1a1c1e"), 2.0)
	_part(T, [Vector2(0.0, 1.0), Vector2(7.6, 1.0), Vector2(4.4, 15.0), Vector4(1.0, 17.0, -2.4, 14.6), Vector2(-1.0, 7.0)], WOOD, 1.0, 16.0)
	_guard(T, 11.6, 1.6, 7.0)
	_part(T, [Vector2(-6.0, -9.0), Vector2(25.0, -9.0), Vector2(25.0, 2.0), Vector2(-5.0, 2.0)], METAL, -9.0, 2.0)
	_part(T, [Vector2(-6.4, -10.0), Vector4(-5.0, -14.0, 0.0, -14.0), Vector2(23.0, -13.6), Vector2(23.0, -8.6), Vector2(-6.0, -8.6)], METAL, -14.0, -8.6)
	_dark(T, 4.4, -9.8, 12.6, 3.2)
	for i in 4:
		_line(T, 0.0 + i * 5.0, -13.0, 0.0 + i * 5.0, -10.4, Color(0, 0, 0, 0.45), 1.0)
	_line(T, 4.0, -3.4, 15.0, -2.6, Color("#0c0d0e"), 1.8)
	_line(T, 4.4, -3.8, 14.0, -3.1, Color(1, 1, 1, 0.3), 0.7)
	for q: Vector2 in [Vector2(-2.6, -1.0), Vector2(9.0, 0.0), Vector2(22.0, -1.0)]:
		_pin(T, q.x, q.y)
	_part(T, [Vector2(38.0, -9.6), Vector2(64.0, -9.0), Vector2(64.0, -6.0), Vector2(38.0, -5.4)], METAL, -9.6, -5.4)
	_part(T, [Vector2(24.6, -9.4), Vector2(41.0, -8.8), Vector2(41.0, -2.4), Vector4(32.0, 0.6, 24.6, 0.0)], WOOD, -9.4, 0.4)
	_part(T, [Vector2(25.0, -14.8), Vector2(39.0, -14.4), Vector2(39.0, -10.0), Vector2(25.0, -9.8)], WOOD, -14.8, -9.8)
	_dark(T, 29.0, -10.6, 7.0, 1.3)
	_part(T, [Vector2(39.0, -14.4), Vector2(50.0, -13.8), Vector2(52.0, -9.0), Vector2(39.0, -10.0)], METAL, -14.4, -9.4)
	_part(T, [Vector2(21.0, -17.0), Vector2(27.0, -15.2), Vector2(27.0, -13.0), Vector2(21.0, -13.0)], METAL, -17.0, -13.0)
	_part(T, [Vector2(56.0, -19.0), Vector2(60.4, -19.0), Vector2(60.8, -9.0), Vector2(55.0, -9.0)], METAL, -19.0, -9.0)
	_part(T, [Vector2(62.4, -10.4), Vector2(68.6, -9.6), Vector2(67.0, -4.4), Vector2(62.4, -4.6)], METAL, -10.4, -4.4)
	_spec(T, -2.0, -13.2, 22.0, 0.5)
	_line(T, 27.0, -13.8, 37.0, -13.6, Color(1, 0.85, 0.6, 0.4), 0.9)
	_line(T, 42.0, -8.9, 61.0, -8.4, Color(1, 1, 1, 0.4), 0.8)


static func _smg(T: VecCanvas) -> void:
	# Compact submachine gun: wire stock, drum rear sight, slim fore-end
	# with grooves, ringed front sight.
	T.stroke_style = Color("#0a0b0c")
	T.line_width = 3.0
	for pass_ in 2:
		T.begin_path()
		T.move_to(-4.0, -8.0)
		T.line_to(-19.0, -7.0)
		T.line_to(-20.0, 5.0)
		T.move_to(-4.0, -3.0)
		T.line_to(-19.0, 0.6)
		T.stroke()
		T.stroke_style = Color("#666b71")
		T.line_width = 1.3
	_line(T, -20.4, -7.4, -20.8, 5.4, Color("#17181a"), 3.0)
	_part(T, [Vector2(0.0, 1.0), Vector2(8.0, 1.0), Vector2(6.0, 13.6), Vector4(3.0, 16.0, -1.6, 14.0), Vector2(-1.0, 7.0)], POLY, 1.0, 15.0)
	for i in 3:
		_line(T, 0.0, 6.0 + i * 2.4, 5.4, 6.5 + i * 2.4, Color(1, 1, 1, 0.14))
	_guard(T, 11.4, 1.6, 6.0)
	_part(T, [Vector2(-5.0, -12.0), Vector2(20.0, -12.0), Vector2(20.0, 0.0), Vector2(18.6, 2.8), Vector2(9.6, 2.8), Vector2(8.0, 1.8), Vector2(-4.0, 1.8)], METAL, -12.0, 2.8)
	_line(T, -4.0, -4.8, 19.4, -4.8, Color(0, 0, 0, 0.55), 1.0)
	_dark(T, 6.6, -9.8, 9.0, 3.6)
	_part(T, [Vector2(19.6, -8.6), Vector2(34.0, -8.0), Vector4(35.6, -2.0, 34.0, 2.4), Vector2(22.0, 3.4), Vector2(19.6, 1.6)], POLY, -8.6, 3.4)
	for i in 4:
		_line(T, 22.4 + i * 3.0, -5.4, 22.4 + i * 3.0, 1.4, Color(1, 1, 1, 0.17), 1.0)
	_part(T, [Vector2(20.0, -13.0), Vector2(34.0, -13.0), Vector2(34.0, -9.4), Vector2(20.0, -9.0)], METAL, -13.0, -9.0)
	_part(T, [Vector2(34.0, -8.4), Vector2(44.0, -8.4), Vector2(44.0, -3.8), Vector2(34.0, -3.8)], METAL, -8.4, -3.8)
	_line(T, 43.2, -7.4, 43.2, -4.8, Color("#050505"), 1.4)
	_part(T, [Vector2(-3.0, -16.8), Vector2(3.0, -16.8), Vector2(4.0, -12.0), Vector2(-4.0, -12.0)], METAL, -16.8, -12.0)
	T.stroke_style = Color("#0c0d0e")
	T.line_width = 1.8
	T.begin_path()
	T.arc(31.0, -15.4, 2.5, 0.0, TAU)
	T.stroke()
	_line(T, 31.0, -13.4, 31.0, -15.6, Color("#9a9ea4"), 1.0)
	_line(T, 22.0, -11.0, 25.4, -14.0, Color("#0c0d0e"), 2.2)
	_spec(T, -4.0, -11.2, 19.0, 0.5)
	_pin(T, 0.6, -1.8)
	_pin(T, 17.0, -1.8)


static func _revolver(T: VecCanvas, closed: bool = true) -> void:
	# Big frame, fluted cylinder, ribbed barrel with an under-lug.
	_part(T, [Vector2(-3.4, -4.0), Vector2(5.4, -2.0), Vector2(6.4, 6.0), Vector4(9.6, 13.0, 8.6, 18.0), Vector4(3.0, 20.6, -0.6, 18.0), Vector4(-0.4, 8.0, -4.6, 2.0)], WOOD, -4.0, 19.0)
	for i in 4:
		_line(T, -0.6 + i * 0.7, 5.0 + i * 3.0, 6.2 + i * 0.5, 6.4 + i * 3.0, Color(0.14, 0.06, 0.02, 0.55))
	_ball(T, 2.6, 8.0, 0.9, Color("#c8a050"))
	_guard(T, 15.6, 1.8, 9.0)
	_part(T, [Vector2(-5.0, -7.6), Vector2(-1.0, -12.4), Vector2(26.0, -12.4), Vector2(26.0, 2.2), Vector2(2.0, 2.2), Vector2(-4.0, -2.0)], METAL, -12.4, 2.2)
	if closed:
		_cylinder(T)
	else:
		_dark(T, 10.4, -10.0, 13.0, 10.0)
		T.save()
		T.translate(0.0, 10.0)
		_cylinder(T)
		T.restore()
	_part(T, [Vector2(25.0, -12.4), Vector2(44.0, -11.6), Vector2(44.0, -5.0), Vector2(41.0, -2.6), Vector2(25.0, -2.0)], METAL, -12.4, -2.0)
	_line(T, 26.0, -5.4, 41.0, -5.4, Color(0, 0, 0, 0.55), 1.0)
	_part(T, [Vector2(25.0, -14.0), Vector2(39.0, -13.6), Vector2(42.6, -16.4), Vector2(43.6, -11.6), Vector2(25.0, -11.6)], METAL, -16.4, -11.6)
	# Hammer spur.
	_part(T, [Vector2(-3.0, -10.0), Vector2(-7.4, -14.4), Vector2(-5.0, -15.4), Vector2(0.4, -11.6)], BRIGHT, -15.4, -10.0)
	_spec(T, 27.0, -10.8, 42.0, 0.6)
	_line(T, 43.2, -10.0, 43.2, -7.0, Color("#050505"), 1.4)
	_pin(T, 7.0, -1.0)


static func _cylinder(T: VecCanvas) -> void:
	_part(T, [Vector2(10.6, -11.4), Vector2(23.0, -11.4), Vector4(24.6, -5.0, 23.0, 1.0), Vector2(10.6, 1.0), Vector4(9.0, -5.0, 10.6, -11.4)], BRIGHT, -11.4, 1.0)
	for y: float in [-8.6, -4.9, -1.4]:
		_line(T, 14.6, y, 22.6, y, Color(0, 0, 0, 0.62), 1.5)
		_line(T, 15.0, y - 1.2, 22.0, y - 1.2, Color(1, 1, 1, 0.3), 0.6)


static func _hunting(T: VecCanvas) -> void:
	# Sporting rifle: walnut to the fore-end with a dark tip, slim blued
	# barrel, small scope, leather sling loop.
	_part(T, [Vector2(-31.0, -4.6), Vector2(-17.0, -8.0), Vector2(-8.0, -7.6), Vector2(-3.0, -4.0), Vector2(18.0, -4.4), Vector2(42.0, -4.0), Vector2(42.0, 0.6), Vector2(20.0, 2.6), Vector2(3.6, 2.4), Vector4(0.0, 4.0, -1.0, 11.0), Vector4(-4.0, 13.0, -6.6, 10.0), Vector4(-7.0, 4.0, -13.0, 3.0), Vector2(-31.0, 7.0)], WOOD, -8.0, 11.0)
	_grain(T, [Vector2(-30.0, 3.6), Vector2(-14.0, 0.0), Vector2(-29.0, -0.6), Vector2(-14.0, -4.4), Vector2(12.0, 0.0), Vector2(38.0, -1.4)])
	for i in 4:
		_line(T, 20.0 + i * 3.0, -2.6, 22.0 + i * 3.0, 1.4, Color(0.14, 0.06, 0.02, 0.5), 0.8)
		_line(T, 22.0 + i * 3.0, -2.6, 20.0 + i * 3.0, 1.4, Color(0.14, 0.06, 0.02, 0.5), 0.8)
	_part(T, [Vector2(41.0, -4.2), Vector2(46.0, -3.4), Vector2(46.0, -0.6), Vector2(41.0, 0.8)], POLY, -4.2, 0.8)
	_part(T, [Vector2(-32.4, -4.8), Vector2(-30.4, -4.8), Vector2(-30.4, 7.2), Vector2(-32.4, 7.2)], RUST, -4.8, 7.2)
	_guard(T, 9.0, 2.0, 7.0)
	_part(T, [Vector2(-7.0, -8.0), Vector2(17.0, -8.4), Vector2(17.0, -3.0), Vector2(-5.0, -3.0)], METAL, -8.4, -3.0)
	_dark(T, 5.0, -7.2, 7.4, 2.4)
	_part(T, [Vector2(17.0, -7.2), Vector2(78.0, -5.6), Vector2(78.0, -2.8), Vector2(17.0, -2.8)], METAL, -7.2, -2.8)
	_line(T, 18.0, -6.3, 77.0, -4.9, Color(0.8, 0.88, 1.0, 0.5), 0.8)
	_part(T, [Vector2(72.0, -9.0), Vector2(74.6, -9.0), Vector2(75.0, -5.4), Vector2(71.4, -5.4)], METAL, -9.0, -5.4)
	_scope(T, -5.0, 17.0, -16.0)


static func _dbarrel(T: VecCanvas, closed: bool = true) -> void:
	# Coach gun: straight wood stock, engraved action, two barrels and a
	# splinter fore-end; opened, the barrels hang from the hinge.
	_part(T, [Vector2(-26.5, -5.0), Vector2(-5.0, -10.4), Vector2(0.0, -5.0), Vector2(5.0, 3.0), Vector4(8.6, 9.0, 6.0, 15.4), Vector4(2.0, 17.4, 0.6, 13.0), Vector2(-3.0, 6.6), Vector2(-13.0, 4.4), Vector2(-26.5, 7.4)], WOOD, -10.4, 14.0)
	_grain(T, [Vector2(-25.0, 3.4), Vector2(-9.0, 0.6), Vector2(-25.0, -1.0), Vector2(-9.0, -4.6)])
	_line(T, -26.8, -4.6, -26.8, 7.0, Color("#c8a050"), 1.6)
	_guard(T, 13.6, 3.2, 8.0)
	T.save()
	if not closed:
		T.translate(12.0, 1.0)
		T.rotate(0.5)
		T.translate(-12.0, -1.0)
	_part(T, [Vector2(12.0, -7.8), Vector2(54.0, -7.4), Vector2(54.0, -3.6), Vector2(12.0, -3.0)], METAL, -7.8, -3.0)
	_part(T, [Vector2(12.0, -12.6), Vector2(54.0, -12.0), Vector2(54.0, -7.8), Vector2(12.0, -7.4)], METAL, -12.6, -7.4)
	_part(T, [Vector2(14.0, -4.4), Vector2(32.0, -4.0), Vector4(34.6, -2.0, 32.0, 0.6), Vector2(18.0, 3.6), Vector2(13.0, 3.0)], WOOD, -4.4, 3.6)
	_grain(T, [Vector2(16.0, 0.4), Vector2(30.0, -1.4)])
	_line(T, 13.0, -11.8, 53.0, -11.3, Color(1, 1, 1, 0.5), 0.8)
	_line(T, 13.0, -7.0, 53.0, -6.7, Color(1, 1, 1, 0.28), 0.7)
	_line(T, 53.2, -11.0, 53.2, -9.0, Color("#040404"), 1.6)
	_line(T, 53.2, -6.4, 53.2, -4.8, Color("#040404"), 1.6)
	_ball(T, 51.6, -13.2, 0.8, Color("#e0b040"))
	T.restore()
	_part(T, [Vector2(-5.0, -10.6), Vector2(12.6, -12.6), Vector2(12.6, 3.4), Vector2(-1.0, 3.4), Vector2(-5.0, -3.0)], BRIGHT, -12.6, 3.4)
	T.stroke_style = Color(0.1, 0.1, 0.12, 0.6)
	T.line_width = 0.7
	T.begin_path()
	T.move_to(-1.0, -3.0)
	T.bezier_to(3.0, -12.0, 5.0, 2.0, 10.0, -7.0)
	T.stroke()
	# Two exposed hammers.
	_line(T, -2.4, -10.0, -5.4, -14.0, Color("#0a0a0a"), 2.6)
	_line(T, -2.4, -10.0, -5.4, -14.0, Color("#8c9096"), 1.2)
	_pin(T, 10.0, 0.6)
