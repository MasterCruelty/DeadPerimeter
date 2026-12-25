class_name Medals
## Checks the challenges of data/d_medals.gd at the end of a wave and of
## a sortie. Done ones are kept in the profile (Profile.medals); the ones
## won since the last morning are in gs.run.medalNews, for the command
## center and the report.


static func have(id: String) -> bool:
	return Profile.medals().has(id)


static func give(gs: Dictionary, id: String) -> bool:
	if have(id):
		return false
	var before := Profile.unlocked()
	Profile.medals()[id] = 1
	RunModes.of(gs)["medalNews"] = news(gs) + [id]
	# A medal can open a starting bonus: RunModes.note tells of it.
	var r := RunModes.of(gs)
	for b: String in Profile.unlocked():
		if not before.has(b):
			r["opened"] = (r.get("opened", []) as Array) + [b]
	return true


static func news(gs: Dictionary) -> Array:
	var n: Variant = RunModes.of(gs).get("medalNews")
	return n if n is Array else []


static func wave(gs: Dictionary) -> void:
	var r: Dictionary = gs["lastWaveReport"]
	var t: Dictionary = gs["tally"] if gs.get("tally") is Dictionary else {}
	var n := int(gs["wave"])
	var men := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead" and not s.get("onExpedition", false))
	var c := func(k: String) -> int: return int(t.get(k, 0))
	var kills := int(r["kills"])
	var won := {
		stone = n >= 5 and int(r["wallDmg"]) == 0,
		nobody = n >= 10 and int(r["lost"]) == 0 and men.size() >= 5,
		signs = c.call("stuns") >= 3,
		field = c.call("traps") >= 6,
		blade = c.call("blade") >= 5,
		fast = n >= 8 and float(r["time"]) <= float(r["par"]) - 10000.0,
		dark = gs.get("waveMod") in ["night", "fog"] and r["grade"] == "S",
		rounds = n >= 6 and kills >= 10 and c.call("rounds") < kills * 3,
		brothers = Bonds.book(gs).values().any(func(k: Variant) -> bool: return int(k) >= Bonds.BROTHER),
		half = n == 15 and ["Alpha", "Bravo", "Charlie"].all(func(who: String) -> bool: return men.any(func(s: Dictionary) -> bool: return s["name"] == who)),
	}
	for id: String in won:
		if won[id]:
			give(gs, id)


static func sortie(m: Dictionary, gs: Dictionary, party: Array) -> void:
	if m["state"] != "won":
		return
	if int((m["stats"] as Dictionary).get("shots", 0) if m.get("stats") is Dictionary else 1) == 0:
		give(gs, "quiet")
	if party.size() >= 3 and party.all(func(s: Dictionary) -> bool: return s["state"] != "dead" and float(s["hp"]) > 0.0):
		give(gs, "home")
	var r := RunModes.of(gs)
	r["news"] = (r["news"] as Array) + (r.get("opened", []) as Array)
	r.erase("opened")
	Profile.save()
