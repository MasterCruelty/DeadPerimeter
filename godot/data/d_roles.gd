class_name DRoles
## What a soldier is trained for, whatever the weapon: one ability to
## use in a siege or on a sortie, and something small that always works.

const ORDER := ["medic", "engineer", "gunner", "scout"]

const ROLES := {
	medic = {
		name = "Medic", icon = "🩺", ability = "PATCH UP", cd = 32000.0, uses = 2, color = "#8ae0a0",
		desc = "Heals 30 HP to everyone close by, for one medicine.",
		perk = "Every night the squad gets 4 HP back.",
	},
	engineer = {
		name = "Engineer", icon = "🛠", ability = "QUICK FIX", cd = 30000.0, uses = 2, color = "#e8b860",
		desc = "Mends wall and barricades close by, for 3 materials. On sorties opens barricades and caches, disarms mines.",
		perk = "Repairs give 6 more wall HP.",
	},
	gunner = {
		name = "Gunner", icon = "🟠", ability = "SUPPRESS", cd = 30000.0, uses = 9, color = "#ff9a5a",
		desc = "For 6 s fires almost twice as fast; whoever is hit slows down.",
		perk = "Reloads 10% faster.",
	},
	scout = {
		name = "Scout", icon = "🎯", ability = "MARK", cd = 28000.0, uses = 9, color = "#8ac8ff",
		desc = "Marks the 5 worst enemies for 10 s: everyone hits them 25% harder and from further away.",
		perk = "Sees 30 px further.",
	},
}

const HEAL := 30.0
const HEAL_REACH := 180.0
const NIGHT_HEAL := 4.0
const FIX_WALL := 25.0
const FIX_BARRICADE := 70.0
const FIX_REACH := 230.0
const FIX_COST := 3
const REPAIR_BONUS := 6.0
const SUPPRESS_MS := 6000.0
const SUPPRESS_RATE := 0.55
const SLOW_MS := 1300.0
const SLOW := 0.5
const GUNNER_RL := 0.9
const MARK_MS := 10000.0
const MARK_MUL := 1.25
const MARK_RANGE := 1.2
const MARK_COUNT := 5
const SCOUT_RANGE := 30.0

## The four of the first day.
const FIRST := {Alpha = "gunner", Bravo = "engineer", Charlie = "medic", Delta = "scout"}


static func of(s: Dictionary) -> Dictionary:
	return ROLES.get(s.get("role", ""), {})


static func is_a(s: Dictionary, role: String) -> bool:
	return s.get("role", "") == role


## The role the fort has least of (soldiers and reserve), in ORDER.
static func missing(gs: Dictionary) -> String:
	var n := {}
	for l: String in ["soldiers", "reserve"]:
		for s: Dictionary in gs.get(l, []):
			if s.get("state") != "dead" and s.has("role"):
				n[s["role"]] = int(n.get(s["role"], 0)) + 1
	var best: String = ORDER[0]
	for r: String in ORDER:
		if int(n.get(r, 0)) < int(n.get(best, 0)):
			best = r
	return best


## Gives a role to every soldier without one (new recruits, old saves).
## Civilians have none until they volunteer.
static func assign(gs: Dictionary) -> void:
	for l: String in ["soldiers", "reserve"]:
		for s: Dictionary in gs.get(l, []):
			if s.get("state") == "dead" or ROLES.has(s.get("role", "")) or (s.get("civilian", false) and not s.get("volunteer", false)):
				continue
			s["role"] = FIRST[s["name"]] if FIRST.has(s.get("name")) else missing(gs)
