class_name Heat
## How awake the street is: m.heat, 0 to DHeat.TOP. It grows with time and
## with every shot. The hotter, the more the loot is worth and the more
## dead arrive, so when to turn back is the party's choice.


static func on(m: Dictionary) -> bool:
	return m.get("objective") == "explore" and not m.get("_vaccineCampaign", false)


static func stage(m: Dictionary) -> int:
	return mini(DHeat.TOP, int(floor(float(m.get("heat", 0.0)))))


static func mul(m: Dictionary) -> float:
	return 1.0 + DHeat.LOOT * stage(m) if on(m) else 1.0


static func shot(m: Dictionary) -> void:
	if on(m):
		m["heat"] = minf(DHeat.TOP, float(m.get("heat", 0.0)) + DHeat.SHOT)


static func tick(m: Dictionary, now: float, dt: float) -> void:
	if not on(m) or not m.get("_ventured", false):
		return
	var was := int(m.get("_heatStage", 0))
	var inside: bool = m.get("room") != null
	m["heat"] = minf(DHeat.TOP, float(m.get("heat", 0.0)) + dt / DHeat.STAGE_MS * (DHeat.ROOM_MUL if inside else 1.0) * (DHeat.SNEAK_MUL if Stealth.on(m) else 1.0))
	var s := stage(m)
	if s > was:
		m["_heatStage"] = s
		m["valueMul"] = float(m.get("valueMul", 1.0)) / (1.0 + DHeat.LOOT * was) * mul(m)
		m["_heatNext"] = now + 1500.0
		var lead: Dictionary = m["soldier"]
		m["effects"].append({type = "txt", x = lead["x"], y = Depth.MGY - 124 + Depth.dep(lead) + Depth.sy(lead), v = I18n.t("HEAT {n} · LOOT +{p}%", {n = s, p = roundi(DHeat.LOOT * s * 100.0)}), col = "#ff9944", at = now, dur = 2400.0})
		Radio.push_radio(m, "deploy", {line = DHeat.LINES[s], urgent = s >= 3, speaker = lead, cooldown = 0.0})
	if s < 1 or inside or now < float(m.get("_heatNext", INF)):
		return
	m["_heatNext"] = now + float(DHeat.EVERY_MS[s])
	_group(m, s, now)


## They come from both ends of the street, more from behind the party's
## back the hotter it is.
static func _group(m: Dictionary, s: int, now: float) -> void:
	var up := 0
	for z: Dictionary in m["zombies"]:
		if z["state"] != "dead" and z.get("activated", false):
			up += 1
	var n := mini(int(DHeat.GROUP[s]), DHeat.MOST_UP - up)
	if n <= 0:
		return
	var x := float(m["soldier"]["x"])
	var xs := []
	for i in n:
		xs.append(x + (620.0 + i * 34.0) * (-1.0 if i % 3 == 2 else 1.0))
	MissionExtras.pack(m, xs, DHeat.TYPES[s])
	m["soundQ"].append({t = "groan", now = now, zt = "walker", x = xs[0]})
