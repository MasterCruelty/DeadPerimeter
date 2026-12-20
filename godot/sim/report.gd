class_name Report
## After-action reports: grades and records (port of the wave part of
## src/expedition/report.js, plus the records store; the sortie and
## finale reports come with those stages and reuse grade_of).
##
## Records ('dp-records' in the React localStorage) live in
## user://records.json.

const GRADE_COL := {S = "#ffd54a", A = "#72bc40", B = "#88ddff", C = "#c8a020"}
const RECORDS_PATH := "user://records.json"

static var records_path: String = RECORDS_PATH


static func grade_of(pts: float) -> String:
	return "S" if pts >= 100 else "A" if pts >= 80 else "B" if pts >= 60 else "C"


static func fmt_time(ms: float) -> String:
	var s := maxi(0, roundi(ms / 1000.0))
	return "%d:%02d" % [s / 60, s % 60]


## Baseline for the end-of-wave report, taken as the wave starts.
static func start_wave_stats(gs: Dictionary) -> Dictionary:
	var last := 0.0
	for s: Dictionary in gs.get("spawnQueue", []):
		last = maxf(last, float(s.get("at", 0)))
	return {
		wave = gs["wave"], wall = gs["baseHp"], kills = int(gs.get("kills", 0)),
		lost = int(gs.get("soldiersLost", 0)) + int(gs.get("civiliansLost", 0)),
		par = last + 45000.0,
	}


static func wave_report(gs: Dictionary) -> Dictionary:
	var s: Dictionary = gs["waveStats"] if gs.get("waveStats") is Dictionary else start_wave_stats(gs)
	var wall_dmg := maxi(0, roundi(float(s["wall"]) - float(gs["baseHp"])))
	var lost := maxi(0, int(gs.get("soldiersLost", 0)) + int(gs.get("civiliansLost", 0)) - int(s["lost"]))
	var time := float(gs.get("waveTime", 0.0))
	var pts := 75.0 \
		+ (15.0 if wall_dmg == 0 else -minf(30.0, (wall_dmg / float(gs.get("baseMaxHp", 300))) * 100.0)) \
		- 15.0 * lost \
		+ (10.0 if time <= float(s["par"]) else 0.0)
	return {
		kind = "wave", wave = gs["wave"], won = true, pts = roundi(pts), grade = grade_of(pts),
		score = maxi(0, roundi(pts * 10)),
		wallDmg = wall_dmg, lost = lost, kills = maxi(0, int(gs.get("kills", 0)) - int(s["kills"])), time = time, par = s["par"],
	}


## Display rows [label, value] of a wave report, translated now.
static func wave_rows(r: Dictionary) -> Array:
	return [
		[I18n.t("Time"), "%s / %s" % [fmt_time(r["time"]), fmt_time(r["par"])]],
		[I18n.t("Wall damage"), ("−%d" % r["wallDmg"]) if r["wallDmg"] else "0"],
		[I18n.t("Soldiers lost"), str(r["lost"])],
		[I18n.t("Kills"), str(r["kills"])],
	]


# ── Records ────────────────────────────────────────────────────────

static func load_records() -> Dictionary:
	if not FileAccess.file_exists(records_path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(records_path))
	return v if v is Dictionary else {}


static func save_records(all: Dictionary) -> void:
	var f := FileAccess.open(records_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all))


## Only a finished run can set a record. Returns {best, isNew}.
static func submit_record(key: String, rep: Dictionary) -> Dictionary:
	if key.is_empty():
		return {}
	var all := load_records()
	var old: Variant = all.get(key)
	if not rep.get("won", false) or (old is Dictionary and float(old["score"]) >= float(rep["score"])):
		return {best = old, isNew = false}
	all[key] = {score = rep["score"], grade = rep["grade"]}
	save_records(all)
	return {best = old, isNew = true}


static func get_record(key: String) -> Variant:
	return load_records().get(key) if not key.is_empty() else null
