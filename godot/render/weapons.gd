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
	rifle = {butt = Vector2(-25, -1), grip = Vector2(5, 9), fore = Vector2(25, -4), muzzle = Vector2(69, -7.5)},
	shotgun = {butt = Vector2(-26, 0), grip = Vector2(9, 10), fore = Vector2(21, 2), muzzle = Vector2(50, -10)},
	sniper = {butt = Vector2(-30, -1), grip = Vector2(-1, 8), fore = Vector2(19, -2), muzzle = Vector2(78, -4)},
	pistol = {butt = Vector2(-4, 6), grip = Vector2(2.5, 9), fore = Vector2(3.5, 11), muzzle = Vector2(42, -9)},
	ak = {butt = Vector2(-27, -1), grip = Vector2(5, 9), fore = Vector2(27, -3), muzzle = Vector2(68, -7)},
	smg = {butt = Vector2(-19, -2), grip = Vector2(4, 9), fore = Vector2(24, 2), muzzle = Vector2(44, -6)},
	revolver = {butt = Vector2(-4, 6), grip = Vector2(2.5, 9), fore = Vector2(3.5, 11), muzzle = Vector2(44, -8)},
	hunting = {butt = Vector2(-31, -1), grip = Vector2(-1, 8), fore = Vector2(22, -2), muzzle = Vector2(78, -4)},
	dbarrel = {butt = Vector2(-26, 0), grip = Vector2(9, 10), fore = Vector2(24, 0), muzzle = Vector2(54, -8)},
}

const OUT := Color(6.0 / 255.0, 6.0 / 255.0, 5.0 / 255.0, 0.95)
const METAL: Array[Color] = [Color("#5c6066"), Color("#2c2f33"), Color("#141517")]
const POLY: Array[Color] = [Color("#3c3e40"), Color("#222324"), Color("#0f1010")]
const TAN: Array[Color] = [Color("#8a7a58"), Color("#5e5038"), Color("#3a3020")]
const WOOD: Array[Color] = [Color("#8a5a2e"), Color("#5e3a1a"), Color("#36200c")]


## A reference point of weapon `w`, scaled to actor units.
static func wpt(w: String, k: String) -> Vector2:
	var pts: Dictionary = WPOINTS.get(w, WPOINTS["rifle"])
	return pts[k] * float(WSCALE.get(w, WSCALE["rifle"]))


## Handling class of a gun (WPN[w].base in the React data): found guns
## handle like the standard weapon of their class.
const BASE := {ak = "rifle", smg = "rifle", revolver = "pistol", hunting = "sniper", dbarrel = "shotgun"}


static func base_of(w: String) -> String:
	return BASE.get(w, w)


## Draws weapon `w` with its origin at the current transform, slid back
## by `rcl` (recoil).
static func draw(T: VecCanvas, w: String, rcl: float = 0.0) -> void:
	T.save()
	T.translate(-rcl, 0.0)
	var k: float = WSCALE.get(w, WSCALE["rifle"])
	T.scale(k, k)
	match w:
		"pistol": _pistol(T)
		"sniper": _sniper(T)
		"shotgun": _shotgun(T)
		"ak": _ak(T)
		"smg": _smg(T)
		"revolver": _revolver(T)
		"hunting": _hunting(T)
		"dbarrel": _dbarrel(T)
		_: _rifle(T)
	_wear(T, w)
	T.restore()


