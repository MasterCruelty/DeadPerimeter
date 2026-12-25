class_name DMedals
## Challenges of a run, kept in the profile once done (sim/medals.gd).
## The number of different ones opens some of the starting bonuses
## (DModes.BONUSES, need "medals").

const MEDALS := {
	stone = {name = "NOT A SCRATCH", icon = "🏰", desc = "From wave 5 on, clear a wave without damage to the wall."},
	nobody = {name = "EVERYBODY STANDS", icon = "🛡", desc = "From wave 10 on, clear a wave without losing anybody, with five or more in the squad."},
	quiet = {name = "NOT A SHOT", icon = "🔇", desc = "Finish a sortie without firing a round."},
	home = {name = "ALL HOME", icon = "🚁", desc = "Finish a sortie with three or more, everybody alive."},
	signs = {name = "READING THE SIGNS", icon = "👁", desc = "Stun a boss three times in one wave."},
	field = {name = "MINEFIELD", icon = "💣", desc = "Six kills with traps in one wave."},
	blade = {name = "COLD STEEL", icon = "🔪", desc = "Five kills with blades in one siege wave."},
	fast = {name = "AGAINST THE CLOCK", icon = "⏱", desc = "From wave 8 on, clear a wave ten seconds or more under par."},
	dark = {name = "OWL EYES", icon = "🌑", desc = "Clear a night or fog wave with an S grade."},
	rounds = {name = "COUNTED ROUNDS", icon = "🎯", desc = "From wave 6 on, clear a wave with fewer than three rounds per kill."},
	brothers = {name = "BROTHERS IN ARMS", icon = "🎖", desc = "Two soldiers with the closest bond."},
	half = {name = "HALFWAY", icon = "🌙", desc = "Clear wave 15 with all three soldiers from the first day."},
}
