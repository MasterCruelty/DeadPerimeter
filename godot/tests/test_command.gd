extends TestCase
## The command center: handlers, the Compact, volunteers, jobs and the
## city against the React modules (fixtures/command_ref.json, written by
## tools/compare/command-ref.mjs), and the screen flow through main.gd
## (title → command → deploy → siege → command; expedition → sortie
## stand-in → result → command; evac; research and crafting across
## waves; jobs and the journal; a Compact purchase; game over; the
## briefing and victory).

const SAVE := "user://tests/command_save.json"

var ref: Dictionary
var _old_save: String
var _old_records: String
var _old_lang: String


func before_each() -> void:
	ref = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/command_ref.json"))
	_old_save = Game.save_path
	_old_records = Report.records_path
	Game.save_path = SAVE
	Report.records_path = "user://tests/command_records.json"
	Radio.fixed_now = 0.0
	Rng.seed(11, true)
	_old_lang = I18n.lang
	I18n.set_lang("en")


func after_each() -> void:
	Game.save_path = _old_save
	I18n.set_lang(_old_lang)
	Report.records_path = _old_records
	SortieBridge.defer = true
	Cine.defer_callbacks = true
	Cine.skip()


## Deep compare with number tolerance (JSON numbers are floats here).
func same(got: Variant, want: Variant, path: String) -> void:
	if want is Dictionary:
		if not check(got is Dictionary, "%s: not a dictionary (%s)" % [path, var_to_str(got)]):
			return
		for k: Variant in want:
			same((got as Dictionary).get(k), want[k], "%s.%s" % [path, k])
		for k: Variant in got:
			check((want as Dictionary).has(k) or got[k] == null or (got[k] is bool and not got[k]), "%s: extra key %s" % [path, k])
	elif want is Array:
		if not check(got is Array and (got as Array).size() == (want as Array).size(), "%s: %s vs %s" % [path, var_to_str(got), var_to_str(want)]):
			return
		for i in (want as Array).size():
			same(got[i], want[i], "%s[%d]" % [path, i])
	elif want == null:
		check(got == null or (got is bool and not got), "%s: %s, want null" % [path, var_to_str(got)])
	else:
		eq(got, want, path)


func _state() -> Dictionary:
	var gs: Dictionary = (ref["input"] as Dictionary).duplicate(true)
	return gs


func _snap(gs: Dictionary) -> Dictionary:
	var sols := []
	for s: Dictionary in gs["soldiers"]:
		sols.append({name = s["name"], hp = s["hp"], maxHp = s["maxHp"], ammo = s["ammo"], maxAmmo = s["maxAmmo"], weapon = s["weapon"],
			melee = s.get("melee"), upgrades = s.get("upgrades", {}), skills = s.get("skills", {}), skillPts = s.get("skillPts", 0), volunteer = bool(s.get("volunteer", false))})
	return {resources = gs["resources"], baseHp = gs["baseHp"], baseMaxHp = gs["baseMaxHp"], soldiers = sols, armory = gs["armory"], research = gs["research"], reserve = gs["reserve"]}


