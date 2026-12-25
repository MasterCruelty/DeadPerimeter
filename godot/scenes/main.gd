extends Control
## Root of the game: shows one screen at a time and keeps the sprite
## cache at the window's resolution.

var screen: Control
var _hook_t: float = 0.0
var _fit: Dictionary = {}
var _pad: TouchPad = null
var _cine: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Deferred: the window is still applying its own size when it tells us,
	# and would put the old proportions back over the new view (seen when
	# a phone is turned).
	get_tree().root.size_changed.connect(_update_scale, CONNECT_DEFERRED)
	_update_scale()
	# Frames in which nothing changed are not drawn again: a still page
	# costs nothing. The browser paces the frames itself; the wait between
	# them would keep it busy.
	OS.low_processor_usage_mode = true
	if OS.has_feature("web"):
		OS.low_processor_usage_mode_sleep_usec = 1
	Cine.started.connect(_on_cine_started)
	Gfx.choose(Settings.graphics)
	Settings.changed.connect(func(key: String) -> void:
		if key == "graphics":
			Gfx.choose(Settings.graphics))
	var dev: Variant = dev_sortie_param()
	if dev != null:
		start_dev_sortie(str(dev))
		return
	# Web smoke test: open an end screen straight away (window.dpTest.screen).
	var test_screen: Variant = WebHooks.test_option("screen")
	if test_screen is String and ["briefing", "victory", "gameover", "daily"].has(test_screen):
		Game.new_game()
		if test_screen == "briefing":
			show_briefing()
		else:
			show_end(test_screen, {tier = "gold", scenariosCleared = 3, vaccineDelivered = true} if test_screen == "victory" else null)
		return
	show_title()


## Fits the logical view to the window for the current screen
## (ScreenFit), and the sprite cache to the resulting scale.
func _update_scale() -> void:
	var root := get_tree().root
	var win := Vector2(root.size)
	var page := _is_page(screen) and not Cine.is_playing()
	_fit = ScreenFit.fit(win, ScreenFit.dpr(), page, ScreenFit.touch() and screen != null and screen.has_method("touch_buttons") and not Cine.is_playing())
	var size: Vector2 = _fit["size"]
	ScreenFit.small_page = page and size != ScreenFit.CANVAS
	if Vector2(root.content_scale_size) != size:
		root.content_scale_size = Vector2i(size)
	SpriteCache.set_screen_scale(ScreenFit.scale_of(win, size))
	_place_screen()


## Pages fill the view; the siege and the sortie are the 900 x 530
## canvas, with the touch buttons around it when there is room.
static func _is_page(s: Control) -> bool:
	return s == null or not (s is SiegeScreen or s is SortieScreen)


func _place_screen() -> void:
	if screen == null or not screen.is_inside_tree() or _is_page(screen):
		_drop_pad()
		return
	var r: Rect2 = _fit["canvas"]
	screen.set_anchors_preset(PRESET_TOP_LEFT)
	screen.position = r.position
	screen.size = r.size
	var pads: Array = _fit["pads"]
	screen.clip_contents = not pads.is_empty()
	screen.call("show_bar", pads.is_empty())
	if pads.is_empty():
		_drop_pad()
		return
	if _pad == null:
		_pad = TouchPad.new()
		add_child(_pad)
	_pad.setup(screen, pads)


func _drop_pad() -> void:
	if _pad != null:
		_pad.queue_free()
		_pad = null


func _process(delta: float) -> void:
	# A cinematic plays on the plain canvas, whatever screen is under it.
	if Cine.is_playing() != _cine:
		_cine = Cine.is_playing()
		_update_scale()
	_hook_t -= delta
	if _hook_t <= 0.0:
		_hook_t = 0.25
		WebHooks.publish(get_tree(), screen)
		_prepare_cine()
		# Music follows the screen (music.js stateFor; fed 4 times a second).
		# Screens with their own music say so (siege heat, command theme).
		Audio.set_ambience(screen.call("ambience") if screen != null and screen.has_method("ambience") and not Cine.is_playing() else {})
		if Cine.is_playing():
			Audio.set_music("none")   # the cutscene has its own score
		elif screen != null and screen.has_method("music"):
			var m: Array = screen.call("music")
			Audio.set_music(m[0], m[1], m[2])
		else:
			Audio.set_music("title" if screen is TitleScreen else "none")


