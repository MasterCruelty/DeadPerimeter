extends TestCase
## Endless mode, the daily challenge, the starting bonuses and the profile
## that opens them.

const GameScript := preload("res://core/game.gd")


func _game() -> Node:
	Rng.seed(4)
	var g: Node = GameScript.new()
	g.save_path = DIR + "replay.json"
	g.new_game()
	return g


func _profile() -> void:
	DirAccess.remove_absolute(DIR + "profile.cfg")
	Profile.load_from(DIR + "profile.cfg")


func test_rules_of_the_day() -> void:
	var seen := {}
	for d in range(1, 29):
		var date := "2026-02-%02d" % d
		var t := RunModes.twists_of(date)
		eq(t, RunModes.twists_of(date), "the same for everybody")
		eq(t.size(), 3)
		check(t[0] != t[1] and DModes.TWISTS[t[0]]["bad"] and DModes.TWISTS[t[1]]["bad"] and not DModes.TWISTS[t[2]]["bad"], "two against, one for")
		check(not (DModes.TWISTS[t[0]].has("weather") and DModes.TWISTS[t[1]].has("weather")), "one weather")
		for id: String in t:
			seen[id] = true
	eq(seen.size(), DModes.TWISTS.size(), "all of them come up in a month")


func test_every_twist_does_something() -> void:
	for id: String in DModes.TWISTS:
		var g := _game()
		var gs: Dictionary = g.state
		var before := JSON.stringify([gs["resources"], gs["soldiers"], gs["turrets"], gs["baseMaxHp"]])
		RunModes.of(gs)["twists"] = [id]
		RunModes._twist(gs, id)
		var t: Dictionary = DModes.TWISTS[id]
		var changed := JSON.stringify([gs["resources"], gs["soldiers"], gs["turrets"], gs["baseMaxHp"]]) != before
		check(changed or t.has("mul") or t.has("weather"), id)
		if t.has("mul"):
			for k: String in t["mul"]:
				check(is_equal_approx(DDifficulty.level_mul(gs, k), float(t["mul"][k])), id + " " + k)
		if t.has("weather"):
			eq(RunModes.roll_weather(gs), t["weather"])
		g.free()


func test_bonuses_open_and_work() -> void:
	_profile()
	eq(Profile.unlocked(), [])
	Profile.choose_bonus("wall")
	eq(Profile.bonus(), "", "still closed")
	for k: String in Profile.COUNTS:
		Profile.add(k, 1000)
	for id: String in DMedals.MEDALS:
		Profile.medals()[id] = 1
	eq(Profile.unlocked().size(), DModes.BONUSES.size())
	eq(Profile.bonus(), "wall")
	for id: String in DModes.BONUSES:
		var g := _game()
		var gs: Dictionary = g.state
		var men: int = (gs["soldiers"] as Array).size() + (gs["reserve"] as Array).size()
		var before := JSON.stringify([gs["resources"], gs["soldiers"], gs["reserve"], gs["turrets"], gs["baseMaxHp"], gs["workbench"], gs.get("traps"), gs.get("fort")])
		RunModes.setup(gs, "campaign", id)
		check(JSON.stringify([gs["resources"], gs["soldiers"], gs["reserve"], gs["turrets"], gs["baseMaxHp"], gs["workbench"], gs.get("traps"), gs.get("fort")]) != before, id)
		if id == "recruit":
			eq((gs["soldiers"] as Array).size() + (gs["reserve"] as Array).size(), men + 1)
		g.free()
	_profile()


func test_the_profile_is_kept() -> void:
	_profile()
	var g := _game()
	var gs: Dictionary = g.state
	RunModes.setup(gs, "campaign")
	gs["wave"] = 11
	gs["kills"] = 400
	RunModes.note(gs)
	eq(gs["run"]["news"], ["pantry"], "earned")
	gs["wave"] = 12
	gs["kills"] = 450
	RunModes.note(gs)
	eq(gs["run"]["news"], [], "told once")
	Profile.load_from(DIR + "profile.cfg")
	eq(Profile.count("kills"), 450, "each kill once")
	eq(Profile.count("best"), 11)
	g.free()
	_profile()


