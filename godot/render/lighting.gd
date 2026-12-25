class_name Lighting
## Lights of the siege for the HD pass (port of the siege part of
## src/render/lighting.js), derived from the game state every frame, in
## canvas units of the 900 x 530 view, and handed to the post-processing
## material (render/postfx.gdshader).

const MAX_LIGHTS := 48
const MAX_CONES := 6
const WARM := Vector3(1.0, 0.72, 0.42)
const MUZZLE := Vector3(1.0, 0.70, 0.30)
const FIRE := Vector3(1.0, 0.50, 0.18)
const TRACER := Vector3(1.0, 0.85, 0.45)
const FLOOD := Vector3(1.0, 0.95, 0.78)
const ACID := Vector3(0.45, 1.0, 0.30)
const MOON := Vector3(0.55, 0.65, 0.95)


static func flick(now: float, seed: float) -> float:
	return 0.82 + 0.18 * sin(now / 53.0 + seed * 7.1) * sin(now / 91.0 + seed * 3.3)


static func _push(list: Array, x: float, y: float, r: float, i: float, c: Vector3, cam: float) -> void:
	var sx := x - cam
	if sx < -r or sx > World.CW + r:
		return
	list.append([sx, y, r, i, c])


static func siege_lights(gs: Dictionary, now: float) -> Dictionary:
	var cam := float(gs.get("cameraX", 0.0))
	var lights := []
	var cones := []
	for k in Background.CITY_FIRES.size():
		var f: Dictionary = Background.CITY_FIRES[k]
		var sx: float = float(f["x"]) - cam * Background.CITY_FIRE_PARALLAX
		if sx > -260 and sx < World.CW + 260:
			lights.append([sx, f["y"], 230.0 * float(f["s"]), 0.55 * flick(now, k), FIRE])
	var mod: Variant = gs.get("waveMod")
	if mod == "dawn":
		lights.append([SUN_POS.x, SUN_POS.y, 760.0, 0.46, SUN])
	elif mod != "night":
		lights.append([World.CW * 0.56, 112.0, 560.0, 0.08 if mod == "fog" else 0.16, MOON])
	_push(lights, Base.TOWER_X, World.GY - 228, 110, 0.55, WARM, cam)
	_push(lights, World.WX / 2.0 + 49, World.GY - 84, 90, 0.45, WARM, cam)
	if mod != "night" and mod != "dawn":
		_push(lights, 754.0, World.GY - 150, 150, 0.7 * Background.lamp_level(now), WARM, cam)
		for li in Base.LAMPS.size():
			var lx: float = Base.LAMPS[li] - cam
			if lx > -600 and lx < World.CW + 40:
				cones.append([lx, Base.LAMP_Y, Base.beam_angle(li, now), Base.BEAM_HALF, 560.0, 0.62, FLOOD])
	for i in Background.STREET_FIRES.size():
		var sf: Dictionary = Background.STREET_FIRES[i]
		_push(lights, sf["x"], float(sf["y"]) - 8, 190.0 if sf["wreck"] else 130.0, (0.85 if sf["wreck"] else 0.6) * flick(now, i + 3), FIRE, cam)
	for t: Dictionary in gs.get("traps", []) if gs.get("traps") is Array else []:
		if t["kind"] == "light":
			var tx := float(t["x"]) + 8.0 - cam
			if tx > -460 and tx < World.CW + 60:
				cones.append([tx, World.lane_y(2) - 62.0, 0.24, 0.3, 430.0, 0.8, FLOOD])
	var wp := float(gs["baseHp"]) / maxf(1.0, float(gs["baseMaxHp"]))
	if wp < 0.25 and float(gs["baseHp"]) > 0:
		_push(lights, World.WX - 30, World.GY - 165, 150, 0.9 * flick(now, 1), FIRE, cam)
		_push(lights, 52, World.GY - 167, 150, 0.9 * flick(now, 2), FIRE, cam)
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead" or s.get("onExpedition", false):
			continue
		if now - float(s["shootAt"] if s.get("shootAt") else -1e9) > 75:
			continue
		if s.get("onRoof", false):
			_push(lights, float(s["x"]) + 46, World.GY - 186, 200, 1.3, MUZZLE, cam)
			continue
		var sc := World.lane_sc(s["lane"])
		_push(lights, float(s["x"]) + float(s.get("facing", 1)) * 42 * sc, World.lane_y(s["lane"]) - 43 * sc, 170 * sc, 0.95, MUZZLE, cam)
	for t: Dictionary in gs["turrets"]:
		if now - float(t.get("lastShot", -1e9)) < 70:
			_push(lights, float(t["x"]) + 36, float(t.get("y", World.GY - 50)) - 8, 160, 1.1, MUZZLE, cam)
	for h: Dictionary in gs["humans"]:
		if h["state"] != "dead" and float(DHumans.HTP[h["type"]]["range"]) > 0 and now - float(h.get("lastShot", -1e9)) < 75:
			var sc2 := World.lane_sc(h["lane"])
			_push(lights, float(h["x"]) - 18, World.lane_y(h["lane"]) - 22 * sc2, 150 * sc2, 1.0, MUZZLE, cam)
	var n := 0
	for b: Dictionary in gs["bullets"]:
		n += 1
		if n > 15:
			break
		var spit: bool = b.get("spit", false)
		_push(lights, float(b["x"]), float(b["y"]), 40.0 if spit else 46.0, 0.5 if spit else 0.45, ACID if spit else TRACER, cam)
	for e: Dictionary in gs["effects"]:
		if e["type"] == "blast" and now - float(e["at"]) < 420.0:
			_push(lights, float(e["x"]), float(e["y"]) - 20.0, 340.0, 1.5 * (1.0 - (now - float(e["at"])) / 420.0), FIRE, cam)
		if e["type"] != "hit":
			continue
		var life := 1.0 - (now - float(e["at"])) / float(e["dur"])
		if life > 0:
			_push(lights, float(e["x"]), float(e["y"]), 60, 0.7 * life, MUZZLE, cam)
	var scene := {ambient = 0.78, tint = Vector3(0.74, 0.8, 1.0), lights = lights, cones = cones,
		bloom = 0.62, threshold = 0.6, scatter = 0.26, vignette = 0.38, grain = 0.035, sat = 0.92,
		flash = 0.04 if float(gs.get("shakeTimer", 0.0)) > 220 else 0.0}
	match mod:
		"night": scene.merge({moon = 0.75, ambient = 0.84, tint = Vector3(0.62, 0.7, 1.0), vignette = 0.52}, true)
		"fog": scene.merge({moon = 0.4, ambient = 0.8, scatter = 0.5, sat = 0.72, tint = Vector3(0.86, 0.88, 0.92)}, true)
		"dawn": scene.merge({moon = 0.0, ambient = 0.94, tint = Vector3(1.0, 0.86, 0.80), scatter = 0.12, bloom = 0.5, vignette = 0.26, sat = 1.0}, true)
		"acid": scene.merge({tint = Vector3(0.78, 0.92, 0.72)}, true)
	Weather.light(scene, Weather.of_siege(gs))
	Weather.sunrise(scene, Weather.dawn(gs, now))
	return scene


