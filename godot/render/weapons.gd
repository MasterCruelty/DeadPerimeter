class_name Weapons
## Weapon sprites (port of src/render/weapons.js), drawn in weapon-local
## "art units" (pistol grip near the origin, muzzle towards +x) and
## scaled per weapon by WSCALE so the guns are in proportion with a
## ~60 px soldier.
##
## Style: dark outline, metallic / polymer / wood fills with a top-lit
## gradient and a thin specular edge, matching the shaded actors.

const WSCALE := {rifle = 0.42, shotgun = 0.44, sniper = 0.4, pistol = 0.3, ak = 0.42, smg = 0.42, revolver = 0.32, hunting = 0.4, dbarrel = 0.44}

## Reference points in art units, used by the actor rig and the muzzle
## flash / light code: butt (end of the stock, on the shoulder), grip
## (middle of the trigger hand), fore (where the support hand lifts from
## below), muzzle, glass (front lens of the marksman's scope).
const WPOINTS := {
	rifle = {butt = Vector2(-25, -1), grip = Vector2(1.4, 5.6), fore = Vector2(26.5, -2.8), muzzle = Vector2(69, -7.5)},
	shotgun = {butt = Vector2(-26, 0), grip = Vector2(-1.4, 6.4), fore = Vector2(23, 1.8), muzzle = Vector2(50, -10)},
	sniper = {butt = Vector2(-30, -1), grip = Vector2(-8, 2), fore = Vector2(23, 1.6), muzzle = Vector2(78, -5.4), glass = Vector2(21.4, -15.8)},
	pistol = {butt = Vector2(-4, 6), grip = Vector2(-1.4, 5.4), fore = Vector2(0.6, 6.4), muzzle = Vector2(31, -10.4)},
	ak = {butt = Vector2(-27, -1), grip = Vector2(1, 6.6), fore = Vector2(26, -1), muzzle = Vector2(68, -7.4)},
	smg = {butt = Vector2(-19, -2), grip = Vector2(1.6, 6), fore = Vector2(27, 0.6), muzzle = Vector2(44, -6)},
	revolver = {butt = Vector2(-4, 6), grip = Vector2(-1.4, 5.4), fore = Vector2(0.6, 6.4), muzzle = Vector2(43, -9.4)},
	hunting = {butt = Vector2(-31, -1), grip = Vector2(-9, 1.6), fore = Vector2(23, 1.6), muzzle = Vector2(78, -5.4)},
	dbarrel = {butt = Vector2(-26, 0), grip = Vector2(-7.4, 1.4), fore = Vector2(23, 0.6), muzzle = Vector2(54, -8.4)},
}
## Stocks held at the wrist; the others have a pistol grip.
const WRIST: Array[String] = ["sniper", "hunting", "dbarrel"]

const OUT := Color(6.0 / 255.0, 6.0 / 255.0, 5.0 / 255.0, 0.95)
const METAL: Array[Color] = [Color("#6a6f76"), Color("#34383d"), Color("#15171a")]
const POLY: Array[Color] = [Color("#484b4c"), Color("#28292a"), Color("#101111")]
const TAN: Array[Color] = [Color("#8a7a58"), Color("#5e5038"), Color("#3a3020")]
const RUST: Array[Color] = [Color("#7a4a34"), Color("#4c2a1e"), Color("#24140e")]
const RED: Array[Color] = [Color("#b04030"), Color("#7a2018"), Color("#40100c")]
const BRASS: Array[Color] = [Color("#e0b45a"), Color("#a87a2c"), Color("#5a3e14")]
const BRIGHT: Array[Color] = [Color("#aeb4ba"), Color("#70757c"), Color("#34373c")]
const WOOD: Array[Color] = [Color("#96602f"), Color("#683e1e"), Color("#321d0e")]
const OLIVE: Array[Color] = [Color("#5c614a"), Color("#3b3f30"), Color("#1d1f17")]
const BLUED: Array[Color] = [Color("#575d66"), Color("#2b2f35"), Color("#121417")]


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
const TRAVEL := {rifle = 2.6, ak = 3.2, smg = 2.8, pistol = 2.6, shotgun = 4.4, sniper = 3.6, hunting = 3.6}
## Where the magazine (or the loading gate) is, in art units.
const WELL := {rifle = Vector2(16, 13), ak = Vector2(19, 13), smg = Vector2(16, 12), pistol = Vector2(-3, 16), sniper = Vector2(5, 5), hunting = Vector2(6, -4), shotgun = Vector2(6, 2), dbarrel = Vector2(14, -8), revolver = Vector2(14, 1)}
## Guns fed by a box magazine that drops free.
const BOX_FED: Array[String] = ["rifle", "ak", "smg", "pistol", "sniper"]
## Handle of the bolt, for the hand that works it.
const BOLT := {sniper = Vector2(1, -2), hunting = Vector2(1, -2)}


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
			_part(T, [Vector2(-6.6, 11), Vector2(1.4, 11), Vector2(1.0, 16.6), Vector2(3.0, 16.9), Vector2(2.6, 18.8), Vector2(-9.0, 18.2), Vector2(-8.6, 16.2)], POLY, 11, 18.8)
		"sniper":
			_part(T, [Vector2(0.6, 0), Vector2(9.4, 0), Vector2(9.0, 6.6), Vector2(1.0, 6.6)], METAL, 0, 6.6)
			_line(T, 2, 5.0, 8, 5.0, Color(1, 1, 1, 0.18))
		"ak":
			_part(T, [Vector2(10.8, -2), Vector2(19.0, -2), Vector4(21.0, 9, 28.6, 17.4), Vector2(21.0, 23.0), Vector4(12.6, 13, 10.8, -2)], RUST, -2, 23)
			for i in 4:
				_line(T, 13.0 + i * 1.9, 5.4 + i * 4.0, 20.0 + i * 2.0, 3.4 + i * 3.7, Color(0, 0, 0, 0.42), 1.0)
			_line(T, 17.4, 1.0, 24.6, 17.6, Color(1, 0.8, 0.6, 0.26), 0.9)
			_line(T, 20.8, 22.2, 28.0, 17.0, Color(0, 0, 0, 0.6), 1.4)
		"smg":
			_part(T, [Vector2(11.4, 0), Vector2(17.2, 0), Vector4(18.6, 10, 22.4, 20), Vector2(16.4, 22), Vector4(12.6, 11, 11.4, 0)], BLUED, 0, 22)
			for i in 4:
				_line(T, 13.4 + i * 1.0, 5.6 + i * 3.8, 17.6 + i * 1.1, 4.6 + i * 3.8, Color(0, 0, 0, 0.5), 0.9)
			_line(T, 16.0, 2.0, 20.6, 19.0, Color(1, 1, 1, 0.16), 0.8)
		_:
			_part(T, [Vector2(11.4, 0), Vector2(19.4, 0), Vector4(20.2, 10, 23.2, 20), Vector2(15.4, 22.4), Vector4(12.0, 12, 11.4, 0)], TAN, 0, 22.4)
			for i in 4:
				_line(T, 13.0 + i * 0.5, 5.4 + i * 3.6, 19.4 + i * 0.6, 4.4 + i * 3.6, Color(0, 0, 0, 0.32), 1.0)
			_line(T, 12.8, 2.4, 16.0, 20.4, Color(1, 1, 1, 0.2), 0.9)
			_line(T, 15.2, 21.2, 22.8, 18.8, Color(0, 0, 0, 0.55), 1.3)


