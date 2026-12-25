class_name RunModes
## Campaign, endless mode and the daily challenge. A run knows its own in
##
##   gs.run  {mode, date, twists, bonus, counted, news}
##
## `sky` picks the rain and snow of its days (render/weather.gd).
## `counted` are the kills already in the profile, `news` the bonuses
## earned since the last morning (ids, for the command center).

const NONE := 1000000


static func of(gs: Dictionary) -> Dictionary:
	if not (gs.get("run") is Dictionary):
		gs["run"] = {mode = "campaign", date = "", twists = [], bonus = "", counted = 0, news = []}
	return gs["run"]


static func mode(gs: Dictionary) -> String:
	var r: Variant = gs.get("run")
	return str(r.get("mode", "campaign")) if r is Dictionary else "campaign"


## The wave that ends the run, NONE in endless mode.
static func last_wave(gs: Dictionary) -> int:
	match mode(gs):
		"endless": return NONE
		"daily": return DModes.DAILY_WAVES
	return int(DDifficulty.BALANCE["maxWaves"])


## "30" or "∞", for "WAVE n/30".
static func last_text(gs: Dictionary) -> String:
	var n := last_wave(gs)
	return "∞" if n == NONE else str(n)


## How many waves a dial shows.
static func dial(gs: Dictionary) -> int:
	return mini(last_wave(gs), maxi(30, ceili(int(gs["wave"]) / 10.0) * 10))


static func today() -> String:
	return Time.get_date_string_from_system(true)


## "25/12" (day first) or "12/25" (month first, in English).
static func date_text(date: String) -> String:
	var p := date.split("-")
	return date if p.size() < 3 else I18n.t("{m}/{d}", {d = p[2], m = p[1]})


## The rules of a day: two that hurt and one that helps, by the date alone.
static func twists_of(date: String) -> Array:
	var g := Rng.Mulberry.new(hash("dead-perimeter|" + date) & 0x7FFFFFFF)
	var out := []
	for bad: bool in [true, true, false]:
		var pool := DModes.TWISTS.keys().map(func(k: Variant) -> String: return str(k)).filter(func(id: String) -> bool:
			var t: Dictionary = DModes.TWISTS[id]
			return t["bad"] == bad and not out.has(id) and not (t.has("weather") and out.any(func(o: String) -> bool: return DModes.TWISTS[o].has("weather"))))
		out.append(pool[int(g.next() * pool.size())])
	return out


## A run just made (Game.new_game) becomes one of `id`.
static func setup(gs: Dictionary, id: String, bonus: String = "", date: String = "") -> void:
	var r := of(gs)
	r["mode"] = id
	r["sky"] = randi() % 100000
	if id == "daily":
		r["date"] = date if date != "" else today()
		r["twists"] = twists_of(r["date"])
		gs["difficulty"] = "normal"
		for t: String in r["twists"]:
			_twist(gs, t)
	elif DModes.BONUSES.has(bonus):
		r["bonus"] = bonus
		_bonus(gs, bonus)


static func _twist(gs: Dictionary, id: String) -> void:
	var res: Dictionary = gs["resources"]
	var t: Dictionary = DModes.TWISTS[id]
	for k: String in t.get("res", {}):
		res[k] = roundi(int(res[k]) * float(t["res"][k]))
	match id:
		"short":
			gs["soldiers"] = (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["name"] != "Charlie")
		"veterans":
			for s: Dictionary in gs["soldiers"]:
				while int(s.get("level", 1)) < 3:
					DProgression.add_xp(s, 20)
		"walls":
			_wall(gs, 100.0)
		"guns":
			_turret(gs, 0)
			_turret(gs, 1)
			res["turretAmmo"] = maxi(100, int(res.get("turretAmmo", 0)))


static func _bonus(gs: Dictionary, id: String) -> void:
	var res: Dictionary = gs["resources"]
	var b: Dictionary = DModes.BONUSES[id]
	for k: String in b.get("res", {}):
		res[k] = int(res.get(k, 0)) + int(b["res"][k])
	match id:
		"knives":
			for s: Dictionary in gs["soldiers"]:
				s["melee"] = {type = "machete", dur = int(DWeapons.MELEE["machete"]["dur"])}
		"recruit":
			MissionFinish._push_recruit(gs, "veteran")
		"workshop":
			gs["workbench"] = {built = true}
			gs["researchLab"] = {built = true}
		"wall":
			_wall(gs, 70.0)
		"turret":
			_turret(gs, 0)
		"traps":
			for t: Array in [["wire", 430.0], ["mine", 520.0], ["spikes", 600.0], ["mine", 690.0]]:
				Traps.add(gs, t[0], t[1])
		"drilled":
			for s: Dictionary in gs["soldiers"]:
				DProgression.add_xp(s, DProgression.xp_for_level(2))
				s["morale"] = 90.0
		"gunsmith":
			gs["fort"]["guns"] = 1


static func _wall(gs: Dictionary, hp: float) -> void:
	gs["baseMaxHp"] = float(gs["baseMaxHp"]) + hp
	gs["baseHp"] = float(gs["baseHp"]) + hp


static func _turret(gs: Dictionary, i: int) -> void:
	gs["turrets"].append(Ent.mk_turret((gs["turrets"] as Array).size(), 200.0 + i * 70.0))


## The next wave's condition: rolled, unless the day has its own.
static func roll_weather(gs: Dictionary) -> Variant:
	var human := DHumans.is_human_wave_number(gs["wave"])
	var rolled: Variant = DWaveMods.roll_wave_mod(gs["wave"], human, gs.get("waveMod"), last_wave(gs) if mode(gs) == "endless" else int(DDifficulty.BALANCE["maxWaves"]))
	for id: String in of(gs)["twists"]:
		if DModes.TWISTS[id].has("weather"):
			return DModes.TWISTS[id]["weather"]
	return rolled


## From the end of the campaign back to the wall.
static func go_endless(gs: Dictionary) -> void:
	of(gs)["mode"] = "endless"
	Siege.next_day(gs)


## The wave of `gs` is over (or the run is): the profile takes note.
static func note(gs: Dictionary, won: bool = false) -> void:
	var r := of(gs)
	var cleared := int(gs["wave"]) - 1
	var m := mode(gs)
	var before := Profile.unlocked()
	Profile.add("kills", maxi(0, int(gs.get("kills", 0)) - int(r.get("counted", 0))))
	r["counted"] = int(gs.get("kills", 0))
	Profile.add("quiet", int(r.get("quiet", 0)))
	r["quiet"] = 0
	if m == "daily":
		Profile.top_daily(r["date"], int(gs.get("score", 0)))
		if won:
			Profile.add("daily", 1)
	else:
		Profile.top("best", mini(30, cleared))
		if m == "endless":
			Profile.top("endless", cleared)
		elif won:
			Profile.add("wins", 1)
	r["news"] = (r.get("opened", []) as Array) + Profile.unlocked().filter(func(id: String) -> bool: return not before.has(id))
	r.erase("opened")
	Profile.save()
