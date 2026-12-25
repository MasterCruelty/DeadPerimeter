extends Node
## The current operation (autoload `Game`): the run state and its save
## file (port of src/entities/persistence.js).
##
## `state` is the React game state `gs`, field for field, so the systems
## port over unchanged. Like the React build the game saves between
## waves, never mid-wave, and only the durable fields go into the file:
## the save is the React save object (persistence.js saveGame, format
## v3), so a save carried over from the React build loads as is.
##
## Save file: user://save.json (in the browser with a copy written at
## once, WebStore). A file of an older Godot format is upgraded by
## migrate(); a newer or broken one is ignored, so the title screen just shows no CONTINUE.
##
## Moving over from the React build: on the web, when there is no Godot
## save yet, the React save in the page's localStorage (same origin:
## the React build is served at the site root, this one under /godot/)
## is imported once, with the records (ReactImport).

signal saved

## The React save format this file holds (persistence.js `v`).
const SAVE_VERSION := 3
## The choices between waves (DayEvents), as they are in the state.
const EVENT_KEYS := ["dayEvent", "eventLater", "eventsPast", "dayNews"]
const SAVE_PATH := "user://save.json"

var state: Dictionary = {}
var save_path: String = SAVE_PATH
var slot: String = "campaign"


func _ready() -> void:
	for id: String in DModes.MODES:
		slot = id
		WebStore.restore(file())
	slot = "campaign"
	WebStore.restore(Report.RECORDS_PATH)
	ReactImport.import_save(save_path)


## A new run with the squad armed (newGame in DeadPerimeter.jsx).
func new_game() -> void:
	state = Ent.mk_gs()
	state["phase"] = "management"
	state["difficulty"] = Settings.difficulty
	for s: Dictionary in state["soldiers"]:
		var w: Dictionary = DWeapons.WPN[s["weapon"]]
		s["ammo"] = int(w["ammo"])
		state["resources"]["ammo"] = int(state["resources"]["ammo"]) - int(w["ammoCost"])
	DRoles.assign(state)
	Radio.clear_radio_log()


## The legacy stage-1 state shape (kept for older tests and tools).
static func fresh_state() -> Dictionary:
	var gs := Ent.mk_gs()
	return restore(snapshot(gs))


## Endless mode and the daily challenge have saves of their own, beside
## the campaign's (save_path).
func file() -> String:
	return save_path if slot == "campaign" else "%s_%s.json" % [save_path.trim_suffix(".json"), slot]


func use_slot(id: String) -> void:
	slot = id


func has_save() -> bool:
	return not _read().is_empty()


