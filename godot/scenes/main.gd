extends Control
## Root of the game: shows one screen at a time and keeps the sprite
## cache at the window's resolution.

var screen: Control
var _hook_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_tree().root.size_changed.connect(_update_scale)
	_update_scale()
	var dev: Variant = dev_sortie_param()
	if dev != null:
		start_dev_sortie(str(dev))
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
		screen.queue_free()
	screen = next
	add_child(next)


func show_title() -> void:
	var t := TitleScreen.new()
	t.name = "Title"
	t.begin_requested.connect(func() -> void:
		Game.new_game()
		Game.save_game()
		Cine.play("intro", {}, show_command))
	t.continue_requested.connect(func() -> void:
		if Game.load_game():
			show_command())
	_swap(t)


## Between waves. The real command center (stage 3) replaces CommandStub
## with the same three requests.
func show_command() -> void:
	var gs := Game.state
	if gs.get("pendingTransmission") != null:
		var wave := int(gs["pendingTransmission"])
		Cine.play("transmission", {wave = wave}, func() -> void:
			Transmissions.apply_drop(Game.state, wave)
			Game.save_game()
			show_command())
		return
	var c := CommandStub.new()
	c.deploy_requested.connect(start_wave)
	c.build_requested.connect(show_placement)
	c.title_requested.connect(show_title)
	_swap(c)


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
			Cine.play("defeat", {}, func() -> void: show_title())
		_:
			# Wave 30 cleared: the vaccine campaign (a later stage) takes
			# over from gs.phase == "vaccine-briefing"; until then, save.
			Game.save_game()
			show_command()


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
	show_sortie(s, func(_r: Variant) -> void: show_title())
