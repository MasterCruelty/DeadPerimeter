class_name DEvents
## What happens at the fort between two waves: a few lines and a choice.
##
##   from     first wave it can come before      needs   what must be true
##   choices  [{label, cost, out, later}]
##     cost   resources paid at once (the choice is shut without them)
##     out    outcomes, one drawn by weight `p`: {p, text, res, do}
##     later  {days, out}: an outcome that comes some mornings after
##
## `do`: ["recruit", kind], ["hurt", men, hp], ["heal", hp], ["wall", hp],
## ["xp", n], ["gun", weapon], ["who", hp] (the soldier of the story).
## Texts may name {who}, a soldier of the squad, and {new}, who joined.

const EVENTS := {
	refugees = {
		icon = "🚪", title = "REFUGEES AT THE GATE", from = 3,
		text = "A family has walked in from the ring road and is knocking on the gate. They have nothing with them, and it gets dark in an hour.",
		choices = [
			{label = "Open the gate", cost = {food = 10}, room = true, out = [{p = 1.0, text = "They eat in silence. {new} asks what there is to do.", do = [["recruit", "civilian"]]}]},
			{label = "Food and directions, no beds", cost = {food = 5}, out = [{p = 1.0, text = "They thank you and take the road north."}],
				later = {days = 2, out = [{p = 0.65, text = "The family from the gate made it. They left a crate on the road for you.", res = {materials = 14, medicine = 3}}, {p = 0.35, text = "No news of the family you sent north."}]}},
			{label = "Keep it shut", out = [{p = 1.0, text = "They wait an hour, then go."}],
				later = {days = 1, out = [{p = 0.5, text = "Somebody got over the fence tonight. The pantry is lighter.", res = {food = -8}}, {p = 0.5, text = "A quiet night at the gate."}]}},
		],
	},
	bite = {
		icon = "🩺", title = "THE MAN WITH THE BANDAGE", from = 4,
		text = "A man with an army rifle asks to come in. His forearm is bandaged: barbed wire, he says. {who} is not sure.",
		choices = [
			{label = "Treat him and let him in", cost = {medicine = 2}, room = true, out = [{p = 1.0, text = "He sleeps in the barracks, with the others."}],
				later = {days = 1, out = [{p = 0.6, text = "It was barbed wire. {new} is on his feet and takes a post on the wall.", do = [["recruit", "veteran"]]},
					{p = 0.4, text = "He turned at four in the morning, in the middle of the barracks.", do = [["hurt", 2, 28]]}]}},
			{label = "One night in the shed, under guard", cost = {medicine = 1, materials = 4}, room = true, out = [{p = 1.0, text = "He says he would do the same."}],
				later = {days = 1, out = [{p = 0.6, text = "Morning, and he is still himself. {new} takes a post on the wall.", do = [["recruit", "veteran"]]},
					{p = 0.4, text = "He turned during the night. The shed held."}]}},
			{label = "Send him away", out = [{p = 1.0, text = "He leaves without arguing. That is the worst part."}]},
		],
	},
	theft = {
		icon = "🥫", title = "FOOD IS MISSING", from = 3, needs = "food",
		text = "Eight rations are gone from the store. The tins were under {who}'s bunk.",
		choices = [
			{label = "Punish: double watches", out = [{p = 1.0, text = "Half of it comes back. {who} does not sleep for two nights.", res = {food = -4}, do = [["who", 18]]}]},
			{label = "Talk it over", out = [{p = 0.7, text = "{who} was feeding a kid outside the fence. The squad chips in.", res = {food = -8}, do = [["xp", 25]]}, {p = 0.3, text = "{who} says sorry. The next day two more tins are gone.", res = {food = -10}}]},
			{label = "Smaller rations for everybody", out = [{p = 1.0, text = "Nobody says a word at dinner.", res = {food = 4}, do = [["hurt", 99, 5]]}]},
		],
	},
	trader = {
		icon = "🚐", title = "A TRADER ON THE ROAD", from = 3,
		text = "A woman with a van and a shotgun stops at two hundred metres and holds up a sign: SWAP.",
		choices = [
			{label = "45 rounds for medicine", cost = {ammo = 45}, out = [{p = 1.0, text = "She counts the rounds twice.", res = {medicine = 8}}]},
			{label = "Medicine for rounds", cost = {medicine = 6}, out = [{p = 1.0, text = "She has a sister who needs it. She throws in some extra.", res = {ammo = 70}}]},
			{label = "Materials for food", cost = {materials = 12}, out = [{p = 1.0, text = "Sacks of rice, a little damp.", res = {food = 26}}]},
			{label = "Let her drive on", out = [{p = 1.0, text = "She honks and is gone."}]},
		],
	},
	wreck = {
		icon = "📻", title = "A TRUCK OFF THE ROAD", from = 5,
		text = "The radio picks up an army beacon: a supply truck went off the road twenty minutes from here. {who} is ready to go and look.",
		choices = [
			{label = "Send {who} alone, now", out = [{p = 0.65, text = "{who} is back before dark with a full rucksack.", res = {ammo = 55, materials = 14}, do = [["who", 0]]}, {p = 0.35, text = "{who} came back running, and hurt. The truck was full of them.", res = {ammo = 15}, do = [["who", 38]]}]},
			{label = "Three men and the rest of the fuel", cost = {materials = 6}, out = [{p = 1.0, text = "Slow and careful: half of the load is on the shelves.", res = {ammo = 45, medicine = 3}}]},
			{label = "Too close to the night", out = [{p = 1.0, text = "By evening the beacon is silent."}]},
		],
	},
	fever = {
		icon = "💊", title = "FEVER IN THE BARRACKS", from = 4,
		text = "Three of them are shivering since last night. It is only a flu, but nobody here can afford one.",
		choices = [
			{label = "Medicine for everybody", cost = {medicine = 5}, out = [{p = 1.0, text = "By evening they are on their feet, and better than before.", do = [["heal", 12]]}]},
			{label = "Bed and hot soup", cost = {food = 8}, out = [{p = 0.7, text = "It passes with the sweat.", do = [["hurt", 3, 6]]}, {p = 0.3, text = "It goes through the whole squad.", do = [["hurt", 99, 12]]}]},
			{label = "On your feet, all of you", out = [{p = 0.4, text = "They grit their teeth and it passes.", do = [["xp", 15]]}, {p = 0.6, text = "Two collapse on the wall.", do = [["hurt", 3, 26]]}]},
		],
	},
	storm = {
		icon = "💨", title = "STORM WARNING", from = 5,
		text = "The barometer is falling. The plating on the north side is hanging by four bolts, and there is wind coming.",
		choices = [
			{label = "Brace it now", cost = {materials = 9}, out = [{p = 1.0, text = "It creaks all night and holds.", do = [["wall", 10]]}]},
			{label = "It will hold", out = [{p = 0.45, text = "It held. This time."}, {p = 0.55, text = "At three the plating comes down, and part of the wall with it.", do = [["wall", -45]]}]},
		],
	},
	cellar = {
		icon = "🔒", title = "A LOCKED CELLAR", from = 3,
		text = "Under the old canteen {who} has found a cellar with an army padlock. There is time to empty one shelf before the next alarm.",
		choices = [
			{label = "The ammunition", out = [{p = 1.0, text = "Dusty, but dry.", res = {ammo = 60}}]},
			{label = "The tins", out = [{p = 1.0, text = "Beans, until spring.", res = {food = 24}}]},
			{label = "The first-aid boxes", out = [{p = 1.0, text = "Two years past their date. They will do.", res = {medicine = 7}}]},
		],
	},
	deserter = {
		icon = "🏴", title = "A DESERTER FROM NORTHGATE", from = 7,
		text = "A Compact soldier with his hands up. He offers his rifle and a box of rounds for a bed: Voss had two of his friends shot.",
		choices = [
			{label = "Take him in", cost = {food = 4}, room = true, out = [{p = 0.75, text = "{new} hands over the rounds and asks where he can sleep.", res = {ammo = 30}, do = [["recruit", "veteran"]]},
				{p = 0.25, text = "He was gone by morning, and so was the medicine.", res = {medicine = -5, ammo = 30}}]},
			{label = "The rifle, and off he goes", out = [{p = 1.0, text = "He drops it on the road and walks away with his hands up.", do = [["gun", "ak"]]}]},
			{label = "Turn him away", out = [{p = 1.0, text = "He sits by the road for a while. Then he is gone."}]},
		],
	},
	generator = {
		icon = "🛠", title = "THE GENERATOR COUGHS", from = 6, needs = "turret",
		text = "The generator is losing oil. Without it the searchlights and the belts of the turrets stop.",
		choices = [
			{label = "Spare parts", cost = {materials = 8}, out = [{p = 1.0, text = "It purrs. With the parts left over {who} loads a belt.", res = {turretAmmo = 20}}]},
			{label = "Strip a turret belt for the drive", cost = {turretAmmo = 25}, out = [{p = 1.0, text = "Ugly, but it turns."}]},
			{label = "A good kick", out = [{p = 0.5, text = "It starts again. Nobody knows why.", do = [["xp", 10]]}, {p = 0.5, text = "It catches fire. Hands and blankets put it out.", res = {materials = -6}, do = [["hurt", 2, 14]]}]},
		],
	},
}

const FIRST_WAVE := 3
const CHANCE := 0.62
## How many past events do not come back.
const REMEMBER := 6
