class_name Roles
## The abilities of the roles (data/d_roles.gd), in a siege and on a
## sortie. `at` is the clock of the place (gs.simNow, or the sortie's).
## On the soldier: `abilAt` ready again at, `abilUses` spent on this
## sortie, `suppressUntil`. On an enemy: `markUntil`, `slowUntil`.

static func left(s: Dictionary, at: float) -> float:
	return maxf(0.0, float(s.get("abilAt", 0.0)) - at)


static func can(s: Dictionary, at: float) -> bool:
	return DRoles.ROLES.has(s.get("role", "")) and s["state"] != "dead" and float(s["hp"]) > 0 and left(s, at) <= 0.0


static func marked(e: Dictionary, at: float) -> bool:
	return float(e.get("markUntil", 0.0)) > at


static func slowed(e: Dictionary, at: float) -> bool:
	return float(e.get("slowUntil", 0.0)) > at


static func pace(e: Dictionary, at: float) -> float:
	return DRoles.SLOW if slowed(e, at) else 1.0


static func suppressing(s: Dictionary, at: float) -> bool:
	return float(s.get("suppressUntil", 0.0)) > at


static func rate_mul(s: Dictionary, at: float) -> float:
	return DRoles.SUPPRESS_RATE if suppressing(s, at) else 1.0


static func reload_mul(s: Dictionary) -> float:
	return DRoles.GUNNER_RL if DRoles.is_a(s, "gunner") else 1.0


static func range_bonus(s: Dictionary) -> float:
	return DRoles.SCOUT_RANGE if DRoles.is_a(s, "scout") else 0.0


## A round of `shooter` lands on `e`: what it does more, and what it
## leaves behind.
static func on_hit(shooter: Variant, e: Dictionary, at: float) -> float:
	if shooter is Dictionary and suppressing(shooter, at):
		e["slowUntil"] = at + DRoles.SLOW_MS
	return DRoles.MARK_MUL if marked(e, at) else 1.0


static func reset(gs: Dictionary) -> void:
	for s: Dictionary in gs["soldiers"]:
		for k: String in ["abilAt", "suppressUntil"]:
			s.erase(k)


## Someone with this role is alive in the squad.
static func has(gs: Dictionary, role: String) -> bool:
	for s: Dictionary in gs["soldiers"]:
		if s["state"] != "dead" and not s.get("onExpedition", false) and DRoles.is_a(s, role):
			return true
	return false


## Seconds until the ability is back, or "" when it is ready.
static func wait_text(s: Dictionary, at: float) -> String:
	var l := left(s, at)
	return "%ds" % ceili(l / 1000.0) if l > 0.0 else ""


static func _spend(s: Dictionary, at: float) -> void:
	s["abilAt"] = at + float(DRoles.of(s)["cd"])


# ── Siege ──────────────────────────────────────────────────────────

static func _y(s: Dictionary) -> float:
	return float(World.GY - 200) if s.get("onRoof", false) else World.lane_y(s["lane"]) - 84.0


## Who the ability key is for: the selected soldier, or the first one
## whose ability would do something now.
static func siege_pick(gs: Dictionary) -> Dictionary:
	var at := float(gs.get("simNow", 0.0))
	for s: Dictionary in gs["soldiers"]:
		if s["id"] == gs.get("selectedSoldierId"):
			return s
	for s: Dictionary in gs["soldiers"]:
		if not s.get("onExpedition", false) and can(s, at) and useful(gs, s):
			return s
	return {}


static func _foes(gs: Dictionary) -> Array:
	return (gs["humans"] if gs.get("isHumanWave", false) else gs["zombies"]).filter(func(e: Dictionary) -> bool: return e["state"] != "dead" and float(e["x"]) > World.WX)


static func _hurt(gs: Dictionary, s: Dictionary) -> Array:
	return (gs["soldiers"] as Array).filter(func(o: Dictionary) -> bool:
		return o["state"] != "dead" and not o.get("onExpedition", false) and float(o["hp"]) < float(o["maxHp"]) and absf(float(o["x"]) - float(s["x"])) <= DRoles.HEAL_REACH)


## Would it do anything now?
static func useful(gs: Dictionary, s: Dictionary) -> bool:
	var r: Dictionary = gs["resources"]
	match s.get("role", ""):
		"medic":
			return int(r.get("medicine", 0)) >= 1 and _hurt(gs, s).any(func(o: Dictionary) -> bool: return float(o["hp"]) <= float(o["maxHp"]) - 8.0)
		"engineer":
			return int(r.get("materials", 0)) >= DRoles.FIX_COST and (_holes_near(gs, s) or _wall_near(gs, s) or not _broken(gs, s).is_empty())
		"gunner":
			return int(s["ammo"]) > 0 and not _foes(gs).is_empty()
		"scout":
			return not _foes(gs).is_empty()
	return false


