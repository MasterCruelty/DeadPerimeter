extends SceneTree
## Saves a screenshot of a page at a prepared game state (needs a
## display or xvfb-run):
##
##   xvfb-run -s "-screen 0 1280x754x24" godot --path godot -s res://tools/screens_shot.gd -- \
##     --screen command --state rich --scroll 600 --lang it --out /tmp/cmd.png
##
## screens: title, command, expedition, briefing, victory, gameover, result
## states: new (a fresh run), rich (wave 7, a sortie day with the
## workshop, research, armory, reserve, jobs, the Compact and a report).
## --css 390x844 --dpr 2: the page as a phone of that size shows it
## (run with --resolution 780x1688). --full 1: the whole page, scrolled
## through and put together in one picture. --press <button>: pressed
## before the shot. --save 1: the title with a saved run. --still 0: with
## the page's movements. --quality low|medium|high (scenes).

var _opts := {out = "shot.png", screen = "command", state = "rich", scroll = "0", lang = "en", frames = "20", open = "", css = "", dpr = "1", full = "0", press = "", save = "0", wave = "", still = "1", quality = "high"}
var _frame := 0
var _screen: Control
var _scroll: ScrollContainer
var _parts: Array[Image] = []
var _tops: Array[int] = []
var _wait := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size() - 1:
		_opts[args[i].trim_prefix("--")] = args[i + 1]
		i += 2


func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 1:
		_open()
	if _frame == 8:
		if _opts.has("pad"):
			root.get_node("Pad").call("_enter")
		_scroll = _screen.find_child("Scroll", true, false) as ScrollContainer
		if _opts["press"] != "":
			(_screen.find_child(_opts["press"], true, false) as BaseButton).pressed.emit()
		if _scroll != null:
			_scroll.scroll_vertical = int(_opts["scroll"])
	if _frame < int(_opts["frames"]):
		return false
	if _opts["full"] == "0" or _scroll == null or _screen.find_child("Stage", true, false) != null and _scroll.get_v_scroll_bar().max_value <= _scroll.get_v_scroll_bar().page:
		_save(root.get_texture().get_image())
		return true
	# The whole page: one view at a time, then the pieces together.
	if _wait > 0:
		_wait -= 1
		return false
	_parts.append(root.get_texture().get_image())
	_tops.append(_scroll.scroll_vertical)
	var bar := _scroll.get_v_scroll_bar()
	if _scroll.scroll_vertical >= int(bar.max_value - bar.page) - 1:
		_join()
		return true
	_scroll.scroll_vertical += int(bar.page) - 20
	_wait = 3
	return false