func test_handlers_match_react() -> void:
	var gs := _state()
	var steps := {}
	for s: Array in ref["steps"]:
		steps[s[0]] = s[1]
	var run := func(name: String, f: Callable) -> void:
		f.call()
		same(_snap(gs), steps[name], name)
	run.call("heal", func() -> void: Command.heal_soldier(gs, 0))
	run.call("repair", func() -> void: Command.repair_wall(gs))
	run.call("craftMag", func() -> void: Command.craft(gs, "rifleMag"))
	run.call("craftAxe", func() -> void: Command.craft(gs, "axe"))
	run.call("vest", func() -> void: Command.upgrade_soldier(gs, 0, "vest"))
	run.call("extMag", func() -> void: Command.upgrade_soldier(gs, 1, "extMag"))
	run.call("bipodRefused", func() -> void: check(not Command.upgrade_soldier(gs, 0, "bipod"), "bipod refused on a rifle"))
	run.call("equipSmg", func() -> void: Command.equip_gun(gs, 1, "smg"))
	run.call("meleeOn", func() -> void: Command.equip_melee(gs, 0, 0))
	run.call("meleeOff", func() -> void: Command.equip_melee(gs, 0, -1))
	run.call("skill", func() -> void: Command.learn_skill(gs, 0, "aim"))
	run.call("research", func() -> void: Command.start_research(gs, "apRounds"))
	run.call("researchTwice", func() -> void: check(not Command.start_research(gs, "reloadDrills"), "one research at a time"))
	var plan := Command.evac_plan(gs)
	var ev: Dictionary = ref["evac"]
	eq(plan["civCount"], ev["civs"], "evac civs")
	for k: String in ["food", "medicine", "sniperAmmo", "materials"]:
		eq(plan["reward"][k], ev[k], "evac " + k)
	same(Command.sortie_ammo_cost(gs, [0, 1], 3), ref["ammoCost"], "ammo cost")
	for h: Array in ref["hash01"]:
		eq(Volunteers.hash01(h[0]), h[1], "hash " + str(h[0]))
	eq(Volunteers.short_of_men(gs), ref["short"], "short of men")
	same(Volunteers.ask_volunteers(gs), ref["vols"], "volunteers")
	run.call("vols", func() -> void: pass)
	run.call("bench", func() -> void: Command.bench_soldier(gs, 3))
	for p: Array in ref["prices"]:
		var g := gs.duplicate(true)
		g["compact"]["standing"] = p[0]
		var got := []
		for it: Dictionary in Faction.stock_for(g):
			got.append([it["id"], Faction.price_of(g, it)])
		same(got, p[1], "prices at %s" % p[0])
	for b: Array in ref["buys"]:
		var r := Faction.buy(gs, b[0])
		eq(r, b[1] if b[1] != null else "", "buy " + str(b[0]))
	same(gs["compact"], ref["compact"], "compact")
	run.call("afterBuy", func() -> void: pass)
	Quests.refresh_offers(gs)
	same(gs["quests"]["offers"], ref["offers"], "offers")
	eq(Quests.accept_job(gs, "hale"), ref["acceptHale"], "accept")
	eq(Quests.job_goal(gs["quests"]["active"][0]), ref["goal"], "goal")
	eq(Quests.job_text(gs["quests"]["active"][0]), ref["text"], "text")
	gs["quests"]["active"].append({id = "side9", npc = "jun", kind = "deliver", need = {materials = 25}, title = "Supplies", offer = "x", reward = {turretAmmo = 70}, xp = 20})
	gs["quests"]["active"].append({id = "side10", npc = "reyes", kind = "clear", loc = "diner", below = 0.35, title = "Thin the herd", reward = {medicine = 14}, xp = 40})
	var texts := []
	for j: Dictionary in (gs["quests"]["active"] as Array).slice(1):
		texts.append([Quests.job_goal(j), Quests.job_text(j), Quests.offer_reward(j)])
	same(texts, ref["sideTexts"], "side texts")
	eq(Quests.can_deliver(gs, gs["quests"]["active"][1]), ref["canDeliver"], "can deliver")
	var d := Quests.deliver_job(gs, "side9")
	same({title = d["title"], reward = d["reward"], unlock = d["unlock"]}, ref["deliver"], "deliver")
	gs["city"]["locs"]["diner"]["infest"] = 0.2
	var cleared := []
	for r: Dictionary in Quests.complete_after_sortie(gs, {state = "lost", collected = {}}):
		cleared.append([r["id"], r["reward"]])
	same(cleared, ref["cleared"], "cleared")
	var q: Dictionary = gs["quests"]
	var lg := []
	for e: Dictionary in q["log"]:
		lg.append([e["day"], e["npc"], e["title"], e["reward"]])
	same({done = q["done"], active = (q["active"] as Array).map(func(j: Dictionary) -> String: return j["id"]), nextSide = q["nextSide"], log = lg}, ref["quests"], "quests")
	run.call("afterQuests", func() -> void: pass)
	var dests := []
	for x: Dictionary in DCity.city_dests(gs):
		dests.append({locId = x["locId"], name = x["name"], travel = x["travel"], slots = x["slots"], risk = x["risk"], valueMul = x["valueMul"], zSpawn = x["zSpawn"], rewards = x["rewards"], faction = x["faction"]})
	same(dests, ref["dests"], "destinations")
	var many := func(n: int) -> Array:
		var a := []
		for i in n:
			a.append({})
		return a
	var m := {dest = {locId = "school"}, killedCount = 12, zombies = many.call(20), pickups = [{type = "food", collected = true}, {type = "grenade", collected = true}, {type = "ammo"}],
		obstacles = [{searchable = true, searched = true}, {searchable = true}], rdoors = [{world = {zombies = many.call(4), pickups = [{type = "medicine", collected = true}], obstacles = []}}]}
	same(DCity.apply_city_visit(gs, m), ref["found"], "scouted")
	same(gs["city"]["locs"]["school"], ref["school"], "school after the visit")
	var disc := []
	for k: String in gs["city"]["locs"]:
		if gs["city"]["locs"][k]["discovered"]:
			disc.append(k)
	same(disc, ref["discovered"], "discovered")


