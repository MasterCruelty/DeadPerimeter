extends Control
## Root of the game: shows one screen at a time and keeps the sprite
## cache at the window's resolution.

var screen: Control
var _hook_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_tree().root.size_changed.connect(_update_scale)
	_update_scale()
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
	if test_screen is String and ["briefing", "victory", "gameover"].has(test_screen):
		Game.new_game()
		if test_screen == "briefing":
			show_briefing()
		else:
			show_end(test_screen, {tier = "gold", scenariosCleared = 3, vaccineDelivered = true} if test_screen == "victory" else null)
		return
	show_title()


## Screen pixels per logical pixel (the viewport is World.CW x World.CH,
## stretched to the window keeping the aspect).
func _update_scale() -> void:
	var win := Vector2(get_tree().root.size)
	SpriteCache.set_screen_scale(minf(win.x / World.CW, win.y / World.CH))


func _process(delta: float) -> void:
	_hook_t -= delta
	if _hook_t <= 0.0:
		_hook_t = 0.25
		WebHooks.publish(get_tree(), screen)
		# Music follows the screen (music.js stateFor; fed 4 times a second).
		# Screens with their own music say so (siege heat, command theme).
		if screen != null and screen.has_method("music"):
			var m: Array = screen.call("music")
			Audio.set_music(m[0], m[1], m[2])
		else:
			Audio.set_music("title" if screen is TitleScreen else "none")


func _swap(next: Control) -> void:
	if screen != null:
		# Out of the tree now, so the next screen keeps its name.
		if screen.get_parent() == self:
			remove_child(screen)
		screen.queue_free()
	screen = next
	add_child(next)


func show_title() -> void:
	var t := TitleScreen.new()
	t.name = "Title"
	t.begin_requested.connect(begin)
	t.continue_requested.connect(func() -> void:
		if Game.load_game():
			show_command())
	_swap(t)


## BEGIN / NEW OPERATION / TRY AGAIN: a new run, the opening cinematic,
## then the command center.
func begin() -> void:
	Game.new_game()
	Game.save_game()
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
	c.expedition_requested.connect(show_expedition)
	_swap(c)


## The expedition screen; with a sortie result, its result panel.
func show_expedition(result: Dictionary = {}) -> void:
	var e := ExpeditionScreen.new(Game.state)
	e.result = result
	e.back_requested.connect(show_command)
	e.deploy_requested.connect(start_wave)
	e.launch_requested.connect(func(idxs: Array, dest: Dictionary, mags: int) -> void:
		SortieBridge.start(Game.state, idxs, dest, mags, _swap, func(res: Variant) -> void:
			show_expedition(res if res is Dictionary else {})))
	_swap(e)


## Wave 30 cleared: the final transmission, then the finale.
func show_briefing() -> void:
	var b := EndScreen.new(Game.state, "briefing")
	b.finale_requested.connect(func() -> void:
		Game.state["phase"] = "vaccine-mission"
		SortieBridge.start_finale(Game.state, _swap, _on_finale_done))
	_swap(b)


## The finale is over: the run ends (no save to continue), the ending
## cinematic, then the victory screen.
func _on_finale_done(result: Variant) -> void:
	var gs := Game.state
	var r: Dictionary = result if result is Dictionary else {}
	gs["phase"] = "victory"
	Game.clear_save()
	var party := (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")
	Cine.play("extraction", CineExtraction.mk(gs, r, party), func(_d: Variant = null) -> void: show_end("victory", r))


func show_end(kind: String, finale: Variant = null) -> void:
	var e := EndScreen.new(Game.state, kind, finale)
	e.new_game_requested.connect(begin)
	_swap(e)


## DEPLOY: the wave starts on the current run.
func start_wave() -> void:
	var test_wave: Variant = WebHooks.test_option("wave")
	if test_wave != null and int(Game.state["wave"]) == 1:
		Game.state["wave"] = int(test_wave)
		Game.state["day"] = int(test_wave)
	Siege.start_wave(Game.state)
	var s := SiegeScreen.new(Game.state)
	s.ended.connect(_on_siege_ended)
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
			Game.save_game()
			show_command()
		"gameover":
			Game.clear_save()
			Cine.play("defeat", {}, func(_d: Variant = null) -> void: show_end("gameover"))
		_:
			# Wave 30 cleared: saved, then the vaccine briefing.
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
