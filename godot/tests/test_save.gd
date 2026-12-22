extends TestCase
## Save / load round trip of the operation (core/game.gd).

const GameScript := preload("res://core/game.gd")
static var PATH: String = DIR + "save.json"

var game: Node


func before_each() -> void:
	game = GameScript.new()
	game.save_path = PATH
	game.clear_save()


func after_each() -> void:
	game.clear_save()
	game.free()


func test_round_trip() -> void:
	check(not game.has_save(), "no save at start")
	game.new_game()
	game.state["wave"] = 12
	game.state["day"] = 14
	game.state["kills"] = 140
	game.state["resources"]["ammo"] = 77
	game.state["soldiers"][2]["state"] = "dead"
	var want: Dictionary = GameScript.snapshot(game.state)
	check(game.save_game(), "saved")
	check(game.has_save(), "save exists")
	var other: Node = GameScript.new()
	other.save_path = PATH
	check(other.load_game(), "loaded")
	var got: Dictionary = GameScript.snapshot(other.state)
	for k: String in ["savedAt", "playMs"]:
		got.erase(k)
		want.erase(k)
	eq(JSON.parse_string(JSON.stringify(got)), JSON.parse_string(JSON.stringify(want)), "state")
	eq(typeof(other.state["wave"]), TYPE_INT, "numbers come back as ints")
	other.free()


func test_peek() -> void:
	game.new_game()
	game.state["wave"] = 5
	game.state["soldiers"][0]["state"] = "dead"
	game.save_game()
	var p: Dictionary = game.peek_save()
	eq(p["wave"], 5)
	eq(p["day"], 1)
	eq(p["alive"], 3)
	eq(p["kills"], 0)
	var now := int(Time.get_unix_time_from_system() * 1000.0)
	check(absi(now - int(p["savedAt"])) < 10000, "savedAt is now")


func test_versions() -> void:
	var write := func(text: String) -> void:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	write.call(JSON.stringify({v = 99, wave = 3}))
	check(not game.has_save(), "a newer format is ignored")
	write.call(JSON.stringify({wave = 3}))
	check(not game.has_save(), "no version is ignored")
	write.call("{not json")
	check(not game.has_save(), "a broken file is ignored")
	eq(game.peek_save(), {}, "no header")
	write.call(JSON.stringify({v = GameScript.SAVE_VERSION, wave = 3}))
	check(game.has_save(), "the current format loads")


func test_clear() -> void:
	game.new_game()
	game.save_game()
	game.clear_save()
	check(not game.has_save(), "cleared")
	check(not FileAccess.file_exists(PATH + ".tmp"), "no temp file left")


## The browser closes before its file system is stored: the copies
## written at once bring settings, run and records back, and a deleted
## run stays deleted.
func test_nothing_lost_on_a_sudden_close() -> void:
	WebStore.fake = {}
	var records := Report.records_path
	Report.records_path = DIR + "sudden_records.json"
	var cfg := DIR + "sudden.cfg"
	var set_: Node = (load("res://core/settings.gd") as GDScript).new()
	set_.load_from(cfg)
	set_.set_lang("it")
	set_.set_graphics("low")
	game.new_game()
	game.state["wave"] = 9
	game.save_game()
	Report.save_records({"loc:pharm": {score = 900}})
	# Memory gone; an older run is all the file system kept.
	DirAccess.remove_absolute(cfg)
	DirAccess.remove_absolute(Report.records_path)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string('{"v":3,"wave":2}')
	f.close()
	for p: String in [cfg, PATH, Report.records_path]:
		WebStore.restore(p)
	set_.load_from(cfg)
	eq(set_.lang, "it")
	eq(set_.graphics, "low")
	eq(game.peek_save().get("wave"), 9, "the last run saved")
	check(Report.load_records().has("loc:pharm"), "the records")
	game.clear_save()
	f = FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string('{"v":3,"wave":2}')
	f.close()
	WebStore.restore(PATH)
	check(not game.has_save(), "a finished run does not come back")
	WebStore.fake = null
	DirAccess.remove_absolute(Report.records_path)
	Report.records_path = records
	set_.free()