## Bolt, screws and rubbed edges over the painted parts of each gun.
static func _wear(T: VecCanvas, w: String) -> void:
	# [x0, y0, x1, y1] bright scratches; [x, y] pins
	var rub: Array = {rifle = [[-1.5, -8.4, 8, -8.4], [40.5, -8.7, 49, -8.7], [21.5, -13.6, 34, -13.6], [-24, -5.4, -13, -6.4]], ak = [[-5, -11.6, 6, -11.6], [40.5, -14.6, 54, -14.6], [25, -10.6, 39, -10.6]],
		shotgun = [[-5, -12.6, 12, -12.6], [34, -11.9, 49, -11.9], [-25, -4.4, -8, -7.2]], sniper = [[-11, -7.6, 11, -7.6], [14, -6, 60, -5.2], [-29, -5.5, -14, -7.4]], smg = [[-3, -11.6, 18, -11.6], [21, -8.6, 32, -8.6]],
		pistol = [[-4, -13.5, 26, -13.5], [-3.6, -9, -3.6, -6]], revolver = [[-3, -8.6, 11, -8.6], [25, -11.6, 43, -11.6]], hunting = [[-3, -7.6, 15, -7.6], [18, -5.6, 42, -5.6]], dbarrel = [[-3, -10.6, 11, -10.6], [14, -11.6, 52, -11.6]]}.get(w, [])
	T.line_cap = "round"
	for r: Array in rub:
		T.stroke_style = Paint.rgba(214, 220, 226, 0.34)
		T.line_width = 0.8
		T.begin_path()
		T.move_to(r[0], r[1])
		T.line_to(r[2], r[3])
		T.stroke()
	var pins: Array = {rifle = [[2, -3], [17, -3], [7, -11]], ak = [[0, -2], [9, -2], [18, -2]], shotgun = [[-2, 0], [9, 0]], sniper = [[-8, -3], [8, -3]], smg = [[0, -3], [17, -4]], pistol = [[11, -2.4]], revolver = [[8, -4]], hunting = [[2, -3], [12, -3]], dbarrel = [[2, -1], [8, -1]]}.get(w, [])
	for q: Array in pins:
		T.fill_style = Paint.rgba(0, 0, 0, 0.6)
		T.begin_path()
		T.arc(q[0], q[1], 0.95, 0.0, TAU)
		T.fill()
		T.fill_style = Paint.rgba(190, 196, 202, 0.5)
		T.begin_path()
		T.arc(float(q[0]) - 0.2, float(q[1]) - 0.3, 0.45, 0.0, TAU)
		T.fill()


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
	# Collapsible stock + buffer tube
	_part(T, [Vector2(-25.0, -6.0), Vector2(-12.0, -7.0), Vector2(-11.0, -4.0), Vector2(-12.0, 3.0), Vector2(-22.0, 5.0), Vector2(-25.0, 4.0)], POLY, -7.0, 5.0)
	_part(T, [Vector2(-12.0, -5.0), Vector2(0.0, -5.0), Vector2(0.0, -1.0), Vector2(-12.0, -1.0)], METAL, -5.0, -1.0)
	# Pistol grip (behind the magazine)
	_part(T, [Vector2(1.0, 1.0), Vector2(9.0, 1.0), Vector2(8.0, 16.0), Vector2(2.0, 17.0), Vector2(0.0, 15.0)], POLY, 1.0, 17.0)
	# Curved magazine
	_part(T, [Vector2(11.0, 1.0), Vector2(19.0, 1.0), Vector4(21.0, 10.0, 22.0, 18.0), Vector2(14.0, 19.0), Vector4(13.0, 10.0, 11.0, 1.0)], TAN, 1.0, 19.0)
	# Lower + upper receiver with picatinny rail
	_part(T, [Vector2(-2.0, -8.0), Vector2(21.0, -8.0), Vector2(21.0, 2.0), Vector2(-1.0, 2.0)], METAL, -8.0, 2.0)
	_part(T, [Vector2(-2.0, -15.0), Vector2(34.0, -15.0), Vector2(34.0, -8.0), Vector2(-2.0, -8.0)], METAL, -15.0, -8.0)
	T.fill_style = Color("#121314")
	var x := -1.0
	while x < 33.0:
		T.fill_rect(x, -17.0, 2.0, 2.2)
		x += 3.0
	_spec(T, -1.0, -14.5, 33.0)
	# Trigger guard
	T.stroke_style = Color("#141516")
	T.line_width = 1.4
	T.begin_path()
	T.move_to(9.0, 2.0)
	T.quad_to(10.0, 7.0, 5.0, 6.5)
	T.stroke()
	# Handguard with vent slots
	_part(T, [Vector2(21.0, -14.0), Vector2(40.0, -14.0), Vector2(40.0, -5.0), Vector2(21.0, -5.0)], POLY, -14.0, -5.0)
	T.fill_style = Paint.rgba(0, 0, 0, 0.6)
	x = 24.0
	while x < 38.0:
		T.fill_rect(x, -11.5, 2.4, 4.0)
		x += 4.0
	# Barrel, gas block, front sight, flash hider
	_part(T, [Vector2(40.0, -9.0), Vector2(63.0, -9.0), Vector2(63.0, -6.0), Vector2(40.0, -6.0)], METAL, -9.0, -6.0)
	_part(T, [Vector2(49.0, -12.0), Vector2(54.0, -12.0), Vector2(54.0, -5.0), Vector2(49.0, -5.0)], METAL, -12.0, -5.0)
	_part(T, [Vector2(50.5, -16.0), Vector2(52.5, -16.0), Vector2(53.0, -12.0), Vector2(50.0, -12.0)], METAL, -16.0, -12.0)
	_part(T, [Vector2(62.0, -10.5), Vector2(69.0, -10.5), Vector2(69.0, -4.5), Vector2(62.0, -4.5)], POLY, -10.5, -4.5)
	T.fill_style = Color("#050505")
	T.fill_rect(64.0, -9.5, 1.0, 4.0)
	T.fill_rect(66.5, -9.5, 1.0, 4.0)
	# Red-dot optic
	_part(T, [Vector2(8.0, -22.0), Vector2(18.0, -22.0), Vector2(19.0, -17.0), Vector2(7.0, -17.0)], METAL, -22.0, -17.0)
	T.fill_style = Paint.rgba(255, 60, 40, 0.9)
	T.fill_rect(17.6, -20.5, 1.0, 1.4)
	_spec(T, 8.5, -21.4, 17.5, 0.4)


