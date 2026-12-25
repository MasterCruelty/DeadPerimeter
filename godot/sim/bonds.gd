class_name Bonds
## Who has fought beside whom, and how they are holding up.
##
##   gs.bonds   {"a|b": waves and sorties done together} by look id, the
##              one number a soldier keeps through the reserve
##   s.morale   0..100, REST when nothing has happened
##
## Mates close to each other in the siege, or on the same sortie, hit
## harder; high or low morale moves damage and reload a little.

const REST := 60.0
const FRIEND := 4
const BROTHER := 10
const MUL := [1.0, 1.05, 1.1]
const NEAR := 170.0
const HIGH := 80.0
const LOW := 30.0

const NAMES := ["", "MATES", "BROTHERS IN ARMS"]


static func key(a: Dictionary, b: Dictionary) -> String:
	var i := id_of(a)
	var j := id_of(b)
	return "%d|%d" % [mini(i, j), maxi(i, j)]


static func id_of(s: Dictionary) -> int:
	for k: String in ["lookId", "origId", "id"]:
		if s.get(k):
			return int(s[k])
	return 0


static func book(gs: Dictionary) -> Dictionary:
	if not (gs.get("bonds") is Dictionary):
		gs["bonds"] = {}
	return gs["bonds"]


static func tier_of(n: int) -> int:
	return 2 if n >= BROTHER else 1 if n >= FRIEND else 0


static func tier(gs: Dictionary, a: Dictionary, b: Dictionary) -> int:
	return tier_of(int(book(gs).get(key(a, b), 0)))


static func morale(s: Dictionary) -> float:
	return float(s.get("morale", REST))


static func shift(s: Dictionary, by: float) -> void:
	s["morale"] = clampf(morale(s) + by, 0.0, 100.0)


static func _active(gs: Dictionary) -> Array:
	return (gs["soldiers"] as Array).filter(func(s: Dictionary) -> bool: return s["state"] != "dead")


## `men` came through something together, worth `n`. Returns the pairs
## that grew closer: [[name, name, tier], …].
static func together(gs: Dictionary, men: Array, n: int = 1) -> Array:
	var b := book(gs)
	var out := []
	for i in men.size():
		for j in range(i + 1, men.size()):
			if id_of(men[i]) == id_of(men[j]):
				continue
			var k := key(men[i], men[j])
			var was := tier_of(int(b.get(k, 0)))
			b[k] = int(b.get(k, 0)) + n
			if tier_of(int(b[k])) > was:
				out.append([men[i]["name"], men[j]["name"], tier_of(int(b[k]))])
	return out


## The best mate alive of `s`: [soldier, tier], or [] without one.
static func mate(gs: Dictionary, s: Dictionary) -> Array:
	var best := []
	var top := 0
	for o: Dictionary in _active(gs):
		if o["id"] == s["id"]:
			continue
		var n := int(book(gs).get(key(s, o), 0))
		if n > top and tier_of(n) > 0:
			top = n
			best = [o, tier_of(n)]
	return best


## Bond and morale on the damage of `s`, with the mates in `others`.
static func dmg_mul(gs: Dictionary, s: Dictionary, others: Array, near: float = NEAR) -> float:
	var t := 0
	if not book(gs).is_empty():
		for o: Dictionary in others:
			if o["id"] != s["id"] and o["state"] != "dead" and absf(float(o["x"]) - float(s["x"])) <= near:
				t = maxi(t, tier(gs, s, o))
	return float(MUL[t]) * morale_mul(s)


static func morale_mul(s: Dictionary) -> float:
	var m := morale(s)
	return 1.05 if m >= HIGH else 0.9 if m <= LOW else 1.0


static func reload_mul(s: Dictionary) -> float:
	var m := morale(s)
	return 0.95 if m >= HIGH else 1.12 if m <= LOW else 1.0


## Someone died: it weighs on everybody, and most on the mates.
static func on_death(gs: Dictionary, victim: Dictionary) -> void:
	for s: Dictionary in _active(gs) + (gs.get("reserve", []) as Array):
		if s.get("id") != victim.get("id") or not s.has("id"):
			var t := tier(gs, s, victim)
			shift(s, [-7.0, -16.0, -28.0][t])


## The wave is over: they fought it together.
static func wave_over(gs: Dictionary) -> void:
	var men := _active(gs).filter(func(s: Dictionary) -> bool: return not s.get("onExpedition", false))
	var news := together(gs, men)
	var rep: Dictionary = gs["lastWaveReport"] if gs.get("lastWaveReport") is Dictionary else {}
	for s: Dictionary in men:
		shift(s, 4.0 if int(rep.get("wallDmg", 0)) == 0 and int(rep.get("lost", 0)) == 0 else 2.0)
	gs["bondNews"] = news


## A sortie leaves: each one carries morale and the closest bond in the
## party on the damage and the reload.
static func arm(gs: Dictionary, m: Dictionary) -> void:
	m["legs"] = true
	var party: Array = [m["soldier"]] + (m["followers"] as Array)
	for s: Dictionary in party:
		for o: Dictionary in gs["soldiers"]:
			if o["id"] == s["origId"] and o.has("morale"):
				s["morale"] = o["morale"]
		s["dmgMul"] = float(s.get("dmgMul", 1.0)) * dmg_mul(gs, s, party, INF)
		s["rlMul"] = float(s.get("rlMul", 1.0)) * reload_mul(s)


## Back from a sortie: worth two waves, and a man lost out there weighs
## through on_death. `party` are the mission's copies (origId).
static func after_sortie(gs: Dictionary, party: Array, won: bool) -> void:
	var home := _active(gs).filter(func(s: Dictionary) -> bool:
		return party.any(func(p: Dictionary) -> bool: return p["origId"] == s["id"] and float(p["hp"]) > 0.0))
	gs["bondNews"] = (gs.get("bondNews", []) as Array) + together(gs, home, 2)
	for s: Dictionary in home:
		shift(s, 6.0 if won else -4.0)


## The night: back towards REST, down for whoever went to bed hungry.
static func night(gs: Dictionary) -> void:
	var food: Variant = gs.get("lastFoodReport")
	var hungry: bool = food is Dictionary and int(food.get("hungry", 0)) > 0
	for s: Dictionary in _active(gs) + (gs.get("reserve", []) as Array):
		if s.has("morale"):
			s["morale"] = move_toward(float(s["morale"]), REST, 1.0 if float(s["morale"]) > REST else 5.0)
		if hungry:
			shift(s, -9.0)


static func word(s: Dictionary) -> String:
	var m := morale(s)
	return "HIGH SPIRITS" if m >= HIGH else "SHAKEN" if m <= LOW else "STEADY"