## Scales the lights like the zoomed world layer (ZOOM_FY anchor).
static func zoom_lights(scene: Dictionary, z: float) -> Dictionary:
	if z == 1.0:
		return scene
	for key: String in ["lights", "cones"]:
		for l: Array in scene[key]:
			l[0] = float(l[0]) * z
			l[1] = World.ZOOM_FY + (float(l[1]) - World.ZOOM_FY) * z
	for l: Array in scene["lights"]:
		l[2] = float(l[2]) * z
	for c: Array in scene["cones"]:
		c[4] = float(c[4]) * z
	return scene


## The light map is drawn at a quarter of the view's resolution.
const MAP_SIZE := Vector2i(226, 133)
const SCREEN_SHADER := "res://render/postfx.gdshader"
const VIEW_SHADER := "res://render/postfx_view.gdshader"
const LITE_SHADER := "res://render/postfx_lite.gdshader"
## The moon of the siege backdrop, in view units: it stands behind the
## street, so it rims the figures and throws their shadows at the viewer.
const MOON_POS := Vector2(504.0, 112.0)

## The low sun of the sunrise (weather "dawn", the end of a won run).
const SUN_POS := Vector2(270.0, 160.0)
const SUN := Vector3(1.0, 0.72, 0.42)

static var _map: SubViewport
static var _map_mat: ShaderMaterial
## The strongest lights of the last scene, [x, y, r, intensity, colour] in
## view units: what shapes the actors and casts their shadows.
static var strong: Array = []
## How much moonlight there is (scene key "moon", 1 unless given): its
## shadows and the cold rim on the figures. 0 indoors.
static var moon: float = 1.0


static func _light_map() -> SubViewport:
	if _map != null and is_instance_valid(_map):
		return _map
	_map = SubViewport.new()
	_map.name = "LightMap"
	_map.size = MAP_SIZE
	_map.disable_3d = true
	_map.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var r := ColorRect.new()
	r.size = Vector2(MAP_SIZE)
	_map_mat = ShaderMaterial.new()
	_map_mat.shader = load("res://render/lightmap.gdshader")
	r.material = _map_mat
	_map.add_child(r)
	WorldView.early().add_child(_map)
	return _map