static func _pistol(T: VecCanvas) -> void:
	_part(T, [Vector2(-3.0, 0.0), Vector2(9.0, 0.0), Vector2(8.0, 19.0), Vector2(-3.0, 19.0), Vector2(-4.0, 4.0)], POLY, 0.0, 19.0)
	T.fill_style = Paint.rgba(0, 0, 0, 0.35)
	var y := 5.0
	while y < 17.0:
		T.fill_rect(-2.0, y, 9.0, 0.9)
		y += 2.4
	T.stroke_style = Color("#141516")
	T.line_width = 1.4
	T.begin_path()
	T.move_to(14.0, 0.0)
	T.quad_to(15.0, 6.0, 9.0, 5.5)
	T.stroke()
	_part(T, [Vector2(-4.0, -5.0), Vector2(27.0, -5.0), Vector2(27.0, 0.0), Vector2(-3.0, 1.0)], POLY, -5.0, 1.0)
	_part(T, [Vector2(-5.0, -14.0), Vector2(28.0, -14.0), Vector2(29.0, -5.0), Vector2(-5.0, -5.0)], METAL, -14.0, -5.0)
	T.fill_style = Paint.rgba(0, 0, 0, 0.55)
	var x := -3.0
	while x < 4.0:
		T.fill_rect(x, -12.5, 1.0, 6.0)
		x += 2.0
	T.fill_rect(10.0, -11.0, 9.0, 3.5)
	_part(T, [Vector2(28.0, -11.0), Vector2(42.0, -11.0), Vector2(42.0, -7.0), Vector2(28.0, -7.0)], METAL, -11.0, -7.0)
	_spec(T, -4.0, -13.4, 27.0, 0.45)
	T.fill_style = Color("#e8e8e8")
	T.fill_rect(-2.0, -16.0, 1.4, 1.4)
	T.fill_rect(24.0, -16.0, 1.4, 1.4)