## Slide, bolt or pump at rest, in actor units at the gun's origin.
static func paint_moving(T: VecCanvas, w: String) -> void:
	if not TRAVEL.has(w):
		return
	var k: float = WSCALE[w]
	T.scale(k, k)
	match w:
		"pistol":
			_part(T, [Vector2(-7.0, -13.6), Vector2(-6.2, -14.4), Vector2(29.0, -14.4), Vector2(30.6, -12.8), Vector2(30.6, -6.2), Vector2(-7.0, -6.2)], BLUED, -14.4, -6.2)
			for i in 6:
				_line(T, -5.2 + i * 1.5, -13.0, -5.2 + i * 1.5, -7.4, Color(0, 0, 0, 0.6), 0.7)
			_dark(T, 9.4, -13.8, 8.4, 3.4)
			_line(T, 10.0, -10.9, 17.0, -10.9, Color("#b08a40"), 0.8)
			_spec(T, -5.4, -13.7, 28.6, 0.5)
			_line(T, 18.6, -9.4, 29.6, -9.4, Color(0, 0, 0, 0.35), 0.7)
			_line(T, -6.4, -6.6, 30.0, -6.6, Color(1, 1, 1, 0.14), 0.6)
			T.fill_style = Color("#101112")
			T.fill_rect(-5.6, -16.2, 3.6, 2.0)
			T.fill_rect(26.4, -16.2, 1.8, 2.0)
			T.fill_style = Color("#d8ecc8")
			T.fill_rect(26.8, -15.9, 1.0, 1.0)
		"shotgun":
			_part(T, [Vector2(17.0, -8.0), Vector2(33.0, -8.0), Vector2(34.4, -6.0), Vector2(33.4, 0.8), Vector2(31.0, 2.0), Vector2(18.6, 2.0), Vector2(16.4, 0.0)], POLY, -8.0, 2.0)
			for i in 6:
				_line(T, 18.8 + i * 2.5, -6.4, 18.8 + i * 2.5, 0.8, Color(0, 0, 0, 0.62), 1.1)
				_line(T, 19.8 + i * 2.5, -6.4, 19.8 + i * 2.5, -2.4, Color(1, 1, 1, 0.17), 0.7)
		"sniper", "hunting":
			# Bolt body and its handle, turned down.
			_part(T, [Vector2(-10.4, -8.0), Vector2(1.0, -8.0), Vector2(1.0, -5.0), Vector2(-10.4, -5.0)], BRIGHT, -8.0, -5.0)
			_part(T, [Vector2(-13.0, -8.6), Vector2(-9.8, -8.6), Vector2(-9.8, -4.6), Vector2(-13.0, -4.6)], BLUED, -8.6, -4.6)
			_line(T, -1.2, -6.2, 0.8, -2.8, Color("#0a0a0a"), 3.0)
			_line(T, -1.2, -6.2, 0.8, -2.8, Color("#9a9ea4"), 1.6)
			_ball(T, 1.2, -1.8, 1.9, Color("#2a2c30"))
		"ak":
			_part(T, [Vector2(4.0, -10.4), Vector2(17.0, -10.4), Vector2(17.0, -7.8), Vector2(4.0, -7.8)], BRIGHT, -10.4, -7.8)
			_line(T, 15.6, -9.0, 17.6, -7.0, Color("#0a0a0a"), 2.8)
			_line(T, 15.6, -9.0, 17.6, -7.0, Color("#8c9096"), 1.4)
		"smg":
			_part(T, [Vector2(6.6, -10.4), Vector2(14.4, -10.4), Vector2(14.4, -7.8), Vector2(6.6, -7.8)], BRIGHT, -10.4, -7.8)
		_:
			_part(T, [Vector2(8.6, -11.0), Vector2(16.2, -11.0), Vector2(16.2, -8.4), Vector2(8.6, -8.4)], BRIGHT, -11.0, -8.4)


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

## A turned part lying along the gun: barrel, tube, scope. Lit along its
## upper third, with a little of the ground's light back from below.
static func _round(T: VecCanvas, x0: float, x1: float, y: float, r0: float, r1: float, mat: Array[Color]) -> void:
	Paint.path(T, [Vector2(x0, y - r0), Vector2(x1, y - r1), Vector2(x1, y + r1), Vector2(x0, y + r0)])
	var r := maxf(r0, r1)
	T.z = 9.0
	T.relief_volume(Vector2(0.0, y - r), Vector2(0.0, y + r), r * 0.5)
	T.z = 0.0
	T.stroke_style = OUT
	T.line_width = 1.5
	T.line_join = "round"
	T.stroke()
	T.fill_style = T.linear_gradient(0.0, y - r, 0.0, y + r).add_stop(0.0, mat[1]).add_stop(0.28, Paint.shade(mat[0], 0.3)).add_stop(0.5, mat[1]).add_stop(0.82, mat[2]).add_stop(1.0, mat[1])
	T.fill()


