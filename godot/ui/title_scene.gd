class_name TitleScene
extends Control
## The night behind the title: Fort Omega holding, drawn by the
## painters of the siege. A few men, the dead walking in, tracers, fires
## and searchlights, the camera drifting. It is staged here, not
## simulated: it shares no state with a run (no saves, sounds, radio or
## random numbers of the game).
##
## Modes: "hold" (the title), "quiet" (the wall after the last night:
## the men standing down among the fallen dead), "dawn" (the same with
## the sun coming up, for a run that brought the vaccine out), "fallen" (the wall
## breached and burning, the dead walking past it).
##
## Its frames are painted over idle frame time before it shows; until
## then the plain backdrop stands. ScenePage shows it through a viewport
## of its own, drawn again about 30 times a second: the page over it
## costs next to nothing. A machine that cannot keep up steps the
## graphics level down as a siege would, then sees the scene move more
## slowly, then stand still; one that is slow before the scene even
## starts gets it as a picture.

const MEN := [
	{id = 9001, name = "Alpha", weapon = "rifle", x = 236.0, lane = 0},
	{id = 9002, name = "Bravo", weapon = "ak", x = 216.0, lane = 1},
	{id = 9003, name = "Echo", weapon = "shotgun", x = 244.0, lane = 2},
	{id = 9004, name = "Delta", weapon = "sniper", x = 118.0, lane = 0, roof = true},
]
const DEAD := [["walker", 352.0, 0], ["walker", 392.0, 1], ["runner", 470.0, 0], ["walker", 376.0, 2], ["walker", 520.0, 1], ["tank", 446.0, 1], ["walker", 460.0, 2], ["walker", 590.0, 0], ["runner", 660.0, 2]]
const SPEED := {walker = 14.0, runner = 26.0, tank = 7.0}
const BULLET := 0.95   # px per ms

## A man fires: his weapon and where he stands in the picture.
signal fired(weapon: String, x: float)

var mode: String = "hold"
var gs: Dictionary
var now: float = 100000.0
var _jobs: Array[Callable] = []
var _shown: bool = false
var _alpha: float = 0.0
var _full_at: int = 0
var _rnd := RandomNumberGenerator.new()
var _back: Control
var _world: Control
var _post: ColorRect
## The viewport it is drawn in and the picture that shows it.
var port: SubViewport
var picture: CanvasItem
var _period: float = 32.0
var _slow: float = 0.0
var drawn: int = 0
var _still: bool = false
var _wait_ms: float = 0.0
var _wait_n: int = 0
var _held: float = 0.0


func _init(m: String = "hold") -> void:
	mode = m
	name = "Scene"
	size = Vector2(World.CW, World.CH)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_rnd.seed = 7
	_stage()


func _stage() -> void:
	var men := []
	for m: Dictionary in MEN:
		var w: Dictionary = DWeapons.WPN[m["weapon"]]
		men.append({id = m["id"], name = m["name"], weapon = m["weapon"], x = m["x"], lane = m["lane"], hp = 100.0, maxHp = 100.0, kind = "recruit",
			ammo = int(w["ammo"]), maxAmmo = int(w["ammo"]), state = "idle", facing = 1, civilian = false, veteran = false, onRoof = m.get("roof", false),
			lastShot = 0.0, reloadStart = 0.0, shootAt = 0.0, knifeTimer = 0.0, recoil = 0.0, walkPhase = float(m["id"]), hurtTimer = 0.0,
			onExpedition = false, upgrades = {}, next = now + 300.0 + 700.0 * men.size(), burst = 0})
	var zs := []
	for i in DEAD.size():
		zs.append(_zombie(DEAD[i][0], DEAD[i][1], DEAD[i][2], 20 + i * 7))
	if mode == "fallen":
		men = []
		for i in zs.size():
			# Everywhere, the fort's own ground included.
			(zs[i] as Dictionary)["x"] = 40.0 + i * 61.0
			(zs[i] as Dictionary)["lane"] = [0, 1, 2, 1, 0, 1, 2, 0, 2][i % 9]
	elif mode == "quiet" or mode == "dawn":
		for i in zs.size():
			var z: Dictionary = zs[i]
			z["x"] = 270.0 + i * 44.0
			z["state"] = "dead"
			z["deadAt"] = now - 20000.0
	gs = {soldiers = men, zombies = zs, humans = [], effects = [], bullets = [], barricades = [], spawnQueue = [],
		turrets = [{id = 9100, x = 190.0, y = 350.0, lane = 0, lastShot = 0.0}] if mode != "fallen" else [],
		baseHp = 40.0 if mode == "fallen" else 300.0, baseMaxHp = 300.0, cameraX = 0.0, waveMod = "dawn" if mode == "dawn" else null, shakeTimer = 0.0, waveEvent = null, squadTarget = null}


