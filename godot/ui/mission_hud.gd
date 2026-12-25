class_name MissionHud
## The sortie HUD in screen space, built from the parts of the siege's
## (HudKit): the top band (place, route bar, leader, loot), the
## followers, objectives and their toasts, the moves panel, boss bar,
## defence timer, checkpoint banner, the survivor trade dialog, the end
## of a mission with its grade and the pause panel. The radio panel is
## Hud.d_radio_subtitle (drawn under this layer by the screen).

const CW := 900.0
const CH := 530.0
const RIGHT := 892.0
const TOP := 47.0
const ROW := 14.0
const MAX_W := 300.0
const TOAST_MS := 2600.0
const CHECKPOINT_DUR := 2800.0
const CIV := Color("#9ae2ff")

## The route bar in the band.
const ROUTE := Rect2(246, 10, 320, 10)


static func _mx(m: Dictionary, x: float, r: Rect2) -> float:
	return r.position.x + x / float(m["W"]) * r.size.x


## `band`: with the band, the party, the objectives; PhoneHud shows them
## beside the picture otherwise.
static func draw(ci: CanvasItem, m: Dictionary, now: float, keys: bool = true, band: bool = true) -> void:
	if m.get("dark", false):
		ci.draw_rect(Rect2(0, 0, CW, CH), Color(2 / 255.0, 4 / 255.0, 14 / 255.0, 0.22))
	if band:
		HudKit.band(ci, 40)
		_place(ci, m)
		HudKit.rule(ci, 233, 6, 35)
		route_at(ci, m, now, ROUTE, 1.0)
		_lead(ci, m, now)
		_loot(ci, m)
		_party(ci, m)
	d_objectives(ci, m, now, band)
	_boss(ci, m)
	if m["objective"] == "defend":
		_defend(ci, m, now)
	if band and Heat.on(m) and m["state"] == "active":
		var up := (m.get("followers", []) as Array).filter(func(f: Dictionary) -> bool: return float(f["hp"]) > 0 and f["state"] != "dead").size()
		d_heat(ci, Rect2(8, 51 + 24 * up, 118, 18), m, now)
	if keys and m["state"] == "active":
		var s: Dictionary = m["soldier"]
		var fork: Variant = m.get("fork")
		var in_fork: bool = fork is Dictionary and float(s["x"]) >= float(fork["startX"]) - 240 and float(s["x"]) <= float(fork["endX"])
		ci.draw_rect(Rect2(0, CH - 20, 428, 20), KEYS_BACK)
		HudKit.hints(ci, 10, CH - 8, I18n.t("A/D MOVE · W/S PICK A ROAD (back or front) · SPACE FIRE · ESC PAUSE") if in_fork else I18n.t("A/D MOVE · W/S DEPTH · SPACE FIRE · C JUMP · E STAIRS/DOORS · ESC PAUSE"), 8, 412)
	if m["state"] == "won" or m["state"] == "lost":
		_end_overlay(ci, m, now)
	if m.get("dialog") is Dictionary and m["dialog"]["type"] == "trade":
		_trade(ci, m)


## How awake the street is: four lamps, and what it does to the loot.
static func d_heat(ci: CanvasItem, r: Rect2, m: Dictionary, now: float) -> void:
	var h := float(m.get("heat", 0.0))
	var s := Heat.stage(m)
	var col := HudKit.TXT if s == 0 else Color("#ffd54a").lerp(HudKit.BAD, (s - 1) / 3.0)
	var k := r.size.y / 18.0
	HudKit.plate(ci, r, Color(col, 0.6 if s < 3 else 0.6 + 0.35 * sin(now / 160.0)))
	var fs := roundi(9 * k)
	var lab := I18n.t("HEAT")
	HudKit.text(ci, r.position.x + 6 * k, r.position.y + 12.5 * k, lab, fs, col, true)
	var pay := "+%d%%" % roundi(DHeat.LOOT * s * 100.0)
	HudKit.text(ci, r.end.x - 6 * k, r.position.y + 12.5 * k, pay, fs, Color("#a6e070") if s > 0 else HudKit.DIM, true, 1)
	var x0 := r.position.x + 12 * k + HudKit.width(lab, fs, true)
	var x1 := r.end.x - 12 * k - HudKit.width("+80%", fs, true)
	var w := (x1 - x0) / DHeat.TOP
	for i in DHeat.TOP:
		var q := Rect2(x0 + i * w, r.position.y + 6 * k, w - 2 * k, 6 * k)
		ci.draw_rect(q, Color(1, 1, 1, 0.13))
		ci.draw_rect(Rect2(q.position, Vector2(q.size.x * clampf(h - i, 0.0, 1.0), q.size.y)), col if i < s else Color(col, 0.7))


## What to do in this place.
static func goal_text(m: Dictionary) -> String:
	var obj: String
	if m["objective"] == "defend":
		obj = I18n.t("· HOLD THE FLAG")
	elif m.get("room") != null:
		obj = I18n.t("· {room} · E AT THE EXIT", {room = I18n.t(Rooms.room_kind(m["room"]["door"])["name"]).to_upper()})
	elif m["objective"] == "explore":
		obj = I18n.t("· EXPLORE · BACK TO VAN TO LEAVE")
	else:
		obj = I18n.t("· REACH THE EXIT")
	return obj


