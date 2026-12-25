class_name Volunteers
## Civilian volunteers (port of src/update/volunteers.js). Civilians in
## the squad man the wall but are not sent on sorties: they are waiting
## for the helicopter. When the fort is short of men the player can ask
## them to step up; a volunteer stays one for good (soldier.volunteer,
## saved with the game).


## Small string hash with a final mix, so "name" and "name|day" land far
## apart (32-bit integer arithmetic as the JS `| 0`, `>>>` and Math.imul).
static func hash01(s: String) -> float:
	var h := 0
	for i in s.length():
		h = (h * 31 + s.unicode_at(i)) & 0xFFFFFFFF
	h ^= h >> 16
	h = (h * 0x45d9f3b) & 0xFFFFFFFF
	h ^= h >> 16
	return float(h) / 4294967296.0


static func sortie_ready(s: Dictionary) -> bool:
	return not s.get("civilian", false) or bool(s.get("volunteer", false))


## People who could go on a sortie today: alive, at the fort, and not a
## civilian waiting for evac.
static func able_for_sortie(gs: Dictionary) -> Array:
	return (gs.get("soldiers", []) as Array).filter(func(s: Dictionary) -> bool:
		return s["state"] != "dead" and not s.get("onExpedition", false) and sortie_ready(s))


## Civilians in the squad who could be asked (the reserve is not: those
## are queued for the helicopter).
static func askable_civilians(gs: Dictionary) -> Array:
	return (gs.get("soldiers", []) as Array).filter(func(s: Dictionary) -> bool:
		return s["state"] != "dead" and not s.get("onExpedition", false) and s.get("civilian", false) and not s.get("volunteer", false))


static func short_of_men(gs: Dictionary) -> bool:
	return able_for_sortie(gs).size() < int(DDifficulty.BALANCE["volunteerMinAble"])


## Willingness is a fixed trait per person (25-75%); the roll is seeded
## by name and day, so asking twice in a day gets the same answer.
static func willingness(s: Dictionary) -> float:
	return 0.25 + 0.5 * hash01("will|%s" % s["name"])


static func ask_volunteers(gs: Dictionary) -> Dictionary:
	var yes := []
	var no := []
	for s: Dictionary in askable_civilians(gs):
		if hash01("ask|%s|%d" % [s["name"], int(gs["day"])]) < willingness(s):
			s["volunteer"] = true
			DRoles.assign(gs)
			yes.append(s["name"])
		else:
			no.append(s["name"])
	return {yes = yes, no = no}