static func _sniper(T: VecCanvas) -> void:
	# Thumbhole wooden stock
	_part(T, [Vector2(-30.0, -6.0), Vector2(-12.0, -8.0), Vector2(-6.0, -4.0), Vector2(-4.0, 2.0), Vector2(-10.0, 3.0), Vector2(-14.0, 1.0), Vector2(-20.0, 5.0), Vector2(-30.0, 5.0)], WOOD, -8.0, 5.0)
	T.fill_style = Color("#1a0e06")
	T.begin_path()
	T.ellipse(-12.0, -1.5, 3.0, 1.6, 0.0, 0.0, TAU)
	T.fill()
	_part(T, [Vector2(-5.0, 1.0), Vector2(3.0, 1.0), Vector2(1.0, 15.0), Vector2(-6.0, 14.0)], WOOD, 1.0, 15.0)
	_part(T, [Vector2(-12.0, -8.0), Vector2(12.0, -8.0), Vector2(12.0, 1.0), Vector2(-12.0, 1.0)], METAL, -8.0, 1.0)
	_part(T, [Vector2(-1.0, -11.0), Vector2(3.0, -11.0), Vector2(3.0, -7.0), Vector2(-1.0, -7.0)], METAL, -11.0, -7.0)
	T.fill_style = Color("#2a2c2e")
	T.begin_path()
	T.arc(1.0, -11.0, 2.0, 0.0, TAU)
	T.fill()
	_part(T, [Vector2(-3.0, 1.0), Vector2(5.0, 1.0), Vector2(5.0, 8.0), Vector2(-3.0, 8.0)], POLY, 1.0, 8.0)
	# Fluted heavy barrel + suppressor
	_part(T, [Vector2(12.0, -6.5), Vector2(66.0, -5.5), Vector2(66.0, -2.5), Vector2(12.0, -1.5)], METAL, -6.5, -1.5)
	_part(T, [Vector2(66.0, -7.5), Vector2(78.0, -7.5), Vector2(78.0, -0.5), Vector2(66.0, -0.5)], POLY, -7.5, -0.5)
	# Scope with bells
	_part(T, [Vector2(-6.0, -19.0), Vector2(-1.0, -18.0), Vector2(12.0, -18.0), Vector2(17.0, -20.0), Vector2(17.0, -12.0), Vector2(12.0, -14.0), Vector2(-1.0, -14.0), Vector2(-6.0, -13.0)], METAL, -20.0, -12.0)
	T.fill_style = Paint.rgba(120, 180, 220, 0.55)
	T.fill_rect(16.0, -18.5, 1.0, 5.0)
	_part(T, [Vector2(0.0, -14.0), Vector2(3.0, -14.0), Vector2(3.0, -8.0), Vector2(0.0, -8.0)], METAL, -14.0, -8.0)
	_part(T, [Vector2(9.0, -14.0), Vector2(12.0, -14.0), Vector2(12.0, -8.0), Vector2(9.0, -8.0)], METAL, -14.0, -8.0)
	_spec(T, -1.0, -17.4, 12.0, 0.5)
	# Bipod
	T.stroke_style = Color("#1c1d1e")
	T.line_width = 1.6
	T.begin_path()
	T.move_to(22.0, -2.0)
	T.line_to(19.0, 8.0)
	T.stroke()
	T.begin_path()
	T.move_to(25.0, -2.0)
	T.line_to(28.0, 8.0)
	T.stroke()


