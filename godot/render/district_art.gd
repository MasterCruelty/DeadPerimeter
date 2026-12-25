class_name DistrictArt
## What tells one district from another on a sortie: the shop names, what
## stands on the pavement, what hangs over it, the landmark on the
## skyline and the colour of its lights. plan_dress() places things from
## the street's own seed; the painting is baked with the street, only
## the lamps of plan["beacons"] that blink or turn are drawn live.

const MGY := Depth.MGY
const INK := Color(0.030, 0.030, 0.038)

const LOOKS := {
	"oldtown": {
		names = ["LAUNDRY", "BAKERY", "TAILOR", "BOOKS", "CAFE", "BARBER", "SHOES", "KEYS", "CLOCKS", "WINE"],
		stand = ["lantern", "fountain", "tables", "lantern", "bikes"], over = "washing",
		tint = Vector3(1.05, 0.98, 0.92), landmark = "belfry"},
	"market": {
		names = ["FRUIT", "SPICES", "FISH", "BUTCHER", "FLOWERS", "FABRICS", "TOYS", "NOODLES", "CHEESE", "TEA"],
		stand = ["stall", "crates", "stall", "carts", "stall"], over = "lanterns",
		tint = Vector3(1.06, 1.0, 0.90), landmark = "wheel"},
	"civic": {
		names = ["BANK", "NOTARY", "LIBRARY", "POST", "ARCHIVE", "COURT", "TAX OFFICE", "PRESS"],
		stand = ["traffic", "flags", "planter", "traffic", "statue"], over = "",
		tint = Vector3(0.94, 0.99, 1.07), landmark = "dome"},
	"medical": {
		names = ["OPTICIAN", "DENTIST", "PHYSIO", "BLOOD BANK", "HOSPICE", "ORTHOPEDICS"],
		stand = ["tent", "flood", "gurney", "tent", "quarantine"], over = "",
		tint = Vector3(0.95, 1.04, 1.06), landmark = "helipad"},
	"industry": {
		names = ["WELDING", "TYRES", "PAINTS", "BEARINGS", "CABLES", "PUMPS", "SCRAP"],
		stand = ["drums", "beacon", "reels", "container", "beacon"], over = "pipes",
		tint = Vector3(1.08, 0.99, 0.88), landmark = "tower"},
}


static func _c(r: float, g: float, b: float, a: float = 1.0) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


## The district a sortie takes place in, "" outside the city's five.
static func of(m: Dictionary) -> String:
	var dest: Dictionary = m["dest"] if m.get("dest") is Dictionary else {}
	if dest.get("_vaccineSegment") != null:
		return "medical" if dest["_vaccineSegment"] == "hospital" else ""
	var id: Variant = dest.get("locId")
	var d: String = DCity.location(id).get("district", "") if id is String else ""
	return d if LOOKS.has(d) else ""


## Adds to a street's plan: dress [{t, x, seed}], over [{t, x0, x1, seed}]
## and beacons [{x, y, r, col, mode}].
static func plan_dress(plan: Dictionary, district: String) -> void:
	plan["district"] = district
	plan["dress"] = []
	plan["over"] = []
	plan["beacons"] = []
	if district == "":
		return
	var L: Dictionary = LOOKS[district]
	var r := Skyline.rng(int(plan["seed"]) ^ 0x51ed)
	var n := r.randi() % 5
	for g: Dictionary in plan["gaps"]:
		g["names"] = L["names"]
		var x := float(g["x"])
		var w := float(g["w"])
		if w >= 70.0 and L["over"] != "" and (L["over"] == "pipes" or r.randf() < 0.75):
			plan["over"].append({t = L["over"], x0 = x + 4, x1 = x + w - 4, seed = r.randi()})
			if L["over"] == "lanterns":
				for i in int((w - 8) / 34.0):
					var at := lantern_at(x + 4, x + w - 4, i)
					plan["beacons"].append({x = at.x, y = at.y, r = 15.0, col = Color([1.0, 1.0, 1.0][i % 3], [0.46, 0.72, 0.36][i % 3], [0.20, 0.30, 0.34][i % 3], 0.5), mode = "steady"})
		if w < 60.0:
			continue
		var px := x + w * Skyline.rf(r, 0.34, 0.66)
		var clash := (plan["fires"] as Array).any(func(f: Dictionary) -> bool: return absf(float(f["x"]) - px) < 46.0)
		if clash or px < 150.0 or px > float(plan["W"]) - 60.0:   # the van and the way out
			continue
		var t: String = L["stand"][n % 5]
		n += 1
		plan["dress"].append({t = t, x = px, seed = r.randi()})
		match t:
			"lantern": plan["beacons"].append({x = px, y = MGY - 97.0, r = 34.0, col = Color(1.0, 0.72, 0.36, 0.62), mode = "steady"})
			"traffic": plan["beacons"].append({x = px + 8.0, y = MGY - 92.0, r = 17.0, col = Color(1.0, 0.70, 0.20, 0.8), mode = "blink"})
			"flood": plan["beacons"].append({x = px, y = MGY - 104.0, r = 40.0, col = Color(0.78, 0.92, 1.0, 0.7), mode = "steady"})
			"tent": plan["beacons"].append({x = px, y = MGY - 22.0, r = 42.0, col = Color(0.50, 0.9, 0.80, 0.16), mode = "steady"})
			"beacon": plan["beacons"].append({x = px, y = MGY - 84.0, r = 30.0, col = Color(1.0, 0.56, 0.12, 0.85), mode = "spin"})
			"stall": plan["beacons"].append({x = px, y = MGY - 48.0, r = 26.0, col = Color(1.0, 0.78, 0.42, 0.42), mode = "steady"})


