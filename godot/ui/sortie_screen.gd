class_name SortieScreen
extends Control
## A sortie (the scr === 'mission' view of DeadPerimeter.jsx): the
## street, the HD light pass, the HUD, the moves panel, the trade dialog,
## the pause panel with the radio log, the end overlay with its grade box
## and the buttons that sat under the React canvas (touch controls,
## RETURN TO BASE, the finale's act buttons).
##
##   var s := SortieScreen.start(gs, party_ids, dest_id, mags, opts)
##   if s: s.finished.connect(func(result): ...); add_child(s)
##
## start() is playMission: it checks the day's sortie slots, pays the
## travel rations, issues each soldier's magazines from the stash and
## builds the mission. When the player leaves, finished(result) carries
## what finalizeMission produced for the expedition result panel (and
## gs has been updated the same way). start_vaccine(gs) plays the finale
## (three acts, checkpoints and retries inside the screen) and ends with
## finished(result) = finishVaccineCampaign's result + report, gs.phase
## "victory"; the caller plays the extraction and routes on.
##
## The simulation runs in fixed 1000/60 ms steps on m.simNow (bullets move
## once per step as they moved once per frame at 60 fps in React);
## hitstop and slow motion scale the step (Moves.juice_step).

signal finished(result: Variant)

const STEP := 1000.0 / 60.0
const MGY := Depth.MGY

var gs: Dictionary
var m: Dictionary
## The finale campaign ({} for a city sortie).
var campaign: Dictionary = {}
var paused: bool = false
## The lessons of a first sortie (main.gd).
var drill: Drill
## Stops the clock without the pause panel (screenshots, tests).
var frozen: bool = false
var _acc: float = 0.0
var _steps: int = 0
var _redraw := Redraw.new()
var _done: bool = false
var _hold := {left = false, right = false, up = false, down = false, shoot = false, mouse = false, tleft = false, tright = false, tshoot = false}
var _back: Control
var _actors: _Actors
var _front: Control
var _view: WorldView
var _post: ColorRect
var _radio: _Radio
var _hud: Control
var _log: _Log
var _bar: HBoxContainer
var _end: VBoxContainer
var _ctx_back: Canvas2D
var _ctx_front: Canvas2D
var _shake := Vector2.ZERO
## Fingers on the street: touch index -> the hold it drives.
var _fingers: Dictionary = {}
var _world_key: String = ""
var _step_at := Vector2(-1e6, 0.0)
var _warm_until: float = 0.0
var _last_frame_ms: float = 0.0
## Frame times (ms) and script time per frame, for the perf check.
var frame_ms: PackedFloat32Array = PackedFloat32Array()
var script_ms: float = 0.0
var _hook_t: float = 0.0
static var _seq: int = 0


# ── Starting ───────────────────────────────────────────────────────