## Hands a scene to the screen pass material `mat` (its shader follows the
## graphics level), the light map and the actors' material. Call it every
## frame a world view shows, also with the pass off (mat = null): on the
## low level the lights still brighten the actors.
static func apply(mat: ShaderMaterial, scene: Dictionary, now: float) -> void:
	var amb: Vector3 = (scene["tint"] as Vector3) * float(scene["ambient"])
	_apply_actors(scene, amb)
	if mat == null or not Gfx.screen_pass():
		return
	var vp := _light_map()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var L := PackedVector4Array()
	var LC := PackedVector3Array()
	L.resize(MAX_LIGHTS)
	LC.resize(MAX_LIGHTS)
	var ls: Array = scene["lights"]
	var nl := mini(ls.size(), MAX_LIGHTS)
	for i in nl:
		var l: Array = ls[i]
		L[i] = Vector4(l[0], l[1], l[2], l[3])
		LC[i] = l[4]
	var K := PackedVector4Array()
	var KC := PackedVector3Array()
	var KP := PackedVector2Array()
	K.resize(MAX_CONES)
	KC.resize(MAX_CONES)
	KP.resize(MAX_CONES)
	var cs: Array = scene["cones"]
	var nc := mini(cs.size(), MAX_CONES)
	for i in nc:
		var c: Array = cs[i]
		K[i] = Vector4(c[0], c[1], c[2], c[3])
		KP[i] = Vector2(c[4], c[5])
		KC[i] = c[6]
	_map_mat.set_shader_parameter("amb", amb)
	_map_mat.set_shader_parameter("lights", L)
	_map_mat.set_shader_parameter("light_cols", LC)
	_map_mat.set_shader_parameter("n_lights", nl)
	_map_mat.set_shader_parameter("cones", K)
	_map_mat.set_shader_parameter("cone_cols", KC)
	_map_mat.set_shader_parameter("cone_ri", KP)
	_map_mat.set_shader_parameter("n_cones", nc)
	var shader: Shader = load(LITE_SHADER if Gfx.level != Gfx.HIGH else VIEW_SHADER if mat.get_meta("own", false) else SCREEN_SHADER)
	if mat.shader != shader:
		mat.shader = shader
	mat.set_shader_parameter("light_tex", vp.get_texture())
	mat.set_shader_parameter("amb", amb)
	mat.set_shader_parameter("scatter_k", scene["scatter"])
	mat.set_shader_parameter("vignette", scene["vignette"])
	mat.set_shader_parameter("flash", scene["flash"])
	if Gfx.level == Gfx.HIGH:
		mat.set_shader_parameter("bloom", scene["bloom"])
		mat.set_shader_parameter("threshold", scene["threshold"])
		mat.set_shader_parameter("grain", scene["grain"])
		mat.set_shader_parameter("sat", scene["sat"])
		mat.set_shader_parameter("time", now / 1000.0)


static func _apply_actors(scene: Dictionary, amb: Vector3) -> void:
	moon = float(scene.get("moon", 1.0))
	strong = (scene["lights"] as Array).duplicate()
	strong.sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) * float(a[3]) > float(b[2]) * float(b[3]))
	if strong.size() > Gfx.actor_lights():
		strong.resize(maxi(4, Gfx.actor_lights()))
	var mat := LivePaint.shader_material()
	var n := mini(strong.size(), Gfx.actor_lights())
	var L := PackedVector4Array()
	var LC := PackedVector3Array()
	L.resize(8)
	LC.resize(8)
	for i in n:
		var l: Array = strong[i]
		L[i] = Vector4(l[0], l[1], l[2], l[3])
		LC[i] = l[4]
	mat.set_shader_parameter("n_lights", n)
	mat.set_shader_parameter("lights", L)
	mat.set_shader_parameter("light_cols", LC)
	mat.set_shader_parameter("amb", amb)
	mat.set_shader_parameter("shape", 1.0 if Gfx.normal_maps() else 0.0)
	var medium := Gfx.level == Gfx.MEDIUM
	mat.set_shader_parameter("cap", 0.62 if Gfx.level == Gfx.HIGH else 1.0)
	mat.set_shader_parameter("direct", 1.0 if medium else 0.0)
	mat.set_shader_parameter("gain", 1.22 / maxf(0.2, amb.dot(Vector3(0.299, 0.587, 0.114)) * 1.16) if medium else 1.0)
	mat.set_shader_parameter("rim_col", RIM * moon + (scene["tint"] as Vector3) * 0.12 * (1.0 - moon))


const RIM := Vector3(0.30, 0.40, 0.58)


## The light an object standing at `p` (view units) throws its shadow
## from: {dir = -1..1 (which way the shadow falls), k = 0..1}, or k = 0
## when no strong light is near.
static func caster_at(p: Vector2) -> Dictionary:
	var best := 0.0
	var dir := 0.0
	for l: Array in strong:
		if float(l[3]) < 0.5:
			continue
		var dx := p.x - float(l[0])
		if absf(dx) < 14.0:
			continue
		var a := 1.0 - Vector2(dx, p.y - 30.0 - float(l[1])).length() / float(l[2])
		if a <= 0.0:
			continue
		a = a * float(l[3])
		if a > best:
			best = a
			dir = clampf(dx / 70.0, -1.0, 1.0)
	return {dir = dir, k = minf(1.0, best)}
