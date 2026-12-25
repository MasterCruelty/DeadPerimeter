class_name DPrep
## What can be got ready for the vaccine run in the last ten days: the big
## bills of the second half (sim/prep.gd, VaccineCampaign).

const FROM := 21

const ITEMS := {
	plates = {name = "PLATED CONVOY", icon = "🦺", desc = "Everybody sets out with 25 more hit points.", cost = {materials = 230}},
	aid = {name = "FIELD HOSPITAL", icon = "💊", desc = "Between two legs everybody gets back 60 HP.", cost = {medicine = 210}},
	crates = {name = "AMMO CRATES", icon = "🔫", desc = "Two more magazines each and three more grenades.", cost = {ammo = 550}},
	scouts = {name = "ROUTE SCOUTED", icon = "🗺", desc = "30% fewer dead on the highway and in the hospital.", cost = {food = 260}},
}
const PLATES_HP := 25.0
const AID_HP := 60.0
const CRATE_MAGS := 2
const CRATE_NADES := 3
const SCOUT_MUL := 0.7