## playMission: null when the sortie can't go (no slots, nobody able,
## no such place, not enough food for the trip). The stash side (slots,
## rations, magazines) is Command.launch_sortie. dest_id is a city
## location id (or opts.dest, the city_dests entry). opts: {free: true}
## skips the day's slot and ration checks (dev entry); {vaccine: true}
## starts the finale instead.
static func start(state: Dictionary, party_ids: Array, dest_id: Variant, mags_per_soldier: int = 2, opts: Dictionary = {}) -> SortieScreen:
	if opts.get("vaccine", false):
		return start_vaccine(state, mags_per_soldier if mags_per_soldier > 2 else 3)
	var dest: Variant = opts.get("dest") if opts.get("dest") is Dictionary else dest_id if dest_id is Dictionary else null
	if dest == null:
		for d: Dictionary in DCity.city_dests(state):
			if d["locId"] == dest_id:
				dest = d
	if dest == null:
		return null
	var idxs: Array = []
	var sols: Array = state["soldiers"]
	for id: Variant in party_ids:
		for i in sols.size():
			if sols[i]["id"] == id:
				idxs.append(i)
	var mags := clampi(mags_per_soldier, 1, 4)
	var party: Array
	if opts.get("free", false):
		# Dev entry: any day, no rations; magazines issued as playMission.
		party = []
		var res: Dictionary = state["resources"]
		for i: int in idxs:
			var sol: Dictionary = sols[i]
			if sol["state"] == "dead" or not Volunteers.sortie_ready(sol):
				continue
			var key := DWeapons.ammo_pool(sol["weapon"])
			var give_loaded := mini(maxi(0, int(sol["maxAmmo"]) - int(sol.get("ammo", 0))), int(res.get(key, 0)))
			res[key] = int(res.get(key, 0)) - give_loaded
			sol["ammo"] = int(sol.get("ammo", 0)) + give_loaded
			var give_spare := mini((mags - 1) * int(sol["maxAmmo"]), int(res.get(key, 0)))
			res[key] = int(res.get(key, 0)) - give_spare
			sol["_sortieMags"] = 1 + int(floor(float(give_spare) / int(sol["maxAmmo"])))
			sol["onExpedition"] = true
			party.append(sol)
	else:
		party = Command.launch_sortie(state, idxs, dest, mags)
	if party.is_empty():
		return null
	var research: Array = state["research"].get("completed", []) if state.get("research") is Dictionary else []
	var mission := Mission.mk_mission(party, dest, int(state.get("wave", 1)), mags, research)
	Bonds.arm(state, mission)
	mission["weather"] = Weather.of_day(state, int(state.get("wave", 1)))
	Mission.toughen(mission, DDifficulty.level_mul(state, "foeHp"))
	if dest.get("faction", false):
		Radio.push_radio(mission, "deploy", {line = "This is Colonel Voss. Turn back, Omega, or be buried with the dead.", from = "voss", cooldown = 0.0})
	else:
		Radio.push_radio(mission, "sortieOut", {from = "hale", cooldown = 0.0})
	var sc := SortieScreen.new()
	sc.gs = state
	sc.m = mission
	return sc


## startVaccineMission: the finale on this screen.
static func start_vaccine(state: Dictionary, mags: int = 3) -> SortieScreen:
	var camp: Variant = VaccineCampaign.mk_vaccine_campaign(state, mags)
	if camp == null:
		return null
	state["phase"] = "vaccine-mission"
	var sc := SortieScreen.new()
	sc.gs = state
	sc.campaign = camp
	sc.m = camp["current"]
	sc._checkpoint_banner()
	return sc


func _checkpoint_banner() -> void:
	var i := int(campaign["currentIndex"])
	m["_checkpointBanner"] = {act = VaccineCampaign.scenarios()[i]["name"], retry = int(campaign["retriesByAct"][i])}


# ── Nodes ──────────────────────────────────────────────────────────

func _ready() -> void:
	add_to_group("pad")
	name = "Sortie"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL
	_view = WorldView.new()
	add_child(_view)
	_post = _view.post
	_back = _layer("Back")
	_actors = _Actors.new()
	_actors.screen = self
	_actors.material = LivePaint.shader_material()
	_add(_actors, _view.layers)
	_front = _layer("Front")
	Gfx.settle()
	Decals.reset()
	_post.visible = Gfx.screen_pass() and not WebHooks.test_option("nofx")
	_radio = _Radio.new()
	_radio.screen = self
	_add(_radio)
	_hud = _Hud.new()
	_hud.name = "Hud"
	(_hud as _Hud).screen = self
	_add(_hud)
	_log = _Log.new()
	_log.screen = self
	_add(_log)
	_ctx_back = Canvas2D.new(_back.get_canvas_item())
	_ctx_front = Canvas2D.new(_front.get_canvas_item())
	_build_bar()
	_end = VBoxContainer.new()
	_end.alignment = BoxContainer.ALIGNMENT_CENTER
	_end.position = Vector2(0, World.CH - 76)
	_end.size = Vector2(World.CW, 70)
	_end.add_theme_constant_override("separation", 4)
	_end.visible = false
	add_child(_end)
	if OS.has_feature("web"):
		Moves.reduce_motion = bool(JavaScriptBridge.eval("!!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches)", true))
	# Perf check switches (window.dpTest = {hide: "back,actors,front,hud"}).
	var hide: Variant = WebHooks.test_option("hide")
	if hide is String:
		for id: String in (hide as String).split(","):
			var n: Node = {back = _back, actors = _actors, front = _front, hud = _hud}.get(id)
			if n != null:
				(n as CanvasItem).visible = false
	_queue_prewarm()
	_warm_until = Time.get_ticks_msec() + 1500.0
	Audio.pause(false)
	Audio.duck(false)
	if drill != null:
		add_child(drill)
	grab_focus()