func test_launch_sortie_costs() -> void:
	var gs := ScreensFixture.state("rich")
	gs["wave"] = 8   # a sortie day
	var dests := DCity.city_dests(gs)
	var far := {}
	for d: Dictionary in dests:
		if int(d["slots"]) == 2:
			far = d
	var near: Dictionary = dests[0]
	var food := int(gs["resources"]["food"])
	var ammo := int(gs["resources"]["ammo"])
	var cost := Command.sortie_ammo_cost(gs, [0, 1], 2)
	var party := Command.launch_sortie(gs, [0, 1], near, 2)
	eq(party.size(), 2, "party out")
	eq(int(gs["resources"]["food"]), food - int(near["travel"]) * 2, "travel rations")
	eq(int(gs["resources"]["ammo"]), maxi(0, ammo - int(cost["ammo"])), "magazines issued")
	eq(int(gs["expeditionsToday"]), 1, "slot spent")
	check(party[0]["onExpedition"], "marked out")
	# Civilians (not volunteers) never go out.
	eq(Command.launch_sortie(gs, [4], near, 2).size(), 0, "civilian refused")
	if not far.is_empty():
		gs["expeditionsToday"] = 2
		eq(Command.launch_sortie(gs, [1], far, 1).size(), 0, "a far place needs two slots")


func test_rich_state_builds_every_screen() -> void:
	for kind: String in ["command", "expedition", "result", "briefing", "victory", "gameover"]:
		var gs := ScreensFixture.state("rich")
		var s := ScreensFixture.screen(kind, gs, "open")
		(Engine.get_main_loop() as SceneTree).root.add_child(s)
		check(s.find_children("*", "Button", true, false).size() > 0, kind + " has buttons")
		s.queue_free()


## Every character on the screens has a glyph or an icon, EN and IT.
func test_screen_glyphs() -> void:
	Rich.missing.clear()
	for lang: String in ["en", "it"]:
		I18n.set_lang(lang)
		for kind: String in ["command", "expedition", "result", "briefing", "victory", "gameover"]:
			var gs := ScreensFixture.state("rich")
			gs["wave"] = 8
			var s := ScreensFixture.screen(kind, gs, "open" if kind == "command" else "pick")
			(Engine.get_main_loop() as SceneTree).root.add_child(s)
			for n: Node in s.find_children("*", "RichTextLabel", true, false):
				var t := (n as RichTextLabel).get_parsed_text()
				for i in t.length():
					var c := t.unicode_at(i)
					if c == 0x20 or c == 0x0A or c == 0xFFFC:
						continue
					check(_glyph(c), "%s %s: glyph U+%X in \"%s\"" % [lang, kind, c, t])
			s.free()
	check(Rich.missing.is_empty(), "emoji without icons: %s" % ", ".join(Rich.missing.keys()))