func _open() -> void:
	(root.get_node("Settings") as Node).call("load_from", "user://tests/shot_settings_%s.cfg" % OS.get_process_id())
	(root.get_node("I18n") as Node).call("set_lang", _opts["lang"])
	# Loaded here: the game's scripts need the autoloads, which exist
	# only once the tree runs.
	var F: GDScript = load("res://tests/screens_fixture.gd")
	(load("res://core/rng.gd") as GDScript).call("seed", 7, true)
	var game: Node = root.get_node("Game")
	game.set("save_path", "user://tests/shot_save_%s.json" % OS.get_process_id())
	(load("res://ui/motion.gd") as GDScript).set("still", _opts["still"] != "0")
	(load("res://render/gfx.gd") as GDScript).call("choose", _opts["quality"])
	var css := Vector2.ZERO
	if _opts["css"] != "":
		var p := str(_opts["css"]).split("x")
		css = Vector2(float(p[0]), float(p[1]))
	var fit_size := Vector2(900, 530)
	if css != Vector2.ZERO:
		var S: GDScript = load("res://ui/screen_fit.gd")
		var fit: Dictionary = S.call("fit", css * float(_opts["dpr"]), float(_opts["dpr"]), true, false)
		fit_size = fit["size"]
		S.set("small_page", fit_size != Vector2(900, 530))
	root.content_scale_size = Vector2i(fit_size)
	(load("res://render/sprite_cache.gd") as GDScript).call("set_screen_scale", minf(root.size.x / fit_size.x, root.size.y / fit_size.y))
	var gs: Dictionary = F.call("state", _opts["state"])
	if _opts["wave"] != "":
		gs["wave"] = int(_opts["wave"])
	game.set("state", gs)
	if _opts.has("dump"):
		# The same state as a React save (persistence.js shape).
		var snap: Dictionary = (load("res://core/game.gd") as GDScript).call("snapshot", gs)
		var f := FileAccess.open(_opts["dump"], FileAccess.WRITE)
		f.store_string(JSON.stringify(snap))
		f.close()
	if _opts.has("mode"):
		# A profile that has seen something, and the mode shown.
		var P: GDScript = load("res://core/profile.gd")
		P.call("load_from", "user://tests/shot_profile_%s.cfg" % OS.get_process_id())
		for k: String in ["best", "endless", "wins", "kills", "quiet"]:
			P.call("add", k, {best = 30, endless = 34, wins = 1, kills = 2210, quiet = 6}[k])
		P.call("top_daily", (load("res://sim/run_modes.gd") as GDScript).call("today"), 12840)
		P.get("_d")["bonus"] = "wall"
		(load("res://ui/title_screen.gd") as GDScript).set("mode", _opts["mode"])
		(load("res://sim/run_modes.gd") as GDScript).call("setup", gs, _opts["mode"])
		gs["run"]["news"] = ["turret"]
	if _opts.has("siege"):
		# Traps, mates, medals and the lesson strip.
		var T: GDScript = load("res://sim/traps.gd")
		T.call("add", gs, "wire", 420.0)
		T.call("add", gs, "mine", 520.0)
		var B: GDScript = load("res://sim/bonds.gd")
		var men: Array = gs["soldiers"]
		gs["bonds"] = {}
		gs["bonds"][B.call("key", men[0], men[1])] = 11
		men[0]["morale"] = 88.0
		men[1]["morale"] = 22.0
		gs["bondNews"] = [[men[0]["name"], men[1]["name"], 2]]
		(load("res://sim/run_modes.gd") as GDScript).call("of", gs)["medalNews"] = ["stone"]
	if _opts["screen"] == "title":
		if _opts["save"] != "0":
			game.call("save_game")
		_screen = (load("res://ui/title_screen.gd") as GDScript).new()
	else:
		_screen = F.call("screen", _opts["screen"], gs, _opts["open"])
		if _opts.has("lesson"):
			_screen.set("lesson", int(_opts["lesson"]))
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	host.add_child(_screen)


## The strips that do not scroll are kept once: the top of the first
## view and the foot of the last.
func _join() -> void:
	var k := float(root.size.y) / root.get_visible_rect().size.y
	var w := _parts[0].get_width()
	var h := _parts[0].get_height()
	var r := _scroll.get_global_rect()
	var y0 := roundi(r.position.y * k)
	var y1 := roundi(r.end.y * k)
	var last := roundi((_tops[-1] - _tops[0]) * k)
	var out := Image.create(w, last + h, false, _parts[0].get_format())
	out.blit_rect(_parts[0], Rect2i(0, 0, w, y0), Vector2i.ZERO)
	for i in _parts.size():
		out.blit_rect(_parts[i], Rect2i(0, y0, w, y1 - y0), Vector2i(0, y0 + roundi((_tops[i] - _tops[0]) * k)))
	out.blit_rect(_parts[-1], Rect2i(0, y1, w, h - y1), Vector2i(0, last + y1))
	_save(out)


func _save(img: Image) -> void:
	print(error_string(img.save_png(_opts["out"])), " ", _opts["out"], " ", img.get_size())
	(root.get_node("Game") as Node).call("clear_save")
	for f: String in ["shot_settings_%s.cfg", "shot_save_%s.json"]:
		var p: String = "user://tests/" + f % OS.get_process_id()
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	quit()