static func _shotgun(T: VecCanvas) -> void:
	_part(T, [Vector2(-26.0, -5.0), Vector2(-6.0, -8.0), Vector2(-6.0, 4.0), Vector2(-14.0, 3.0), Vector2(-26.0, 6.0)], WOOD, -8.0, 6.0)
	_part(T, [Vector2(6.0, 3.0), Vector2(13.0, 3.0), Vector2(12.0, 18.0), Vector2(5.0, 17.0)], WOOD, 3.0, 18.0)
	_part(T, [Vector2(-6.0, -13.0), Vector2(13.0, -13.0), Vector2(13.0, 4.0), Vector2(-6.0, 4.0)], METAL, -13.0, 4.0)
	T.fill_style = Paint.rgba(0, 0, 0, 0.5)
	T.fill_rect(0.0, -9.0, 9.0, 4.0)
	T.stroke_style = Color("#141516")
	T.line_width = 1.4
	T.begin_path()
	T.move_to(13.0, 4.0)
	T.quad_to(14.0, 9.0, 8.0, 8.5)
	T.stroke()
	# Barrel over magazine tube
	_part(T, [Vector2(13.0, -12.5), Vector2(50.0, -12.5), Vector2(50.0, -7.5), Vector2(13.0, -7.5)], METAL, -12.5, -7.5)
	_part(T, [Vector2(13.0, -6.5), Vector2(46.0, -6.5), Vector2(46.0, -1.5), Vector2(13.0, -1.5)], METAL, -6.5, -1.5)
	# Ribbed pump
	_part(T, [Vector2(16.0, -7.0), Vector2(32.0, -7.0), Vector2(32.0, 4.0), Vector2(16.0, 4.0)], WOOD, -7.0, 4.0)
	T.fill_style = Paint.rgba(0, 0, 0, 0.4)
	var x := 18.0
	while x < 31.0:
		T.fill_rect(x, -6.0, 1.1, 9.0)
		x += 2.6
	_spec(T, 14.0, -12.0, 49.0, 0.4)
	T.fill_style = Color("#d0a020")
	T.begin_path()
	T.arc(48.5, -13.3, 1.2, 0.0, TAU)
	T.fill()


static func _ak(T: VecCanvas) -> void:
	# Wooden stock + pistol grip, stamped receiver, banana mag, wood handguard.
	_part(T, [Vector2(-27.0, -5.0), Vector2(-6.0, -7.0), Vector2(-5.0, 1.0), Vector2(-14.0, 2.0), Vector2(-27.0, 6.0)], WOOD, -7.0, 6.0)
	_part(T, [Vector2(1.0, 1.0), Vector2(9.0, 1.0), Vector2(7.0, 15.0), Vector2(1.0, 16.0), Vector2(0.0, 13.0)], WOOD, 1.0, 16.0)
	_part(T, [Vector2(12.0, 1.0), Vector2(19.0, 1.0), Vector4(24.0, 9.0, 28.0, 19.0), Vector2(21.0, 20.0), Vector4(16.0, 10.0, 12.0, 1.0)], METAL, 1.0, 20.0)
	_part(T, [Vector2(-6.0, -12.0), Vector2(24.0, -12.0), Vector2(24.0, 2.0), Vector2(-6.0, 2.0)], METAL, -12.0, 2.0)
	T.fill_style = Paint.rgba(0, 0, 0, 0.45)
	T.fill_rect(4.0, -9.0, 12.0, 3.0)
	T.stroke_style = Color("#141516")
	T.line_width = 1.4
	T.begin_path()
	T.move_to(9.0, 2.0)
	T.quad_to(10.0, 7.0, 5.0, 6.5)
	T.stroke()
	_part(T, [Vector2(24.0, -11.0), Vector2(40.0, -11.0), Vector2(40.0, -2.0), Vector2(24.0, -2.0)], WOOD, -11.0, -2.0)
	_part(T, [Vector2(24.0, -15.0), Vector2(36.0, -15.0), Vector2(36.0, -11.0), Vector2(24.0, -11.0)], WOOD, -15.0, -11.0)
	_part(T, [Vector2(40.0, -9.0), Vector2(63.0, -9.0), Vector2(63.0, -6.0), Vector2(40.0, -6.0)], METAL, -9.0, -6.0)
	_part(T, [Vector2(40.0, -15.0), Vector2(56.0, -15.0), Vector2(56.0, -12.0), Vector2(40.0, -12.0)], METAL, -15.0, -12.0)
	_part(T, [Vector2(55.0, -18.0), Vector2(58.0, -18.0), Vector2(58.0, -9.0), Vector2(55.0, -9.0)], METAL, -18.0, -9.0)
	_part(T, [Vector2(62.0, -10.0), Vector2(68.0, -10.0), Vector2(68.0, -5.0), Vector2(62.0, -5.0)], METAL, -10.0, -5.0)
	_spec(T, -5.0, -11.4, 23.0, 0.4)