## Teeth of an accessory rail, standing on y.
static func _teeth(T: VecCanvas, x0: float, x1: float, y: float) -> void:
	T.fill_style = Color("#0c0d0e")
	T.fill_rect(x0 - 0.4, y - 0.7, x1 - x0 + 0.8, 1.1)
	var n := int((x1 - x0) / 2.6)
	for i in n:
		T.fill_rect(x0 + i * 2.6, y - 1.9, 1.6, 1.4)
	T.fill_style = Color(1, 1, 1, 0.22)
	for i in n:
		T.fill_rect(x0 + i * 2.6 + 0.2, y - 1.9, 1.2, 0.4)


static func _rifle(T: VecCanvas) -> void:
	# M4A1: collapsible stock on its tube, railed fore-end with a laser
	# box, sight tower over the gas block, red dot.
	_round(T, 42.0, 63.0, -7.5, 1.6, 1.5, BLUED)
	_round(T, 50.6, 54.0, -7.5, 1.2, 1.2, METAL)
	_round(T, 62.2, 69.0, -7.5, 2.2, 2.2, BLUED)
	for i in 3:
		_dark(T, 63.8 + i * 1.7, -8.9, 0.7, 2.2)
	_part(T, [Vector2(43.6, -9.6), Vector2(47.4, -16.8), Vector2(49.4, -16.8), Vector2(51.0, -9.6), Vector2(51.0, -5.4), Vector2(43.6, -5.4)], BLUED, -16.8, -5.4)
	_line(T, 47.4, -11.0, 48.4, -14.4, Color("#070808"), 1.5)
	_line(T, 45.0, -4.6, 49.0, -4.6, Color("#0c0d0e"), 1.6)
	# Tube and stock.
	_round(T, -18.0, -2.4, -8.6, 1.9, 1.9, METAL)
	for i in 3:
		_line(T, -9.0 + i * 2.2, -7.6, -9.0 + i * 2.2, -6.9, Color(0, 0, 0, 0.7), 0.9)
	_part(T, [Vector2(-25.8, -11.2), Vector2(-13.0, -11.6), Vector2(-11.0, -10.2), Vector2(-11.0, -6.2), Vector2(-14.0, -5.0), Vector2(-17.4, -2.0), Vector4(-19.4, 3.4, -22.4, 4.6), Vector2(-25.8, 5.0)], POLY, -11.6, 5.0)
	_line(T, -23.6, -7.6, -13.6, -7.9, Color(0, 0, 0, 0.6), 0.9)
	_line(T, -22.6, -4.8, -18.0, -5.0, Color(0, 0, 0, 0.5), 1.5)
	_line(T, -24.6, -10.6, -14.0, -10.9, Color(1, 1, 1, 0.28), 0.7)
	_line(T, -26.2, -10.8, -26.2, 4.8, Color("#0b0c0c"), 1.7)
	# Grip, guard, lower receiver with the magazine well.
	_part(T, [Vector2(-1.0, -2.0), Vector2(6.0, -1.0), Vector4(4.8, 3.0, 5.0, 5.4), Vector2(3.0, 12.4), Vector4(0.2, 14.0, -3.0, 12.6), Vector4(-1.6, 6.0, -2.2, 1.6)], POLY, -2.0, 13.4)
	for i in 5:
		_line(T, -1.0 - i * 0.22, 4.0 + i * 1.7, 3.6 - i * 0.3, 4.6 + i * 1.7, Color(1, 1, 1, 0.13), 0.7)
	_guard(T, 11.0, 0.2, 7.0)
	_part(T, [Vector2(-2.8, -7.0), Vector2(20.4, -7.0), Vector2(20.4, 1.8), Vector2(10.8, 2.4), Vector2(9.8, 0.2), Vector2(4.0, -0.4), Vector2(-2.6, -1.8)], METAL, -7.0, 2.4)
	_line(T, 11.6, -5.4, 11.6, 1.2, Color(0, 0, 0, 0.45), 0.8)
	_line(T, 12.8, 0.6, 19.4, 0.2, Color(1, 1, 1, 0.18), 0.7)
	_line(T, 2.6, -3.6, 5.2, -4.4, Color("#0a0b0b"), 1.5)
	_ball(T, 9.4, -3.6, 0.8, Color("#33373b"))
	# Upper receiver: port, deflector, forward assist, charging handle.
	_part(T, [Vector2(-6.4, -13.0), Vector2(-2.6, -13.0), Vector2(-2.6, -11.2), Vector2(-6.4, -11.4)], BLUED, -13.0, -11.2)
	_part(T, [Vector2(-3.4, -12.8), Vector2(21.4, -12.8), Vector2(21.4, -6.8), Vector2(-2.4, -6.8)], METAL, -12.8, -6.8)
	_dark(T, 8.0, -11.4, 8.8, 3.4)
	_line(T, 7.8, -7.4, 17.0, -7.4, Color(0, 0, 0, 0.55), 1.0)
	_part(T, [Vector2(5.0, -8.0), Vector2(7.4, -11.4), Vector2(7.6, -8.0)], METAL, -11.4, -8.0)
	_ball(T, 1.6, -9.2, 1.1, Color("#3a3e43"))
	_line(T, -2.0, -12.1, 21.0, -12.1, Color(1, 1, 1, 0.42), 0.7)
	for q: Vector2 in [Vector2(-0.8, -4.6), Vector2(18.6, -5.0)]:
		_pin(T, q.x, q.y)
	# Fore-end.
	_part(T, [Vector2(20.8, -13.0), Vector2(23.0, -13.0), Vector2(23.0, -2.4), Vector2(20.8, -2.4)], METAL, -13.0, -2.4)
	_part(T, [Vector2(22.8, -12.8), Vector2(43.6, -12.4), Vector2(43.6, -3.4), Vector2(22.8, -2.8)], POLY, -12.8, -2.8)
	_line(T, 23.6, -10.2, 43.0, -9.9, Color(0, 0, 0, 0.5), 0.8)
	_line(T, 23.6, -5.4, 43.0, -5.7, Color(0, 0, 0, 0.5), 0.8)
	for i in 5:
		_part(T, [Vector2(24.6 + i * 3.7, -9.2), Vector2(26.8 + i * 3.7, -9.2), Vector2(26.8 + i * 3.7, -6.4), Vector2(24.6 + i * 3.7, -6.4)], METAL, -9.2, -6.4, false)
	for i in 7:
		_line(T, 24.4 + i * 2.8, -3.9, 25.6 + i * 2.8, -3.9, Color(1, 1, 1, 0.16), 1.0)
	_teeth(T, -2.0, 43.0, -12.7)
	_part(T, [Vector2(30.6, -18.2), Vector2(39.4, -18.2), Vector2(40.0, -14.4), Vector2(30.2, -14.4)], TAN, -18.2, -14.4)
	_dark(T, 38.8, -17.4, 0.9, 1.8)
	# Red dot on its mount.
	_part(T, [Vector2(6.0, -16.4), Vector2(14.6, -16.4), Vector2(15.4, -13.6), Vector2(5.2, -13.6)], BLUED, -16.4, -13.6)
	_round(T, 3.6, 17.0, -18.6, 2.7, 3.0, POLY)
	_line(T, 6.4, -21.2, 6.4, -16.0, Color(0, 0, 0, 0.6), 0.9)
	_line(T, 14.0, -21.4, 14.0, -15.8, Color(0, 0, 0, 0.6), 0.9)
	_ball(T, 10.2, -18.6, 1.3, Color("#2c2f31"))
	_line(T, 16.6, -20.8, 16.6, -16.4, Color("#c04434"), 1.1)