static func _wall_near(gs: Dictionary, s: Dictionary) -> bool:
	return float(gs["baseHp"]) < float(gs["baseMaxHp"]) and absf(float(s["x"]) - World.WX) <= DRoles.FIX_REACH


static func _holes_near(gs: Dictionary, s: Dictionary) -> bool:
	return not Threats.list(gs).is_empty() and absf(float(s["x"]) - World.WX) <= DRoles.FIX_REACH


static func _broken(gs: Dictionary, s: Dictionary) -> Array:
	return (gs["barricades"] as Array).filter(func(b: Dictionary) -> bool:
		return float(b["hp"]) < float(b["maxHp"]) and absf(float(b["x"]) - float(s["x"])) <= DRoles.FIX_REACH)


## Uses the ability of `s`; false (and nothing spent) when it is not
## ready or there is nothing to do with it.
static func use(gs: Dictionary, s: Dictionary) -> bool:
	var at := float(gs.get("simNow", 0.0))
	if gs.get("phase") != "siege" or gs.get("waveComplete", false) or s.is_empty() or not can(s, at) or not useful(gs, s):
		return false
	var r: Dictionary = gs["resources"]
	var fx: Array = gs["effects"]
	match s["role"]:
		"medic":
			r["medicine"] = int(r["medicine"]) - 1
			for o: Dictionary in _hurt(gs, s):
				var h := minf(DRoles.HEAL, float(o["maxHp"]) - float(o["hp"]))
				o["hp"] = float(o["hp"]) + h
				Siege._txt(gs, float(o["x"]), _y(o) + 10.0, "+%d" % roundi(h), "#88ee99", at, 1100.0)
			Siege._sound(gs, {t = "pickup"})
		"engineer":
			r["materials"] = int(r["materials"]) - DRoles.FIX_COST
			if _holes_near(gs, s):
				for h: Dictionary in Threats.list(gs).duplicate():
					Threats.close(gs, h, at)
			if _wall_near(gs, s):
				var w := minf(DRoles.FIX_WALL, float(gs["baseMaxHp"]) - float(gs["baseHp"]))
				gs["baseHp"] = float(gs["baseHp"]) + w
				Siege._txt(gs, World.WX / 2.0, World.GY - 120.0, "+%d" % roundi(w), "#88ee99", at, 1100.0)
			for b: Dictionary in _broken(gs, s):
				b["hp"] = minf(float(b["maxHp"]), float(b["hp"]) + DRoles.FIX_BARRICADE)
				Siege._txt(gs, float(b["x"]), World.GY - 60.0, "+🔧", "#88ee99", at, 1100.0)
			Siege._sound(gs, {t = "clink", m = "wood", x = s["x"]})
			Siege._sound(gs, {t = "clink", m = "metal", x = s["x"]})
		"gunner":
			s["suppressUntil"] = at + DRoles.SUPPRESS_MS
			Siege._sound(gs, {t = "shell"})
		"scout":
			var foes := _foes(gs)
			foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var ka := Siege._worth(a)
				var kb := Siege._worth(b)
				return ka > kb or (ka == kb and float(a["x"]) < float(b["x"])))
			for e: Dictionary in foes.slice(0, DRoles.MARK_COUNT):
				e["markUntil"] = at + DRoles.MARK_MS
			Siege._sound(gs, {t = "pickup"})
	_spend(s, at)
	fx.append({type = "ring", x = s["x"], y = (float(World.GY - 150) if s.get("onRoof", false) else World.lane_y(s["lane"])), r = DRoles.HEAL_REACH if s["role"] == "medic" else 70.0, col = DRoles.of(s)["color"], at = at, dur = 700.0})
	Siege._txt(gs, float(s["x"]), _y(s) - 10.0, I18n.t(DRoles.of(s)["ability"]), DRoles.of(s)["color"], at, 1300.0)
	return true


# ── Sortie ─────────────────────────────────────────────────────────

static func uses_left(s: Dictionary) -> int:
	return int(DRoles.of(s).get("uses", 0)) - int(s.get("abilUses", 0))


## The party member the ability key goes to: whoever leads first, then
## the others, among those who can do something now.
static func sortie_pick(m: Dictionary, now: float) -> Dictionary:
	for p: Dictionary in Mission.alive_party(m):
		if can(p, now) and uses_left(p) > 0 and sortie_useful(m, p):
			return p
	return {}