## How bright a beacon is now, 0..1.
static func glow_now(b: Dictionary, now: float) -> float:
	match b["mode"]:
		"blink": return 1.0 if fposmod(now + float(b["x"]) * 7.0, 1300.0) < 650.0 else 0.0
		"spin": return pow(maxf(0.0, sin(now / 260.0 + float(b["x"]))), 3.0) * 0.9 + 0.1
	return 0.94 + 0.06 * sin(now / 340.0 + float(b["x"]))


static func live(ci: Canvas2D, plan: Dictionary, now: float, cam: float) -> void:
	for b: Dictionary in plan.get("beacons", []):
		var x := float(b["x"])
		if b["mode"] == "steady" or x < cam - 60 or x > cam + World.CW + 60:   # steady ones are baked
			continue
		var k := glow_now(b, now)
		if k > 0.02:
			var c: Color = b["col"]
			MissionBack._light(ci, x, float(b["y"]), b["r"], float(b["r"]) * 0.85, Color(c, c.a * k))


# ── What stands on the pavement ────────────────────────────────────

static func paint(p: Scenery.Pen, plan: Dictionary) -> void:
	for o: Dictionary in plan.get("over", []):
		if not p.out(Rect2(float(o["x0"]) - 10, MGY - 190, float(o["x1"]) - float(o["x0"]) + 20, 120)):
			_over(p, o)
	for d: Dictionary in plan.get("dress", []):
		var x := float(d["x"])
		if not p.out(Rect2(x - 70, MGY - 150, 140, 160)):
			p.save()
			p.at(x, MGY + 2)
			_piece(p, d["t"], Skyline.rng(int(d["seed"])))
			p.restore()
	for b: Dictionary in plan.get("beacons", []):
		var c: Color = b["col"]
		if b["mode"] == "steady" and not p.out(Rect2(float(b["x"]) - 60, float(b["y"]) - 60, 120, 120)):
			p.glow(b["x"], b["y"], b["r"], float(b["r"]) * 0.85, c)


static func _box(p: Scenery.Pen, x: float, y: float, w: float, h: float, col: Color) -> void:
	p.rect(x - 1, y - 1, w + 2, h + 2, INK)
	p.vgrad(x, y, w, h, BuildingArt.dim(col, 1.15), BuildingArt.dim(col, 0.72))
	p.rect(x, y, w, 0.8, Color(1, 1, 1, 0.22))


static func _shadow(p: Scenery.Pen, w: float) -> void:
	p.glow(0, 0, w, 4.0, Color(0, 0, 0, 0.6), false)


static func _wheel(p: Scenery.Pen, x: float, y: float, r: float) -> void:
	p.circ(x, y, r, INK)
	p.circ(x, y, r * 0.55, _c(110, 112, 114))