## Where: the place, its risk, what to do there.
static func _place(ci: CanvasItem, m: Dictionary) -> void:
	var dest: Dictionary = m["dest"]
	var icon := Icons.id_of(str(dest["icon"])) if dest.get("icon") else ""
	var x := 10.0
	if icon != "":
		HudKit.icon(ci, icon, 9, 4, 18)
		x = 32.0
	var title := I18n.t(str(dest.get("name", ""))).to_upper()
	HudKit.squeezed(ci, x, 17, title, 12, 228 - x, Color("#b4ec80"), true)
	var risk: String = dest.get("risk", "")
	var rc := HudKit.BAD if risk == "HIGH" else HudKit.WARN if risk == "MED" else HudKit.OK
	var rk := I18n.t(risk)
	HudKit.text(ci, 10, 33, rk, 9, rc, true)
	var sx := 16.0 + HudKit.width(rk, 9, true)
	HudKit.squeezed(ci, sx, 33, goal_text(m), 9, 230 - sx, HudKit.TXT)
	if m["objective"] == "explore" and int(m.get("keys", 0)) > 0:
		HudKit.plate(ci, Rect2(8, 128, 44, 17), HudKit.WARN)
		HudKit.text(ci, 30, 140, "✂ ×%d" % int(m["keys"]), 10, HudKit.WARN, true, 0)


## The way through: road, buildings and barricades, who is where; under
## it the count that opens the exit, the rescued, the vial.
static func route_at(ci: CanvasItem, m: Dictionary, now: float, R: Rect2, k: float) -> void:
	var PX := R.position.x
	var PW := R.size.x
	var PY := R.position.y
	var PH := R.size.y
	# Marks and texts grow with it.
	var e := minf(k, 2.0)
	var fs := roundi(9 * k) + (3 if k > 1.0 else 0)
	var ty := PY + 23.0 * k - (8.0 if k > 1.0 else 0.0)
	ci.draw_rect(R.grow(1.0), Color(0, 0, 0, 0.75))
	ci.draw_rect(R, Color(0.09, 0.115, 0.08, 0.95))
	if m["objective"] == "defend" and m.get("defendStartedAt"):
		HudKit.bar(ci, R, minf(1.0, (now - float(m["defendStartedAt"])) / float(m["defendDuration"])), Color("#ff9a4c"))
	else:
		ci.draw_rect(Rect2(PX, PY, PW * float(m["soldier"]["x"]) / float(m["W"]), PH), Color("#3f6a28"))
	for sg: Dictionary in m.get("segs", []) if m.get("segs") is Array else []:
		var a := _mx(m, float(sg["x0"]), R)
		var b := _mx(m, float(sg["x1"]), R)
		ci.draw_rect(Rect2(a, PY + 2, b - a, PH - 4), Color("#c04a34", 0.75) if sg["locked"] else Color("#a88a5a", 0.65))
	if m.get("fork") is Dictionary:
		var a := _mx(m, float(m["fork"]["startX"]), R)
		ci.draw_rect(Rect2(a, PY + PH - 2, _mx(m, float(m["fork"]["endX"]), R) - a, 2), HudKit.WARN)
	if float(m.get("entranceX", 0)) > 0:
		ci.draw_rect(Rect2(_mx(m, float(m["entranceX"]), R) - 1, PY - 2, 2, PH + 4), Color("#d0a860"))
	if m["objective"] == "defend":
		HudKit.text(ci, _mx(m, float(m["defendAnchor"]), R), PY + 9 * e, "⚑", roundi(10 * e), Color("#ffb060"), true, 0)
	elif m["objective"] == "explore":
		HudKit.icon(ci, "door" if m.get("room") != null else "van", PX + 1, PY - 2, 14 * e)
	else:
		HudKit.text(ci, PX + PW + 8 * k, PY + 9 * e, "★", roundi(11 * e), HudKit.WARN, true, 0)
	for z: Dictionary in m["zombies"]:
		if z["state"] == "dead" or not z["activated"]:
			continue
		var big: bool = z["type"] == "brute"
		var r := (2.8 if big else 1.4) * e
		ci.draw_rect(Rect2(_mx(m, float(z["x"]), R) - r, PY + PH / 2 - r, r * 2, r * 2), Color("#ffa040") if big else Color("#ff5a48"))
	for h: Dictionary in m.get("humans", []):
		if h["state"] == "dead" or not h.get("hostile", false) or not (h.get("activated", false) or h.get("compact", false)):
			continue
		var r := (2.8 if h.get("colonel", false) else 1.6) * e
		ci.draw_rect(Rect2(_mx(m, float(h["x"]), R) - r, PY + PH / 2 - r, r * 2, r * 2), Color("#e8c478") if h.get("compact", false) else Color("#ff9a4c"))
	for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
		if not (p is Dictionary) or float(p["hp"]) <= 0 or p["state"] == "dead":
			continue
		var lead := is_same(p, m["soldier"])
		var x := _mx(m, float(p["x"]), R)
		ci.draw_rect(Rect2(x - 1.5 * e, PY - 1, 3 * e, PH + 2), Color.WHITE if lead else Color("#8cff70"))
		if lead:
			ci.draw_primitive(PackedVector2Array([Vector2(x - 4 * e, PY - 6 * e), Vector2(x + 4 * e, PY - 6 * e), Vector2(x, PY - 1)]), PackedColorArray([Color.WHITE]), PackedVector2Array())
	ci.draw_rect(Rect2(PX - 0.5, PY - 0.5, PW + 1, PH + 1), Color("#4c7038"), false, 1.0)

	var need := Mission.goal_need(m)
	if m.get("compactAssault", false):
		var gr := Objectives.garrison_of(m)
		HudKit.text(ci, PX, ty, I18n.t("🏴 GARRISON {a}/{b}", {a = gr["down"], b = gr["total"]}) + (I18n.t(" · VOSS DOWN") if gr["voss"] else ""), fs, HudKit.OK if gr["done"] else Color("#e8c478"), true)
	elif m["objective"] == "explore":
		HudKit.text(ci, PX, ty, I18n.t("☠ KILLS {n}", {n = int(m.get("killedCount", 0))}), fs, HudKit.TXT, true)
	else:
		HudKit.text(ci, PX, ty, I18n.t("HOSTILES {a}/{b}", {a = mini(int(m["killedCount"]), need), b = need}), fs, HudKit.OK if int(m["killedCount"]) >= need and need > 0 else HudKit.WARN, true)
	var total: int = (m.get("rescuables", []) as Array).size()
	if total > 0:
		var following := 0
		for r: Dictionary in m["rescuables"]:
			if r["state"] == "following" and float(r["hp"]) > 0:
				following += 1
		HudKit.text(ci, PX + 112 * k, ty, I18n.t("👤 RESCUE {a}/{b}", {a = following, b = total}), fs, CIV, true)
	if m.get("_vaccineCampaign", false):
		var got: bool = m.get("_vaccineCollected", false)
		var fell: bool = m.get("_vaccineDropped", false)
		var vt := (I18n.t("💉 VIAL DROPPED") if fell else I18n.t("💉 VIAL SECURED")) if got else I18n.t("💉 VIAL —")
		HudKit.text(ci, PX + PW, ty, vt, fs, Color("#ffa060") if fell else Color("#98ff98") if got else HudKit.DIM, true, 1)


