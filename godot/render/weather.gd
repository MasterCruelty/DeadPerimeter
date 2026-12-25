class_name Weather
## Rain and snow over the siege and the streets, and the dawn after a
## cleared wave. Looks only: nothing in sim/ reads it (fog, night and
## acid rain are wave conditions, data/d_wave_mods.gd). The day decides:
## the same for a wave and for the sortie before it.
##
## The ground's part (water, snow lying) is painted once into the ground
## textures; what moves is two or three draw calls a frame.

const SNOW := Color(0.80, 0.86, 0.96, 0.94)
## The same trodden and in the shade, on the road.
const SLUSH := Color(0.60, 0.67, 0.80, 0.94)
const RAIN_SHARE := 0.28
const SNOW_SHARE := 0.18


## "rain", "snow" or "" on the day of `wave`.
static func of_day(gs: Dictionary, wave: int) -> String:
	if wave < 2:
		return ""
	var forced: Variant = gs.get("weather")
	if forced is String:
		return forced
	var h := Volunteers.hash01("sky|%d|%d" % [int(RunModes.of(gs).get("sky", 0)), wave])
	return "rain" if h < RAIN_SHARE else "snow" if h > 1.0 - SNOW_SHARE else ""


## In the siege: none under a fog bank or acid rain.
static func of_siege(gs: Dictionary, mode: String = "siege") -> String:
	var mod: Variant = gs.get("waveMod") if mode == "siege" else null
	return "" if mod in ["fog", "acid", "dawn"] else of_day(gs, int(gs.get("wave", 1)))


static func of_mission(m: Dictionary) -> String:
	return str(m.get("weather", "")) if m.get("room") == null else ""


# ── The ground ─────────────────────────────────────────────────────

## Over a street painted from y0 (its far edge) to y1.
static func ground(p: Scenery.Pen, kind: String, W: float, y0: float, y1: float, seed: int) -> void:
	var r := Skyline.rng(seed + 4001)
	var h := y1 - y0
	match kind:
		"rain":
			# Wet through: darker, the sky's sheen in long streaks, and
			# water standing where the road dips.
			p.rect(-20, y0, W + 40, h, Color(0.015, 0.025, 0.05, 0.34))
			for i in int(W / 16):
				var y := y0 + 3 + r.randf() * (h - 6)
				p.glow(r.randf() * W, y, 26 + r.randf() * 70, 1.2 + 2.4 * (y - y0) / h, Color(0.42, 0.54, 0.80, 0.10 + 0.14 * r.randf()))
			for i in int(W / 95):
				var t := r.randf()
				StreetArt.puddle(p, r.randf() * W, y0 + 7 + t * (h - 16), (30 + r.randf() * 52) * (0.7 + 0.5 * t), (3.0 + r.randf() * 3.4) * (0.8 + 0.6 * t), r.randi() % 999, Color("#3c5478"), r.randf() * 0.5)
		"snow":
			p.rect(-20, y0, W + 40, h, Color(0.62, 0.70, 0.86, 0.30))
			for i in int(W / 7):
				var t := r.randf()
				p.glow(r.randf() * W, y0 + t * h, 24 + r.randf() * 66, 3.0 + 5.0 * t + r.randf() * 3.0, Color(SLUSH, 0.26 + 0.2 * r.randf()), false)
			# Drifts along both edges.
			for e: Array in [[y0 + 1.0, 5.0], [y1 - 3.0, 8.0]]:
				var x := -20.0
				while x < W + 20:
					var w := 34 + r.randf() * 70
					p.ell(x + w * 0.4, float(e[0]), w * 0.62, float(e[1]) * (0.5 + 0.5 * r.randf()), Color(SLUSH, 0.62))
					x += w * 0.8
			# Tracks trodden back to the asphalt.
			for i in int(W / 26):
				var q := Vector2(r.randf() * W, y0 + 8 + r.randf() * (h - 18))
				p.ell(q.x, q.y, 4.2, 1.5, Color(0.10, 0.12, 0.17, 0.34))
				p.ell(q.x + 9, q.y + 2.4, 4.2, 1.5, Color(0.10, 0.12, 0.17, 0.30))


## Lights seen in wet asphalt: `lights` [[x, y of the ground under it,
## half width, length, colour], …], in the caller's space.
static func reflections(ci: CanvasItem, lights: Array, now: float) -> void:
	for i in lights.size():
		var l: Array = lights[i]
		var x := float(l[0])
		var y := float(l[1])
		var w := float(l[2])
		var n := float(l[3])
		var c: Color = l[4]
		var sway := sin(now / 420.0 + i * 1.7)
		Scenery.light(ci, Vector2(x + sway, y + n * 0.5), w, n * 0.62, Color(c, c.a * 0.8))
		for k in 3:
			var t := (k + 0.5) / 3.0
			Scenery.light(ci, Vector2(x + 3.0 * sin(now / 310.0 + k * 2.2 + i), y + n * t), w * (1.5 - 0.5 * t), 2.4, Color(c, c.a * (0.9 - 0.6 * t)))


# ── What falls ─────────────────────────────────────────────────────

static func _h(i: int, k: int) -> float:
	return fposmod(sin(i * 127.1 + k * 311.7) * 43758.5453, 1.0)


## Drawn over the world: `x0`..`x1` the stretch of world on screen,
## `y0`..`y1` the ground where drops land. `dry`: [from, to] stretches
## with a roof over them.
static func fall(ci: CanvasItem, kind: String, now: float, x0: float, x1: float, y0: float, y1: float, dry: Array = []) -> void:
	if kind == "":
		return
	var w := x1 - x0 + 60.0
	var share := Gfx.particles() * w / 960.0
	if kind == "rain":
		_rain(ci, now, x0 - 30.0, w, y0, y1, share, dry)
	else:
		_snow(ci, now, x0 - 30.0, w, y1, share, dry)


