extends SceneTree
## Whole runs of the game by the scripted player (tests/campaign.gd),
## headless, with a report per run:
##
##   godot --headless --path godot -s res://tools/campaign.gd -- \
##       --styles careful,reckless --seeds 1,2,3 [--lang it] [--json out.json]
##
## --until N stops at wave N; --assist 0.6 keeps the sortie party above
## 40% health (to reach the late endings); --retries N finale retries;
## --replay 1 draws from the random stream of campaign-ref.mjs --replay 1
## and prints the same line per day: the two runs should not differ.
## --sorties N plays one city sortie per seed instead and prints what it
## brings home (campaign-ref.mjs --sorties N: the same on React).
## --save file goes on from a save (a React one too), --ending bronze |
## silver | failure steers the finale there.
## --level easy|normal|hard: the difficulty of the runs.
## --live 1 prints a line per siege (wave, s, breaches, inside, wall %, squad
## %, men | ammo, food, medicine, materials) as they end.
## --draw 0 skips the drawn frames; --verbose 1 prints every step.


var _started := false


func _process(_d: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	var opt := {styles = "careful", seeds = "1", lang = "en", json = "", until = "31", assist = "1", retries = "2", draw = "1", verbose = "0", reload = "2", wall = "0", level = "normal"}
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1, 2):
		opt[args[i].trim_prefix("--")] = args[i + 1]
	# Loaded here: the autoloads they name exist only once the game runs.
	var Campaign: GDScript = load("res://tests/campaign.gd")
	var errs: Logger = (load("res://tests/error_log.gd") as GDScript).new()
	OS.add_logger(errs)
	DirAccess.make_dir_recursive_absolute("user://tests")
	var tag := "%d" % OS.get_process_id()
	(root.get_node("Settings") as Node).call("load_from", "user://tests/settings-%s.cfg" % tag)
	var game := root.get_node("Game")
	game.set("save_path", "user://tests/campaign-%s.json" % tag)
	(load("res://core/profile.gd") as GDScript).call("load_from", "user://tests/profile-%s.cfg" % tag)
	var i18n := root.get_node("I18n")
	i18n.set("missing", {})
	i18n.call("set_lang", opt["lang"])
	if opt.has("trace"):
		var tc: RefCounted = Campaign.new()
		tc.set("trace", true)
		print(JSON.stringify(tc.call("one_sortie", opt["styles"], int(opt["trace"]), int(opt.get("wave", "2")))))
		quit()
		return
	if opt.has("sorties"):
		for style: String in str(opt["styles"]).split(","):
			for sd in range(1, int(opt["sorties"]) + 1):
				print(JSON.stringify((Campaign.new() as RefCounted).call("one_sortie", style, sd, int(opt.get("wave", "2")))))
		quit()
		return
	var out := []
	var failed := 0
	for style: String in str(opt["styles"]).split(","):
		for sd: String in str(opt["seeds"]).split(","):
			var c: RefCounted = Campaign.new()
			c.draw = opt["draw"] == "1"
			c.assist = float(opt["assist"])
			c.retries = int(opt["retries"])
			c.reload_every = int(opt["reload"])
			c.log_lines = opt["verbose"] == "1"
			c.live = opt.has("live")
			game.call("clear_save")
			if opt.has("replay"):
				c.replay = true
				c.trace_siege = int(opt.get("siege", "0"))
				c.reload_every = 0
				Rng.seed_mulberry(int(sd))
			else:
				Rng.seed(int(sd), true)
			var t0 := Time.get_ticks_msec()
			c.ending = opt.get("ending", "")
			if opt.has("save"):
				DirAccess.copy_absolute(opt["save"], game.get("save_path"))
			(root.get_node("Settings") as Node).set("difficulty", opt["level"])
			await c.begin(self, style)
			var res: String
			if opt.has("save"):
				res = await c.resume(int(opt["until"]))
			else:
				res = await c.run(int(opt["until"]))
			var gs: Dictionary = game.get("state")
			var line := {style = style, seed = int(sd), end = res, wave = gs["wave"], kills = gs["kills"], score = gs["score"], lost = int(gs["soldiersLost"]) + int(gs["civiliansLost"]),
				story = (gs["quests"]["done"] as Array).size() if gs.get("quests") is Dictionary else 0,
				problems = c.problems, seen = c.seen, days = c.days, sec = (Time.get_ticks_msec() - t0) / 1000.0}
			await c.close()
			await process_frame
			line["frames"] = c.sprites()
			line["nodes"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
			line["orphans"] = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
			line["objects"] = Performance.get_monitor(Performance.OBJECT_COUNT)
			line["resources"] = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
			line["mem"] = roundi(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
			out.append(line)
			failed += (c.problems as PackedStringArray).size()
			print("%s #%s: %s at wave %s, %d kills, %d lost, story %d, %.0f s | nodes %d orphans %d objects %d res %d mem %d MB sprites %d" % [style, sd, res, line["wave"], line["kills"], line["lost"], line["story"], line["sec"], line["nodes"], line["orphans"], line["objects"], line["resources"], line["mem"], line["frames"]])
			print("   seen ", JSON.stringify(c.seen))
			print("   sieges [wave, s, breaches, inside, wall %, squad %, men] ", " ".join((c.fights as Array).map(func(f: Array) -> String: return "/".join(f.map(func(v: int) -> String: return str(v))))))
			print("   stores [ammo, food, medicine, materials] ", " ".join((c.days as Array).map(func(d: Dictionary) -> String: return "%d/%d/%d/%d" % [d["ammo"], d["food"], d["medicine"], d["materials"]])))
			for p: String in c.problems:
				print("   PROBLEM ", p)
	if Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) > 0:
		Node.print_orphan_nodes()
	print("script errors: %d" % (errs.get("errors") as PackedStringArray).size())
	var uniq := {}
	for e in (errs.get("errors") as PackedStringArray):
		uniq[e] = int(uniq.get(e, 0)) + 1
	for e: String in uniq:
		print("   ERROR x%d %s" % [uniq[e], e])
	uniq = {}
	for e in (errs.get("warnings") as PackedStringArray):
		uniq[e] = int(uniq.get(e, 0)) + 1
	for e: String in uniq:
		print("   WARN x%d %s" % [uniq[e], e])
	var miss: Dictionary = i18n.get("missing")
	if not miss.is_empty():
		print("no translation: ", JSON.stringify(miss.keys()))
	if opt["json"] != "":
		var f := FileAccess.open(opt["json"], FileAccess.WRITE)
		f.store_string(JSON.stringify(out))
	game.call("clear_save")
	DirAccess.remove_absolute("user://tests/settings-%s.cfg" % tag)
	quit(mini(100, failed + (errs.get("errors") as PackedStringArray).size()))