static func _piece(p: Scenery.Pen, t: String, r: RandomNumberGenerator) -> void:
	match t:
		"lantern":
			# Cast iron, four panes.
			_shadow(p, 10)
			var iron := _c(38, 44, 42)
			p.poly(PackedVector2Array([Vector2(-6, 0), Vector2(-4, -8), Vector2(4, -8), Vector2(6, 0)]), iron)
			p.rect(-1.8, -88, 3.6, 82, iron)
			p.rect(-1.8, -88, 1.0, 82, _c(130, 146, 150, 0.5))
			for y: float in [-20.0, -52.0, -84.0]:
				p.rect(-3.2, y, 6.4, 2.4, iron)
			p.path(PackedVector2Array([Vector2(-9, -78), Vector2(-5, -83), Vector2(0, -80), Vector2(5, -83), Vector2(9, -78)]), 1.4, iron)
			p.poly(PackedVector2Array([Vector2(-4, -88), Vector2(-7, -104), Vector2(7, -104), Vector2(4, -88)]), INK)
			p.poly(PackedVector2Array([Vector2(-3, -89.4), Vector2(-5.4, -103), Vector2(5.4, -103), Vector2(3, -89.4)]), _c(255, 208, 128))
			p.rect(-0.5, -104, 1, 15, iron)
			p.poly(PackedVector2Array([Vector2(-9, -104), Vector2(-3, -111), Vector2(0, -115), Vector2(3, -111), Vector2(9, -104)]), iron)
			p.glow(0, 0, 58, 10, Color(1.0, 0.70, 0.36, 0.30))
		"fountain":
			_shadow(p, 40)
			var st := _c(120, 116, 106)
			p.poly(PackedVector2Array([Vector2(-34, -14), Vector2(34, -14), Vector2(29, 0), Vector2(-29, 0)]), INK)
			p.poly(PackedVector2Array([Vector2(-32.4, -13), Vector2(32.4, -13), Vector2(28, -1), Vector2(-28, -1)]), BuildingArt.dim(st, 0.7))
			_box(p, -36, -18, 72, 4.6, st)
			_box(p, -4, -44, 8, 27, st)
			p.poly(PackedVector2Array([Vector2(-15, -47), Vector2(15, -47), Vector2(7, -40), Vector2(-7, -40)]), st)
			p.ell(0, -47, 15, 2.6, _c(40, 52, 60))
			_box(p, -2.4, -58, 4.8, 11, st)
			p.circ(0, -61, 4.2, INK)
			p.circ(0, -61, 3.2, st)
			for i in 5:
				p.line(-26 + i * 12, -12, -27 + i * 12, -4, 0.6, _c(60, 80, 58, 0.8))
		"tables":
			_shadow(p, 34)
			for s: float in [-1.0, 1.0]:
				var x := s * 21.0
				p.rect(x - 0.9, -17, 1.8, 17, _c(60, 62, 60))
				p.ell(x, -17.4, 11, 2.0, INK)
				p.ell(x, -18, 10, 1.6, _c(150, 140, 118))
				p.path(PackedVector2Array([Vector2(x + 15 * s, -24), Vector2(x + 14 * s, -10), Vector2(x + 7 * s, -10), Vector2(x + 6 * s, 0)]), 1.5, _c(74, 58, 40))
				p.line(x + 14 * s, -10, x + 16 * s, 0, 1.5, _c(74, 58, 40))
			# A torn parasol in the middle.
			p.rect(-0.9, -62, 1.8, 62, _c(92, 78, 58))
			for i in 6:
				if i == 1 and r.randf() < 0.7:
					continue
				var a := -36.0 + i * 12.0
				p.poly(PackedVector2Array([Vector2(0, -68), Vector2(a, -48), Vector2(a + 12, -48)]), _c(150, 58, 46) if i % 2 == 0 else _c(176, 164, 136))
			p.path(PackedVector2Array([Vector2(-36, -48), Vector2(0, -68), Vector2(36, -48)]), 0.9, INK)
		"bikes":
			_shadow(p, 28)
			for s in 2:
				var x := -11.0 + s * 20.0
				var col := [_c(120, 52, 40), _c(60, 90, 100)][s] as Color
				for wx: float in [-9.0, 9.0]:
					p.ring(x + wx, -8, 8, 1.6, INK)
					p.ring(x + wx, -8, 7.6, 0.5, _c(150, 150, 146, 0.6))
				p.path(PackedVector2Array([Vector2(x - 9, -8), Vector2(x - 3, -19), Vector2(x + 7, -19), Vector2(x, -8), Vector2(x - 9, -8)]), 1.5, col)
				p.line(x + 9, -8, x + 6, -23, 1.4, col)
				p.line(x + 4, -24, x + 9, -23, 1.3, _c(40, 40, 42))
				p.line(x - 6, -21.6, x, -21.6, 2.2, _c(40, 32, 26))
		"stall":
			_shadow(p, 38)
			for x: float in [-33.0, 31.4]:
				p.rect(x, -56, 1.8, 56, _c(92, 74, 52))
			p.rect(-32, -26, 64, 26, _c(16, 14, 14))
			_box(p, -34, -24, 68, 23, _c(104, 78, 50))
			for i in 4:
				p.line(-34, -18.5 + i * 5.4, 34, -18.5 + i * 5.4, 0.7, Color(0, 0, 0, 0.5))
			# What nobody bought.
			var goods: Array = [[_c(170, 72, 40), _c(196, 150, 52), _c(96, 122, 52), _c(130, 44, 50)], [_c(112, 128, 60), _c(150, 60, 80), _c(196, 120, 44), _c(90, 70, 110)]][r.randi() % 2]
			for i in 4:
				_box(p, -31 + i * 16, -30, 13.6, 6, _c(120, 94, 60))
				for k in 5 - r.randi() % 3:
					p.circ(-28.4 + i * 16 + k * 2.4, -31 - (k % 2) * 1.6, 1.9, goods[i])
			var cols: Array = [[_c(172, 54, 44), _c(206, 196, 168)], [_c(52, 104, 84), _c(206, 196, 168)], [_c(186, 128, 40), _c(150, 60, 44)]][r.randi() % 3]
			for i in 8:
				var a := -40.0 + i * 10.0
				p.poly(PackedVector2Array([Vector2(a * 0.86, -66), Vector2((a + 10) * 0.86, -66), Vector2(a + 10, -54), Vector2(a + 5, -50.5), Vector2(a, -54)]), cols[i % 2])
			p.vgrad(-36, -66, 72, 4, Color(1, 1, 1, 0.2), Color(1, 1, 1, 0))
			p.vgrad(-32, -51, 64, 18, Color(0, 0, 0, 0.5), Color(0, 0, 0, 0))
			p.circ(0, -46, 2.2, _c(255, 214, 140))
			p.glow(0, -34, 40, 24, Color(1.0, 0.74, 0.40, 0.24))
		"crates":
			_shadow(p, 32)
			for q: Array in [[-28, -13, 24], [-2, -13, 26], [-18, -26, 24]]:
				_box(p, q[0], q[1], q[2], 12, _c(126, 96, 60))
				for i in 3:
					p.line(q[0], float(q[1]) + 3 + i * 3.4, float(q[0]) + float(q[2]), float(q[1]) + 3 + i * 3.4, 0.7, Color(0, 0, 0, 0.45))
			for i in 7:
				p.circ(-14 + i * 3, -28 - (i % 2) * 1.8, 2.2, _c(196, 112, 36))
			for i in 5:
				p.circ(28 + r.randf() * 12, -1.5 - r.randf(), 2.0, _c(188, 104, 34))
		"carts":
			_shadow(p, 32)
			for s in 2:
				p.save()
				p.at(-14 + s * 24, 0, 1, 1, 0.0 if s == 0 else 1.45)
				var y0 := 0.0 if s == 0 else 6.0
				p.path(PackedVector2Array([Vector2(-13, y0 - 26), Vector2(-9, y0 - 24), Vector2(-6, y0 - 9), Vector2(10, y0 - 9)]), 1.3, _c(140, 146, 150))
				p.poly(PackedVector2Array([Vector2(-9, y0 - 24), Vector2(14, y0 - 22), Vector2(11, y0 - 12), Vector2(-6.4, y0 - 11)]), _c(96, 104, 110, 0.35))
				for i in 6:
					p.line(-8 + i * 4, y0 - 24, -5.6 + i * 3.2, y0 - 11, 0.6, _c(170, 176, 180, 0.8))
				for i in 3:
					p.line(-8.4 + i * 0.8, y0 - 21 + i * 3.6, 13.4 - i * 0.8, y0 - 19.4 + i * 3.2, 0.6, _c(170, 176, 180, 0.8))
				for x: float in [-4.0, 9.0]:
					_wheel(p, x, y0 - 2.4, 2.4)
				p.line(-14, y0 - 26, -9, y0 - 26, 2.0, _c(190, 60, 40))
				p.restore()
		"traffic":
			_shadow(p, 8)
			var pole := _c(62, 68, 74)
			p.rect(-1.8, -112, 3.6, 112, pole)
			p.rect(-1.8, -112, 1.0, 112, _c(150, 168, 190, 0.5))
			_box(p, 3, -106, 10, 28, _c(34, 38, 42))
			for i in 3:
				p.circ(8, -100.6 + i * 8.4, 3.0, [_c(70, 22, 18), _c(150, 96, 20), _c(18, 50, 30)][i] as Color)
				p.path(PackedVector2Array([Vector2(4.4, -101.4 + i * 8.4), Vector2(8, -104.6 + i * 8.4), Vector2(11.6, -101.4 + i * 8.4)]), 0.9, INK)
			_box(p, -13, -66, 11, 11, _c(40, 76, 130))
			p.rect(-8.2, -64, 1.6, 7, _c(220, 226, 230))
			p.rect(-10.4, -61.4, 6, 1.4, _c(220, 226, 230))
		"flags":
			for s: float in [-22.0, 22.0]:
				p.glow(s, 0, 8, 2.4, Color(0, 0, 0, 0.6), false)
				_box(p, s - 4, -5, 8, 5, _c(126, 130, 132))
				p.rect(s - 1, -126, 2, 122, _c(158, 164, 170))
				p.circ(s, -127, 2.2, _c(200, 164, 80))
				var blue := s < 0
				var b := _c(44, 78, 132) if blue else _c(168, 166, 156)
				p.poly(PackedVector2Array([Vector2(s + 1, -123), Vector2(s + 14, -120), Vector2(s + 27, -123), Vector2(s + 26, -107), Vector2(s + 20, -104), Vector2(s + 15, -106), Vector2(s + 1, -104)]), b)
				p.poly(PackedVector2Array([Vector2(s + 1, -116), Vector2(s + 14, -113), Vector2(s + 26.6, -116), Vector2(s + 26.4, -112), Vector2(s + 14, -109), Vector2(s + 1, -112)]), _c(196, 164, 84) if blue else _c(44, 78, 132))
		"planter":
			_shadow(p, 34)
			var st2 := _c(130, 136, 140)
			_box(p, -32, -14, 64, 14, st2)
			_box(p, -34, -17, 68, 4, BuildingArt.dim(st2, 1.12))
			for i in 9:
				p.ell(-27 + i * 6.8, -20 - r.randf() * 5, 6.4, 6.0, _c(46 + r.randf() * 18, 62 + r.randf() * 20, 48))
			for i in 7:
				p.circ(-26 + r.randf() * 52, -20 - r.randf() * 8, 1.0, _c(120, 104, 70))
			for x: float in [-46.0, 46.0]:
				p.rect(x - 2.6, -16, 5.2, 16, _c(66, 72, 78))
				p.rect(x - 2.6, -13, 5.2, 2.4, _c(206, 210, 212))
		"statue":
			_shadow(p, 24)
			var pl := _c(140, 144, 148)
			_box(p, -20, -7, 40, 7, pl)
			_box(p, -14, -34, 28, 27, pl)
			_box(p, -17, -38, 34, 4.4, BuildingArt.dim(pl, 1.1))
			p.rect(-9, -26, 18, 9, _c(96, 80, 46))
			for i in 2:
				p.rect(-6.6, -24 + i * 3, 13, 0.8, _c(200, 176, 110, 0.8))
			# A founder in bronze gone green, one arm short.
			var br := _c(74, 112, 100)
			p.poly(PackedVector2Array([Vector2(-7, -38), Vector2(-6, -58), Vector2(-8, -72), Vector2(-3, -76), Vector2(3, -76), Vector2(8, -72), Vector2(6, -58), Vector2(8, -38)]), INK)
			p.poly(PackedVector2Array([Vector2(-6, -38.6), Vector2(-5, -58), Vector2(-7, -71), Vector2(-2.6, -75), Vector2(2.6, -75), Vector2(7, -71), Vector2(5, -58), Vector2(7, -38.6)]), br)
			p.circ(0, -80, 4.8, INK)
			p.circ(0, -80, 4.0, br)
			p.line(6, -71, 17, -82, 4.4, INK)
			p.line(6, -71, 16.6, -81.6, 3.0, br)
			p.line(-3, -73, -4, -42, 0.9, _c(150, 196, 180, 0.5))
			p.line(2, -58, 3, -40, 0.8, Color(0, 0, 0, 0.5))
		"tent":
			_shadow(p, 48)
			var cv := _c(112, 124, 124)
			p.poly(PackedVector2Array([Vector2(-46, 0), Vector2(-42, -32), Vector2(-20, -54), Vector2(20, -54), Vector2(42, -32), Vector2(46, 0)]), INK)
			p.poly(PackedVector2Array([Vector2(-44.6, -1), Vector2(-41, -31.6), Vector2(-19.6, -52.8), Vector2(19.6, -52.8), Vector2(41, -31.6), Vector2(44.6, -1)]), cv)
			p.poly(PackedVector2Array([Vector2(-41, -31.6), Vector2(-19.6, -52.8), Vector2(19.6, -52.8), Vector2(41, -31.6)]), BuildingArt.dim(cv, 0.84))
			p.poly(PackedVector2Array([Vector2(-13, -1), Vector2(-10, -30), Vector2(10, -30), Vector2(13, -1)]), _c(120, 206, 184))
			p.vgrad(-11, -30, 22, 29, Color(0.02, 0.06, 0.06, 0.55), Color(0.02, 0.06, 0.06, 0.1))
			p.rect(-0.6, -30, 1.2, 29, _c(60, 90, 84))
			for x: float in [-28.0, 28.0]:
				p.rect(x - 2.2, -26, 4.4, 14, _c(196, 44, 38))
				p.rect(x - 7, -21.2, 14, 4.4, _c(196, 44, 38))
			p.line(-46, 0, -56, 2, 0.8, _c(190, 190, 180, 0.6))
			p.line(42, -32, 56, 2, 0.8, _c(190, 190, 180, 0.6))
		"flood":
			_shadow(p, 16)
			var y := _c(190, 150, 40)
			p.line(0, -40, -13, 0, 2.2, y)
			p.line(0, -40, 13, 0, 2.2, y)
			p.rect(-1.2, -98, 2.4, 98, _c(110, 114, 112))
			for s: float in [-1.0, 1.0]:
				_box(p, s * 9 - 7, -110, 14, 10, _c(50, 54, 56))
				p.rect(s * 9 - 5.6, -108.4, 11.2, 7, _c(232, 246, 255))
			p.shade(PackedVector2Array([Vector2(-14, -100), Vector2(14, -100), Vector2(62, 6), Vector2(-62, 6)]), PackedColorArray([Color(0.15, 0.20, 0.23), Color(0.15, 0.20, 0.23), Color(0, 0, 0), Color(0, 0, 0)]), true)
		"gurney":
			_shadow(p, 32)
			for x: float in [-20.0, 18.0]:
				_wheel(p, x, -2.6, 2.6)
				p.line(x, -4, -x * 0.7, -20, 1.4, _c(150, 156, 160))
			_box(p, -28, -23, 54, 3, _c(140, 148, 152))
			_box(p, -27, -28, 52, 5, _c(176, 190, 190))
			p.ell(18, -30, 8, 3.2, _c(206, 212, 208))
			p.poly(PackedVector2Array([Vector2(-26, -29), Vector2(-2, -31), Vector2(6, -27), Vector2(2, -10), Vector2(-8, -14), Vector2(-20, -8)]), _c(118, 156, 158))
			p.ell(-6, -24, 5, 3, _c(110, 26, 24, 0.75), 0.4)
		"quarantine":
			_shadow(p, 40)
			for s in 3:
				var x := -40.0 + s * 28.0
				_box(p, x, -30, 25, 22, _c(196, 170, 44))
				p.line(x + 3, -8, x, 0, 1.6, _c(80, 82, 80))
				p.line(x + 22, -8, x + 25, 0, 1.6, _c(80, 82, 80))
				if s == 1:
					p.ring(x + 12.5, -19, 6, 1.6, INK)
					for i in 3:
						p.ring(x + 12.5 + cos(i * TAU / 3 - PI / 2) * 4.4, -19 + sin(i * TAU / 3 - PI / 2) * 4.4, 3.2, 1.2, INK)
				else:
					for i in 3:
						p.poly(PackedVector2Array([Vector2(x + 1 + i * 8, -30), Vector2(x + 5 + i * 8, -30), Vector2(x + 1 + i * 8, -8), Vector2(x - 3 + maxf(3, i * 8.0), -8)]), Color(0.08, 0.08, 0.08, 0.75))
		"drums":
			_shadow(p, 34)
			for q: Array in [[-24, 0, 0], [-6, 0, 1], [12, 0, 2], [-15, -21, 1], [30, 0, 0]]:
				var dc := [_c(52, 84, 120), _c(176, 128, 36), _c(128, 52, 36)][q[2]] as Color
				_box(p, float(q[0]) - 8, float(q[1]) - 21, 16, 20, dc)
				for i in 2:
					p.rect(float(q[0]) - 8.4, float(q[1]) - 15 + i * 7, 16.8, 1.3, BuildingArt.dim(dc, 1.35))
				p.rect(float(q[0]) + 3.6, float(q[1]) - 21, 4.4, 20, Color(0, 0, 0, 0.3))
			p.ell(26, 1, 26, 2.6, _c(96, 120, 34, 0.55))
		"beacon":
			_shadow(p, 12)
			p.rect(-2, -80, 4, 80, _c(150, 116, 34))
			for i in 5:
				p.rect(-2, -76 + i * 16, 4, 8, _c(24, 24, 24))
			_box(p, -11, -58, 22, 15, _c(196, 156, 44))
			p.poly(PackedVector2Array([Vector2(1.6, -56), Vector2(-4, -50), Vector2(-0.4, -50), Vector2(-1.8, -45), Vector2(4, -51.4), Vector2(0.4, -51.4)]), INK)
			_box(p, -4, -83, 8, 3, _c(40, 40, 42))
			p.poly(PackedVector2Array([Vector2(-3.6, -83), Vector2(-3, -89), Vector2(3, -89), Vector2(3.6, -83)]), _c(226, 120, 30))
		"reels":
			_shadow(p, 34)
			for q: Array in [[-17, 17.0], [17, 13.0]]:
				var R: float = q[1]
				p.circ(q[0], -R, R, INK)
				p.circ(q[0], -R, R - 1.2, _c(122, 92, 58))
				p.ring(q[0], -R, R * 0.66, 0.8, Color(0, 0, 0, 0.5))
				for i in 6:
					var a := i * TAU / 6 + R
					p.line(q[0], -R, float(q[0]) + cos(a) * (R - 2), -R + sin(a) * (R - 2), 0.7, Color(0, 0, 0, 0.4))
				p.circ(q[0], -R, R * 0.28, _c(44, 44, 46))
		"container":
			_shadow(p, 54)
			var cc := [_c(132, 58, 38), _c(48, 88, 104), _c(92, 104, 54)][r.randi() % 3] as Color
			_box(p, -52, -48, 104, 46, cc)
			for i in 15:
				p.rect(-49 + i * 6.8, -45, 2.6, 40, BuildingArt.dim(cc, 0.62))
				p.rect(-46.4 + i * 6.8, -45, 0.8, 40, BuildingArt.dim(cc, 1.4))
			for i in 5:
				p.vgrad(-48 + r.randf() * 90, -47, 5 + r.randf() * 6, 20 + r.randf() * 20, _c(70, 36, 18, 0.6), _c(70, 36, 18, 0))
			p.text(0, -21, "NX-%d" % (10 + r.randi() % 89), 12, Color(0.86, 0.84, 0.76, 0.7))


