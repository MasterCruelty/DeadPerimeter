class_name DDrill
## The lessons of the first run (ui/drill.gd): what is told, a step at a
## time, and what the player does to pass it (Drill.passed).
##
##   k     the key named in the text as {k} (Pad.label turns it into the
##         gamepad's)
##   touch the button named instead on a touch screen
##   max   ms after which the step passes by itself, so nobody is stuck

const SIEGE := [
	{id = "move", text = "Click on a lane of the road: the squad runs there and holds it.", touch = "Tap a lane of the road: the squad runs there and holds it.", max = 60000.0},
	{id = "pick", text = "Press {k} (or click a soldier) to pick one: orders go to that one only. Again to let go.", touch = "Tap a soldier's card to pick one: orders go to that one only. Again to let go.", k = "1", pad = "LB/RB", max = 45000.0},
	{id = "hold", text = "{k}: hold. They stay put and fire only at close range, 30% harder.", k = "H", button = "HOLD", max = 40000.0},
	{id = "focus", text = "Here they come. {k}, or a click on an enemy: everybody shoots that one.", k = "T", button = "FOCUS", max = 40000.0},
	{id = "ability", text = "{k}: the ability of the soldier picked, or of whoever can use one now.", k = "E", button = "ABILITY", max = 20000.0},
	{id = "wall", text = "In trouble? {k}: everybody runs back under the wall.", k = "B", button = "TO THE WALL", max = 20000.0},
]
## Steps before the dead are let loose.
const SIEGE_CALM := 3

const SORTIE := [
	{id = "walk", text = "{k}: move along the street. The bar at the top shows where the objective is.", k = "A/D", touch = "Left stick: move along the street. The bar at the top shows where the objective is.", max = 30000.0},
	{id = "depth", text = "{k}: closer to the buildings or to the kerb. A round only hits what is in line with you.", k = "W/S", touch = "Left stick up and down: closer to the buildings or to the kerb. A round only hits what is in line with you.", max = 30000.0},
	{id = "sneak", text = "{k}: move quietly. The sleeping dead do not hear you, and a blade kills them in one blow.", k = "X", touch = "The sneak button: move quietly. The sleeping dead do not hear you, and a blade kills them in one blow.", max = 30000.0},
	{id = "blade", text = "{k}: the blade. Silent, and it costs no rounds.", k = "F", touch = "The knife button: the blade. Silent, and it costs no rounds.", max = 25000.0},
	{id = "doors", text = "{k}: stairs, ladders and doors. Crates and rooms are searched by standing next to them.", k = "E", touch = "The door button shows up next to stairs, ladders and doors. Crates and rooms are searched by standing next to them.", max = 12000.0},
]

## In the command center each lesson has a button that leads there.
const COMMAND := [
	{to = "squad", text = "Everyone has a role, and each role an ability: medic, engineer, gunner, scout. The button on a soldier's card changes it."},
	{to = "fort", text = "Materials become barricades, turrets and traps. Lay wire, mines or a floodlight on the road before the next wave."},
	{to = "situation", text = "What is coming tonight, and in what weather. For a boss, read how it is answered."},
	{to = "squad", text = "Those who fight side by side grow close and hit harder together. A death weighs on the others: watch their morale."},
	{to = "", text = "Every third wave there is time for a sortie into the city. On the other days there is only the fort to run. When you are ready, go to the wall."},
]