func save_game() -> bool:
	if state.is_empty():
		return false
	var data := snapshot(state)
	# The live session's time goes into playMs; the next one starts now.
	state["playMs"] = data["playMs"]
	state["startedAt"] = _now_ms()
	var tmp := file() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("save failed (%s)" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var err := DirAccess.rename_absolute(tmp, file())
	if err != OK:
		push_warning("save failed (%s)" % error_string(err))
		return false
	WebStore.keep(file())
	saved.emit()
	return true


func load_game() -> bool:
	var data := _read()
	if data.is_empty():
		return false
	state = restore(data)
	Radio.clear_radio_log()
	return true


## Header of the save for the title screen, empty when there is none:
## {wave, day, savedAt, alive, kills}.
func peek_save() -> Dictionary:
	var d := _read()
	if d.is_empty():
		return {}
	var alive := 0
	for s: Variant in d.get("soldiers", []):
		if s is Dictionary and s.get("state") != "dead":
			alive += 1
	var run: Dictionary = d["run"] if d.get("run") is Dictionary else {}
	return {date = str(run.get("date", "")), difficulty = d.get("difficulty", "normal"), wave = int(d.get("wave", 1)), day = int(d.get("day", 1)), savedAt = int(d.get("savedAt", 0)), alive = alive, kills = int(d.get("kills", 0))}


func clear_save() -> void:
	for p: String in [file(), file() + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	WebStore.drop(file())


static func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


## The save object of a game state (saveGame in persistence.js).
static func snapshot(gs: Dictionary) -> Dictionary:
	var sols := []
	for s: Dictionary in gs["soldiers"]:
		var o := {
			id = s["id"], name = s["name"], weapon = s["weapon"], destX = s.get("destX"),
			lane = s["lane"], x = s["x"], hp = s["hp"], maxHp = s["maxHp"],
			ammo = s["ammo"], maxAmmo = s["maxAmmo"],
			state = "dead" if s["state"] == "dead" else "idle",
			facing = s.get("facing", 1),
			civilian = bool(s.get("civilian", false)), veteran = bool(s.get("veteran", false)),
		}
		if s.get("volunteer", false):
			o["volunteer"] = true
		if s.get("lookId") != null:
			o["lookId"] = s["lookId"]
		if s.has("role"):
			o["role"] = s["role"]
		if s.has("morale"):
			o["morale"] = s["morale"]
		o["kind"] = s.get("kind")
		o["onRoof"] = bool(s.get("onRoof", false))
		o["upgrades"] = (s.get("upgrades", {}) as Dictionary).duplicate(true) if s.get("upgrades") is Dictionary else {}
		o["xp"] = s.get("xp", 0) if s.get("xp") else 0
		o["level"] = s.get("level", 1) if s.get("level") else 1
		o["skillPts"] = s.get("skillPts", 0) if s.get("skillPts") else 0
		o["skills"] = (s["skills"] as Dictionary).duplicate(true) if s.get("skills") is Dictionary else {}
		o["melee"] = (s["melee"] as Dictionary).duplicate(true) if s.get("melee") is Dictionary else null
		sols.append(o)
	var reserve := []
	for r: Dictionary in gs.get("reserve", []):
		var e := {name = r["name"], weapon = r["weapon"], civilian = bool(r.get("civilian", false)), veteran = bool(r.get("veteran", false))}
		if r.get("volunteer", false):
			e["volunteer"] = true
		if r.get("lookId") != null:
			e["lookId"] = r["lookId"]
		if r.has("role"):
			e["role"] = r["role"]
		if r.has("morale"):
			e["morale"] = r["morale"]
		e["hp"] = r["hp"] if r.get("hp") != null else 100
		reserve.append(e)
	var res: Dictionary = gs.get("research", {}) if gs.get("research") is Dictionary else {}
	var data := {
		v = SAVE_VERSION, savedAt = _now_ms(),
		day = gs["day"], wave = gs["wave"],
		baseHp = gs["baseHp"], baseMaxHp = gs["baseMaxHp"],
		resources = (gs["resources"] as Dictionary).duplicate(),
		soldiers = sols,
		armory = _dup(gs.get("armory")),
		barricades = (gs.get("barricades", []) as Array).map(func(b: Dictionary) -> Dictionary: return {id = b["id"], x = b["x"], hp = b["hp"], maxHp = b["maxHp"]}),
		turrets = (gs.get("turrets", []) as Array).map(func(t: Dictionary) -> Dictionary: return {id = t["id"], x = t["x"], lane = t["lane"]}),
		score = gs["score"], kills = gs["kills"],
		reserve = reserve,
		expeditionsToday = gs.get("expeditionsToday", 0) if gs.get("expeditionsToday") else 0,
		lastEvacWave = gs.get("lastEvacWave", -10) if gs.get("lastEvacWave") != null else -10,
		lastRichCrate = gs.get("lastRichCrate", -9) if gs.get("lastRichCrate") != null else -9,
		lastFoodReport = _dup(gs.get("lastFoodReport")),
		lastWaveReport = _dup(gs.get("lastWaveReport")),
		transmissionsDone = (gs["transmissionsDone"] as Array).duplicate() if gs.get("transmissionsDone") is Array else [],
		# Not in the React save, where closing the page during the
		# transmission lost its supply drop.
		pendingTransmission = gs.get("pendingTransmission"),
		lastSupplyDrop = _dup(gs.get("lastSupplyDrop")),
		lastConvoy = _dup(gs.get("lastConvoy")),
		city = _dup(gs.get("city")),
		quests = _dup(gs.get("quests")),
		compact = _dup(gs.get("compact")),
	}
	if gs.has("nextWaveMod"):
		data["nextWaveMod"] = gs["nextWaveMod"]
	data["usedNames"] = (gs.get("usedNames", []) as Array).duplicate()
	data["workbench"] = {built = bool((gs.get("workbench", {}) as Dictionary).get("built", false))}
	data["researchLab"] = {built = bool((gs.get("researchLab", {}) as Dictionary).get("built", false))}
	data["fort"] = (gs["fort"] as Dictionary).duplicate() if gs.get("fort") is Dictionary else {}
	data["difficulty"] = gs.get("difficulty", "normal")
	for k: String in EVENT_KEYS:
		data[k] = _dup(gs.get(k))
	data["run"] = _dup(RunModes.of(gs))
	data["traps"] = Traps.list(gs).map(func(t: Dictionary) -> Dictionary: return {id = t["id"], kind = t["kind"], x = t["x"], hp = t["hp"]})
	data["bonds"] = _dup(Bonds.book(gs))
	data["bondNews"] = _dup(gs.get("bondNews", []))
	data["research"] = {
		activeId = res.get("activeId"), progress = res.get("progress", 0) if res.get("progress") != null else 0,
		completed = (res["completed"] as Array).duplicate() if res.get("completed") is Array else [],
	}
	var started: int = gs.get("startedAt", _now_ms()) if gs.get("startedAt") else _now_ms()
	data["playMs"] = int(gs.get("playMs", 0)) + maxi(0, _now_ms() - started)
	data["soldiersLost"] = gs.get("soldiersLost", 0) if gs.get("soldiersLost") else 0
	data["civiliansLost"] = gs.get("civiliansLost", 0) if gs.get("civiliansLost") else 0
	return data


static func _dup(v: Variant) -> Variant:
	if v is Dictionary:
		return (v as Dictionary).duplicate(true)
	if v is Array:
		return (v as Array).duplicate(true)
	return v


## A game state from a save object (loadGame in persistence.js): the
## fields it holds over a fresh state, phase "management".
static func restore(data: Dictionary) -> Dictionary:
	var gs := Ent.mk_gs()
	gs["day"] = data.get("day", 1)
	gs["wave"] = data.get("wave", 1)
	gs["baseHp"] = data.get("baseHp", gs["baseHp"])
	gs["baseMaxHp"] = data.get("baseMaxHp", gs["baseMaxHp"])
	(gs["resources"] as Dictionary).merge(data.get("resources", {}), true)
	var max_id := 0
	var sols := []
	for s: Dictionary in data.get("soldiers", []):
		var civilian := bool(s.get("civilian", false))
		var veteran := bool(s.get("veteran", false))
		var kind: String = s["kind"] if s.get("kind") else ("civilian" if civilian else "veteran" if veteran else "recruit")
		var o := {
			id = s["id"], name = s["name"], weapon = s["weapon"], destX = s.get("destX"),
			lane = s.get("lane", 0), x = s.get("x", World.WX + 20), hp = s["hp"], maxHp = s["maxHp"],
			ammo = s.get("ammo", 0), maxAmmo = s.get("maxAmmo", DWeapons.WPN[s["weapon"]]["ammo"]),
			state = s.get("state", "idle"), facing = s.get("facing", 1),
			civilian = civilian, veteran = veteran, kind = kind,
		}
		if civilian and s.get("volunteer", false):
			o["volunteer"] = true
		if s.get("lookId") != null:
			o["lookId"] = s["lookId"]
		if DRoles.ROLES.has(s.get("role", "")):
			o["role"] = s["role"]
		if s.get("morale") != null:
			o["morale"] = float(s["morale"])
		o.merge({
			onRoof = bool(s.get("onRoof", false)),
			lastShot = 0.0, reloadStart = 0.0, shootAt = 0.0, knifeTimer = 0.0, recoil = 0.0,
			walkPhase = Rng.rand() * TAU, hurtTimer = 0.0, reloadTriggered = false, onExpedition = false,
			upgrades = (s["upgrades"] as Dictionary).duplicate(true) if s.get("upgrades") is Dictionary else {},
			xp = s.get("xp", 0) if s.get("xp") else 0, level = s.get("level", 1) if s.get("level") else 1,
			skillPts = s.get("skillPts", 0) if s.get("skillPts") else 0,
			skills = (s["skills"] as Dictionary).duplicate(true) if s.get("skills") is Dictionary else {},
			melee = (s["melee"] as Dictionary).duplicate(true) if s.get("melee") is Dictionary else null,
		})
		o["voicePitch"] = Ent.pick_voice_pitch(o["name"], kind)
		max_id = maxi(max_id, int(o["id"]))
		sols.append(o)
	gs["soldiers"] = sols
	if data.get("armory") is Dictionary:
		gs["armory"] = data["armory"]
	gs["barricades"] = (data.get("barricades", []) as Array).map(func(b: Dictionary) -> Dictionary: return b.duplicate())
	gs["turrets"] = (data.get("turrets", []) as Array).map(func(t: Dictionary) -> Dictionary:
		var o := t.duplicate()
		o["lastShot"] = 0.0
		if not o.has("y"):
			o["y"] = float(World.GY - 50)
		return o)
	gs["traps"] = (data["traps"] as Array).filter(func(t: Dictionary) -> bool: return DTraps.TRAPS.has(t.get("kind"))).map(func(t: Dictionary) -> Dictionary: return t.duplicate()) if data.get("traps") is Array else []
	gs["bonds"] = (data["bonds"] as Dictionary).duplicate() if data.get("bonds") is Dictionary else {}
	gs["bondNews"] = (data["bondNews"] as Array).duplicate(true) if data.get("bondNews") is Array else []
	for list: String in ["barricades", "turrets", "traps"]:
		for e: Dictionary in gs[list]:
			max_id = maxi(max_id, int(e.get("id", 0)))
	Rng.bump_uid(max_id)
	gs["score"] = data.get("score", 0) if data.get("score") else 0
	gs["kills"] = data.get("kills", 0) if data.get("kills") else 0
	gs["reserve"] = (data.get("reserve", []) as Array).map(func(r: Dictionary) -> Dictionary: return r.duplicate())
	gs["expeditionsToday"] = data.get("expeditionsToday", 0) if data.get("expeditionsToday") else 0
	gs["lastEvacWave"] = data.get("lastEvacWave", -10) if data.get("lastEvacWave") != null else -10
	gs["lastRichCrate"] = data.get("lastRichCrate", -9) if data.get("lastRichCrate") != null else -9
	for k: String in ["lastFoodReport", "lastWaveReport", "lastSupplyDrop", "lastConvoy"]:
		gs[k] = data.get(k) if data.get(k) else null
	gs["transmissionsDone"] = (data["transmissionsDone"] as Array).duplicate() if data.get("transmissionsDone") is Array else []
	var pend: Variant = data.get("pendingTransmission")
	if pend != null and not (gs["transmissionsDone"] as Array).has(pend):
		gs["pendingTransmission"] = pend
	if data.get("city") is Dictionary and (data["city"] as Dictionary).get("locs") is Dictionary:
		gs["city"] = data["city"]
	if data.get("quests") is Dictionary:
		gs["quests"] = data["quests"]
	if data.get("compact") is Dictionary:
		gs["compact"] = data["compact"]
	if data.has("nextWaveMod"):
		gs["nextWaveMod"] = data["nextWaveMod"]
	gs["usedNames"] = (data.get("usedNames", []) as Array).duplicate()
	gs["workbench"] = {built = bool((data.get("workbench", {}) as Dictionary).get("built", false)) if data.get("workbench") is Dictionary else false}
	gs["researchLab"] = {built = bool((data.get("researchLab", {}) as Dictionary).get("built", false)) if data.get("researchLab") is Dictionary else false}
	gs["fort"] = (data["fort"] as Dictionary).duplicate() if data.get("fort") is Dictionary else {}
	gs["difficulty"] = data["difficulty"] if DDifficulty.LEVELS.has(data.get("difficulty")) else "normal"
	var ev: Variant = data.get("dayEvent")
	if data.get("run") is Dictionary:
		RunModes.of(gs).merge((data["run"] as Dictionary).duplicate(true), true)
		gs["run"]["twists"] = (gs["run"]["twists"] as Array).filter(func(id: String) -> bool: return DModes.TWISTS.has(id))
	gs["dayEvent"] = ev if ev is Dictionary and DEvents.EVENTS.has(ev.get("id")) else null
	for k: String in ["eventLater", "eventsPast", "dayNews"]:
		gs[k] = (data[k] as Array).duplicate(true) if data.get(k) is Array else []
	gs["eventLater"] = (gs["eventLater"] as Array).filter(func(l: Dictionary) -> bool: return DEvents.EVENTS.has(l.get("id")))
	var res: Dictionary = data["research"] if data.get("research") is Dictionary else {}
	gs["research"] = {
		activeId = res.get("activeId"), progress = res.get("progress", 0) if res.get("progress") != null else 0,
		completed = (res["completed"] as Array).duplicate() if res.get("completed") is Array else [],
	}
	gs["playMs"] = data.get("playMs", 0) if data.get("playMs") else 0
	gs["startedAt"] = _now_ms()
	gs["soldiersLost"] = data.get("soldiersLost", 0) if data.get("soldiersLost") else 0
	gs["civiliansLost"] = data.get("civiliansLost", 0) if data.get("civiliansLost") else 0
	DRoles.assign(gs)
	# Saved after wave 30 was cleared: the vaccine briefing.
	gs["phase"] = "vaccine-briefing" if int(gs["wave"]) > RunModes.last_wave(gs) else "management"
	return gs


## Brings a save written by an older format up to SAVE_VERSION. Returns
## an empty Dictionary when the data can't be used. v1 was the Godot
## stage-1 shape (a subset of the React fields): it loads through
## restore() like a React save, which fills what it lacks.
static func migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("v", 0))
	if v == 1:
		v = 3
	if v != SAVE_VERSION:
		return {}
	data["v"] = SAVE_VERSION
	return data


func _read() -> Dictionary:
	if not FileAccess.file_exists(file()):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file())) != OK:
		return {}
	var parsed: Variant = json.data
	if not (parsed is Dictionary):
		return {}
	var data := migrate(parsed)
	# JSON has one number type: keep whole numbers as ints, as saved.
	return _ints(data) as Dictionary


static func _ints(v: Variant) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 9.0e15:
		return int(v)
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _ints(v[k])
		return out
	if v is Array:
		return (v as Array).map(_ints)
	return v