## At once, not a frame later: what was painted ahead is for this scale.
func _on_cine_started(_cine_name: String) -> void:
	_cine = true
	_update_scale()


## The cinematic this screen may lead to, painted ahead while it runs.
func _prepare_cine() -> void:
	if Cine.is_playing():
		return
	if screen is TitleScreen or (screen is EndScreen and (screen as EndScreen).kind != "briefing"):
		if screen.call("settled"):
			Cine.prepare("intro")
		else:
			Cine.forget_prepared()
	elif screen is CommandScreen and Command.can_evac(Game.state):
		Cine.prepare("evac", Command.evac_plan(Game.state))
	elif screen is SiegeScreen and Game.state.get("phase") == "siege":
		# Only once the wave is cleared: painting hitches, and nothing may
		# hitch in a fight. The defeat paints behind its waiting screen.
		var gs := Game.state
		if gs.get("waveComplete", false) and Transmissions.DATA.has(int(gs["wave"])) \
				and not (gs.get("transmissionsDone", []) as Array).has(gs["wave"]):
			Cine.prepare("transmission", {wave = int(gs["wave"])})
	else:
		Cine.forget_prepared()


func _swap(next: Control) -> void:
	if screen != null:
		# Out of the tree now, so the next screen keeps its name.
		if screen.get_parent() == self:
			remove_child(screen)
		screen.queue_free()
	screen = next
	# The view is right before the screen builds itself for it.
	_drop_pad()
	_update_scale()
	add_child(next)
	_place_screen()
	Motion.page(self)


func show_title() -> void:
	var t := TitleScreen.new()
	t.name = "Title"
	t.begin_requested.connect(func() -> void: begin(TitleScreen.mode))
	t.continue_requested.connect(func() -> void:
		if Game.load_game():
			show_command())
	_swap(t)


## BEGIN / NEW OPERATION / TRY AGAIN: a new run, the opening cinematic
## (campaign only), then the command center.
func begin(mode: String = "campaign") -> void:
	Game.use_slot(mode)
	Game.new_game()
	RunModes.setup(Game.state, mode, Profile.bonus())
	Game.save_game()
	if mode != "campaign":
		show_command()
		return
	Cine.play("intro", {}, show_command)


## Between waves: the command center (a loaded save past wave 30 goes to
## the vaccine briefing).
func show_command() -> void:
	var gs := Game.state
	if gs.get("phase") == "vaccine-briefing":
		show_briefing()
		return
	if gs.get("pendingTransmission") != null:
		var wave := int(gs["pendingTransmission"])
		Cine.play("transmission", {wave = wave}, func() -> void:
			Transmissions.apply_drop(Game.state, wave)
			Game.save_game()
			show_command())
		return
	var c := CommandScreen.new(gs)
	c.deploy_requested.connect(start_wave)
	c.build_requested.connect(show_placement)
	c.title_requested.connect(show_title)
	if _teaches("command") and int(gs["wave"]) >= 2:
		c.lesson = 0
	c.expedition_requested.connect(show_expedition)
	_swap(c)


## The expedition screen; with a sortie result, its result panel.
func show_expedition(result: Dictionary = {}) -> void:
	var e := ExpeditionScreen.new(Game.state)
	e.result = result
	e.back_requested.connect(show_command)
	e.deploy_requested.connect(start_wave)
	e.launch_requested.connect(func(idxs: Array, dest: Dictionary, mags: int) -> void:
		SortieBridge.start(Game.state, idxs, dest, mags, func(n: Control) -> void:
			if n is SortieScreen and _teaches("sortie"):
				(n as SortieScreen).drill = Drill.over_sortie((n as SortieScreen).m)
			_swap(n), func(res: Variant) -> void:
			show_expedition(res if res is Dictionary else {})))
	_swap(e)


## Wave 30 cleared: the final transmission, then the finale.
func show_briefing() -> void:
	var b := EndScreen.new(Game.state, "briefing")
	b.finale_requested.connect(func() -> void:
		Game.state["phase"] = "vaccine-mission"
		SortieBridge.start_finale(Game.state, _swap, _on_finale_done))
	b.endless_requested.connect(go_endless)
	_swap(b)


## The wall goes on being held after the campaign, in a save of its own.
func go_endless() -> void:
	Game.clear_save()
	Game.use_slot("endless")
	RunModes.go_endless(Game.state)
	Game.save_game()
	show_command()


