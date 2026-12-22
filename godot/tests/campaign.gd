extends RefCounted
## Plays whole runs on the real screens (scenes/main.tscn) with the
## scripted player of bot.gd: BEGIN, every day's command center, sorties,
## sieges, the finale, the end screens. The simulation steps run
## directly on the screens' state (as fast as the CPU goes), a real
## frame is drawn every so often, and every day is checked: numbers in
## range, no broken text on screen, the save loading back as it was.
##
## Used by tests/test_campaign.gd (a short run) and tools/campaign.gd.

const Bot := preload("res://tests/bot.gd")
const FRAME_EVERY := 900

var tree: SceneTree
var main: Control
var bot: RefCounted
var problems: PackedStringArray = PackedStringArray()
var seen: Dictionary = {}
var days: Array = []
var screens_checked := 0
## Seconds without a real frame inside the simulation loops.
var draw: bool = true
var step_ms_max: float = 0.0
var max_minutes: float = 6.0
## What to do with a failed finale act: retry up to this many times.
var retries: int = 2
var reload_every: int = 2
var assist: float = 1.0
var log_lines: bool = false


func note(what: String) -> void:
	seen[what] = int(seen.get(what, 0)) + 1
	if log_lines:
		print("   ", what)


func bad(what: String) -> void:
	if not problems.has(what):
		problems.append(what)
		if log_lines:
			print("   PROBLEM ", what)


func begin(t: SceneTree, style: String) -> void:
	tree = t
	bot = Bot.new(style)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	await tree.process_frame


func close() -> void:
	main.queue_free()
	await tree.process_frame


func screen() -> Control:
	return main.get("screen") as Control


func press(name: String) -> bool:
	var b := screen().find_child(name, true, false) as BaseButton
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	return true


## One run up to `until` waves (31 = to the end). Returns the outcome:
## the finale's tier, "gameover", "stopped" or "stuck".
func run(until: int = 31) -> String:
	note("title")
	check_text("title")
	if not press("Begin"):
		return "stuck"
	await frames(1)
	if screen() is TitleScreen and screen().find_child("Yes", true, false) != null:
		press("Yes")
	return await _loop(until)


## Continues from the saved run.
func resume(until: int = 31) -> String:
	if not press("Continue"):
		return "stuck"
	return await _loop(until)


func _loop(until: int) -> String:
	for guard in 400:
		await skip_cinematics()
		var sc := screen()
		if sc is CommandScreen:
			if int(Game.state["wave"]) >= until:
				return "stopped"
			await day()
		elif sc is SiegeScreen:
			await siege(sc as SiegeScreen)
		elif sc is EndScreen:
			var e := sc as EndScreen
			note("screen " + e.kind)
			await frames(2)
			check_text(e.kind)
			if e.kind == "briefing":
				check_save("briefing")
				if not press("MoveOut"):
					bad("MOVE OUT missing")
					return "stuck"
				await finale()
			elif e.kind == "gameover":
				if Game.has_save():
					bad("a save is left after the game over")
				return "gameover"
			else:
				if Game.has_save():
					bad("a save is left after the victory")
				return str((e.finale as Dictionary).get("tier", "?")) if e.finale is Dictionary else "?"
		else:
			bad("unexpected screen %s" % sc)
			return "stuck"
	return "stuck"


func frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func skip_cinematics() -> void:
	var guard := 0
	while Cine.is_playing() and guard < 20:
		note("cine " + Cine.current())
		await frames(2)
		Cine.skip()
		await frames(2)
		guard += 1


# ── A day at the command center ────────────────────────────────────

func day() -> void:
	var gs := Game.state
	await frames(2)
	check_state("day %d" % int(gs["day"]))
	check_text("command")
	check_save("day %d" % int(gs["day"]))
	if reload_every > 0 and int(gs["day"]) % reload_every == 0 and int(gs["wave"]) > 1:
		main.call("show_title")
		await frames(1)
		if press("Continue"):
			note("reload")
			await skip_cinematics()
			gs = Game.state
		else:
			bad("no CONTINUE on day %d" % int(gs["day"]))
	(bot as Bot).manage(gs)
	check_state("day %d managed" % int(gs["day"]))
	Game.save_game()
	if Command.can_evac(gs):
		(screen() as CommandScreen).call_evac()
		await skip_cinematics()
		note("evac")
	await sorties()
	var r: Dictionary = gs["resources"]
	days.append({wave = int(gs["wave"]), ammo = int(r["ammo"]), food = int(r["food"]), medicine = int(r["medicine"]), materials = int(r["materials"]),
		sniperAmmo = int(r["sniperAmmo"]), turretAmmo = int(r["turretAmmo"]), wall = float(gs["baseHp"]), alive = Command.alive_count(gs),
		reserve = (gs["reserve"] as Array).size(), kills = int(gs["kills"]), lost = int(gs["soldiersLost"]) + int(gs["civiliansLost"])})
	(screen() as CommandScreen).build()
	if not press("Deploy"):
		# Nobody left to defend the fort: React leaves the player here too.
		bad("DEPLOY refused on day %d (%d alive)" % [int(gs["day"]), Command.alive_count(gs)])
		gs["phase"] = "gameover"
		main.call("_on_siege_ended", "gameover")