func test_daily_ends_after_ten_waves() -> void:
	_profile()
	var g := _game()
	g.use_slot("daily")
	check(g.file() != g.save_path, "its own save")
	RunModes.setup(g.state, "daily", "", "2026-03-04")
	var gs: Dictionary = GameScript.restore(JSON.parse_string(JSON.stringify(GameScript.snapshot(g.state))))
	eq(gs["run"]["twists"], RunModes.twists_of("2026-03-04"), "saved")
	eq(RunModes.last_text(gs), "10")
	gs["wave"] = 10
	gs["score"] = 5000
	Siege.end_of_day(gs)
	eq(gs["phase"], "daily-over")
	RunModes.note(gs, true)
	eq(Profile.daily_score("2026-03-04"), 5000)
	check(Profile.has_bonus("workshop"), "a bonus for it")
	eq(Profile.count("best"), 0, "not a campaign record")
	g.free()
	_profile()


func test_endless_goes_on() -> void:
	_profile()
	var g := _game()
	var gs: Dictionary = g.state
	gs["wave"] = 30
	gs["day"] = 30
	Siege.end_of_day(gs)
	eq(gs["phase"], "vaccine-briefing")
	RunModes.go_endless(gs)
	eq(gs["phase"], "management")
	eq(gs["wave"], 31)
	for i in 12:
		Siege.start_wave(gs)
		check((gs["spawnQueue"] as Array).size() > 20, "wave %d" % int(gs["wave"]))
		Siege.end_of_day(gs)
		eq(gs["phase"], "management", "no end")
	check(DDifficulty.level_mul(gs, "foeHp") > 1.5, "tougher")
	check(DWaveMods.is_boss_wave(35) and DWaveMods.is_boss_wave(5) and not DWaveMods.is_boss_wave(30), "bosses past the thirtieth")
	RunModes.note(gs)
	eq(Profile.count("endless"), 42)
	eq(Profile.count("best"), 30)
	check(GameScript.restore(GameScript.snapshot(gs))["phase"] == "management", "a save past wave 30 goes back to the fort")
	g.free()
	_profile()


## The daily challenge from the title to its end screen, then endless
## mode from the briefing, through main.tscn.
func test_modes_on_the_screens() -> void:
	_profile()
	var tree := Engine.get_main_loop() as SceneTree
	Cine.defer_callbacks = false
	SortieBridge.defer = false
	var main: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	TitleScreen.mode = "daily"
	(main.get("screen") as TitleScreen).build()
	check((main.get("screen") as Control).find_child("Today", true, false) != null, "the rules are shown")
	main.call("begin", "daily")
	check(main.get("screen") is CommandScreen, "straight to the command center")
	eq(Game.slot, "daily")
	eq(Game.peek_save()["date"], RunModes.today())
	Game.state["wave"] = 11
	main.call("_on_siege_ended", "daily-over")
	check(main.get("screen") is EndScreen and (main.get("screen") as Control).find_child("ToTitle", true, false) != null, "its end screen")
	check(Game.peek_save().is_empty(), "the save is gone")
	(main.get("screen") as Control).emit_signal("title_requested")
	check(main.get("screen") is TitleScreen, "back to the title")
	main.call("begin", "campaign")
	Cine.skip()
	eq(Game.slot, "campaign")
	Game.state["wave"] = 31
	Game.state["phase"] = "vaccine-briefing"
	main.call("show_briefing")
	((main.get("screen") as Control).find_child("Endless", true, false) as Button).pressed.emit()
	check(main.get("screen") is CommandScreen, "back at the fort")
	eq([Game.slot, Game.state["phase"], RunModes.mode(Game.state)], ["endless", "management", "endless"])
	eq(Game.peek_save()["wave"], 31)
	Game.use_slot("campaign")
	check(Game.peek_save().is_empty(), "the campaign is over")
	Game.use_slot("endless")
	Game.clear_save()
	Game.use_slot("campaign")
	TitleScreen.mode = "campaign"
	main.free()
	_profile()