static func _smg(T: VecCanvas) -> void:
	# MP5: wire stock, short receiver, curved mag ahead of the grip, foregrip.
	T.stroke_style = Color("#1c1d1e")
	T.line_width = 2.0
	T.begin_path()
	T.move_to(-19.0, -6.0)
	T.line_to(-4.0, -6.0)
	T.move_to(-19.0, 2.0)
	T.line_to(-4.0, 0.0)
	T.move_to(-19.0, -7.0)
	T.line_to(-19.0, 3.0)
	T.stroke()
	_part(T, [Vector2(0.0, 1.0), Vector2(8.0, 1.0), Vector2(7.0, 14.0), Vector2(1.0, 15.0), Vector2(-1.0, 12.0)], POLY, 1.0, 15.0)
	_part(T, [Vector2(11.0, 1.0), Vector2(16.0, 1.0), Vector4(19.0, 8.0, 21.0, 17.0), Vector2(17.0, 18.0), Vector4(14.0, 9.0, 11.0, 1.0)], METAL, 1.0, 18.0)
	_part(T, [Vector2(-4.0, -12.0), Vector2(32.0, -12.0), Vector2(32.0, 2.0), Vector2(-4.0, 2.0)], METAL, -12.0, 2.0)
	T.fill_style = Paint.rgba(0, 0, 0, 0.5)
	T.fill_rect(6.0, -9.0, 9.0, 3.0)
	_part(T, [Vector2(20.0, -9.0), Vector2(33.0, -9.0), Vector2(33.0, 3.0), Vector2(20.0, 3.0)], POLY, -9.0, 3.0)
	_part(T, [Vector2(33.0, -8.0), Vector2(44.0, -8.0), Vector2(44.0, -4.0), Vector2(33.0, -4.0)], METAL, -8.0, -4.0)
	_part(T, [Vector2(-2.0, -16.0), Vector2(6.0, -16.0), Vector2(6.0, -12.0), Vector2(-2.0, -12.0)], METAL, -16.0, -12.0)
	_part(T, [Vector2(27.0, -16.0), Vector2(30.0, -16.0), Vector2(30.0, -12.0), Vector2(27.0, -12.0)], METAL, -16.0, -12.0)
	_spec(T, -3.0, -11.3, 31.0, 0.4)


static func _revolver(T: VecCanvas) -> void:
	# Wood grip, frame + fluted cylinder, long ribbed barrel.
	_part(T, [Vector2(-3.0, 0.0), Vector2(8.0, 0.0), Vector2(9.0, 17.0), Vector2(1.0, 19.0), Vector2(-4.0, 6.0)], WOOD, 0.0, 19.0)
	_part(T, [Vector2(-4.0, -9.0), Vector2(12.0, -9.0), Vector2(12.0, 2.0), Vector2(-3.0, 2.0)], METAL, -9.0, 2.0)
	_part(T, [Vector2(12.0, -11.0), Vector2(24.0, -11.0), Vector2(24.0, 1.0), Vector2(12.0, 1.0)], METAL, -11.0, 1.0)
	T.fill_style = Paint.rgba(0, 0, 0, 0.5)
	var y := -9.0
	while y < 0.0:
		T.fill_rect(13.0, y, 10.0, 1.0)
		y += 3.0
	_part(T, [Vector2(24.0, -10.0), Vector2(44.0, -10.0), Vector2(44.0, -5.0), Vector2(24.0, -5.0)], METAL, -10.0, -5.0)
	_part(T, [Vector2(24.0, -12.0), Vector2(44.0, -12.0), Vector2(44.0, -10.0), Vector2(24.0, -10.0)], METAL, -12.0, -10.0)
	T.stroke_style = Color("#141516")
	T.line_width = 1.4
	T.begin_path()
	T.move_to(12.0, 2.0)
	T.quad_to(13.0, 7.0, 7.0, 6.5)
	T.stroke()
	T.fill_style = Color("#1a1a1a")
	T.fill_rect(-5.0, -12.0, 3.0, 3.0)
	_spec(T, 13.0, -10.6, 43.0, 0.5)


