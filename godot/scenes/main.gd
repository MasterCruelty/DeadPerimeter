extends Control
## Root of the game: shows one screen at a time and keeps the sprite
## cache at the window's resolution.

var screen: Control
var _hook_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_tree().root.size_changed.connect(_update_scale)
	_update_scale()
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
		show_stage())
	t.continue_requested.connect(func() -> void:
		if Game.load_game():
			show_stage())
	_swap(t)


func show_stage() -> void:
	var s := StageScreen.new()
	s.name = "Stage"
	s.back_requested.connect(show_title)
	_swap(s)