func sorties() -> void:
	for n in 4:
		var gs := Game.state
		if (bot as Bot).style["sorties"] > 0 and Volunteers.short_of_men(gs) and Volunteers.askable_civilians(gs).size() > 0 and Quests.sorties_left_today(gs) > 0:
			var v := Command.ask_vols(gs)
			note("volunteers yes" if (v["yes"] as Array).size() else "volunteers refused")
		var party: Array = (bot as Bot).pick_party(gs)
		if party.is_empty():
			return
		var dest: Dictionary = (bot as Bot).pick_dest(gs, party.size())
		if dest.is_empty():
			return
		(screen() as CommandScreen).build()
		if not press("Expedition"):
			bad("EXPEDITION refused with sorties left")
			return
		var ex := screen() as ExpeditionScreen
		for i: int in party:
			ex.toggle_soldier(i)
		for i in ex.dests.size():
			if ex.dests[i]["locId"] == dest["locId"]:
				ex.dest_idx = i
		ex.mags = 3
		ex.build()
		check_text("expedition")
		if not press("Launch"):
			bad("LAUNCH refused: %s" % dest["name"])
			ex.back_requested.emit()
			return
		note("assault" if dest.get("faction", false) else "sortie")
		await sortie(screen() as SortieScreen)
		await frames(1)
		var res := screen() as ExpeditionScreen
		if res == null or res.result.is_empty():
			bad("no result panel after a sortie")
			return
		note("sortie " + str(res.result["outcome"]))
		if res.result.get("compact") is Dictionary:
			note("compact fallen" if res.result["compact"].get("fallen", false) else "compact hostile")
		for q: Dictionary in res.result.get("quests", []):
			note("job " + str(q["id"]) if str(q["id"]).begins_with("s") and str(q["id"]).length() == 2 else "job side")
		check_text("result")
		check_state("after a sortie")
		press("Back")
		await frames(1)


# ── The two action screens ─────────────────────────────────────────

func siege(sc: SiegeScreen) -> void:
	var gs := sc.gs
	sc.frozen = true
	if gs.get("compactRaid", false):
		note("raid")
	elif gs["isHumanWave"]:
		note("hostile wave")
	if gs.get("waveMod") != null:
		note("condition " + str(gs["waveMod"]))
	if gs.get("waveEvent") is Dictionary:
		note("event " + str(gs["waveEvent"]["type"]))
	var steps := 0
	while gs["phase"] == "siege":
		if steps % 60 == 0:
			(bot as Bot).siege(gs)
		Siege.step(gs)
		gs["soundQ"].clear()
		steps += 1
		if draw and steps % FRAME_EVERY == 0:
			await frames(1)
			check_state("siege wave %d" % int(gs["wave"]))
		if steps > 60 * 60 * max_minutes * 2:
			bad("wave %d does not end: %d zombies alive" % [int(gs["wave"]), (gs["zombies"] as Array).filter(func(z: Dictionary) -> bool: return z["state"] != "dead").size()])
			gs["phase"] = "gameover"
	note("wave cleared" if gs["phase"] != "gameover" else "wave lost")
	await frames(2)


func sortie(sc: SortieScreen) -> void:
	sc.frozen = true
	var m := sc.m
	var steps := 0
	while m["state"] == "active":
		if m.get("simNow") == null:
			m["simNow"] = 10000.0
		if m.get("dialog") is Dictionary:
			Mission.resolve_trade(m, sc.gs, "accept")
			note("trade accepted")
			if m.get("dialog") is Dictionary:
				Mission.resolve_trade(m, sc.gs, "refuse")
				note("trade refused")
		(bot as Bot).drive(m, float(m["simNow"]))
		if m.get("inputInteract", false) and m.get("room") == null and Rooms.door_at(m) != null:
			note("room")
		var sdt := Moves.juice_step(m, SortieScreen.STEP)
		if sdt > 0:
			m["simNow"] = float(m["simNow"]) + sdt
			Mission.update_mission(m, float(m["simNow"]), sdt)
			Moves.juice_watch(m)
		m["soundQ"].clear()
		if assist < 1.0:
			for p: Dictionary in Mission.alive_party(m):
				p["hp"] = maxf(float(p["hp"]), assist * 0.0 + (1.0 - assist) * float(p["maxHp"]))
		steps += 1
		if draw and steps % FRAME_EVERY == 0:
			await frames(1)
		if steps > 60 * 60 * max_minutes * 2:
			var s: Dictionary = m["soldier"]
			bad("sortie to %s does not end: %s x=%d d=%d sy=%d %s room=%s W=%d goal=%s" % [m["dest"].get("name", "?"), m["objective"], int(s["x"]), int(Depth.dep(s)), int(Depth.sy(s)), s["state"], m.get("room") != null, int(m["W"]), bot.get("_goal_key")])
			m["state"] = "lost"
			m["endedAt"] = m["simNow"]
	await frames(2)
	check_text("sortie end")
	if sc.campaign.is_empty():
		sc.finalize()