static func _roofed(x: float, dry: Array) -> bool:
	for d: Array in dry:
		if x > float(d[0]) and x < float(d[1]):
			return true
	return false


static func _rain(ci: CanvasItem, now: float, x0: float, w: float, y0: float, y1: float, share: float, dry: Array) -> void:
	# Far and near: thin and slow, long and fast.
	for layer: Array in [[130, 0.95, 13.0, Color(0.62, 0.72, 0.92, 0.17), 0.9, 0.75], [80, 1.45, 24.0, Color(0.72, 0.80, 0.98, 0.26), 1.2, 1.12]]:
		var pts := PackedVector2Array()
		var fall_h := y1 + 40.0
		for i in int(int(layer[0]) * share):
			var sp := float(layer[1]) * (0.86 + 0.28 * _h(i, 1))
			var y := fposmod(_h(i, 2) * fall_h + now * sp, fall_h) - 30.0
			var x := x0 + fposmod(_h(i, 3) * w * 7.0 - now * sp * 0.16 - x0 * float(layer[5]), w)
			if dry.is_empty() or not _roofed(x, dry):
				pts.append(Vector2(x, y))
				pts.append(Vector2(x - float(layer[2]) * 0.16, y + float(layer[2])))
		if pts.size() > 0:
			ci.draw_multiline(pts, layer[3], layer[4])
	# Drops breaking on the ground: a new place each time.
	var splash := PackedVector2Array()
	for i in int(34 * share):
		var life := now / 260.0 + _h(i, 4)
		var slot := int(life) % 4096
		var t := fposmod(life, 1.0)
		var x := x0 + fposmod(_h(i + slot * 37, 5) * w - x0, w)
		if not dry.is_empty() and _roofed(x, dry):
			continue
		var y := lerpf(y0, y1, _h(i + slot * 53, 6))
		var a := 1.5 + 3.4 * t
		for s: float in [-1.0, 1.0]:
			splash.append(Vector2(x + s * a * 0.5, y - 1.0 - 2.6 * sin(t * PI)))
			splash.append(Vector2(x + s * a, y - 3.6 * sin(t * PI)))
	if splash.size() > 0:
		ci.draw_multiline(splash, Color(0.78, 0.86, 1.0, 0.40), 0.9)


static func _snow(ci: CanvasItem, now: float, x0: float, w: float, y1: float, share: float, dry: Array) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in int(150 * share):
		var near := _h(i, 1)
		var sp := 0.035 + 0.05 * near
		var y := fposmod(_h(i, 2) * (y1 + 20.0) + now * sp, y1 + 20.0) - 10.0
		var x := x0 + fposmod(_h(i, 3) * w * 7.0 - now * 0.012 * (1.0 + near) + 11.0 * sin(now / 900.0 + i) - x0 * (0.7 + 0.45 * near), w)
		if not dry.is_empty() and _roofed(x, dry):
			continue
		var a := 0.7 + 1.5 * near
		var b := pts.size()
		pts.append(Vector2(x, y - a))
		pts.append(Vector2(x + a, y))
		pts.append(Vector2(x, y + a))
		pts.append(Vector2(x - a, y))
		var c := Color(0.92, 0.95, 1.0, 0.45 + 0.45 * near)
		for k in 4:
			cols.append(c)
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	if idx.size() > 0:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)


# ── Light ──────────────────────────────────────────────────────────

const DAWN_MS := 2400.0


## 0..1 while the sun comes up over a cleared wave.
static func dawn(gs: Dictionary, now: float) -> float:
	var at: Variant = gs.get("waveClearAt")
	if at == null or not gs.get("waveComplete", false):
		return 0.0
	return smoothstep(0.0, 1.0, clampf((now - float(at)) / DAWN_MS, 0.0, 1.0))


static func light(scene: Dictionary, kind: String) -> void:
	match kind:
		"rain":
			scene["tint"] = (scene["tint"] as Vector3) * Vector3(0.90, 0.95, 1.04)
			scene["sat"] = float(scene["sat"]) * 0.92
			scene["bloom"] = float(scene["bloom"]) + 0.08
		"snow":
			scene["ambient"] = float(scene["ambient"]) + 0.03
			scene["bloom"] = float(scene["bloom"]) * 0.55
			scene["threshold"] = float(scene.get("threshold", 0.6)) + 0.16
			for l: Array in scene["lights"]:   # white ground gives it all back
				l[3] = float(l[3]) * 0.66
			scene["tint"] = (scene["tint"] as Vector3).lerp(Vector3(0.90, 0.95, 1.0), 0.5)


## Turns the scene's light towards the morning's.
static func sunrise(scene: Dictionary, k: float) -> void:
	if k <= 0.0:
		return
	(scene["lights"] as Array).append([Lighting.SUN_POS.x, Lighting.SUN_POS.y, 760.0, 0.46 * k, Lighting.SUN])
	for q: Array in [["ambient", 0.96], ["scatter", 0.12], ["bloom", 0.5], ["vignette", 0.24], ["sat", 1.0], ["moon", 0.0]]:
		scene[q[0]] = lerpf(float(scene.get(q[0], 1.0)), q[1], k)
	scene["tint"] = (scene["tint"] as Vector3).lerp(Vector3(1.0, 0.87, 0.80), k)
	for c: Array in scene["cones"]:
		c[5] = float(c[5]) * (1.0 - 0.75 * k)
