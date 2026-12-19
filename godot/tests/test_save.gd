extends TestCase
## Save / load round trip of the operation (core/game.gd).

const GameScript := preload("res://core/game.gd")
const PATH := "user://tests/save.json"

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
