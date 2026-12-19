# Generated from src/data/quests.js by tools/data-to-godot.mjs — do not edit.
# Functions (sideJob, withArticle) are ported in data/d_quests.gd.

const CLEAR_OFFER = "The {loc} is crawling. Clear it out so our runners can pass."
const DELIVER_OFFER = "We are short on the basics. Can the stash spare this?"
const FETCH_OFFER = "I need {item} — try the {loc}."
const FORT_UNLOCKS = {
	"infirmary": {"name": "Infirmary", "desc": "Heals cost 3 💊 instead of 5."},
	"radio": {"name": "Radio room", "desc": "+1 sortie on sortie days."},
	"generator": {"name": "Generator", "desc": "MG turrets cost 40% fewer materials."},
	"lab": {"name": "Field lab", "desc": "Research advances twice per wave clear."},
	"cole": {"name": "Pvt. Cole", "desc": "A veteran rifleman joins the squad."},
	"vaccine": {
		"name": "Vaccine research",
		"desc": "The Hospital archive: the finale is more forgiving (gold ending with 3+ survivors).",
	},
}
const MAX_ACTIVE = 3
const NPCS = {
	"reyes": {
		"name": "Dr. Elena Reyes",
		"role": "Field medic",
		"icon": "⚕",
		"color": "#88ddff",
		"intro": "Former trauma surgeon at Central. She runs the infirmary out of a supply room.",
	},
	"hale": {
		"name": "Sgt. Marcus Hale",
		"role": "Quartermaster",
		"icon": "🎖",
		"color": "#ffcc66",
		"intro": "Last ranking officer of the 3rd Battalion. Keeps the ledger and the radio.",
	},
	"jun": {
		"name": "Jun Park",
		"role": "Mechanic",
		"icon": "🔧",
		"color": "#a8e070",
		"intro": "Fixed cars in Old Town. Now keeps the generator, the wall and the turrets alive.",
	},
}
const SIDE_THANKS = {
	"reyes": [
		"That will save lives in here. Thank you.",
		"Put it on the shelf by the cots. Good work.",
		"Fewer funerals this week. I owe you.",
	],
	"hale": [
		"Logged and stowed. Good hustle, soldier.",
		"That keeps us in the fight another day.",
		"Outstanding. The ledger looks a little less grim.",
	],
	"jun": [
		"Oh, that is exactly what I needed. Give me an hour.",
		"The wall thanks you. So do my blistered hands.",
		"Perfect. Do not ask what I am building.",
	],
}
const STORY = [
	{
		"id": "s1",
		"npc": "reyes",
		"after": null,
		"minWave": 2,
		"kind": "fetch",
		"loc": "pharm",
		"item": "Insulin cooler",
		"title": "Cold chain",
		"unlock": "infirmary",
		"offer": "We have a diabetic in the shelter and no insulin. The pharmacy kept a refrigerated cooler in the back room. Bring it home.",
		"done": "Still cold. You just kept a man alive. I can run a proper infirmary now.",
	},
	{
		"id": "s2",
		"npc": "hale",
		"after": "s1",
		"minWave": 4,
		"kind": "fetch",
		"loc": "police",
		"item": "Radio transceiver",
		"title": "Ears on the city",
		"unlock": "radio",
		"offer": "The precinct had a long-range transceiver in the dispatch room. With it we can coordinate more runs a day.",
		"done": "Static, then voices. We are not alone: a group calling itself the Northgate Compact is broadcasting from the north. And more teams can go out each day.",
	},
	{
		"id": "s3",
		"npc": "jun",
		"after": "s2",
		"minWave": 6,
		"kind": "fetch",
		"loc": "depot",
		"item": "Generator coil",
		"title": "Spark",
		"unlock": "generator",
		"offer": "Our generator is coughing. The industrial depot stocks replacement coils — heavy, and the yard is crawling.",
		"done": "Hear that hum? Steady power. I can machine turret parts for a lot less now.",
	},
	{
		"id": "s4",
		"npc": "reyes",
		"after": "s3",
		"minWave": 9,
		"kind": "fetch",
		"loc": "clinic",
		"item": "Centrifuge",
		"title": "Bench science",
		"unlock": "lab",
		"offer": "If Command is right about a vaccine, we will need lab gear. The clinic has a centrifuge we can carry.",
		"done": "A real lab bench. Whatever we research now, we research faster.",
	},
	{
		"id": "s5",
		"npc": "hale",
		"after": "s4",
		"minWave": 12,
		"kind": "rescue",
		"loc": "precinct",
		"person": "Pvt. Cole",
		"title": "Man left behind",
		"unlock": "cole",
		"offer": "Private Cole held the Precinct armory when we fell back. His beacon is still pinging. Bring him home.",
		"done": "Cole. Thought we lost you, son. Grab a rifle — you are on the wall tonight.",
	},
	{
		"id": "s6",
		"npc": "reyes",
		"after": "s5",
		"minWave": 15,
		"kind": "fetch",
		"loc": "hospital",
		"item": "Research archive",
		"title": "Patient zero",
		"unlock": "vaccine",
		"offer": "Central Hospital ran the first trials. Their archive on the 4th floor could be the difference when the convoy comes. It is the worst place in the city.",
		"done": "Sequencing data, trial notes... this is it. When Command brings the sample, we will know how to keep it alive.",
	},
]