## The rounds in his weapon: [text, colour].
static func ammo_text(s: Dictionary) -> Array:
	var knife: bool = int(s["ammo"]) <= 0 and int(s.get("magsLeft", 0)) <= 0
	var at: String = I18n.t("🔪 KNIFE") if knife else I18n.t("RELOADING…") if s["state"] == "reload" else I18n.t("AMMO {a}/{b}", {a = int(s["ammo"]), b = int(s["maxAmmo"])})
	return [at, HudKit.BAD if knife else HudKit.WARN if int(s["ammo"]) <= 4 else HudKit.OK]


## The man in front: face, health, stamina, rounds and magazines.
static func _lead(ci: CanvasItem, m: Dictionary, now: float) -> void:
	HudKit.rule(ci, 578, 6, 35)
	var s: Dictionary = m["soldier"]
	var pct := maxf(0.0, float(s["hp"]) / Sortie.f(s, "maxHp", 100.0))
	var hc := HudKit.level_col(pct)
	HudKit.face(ci, {soldier = s}, 585, 5, 30, hc.lerp(HudKit.EDGE, 0.4))
	HudKit.squeezed(ci, 621, 14, str(s["name"]).to_upper(), 10, 50, HudKit.TXT, true)
	HudKit.bar(ci, Rect2(674, 6, 76, 8), pct, hc, 4)
	HudKit.text(ci, 755, 14, str(maxi(0, roundi(float(s["hp"])))), 10, hc, true)
	var mxs := Ent.max_stam(s)
	var st := clampf((float(s["stam"]) if s.get("stam") != null else mxs) / mxs, 0.0, 1.0)
	HudKit.bar(ci, Rect2(674, 17, 76, 3), st, Color("#ffb850") if Ent.winded(s) and int(floor(now / 200.0)) % 2 == 1 else Color("#6ab8f0"))
	var at := ammo_text(s)
	HudKit.squeezed(ci, 621, 32, at[0], 11, 82, at[1], true)
	var ml := int(s.get("magsLeft", 0))
	var mt := I18n.t("MAGS")
	HudKit.text(ci, 708, 32, mt, 8, HudKit.TXT)
	var x := 712.0 + HudKit.width(mt, 8)
	if ml == 0:
		HudKit.text(ci, x, 32, "0", 10, HudKit.BAD, true)
	for i in mini(6, ml):
		ci.draw_rect(Rect2(x + i * 6, 24, 4, 9), Color("#d8b860"))
		ci.draw_rect(Rect2(x + i * 6, 24, 4, 2), Color("#fff0b0"))