static func _near(p: Dictionary, x: float, reach: float) -> bool:
	return absf(x - float(p["x"])) <= reach


static func _m_foes(m: Dictionary, p: Dictionary, awake: bool) -> Array:
	var out := []
	for l: String in ["zombies", "humans"]:
		for e: Dictionary in m.get(l, []):
			if e["state"] == "dead" or (l == "humans" and not e.get("hostile", false)) or (awake and not e.get("activated", false)):
				continue
			if _near(p, float(e["x"]), 700.0):
				out.append(e)
	return out


static func _jobs(m: Dictionary, p: Dictionary) -> Array:
	var out := []
	for sg: Dictionary in m["segs"] if m.get("segs") is Array and m.get("room") == null else []:
		if sg["locked"] and _near(p, float(sg["x0"]), 150.0):
			out.append(["seg", sg])
	for h: Dictionary in m.get("hazards", []):
		if h["type"] == "mine" and not h["triggered"] and _near(p, float(h["x"]), 260.0):
			out.append(["mine", h])
	var sd: Variant = m.get("side")
	if sd is Dictionary and sd["type"] == "cache" and sd["state"] == "active" and _near(p, float(sd["x"]), 90.0):
		out.append(["cache", sd])
	return out


static func sortie_useful(m: Dictionary, p: Dictionary) -> bool:
	match p.get("role", ""):
		"medic":
			return Mission.alive_party(m).any(func(o: Dictionary) -> bool: return float(o["hp"]) <= float(o["maxHp"]) - 8.0 and _near(p, float(o["x"]), DRoles.HEAL_REACH))
		"engineer":
			return not _jobs(m, p).is_empty()
		"gunner":
			return int(p["ammo"]) > 0 and not _m_foes(m, p, true).is_empty()
		"scout":
			return not _m_foes(m, p, false).is_empty()
	return false


static func use_on_sortie(m: Dictionary, p: Dictionary, now: float) -> bool:
	if m["state"] != "active" or p.is_empty() or not can(p, now) or uses_left(p) <= 0 or not sortie_useful(m, p):
		return false
	var y := func(o: Dictionary) -> float: return Depth.MGY - 74.0 + Depth.dep(o) + Depth.sy(o)
	match p["role"]:
		"medic":
			for o: Dictionary in Mission.alive_party(m):
				var h := minf(DRoles.HEAL, float(o["maxHp"]) - float(o["hp"]))
				if h > 0 and _near(p, float(o["x"]), DRoles.HEAL_REACH):
					o["hp"] = float(o["hp"]) + h
					Mission._txt(m, o["x"], y.call(o), "+%d" % roundi(h), "#88ee99", now, 1100)
			Mission._sound(m, {t = "pickup"})
		"engineer":
			for j: Array in _jobs(m, p):
				var o: Dictionary = j[1]
				match j[0]:
					"seg":
						o["force"] = 1.0
						o["locked"] = false
						Mission._sound(m, {t = "thud", x = o["x0"]})
						Mission._txt(m, o["x0"], Depth.MGY - 100.0, I18n.t("BARRICADE DOWN"), "#ffcc44", now, 1800)
					"mine":
						o["triggered"] = true
						o["triggeredAt"] = -1e9
						Mission._txt(m, o["x"], Depth.MGY - 30.0 + Depth.dep(o), I18n.t("DISARMED"), "#88ee99", now, 1500)
					"cache":
						o["progress"] = 1e9
			Mission._sound(m, {t = "clink", m = "metal", x = p["x"]})
		"gunner":
			p["suppressUntil"] = now + DRoles.SUPPRESS_MS
		"scout":
			var foes := _m_foes(m, p, false)
			foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["hp"]) > float(b["hp"]))
			for e: Dictionary in foes.slice(0, DRoles.MARK_COUNT):
				e["markUntil"] = now + DRoles.MARK_MS
			Mission._sound(m, {t = "pickup"})
	_spend(p, now)
	p["abilUses"] = int(p.get("abilUses", 0)) + 1
	Mission._fx(m, {type = "ring", x = p["x"], y = Depth.MGY + Depth.dep(p) + Depth.sy(p), r = DRoles.HEAL_REACH if p["role"] == "medic" else 70.0, col = DRoles.of(p)["color"], at = now, dur = 700.0})
	Mission._txt(m, p["x"], float(y.call(p)) - 16.0, I18n.t(DRoles.of(p)["ability"]), DRoles.of(p)["color"], now, 1300)
	return true