static func _hunting(T: VecCanvas) -> void:
	# Walnut sporter stock, bolt handle, small scope, slim long barrel.
	_part(T, [Vector2(-31.0, -5.0), Vector2(-10.0, -7.0), Vector2(-2.0, -2.0), Vector2(-2.0, 3.0), Vector2(-12.0, 2.0), Vector2(-20.0, 6.0), Vector2(-31.0, 6.0)], WOOD, -7.0, 6.0)
	_part(T, [Vector2(-3.0, 1.0), Vector2(4.0, 1.0), Vector2(2.0, 13.0), Vector2(-5.0, 12.0)], WOOD, 1.0, 13.0)
	_part(T, [Vector2(-4.0, -8.0), Vector2(16.0, -8.0), Vector2(16.0, 1.0), Vector2(-4.0, 1.0)], METAL, -8.0, 1.0)
	_part(T, [Vector2(16.0, -6.0), Vector2(44.0, -6.0), Vector2(44.0, 2.0), Vector2(16.0, 2.0)], WOOD, -6.0, 2.0)
	_part(T, [Vector2(44.0, -6.0), Vector2(78.0, -5.5), Vector2(78.0, -3.0), Vector2(44.0, -2.5)], METAL, -6.0, -2.5)
	T.stroke_style = Color("#1c1d1e")
	T.line_width = 1.6
	T.begin_path()
	T.move_to(4.0, -6.0)
	T.line_to(1.0, 0.0)
	T.stroke()
	T.fill_style = Color("#2a2c2e")
	T.begin_path()
	T.arc(1.0, 0.5, 1.6, 0.0, TAU)
	T.fill()
	_part(T, [Vector2(-2.0, -16.0), Vector2(14.0, -16.0), Vector2(16.0, -18.0), Vector2(16.0, -11.0), Vector2(14.0, -13.0), Vector2(-2.0, -13.0)], METAL, -18.0, -11.0)
	_part(T, [Vector2(2.0, -13.0), Vector2(5.0, -13.0), Vector2(5.0, -8.0), Vector2(2.0, -8.0)], METAL, -13.0, -8.0)
	_part(T, [Vector2(10.0, -13.0), Vector2(13.0, -13.0), Vector2(13.0, -8.0), Vector2(10.0, -8.0)], METAL, -13.0, -8.0)
	_spec(T, 45.0, -5.5, 77.0, 0.45)


static func _dbarrel(T: VecCanvas) -> void:
	# Side-by-side: wood stock + fore-end, two stacked barrels, no pump.
	_part(T, [Vector2(-26.0, -5.0), Vector2(-4.0, -8.0), Vector2(-4.0, 4.0), Vector2(-14.0, 3.0), Vector2(-26.0, 6.0)], WOOD, -8.0, 6.0)
	_part(T, [Vector2(5.0, 3.0), Vector2(12.0, 3.0), Vector2(11.0, 17.0), Vector2(4.0, 16.0)], WOOD, 3.0, 17.0)
	_part(T, [Vector2(-4.0, -11.0), Vector2(12.0, -11.0), Vector2(12.0, 4.0), Vector2(-4.0, 4.0)], METAL, -11.0, 4.0)
	T.stroke_style = Color("#141516")
	T.line_width = 1.4
	T.begin_path()
	T.move_to(12.0, 4.0)
	T.quad_to(13.0, 9.0, 7.0, 8.5)
	T.stroke()
	_part(T, [Vector2(12.0, -12.0), Vector2(54.0, -12.0), Vector2(54.0, -8.0), Vector2(12.0, -8.0)], METAL, -12.0, -8.0)
	_part(T, [Vector2(12.0, -8.0), Vector2(54.0, -8.0), Vector2(54.0, -4.0), Vector2(12.0, -4.0)], METAL, -8.0, -4.0)
	_part(T, [Vector2(14.0, -4.0), Vector2(32.0, -4.0), Vector2(32.0, 3.0), Vector2(14.0, 3.0)], WOOD, -4.0, 3.0)
	T.fill_style = Color("#050505")
	T.begin_path()
	T.arc(54.0, -10.0, 1.3, 0.0, TAU)
	T.arc(54.0, -6.0, 1.3, 0.0, TAU)
	T.fill()
	_spec(T, 13.0, -11.4, 53.0, 0.45)