func _layer(id: String) -> Control:
	var c := Control.new()
	c.name = id
	_add(c, _view.layers)
	return c


func _add(c: Control, to: Control = self) -> void:
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	to.add_child(c)


func _exit_tree() -> void:
	for c: Canvas2D in [_ctx_back, _ctx_front]:
		if c != null:
			c.free_items()
	Audio.pause(false)


## The buttons under the React canvas: depth (held), jump, stairs /
## doors, the moveset, pause, sound.
func _build_bar() -> void:
	_bar = HBoxContainer.new()
	_bar.name = "Bar"
	_bar.add_theme_constant_override("separation", 1)
	# In the gutter under the street, clear of the key hints (bottom
	# left) and the moves panel (bottom right).
	_bar.position = Vector2(430, World.CH - 54)
	_bar.size = Vector2(258, 20)
	add_child(_bar)
	var hold := func(id: String, text: String, key: String) -> void:
		var b := _btn(id, text)
		b.button_down.connect(func() -> void: _hold[key] = true)
		b.button_up.connect(func() -> void: _hold[key] = false)
	hold.call("Up", "▲", "up")
	hold.call("Down", "▼", "down")
	for spec: Array in [["Jump", "C", "inputJump"], ["Door", "🚪", "inputInteract"], ["Roll", "🤸", "inputRoll"], ["Nade", "💣", "inputGrenade"],
			["Melee", "🔪", "inputMelee"], ["Reload", "R", "inputReload"], ["Swap", "⇄", "inputSwap"], ["Ability", "⭐", "inputAbility"], ["Sneak", "👁", "inputSneak"]]:
		var k: String = spec[2]
		var b := _btn(spec[0], spec[1])
		b.pressed.connect(_press_move.bind(k))
	_btn("Pause", "⏸").pressed.connect(toggle_pause)
	var snd := _btn("Sound", "🔊" if Settings.sound else "🔇")
	snd.pressed.connect(func() -> void:
		Settings.set_sound(not Settings.sound)
		_set_btn_text(snd, "🔊" if Settings.sound else "🔇"))


func _btn(id: String, text: String) -> Button:
	var b := Button.new()
	b.name = id
	_set_btn_text(b, text)
	Style.style_button(b, Color("#182413"), Color("#3a5a2c"), HudKit.TXT, 9, true, 1, 1)
	b.add_theme_constant_override("icon_max_width", 11)
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(17, 19)
	_bar.add_child(b)
	return b


func _set_btn_text(b: Button, text: String) -> void:
	var parts := Icons.split(text)
	if parts[0] != "":
		b.icon = Icons.texture(parts[0], Vector2i(12, 12))
		b.text = parts[1]
	else:
		b.icon = null
		b.text = text


var _bar_on: bool = true


## The bar in the view, or none when TouchPad has the buttons.
func show_bar(on: bool) -> void:
	_bar_on = on


## PhoneHud has the band of the view (a phone held upright).
var hud_out: bool = false


func hud_outside(on: bool) -> void:
	hud_out = on


## The same controls for a touch screen (TouchPad).
func touch_buttons() -> Array:
	if m["state"] != "active":
		return []
	var out := []
	for k: Array in [["Up", "▲", "up"], ["Down", "▼", "down"]]:
		var key: String = k[2]
		out.append({id = k[0], text = k[1], hold = func(d: bool) -> void: _hold[key] = d})
	for k: Array in [["Door", "🚪 E", "inputInteract", 0], ["Jump", "↑ C", "inputJump", 0], ["Roll", "🤸", "inputRoll", 0],
			["Nade", "💣", "inputGrenade", 1], ["Melee", "🔪", "inputMelee", 1], ["Reload", "↻ R", "inputReload", 1], ["Swap", "⇄ Q", "inputSwap", 1]]:
		out.append({id = k[0], text = k[1], side = k[3], press = _press_move.bind(k[2])})
	var ab := MissionHud.ability(m, now_ms())
	out.append({id = "Ability", side = 0, text = ab["icon"], sub = ab["text"], on = ab["on"], press = _press_move.bind("inputAbility")})
	out.append({id = "Sneak", side = 0, text = "👁", sub = I18n.t("SNEAK"), on = Stealth.on(m), press = _press_move.bind("inputSneak")})
	out.append({id = "Pause", text = "▶" if paused else "⏸", sub = I18n.t("▶ RESUME" if paused else "⏸ PAUSE").get_slice(" ", 1), side = 1, on = paused, press = toggle_pause})
	return out