static func _pistol(T: VecCanvas) -> void:
	# Glock 17: the slide is the moving part, the barrel shows behind it.
	_round(T, 16.0, 31.0, -10.4, 2.0, 1.9, BRIGHT)
	_line(T, 30.8, -11.6, 30.8, -9.2, Color("#050505"), 1.2)
	_guard(T, 16.4, 0.0, 9.6)
	_part(T, [Vector2(-6.6, -5.0), Vector2(6.6, -2.4), Vector4(5.0, 1.0, 5.2, 3.6), Vector2(2.4, 15.4), Vector2(-8.8, 14.8), Vector4(-6.0, 6.0, -6.4, 2.6), Vector4(-6.6, 0.0, -9.6, -3.4)], POLY, -5.0, 15.4)
	for y in 5:
		for x in 3:
			_line(T, -4.0 + x * 2.6 - y * 0.55, 3.4 + y * 2.0, -3.5 + x * 2.6 - y * 0.55, 3.9 + y * 2.0, Color(1, 1, 1, 0.2), 0.8)
	_part(T, [Vector2(-8.6, -6.4), Vector2(29.0, -6.4), Vector2(29.0, -2.6), Vector2(17.6, -1.8), Vector2(16.4, 0.2), Vector2(5.8, 0.2), Vector2(-5.6, -2.0)], POLY, -6.4, 0.2)
	for i in 3:
		_dark(T, 20.0 + i * 2.4, -3.8, 1.2, 1.3)
	_pin(T, 7.4, -3.6)
	_line(T, 0.6, -5.2, 5.0, -5.2, Color("#4a4e52"), 0.9)


static func _sniper(T: VecCanvas) -> void:
	# M24: olive synthetic stock with a palm swell and a butt on a screw,
	# heavy barrel, long scope, legs folded under the fore-end.
	_round(T, 16.0, 74.0, -5.4, 2.3, 1.6, BLUED)
	_round(T, 73.0, 78.0, -5.4, 2.0, 2.0, BLUED)
	_line(T, 77.8, -6.6, 77.8, -4.2, Color("#050505"), 1.2)
	_part(T, [Vector2(-33.0, -7.2), Vector2(-30.6, -7.2), Vector2(-30.6, 8.0), Vector2(-33.0, 8.0)], POLY, -7.2, 8.0)
	_line(T, -30.4, -3.0, -28.0, -3.0, Color("#8c9096"), 1.4)
	_part(T, [Vector2(-29.0, -7.0), Vector4(-20.0, -9.0, -13.6, -7.0), Vector4(-11.0, -4.8, -8.0, -5.0), Vector2(39.0, -4.8), Vector4(42.4, -4.0, 42.0, -2.0), Vector4(41.6, 0.4, 38.0, 1.0), Vector2(14.0, 2.4), Vector2(-1.8, 1.8), Vector4(-4.4, 4.4, -6.2, 8.4), Vector4(-8.6, 11.0, -12.0, 8.8), Vector4(-11.8, 4.4, -16.6, 4.2), Vector2(-29.0, 7.8)], OLIVE, -8.0, 9.0)
	_line(T, -27.6, -6.2, -14.4, -6.6, Color(1, 1, 0.9, 0.24), 0.8)
	_line(T, 11.0, -3.6, 38.0, -3.6, Color(1, 1, 0.9, 0.2), 0.8)
	for i in 5:
		_line(T, -9.4 + i * 0.7, 3.2 + i * 1.2, -4.8 + i * 0.1, 3.6 + i * 1.0, Color(0, 0, 0, 0.3), 0.7)
		_line(T, 18.0 + i * 3.0, -1.2, 19.6 + i * 3.0, 1.0, Color(0, 0, 0, 0.3), 0.8)
	_guard(T, 7.6, 1.6, 8.6)
	_round(T, -9.6, 17.0, -6.7, 2.5, 2.5, METAL)
	_dark(T, 3.0, -8.4, 9.0, 2.6)
	# Legs.
	for dy: float in [0.0, 1.3]:
		_line(T, 33.0, 1.6 + dy * 0.4, 52.0, 0.4 + dy, Color("#0a0b0c"), 2.2)
		_line(T, 33.0, 1.6 + dy * 0.4, 52.0, 0.4 + dy, Color("#555a60"), 0.9)
	_ball(T, 33.0, 1.6, 1.3, Color("#2c2f33"))
	_scope(T, -11.0, 22.0, -15.8)