## The finale is over: the run ends (no save to continue), the ending
## cinematic, then the victory screen.
func _on_finale_done(result: Variant) -> void:
	var gs := Game.state
	var r: Dictionary = result if result is Dictionary else {}
	gs["phase"] = "victory"
	RunModes.note(gs, r.get("tier", "failure") != "failure")
	Game.clear_save()
	var party := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")
	Cine.play("extraction", CineExtraction.mk(gs, r, party), func(_d: Variant = null) -> void: show_end("victory", r))


func show_end(kind: String, finale: Variant = null) -> void:
	var e := EndScreen.new(Game.state, kind, finale)
	e.new_game_requested.connect(func() -> void: begin(RunModes.mode(Game.state)))
	e.endless_requested.connect(go_endless)
	e.title_requested.connect(show_title)
	_swap(e)


## Does this run still give the lessons of `part`?
func _teaches(part: String) -> bool:
	return RunModes.mode(Game.state) == "campaign" and Drill.wanted(part)


## DEPLOY: the wave starts on the current run.
func start_wave() -> void:
	var test_wave: Variant = WebHooks.test_option("wave")
	if test_wave != null and int(Game.state["wave"]) == 1:
		Game.state["wave"] = int(test_wave)
		Game.state["day"] = int(test_wave)
	Siege.start_wave(Game.state)
	if ScreenFit.small_page:
		# Nothing was drawn ahead on the page (another scale).
		Prewarm.clear()
		Prewarm.queue_siege(Game.state)
	var s := SiegeScreen.new(Game.state)
	s.ended.connect(_on_siege_ended)
	if int(Game.state["wave"]) == 1 and _teaches("siege"):
		s.drill = Drill.over_siege(Game.state)
	_swap(s)


func show_placement(kind: String) -> void:
	if not SiegeScreen.can_build(Game.state, kind):
		return
	var s := SiegeScreen.new(Game.state, kind)
	s.placement_done.connect(func(built: bool) -> void:
		if built:
			Game.save_game()
		show_command())
	_swap(s)


## The wave is over: back to command (saved), the defeat, or the finale.
func _on_siege_ended(phase: String) -> void:
	match phase:
		"management":
			RunModes.note(Game.state)
			Game.save_game()
			show_command()
		"gameover":
			RunModes.note(Game.state)
			Game.clear_save()
			Cine.play("defeat", {}, func(_d: Variant = null) -> void: show_end("gameover"))
		"daily-over":
			RunModes.note(Game.state, true)
			Game.clear_save()
			show_end("daily")
		_:
			# Wave 30 cleared: saved, then the vaccine briefing.
			RunModes.note(Game.state)
			Game.save_game()
			show_briefing()


## A sortie on screen; when it ends the command center comes back (the
## expedition result panel of the command stage reads the result).
func show_sortie(s: SortieScreen, on_done: Callable = Callable()) -> void:
	s.finished.connect(func(result: Variant) -> void:
		if on_done.is_valid():
			on_done.call(result)
		else:
			show_command())
	_swap(s)


## ?sortie=<place> in the web build's address (a city location id,
## "compound" for the Compact assault, "finale" for the vaccine acts):
## a new run that goes straight there with the first three soldiers.
static func dev_sortie_param() -> Variant:
	if not OS.has_feature("web"):
		return null
	var q := str(JavaScriptBridge.eval("location.search", true))
	var r := RegEx.create_from_string("[?&]sortie=([a-z_]+)").search(q)
	return r.get_string(1) if r != null else null


func start_dev_sortie(dest: String) -> void:
	Game.new_game()
	var gs := Game.state
	var s: SortieScreen
	if dest == "finale":
		gs["wave"] = 30
		s = SortieScreen.start_vaccine(gs, 3)
	else:
		DCity.ensure_city(gs)
		if gs["city"]["locs"].has(dest):
			gs["city"]["locs"][dest]["discovered"] = true
		var ids: Array = (gs["soldiers"] as Array).slice(0, 3).map(func(x: Dictionary) -> Variant: return x["id"])
		s = SortieScreen.start(gs, ids, dest, 3, {free = true})
	if s == null:
		show_title()
		return
	# window.dpTest = {wake: true}: every zombie awake (a busy street, perf).
	if WebHooks.test_option("wake"):
		for z: Dictionary in s.m["zombies"]:
			z["activated"] = true
	show_sortie(s, func(_r: Variant) -> void: show_title())