# ── Overhead ───────────────────────────────────────────────────────

const LINE_Y := MGY - 128.0


static func lantern_at(x0: float, x1: float, i: int) -> Vector2:
	var t := (i * 34.0 + 17.0) / (x1 - x0)
	return Vector2(x0 + i * 34.0 + 17.0, LINE_Y + 4.0 * 14.0 * t * (1.0 - t) + 7.0)


static func _over(p: Scenery.Pen, o: Dictionary) -> void:
	var x0 := float(o["x0"])
	var x1 := float(o["x1"])
	var r := Skyline.rng(int(o["seed"]))
	match o["t"]:
		"washing":
			p.cable(x0, LINE_Y, x1, LINE_Y, 9, 0.9, _c(24, 24, 26))
			var x := x0 + 12
			while x < x1 - 16:
				var t := (x - x0) / (x1 - x0)
				var y := LINE_Y + 36.0 * t * (1.0 - t)
				var col := [_c(178, 172, 158), _c(110, 60, 52), _c(76, 92, 112), _c(140, 130, 96)][r.randi() % 4] as Color
				if r.randf() < 0.5:
					# A shirt by its tail.
					p.poly(PackedVector2Array([Vector2(x, y), Vector2(x + 12, y + 0.4), Vector2(x + 12, y + 13), Vector2(x + 16.6, y + 21), Vector2(x + 13, y + 22.4), Vector2(x + 10, y + 18), Vector2(x + 2, y + 18), Vector2(x - 1, y + 22), Vector2(x - 4.4, y + 20.6), Vector2(x, y + 13)]), col)
				else:
					p.poly(PackedVector2Array([Vector2(x, y), Vector2(x + 17, y + 0.4), Vector2(x + 16, y + 20), Vector2(x + 9, y + 22), Vector2(x + 1, y + 20)]), col)
				p.vgrad(x, y + 6, 14, 14, Color(0, 0, 0, 0), Color(0, 0, 0, 0.28))
				x += 20 + r.randf() * 14
		"lanterns":
			p.cable(x0, LINE_Y, x1, LINE_Y, 14, 0.9, _c(24, 24, 26))
			for i in int((x1 - x0) / 34.0):
				var c := lantern_at(x0, x1, i)
				var col := [_c(236, 96, 48), _c(244, 176, 74), _c(214, 74, 84)][i % 3] as Color
				p.ell(c.x, c.y, 5.6, 6.6, INK)
				p.ell(c.x, c.y, 4.8, 5.8, col)
				p.ell(c.x, c.y, 2.0, 5.6, Color(1.0, 0.92, 0.7, 0.55))
				p.rect(c.x - 2.4, c.y - 7.4, 4.8, 1.6, INK)
				p.rect(c.x - 2.4, c.y + 5.8, 4.8, 1.6, INK)
				p.line(c.x, c.y + 7, c.x, c.y + 12, 0.9, _c(196, 150, 70))
		"pipes":
			# A pipe bridge between the sheds.
			for x: float in [x0 + 2, x1 - 6]:
				p.rect(x - 1, LINE_Y - 6, 6, MGY - LINE_Y + 6, INK)
				p.rect(x, LINE_Y - 6, 4, MGY - LINE_Y + 6, _c(72, 76, 74))
			for i in 2:
				var y := LINE_Y - 4 + i * 11
				var col := [_c(120, 112, 92), _c(112, 62, 40)][i] as Color
				p.rect(x0 - 6, y - 1, x1 - x0 + 12, 9, INK)
				p.vgrad(x0 - 6, y, x1 - x0 + 12, 7, BuildingArt.dim(col, 1.25), BuildingArt.dim(col, 0.5))
				var x := x0 + 14 + r.randf() * 20
				while x < x1 - 8:
					p.rect(x, y - 1.6, 3, 10.2, BuildingArt.dim(col, 0.8))
					x += 44
			var vx := lerpf(x0, x1, r.randf_range(0.3, 0.7))
			p.ring(vx, LINE_Y + 21, 5, 1.8, _c(168, 44, 34))
			p.rect(vx - 1, LINE_Y + 12, 2, 6, _c(80, 80, 78))
			for i in 3:
				p.glow(vx + 26 + i * 6, LINE_Y - 12 - i * 11, 12 + i * 5, 9 + i * 4, Color(0.66, 0.68, 0.70, 0.13), false)