## A scope from x0 to x1 with its axis at y, rings and turrets.
static func _scope(T: VecCanvas, x0: float, x1: float, y: float) -> void:
	var m := (x0 + x1) / 2.0
	for x: float in [x0 + 9.0, x1 - 12.4]:
		_part(T, [Vector2(x, y), Vector2(x + 3.0, y), Vector2(x + 3.6, -8.4), Vector2(x - 0.6, -8.4)], BLUED, y, -8.4)
	_round(T, x0 + 6.0, x1 - 8.0, y, 1.9, 1.9, BLUED)
	_part(T, [Vector2(x0, y - 3.0), Vector2(x0 + 4.6, y - 3.0), Vector2(x0 + 7.4, y - 1.9), Vector2(x0 + 7.4, y + 1.9), Vector2(x0 + 4.6, y + 3.0), Vector2(x0, y + 3.0)], BLUED, y - 3.0, y + 3.0)
	_part(T, [Vector2(x1 - 9.4, y - 1.9), Vector2(x1 - 5.0, y - 3.9), Vector2(x1, y - 3.9), Vector2(x1, y + 3.9), Vector2(x1 - 5.0, y + 3.9), Vector2(x1 - 9.4, y + 1.9)], BLUED, y - 3.9, y + 3.9)
	_part(T, [Vector2(m - 1.8, y - 4.4), Vector2(m + 1.8, y - 4.4), Vector2(m + 2.0, y - 1.6), Vector2(m - 2.0, y - 1.6)], POLY, y - 4.4, y - 1.6)
	_ball(T, m, y + 0.2, 1.5, Color("#33373c"))
	for x: float in [x0 + 10.5, x1 - 10.9]:
		_line(T, x, y - 2.0, x, y + 2.0, Color(0, 0, 0, 0.65), 2.6)
		_line(T, x, y - 1.6, x, y - 0.8, Color(1, 1, 1, 0.3), 2.0)
	_line(T, x1 - 0.7, y - 3.0, x1 - 0.7, y + 3.0, Color("#6aa8c4"), 1.2)
	_line(T, x1 - 4.4, y - 3.1, x1 - 1.6, y - 3.1, Color(1, 1, 1, 0.45), 0.7)


static func _shotgun(T: VecCanvas) -> void:
	# SPAS-12: vented shield over the barrel, long tube below, steel
	# folding stock, shells on the receiver. The pump is the moving part.
	_round(T, 14.0, 50.0, -10.0, 2.2, 2.2, BLUED)
	_line(T, 49.8, -11.4, 49.8, -8.6, Color("#050505"), 1.4)
	_round(T, 14.0, 46.0, -4.6, 2.2, 2.2, METAL)
	_round(T, 45.0, 48.0, -4.6, 2.6, 2.3, BLUED)
	_part(T, [Vector2(41.0, -12.8), Vector2(43.4, -12.8), Vector2(43.4, -2.0), Vector2(41.0, -2.0)], BLUED, -12.8, -2.0)
	_part(T, [Vector2(14.0, -14.4), Vector2(38.4, -14.4), Vector2(40.0, -12.8), Vector2(40.0, -10.8), Vector2(14.0, -10.8)], POLY, -14.4, -10.8)
	for i in 7:
		_dark(T, 17.0 + i * 3.1, -13.4, 1.8, 1.3)
	_part(T, [Vector2(45.4, -12.2), Vector2(46.0, -15.4), Vector2(47.8, -15.4), Vector2(48.4, -12.2)], BLUED, -15.4, -12.2)
	# Stock: two struts, plate and carrying hook.
	for w: Array in [[3.2, Color("#0a0b0c")], [1.6, Color("#646a71")]]:
		_line(T, -8.0, -10.0, -25.6, -8.6, w[1], w[0])
		_line(T, -8.0, -5.0, -20.0, -1.4, w[1], w[0])
		_line(T, -20.0, -1.4, -25.6, 1.8, w[1], w[0])
	_part(T, [Vector2(-28.2, -9.8), Vector2(-25.0, -9.8), Vector2(-24.6, 6.8), Vector2(-27.6, 7.2)], POLY, -9.8, 7.0)
	_part(T, [Vector2(-3.8, -1.0), Vector2(4.4, 0.0), Vector2(2.6, 6.0), Vector2(1.0, 13.2), Vector4(-2.0, 15.0, -5.4, 13.4), Vector4(-4.0, 6.0, -5.0, 2.0)], POLY, -1.0, 14.4)
	for i in 5:
		_line(T, -3.8 - i * 0.2, 4.4 + i * 1.8, 1.4 - i * 0.3, 4.8 + i * 1.8, Color(1, 1, 1, 0.13), 0.7)
	_guard(T, 11.6, 1.0, 8.6)
	_part(T, [Vector2(-10.0, -11.0), Vector4(-8.6, -13.8, -5.6, -13.8), Vector2(15.4, -13.8), Vector2(15.4, 0.2), Vector2(12.0, 1.4), Vector2(-5.0, 1.0), Vector2(-9.6, -3.4)], METAL, -13.8, 1.4)
	_dark(T, 3.4, -12.0, 9.0, 3.2)
	_line(T, -7.6, -7.8, 14.6, -7.8, Color(0, 0, 0, 0.4), 0.8)
	for i in 4:
		_part(T, [Vector2(-1.6 + i * 3.5, -6.6), Vector2(1.0 + i * 3.5, -6.6), Vector2(1.0 + i * 3.5, -0.6), Vector2(-1.6 + i * 3.5, -0.6)], RED, -6.6, -0.6)
		_line(T, -0.9 + i * 3.5, -1.1, 0.4 + i * 3.5, -1.1, Color("#d8ac58"), 1.4)
	_line(T, -6.6, -13.0, 14.6, -13.0, Color(1, 1, 1, 0.42), 0.7)
	_pin(T, -6.4, -5.0)
	_pin(T, -4.0, -1.4)