## Key hints are for those who have the keys: not beside touch buttons.
func key_hints() -> bool:
	return _bar_on


func _press_move(k: String) -> void:
	if m["state"] == "active" and m.get("dialog") == null and not paused:
		m[k] = true


func toggle_pause() -> void:
	if m["state"] != "active" or m.get("dialog") != null:
		return
	paused = not paused
	Audio.pause(paused)


## The frames this street will draw, rasterised over the first frames
## (and idle time after): its dead, the squad, survivors, guns, props.
func _queue_prewarm() -> void:
	# The next wave's frames, still waiting from the command center, would
	# go first and use up the pause this street gets.
	Prewarm.clear()
	for job: Callable in MissionBack.prewarm_jobs(m, _key()):
		Prewarm.add(job)
	var seen := {}
	for z: Dictionary in m["zombies"]:
		var look := Zombies.zombie_look(z["type"], z)
		var k := "%s|%s" % [z["type"], look["key"]]
		if seen.has(k):
			continue
		seen[k] = true
		for anim: String in ["walk", "attack", "idle"]:
			for f in int(Zombies.FR[anim]):
				Prewarm.add(Zombies.frame_sprite.bind(z["type"], look, anim, f))
		for j in Zombies.death_jobs(z["type"], look):
			Prewarm.add(j)
	var people: Array = [m["soldier"]] + (m.get("followers", []) as Array)
	for p: Dictionary in people:
		var look := People.soldier_look(p)
		for j in People.soldier_jobs(look, p["weapon"]):
			Prewarm.add(j)
		Prewarm.add(People.body_frame.bind(look, "roll", 0))
		for f in 2:
			Prewarm.add(People.trunk_frame.bind(look, "throw", f))
		Prewarm.add(People.gun_frame.bind(p["weapon"]))
		Prewarm.add(People.gun_part_frame.bind(p["weapon"]))
		Prewarm.add(People.melee_frame.bind(DWeapons.melee_of(p)))
	for o: Dictionary in m["obstacles"]:
		Prewarm.add(MissionActors.obstacle_frame.bind(o["type"]))


# ── Loop ───────────────────────────────────────────────────────────

