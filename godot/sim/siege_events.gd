class_name SiegeEvents
## Mid-wave radio events (port of src/update/siegeEvents.js). At most one
## per wave, rolled at wave start and fired 12-30 s in:
##   survivor: a civilian sprints for the gate with runners on their
##             heels; if they make it they join the reserve.
##   supply:   Command drops a crate in the field; a soldier has to walk
##             out to it before it's lost.

const SURVIVOR_NAMES := ["Lena", "Marco", "Rosa", "Ivan", "Jun", "Sami", "Nora", "Teo", "Ada", "Omar"]
const CRATE_LIFE := 26000.0
const LOOT_ICON := {ammo = "🔫", medicine = "💊", materials = "🔧", turretAmmo = "🟠", sniperAmmo = "🎯"}


static func roll_siege_event(gs: Dictionary) -> Variant:
	var wave: int = gs["wave"]
	if wave < 3 or wave >= int(DDifficulty.BALANCE["maxWaves"]):
		return null
	var last_rich: int = gs.get("lastRichCrate", -9) if gs.get("lastRichCrate") != null else -9
	if float(gs["resources"].get("ammo", 0)) < 15 + wave * 2 and wave - last_rich >= 3 and Rng.rand() < 0.6:
		return {type = "supply", at = float(Rng.rng(9000, 20000)), state = "pending", rich = true}
	if Rng.rand() > 0.45:
		return null
	var type := "supply" if gs.get("isHumanWave", false) or Rng.rand() < 0.5 else "survivor"
	return {type = type, at = float(Rng.rng(12000, 30000)), state = "pending"}


static func _start(gs: Dictionary, ev: Dictionary, now: float) -> void:
	ev["state"] = "active"
	ev["startedAt"] = now
	ev["lane"] = Rng.pick(3)
	if ev["type"] == "survivor":
		ev["name"] = SURVIVOR_NAMES[Rng.pick(SURVIVOR_NAMES.size())]
		ev["x"] = float(World.WX + 820)
		ev["hp"] = 40.0
		ev["maxHp"] = 40.0
		if not gs.get("isHumanWave", false):
			for i in 2 + int(floor(int(gs["wave"]) / 8.0)):
				var z := Ent.mk_zombie("runner")
				z["lane"] = ev["lane"]
				z["x"] = float(ev["x"]) + 90 + i * 45
				gs["zombies"].append(z)
				gs["zombiesSpawned"] = int(gs["zombiesSpawned"]) + 1
		Radio.push_radio(gs, "deploy", {line = "Survivor running for the gate, lane {lane}! Cover them!", params = {lane = int(ev["lane"]) + 1}, urgent = true, cooldown = 0.0, from = "hale"})
	else:
		ev["x"] = float(World.WX + Rng.rng(320, 640))
		ev["dropY"] = -320.0
		ev["landed"] = false
		if ev.get("rich", false):
			gs["lastRichCrate"] = gs["wave"]
		Radio.push_radio(gs, "deploy", {line = "Command heard we are running dry. Ammo crate inbound!" if ev.get("rich", false) else "Command dropping a crate in the field. Go get it!", cooldown = 0.0, from = "command"})
		gs["soundQ"].append({t = "heliStart", intensity = 0.5})


# who: a SPEAKERS id or a soldier for the radio panel's portrait.
static func _finish(gs: Dictionary, ev: Dictionary, ok: bool, now: float, line: String, params: Dictionary, who: Variant) -> void:
	ev["state"] = "done" if ok else "failed"
	ev["endedAt"] = now
	var o := {line = line, params = params, cooldown = 0.0, urgent = not ok}
	if who is String:
		o["from"] = who
	elif who is Dictionary:
		o["speaker"] = who
	Radio.push_radio(gs, "kill" if ok else "hurt", o)


