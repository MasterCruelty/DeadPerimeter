class_name Profile
## What stays from one run to the next: how far, how many, the daily
## scores, and the starting bonus chosen. user://profile.cfg, with the
## copy in the browser (WebStore).
##
##   best     highest campaign wave cleared (30 at most)
##   endless  highest wave cleared in endless mode
##   wins, kills, quiet (silent kills), daily (challenges finished)
##   medals   {id: 1}, the challenges done (data/d_medals.gd)
##   drill    {part: true}, the lessons already given (ui/drill.gd)
##   scores   {date: best score}, the last KEEP days
##   bonus    id of the bonus new runs start with, "" for none

const PATH := "user://profile.cfg"
const COUNTS := ["best", "endless", "wins", "kills", "quiet", "daily"]
const KEEP := 14

static var path: String = PATH
static var _d: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		load_from(path)
	return _d


static func load_from(p: String) -> void:
	path = p
	WebStore.restore(p)
	_d = {scores = {}, bonus = "", medals = {}, drill = {}}
	var cfg := ConfigFile.new()
	var ok := cfg.load(p) == OK
	for k: String in COUNTS:
		_d[k] = maxi(0, int(cfg.get_value("profile", k, 0))) if ok else 0
	if ok:
		var s: Variant = cfg.get_value("profile", "scores", {})
		_d["scores"] = s if s is Dictionary else {}
		for k: String in ["medals", "drill"]:
			var v: Variant = cfg.get_value("profile", k, {})
			_d[k] = v if v is Dictionary else {}
		_d["bonus"] = str(cfg.get_value("profile", "bonus", ""))


static func save() -> void:
	var cfg := ConfigFile.new()
	for k: String in data():
		cfg.set_value("profile", k, _d[k])
	if cfg.save(path) == OK:
		WebStore.keep(path)


static func medals() -> Dictionary:
	return data()["medals"]


static func count(k: String) -> int:
	if k == "medals":
		return medals().size()
	return int(data()[k])


static func add(k: String, n: int) -> void:
	data()[k] = count(k) + n


static func top(k: String, n: int) -> void:
	data()[k] = maxi(count(k), n)


static func top_daily(date: String, score: int) -> void:
	var s: Dictionary = data()["scores"]
	s[date] = maxi(int(s.get(date, 0)), score)
	var days := s.keys()
	days.sort()
	while days.size() > KEEP:
		s.erase(days.pop_front())


static func daily_score(date: String) -> int:
	return int((data()["scores"] as Dictionary).get(date, 0))


static func has_bonus(id: String) -> bool:
	for k: String in DModes.BONUSES[id]["need"]:
		if count(k) < int(DModes.BONUSES[id]["need"][k]):
			return false
	return true


static func unlocked() -> Array:
	return DModes.BONUSES.keys().map(func(k: Variant) -> String: return str(k)).filter(has_bonus)


static func endless_open() -> bool:
	return count("best") >= DModes.ENDLESS_FROM


## The bonus of the next run, "" when none is chosen.
static func bonus() -> String:
	var id: String = data()["bonus"]
	return id if DModes.BONUSES.has(id) and has_bonus(id) else ""


static func choose_bonus(id: String) -> void:
	data()["bonus"] = id
	save()