## A held picture still answers to orders.
func _input(_event: InputEvent) -> void:
	_redraw.nudge()


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_steps = 0
	var warming := Time.get_ticks_msec() < _warm_until and Prewarm.pending() > 0
	if warming:
		Prewarm.run(28)
	elif not _done:
		_tick(delta)
	# Only the clock moves the picture: nothing to draw between its steps.
	var still := paused or frozen or _done
	if _redraw.due(_steps > 0 or warming, warming or not still, [size, SpriteCache.screen_scale(), Gfx.level, _post.visible, I18n.lang, m["state"], m.get("cameraX"), hud_out, _key(), key_hints(), Pad.active], m.get("radioMsg"), delta):
		_draw_layers()
	_adapt()
	var ms := Time.get_ticks_msec()
	if _last_frame_ms > 0:
		frame_ms.append(ms - _last_frame_ms)
		if frame_ms.size() > 600:
			frame_ms = frame_ms.slice(frame_ms.size() - 600)
	_last_frame_ms = ms
	script_ms = lerpf(script_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
	if not warming:
		Prewarm.run(maxi(2, 8 - (Time.get_ticks_usec() - t0) / 1000))
	_hook_t -= delta
	if _hook_t <= 0:
		_hook_t = 0.25
		_publish()


func _tick(delta: float) -> void:
	if drill != null and is_instance_valid(drill):
		drill.visible = m["state"] == "active" and not paused
		if drill.visible and not frozen:
			drill.tick(minf(delta * 1000.0, 50.0))
	_end.visible = m["state"] != "active"
	_bar.visible = m["state"] == "active" and _bar_on
	if campaign.size() > 0 and m["state"] == "won" and m.get("_caseLost") == null:
		m["_caseLost"] = VaccineCampaign.act_failure(campaign) == "case"
	if m["state"] != "active" and _end.get_child_count() == 0 and Time.get_ticks_msec() > 0:
		_build_end()
	if paused and m["state"] == "active":
		return
	if frozen:
		return
	_acc += minf(delta * 1000.0, 100.0)
	while _acc >= STEP and _steps < 6:
		_acc -= STEP
		_steps += 1
		m["inputUp"] = _hold["up"]
		m["inputDown"] = _hold["down"]
		m["inputLeft"] = _hold["left"] or _hold["tleft"]
		m["inputRight"] = _hold["right"] or _hold["tright"]
		m["inputShoot"] = _hold["shoot"] or _hold["mouse"] or _hold["tshoot"]
		if m.get("simNow") == null:
			m["simNow"] = 10000.0
		var sdt := Moves.juice_step(m, STEP)
		if sdt > 0:
			m["simNow"] = float(m["simNow"]) + sdt
			Mission.update_mission(m, float(m["simNow"]), sdt)
			Moves.juice_watch(m)
	if _steps == 6:
		_acc = 0.0
	Audio.listener_x = float(m.get("cameraX", 0.0))
	Audio.listener_zoom = 1.0
	_footsteps()
	Audio.play_all(m["soundQ"])
	m["soundQ"].clear()
	_shake = Moves.shake_offset(m) if not paused else Vector2.ZERO


func now_ms() -> float:
	return float(m.get("simNow", 10000.0))


func _draw_layers() -> void:
	var now := now_ms()
	SortieWorld.set_mission_width(m["W"])
	var cam := float(m.get("cameraX", 0.0))
	var key := _key()
	_view.refresh()
	_ctx_back.begin_frame()
	_ctx_back.save()
	_ctx_back.translate(-cam + _shake.x, _shake.y)
	MissionBack.draw(_ctx_back, m, now, key)
	_ctx_back.restore()
	_ctx_back.end_frame()
	_actors.queue_redraw()
	_ctx_front.begin_frame()
	_ctx_front.save()
	_ctx_front.translate(-cam + _shake.x, _shake.y)
	MissionFront.draw(_ctx_front, m, now)
	_ctx_front.restore()
	_ctx_front.end_frame()
	Lighting.apply(_view.material_on(), MissionLights.mission_lights(m, now), now)
	_radio.queue_redraw()
	_hud.queue_redraw()
	_log.visible = paused and m["state"] == "active"
	if _log.visible:
		_log.queue_redraw()


## Names the current world for the retained backdrop groups.
func _key() -> String:
	if _world_key == "" or not m.has("_viewKey"):
		_seq += 1
		m["_viewKey"] = "sortie%d" % _seq
		_world_key = m["_viewKey"]
	var rm: Variant = m.get("room")
	return str(m["_viewKey"]) + ("|room%d" % int(rm["door"]["id"]) if rm is Dictionary else "")


func world_view() -> Transform2D:
	return Transform2D(0.0, Vector2(-float(m.get("cameraX", 0.0)) + _shake.x, _shake.y))


func _adapt() -> void:
	if frame_ms.is_empty():
		return
	if Gfx.adapt(frame_ms[frame_ms.size() - 1]):
		_post.visible = Gfx.screen_pass()


## Music this screen asks for (sortieHeat of music.js).
## Wind and the dead outdoors, room tone indoors, silence when it's over.
func ambience() -> Dictionary:
	if m["state"] != "active":
		return {}
	var wet := str(m.get("weather", "")) == "rain"
	if Mission.indoor_at(m, float(m["soldier"]["x"])):
		return {room = 1.0, rain = 0.25} if wet else {room = 1.0}
	return {rain = 1.0, night = 0.6} if wet else {wind = 0.6, night = 1.0}


## The lead soldier's steps, one every STRIDE of ground covered.
const STRIDE := 27.0

func _footsteps() -> void:
	var s: Dictionary = m["soldier"]
	var at := Vector2(float(s["x"]), Depth.dep(s))
	var d := at.distance_to(_step_at)
	if Depth.aloft(s) or Moves.dodging(s) or d > 120.0:
		_step_at = at
	elif d >= STRIDE:
		_step_at = at
		Audio.play({t = "step", x = at.x, floor = "tile" if Mission.indoor_at(m, at.x) else "street"})


func music() -> Array:
	var sx := float(m["soldier"]["x"])
	var n := 0
	var boss := false
	for z: Dictionary in m["zombies"]:
		if not z["activated"] or z["state"] == "dead" or absf(float(z["x"]) - sx) > 420:
			continue
		n += 2 if z["type"] == "tank" or z.get("boss", false) else 1
		if z.get("boss", false):
			boss = true
	for h: Dictionary in m.get("humans", []):
		if h.get("hostile", false) and h["state"] != "dead" and absf(float(h["x"]) - sx) < 480:
			n += 1
	return ["finale" if campaign.size() > 0 else "sortie", minf(1.0, n / 5.0) if m["state"] == "active" else 0.0, {boss = boss, paused = paused}]


func _publish() -> void:
	if not OS.has_feature("web"):
		return
	var n := mini(frame_ms.size(), 120)
	var sum := 0.0
	var worst := 0.0
	for i in range(frame_ms.size() - n, frame_ms.size()):
		sum += frame_ms[i]
		worst = maxf(worst, frame_ms[i])
	var live := 0
	for z: Dictionary in m["zombies"]:
		if z["state"] != "dead":
			live += 1
	var s: Dictionary = m["soldier"]
	var st := {fps = roundf(1000.0 * n / maxf(1.0, sum)), worstMs = worst, scriptMs = snappedf(script_ms, 0.1), zombies = live, humans = (m.get("humans", []) as Array).size(),
		state = m["state"], objective = m["objective"], x = roundf(float(s["x"])), depth = Depth.dep(s), sy = Depth.sy(s), room = m.get("room") != null,
		W = m["W"], hp = s["hp"], ammo = s["ammo"], grenades = Moves.nades_of(m), kills = m["killedCount"], frames = SpriteCache.count(),
		hd = _post.visible, act = int(campaign.get("currentIndex", -1)) if campaign.size() > 0 else -1,
		doors = (m.get("rdoors", []) as Array).map(func(d: Dictionary) -> float: return float(d["x"])) if m.get("rdoors") is Array else [],
		ladders = (m.get("ladders", []) as Array).map(func(l: Dictionary) -> float: return float(l["x"])) if m.get("ladders") is Array else [],
		nades = (m.get("nades", []) as Array).size() if m.get("nades") is Array else 0, blasts = (m["effects"] as Array).filter(func(e: Dictionary) -> bool: return e["type"] == "blast").size()}
	JavaScriptBridge.eval("window.dpSortie = %s" % JSON.stringify(st))


# ── End of a sortie / an act ───────────────────────────────────────

func _build_end() -> void:
	for c in _end.get_children():
		c.queue_free()
	if campaign.is_empty():
		_end_btn("ReturnBtn", I18n.t("✦ RETURN TO BASE ✦"), "#1a3a18", C.acc, finalize)
		return
	var failed := VaccineCampaign.act_failure(campaign)
	var i := int(campaign["currentIndex"])
	var scen: Array = VaccineCampaign.scenarios()
	if failed != "":
		var act := I18n.t(scen[i]["name"]).to_upper()
		var l := Label.new()
		l.text = I18n.t("Nobody left standing on {act}.", {act = act}) if failed == "wiped" else I18n.t("The vial did not make it off {act}.", {act = act})
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", HudKit.BAD)
		l.add_theme_font_size_override("font_size", 11)
		_end.add_child(l)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		_end.add_child(row)
		_end_btn("RetryBtn", I18n.t("↺ RETRY FROM CHECKPOINT"), "#3a3010", Color("#ffcc44"), retry_act, row)
		_end_btn("AcceptBtn", I18n.t("ACCEPT THE OUTCOME"), "#3a1818", C.dng, advance_or_finish, row)
		var l2 := Label.new()
		l2.text = I18n.t("Retries so far: {n}", {n = int(campaign.get("retries", 0))})
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l2.add_theme_color_override("font_color", HudKit.DIM)
		l2.add_theme_font_size_override("font_size", 9)
		_end.add_child(l2)
		return
	var last := i >= scen.size() - 1
	var won: bool = m["state"] == "won"
	var label := (I18n.t("✦ COMPLETE EXTRACTION ✦") if last else I18n.t("→ ADVANCE TO {name}", {name = I18n.t(scen[i + 1]["name"]).to_upper()})) if won else I18n.t("✦ END CAMPAIGN ✦")
	_end_btn("AdvanceBtn", label, "#1a3a18" if won else "#3a1818", C.acc if won else C.dng, advance_or_finish)


func _end_btn(id: String, text: String, bg: String, fg: Color, cb: Callable, parent: Control = null) -> void:
	var b := Button.new()
	b.name = id
	b.text = text
	Style.style_button(b, Color(bg).lightened(0.06), fg, Color.WHITE, 14, true, 24, 8, 0.05)
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(cb)
	var holder: Control = parent
	if holder == null:
		holder = HBoxContainer.new()
		(holder as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		_end.add_child(holder)
	holder.add_child(b)


## finalizeMission: the result for the expedition panel, gs updated
## (loot, losses, city, Compact, jobs, records) and saved.
func finalize() -> void:
	if _done:
		return
	_done = true
	var result: Variant = MissionFinish.finalize(m, gs)
	Game.save_game()
	Audio.pause(false)
	Audio.duck(false)
	finished.emit(result)


## retryVaccineAct: replay the act from its checkpoint.
func retry_act() -> void:
	var nm: Variant = VaccineCampaign.retry_checkpoint(campaign, gs)
	if nm == null:
		return
	_switch_act(nm)


## advanceOrFinishVaccine: the next act, or the end of the campaign.
func advance_or_finish() -> void:
	SortieReport.record_act(campaign, m)
	if m["state"] == "won":
		var nxt: Variant = VaccineCampaign.advance(campaign, gs)
		if nxt != null:
			_switch_act(nxt)
			return
	var result := VaccineCampaign.finish(campaign, gs)
	result["report"] = SortieReport.campaign_report(campaign, result)
	result["party"] = (campaign["party"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")
	gs["phase"] = "victory"
	_done = true
	Audio.pause(false)
	finished.emit(result)


func _switch_act(nm: Dictionary) -> void:
	m = nm
	_world_key = ""
	paused = false
	_fingers.clear()
	for k: String in _hold:
		_hold[k] = false
	_checkpoint_banner()
	for c in _end.get_children():
		c.queue_free()
	_end.visible = false
	_queue_prewarm()


# ── Input ──────────────────────────────────────────────────────────

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch(event as InputEventScreenTouch)
		accept_event()
		return
	# The mouse event the engine makes from a touch: taps on the trade
	# dialog go through, the thirds of the view are _touch's.
	var emulated := event.device == InputEvent.DEVICE_ID_EMULATION
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		var dl: Variant = m.get("dialog")
		if mb.pressed and dl is Dictionary and dl.get("_buttons") is Dictionary:
			var bt: Dictionary = dl["_buttons"]
			if (bt["accept"] as Rect2).has_point(mb.position):
				Mission.resolve_trade(m, gs, "accept")
			elif (bt["refuse"] as Rect2).has_point(mb.position):
				Mission.resolve_trade(m, gs, "refuse")
			accept_event()
			return
		if mb.pressed and m["state"] == "active" and mb.position.y > 40 and not emulated:
			_hold["mouse"] = true
		elif not mb.pressed:
			_hold["mouse"] = false
		accept_event()


## Left third: walk left, right third: walk right, middle: fire. Each
## finger lets go of its own (React cleared all three at the last one).
func _touch(t: InputEventScreenTouch) -> void:
	if t.pressed and m["state"] == "active" and m.get("dialog") == null and t.position.y >= 40:
		_fingers[t.index] = "tleft" if t.position.x < World.CW * 0.33 else "tright" if t.position.x > World.CW * 0.66 else "tshoot"
	else:
		_fingers.erase(t.index)
	for k: String in ["tleft", "tright", "tshoot"]:
		_hold[k] = _fingers.values().has(k)


func pad_map() -> String:
	return "trade" if m.get("dialog") is Dictionary else "menu" if paused or m.get("state") != "active" else "sortie"


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null:
		return
	var code := Keys.code(k)
	var down := k.pressed
	if down and code == KEY_ESCAPE:
		if not k.echo:
			toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if down and m.get("dialog") is Dictionary:
		if code == KEY_Y or code == KEY_ENTER or code == KEY_KP_ENTER:
			Mission.resolve_trade(m, gs, "accept")
		elif code == KEY_N:
			Mission.resolve_trade(m, gs, "refuse")
		get_viewport().set_input_as_handled()
		return
	match code:
		KEY_LEFT, KEY_A: _hold["left"] = down
		KEY_RIGHT, KEY_D: _hold["right"] = down
		KEY_UP, KEY_W: _hold["up"] = down
		KEY_DOWN, KEY_S: _hold["down"] = down
		KEY_SPACE: _hold["shoot"] = down
	if m["state"] != "active":
		if down and not k.echo and (code == KEY_ENTER or code == KEY_SPACE) and campaign.is_empty() and _end.get_child_count() > 0:
			finalize()
		return
	if down and not k.echo and m.get("dialog") == null and not paused and not k.ctrl_pressed and not k.meta_pressed and not k.alt_pressed:
		var act: String = {KEY_SHIFT: "inputRoll", KEY_G: "inputGrenade", KEY_R: "inputReload", KEY_Q: "inputSwap", KEY_F: "inputMelee", KEY_C: "inputJump", KEY_E: "inputInteract", KEY_V: "inputAbility", KEY_X: "inputSneak"}.get(code, "")
		if act != "":
			m[act] = true
	get_viewport().set_input_as_handled()


## Keys and buttons held when the window loses the focus never report
## their release.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_fingers.clear()
		for k: String in _hold:
			_hold[k] = false


# ── Layers drawn on CanvasItems ────────────────────────────────────

class _Actors:
	extends Control
	var screen: SortieScreen
	var _room: float = -1.0

	func _draw() -> void:
		var m := screen.m
		# Another place, another floor: the marks stay behind.
		var room := float((m["room"] as Dictionary)["enteredAt"]) if m.get("room") is Dictionary else -1.0
		if room != _room:
			_room = room
			Decals.reset()
		MissionFront.draw_marks(self, screen.world_view(), m, screen.now_ms())
		MissionActors.draw(self, m, screen.now_ms(), screen.world_view())
		MissionFront.draw_shared(self, screen.world_view(), m, screen.now_ms())
		var sky := Weather.of_mission(m)
		if sky != "":
			var cam := float(m.get("cameraX", 0.0))
			draw_set_transform_matrix(screen.world_view())
			Weather.fall(self, sky, screen.now_ms(), cam, cam + World.CW, MGY + 4.0, MGY + Depth.BAND, Places.roofed(m))
			draw_set_transform_matrix(Transform2D.IDENTITY)


class _Radio:
	extends Control
	var screen: SortieScreen

	func _draw() -> void:
		if not screen.hud_out:
			Hud.d_radio_subtitle(self, screen.m, 122)


class _Hud:
	extends Control
	var screen: SortieScreen

	func _draw() -> void:
		var m := screen.m
		var now := screen.now_ms()
		if screen.key_hints() and m["state"] == "active":
			MissionHud.d_move_keys(self)
		if not screen.hud_out:
			MissionHud.d_moves_hud(self, m, now)
			MissionHud.d_ability(self, m, now)
		MissionHud.draw(self, m, now, screen.key_hints(), not screen.hud_out)
		MissionHud.d_checkpoint_banner(self, m, 2.0 if screen.hud_out else 1.0)
		if Time.get_ticks_msec() < screen._warm_until and Prewarm.pending() > 0:
			var s := I18n.t("Deploying…")
			var w := HudKit.width(s, 13, true) + 40
			HudKit.plate(self, Rect2((World.CW - w) / 2.0, World.CH / 2.0 - 20, w, 30))
			HudKit.text(self, World.CW / 2.0, World.CH / 2.0, s, 13, Color("#b4ec80"), true, 0)
		if screen.paused and m["state"] == "active":
			MissionHud.d_pause(self)


class _Log:
	extends Control
	var screen: SortieScreen

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Hud.d_radio_log(self, World.CW / 2.0 - 260, World.CH / 2.0 + 118, 520, 6)