static func _ak(T: VecCanvas) -> void:
	# Stamped receiver with a ribbed cover, laminated wood, gas tube over
	# the barrel, hooded post, slanted brake.
	_round(T, 40.0, 63.0, -7.4, 1.7, 1.6, BLUED)
	_part(T, [Vector2(62.4, -9.6), Vector2(68.6, -8.4), Vector2(67.0, -5.0), Vector2(62.4, -5.2)], BLUED, -9.6, -5.0)
	_part(T, [Vector2(-28.0, -5.6), Vector2(-9.0, -9.8), Vector2(-5.6, -9.6), Vector2(-5.6, -2.0), Vector4(-11.0, 0.0, -15.0, 2.4), Vector2(-28.0, 7.4)], WOOD, -9.8, 7.4)
	_grain(T, [Vector2(-27.0, 4.6), Vector2(-9.0, -2.4), Vector2(-27.0, 1.4), Vector2(-9.0, -4.8), Vector2(-27.0, -2.4), Vector2(-12.0, -7.0)])
	_line(T, -26.6, -5.0, -9.0, -8.9, Color(1, 0.86, 0.62, 0.35), 0.8)
	_line(T, -28.2, -5.0, -28.2, 7.0, Color("#16181a"), 1.9)
	_part(T, [Vector2(-1.6, -0.6), Vector2(5.6, -0.4), Vector2(4.4, 5.0), Vector2(2.4, 13.0), Vector4(-0.4, 14.8, -3.6, 13.0), Vector2(-2.6, 6.0)], WOOD, -0.6, 14.4)
	_guard(T, 10.6, 0.8, 7.0)
	_part(T, [Vector2(-6.2, -8.0), Vector2(24.6, -8.0), Vector2(24.6, -0.4), Vector2(20.0, 0.8), Vector2(-5.4, 0.4)], METAL, -8.0, 0.8)
	_part(T, [Vector2(-6.6, -8.6), Vector4(-6.0, -12.6, -1.6, -12.8), Vector2(22.0, -12.4), Vector2(22.0, -7.6), Vector2(-6.4, -7.6)], METAL, -12.8, -7.6)
	_dark(T, 4.4, -10.6, 13.6, 3.0)
	for i in 5:
		_line(T, -2.6 + i * 1.7, -12.0, -2.6 + i * 1.7, -9.0, Color(0, 0, 0, 0.42), 0.8)
	# Selector lever.
	_line(T, 2.4, -5.0, 14.6, -4.0, Color("#0c0d0e"), 1.7)
	_line(T, 2.8, -5.4, 14.0, -4.5, Color(1, 1, 1, 0.32), 0.6)
	_part(T, [Vector2(11.6, -2.6), Vector2(18.0, -2.6), Vector2(18.0, 0.2), Vector2(11.6, 0.2)], METAL, -2.6, 0.2, false)
	for q: Vector2 in [Vector2(-3.8, -2.6), Vector2(8.6, -1.4), Vector2(22.4, -3.4), Vector2(22.4, -6.0)]:
		_pin(T, q.x, q.y)
	_line(T, -2.0, -12.1, 21.4, -11.7, Color(1, 1, 1, 0.42), 0.7)
	_part(T, [Vector2(24.2, -8.8), Vector2(41.0, -8.4), Vector2(41.0, -3.2), Vector4(33.0, 0.4, 24.2, -0.6)], WOOD, -8.8, 0.0)
	_grain(T, [Vector2(25.4, -3.0), Vector2(39.6, -4.6)])
	_part(T, [Vector2(24.6, -13.4), Vector2(39.4, -13.0), Vector2(39.4, -9.2), Vector2(24.6, -9.2)], WOOD, -13.4, -9.2)
	_dark(T, 28.0, -9.6, 8.0, 1.0)
	_line(T, 25.4, -12.7, 38.6, -12.3, Color(1, 0.86, 0.62, 0.4), 0.7)
	_round(T, 39.0, 49.0, -11.2, 1.7, 1.7, METAL)
	_part(T, [Vector2(48.0, -13.2), Vector2(50.4, -13.2), Vector2(53.0, -8.6), Vector2(47.4, -8.6)], METAL, -13.2, -8.6)
	_part(T, [Vector2(20.4, -15.8), Vector2(27.0, -14.0), Vector2(27.0, -12.4), Vector2(20.4, -12.2)], BLUED, -15.8, -12.2)
	_part(T, [Vector2(56.0, -9.0), Vector2(57.0, -15.0), Vector4(58.6, -17.4, 60.2, -15.0), Vector2(61.2, -9.0)], BLUED, -16.4, -9.0)
	_line(T, 58.6, -12.0, 58.6, -14.6, Color(1, 1, 1, 0.3), 0.8)


