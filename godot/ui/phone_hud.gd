class_name PhoneHud
extends Control
## What must be read during a siege or a sortie, on a phone held upright:
## there the picture is 390 px wide and its own HUD far too small, but
## half the screen under it is free. TouchPad places this panel between
## the picture and the buttons, and the screen then leaves out of the
## picture what stands here (hud_outside). Sizes are canvas units: 26 is
## a line of about 11 px on such a phone. The radio has the lowest part.

## Least height the panel is shown at, most it makes use of.
const LEAST := 600.0
const MOST := 660.0
const RADIO_H := 158.0
const PAD := 16.0
const PERIOD := 0.05

var screen: Control
var _t: float = 0.0


func _init() -> void:
	name = "PhoneHud"
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = PERIOD
		queue_redraw()


func _draw() -> void:
	if screen == null or not is_instance_valid(screen):
		return
	var body := Rect2(Vector2.ZERO, Vector2(size.x, size.y - RADIO_H - 8.0))
	HudKit.plate(self, body, HudKit.EDGE, 1.0, HudKit.OK, HudKit.FACE, 10)
	var radio := Rect2(0, body.end.y + 8.0, size.x, RADIO_H)
	if screen is SiegeScreen:
		var s := screen as SiegeScreen
		_siege(s.gs, body.grow(-PAD))
		_radio(s.gs, radio)
	elif screen is SortieScreen:
		var s := screen as SortieScreen
		_sortie(s.m, s.now_ms(), body.grow(-PAD))
		_radio(s.m, radio)


# ── Siege ──────────────────────────────────────────────────────────

## An icon and a number.
func _count(icon: String, x: float, y: float, v: int, col: Color) -> void:
	HudKit.icon(self, icon, x, y, 40)
	HudKit.text(self, x + 50, y + 32, "%d" % v, 34, col, true)


func _siege(gs: Dictionary, r: Rect2) -> void:
	var x := r.position.x
	var w := r.size.x
	# The rows share the height there is.
	var gap := clampf((r.size.y - 262.0) / 3.0, 6.0, 34.0)
	var y := r.position.y
	var left := Hud.wave_remaining(gs)
	var done: bool = gs.get("waveComplete", false)
	HudKit.squeezed(self, x, y + 30, Hud.night_text(gs), 34, w * 0.54, Color("#b4ec80"), true)
	var lt := Hud.left_text(gs)
	var ls := HudKit.fit(lt, 28, w * 0.43, true, 18)
	HudKit.text(self, r.end.x, y + 29, lt, ls, HudKit.OK if done else HudKit.TXT, true, 1)
	HudKit.bar(self, Rect2(x, y + 44, w, 14), 1.0 - float(left) / maxi(1, int(gs.get("waveTotal", 1))), Color("#e06a58") if gs.get("isHumanWave", false) else Color("#b8b25a"), 10)
	y += 58 + gap
	var wp := float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))
	var wcol := HudKit.level_col(wp)
	HudKit.icon(self, "wall", x, y, 40)
	HudKit.squeezed(self, x + 50, y + 31, I18n.t("WALL"), 30, 110, HudKit.TXT, true)
	HudKit.bar(self, Rect2(x + 170, y + 7, w - 370, 28), wp, wcol, 8)
	if wp <= 0.3 and int(floor(Time.get_ticks_msec() / 300.0)) % 2 == 0:
		draw_rect(Rect2(x + 165, y + 2, w - 360, 38), HudKit.BAD, false, 3.0)
	HudKit.text(self, r.end.x, y + 32, "%d/%d" % [maxi(0, roundi(float(gs["baseHp"]))), roundi(float(gs["baseMaxHp"]))], 34, wcol, true, 1)
	y += 42 + gap
	var res: Dictionary = gs["resources"]
	var ammo := int(res.get("ammo", 0))
	var sn := int(res.get("sniperAmmo", 0))
	var items := [["gun", ammo, HudKit.BAD if ammo < 30 else HudKit.WARN if ammo < 60 else HudKit.TXT], ["target", sn, HudKit.BAD if sn == 0 else HudKit.TXT]]
	if (gs["turrets"] as Array).size() > 0:
		var belt := int(res.get("turretAmmo", 0))
		items.append(["belt", belt, HudKit.BAD if belt == 0 else HudKit.TXT])
	items.append_array([["skull", int(gs["kills"]), HudKit.TXT], ["star", int(gs["score"]), HudKit.TXT]])
	for i in items.size():
		_count(items[i][0], x + i * w / items.size(), y, items[i][1], items[i][2])
	y += 42 + gap
	var boss: Variant = gs.get("boss")
	if boss is Dictionary and boss["state"] != "dead":
		HudKit.icon(self, "skull", x, y, 40)
		HudKit.squeezed(self, x + 50, y + 31, I18n.t(boss["bossName"]), 30, 230, Color("#ff8a70"), true)
		HudKit.bar(self, Rect2(x + 300, y + 7, w - 300, 28), float(boss["hp"]) / float(boss["maxHp"]), Color("#e8482e"), 10)
	else:
		var sel := Hud.selected_text(gs)
		HudKit.squeezed(self, x, y + 31, sel[0], 28, w, HudKit.OK if sel[1] else HudKit.TXT, sel[1])


