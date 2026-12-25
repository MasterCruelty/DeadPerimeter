class_name DBosses
## What each named boss does besides walking in and hitting
## (sim/bosses.gd), and how it is answered.
##
##   first, cd   ms before the first go and between two
##   windup      ms of warning before it
##   stun        ms on its knees when the squad gets it right

## Damage taken by a stunned boss.
const STUN_MUL := 1.6
## No trick before it is this close to the wall.
const REACH := 900.0

const TRICKS := {
	"THE BUTCHER": {id = "hook", first = 2500.0, cd = 8500.0, windup = 1200.0, stun = 2600.0, reach = 330.0, dmg = 12.0,
		hint = "Throws a hook at whoever is in its lane: change lane before it flies."},
	"GOLIATH": {id = "charge", first = 3000.0, cd = 10500.0, windup = 1500.0, stun = 3800.0, reach = 460.0, dmg = 30.0, wood = 95.0, wall = 40.0, spd = 5.2,
		hint = "Charges the nearest soldier's lane, through the barricades: draw it, then change lane."},
	"THE WARDEN": {id = "shield", first = 0.0, cd = 0.0, windup = 0.0, stun = 3600.0, share = 0.75, shield = 0.32,
		hint = "The shield takes most rounds until it breaks. Sniper rounds and mines go through it."},
	"MOTHER": {id = "call", first = 2600.0, cd = 11000.0, windup = 4200.0, stun = 3600.0, every = 800.0, calls = 4, need = 0.1, crit = 1.5,
		hint = "Calls the dead until she is hit in the belly: focus fire on her while she screams."},
	"THE OX": {id = "ram", first = 3200.0, cd = 12000.0, windup = 1600.0, stun = 4200.0, reach = 620.0, dmg = 16.0, wood = 80.0, wall = 55.0, spd = 6.4,
		hint = "Runs straight at the wall. A barricade or a mine in its way brings it down."},
}


static func of(z: Dictionary) -> Dictionary:
	return TRICKS.get(z.get("bossName", ""), {}) if z.get("boss", false) else {}