static func _smg(T: VecCanvas) -> void:
	# MP5: round receiver, sliding stock, cocking tube over the barrel,
	# drum sight behind and a ring in front.
	_round(T, 34.0, 44.0, -6.0, 1.7, 1.6, BLUED)
	_line(T, 43.8, -7.0, 43.8, -5.0, Color("#050505"), 1.1)
	for w: Array in [[2.6, Color("#0a0b0c")], [1.2, Color("#666c73")]]:
		_line(T, -4.0, -10.6, -19.4, -10.0, w[1], w[0])
		_line(T, -4.0, -6.6, -19.4, -6.0, w[1], w[0])
	_part(T, [Vector2(-21.6, -11.6), Vector2(-18.8, -11.4), Vector2(-18.4, 5.0), Vector2(-21.0, 5.6)], POLY, -11.6, 5.6)
	_part(T, [Vector2(-1.2, -1.6), Vector2(5.8, -0.8), Vector4(4.6, 2.0, 5.0, 4.6), Vector2(3.6, 12.4), Vector4(0.6, 14.0, -2.6, 12.6), Vector4(-1.4, 6.0, -2.0, 2.0)], POLY, -1.6, 13.4)
	for i in 4:
		_line(T, -0.8 - i * 0.2, 4.6 + i * 1.9, 3.8 - i * 0.2, 5.0 + i * 1.9, Color(1, 1, 1, 0.13), 0.7)
	_guard(T, 11.4, 0.4, 7.0)
	_part(T, [Vector2(-5.6, -7.0), Vector2(20.4, -7.0), Vector2(20.4, -2.4), Vector2(18.0, -1.6), Vector2(18.0, 2.4), Vector2(10.6, 2.4), Vector2(10.0, 0.4), Vector2(3.6, -0.2), Vector2(-5.0, -2.0)], POLY, -7.0, 2.4)
	_round(T, -6.4, 20.6, -9.4, 2.7, 2.7, METAL)
	_line(T, -5.4, -6.9, 20.0, -6.9, Color(0, 0, 0, 0.6), 0.9)
	_dark(T, 6.0, -10.8, 9.2, 3.2)
	_line(T, 11.2, -5.0, 11.2, 1.6, Color(0, 0, 0, 0.4), 0.8)
	T.fill_style = Color("#c43c2c")
	T.fill_rect(3.6, -4.8, 0.9, 0.9)
	T.fill_style = Color("#d8dcd0")
	T.fill_rect(3.6, -3.4, 0.9, 0.9)
	_part(T, [Vector2(20.0, -8.6), Vector2(33.6, -8.4), Vector4(35.8, -6.0, 35.0, -1.6), Vector4(29.0, 2.0, 22.4, 1.0), Vector2(20.0, -1.0)], POLY, -8.6, 1.4)
	for i in 4:
		_line(T, 22.6 + i * 3.0, -5.6, 22.6 + i * 3.0, -1.0, Color(0, 0, 0, 0.5), 1.0)
		_line(T, 23.6 + i * 3.0, -5.6, 23.6 + i * 3.0, -2.4, Color(1, 1, 1, 0.16), 0.7)
	_round(T, 20.0, 35.6, -10.4, 1.6, 1.6, METAL)
	_line(T, 23.0, -11.0, 26.2, -13.8, Color("#0c0d0e"), 2.0)
	_line(T, 23.4, -11.4, 26.0, -13.6, Color("#5a5f65"), 0.8)
	_part(T, [Vector2(-5.0, -12.0), Vector2(1.4, -12.0), Vector2(0.4, -13.6), Vector2(-4.0, -13.6)], BLUED, -13.6, -12.0)
	_ball(T, -1.8, -14.8, 1.7, Color("#34383d"))
	T.stroke_style = Color("#0c0d0e")
	T.line_width = 1.5
	T.begin_path()
	T.arc(33.0, -14.6, 2.1, 0.0, TAU)
	T.stroke()
	_line(T, 33.0, -12.6, 33.0, -14.6, Color("#9a9ea4"), 0.8)
	_pin(T, -2.6, -4.6)
	_pin(T, 16.4, -4.2)


static func _revolver(T: VecCanvas, closed: bool = true) -> void:
	# .357: fluted cylinder in a solid frame, heavy lugged barrel with a
	# vented rib, walnut grips.
	_guard(T, 14.4, 0.8, 8.6)
	_part(T, [Vector2(-5.6, -5.0), Vector2(4.0, -2.4), Vector4(3.6, 1.0, 4.4, 4.4), Vector4(4.8, 9.6, 2.0, 15.4), Vector4(-3.0, 17.6, -7.4, 14.8), Vector4(-4.6, 7.0, -7.0, 1.0)], WOOD, -5.0, 16.4)
	for i in 4:
		_line(T, -4.6 - i * 0.2, 4.0 + i * 2.6, 2.8 - i * 0.2, 5.2 + i * 2.6, Color(0.14, 0.06, 0.02, 0.5), 0.8)
	_ball(T, -1.0, 7.2, 0.9, Color("#c8a050"))
	_part(T, [Vector2(-8.0, -5.6), Vector4(-6.0, -11.6, -1.0, -12.6), Vector2(25.0, -12.6), Vector2(25.0, 0.6), Vector2(4.0, 1.0), Vector2(-3.0, -1.4)], METAL, -12.6, 1.0)
	if closed:
		_cylinder(T)
	else:
		_dark(T, 9.6, -10.8, 13.0, 9.6)
		T.save()
		T.translate(0.0, 9.0)
		_cylinder(T)
		T.restore()
	_round(T, 24.6, 43.0, -9.4, 2.4, 2.2, METAL)
	_part(T, [Vector2(24.6, -7.2), Vector2(42.0, -7.2), Vector2(42.0, -5.4), Vector2(39.6, -4.0), Vector2(24.6, -3.6)], METAL, -7.2, -3.6)
	_part(T, [Vector2(24.6, -13.4), Vector2(38.0, -13.4), Vector2(40.4, -15.6), Vector2(42.4, -15.4), Vector2(42.6, -11.4), Vector2(24.6, -11.4)], METAL, -15.6, -11.4)
	for i in 3:
		_dark(T, 27.0 + i * 4.0, -12.6, 2.4, 0.8)
	_part(T, [Vector2(-3.4, -10.4), Vector2(-8.4, -13.6), Vector2(-6.4, -15.0), Vector2(0.4, -12.2)], BRIGHT, -15.0, -10.4)
	_line(T, 42.8, -10.6, 42.8, -8.2, Color("#050505"), 1.2)
	_line(T, 0.0, -11.9, 24.0, -11.9, Color(1, 1, 1, 0.4), 0.7)
	_pin(T, 6.6, -1.6)


static func _cylinder(T: VecCanvas) -> void:
	_part(T, [Vector2(10.0, -11.0), Vector2(22.0, -11.0), Vector4(23.4, -5.6, 22.0, -0.2), Vector2(10.0, -0.2), Vector4(8.6, -5.6, 10.0, -11.0)], BRIGHT, -11.0, -0.2)
	for y: float in [-8.6, -5.4, -2.2]:
		_line(T, 14.0, y, 21.6, y, Color(0, 0, 0, 0.6), 1.4)
		_line(T, 14.4, y - 1.0, 21.0, y - 1.0, Color(1, 1, 1, 0.3), 0.6)
	_line(T, 11.6, -10.2, 11.6, -1.0, Color(0, 0, 0, 0.35), 0.8)