# ── Sortie ─────────────────────────────────────────────────────────

func _sortie(m: Dictionary, now: float, r: Rect2) -> void:
	var x := r.position.x
	var w := r.size.x
	var y := r.position.y
	var dest: Dictionary = m["dest"]
	# Where, and what to do there.
	var icon := Icons.id_of(str(dest["icon"])) if dest.get("icon") else ""
	if icon != "":
		HudKit.icon(self, icon, x, y - 2, 40)
	var risk: String = dest.get("risk", "")
	var rk := I18n.t(risk)
	var rw := HudKit.width(rk, 28, true)
	var ix := 50.0 if icon != "" else 0.0
	HudKit.squeezed(self, x + ix, y + 29, I18n.t(str(dest.get("name", ""))).to_upper(), 32, w - ix - rw - 20, Color("#b4ec80"), true)
	HudKit.text(self, r.end.x, y + 29, rk, 28, HudKit.BAD if risk == "HIGH" else HudKit.WARN if risk == "MED" else HudKit.OK, true, 1)
	y += 50
	# The road, with everyone on it.
	MissionHud.route_at(self, m, now, Rect2(x + 4, y + 10, w - 44, 20), 2.5)
	y += 80
	# The man in front.
	var s: Dictionary = m["soldier"]
	var pct := maxf(0.0, float(s["hp"]) / Sortie.f(s, "maxHp", 100.0))
	var hc := HudKit.level_col(pct)
	HudKit.face(self, {soldier = s}, x, y, 92, hc.lerp(HudKit.EDGE, 0.4))
	var fx := x + 106
	HudKit.squeezed(self, fx, y + 28, str(s["name"]).to_upper(), 28, 180, HudKit.TXT, true)
	HudKit.bar(self, Rect2(fx + 194, y + 5, r.end.x - fx - 194 - 80, 26), pct, hc, 4)
	HudKit.text(self, r.end.x, y + 31, str(maxi(0, roundi(float(s["hp"])))), 34, hc, true, 1)
	var mxs := Ent.max_stam(s)
	var st := clampf((float(s["stam"]) if s.get("stam") != null else mxs) / mxs, 0.0, 1.0)
	HudKit.bar(self, Rect2(fx + 194, y + 38, r.end.x - fx - 194 - 80, 8), st, Color("#ffb850") if Ent.winded(s) and int(floor(now / 200.0)) % 2 == 1 else Color("#6ab8f0"))
	var at := MissionHud.ammo_text(s)
	HudKit.squeezed(self, fx, y + 86, at[0], 34, 300, at[1], true)
	var ml := int(s.get("magsLeft", 0))
	var mx := fx + 320
	HudKit.text(self, mx, y + 84, I18n.t("MAGS"), 26, HudKit.TXT)
	mx += HudKit.width(I18n.t("MAGS"), 26) + 12
	if ml == 0:
		HudKit.text(self, mx, y + 86, "0", 34, HudKit.BAD, true)
	for i in mini(6, ml):
		draw_rect(Rect2(mx + i * 18, y + 60, 12, 28), Color("#d8b860"))
		draw_rect(Rect2(mx + i * 18, y + 60, 12, 6), Color("#fff0b0"))
	var n := Moves.nades_of(m)
	var gx := r.end.x - Moves.NADE_MAX * 18.0
	HudKit.icon(self, "bomb", gx - 44, y + 56, 36, 1.0 if n > 0 else 0.4)
	for i in Moves.NADE_MAX:
		draw_rect(Rect2(gx + i * 18, y + 60, 12, 28), Color("#ffdc6a") if i < n else Color(1, 1, 1, 0.14))
	y += 104
	# What is asked, line by line; then the others and the haul.
	var rows := Objectives.mission_objectives(m, now)
	var foot := r.end.y - 38
	var cd: Variant = DMissionExtras.MISSION_CONDS.get(m["cond"]) if m.get("cond") != null else null
	var tag := "%s %s" % [cd["icon"], I18n.t(cd["name"])] if cd != null else ""
	if int(m.get("keys", 0)) > 0:
		tag += ("  " if tag != "" else "") + "✂ ×%d" % int(m["keys"])
	var tw := HudKit.width(tag, 26, true) + 14 if tag != "" else 0.0
	HudKit.squeezed(self, x, y + 26, MissionHud.goal_text(m).trim_prefix("· "), 26, w - tw, HudKit.TXT)
	if tag != "":
		HudKit.text(self, r.end.x, y + 26, tag, 26, Style.ink(Color(cd["color"])) if cd != null else HudKit.WARN, true, 1)
	y += 36
	if Heat.on(m) and y + 36 <= foot:
		MissionHud.d_heat(self, Rect2(x, y, w, 36), m, now)
		y += 44
	for o: Dictionary in rows:
		if y + 34 > foot:
			break
		var line := MissionHud.objective_line(o)
		var cw := HudKit.width(line[1], 26, true) + 14 if line[1] != "" else 0.0
		HudKit.squeezed(self, x, y + 26, line[0], 26, w - cw, line[2], true)
		if line[1] != "":
			HudKit.text(self, r.end.x, y + 26, line[1], 26, HudKit.WARN, true, 1)
		y += 36
	var party := []
	for f: Dictionary in m.get("followers", []):
		if float(f["hp"]) > 0 and f["state"] != "dead":
			party.append(f)
	var loot := " ".join(MissionHud.loot_list(m))
	var pw := minf(260.0, w / maxf(1.0, party.size()))
	for i in party.size():
		var f: Dictionary = party[i]
		var px := x + i * pw
		var fp := maxf(0.0, float(f["hp"]) / Sortie.f(f, "maxHp", 100.0))
		var dry: bool = int(f["ammo"]) <= 0 and int(f.get("magsLeft", 0)) <= 0
		var rounds := "🔪" if dry else "%d+%dm" % [int(f["ammo"]), int(f.get("magsLeft", 0))]
		var nw := HudKit.width(rounds, 26, true)
		HudKit.squeezed(self, px, foot + 24, str(f["name"]), 26, pw - nw - 34, HudKit.TXT, true)
		HudKit.text(self, px + pw - 20, foot + 24, rounds, 26, HudKit.BAD if dry else HudKit.TXT, true, 1)
		HudKit.bar(self, Rect2(px, foot + 31, pw - 20, 8), fp, HudKit.level_col(fp))
	if loot != "":
		var lx := x + party.size() * pw + 8
		if r.end.x - lx > 120:
			HudKit.squeezed(self, lx, foot + 28, loot, 28, r.end.x - lx, MissionHud.CIV, true)
		elif y + 34 <= foot:
			HudKit.squeezed(self, x, y + 26, loot, 26, w, MissionHud.CIV, true)


# ── Radio ──────────────────────────────────────────────────────────

func _radio(state: Dictionary, r: Rect2) -> void:
	var rm: Variant = state.get("radioMsg")
	var live := Hud.radio_line(rm)
	if live.is_empty():
		return
	var a: float = live["alpha"]
	var col: Color = live["col"]
	HudKit.plate(self, r, Color(col, 0.45), a, col, HudKit.FACE, 10)
	Portrait.d_portrait(self, rm.get("who"), r.position.x + 14, r.position.y + 14, 128, live["age"], a)
	var x := r.position.x + 158
	var w := r.end.x - x - 14
	HudKit.text(self, x, r.position.y + 32, str(live["name"]).to_upper(), 24, Color(col, a), true)
	var size_ := 28
	var lines := Hud._wrap(live["text"], w, size_)
	while lines.size() > 3 and size_ > 20:
		size_ -= 1
		lines = Hud._wrap(live["text"], w, size_)
	var left: int = live["shown"]
	for i in mini(3, lines.size()):
		if left <= 0:
			break
		HudKit.text(self, x, r.position.y + 68 + i * 34, lines[i].left(left), size_, Color(live["tint"], a), true)
		left -= lines[i].length() + 1