static func tick(gs: Dictionary, now: float, dt: float) -> void:
	var ev: Variant = gs.get("waveEvent")
	if not (ev is Dictionary) or ev["state"] == "done" or ev["state"] == "failed":
		return
	if ev["state"] == "pending":
		if float(gs["waveTime"]) >= float(ev["at"]) and not gs.get("waveComplete", false):
			_start(gs, ev, now)
		return
	if ev["type"] == "survivor":
		ev["x"] = float(ev["x"]) - 1.15 * (dt / 16.0)
		var biters := 0
		for z: Dictionary in gs["zombies"]:
			if z["state"] != "dead" and z["lane"] == ev["lane"] and absf(float(z["x"]) - float(ev["x"])) < 26:
				biters += 1
		if biters:
			ev["hp"] = float(ev["hp"]) - biters * 0.012 * dt
			ev["hurtAt"] = now
		if float(ev["hp"]) <= 0:
			_finish(gs, ev, false, now, "We lost {name}...", {name = ev["name"]}, "reyes")
			return
		if float(ev["x"]) <= World.WX + 30:
			if not (gs.get("reserve") is Array):
				gs["reserve"] = []
			if (gs["reserve"] as Array).size() < int(DDifficulty.BALANCE["maxReserveSoldiers"]):
				var name: String = ev["name"]
				gs["reserve"].append({name = name, weapon = "pistol", civilian = true, hp = float(maxi(20, roundi(float(ev["hp"]) * 1.5))), lookId = 7000 + name.length()})
			gs["score"] = int(gs["score"]) + 150
			gs["effects"].append({type = "txt", x = float(World.WX + 40), y = World.lane_y(ev["lane"]) - 70.0, v = I18n.t("+ {name} JOINS THE RESERVE", {name = ev["name"]}), col = "#88ee99", at = now, dur = 2200.0})
			_finish(gs, ev, true, now, "{name} is inside! Good work!", {name = ev["name"]}, "hale")
		return
	# Supply crate: parachute descent, then a recovery timer.
	if not ev.get("landed", false):
		ev["dropY"] = float(ev["dropY"]) + 2.2 * (dt / 16.0)
		if float(ev["dropY"]) >= 0:
			ev["dropY"] = 0.0
			ev["landed"] = true
			ev["landedAt"] = now
			gs["soundQ"].append({t = "thud", x = ev["x"]})
			gs["soundQ"].append({t = "heliStop"})
		return
	var s: Dictionary = {}
	for q: Dictionary in gs["soldiers"]:
		if q["state"] != "dead" and not q.get("onExpedition", false) and not q.get("onRoof", false) and absf(float(q["x"]) - float(ev["x"])) < 30:
			s = q
			break
	if not s.is_empty():
		var r: Dictionary = gs["resources"]
		var pool := [["ammo", 40], ["medicine", 10], ["materials", 15], ["turretAmmo", 30], ["sniperAmmo", 6]]
		# Array.sort(() => Math.random() - 0.5) of the React build: a
		# random order (not uniform there either).
		Rng.shuffle(pool)
		var loot: Array
		if ev.get("rich", false):
			var other: Array = []
			for p: Array in pool:
				if p[0] != "ammo":
					other = p
					break
			loot = [["ammo", 25 + int(gs["wave"]) * 2], other]
		else:
			loot = pool.slice(0, 2)
		var parts := []
		for kv: Array in loot:
			var k: String = kv[0]
			r[k] = mini(99 if k == "sniperAmmo" else 999, int(r.get(k, 0)) + int(kv[1]))
			parts.append("+%d %s" % [kv[1], LOOT_ICON[k]])
		ev["loot"] = loot
		gs["soundQ"].append({t = "pickup", x = ev["x"]})
		gs["effects"].append({type = "txt", x = ev["x"], y = World.lane_y(ev["lane"]) - 70.0, v = "  ".join(parts), col = "#ffd54a", at = now, dur = 2000.0})
		_finish(gs, ev, true, now, "Got the crate!", {}, s)
	elif now - float(ev["landedAt"]) > CRATE_LIFE:
		_finish(gs, ev, false, now, "Crate is lost. They overran it.", {}, "hale")


## Seconds left on the crate timer, for the HUD (-1 when none).
static func crate_left(ev: Variant, now: float) -> int:
	if ev is Dictionary and ev.get("landed", false):
		return maxi(0, ceili((CRATE_LIFE - (now - float(ev["landedAt"]))) / 1000.0))
	return -1


## Wave cleared with the crate still out there: the cleanup crew brings it in.
static func settle(gs: Dictionary, now: float) -> void:
	var ev: Variant = gs.get("waveEvent")
	if ev is Dictionary and ev["type"] == "supply" and ev["state"] == "active":
		for q: Dictionary in gs["soldiers"]:
			if q["state"] != "dead" and not q.get("onExpedition", false) and not q.get("onRoof", false):
				q["x"] = ev["x"]
				ev["landed"] = true
				if ev.get("landedAt") == null:
					ev["landedAt"] = now
				tick(gs, now, 0.0)
				return
