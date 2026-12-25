class_name DModes
## Ways to play a run, what a daily challenge changes, and the starting
## bonuses earned by playing (sim/run_modes.gd, core/profile.gd).

const MODES := {
	campaign = {name = "CAMPAIGN", icon = "🏰", desc = "Thirty waves, then the vaccine run."},
	endless = {name = "ENDLESS", icon = "🧱", desc = "No last wave: from the thirtieth on the dead get tougher every night. How far do you get?"},
	daily = {name = "DAILY", icon = "⏱", desc = "Ten waves with today's rules, the same for everybody. Only the score counts."},
}
const DAILY_WAVES := 10
## Wave the campaign must have reached to open endless mode.
const ENDLESS_FROM := 30
## Past the thirtieth wave, each night adds this to the dead's hit points
## and to the damage they do.
const ENDLESS_HP := 0.05
const ENDLESS_DMG := 0.025

## Rules of a daily challenge. `mul`: on the difficulty's numbers
## (DDifficulty.level_mul); `weather`: every wave under it; the rest is
## done once, at the start (RunModes).
const TWISTS := {
	swarm = {name = "SWARM", icon = "🧟", bad = true, desc = "30% more enemies.", mul = {foes = 1.3}},
	thick = {name = "THICK SKIN", icon = "🛡", bad = true, desc = "Enemies have 30% more hit points.", mul = {foeHp = 1.3}},
	claws = {name = "LONG CLAWS", icon = "🔪", bad = true, desc = "Enemies hit 35% harder.", mul = {foeDmg = 1.35}},
	dry = {name = "SHORT OF ROUNDS", icon = "🔫", bad = true, desc = "Half the ammunition at the start, 20% less from Command.", mul = {supply = 0.8}, res = {ammo = 0.5}},
	short = {name = "ONE MAN SHORT", icon = "👥", bad = true, desc = "Charlie did not make it to the fort."},
	night = {name = "NO MOON", icon = "🌑", bad = true, desc = "Every wave comes in the dark.", weather = "night"},
	fog = {name = "PEA SOUP", icon = "🌫", bad = true, desc = "Every wave comes through the fog.", weather = "fog"},
	stocked = {name = "FULL STORES", icon = "📦", bad = false, desc = "Food, medicine and materials doubled at the start.", res = {food = 2.0, medicine = 2.0, materials = 2.0}},
	veterans = {name = "OLD HANDS", icon = "🎖", bad = false, desc = "The squad starts at level 3."},
	walls = {name = "NEW CONCRETE", icon = "🧱", bad = false, desc = "The wall has 100 more hit points."},
	guns = {name = "EMPLACEMENTS", icon = "🟠", bad = false, desc = "Two turrets with a full belt."},
}

## Starting bonuses, one per run. `need`: what the profile must hold.
const BONUSES := {
	pantry = {name = "Full pantry", icon = "🥫", desc = "+40 food and +8 medicine.", need = {best = 10}, res = {food = 40, medicine = 8}},
	ammo = {name = "Ammo dump", icon = "🔫", desc = "+90 rounds and +10 sniper rounds.", need = {kills = 1000}, res = {ammo = 90, sniperAmmo = 10}},
	knives = {name = "Good steel", icon = "🔪", desc = "A machete for everybody.", need = {quiet = 10}},
	recruit = {name = "One more rifle", icon = "🎖", desc = "A veteran is already at the fort.", need = {best = 20}},
	workshop = {name = "Field workshop", icon = "🛠", desc = "Workbench and laboratory ready, +15 materials.", need = {daily = 1}, res = {materials = 15}},
	wall = {name = "Reinforced concrete", icon = "🧱", desc = "The wall has 70 more hit points.", need = {wins = 1}},
	turret = {name = "Old emplacement", icon = "🟠", desc = "A turret on the wall with 60 rounds.", need = {endless = 35}, res = {turretAmmo = 60}},
	traps = {name = "Prepared ground", icon = "💣", desc = "Two mines, a spike pit and barbed wire already laid.", need = {medals = 3}},
	drilled = {name = "Drilled squad", icon = "⭐", desc = "The squad starts at level 2, in high spirits.", need = {medals = 6}},
	gunsmith = {name = "Gunsmith", icon = "🛠", desc = "The first gunsmith upgrade is done.", need = {medals = 10}},
}
const NEEDS := {
	best = "Clear wave {n}", kills = "{n} kills in all", quiet = "{n} silent kills in all", daily = "Finish a daily challenge",
	wins = "Bring the campaign to its end", endless = "Clear wave {n} in endless mode",
	medals = "{n} medals",
}


## A challenge's or endless mode's share of the difficulty numbers.
static func mul(gs: Dictionary, key: String) -> float:
	var run: Variant = gs.get("run")
	if not (run is Dictionary):
		return 1.0
	var k := 1.0
	for id: String in run.get("twists", []):
		k *= float((TWISTS[id].get("mul", {}) as Dictionary).get(key, 1.0))
	if run.get("mode") == "endless" and int(gs["wave"]) > 30:
		k *= 1.0 + (ENDLESS_HP if key == "foeHp" else ENDLESS_DMG if key == "foeDmg" else 0.0) * (int(gs["wave"]) - 30)
	return k