# ── On the skyline ─────────────────────────────────────────────────

static func landmark(p: Scenery.Pen, district: String, x: float, base: float, wall: Color) -> void:
	if district == "":
		return
	var rim := Color(0.62, 0.72, 0.96, 0.4)
	p.save()
	p.at(x, base)
	match LOOKS[district]["landmark"]:
		"belfry":
			p.rect(-17, -176, 34, 176, wall)
			p.rect(-17, -176, 1.2, 176, rim)
			p.rect(-20, -178, 40, 4, BuildingArt.dim(wall, 1.3))
			p.poly(PackedVector2Array([Vector2(-18, -178), Vector2(0, -232), Vector2(18, -178)]), BuildingArt.dim(wall, 0.8))
			p.line(0, -232, 0, -246, 1.6, wall)
			p.line(-4.6, -240, 4.6, -240, 1.6, wall)
			p.poly(PackedVector2Array([Vector2(-8, -146), Vector2(-8, -160), Vector2(0, -169), Vector2(8, -160), Vector2(8, -146)]), Color(0.02, 0.02, 0.04, 0.8))
			p.circ(0, -128, 9.4, BuildingArt.dim(wall, 0.6))
			p.circ(0, -128, 7.6, _c(236, 206, 150))
			p.line(0, -128, 0, -133.6, 1.2, INK)
			p.line(0, -128, 4, -126, 1.2, INK)
			p.glow(0, -128, 26, 24, Color(1.0, 0.8, 0.46, 0.34))
		"wheel":
			p.line(-26, 0, 0, -106, 3.0, wall)
			p.line(26, 0, 0, -106, 3.0, wall)
			p.ring(0, -106, 70, 2.6, wall)
			p.ring(0, -106, 62, 1.2, wall)
			for i in 12:
				var d := Vector2.from_angle(i * TAU / 12 + 0.1)
				p.line(0, -106, d.x * 70, -106 + d.y * 70, 0.9, wall)
				p.rect(d.x * 72 - 4, -106 + d.y * 72, 8, 7, BuildingArt.dim(wall, 1.2))
				p.glow(d.x * 70, -106 + d.y * 70, 6, 6, Color(1.0, 0.62, 0.28, 0.8 if i % 4 != 1 else 0.1))
		"dome":
			p.rect(-74, -70, 148, 70, wall)
			p.poly(PackedVector2Array([Vector2(-42, -70), Vector2(0, -92), Vector2(42, -70)]), BuildingArt.dim(wall, 1.12))
			for i in 7:
				p.rect(-36 + i * 11.4, -66, 4.6, 66, BuildingArt.dim(wall, 1.3))
			p.rect(-24, -112, 48, 26, BuildingArt.dim(wall, 0.92))
			var pts := PackedVector2Array()
			for i in 17:
				var a := PI + i * PI / 16
				pts.append(Vector2(cos(a) * 28, -112 + sin(a) * 34))
			p.poly(pts, _c(66, 108, 104).lerp(wall, 0.45))
			p.path(pts, 1.0, rim)
			p.rect(-4, -156, 8, 12, wall)
			p.line(0, -156, 0, -176, 1.4, wall)
			p.glow(0, -72, 80, 40, Color(0.56, 0.70, 1.0, 0.22))
		"helipad":
			p.rect(-42, -188, 84, 188, wall)
			p.rect(-42, -188, 1.2, 188, rim)
			p.rect(-54, -196, 108, 5, BuildingArt.dim(wall, 1.3))
			for s: float in [-52.0, 52.0]:
				p.glow(s, -198, 7, 7, Color(0.4, 1.0, 0.7, 0.8))
			for i in 9:
				for k in 5:
					if (i * 7 + k * 5) % 4 != 0:
						p.rect(-34 + k * 15, -120 + i * 13, 8, 6, _c(158, 208, 216, 0.5))
			p.rect(-5, -176, 10, 32, _c(226, 56, 48))
			p.rect(-16, -165, 32, 10, _c(226, 56, 48))
			p.glow(0, -160, 48, 44, Color(1.0, 0.24, 0.20, 0.46))
		"tower":
			# A cooling tower, its steam lit from below.
			var L := PackedVector2Array()
			var R := PackedVector2Array()
			for i in 13:
				var t := i / 12.0
				var half := 30.0 + 26.0 * pow(absf(t - 0.7) / 0.7, 1.7)
				L.append(Vector2(-half, -170.0 * t))
				R.append(Vector2(half, -170.0 * t))
			R.reverse()
			var edge := L.duplicate()
			L.append_array(R)
			p.poly(L, wall)
			p.path(edge, 1.2, rim)
			for i in 6:
				p.glow(6 + i * 13, -180 - i * 13, 32 + i * 9, 17 + i * 4, Color(0.62, 0.52, 0.44, 0.24 - i * 0.025), false)
			for s: float in [-32.0, 32.0]:
				p.glow(s, -168, 6, 6, Color(1, 0.2, 0.1, 0.8))
	p.restore()
