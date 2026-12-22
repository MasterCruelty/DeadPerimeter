class_name MissionLights
## The lights of a sortie for the HD pass (port of missionLights in
## src/render/lighting.js): ceiling fixtures, lamps, door lamps, muzzle
## flashes, the lead's flashlight cone, hazards, blasts, pickups, the
## goal / van / flag, tracers, sparks and the extras. Same scene shape as
## Lighting.siege_lights, handed to Lighting.apply.

const MGY := Depth.MGY


static func _rgb(s: Variant, fallback: Vector3) -> Vector3:
	if s == null:
		return fallback
	var c := Css.c(s)
	return Vector3(c.r, c.g, c.b)


static func _cone(cones: Array, x: float, y: float, dir: float, half: float, r: float, i: float, c: Vector3) -> void:
	cones.append([x, y, dir, half, r, i, c])


static func mission_lights(m: Dictionary, now: float) -> Dictionary:
	var W := float(m["W"])
	var cam := float(m.get("cameraX", 0.0))
	var lights: Array = []
	var cones: Array = []
	var push := func(x: float, y: float, r: float, i: float, c: Vector3) -> void: Lighting._push(lights, x, y, r, i, c, cam)
	var biome := MissionBack.biome_of(m.get("biomeKey"))
	var indoor_biome: Variant = DBiomes.BIOMES.get(m["indoorBiomeKey"]) if m.get("indoorBiomeKey") != null else null
	var fully_indoor: bool = biome.get("indoor", false)
	var ceiling := func(b: Dictionary, from_x: float, to_x: float, origin: float) -> void:
		var ls: float = float(b["lightSpacing"]) if b.get("lightSpacing") else 220.0
		var col := _rgb(b.get("lightColor"), Lighting.WARM)
		var lx := origin + ls / 2
		while lx < to_x:
			if lx >= from_x:
				var sx := lx - cam
				if sx >= -200 and sx <= 1100:
					if cones.size() < 4:
						_cone(cones, sx, 14, PI / 2, 0.62, 420, 0.55 * Lighting.flick(now, lx), col)
					push.call(lx, 14, 120, 0.5, col)
			lx += ls
	if fully_indoor:
		ceiling.call(biome, 0.0, W, 0.0)
	elif indoor_biome != null and float(m.get("entranceX", 0)) > 0:
		ceiling.call(indoor_biome, float(m["entranceX"]), W, 0.0)
	for sg: Dictionary in m.get("segs", []) if m.get("segs") is Array else []:
		ceiling.call(DBiomes.BIOMES.get(sg["biomeKey"], biome), float(sg["x0"]), float(sg["x1"]), float(sg["x0"]))
	for p: Dictionary in m.get("props", []):
		var x := float(p["x"])
		match p["type"]:
			"lamppost-hospital": push.call(x, MGY - 53, 130, 0.6, Vector3(0.7, 0.86, 1.0))
			"streetlamp-broken": push.call(x + 18, MGY - 60, 90, 0.5 * Lighting.flick(now, x), Lighting.FIRE)
			"exit-sign": push.call(x, MGY - 173, 90, 0.6, Vector3(1.0, 0.25, 0.18))
	for d: Dictionary in m.get("rdoors", []) if m.get("rdoors") is Array else []:
		push.call(float(d["x"]), MGY - 74, 80, 0.5, Vector3(1.0, 0.85, 0.6))
	if m.get("room") != null:
		push.call(Rooms.ROOM_EXIT_X, MGY - 80, 70, 0.6, Vector3(0.35, 1.0, 0.5))
	for p: Variant in [m["soldier"]] + (m.get("followers", []) as Array):
		if not (p is Dictionary) or float(p["hp"]) <= 0 or p["state"] == "dead":
			continue
		var y := MGY - 32 + Depth.dep(p) + Depth.sy(p) + Depth.jy(p)
		if now - Sortie.f(p, "shootAt", -1e9) < 75:
			push.call(float(p["x"]) + Sortie.f(p, "facing", 1.0) * 42, y - 11, 190, 1.25, Lighting.MUZZLE)
	var lead: Dictionary = m["soldier"]
	if float(lead["hp"]) > 0:
		var lead_in := CityMission.is_indoor_at(m, float(lead["x"]))
		var y := MGY - 30 + Depth.dep(lead) + Depth.sy(lead) + Depth.jy(lead)
		var f := Sortie.f(lead, "facing", 1.0)
		_cone(cones, float(lead["x"]) - cam + f * 14, y, 0.08 if f > 0 else PI - 0.08, 0.36, 380.0 if lead_in else 300.0, 0.75 if lead_in else 0.45, Vector3(1.0, 0.96, 0.85))
		push.call(float(lead["x"]), y, 70, 0.25, Vector3(1.0, 0.95, 0.85))
	for h: Dictionary in m.get("humans", []):
		if h["state"] != "dead" and now - Sortie.f(h, "lastShot", -1e9) < 75:
			push.call(float(h["x"]) + Sortie.f(h, "facing", 1.0) * 12, MGY - 26 + Depth.dep(h), 150, 1.0, Lighting.MUZZLE)
	for h: Dictionary in m.get("hazards", []):
		if h["type"] == "acid":
			push.call(float(h["x"]), MGY - 4 + Depth.dep(h), Sortie.f(h, "w", 60.0) + 30, 0.45, Lighting.ACID)
		elif h["type"] == "mine" and not h["triggered"] and int(floor(now / 600.0)) % 2 == 0:
			push.call(float(h["x"]), MGY - 6 + Depth.dep(h), 26, 0.6, Vector3(1, 0.15, 0.1))
		elif h["type"] == "mine" and h["triggered"] and now - float(h["triggeredAt"]) < 450:
			push.call(float(h["x"]), MGY - 20 + Depth.dep(h), 260, 1.8 * (1 - (now - float(h["triggeredAt"])) / 450.0), Lighting.FIRE)
	for e: Dictionary in m["effects"]:
		if e["type"] == "blast" and now - float(e["at"]) < 420:
			push.call(float(e["x"]), float(e["y"]) - 14, 300, 2.0 * (1 - (now - float(e["at"])) / 420.0), Lighting.FIRE)
	for p: Dictionary in m["pickups"]:
		if p["collected"]:
			continue
		var vac: bool = p["type"] == "vaccine"
		push.call(float(p["x"]), MGY - 30 + Depth.dep(p) + Depth.sy(p), 120.0 if vac else 55.0, 0.8 if vac else 0.3, Vector3(0.5, 1, 0.55) if vac else Vector3(0.55, 0.85, 0.4))
	if m["objective"] == "explore":
		if m.get("room") == null:
			push.call(CityMission.VAN_X + 40, MGY - 20, 140, 0.55, Vector3(1.0, 0.92, 0.7))
	elif m["objective"] != "defend":
		push.call(W - 30, MGY - 60, 150, 0.45, Vector3(0.5, 0.9, 0.35))
	else:
		push.call(float(m["defendAnchor"]) + 12, MGY - 60, 120, 0.5, Vector3(1.0, 0.6, 0.2))
	if m.get("extraction") is Dictionary:
		var e: Dictionary = m["extraction"]
		var dir := -1.0 if e["phase"] == "leaving" else 1.0
		_cone(cones, float(e["x"]) - cam + dir * 70, MGY - 30 + Sortie.f(e, "depth"), 0.05 if dir > 0 else PI - 0.05, 0.3, 420, 0.9, Vector3(1, 0.95, 0.8))
	var n := 0
	for b: Dictionary in m["bullets"]:
		if n > 14:
			break
		n += 1
		var spit: bool = b.get("spit", false)
		push.call(float(b["x"]), float(b["y"]), 40.0 if spit else 46.0, 0.55 if spit else 0.45, Lighting.ACID if spit else Lighting.TRACER)
	for e: Dictionary in m["effects"]:
		if e["type"] != "hit":
			continue
		var life := 1 - (now - float(e["at"])) / float(e["dur"])
		if life > 0:
			push.call(float(e["x"]), float(e["y"]), 60, 0.7 * life, Lighting.MUZZLE)
	var al: Variant = m.get("alarm")
	if al is Dictionary and al.get("triggered", false) and now - float(al["at"]) < 9000 and int(floor(now / 220.0)) % 2 == 0:
		push.call(float(al["x"]), MGY - 16 + Depth.dep(al), 150, 0.9, Vector3(1.0, 0.65, 0.2))
	var sd: Variant = m.get("side")
	if sd is Dictionary and sd["type"] == "nest" and sd["state"] == "active":
		push.call(float(sd["x"]), MGY - 24 + Depth.dep(sd), 90, 0.4, Vector3(1.0, 0.3, 0.4))
	var base := {lights = lights, cones = cones, flash = 0.0, moon = 0.0 if fully_indoor else 0.35 if m.get("cond") == "night" else 0.8}
	if m.get("cond") == "night" and not fully_indoor:
		base.merge({ambient = 0.5, tint = Vector3(0.6, 0.7, 1.0), bloom = 0.62, threshold = 0.58, scatter = 0.3, vignette = 0.5, grain = 0.04, sat = 0.85})
	elif fully_indoor:
		base.merge({ambient = 0.6, tint = Vector3(0.82, 0.84, 0.92), bloom = 0.55, threshold = 0.62, scatter = 0.3, vignette = 0.42, grain = 0.04, sat = 0.9})
	else:
		base.merge({ambient = 0.68, tint = Vector3(0.72, 0.8, 1.0), bloom = 0.6, threshold = 0.6, scatter = 0.26, vignette = 0.38, grain = 0.035, sat = 0.92})
	return base
