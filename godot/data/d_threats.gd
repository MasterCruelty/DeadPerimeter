class_name DThreats
## The dead that do not just walk up to the wall, the holes they leave in
## it, and how hard each wave comes (sim/threats.gd).

## From which wave each comes, and how many of the walkers it replaces.
const KINDS := {
	climber = {from = 4, start = 1.0, per = 0.45, max = 14},
	bomber = {from = 6, start = 1.0, per = 0.36, max = 10},
	digger = {from = 8, start = 1.0, per = 0.32, max = 9},
}

const HINTS := {
	climber = "Goes over barricades and up the wall. Only men near the wall can shoot it down.",
	bomber = "Bursts when it falls or reaches something: drop it far out, among the others.",
	digger = "Goes under the barricades and comes up at the wall. Mines and spikes find it below.",
}

const CLIMB_MS := 5600.0
## How far from the wall a man can still shoot at what is on it.
const CLIMB_SHOT := 210.0
const TOP := 150.0
const TEAR_MS := 1000.0
const TEAR := 15.0
const MAUL := 11.0
const SNIPER_KNIFE := 16.0

const DIG_AT := [520, 700]
const DIG_MS := 1500.0
const UNDER := 1.9
const RISE_MS := 1100.0
const OPEN_MUL := 1.5

const FUSE_MS := 850.0
const BLAST := 92.0
const BLAST_MEN := 30.0
const BLAST_DEAD := 75.0
const BLAST_WOOD := 95.0
const BLAST_WALL := 30.0

## A hole in the wall, one per lane at most.
##   leak    wall HP lost every second while it is open
##   inside  what one of the dead does when it gets in
const BREACH := {ms = 6000.0, cost = 4, leak = 2.4, inside = 26.0, loot = {food = 6, medicine = 2}, at = [0.66, 0.33]}

## Counts by the place of the wave in its five: a rest, then up to the
## boss.
const PACE := [1.7, 0.75, 1.0, 1.2, 1.35]
## The dead get tougher and hit harder with the weeks, as the squad does;
## past the thirtieth endless mode has its own scale (DModes).
const HP_FROM := 3
const HP_PER := 0.06
const BITE_PER := 0.07
## The pushes get tighter up to this wave: the pause between two of the
## dead, as a share of the one of their kind.
const HASTE := [0.85, 0.42, 12]
## This many on the road at a time, for the frame rate: the others wait.
const MOST := 40


static func pace(wave: int) -> float:
	return PACE[posmod(wave, 5)]


static func hp(wave: int) -> float:
	return 1.0 + HP_PER * maxi(0, mini(30, wave) - HP_FROM)


static func bite(wave: int) -> float:
	return 1.0 + BITE_PER * maxi(0, mini(30, wave) - HP_FROM)


static func count(kind: String, wave: int) -> int:
	var k: Dictionary = KINDS[kind]
	return 0 if wave < int(k["from"]) else mini(int(k["max"]), int(floor(float(k["start"]) + (wave - int(k["from"])) * float(k["per"]))))
