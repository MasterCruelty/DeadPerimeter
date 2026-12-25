class_name DTraps
## What can be laid out in front of the wall before a wave (sim/traps.gd).
## All of them reach across the three lanes, like the barricades.

const TRAPS := {
	wire = {name = "BARBED WIRE", icon = "⛓", desc = "Slows and scratches whoever walks into it, until it is trampled flat.", cost = {materials = 8}, max = 3, hp = 100.0,
		half = 30.0, slow = 0.42, wear = 5.5, dps = 5.0},
	spikes = {name = "SPIKE PIT", icon = "🗡", desc = "40 damage to whoever steps in, and a walker leaves on its belly. Eight of them fill it.", cost = {materials = 12}, max = 2, hp = 8.0,
		half = 16.0, dmg = 40.0},
	mine = {name = "MINE", icon = "💣", desc = "150 damage around it when the first one steps on it. Once.", cost = {materials = 10, ammo = 10}, max = 4, hp = 1.0,
		half = 14.0, dmg = 150.0, blast = 95.0},
	light = {name = "FLOODLIGHT", icon = "⭐", desc = "Lights a stretch of road: no penalty there for fog and night, +12% damage. It stays.", cost = {materials = 20}, max = 2, hp = 1.0,
		half = 0.0, back = 60.0, ahead = 340.0, dmgMul = 1.12},
}


static func of(kind: String) -> Dictionary:
	return TRAPS.get(kind, {})
