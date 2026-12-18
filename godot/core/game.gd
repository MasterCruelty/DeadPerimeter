extends Node
## The current operation (autoload `Game`): the durable run state and its
## save file.
##
## Like the React build, the game saves between waves, never mid-wave,
## and only the durable state (the management-screen state) goes into
## the file. `state` uses the field names of the React game state so the
## systems port over unchanged; the stages that port them add fields.
##
## Save file: user://save.json (IndexedDB in the browser), JSON with a
## format version `v` and `savedAt` (unix ms). A file written by an
## older version is upgraded by migrate(); a newer or broken one is
## ignored, so the title screen just shows no CONTINUE.

signal saved

const SAVE_VERSION := 1
const SAVE_PATH := "user://save.json"

var state: Dictionary = {}
var save_path: String = SAVE_PATH


static func fresh_state() -> Dictionary:
	return {
		day = 1, wave = 1, baseHp = 300, baseMaxHp = 300,
		resources = {food = 80, ammo = 150, medicine = 12, materials = 35, sniperAmmo = 15, turretAmmo = 30},
		soldiers = [
			{id = 1, name = "Alpha", weapon = "rifle", lane = 0, hp = 100, maxHp = 100, state = "idle"},
			{id = 2, name = "Bravo", weapon = "rifle", lane = 1, hp = 100, maxHp = 100, state = "idle"},
			{id = 3, name = "Charlie", weapon = "pistol", lane = 2, hp = 100, maxHp = 100, state = "idle"},
			{id = 4, name = "Delta", weapon = "sniper", lane = 0, hp = 100, maxHp = 100, state = "idle", onRoof = true},
		],
		reserve = [], score = 0, kills = 0,
		playMs = 0, soldiersLost = 0, civiliansLost = 0,
	}


func new_game() -> void:
	state = fresh_state()


func has_save() -> bool:
	return not _read().is_empty()


func save_game() -> bool:
	if state.is_empty():
		return false
	var data := state.duplicate(true)
	data["v"] = SAVE_VERSION
	data["savedAt"] = int(Time.get_unix_time_from_system() * 1000.0)
	# Write next to the save and rename, so a crash mid-write can't leave
	# a half file behind.
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("save failed (%s)" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var err := DirAccess.rename_absolute(tmp, save_path)
	if err != OK:
		push_warning("save failed (%s)" % error_string(err))
		return false
	saved.emit()
	return true


func load_game() -> bool:
	var data := _read()
	if data.is_empty():
		return false
	data.erase("v")
	data.erase("savedAt")
	state = data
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
	return {wave = int(d.get("wave", 1)), day = int(d.get("day", 1)), savedAt = int(d.get("savedAt", 0)), alive = alive, kills = int(d.get("kills", 0))}


func clear_save() -> void:
	for p: String in [save_path, save_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Brings a save written by an older format up to SAVE_VERSION. Returns
## an empty Dictionary when the data can't be used. Add one step per
## version bump: `if v == 1: ...; v = 2`.
static func migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("v", 0))
	if v < 1 or v > SAVE_VERSION:
		return {}
	data["v"] = SAVE_VERSION
	return data


func _read() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK:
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