## What has been picked up so far, one label each.
static func loot_list(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = m["collected"]
	for k: String in c:
		var v: Variant = c[k]
		if v == null or v is Array or k == "rescuedCivs" or (v is bool and not v) or ((v is int or v is float) and float(v) <= 0):
			continue
		var lbl: String = "👤" if k == "civilian" else "🎖" if k == "lostSoldier" else str(DExpeditions.objIcons.get(k, k.left(1)))
		out.append(lbl + ("" if v is bool else Sortie.num(v)))
	return out


static func _loot(ci: CanvasItem, m: Dictionary) -> void:
	HudKit.rule(ci, 782, 6, 35)
	var cx := 788.0
	var row := 0
	for txt in loot_list(m):
		var w := HudKit.width(txt, 11, true) + 8
		if cx + w > CW - 2 and row == 0:
			row = 1
			cx = 788.0
		HudKit.text(ci, cx, 32 if row else 16, txt, 11, CIV, true)
		cx += w


## The others: face, health, rounds and magazines.
static func _party(ci: CanvasItem, m: Dictionary) -> void:
	var i := 0
	for f: Dictionary in m.get("followers", []):
		if float(f["hp"]) <= 0 or f["state"] == "dead":
			continue
		var y := 47.0 + i * 24
		i += 1
		var fp := maxf(0.0, float(f["hp"]) / Sortie.f(f, "maxHp", 100.0))
		var col := HudKit.level_col(fp)
		HudKit.plate(ci, Rect2(8, y, 142, 22), HudKit.EDGE, 1.0, Color.TRANSPARENT, Color(0.022, 0.036, 0.02, 0.80), 4)
		HudKit.face(ci, {soldier = f}, 11, y + 2, 18, col.lerp(HudKit.EDGE, 0.5))
		HudKit.squeezed(ci, 34, y + 10, str(f["name"]), 9, 60, HudKit.TXT, true)
		HudKit.bar(ci, Rect2(35, y + 14, 60, 4), fp, col)
		var dry: bool = int(f["ammo"]) <= 0 and int(f.get("magsLeft", 0)) <= 0
		HudKit.text(ci, 145, y + 14, "🔪" if dry else "%d+%dm" % [int(f["ammo"]), int(f.get("magsLeft", 0))], 9, HudKit.BAD if dry else HudKit.TXT, true, 1)


static func _boss(ci: CanvasItem, m: Dictionary) -> void:
	for z: Dictionary in m["zombies"]:
		if z["type"] == "brute" and z["state"] != "dead" and z["activated"] and absf(float(z["x"]) - float(m["soldier"]["x"])) < 560:
			var bw := 300.0
			var bx := (CW - bw) / 2
			var by := 76.0 if m["objective"] == "defend" else 47.0
			HudKit.plate(ci, Rect2(bx - 10, by, bw + 20, 29), Color("#a83a28"), 1.0, Color.TRANSPARENT, Color(0.13, 0.03, 0.02, 0.9), 7)
			HudKit.text(ci, CW / 2, by + 13, I18n.t("☠ BRUTE"), 11, Color("#ff9a80"), true, 0)
			HudKit.bar(ci, Rect2(bx, by + 18, bw, 7), float(z["hp"]) / float(z["maxHp"]), Color("#e8482e"), 10)
			return


static func _defend(ci: CanvasItem, m: Dictionary, now: float) -> void:
	var ty := 47.0
	var col := Color("#ffa040")
	if not m.get("defendStartedAt"):
		var s := I18n.t("REACH THE DEFEND FLAG →")
		var w := HudKit.width(s, 11, true) + 28
		HudKit.plate(ci, Rect2(CW / 2 - w / 2, ty, w, 24), col, 1.0, col)
		HudKit.text(ci, CW / 2 + 1, ty + 16, s, 11, col, true, 0)
		return
	var left := maxi(0, ceili((float(m["defendDuration"]) - (now - float(m["defendStartedAt"]))) / 1000.0))
	var tot := ceili(float(m["defendDuration"]) / 1000.0)
	HudKit.plate(ci, Rect2(CW / 2 - 90, ty, 180, 27), col, 1.0, Color.TRANSPARENT, HudKit.FACE, 6)
	HudKit.text(ci, CW / 2, ty + 15, I18n.t("🚚 EXTRACTION") if m.get("extraction") != null else I18n.t("⌛ DEFEND {s}s", {s = left}), 13, col, true, 0)
	HudKit.bar(ci, Rect2(CW / 2 - 80, ty + 19, 160, 4), 1 - float(left) / tot, col)


## The end of a mission: how it went, what was hauled, the grade.
static func _end_overlay(ci: CanvasItem, m: Dictionary, now: float) -> void:
	var age := now - float(m["endedAt"])
	var f := clampf(age / 600.0, 0.0, 1.0)
	ci.draw_rect(Rect2(0, 0, CW, CH), Color(0.006, 0.012, 0.006, f * 0.72))
	var case_lost: bool = m.get("_caseLost", false)
	var success: bool = m["state"] == "won" and not case_lost
	var col := Color("#b4ec80") if success else HudKit.BAD
	HudKit.plate(ci, Rect2(CW / 2 - 290, CH / 2 - 78, 580, 224), Color(col, 0.6), f, Color.TRANSPARENT, Color(0.022, 0.036, 0.02, 0.94), 10)
	var title := I18n.t("★ MISSION SUCCESS ★") if success else I18n.t("✖ THE VIAL IS LOST") if case_lost else I18n.t("✖ MISSION FAILED")
	HudKit.text(ci, CW / 2, CH / 2 - 34, title, HudKit.fit(title, 34, 540, true), Color(col, f), true, 0)
	HudKit.text(ci, CW / 2, CH / 2 - 12, I18n.t("Returning to Fort Omega...") if success else I18n.t("The squad made it through without the vaccine.") if case_lost else I18n.t("{name} did not return.", {name = m["soldier"]["name"]}), 12, Color(HudKit.TXT, f), false, 0)
	var haul: Array = []
	var c: Dictionary = m["collected"]
	for k: String in c:
		if (c[k] is int or c[k] is float) and float(c[k]) > 0 and k != "rescuedCivs":
			haul.append("%s %s" % [DExpeditions.objIcons.get(k, k), Sortie.num(c[k])])
	var line := I18n.t("☠ {n} kills", {n = int(m["killedCount"])}) + ("   ·   " + "   ".join(PackedStringArray(haul)) if m["state"] == "won" and not haul.is_empty() else "")
	HudKit.text(ci, CW / 2, CH / 2 + 12, line, HudKit.fit(line, 13, 550, true), Color(CIV, f), true, 0)
	d_report_grade(ci, SortieReport.sortie_report(m), CW / 2, CH / 2 + 28, age, f)


## The survivor trade dialog; keeps the ACCEPT / REFUSE hit rects.
static func _trade(ci: CanvasItem, m: Dictionary) -> void:
	var offer: Dictionary = m["dialog"]["offer"]
	var w := 560.0
	var h := 236.0
	var x := (CW - w) / 2
	var y := (CH - h) / 2
	ci.draw_rect(Rect2(0, 0, CW, CH), Color(0.006, 0.012, 0.006, 0.78))
	HudKit.plate(ci, Rect2(x, y, w, h), Color("#6a9a48"), 1.0, Color.TRANSPARENT, Color(0.03, 0.05, 0.026, 0.98), 10)
	ci.draw_rect(Rect2(x + 20, y + 32, w - 40, 1), Color("#3d6030"))
	var head := I18n.t("SURVIVOR CAMP — TRADE OFFER")
	HudKit.text(ci, CW / 2, y + 23, head, HudKit.fit(head, 14, w - 40, true), Color("#c8f4a0"), true, 0)
	var said := I18n.t("\"We can spare some supplies — but it's not free.\"")
	HudKit.text(ci, CW / 2, y + 50, said, HudKit.fit(said, 11, w - 40), HudKit.TXT, false, 0)
	var desc := I18n.t("They offer: {desc}", {desc = I18n.t(offer["desc"])})
	HudKit.text(ci, CW / 2, y + 66, desc, HudKit.fit(desc, 11, w - 40), HudKit.TXT, false, 0)
	var half := (w - 40 - 44) / 2.0
	for q: Array in [["YOU GIVE: {list}", offer["give"], x + 20, Color("#ff9a6a"), Color(0.16, 0.07, 0.04, 0.9)], ["YOU GET:  {list}", offer["get"], x + 20 + half + 44, CIV, Color(0.04, 0.10, 0.13, 0.9)]]:
		var goods: Dictionary = q[1]
		var bx: float = q[2]
		HudKit.plate(ci, Rect2(bx, y + 80, half, 66), Color(q[3], 0.55), 1.0, Color.TRANSPARENT, q[4], 6)
		HudKit.text(ci, bx + half / 2, y + 95, I18n.t(q[0], {list = ""}).strip_edges(), 10, q[3], true, 0)
		var step := half / maxf(1.0, goods.size())
		var i := 0
		for k: String in goods:
			var id := Icons.id_of(str(DExpeditions.objIcons.get(k, "")))
			var gx := bx + step * (i + 0.5)
			var n := Sortie.num(goods[k])
			var tw := HudKit.width(n, 17, true)
			var iw := 28.0 if id != "" else 0.0
			if id != "":
				HudKit.icon(ci, id, gx - (tw + iw) / 2, y + 107, 24)
			else:
				HudKit.text(ci, gx, y + 143, k, 8, HudKit.TXT, false, 0)
			HudKit.text(ci, gx - (tw + iw) / 2 + iw, y + 126, n, 17, Color.WHITE, true)
			i += 1
	HudKit.icon(ci, "swap", CW / 2 - 13, y + 100, 26)
	var bw := 236.0
	var bh := 38.0
	var by := y + h - bh - 24
	var ax := x + 24
	var rx := x + w - bw - 24
	for q: Array in [[ax, "✓ ACCEPT", "Y", Color("#a8e070"), Color("#2f641a")], [rx, "✖ REFUSE (fight)", "N", Color("#ff9a88"), Color("#5a1c14")]]:
		HudKit.plate(ci, Rect2(q[0], by, bw, bh), q[3], 1.0, Color.TRANSPARENT, q[4], 6, 2)
		var s := I18n.t(q[1])
		var kw := HudKit.key(ci, float(q[0]) + 10, by + 23, q[2], 11)
		HudKit.text(ci, float(q[0]) + (bw + kw + 10) / 2, by + 24, s, HudKit.fit(s, 13, bw - kw - 30, true), Color.WHITE, true, 0)
	if m["dialog"].get("_error"):
		var e := I18n.t(m["dialog"]["_error"])
		HudKit.text(ci, CW / 2, y + h - 8, e, HudKit.fit(e, 11, w - 40, true), HudKit.BAD, true, 0)
	m["dialog"]["_buttons"] = {accept = Rect2(ax, by, bw, bh), refuse = Rect2(rx, by, bw, bh)}


# ── Objectives panel and toast (render/objectives.js) ──────────────

## An objective: [text with its mark, count, colour].
static func objective_line(o: Dictionary) -> Array:
	var st: String = o["state"]
	var mark := "✔" if st == "done" else "✖" if st == "failed" else "◇" if o.get("side", false) else "▸"
	var side: bool = o.get("side", false) or o.get("job", false)
	return ["%s %s" % [mark, o["text"]], str(o["count"]) if st == "active" and o.get("count") != null else "",
		HudKit.OK if st == "done" else HudKit.BAD if st == "failed" else Color("#ffdc6a") if side else HudKit.TXT]


static func d_objectives(ci: CanvasItem, m: Dictionary, now: float, box: bool = true) -> void:
	var objs := Objectives.mission_objectives(m, now)
	var cd: Variant = DMissionExtras.MISSION_CONDS.get(m["cond"]) if m.get("cond") != null else null
	if box and (not objs.is_empty() or cd != null):
		var rows: Array = []
		for o: Dictionary in objs:
			var line := objective_line(o)
			rows.append({o = o, text = line[0], count = line[1], col = line[2]})
		var head := I18n.t("OBJECTIVES")
		var tag := "%s %s" % [cd["icon"], I18n.t(cd["name"])] if cd != null else ""
		var hw := HudKit.width(head, 8, true)
		var w := hw + (HudKit.width(tag, 9, true) + 18 if tag != "" else 0.0) + 20
		for r: Dictionary in rows:
			w = maxf(w, HudKit.width(r["text"], 10, true) + (HudKit.width(r["count"], 10, true) + 10 if r["count"] != "" else 0.0) + 20)
		w = minf(MAX_W, maxf(160.0, ceilf(w)))
		var x := RIGHT - w
		var h := 17 + rows.size() * ROW + 4
		HudKit.plate(ci, Rect2(x, TOP, w, h), HudKit.EDGE, 1.0, HudKit.OK)
		HudKit.text(ci, x + 10, TOP + 12, head, 8, HudKit.DIM, true)
		if tag != "":
			HudKit.text(ci, RIGHT - 8, TOP + 12, HudKit.cut(tag, 9, w - hw - 26, true), 9, Style.ink(Color(cd["color"])), true, 1)
		for i in rows.size():
			var r: Dictionary = rows[i]
			var o: Dictionary = r["o"]
			var y := TOP + 17 + i * ROW + 9
			var col: Color = r["col"]
			var cw: float = HudKit.width(r["count"], 10, true) + 10 if r["count"] != "" else 0.0
			HudKit.text(ci, x + 10, y, HudKit.cut(r["text"], 10, w - 18 - cw, true), 10, col, true)
			if r["count"] != "":
				HudKit.text(ci, RIGHT - 8, y, r["count"], 10, Color("#ffdc6a") if o.get("side", false) else HudKit.WARN, true, 1)
	var ts: Variant = m.get("objToast")
	var age := now - float(ts["at"]) if ts is Dictionary else INF
	if m["state"] == "active" and age >= 0 and age < TOAST_MS:
		var a := minf(1.0, minf(age / 150.0, (TOAST_MS - age) / 400.0))
		var good: bool = ts["ok"]
		var col := Color("#ffdc6a") if good else HudKit.BAD
		# Larger where the band is not (PhoneHud).
		var k := 1.0 if box else 2.0
		var fs := int(13 * k)
		var ts_ := int(11 * k)
		var bw := minf(460.0 if box else CW - 20.0, maxf(HudKit.width(ts["title"], fs, true), HudKit.width(ts["text"], ts_)) + 64 * k)
		# It drops into place from the band above.
		var by := 80.0 - (0.0 if Motion.reduced() else 16.0 * pow(1.0 - clampf(age / 180.0, 0.0, 1.0), 2.0))
		var bx := CW / 2 - bw / 2
		HudKit.plate(ci, Rect2(bx, by, bw, 42 * k), Color(col, 0.8), a, col, Color(0.03, 0.045, 0.022, 0.94), 7)
		HudKit.icon(ci, "medal" if good else "skull", bx + 11 * k, by + 10 * k, 22 * k, a)
		HudKit.text(ci, bx + 42 * k, by + 17 * k, ts["title"], fs, Color(col, a), true)
		HudKit.text(ci, bx + 42 * k, by + 33 * k, HudKit.cut(ts["text"], ts_, bw - 52 * k), ts_, Color(HudKit.TXT, a))


# ── Moves panel (render/moves.js) ──────────────────────────────────

static func d_moves_hud(ci: CanvasItem, m: Dictionary, now: float) -> void:
	if m["state"] != "active":
		return
	var s: Dictionary = m["soldier"]
	if float(s["hp"]) <= 0:
		return
	var w := 204.0
	var h := 56.0
	var x := CW - w - 5
	var y := CH - h - 3
	HudKit.plate(ci, Rect2(x, y, w, h), HudKit.EDGE, 1.0, Color.TRANSPARENT, HudKit.FACE, 6)
	# Grenades.
	var n := Moves.nades_of(m)
	HudKit.key(ci, x + 7, y + 15, "G")
	HudKit.icon(ci, "bomb", x + 24, y + 4, 14, 1.0 if n > 0 else 0.4)
	for i in Moves.NADE_MAX:
		ci.draw_rect(Rect2(x + 42 + i * 8, y + 6, 5, 10), Color("#ffdc6a") if i < n else Color(1, 1, 1, 0.14))
	# The roll, and when it is ready again.
	HudKit.key(ci, x + 94, y + 15, "⇧")
	var cd := Sortie.f(s, "rollCd")
	var tired := (float(s["stam"]) if s.get("stam") != null else Ent.max_stam(s)) < Moves.ROLL_COST
	var rt := I18n.t("ROLL")
	var rc := HudKit.DIM if cd > 0 else Color("#ffb850") if tired else HudKit.OK
	HudKit.text(ci, x + 111, y + 15, rt, 9, rc, true)
	var bx := x + 116 + HudKit.width(rt, 9, true)
	HudKit.bar(ci, Rect2(bx, y + 8, x + w - 8 - bx, 5), 1 - minf(1.0, cd / (Moves.ROLL_MS + Moves.ROLL_CD)), rc)
	# What is in the hands: gun or blade, drawn.
	HudKit.key(ci, x + 7, y + 32, "Q")
	var slung: bool = s.get("knifeReady", false)
	var dry: bool = int(s["ammo"]) <= 0 and int(s.get("magsLeft", 0)) <= 0 and int(s.get("_loose", 0)) <= 0
	var mt := DWeapons.melee_of(s)
	var wpn: Dictionary = DWeapons.WPN.get(s["weapon"], DWeapons.WPN["rifle"])
	HudKit.art(ci, UiArt.melee(mt, Vector2(46, 16)) if slung else UiArt.gun(s["weapon"] if DWeapons.WPN.has(s["weapon"]) else "rifle", Vector2(46, 16)), x + 25, y + 20, Color(1.3, 1.3, 1.25))
	var label: String = I18n.t(DWeapons.MELEE[mt]["name"]).to_upper() if slung else I18n.t(wpn["name"])
	var ls := HudKit.fit(label, 10, w - 84, true, 8)
	HudKit.text(ci, x + 76, y + 32, HudKit.cut(label, ls, w - 84, true), ls, Color("#ffcc80") if slung else HudKit.TXT, true)
	if now - Sortie.f(s, "swapAt", -1e9) < 220:
		ci.draw_rect(Rect2(x + 3, y + 19, w - 6, 18), Color(1, 220 / 255.0, 120 / 255.0, 0.3 * (1 - (now - float(s["swapAt"])) / 220.0)))
	# [F] and [R], with the loose rounds.
	var ml := I18n.t("[F] MELEE").substr(4)
	HudKit.key(ci, x + 7, y + 49, "F")
	HudKit.text(ci, x + 24, y + 49, ml, 8, HudKit.TXT)
	var rx := x + 32 + HudKit.width(ml, 8)
	if s["state"] == "reload":
		HudKit.squeezed(ci, rx, y + 49, I18n.t("RELOADING…"), 9, x + w - 6 - rx, HudKit.WARN, true)
		return
	var rl := (I18n.t("[R] RELOAD · {n} LOOSE", {n = int(s["_loose"])}) if int(s.get("_loose", 0)) > 0 else I18n.t("[R] RELOAD")).substr(4)
	HudKit.key(ci, rx, y + 49, "R")
	HudKit.squeezed(ci, rx + 17, y + 49, rl, 8, x + w - 6 - rx - 17, HudKit.BAD if dry else HudKit.TXT, dry)


## The ability V would use: {icon, text, on, who}. With nobody able, the
## next one that will be.
static func ability(m: Dictionary, now: float) -> Dictionary:
	var p := Roles.sortie_pick(m, now)
	var on := not p.is_empty()
	if not on:
		for o: Dictionary in Mission.alive_party(m):
			if Roles.uses_left(o) > 0 and (p.is_empty() or Roles.left(o, now) < Roles.left(p, now)):
				p = o
	if p.is_empty():
		return {icon = "⭐", text = "—", on = false, who = ""}
	var d := DRoles.of(p)
	var wait := Roles.wait_text(p, now)
	return {icon = d["icon"], text = wait if wait != "" else I18n.t(d["ability"]), on = on, who = p["name"]}


## The ability, on a tab over the moves panel.
static func d_ability(ci: CanvasItem, m: Dictionary, now: float) -> void:
	if m["state"] != "active":
		return
	var w := 78.0
	var x := CW - 209.0
	var y := CH - 59.0 - 21
	var hid := Stealth.on(m)
	var heard := now < Sortie.f(m, "_loudUntil", -1.0)
	var sc := Color("#9ad0ff") if hid else HudKit.DIM if heard else HudKit.TXT
	HudKit.plate(ci, Rect2(x, y, w, 19), sc if hid else HudKit.EDGE, 1.0, Color.TRANSPARENT, HudKit.FACE, 4)
	HudKit.key(ci, x + 6, y + 13, "X")
	HudKit.icon(ci, "eye", x + 22, y + 3, 13, 1.0 if hid else 0.5)
	HudKit.squeezed(ci, x + 38, y + 13, I18n.t("SNEAK"), 9, w - 43, sc, hid)
	x += w + 2
	w = 124.0
	var a := ability(m, now)
	if a["who"] == "":
		return
	HudKit.plate(ci, Rect2(x, y, w, 19), HudKit.OK if a["on"] else HudKit.EDGE, 1.0, Color.TRANSPARENT, HudKit.FACE, 4)
	x += maxf(0.0, HudKit.key(ci, x + 6, y + 13, "V") - 12.0)
	w -= x - (CW - 209.0 + 80.0)
	HudKit.icon(ci, Icons.split(a["icon"])[0], x + 22, y + 3, 13, 1.0 if a["on"] else 0.5)
	HudKit.squeezed(ci, x + 38, y + 13, a["text"], 9, w - 43, HudKit.OK if a["on"] else HudKit.DIM, a["on"])


## Keeps the dark shapes in front of the street behind the key hints.
const KEYS_BACK := Color(0.02, 0.028, 0.02, 0.88)


## The second row of key hints, above the walking keys.
static func d_move_keys(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, CH - 38, 428, 18), KEYS_BACK)
	HudKit.hints(ci, 10, CH - 25, I18n.t("SHIFT ROLL · G GRENADE · F MELEE · R RELOAD · Q GUN/MELEE · V ABILITY"), 8, 412)