static func _hunting(T: VecCanvas) -> void:
	# Sporting rifle: walnut with a raised comb and a dark tip, slim blued
	# barrel, small scope, leather sling hanging from its loops.
	_round(T, 16.0, 78.0, -5.4, 2.0, 1.2, BLUED)
	T.stroke_style = Color("#1c120a")
	T.line_width = 2.2
	T.begin_path()
	T.move_to(-24.0, 6.6)
	T.quad_to(4.0, 15.0, 37.0, 0.8)
	T.stroke()
	T.stroke_style = Color("#6a4526")
	T.line_width = 1.0
	T.stroke()
	_part(T, [Vector2(-31.0, -4.4), Vector4(-22.0, -9.6, -14.0, -7.6), Vector4(-11.0, -4.6, -8.0, -5.0), Vector2(38.0, -4.8), Vector2(38.0, 0.0), Vector2(16.0, 2.2), Vector2(-1.6, 1.8), Vector4(-5.0, 4.2, -7.0, 7.6), Vector4(-9.4, 9.8, -12.4, 7.8), Vector4(-12.4, 4.0, -17.0, 4.0), Vector2(-31.0, 7.2)], WOOD, -8.6, 8.6)
	_grain(T, [Vector2(-30.0, 4.2), Vector2(-14.0, 1.4), Vector2(-29.0, 0.4), Vector2(-13.0, -2.6), Vector2(-28.0, -3.4), Vector2(-15.0, -6.0), Vector2(10.0, -1.6), Vector2(36.0, -2.4)])
	for i in 4:
		_line(T, 19.0 + i * 2.6, -2.2, 21.0 + i * 2.6, 0.8, Color(0.14, 0.06, 0.02, 0.5), 0.7)
		_line(T, 21.0 + i * 2.6, -2.2, 19.0 + i * 2.6, 0.8, Color(0.14, 0.06, 0.02, 0.5), 0.7)
	_line(T, 10.0, -4.0, 37.0, -4.0, Color(1, 0.86, 0.62, 0.3), 0.7)
	_part(T, [Vector2(37.6, -4.8), Vector4(42.6, -4.4, 42.6, -2.6), Vector4(42.4, -0.4, 37.6, 0.0)], POLY, -4.8, 0.0)
	_part(T, [Vector2(-32.8, -4.8), Vector2(-30.6, -4.8), Vector2(-30.6, 7.4), Vector2(-32.8, 7.4)], RUST, -4.8, 7.4)
	_guard(T, 7.4, 1.6, 8.4)
	_round(T, -9.6, 17.0, -6.7, 2.4, 2.4, METAL)
	_dark(T, 3.0, -8.2, 8.0, 2.4)
	_part(T, [Vector2(73.0, -6.4), Vector2(74.4, -9.0), Vector2(75.8, -9.0), Vector2(76.4, -6.4)], BLUED, -9.0, -6.4)
	_scope(T, -9.0, 17.0, -14.6)


static func _dbarrel(T: VecCanvas, closed: bool = true) -> void:
	# Coach gun: slim wood wrist, engraved action, two barrels and a
	# splinter fore-end; opened, the barrels hang from the hinge.
	_part(T, [Vector2(-26.5, -5.4), Vector2(-14.0, -8.4), Vector4(-8.0, -7.4, -3.0, -8.4), Vector2(1.0, -4.0), Vector2(0.0, 2.0), Vector4(-5.0, 2.6, -9.0, 3.0), Vector4(-14.0, 4.0, -17.0, 4.8), Vector2(-26.5, 7.6)], WOOD, -8.4, 7.6)
	_grain(T, [Vector2(-25.0, 4.0), Vector2(-9.0, 0.6), Vector2(-25.0, 0.4), Vector2(-9.0, -2.6), Vector2(-25.0, -3.0), Vector2(-12.0, -6.2)])
	for i in 4:
		_line(T, -9.6 + i * 1.9, -4.6, -8.2 + i * 1.9, 0.6, Color(0.14, 0.06, 0.02, 0.45), 0.7)
	_line(T, -26.8, -5.0, -26.8, 7.2, Color("#b08a44"), 1.6)
	_guard(T, 10.6, 2.4, 9.0)
	T.save()
	if not closed:
		T.translate(12.0, 1.0)
		T.rotate(0.5)
		T.translate(-12.0, -1.0)
	_round(T, 12.0, 54.0, -5.7, 2.0, 1.9, METAL)
	_round(T, 12.0, 54.0, -10.0, 2.2, 2.1, BLUED)
	_part(T, [Vector2(13.0, -4.6), Vector2(33.0, -4.4), Vector4(36.0, -2.6, 33.0, -1.0), Vector2(18.0, 1.6), Vector2(13.0, 1.4)], WOOD, -4.6, 1.6)
	_grain(T, [Vector2(15.0, -1.2), Vector2(31.0, -2.8)])
	_line(T, 53.6, -11.2, 53.6, -8.8, Color("#040404"), 1.5)
	_line(T, 53.6, -6.8, 53.6, -4.6, Color("#040404"), 1.4)
	_ball(T, 52.0, -13.0, 0.7, Color("#e0b040"))
	T.restore()
	_part(T, [Vector2(-3.6, -8.8), Vector2(2.0, -12.4), Vector2(12.8, -12.4), Vector2(12.8, 2.4), Vector2(0.6, 2.4), Vector2(-2.0, -1.0)], BRIGHT, -12.4, 2.4)
	T.stroke_style = Color(0.1, 0.1, 0.12, 0.55)
	T.line_width = 0.6
	T.begin_path()
	T.move_to(0.6, -2.6)
	T.bezier_to(3.6, -10.0, 5.4, 1.0, 10.6, -6.4)
	T.move_to(2.0, -8.4)
	T.quad_to(6.0, -10.4, 10.0, -9.4)
	T.stroke()
	for x: float in [0.4, -1.8]:
		_line(T, x, -10.6, x - 3.0, -14.2, Color("#0a0a0a"), 2.4)
		_line(T, x, -10.6, x - 3.0, -14.2, Color("#8c9096"), 1.1)
	_pin(T, 10.8, 0.2)