static func _glyph(c: int) -> bool:
	for f: Font in [Style.regular(), Style.bold()]:
		if f.has_char(c):
			continue
		var ok := false
		for fb: Font in f.fallbacks:
			ok = ok or fb.has_char(c)
		if not ok:
			return false
	return true


## Plays the screen flow on main.gd with the stand-ins.
func test_screen_flow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Cine.defer_callbacks = false
	SortieBridge.defer = false
	var main: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	check(main.get("screen") is TitleScreen, "title first")
	main.call("begin")
	Cine.skip()
	var cmd: Variant = main.get("screen")
	if not check(cmd is CommandScreen, "intro → command"):
		main.queue_free()
		return
	var gs := Game.state
	# Workbench, research, craft from the screen's buttons.
	gs["resources"]["materials"] = 200
	gs["resources"]["medicine"] = 30
	(cmd as CommandScreen).build()
	_press(cmd, "Workbench")
	_press(cmd, "ResearchLab")
	(cmd as CommandScreen).build()
	check((gs["workbench"] as Dictionary).get("built", false), "workbench built")
	_press(cmd, "Start_improvedMags")
	eq(gs["research"]["activeId"], "improvedMags", "research started")
	var ammo := int(gs["resources"]["ammo"])
	(cmd as CommandScreen).build()
	_press(cmd, "Craft_rifleMag")
	eq(int(gs["resources"]["ammo"]), ammo + 30, "crafted a rifle mag")
	# Deploy: the siege starts, ends, back to command.
	_press(cmd, "Deploy")
	var siege: Variant = main.get("screen")
	check(siege is SiegeScreen, "deploy → siege")
	Siege.end_of_day(gs)
	main.call("_on_siege_ended", "management")
	check(main.get("screen") is CommandScreen, "siege → command")
	eq(int(gs["research"]["progress"]), 1, "research ticks on a wave clear")
	Siege.end_of_day(gs)
	Siege.end_of_day(gs)
	check((gs["research"]["completed"] as Array).has("improvedMags"), "research completes after its waves")
	ammo = int(gs["resources"]["ammo"])
	Command.craft(gs, "rifleMag")
	eq(int(gs["resources"]["ammo"]), ammo + 45, "Improved Magazines: +50% yield")
	# A sortie day: expedition, launch, result, back.
	gs["wave"] = 8
	gs["expeditionsToday"] = 0
	main.call("show_command")
	_press(main.get("screen"), "Expedition")
	var ex: Variant = main.get("screen")
	if check(ex is ExpeditionScreen, "command → expedition"):
		var e := ex as ExpeditionScreen
		e.toggle_soldier(0)
		e.dest_idx = 0
		check(e.can_launch(), "can launch")
		e.launch()
		# The sortie plays on its own screen; bring the squad home.
		var sortie: Variant = main.get("screen")
		if check(sortie is SortieScreen, "launch → sortie"):
			var sm: Dictionary = (sortie as SortieScreen).m
			sm["state"] = "won"
			sm["endedAt"] = float(sm.get("simNow", 10000.0))
			(sortie as SortieScreen).finalize()
		var after: Variant = main.get("screen")
		check(after is ExpeditionScreen and not (after as ExpeditionScreen).result.is_empty(), "sortie → result panel")
		eq(int(gs["expeditionsToday"]), int(e.dest()["slots"]), "slots spent")
		check(not gs["soldiers"][0]["onExpedition"], "party home")
		(after as ExpeditionScreen).back_requested.emit()
		check(main.get("screen") is CommandScreen, "result → command")
	# Evac: three civilians in reserve, cool-down over.
	gs["reserve"] = [{name = "A", weapon = "pistol", civilian = true, hp = 60}, {name = "B", weapon = "pistol", civilian = true, hp = 60}, {name = "C", weapon = "pistol", civilian = true, hp = 60}]
	gs["lastEvacWave"] = -10
	var food := int(gs["resources"]["food"])
	(main.get("screen") as CommandScreen).call_evac()
	Cine.skip()
	eq((gs["reserve"] as Array).size(), 0, "civilians airlifted")
	eq(int(gs["resources"]["food"]), mini(999, food + 3 * int(DDifficulty.BALANCE["evacFoodPerCiv"])), "evac food")
	eq(int(gs["lastEvacWave"]), int(gs["wave"]), "evac cool-down starts")
	# Jobs: accept an offer, hand over a delivery, the journal logs it.
	Quests.refresh_offers(gs)
	var npc: String = (gs["quests"]["offers"] as Dictionary).keys()[0]
	check(Quests.accept_job(gs, npc), "job accepted")
	gs["quests"]["active"].append({id = "sideX", npc = "jun", kind = "deliver", need = {materials = 5}, title = "Supplies", offer = "x", reward = {turretAmmo = 10}, xp = 20})
	main.call("show_command")
	_press(main.get("screen"), "HandOver_sideX")
	eq((gs["quests"]["log"] as Array)[0]["title"], "Supplies", "journal entry")
	# Compact: a purchase from the fort panel.
	gs["city"]["locs"]["compound"]["discovered"] = true
	gs["compact"]["standing"] = 0
	gs["resources"]["food"] = 200
	main.call("show_command")
	var before := int(gs["resources"]["ammo"])
	_press(main.get("screen"), "Buy_ammo")
	eq(int(gs["resources"]["ammo"]), mini(999, before + 60), "bought ammo")
	eq(int(gs["compact"]["standing"]), int(DFaction.STANDING_PER_BUY), "standing up")
	# Game over → stats → try again → a new run.
	main.call("_on_siege_ended", "gameover")
	Cine.skip()
	var go: Variant = main.get("screen")
	check(go is EndScreen and (go as EndScreen).kind == "gameover", "defeat → stats")
	_press(go, "TryAgain")
	Cine.skip()
	check(main.get("screen") is CommandScreen and int(Game.state["wave"]) == 1, "try again → new run")
	# Wave 30 cleared → briefing → finale → extraction → victory.
	Game.state["phase"] = "vaccine-briefing"
	main.call("_on_siege_ended", "vaccine-briefing")
	var br: Variant = main.get("screen")
	check(br is EndScreen and (br as EndScreen).kind == "briefing", "briefing")
	_press(br, "MoveOut")
	# The three acts on the sortie screen, each won with the vial.
	var fin: Variant = main.get("screen")
	if check(fin is SortieScreen, "move out → finale"):
		var fs := fin as SortieScreen
		for act in 3:
			fs.m["state"] = "won"
			fs.m["_vaccineCollected"] = true
			fs.m["_vaccineCarrierId"] = fs.m["soldier"]["id"]
			fs.m["endedAt"] = float(fs.m.get("simNow", 10000.0))
			fs.advance_or_finish()
	Cine.skip()
	var vic: Variant = main.get("screen")
	check(vic is EndScreen and (vic as EndScreen).kind == "victory", "finale → victory")
	check(not Game.has_save(), "a finished run leaves no save")
	main.queue_free()


func _press(screen: Variant, name: String) -> void:
	var b := (screen as Node).find_child(name, true, false) as BaseButton
	if check(b != null, "button %s" % name) and check(not b.disabled, "%s enabled" % name):
		b.pressed.emit()