# ── Checkpoint banner (render/checkpoint.js) ───────────────────────

static func d_checkpoint_banner(ci: CanvasItem, m: Dictionary, k: float = 1.0) -> void:
	var cb: Variant = m.get("_checkpointBanner")
	if not (cb is Dictionary):
		return
	if cb.get("at") == null:
		cb["at"] = m.get("simNow", 0.0)
	var age := float(m.get("simNow", 0.0)) - float(cb["at"])
	if age >= CHECKPOINT_DUR:
		m["_checkpointBanner"] = null
		return
	var a := clampf(minf(age / 150.0, (CHECKPOINT_DUR - age) / 500.0), 0.0, 1.0)
	var title := " ".join(PackedStringArray(Array(I18n.t("CHECKPOINT").split(""))))
	var sub := I18n.t(cb["act"]).to_upper() + ((" · " + I18n.t("retry {n}", {n = int(cb["retry"])})) if int(cb.get("retry", 0)) > 0 else "")
	var fs := int(14 * k)
	var small := HudKit.fit(sub, int(11 * k), CW - 60.0)
	var w := maxf(260.0, maxf(HudKit.width(sub, small), HudKit.width(title, fs, true)) + 60)
	var col := Color("#ffd466")
	HudKit.plate(ci, Rect2((CW - w) / 2, 62, w, 46 * k), Color(col, 0.8), a, col, Color(0.05, 0.045, 0.02, 0.94), 8)
	HudKit.text(ci, CW / 2, 62 + 19 * k, title, fs, Color(col, a), true, 0)
	HudKit.text(ci, CW / 2, 62 + 36 * k, sub, small, Color(HudKit.TXT, a), false, 0)