func _zombie(type: String, x: float, lane: int, id: int) -> Dictionary:
	return {id = id, type = type, x = x, lane = lane, hp = 60.0, maxHp = 60.0, life = {walker = 7, runner = 5, tank = 22}[type], spd = 0.0, state = "walk",
		facing = -1, walkPhase = id * 0.9, atkTimer = -1e12, hurtTimer = 0.0, deadAt = 0.0}


func _ready() -> void:
	_back = Layer.new(self, false)
	add_child(_back)
	_world = Layer.new(self, true)
	_world.material = LivePaint.shader_material()
	add_child(_world)
	_post = ColorRect.new()
	_post.size = size
	_post.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://render/postfx.gdshader")
	_post.material = mat
	add_child(_post)
	Gfx.settle()
	Decals.reset()
	if picture != null:
		picture.modulate.a = 0.0
	queue()


## The frames this scene draws, to be painted before it shows.
func queue() -> void:
	_jobs.clear()
	for id: String in Background.LAYERS:
		_jobs.append(Background.layer.bind(id, gs["waveMod"]))
	_jobs.append(Base.texture.bind(Base.stage_of(float(gs["baseHp"]) / 300.0)))
	_jobs.append(People.bags_frame)
	for gun: bool in [true, false]:
		_jobs.append(SiegeFx.turret_frame.bind(gun))
	for s: Dictionary in gs["soldiers"]:
		var w: String = s["weapon"]
		_jobs.append(People.weapon_frame.bind(w))
		_jobs.append(People.gun_frame.bind(w, true))
		_jobs.append(People.gun_part_frame.bind(w))
		_jobs.append(People.mag_frame.bind(w))
		var look := People.soldier_look(s)
		var roof: bool = s["onRoof"]
		for a: Array in ([["kneel", People.IDLE_FRAMES]] if roof else [["idle", People.IDLE_FRAMES], ["aim", People.IDLE_FRAMES]]):
			for f in int(a[1]):
				_jobs.append(People.trunk_frame.bind(look, a[0], f))
	var seen := {}
	for z: Dictionary in gs["zombies"]:
		var look := Zombies.zombie_look(z["type"], z)
		if seen.has(look["key"]):
			continue
		seen[look["key"]] = true
		for f in int(Zombies.FR["walk"]):
			_jobs.append(Zombies.frame_sprite.bind(z["type"], look, "walk", f))


func _process(delta: float) -> void:
	if not _jobs.is_empty():
		_wait_n += 1
		if _wait_n > 5:
			_wait_ms += minf(delta * 1000.0, 200.0)
		var t0 := Time.get_ticks_usec()
		var room := 1e9 if Motion.still else 9000.0
		while not _jobs.is_empty() and Time.get_ticks_usec() - t0 < room:
			(_jobs.pop_front() as Callable).call()
		if not _jobs.is_empty():
			return
		_shown = true
		# Slow already with only the menu on screen: a picture will do.
		_still = Motion.reduced() or (_wait_n > 15 and _wait_ms / (_wait_n - 5) > 55.0)
		if _still:
			# Some seconds in, then held.
			for i in 260:
				step(1000.0 / 60.0)
	if not _shown:
		return
	if _alpha < 1.0:
		_alpha = minf(1.0, _alpha + delta / 0.9) if not _still else 1.0
		if _alpha >= 1.0:
			_full_at = Time.get_ticks_msec()
		if picture != null:
			picture.modulate.a = _alpha
	_held += delta * 1000.0
	_watch(delta * 1000.0)
	if _held < _period - 4.0 and not _still:
		return
	if not _still:
		step(minf(_held, 120.0))
	_held = 0.0
	redraw()
	drawn += 1
	# Held still: a few frames for the sky, the light map and the painted
	# layers, which are pictures of their own, to come through.
	if _still and drawn > (12 if Motion.still else 6):
		set_process(false)


func is_shown() -> bool:
	return _shown


## In view for a while: the page can spare time for other work.
func settled() -> bool:
	return _shown and _alpha >= 1.0 and Time.get_ticks_msec() - _full_at > 1000


func redraw() -> void:
	_back.queue_redraw()
	_world.queue_redraw()
	var pass_on := Gfx.screen_pass()
	_post.visible = pass_on
	Lighting.apply(_post.material as ShaderMaterial if pass_on else null, Lighting.siege_lights(gs, now), now)
	if port != null:
		port.render_target_update_mode = SubViewport.UPDATE_ONCE


func _watch(ms: float) -> void:
	if Gfx.adapt(ms) or Gfx.level > Gfx.LOW:
		return
	_slow = _slow + minf(ms, 250.0) if ms > 42.0 else maxf(0.0, _slow - ms)
	if _slow > 1500.0:
		_slow = 0.0
		_period *= 3.0
		if _period > 400.0:
			set_process(false)


# ── The staging ────────────────────────────────────────────────────

