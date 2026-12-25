class_name DayEvents
## The choices between two waves (data/d_events.gd).
##
##   gs.dayEvent    {id, who, seed, done?}: today's; `done` once chosen,
##                  {text, gain, new}
##   gs.eventLater  [{day, id, choice, who, seed}]: outcomes to come
##   gs.dayNews     [{icon, text, gain, new}]: what came of them today
##   gs.eventsPast  ids, the last ones
##
## They draw from generators of their own: the course of the game does
## not change for who never sees one.


static func _gen(gs: Dictionary, salt: int) -> Rng.Mulberry:
	return Rng.Mulberry.new(int(gs["day"]) * 7919 + int(gs.get("score", 0)) * 31 + int(gs.get("kills", 0)) + salt * 104729)


static func _men(gs: Dictionary) -> Array:
	return (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")


## The morning after a wave: what was left hanging, then maybe something new.
static func morning(gs: Dictionary) -> void:
	gs["dayEvent"] = null
	var news := []
	var wait := []
	for l: Dictionary in gs.get("eventLater", []) if gs.get("eventLater") is Array else []:
		if int(l["day"]) > int(gs["day"]):
			wait.append(l)
			continue
		var c: Dictionary = DEvents.EVENTS[l["id"]]["choices"][int(l["choice"])]
		var res := _happen(gs, c["later"]["out"], str(l["who"]), Rng.Mulberry.new(int(l["seed"])))
		res["icon"] = DEvents.EVENTS[l["id"]]["icon"]
		news.append(res)
	gs["eventLater"] = wait
	gs["dayNews"] = news
	var g := _gen(gs, 1)
	if int(gs["wave"]) < DEvents.FIRST_WAVE or g.next() >= DEvents.CHANCE:
		return
	var past: Array = gs["eventsPast"] if gs.get("eventsPast") is Array else []
	var pool := DEvents.EVENTS.keys().map(func(k: Variant) -> String: return str(k)).filter(func(id: String) -> bool: return not past.has(id) and _fits(gs, DEvents.EVENTS[id]))
	if pool.is_empty():
		return
	set_event(gs, pool[int(g.next() * pool.size())], int(g.next() * 1e9))


static func _fits(gs: Dictionary, e: Dictionary) -> bool:
	if int(gs["wave"]) < int(e["from"]) or _men(gs).is_empty():
		return false
	match e.get("needs", ""):
		"food": return int(gs["resources"].get("food", 0)) >= 16
		"turret": return not (gs["turrets"] as Array).is_empty()
	return true


static func set_event(gs: Dictionary, id: String, seed: int) -> void:
	var g := Rng.Mulberry.new(seed)
	var men := _men(gs).filter(func(s: Dictionary) -> bool: return not s.get("civilian", false))
	if men.is_empty():
		men = _men(gs)
	gs["dayEvent"] = {id = id, who = men[int(g.next() * men.size())]["name"], seed = seed}
	var past: Array = gs["eventsPast"] if gs.get("eventsPast") is Array else []
	past.append(id)
	gs["eventsPast"] = past.slice(maxi(0, past.size() - DEvents.REMEMBER))


## Today's event with its data, {} when there is none.
static func today(gs: Dictionary) -> Dictionary:
	var e: Variant = gs.get("dayEvent")
	return DEvents.EVENTS.get(e["id"], {}) if e is Dictionary else {}


static func has_room(gs: Dictionary) -> bool:
	return _men(gs).size() < int(DDifficulty.BALANCE["maxActiveSoldiers"]) or (gs.get("reserve", []) as Array).size() < int(DDifficulty.BALANCE["maxReserveSoldiers"])


## "" when choice `i` can be made, else why not ("room", "cost").
static func shut(gs: Dictionary, i: int) -> String:
	var c: Dictionary = today(gs)["choices"][i]
	if c.get("room", false) and not has_room(gs):
		return "room"
	return "" if Command.can_pay(gs, c.get("cost", {})) else "cost"


static func choose(gs: Dictionary, i: int) -> bool:
	var e := today(gs)
	if gs.get("phase") != "management" or e.is_empty() or gs["dayEvent"].has("done") or i < 0 or i >= (e["choices"] as Array).size() or shut(gs, i) != "":
		return false
	var c: Dictionary = e["choices"][i]
	var r: Dictionary = gs["resources"]
	for k: String in c.get("cost", {}):
		r[k] = int(r[k]) - int(c["cost"][k])
	var ev: Dictionary = gs["dayEvent"]
	var g := Rng.Mulberry.new(int(ev["seed"]) + 77 + i)
	ev["done"] = _happen(gs, c["out"], ev["who"], g)
	if c.has("later"):
		if not (gs.get("eventLater") is Array):
			gs["eventLater"] = []
		gs["eventLater"].append({day = int(gs["day"]) + int(c["later"]["days"]), id = ev["id"], choice = i, who = ev["who"], seed = int(g.next() * 1e9)})
	return true


## Draws an outcome and carries it out: {text, who, gain, new, hurt}.
static func _happen(gs: Dictionary, outs: Array, who: String, g: Rng.Mulberry) -> Dictionary:
	var roll := g.next()
	var o: Dictionary = outs[-1]
	for c: Dictionary in outs:
		roll -= float(c["p"])
		if roll < 0.0:
			o = c
			break
	var out := {text = o["text"], who = who, gain = {}, new = "", hurt = []}
	var r: Dictionary = gs["resources"]
	for k: String in o.get("res", {}):
		var was := int(r.get(k, 0))
		r[k] = clampi(was + int(o["res"][k]), 0, 99 if k == "sniperAmmo" else 999)
		if int(r[k]) != was:
			out["gain"][k] = int(r[k]) - was
	for d: Array in o.get("do", []):
		match d[0]:
			"recruit":
				var n: Variant = MissionFinish._push_recruit(gs, d[1])
				if n == null:
					out["text"] = "There is no bed left at the fort: he moves on."
				else:
					out["new"] = n["name"]
			"hurt":
				var men := _men(gs)
				for i in mini(int(d[1]), men.size()):
					var s: Dictionary = men.pop_at(int(g.next() * men.size()))
					_hurt(s, float(d[2]), out)
			"who":
				for s: Dictionary in _men(gs):
					if s["name"] == who:
						_hurt(s, float(d[1]), out)
			"heal":
				for s: Dictionary in _men(gs):
					s["hp"] = minf(float(s["maxHp"]), float(s["hp"]) + float(d[1]))
			"wall":
				var was := float(gs["baseHp"])
				gs["baseHp"] = clampf(was + float(d[1]), 20.0, float(gs["baseMaxHp"]))
				if absf(float(gs["baseHp"]) - was) >= 1.0:
					out["gain"]["wall"] = roundi(float(gs["baseHp"]) - was)
			"xp":
				for s: Dictionary in _men(gs):
					DProgression.add_xp(s, int(d[1]))
			"gun":
				Ent.stash_gear(gs, {kind = "gun", w = d[1]})
	return out


## An event leaves marks, never bodies.
static func _hurt(s: Dictionary, hp: float, out: Dictionary) -> void:
	if hp <= 0.0:
		return
	s["hp"] = maxf(minf(10.0, float(s["hp"])), float(s["hp"]) - hp)
	out["hurt"].append(s["name"])


## The text of an outcome in the player's language.
static func say(o: Dictionary) -> String:
	return I18n.t(o["text"], {"who": o.get("who", ""), "new": o.get("new", "")})