# ── Grade box (render/report.js) ───────────────────────────────────

static func d_report_grade(ci: CanvasItem, rep: Dictionary, cx: float, y: float, age: float = 1e6, alpha: float = 1.0) -> void:
	var rows := SortieReport.report_rows(rep)
	var half := ceili(rows.size() / 2.0)
	var w := 540.0
	var h := maxf(92.0, 16.0 + half * 15)
	var x := cx - w / 2
	HudKit.plate(ci, Rect2(x, y, w, h), HudKit.EDGE, alpha, Color.TRANSPARENT, Color(0.012, 0.02, 0.012, 0.9), 6)
	var col := Color(str(Report.GRADE_COL.get(rep["grade"], "#b8ccaa")))
	HudKit.text(ci, x + 50, y + 14, I18n.t("GRADE"), 8, Color(HudKit.DIM, alpha), true, 0)
	HudKit.grade(ci, rep["grade"], Vector2(x + 50, y + h / 2 + 7), 42, col, age, alpha)
	ci.draw_rect(Rect2(x + 98, y + 8, 1, h - 16), Color(HudKit.EDGE, alpha))
	for i in rows.size():
		var col_x := x + 110 + (0.0 if i < half else 216.0)
		var ry := y + 20 + (i % half) * 15
		HudKit.text(ci, col_x, ry, str(rows[i][0]), 9, Color(HudKit.DIM, alpha))
		HudKit.text(ci, col_x + 202, ry, str(rows[i][1]), 11, Color(HudKit.TXT, alpha), true, 1)


# ── Pause panel (the mission branch of the frame loop) ─────────────

static func d_pause(ci: CanvasItem) -> void:
	Hud.d_paused(ci, I18n.t("⏸ SORTIE PAUSED"), Pad.help(["A/D or ←/→ move · Space / mouse hold: fire", "hold fire while moving back = backpedal shooting",
		"W/S: move in depth · C: jump · E: stairs, ladders, doors", "stand by ★ containers to search them",
		"Shift: dodge roll · G: grenade · F: melee", "R: reload · Q: swap gun / melee weapon · V: ability"], "sortie"), CH / 2 - 94, 188)