func step(ms: float) -> void:
	now += ms
	gs["cameraX"] = 14.0 - 14.0 * cos(now / 21000.0)
	if mode == "quiet" or mode == "dawn":
		return
	for z: Dictionary in gs["zombies"]:
		if mode == "fallen":
			z["x"] = float(z["x"]) - float(SPEED[z["type"]]) * ms / 1000.0
			if float(z["x"]) < -50.0:
				z["x"] = 560.0 + _rnd.randf() * 90.0
			continue
		if z["state"] == "dead":
			if now - float(z["deadAt"]) > 6500.0:
				z.merge(_zombie(z["type"], 440.0 + _rnd.randf() * 170.0, _rnd.randi() % 3, z["id"]), true)
			continue
		z["hurtTimer"] = maxf(0.0, float(z["hurtTimer"]) - ms)
		z["x"] = maxf(318.0, float(z["x"]) - float(SPEED[z["type"]]) * ms / 1000.0)
	for s: Dictionary in gs["soldiers"]:
		_soldier(s)
	for b: Dictionary in gs["bullets"]:
		b["x"] = float(b["x"]) + BULLET * ms
		b["y"] = float(b["y"]) + float(b["dy"]) * BULLET * ms
		if float(b["x"]) >= float(b["to"]):
			_strike(b)
	gs["bullets"] = (gs["bullets"] as Array).filter(func(b: Dictionary) -> bool: return not b.get("spent", false))
	gs["effects"] = (gs["effects"] as Array).filter(func(e: Dictionary) -> bool: return now - float(e["at"]) < float(e["dur"]))


## The nearest of the dead a man can see, his own lane first.
func _mark(s: Dictionary) -> Dictionary:
	var best := {}
	var bd := 1e9
	for z: Dictionary in gs["zombies"]:
		if z["state"] == "dead" or float(z["x"]) > 430.0:
			continue
		var d := float(z["x"]) + (0.0 if z["lane"] == s["lane"] else 130.0)
		if d < bd:
			bd = d
			best = z
	return best


func _soldier(s: Dictionary) -> void:
	if now - float(s["shootAt"]) > 260.0:
		s["state"] = "idle"
	if now < float(s["next"]):
		return
	var z := _mark(s)
	if z.is_empty():
		s["next"] = now + 400.0
		return
	var w: String = s["weapon"]
	var auto := w == "rifle" or w == "ak"
	if int(s["burst"]) <= 0:
		s["burst"] = 3 if auto else 1
	s["burst"] = int(s["burst"]) - 1
	s["state"] = "shoot"
	s["shootAt"] = now
	s["lastShot"] = now
	s["next"] = now + (115.0 if int(s["burst"]) > 0 else 1900.0 + _rnd.randf() * 2600.0)
	var sc := World.lane_sc(s["lane"])
	var from := Vector2(float(s["x"]) + 44.0 * sc, World.lane_y(s["lane"]) - 43.0 * sc)
	if s["onRoof"]:
		from = Vector2(float(s["x"]) + 50.0, World.GY - 186.0)
	var to := Vector2(float(z["x"]) - 4.0, World.lane_y(z["lane"]) - 44.0 * World.lane_sc(z["lane"]))
	gs["bullets"].append({x = from.x, y = from.y, dx = 9.0, dy = (to.y - from.y) / maxf(40.0, to.x - from.x), to = to.x, at_z = z, hit = 2 if not auto else 1})
	if not _still:   # a held picture is run ahead in one go, unheard
		fired.emit(w, float(s["x"]) - float(gs["cameraX"]))
	gs["effects"].append({type = "shell", x = float(s["x"]) + 10.0, y = from.y, vx = -1.8, at = now, dur = 780.0})


func _strike(b: Dictionary) -> void:
	b["spent"] = true
	var z: Dictionary = b["at_z"]
	var y := float(b["y"])
	gs["effects"].append({type = "hit", x = b["to"], y = y, at = now, dur = 200.0})
	if z["state"] == "dead":
		return
	var drops := []
	for i in 6:
		drops.append({x = 0.0, y = 0.0, vx = 0.6 + _rnd.randf() * 2.0, vy = -1.8 + _rnd.randf() * 1.6, r = 1.0 + _rnd.randf() * 1.8})
	gs["effects"].append({type = "blood", x = b["to"], y = y, drops = drops, at = now, dur = 680.0})
	z["hurtTimer"] = 160.0
	z["life"] = int(z["life"]) - int(b["hit"])
	if int(z["life"]) <= 0:
		z["state"] = "dead"
		z["deadAt"] = now


class Layer:
	extends Control
	var scene: TitleScene
	var front: bool

	func _init(s: TitleScene, f: bool) -> void:
		scene = s
		front = f
		size = s.size
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if not scene._shown:
			return
		var view := Transform2D(0.0, Vector2(-float(scene.gs["cameraX"]), 0))
		if front:
			SiegeView.draw_world(self, scene.gs, scene.now, view, "siege", {})
			return
		Background.d_bg(self, view, float(scene.gs["cameraX"]), scene.now, scene.gs["waveMod"])
		Base.d_base(self, view, float(scene.gs["baseHp"]), 300.0, scene.now, 0.0 if scene.mode == "dawn" else 1.0, false)
