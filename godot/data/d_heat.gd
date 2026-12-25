class_name DHeat
## The street wakes up while the party is out (sim/sortie/heat.gd).

const TOP := 4
## One stage of time, without a shot.
const STAGE_MS := 42000.0
const SHOT := 0.006
const SNEAK_MUL := 0.5
const ROOM_MUL := 0.5
## What is picked up is worth this much more for every stage.
const LOOT := 0.2
## A group comes when a stage begins, then one every so often.
const EVERY_MS := [0.0, 22000.0, 18000.0, 14000.0, 11000.0]
const GROUP := [0, 2, 3, 4, 6]
const MOST_UP := 16
const TYPES := [[], ["walker"], ["walker", "runner"], ["runner", "walker", "spitter"], ["runner", "walker", "tank", "runner"]]
const LINES := ["", "They heard us. More loot, more of them.", "The street is waking up. Grab what counts.", "They keep coming! Think about the van.", "The whole block is on us! Get out!"]