func finale() -> void:
	var sc := screen() as SortieScreen
	if sc == null:
		bad("no finale screen")
		return
	var tries := 0
	for guard in 40:
		await sortie(sc)
		var fail := VaccineCampaign.act_failure(sc.campaign)
		note("act %d %s" % [int(sc.campaign["currentIndex"]) + 1, fail if fail != "" else "won"])
		await frames(2)
		if fail != "" and tries < retries:
			tries += 1
			if not press("RetryBtn"):
				bad("no RETRY after a failed act")
				return
		elif not press("AcceptBtn" if fail != "" else "AdvanceBtn"):
			bad("no button at the end of an act")
			return
		await frames(1)
		if Cine.is_playing() or screen() != sc:
			return
	bad("the finale does not end")


# ── Checks ─────────────────────────────────────────────────────────

const CAPS := {ammo = 999, food = 999, medicine = 999, materials = 999, sniperAmmo = 99, turretAmmo = 999}


func check_state(where: String) -> void:
	var gs := Game.state
	var r: Dictionary = gs["resources"]
	for k: String in r:
		var v: Variant = r[k]
		if not (v is int or v is float) or not is_finite(float(v)) or float(v) < 0 or float(v) != floorf(float(v)):
			bad("%s: resource %s = %s" % [where, k, v])
		elif CAPS.has(k) and float(v) > float(CAPS[k]) + 60:
			bad("%s: %s over its cap (%s)" % [where, k, v])
	var ids := {}
	var alive := 0
	for s: Dictionary in gs["soldiers"]:
		if ids.has(s["id"]):
			bad("%s: two soldiers with id %s" % [where, s["id"]])
		ids[s["id"]] = true
		if s["state"] != "dead":
			alive += 1
			if float(s["hp"]) <= 0 or float(s["hp"]) > float(s["maxHp"]) + 0.01 or not is_finite(float(s["hp"])):
				bad("%s: %s hp %s/%s" % [where, s["name"], s["hp"], s["maxHp"]])
			if int(s["ammo"]) < 0 or int(s["ammo"]) > int(s["maxAmmo"]):
				bad("%s: %s ammo %s/%s (%s)" % [where, s["name"], s["ammo"], s["maxAmmo"], s["weapon"]])
			if gs["phase"] == "management" and s.get("onExpedition", false):
				bad("%s: %s still away" % [where, s["name"]])
	if gs["phase"] == "management" and alive > int(DDifficulty.BALANCE["maxActiveSoldiers"]):
		bad("%s: %d active soldiers" % [where, alive])
	if (gs["reserve"] as Array).size() > int(DDifficulty.BALANCE["maxReserveSoldiers"]):
		bad("%s: %d in reserve" % [where, (gs["reserve"] as Array).size()])
	if float(gs["baseHp"]) > float(gs["baseMaxHp"]) or not is_finite(float(gs["baseHp"])):
		bad("%s: wall %s/%s" % [where, gs["baseHp"], gs["baseMaxHp"]])


## Every text on the screen: no unfilled {placeholder}, no <null>, nan.
func check_text(where: String) -> void:
	screens_checked += 1
	var re := RegEx.create_from_string("\\{\\w+\\}|<null>|\\bnull\\b|\\bnan\\b|\\binf\\b|\\d\\.0\\b|\\[/?(color|b|img|i)\\b|<Object")
	for n: Node in main.find_children("*", "Control", true, false):
		var t := ""
		if n is Label:
			t = (n as Label).text
		elif n is RichTextLabel:
			t = (n as RichTextLabel).get_parsed_text()
		elif n is Button:
			t = (n as Button).text
		if (n as Control).tooltip_text != "":
			t += " " + (n as Control).tooltip_text
		var hit := re.search(t)
		if hit != null:
			bad("%s: text \"%s\"" % [where, t.left(120)])


## The save loads back as the state that was saved.
func check_save(where: String) -> void:
	var gs := Game.state
	Game.save_game()
	var a := Game.snapshot(gs)
	var keep := Game.state
	if not Game.load_game():
		bad("%s: the save does not load" % where)
		return
	var b := Game.snapshot(Game.state)
	Game.state = keep
	for k: String in a:
		if k in ["savedAt", "playMs"]:
			continue
		var x := JSON.stringify(JSON.parse_string(JSON.stringify(a[k])), "", true)
		var y := JSON.stringify(JSON.parse_string(JSON.stringify(b.get(k))), "", true)
		if x != y:
			bad("%s: save field %s changes: %s -> %s" % [where, k, x.left(200), y.left(200)])
