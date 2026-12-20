# Generated from src/data/faction.js by tools/data-to-godot.mjs — do not edit.
# Functions (discountOf, mkCompact, tierOf) are ported in data/d_faction.gd.

const COMPACT = {
	"name": "Northgate Compact",
	"leader": "Col. Adaeze Voss",
	"locId": "compound",
	"color": "#d8b060",
	"icon": "🏴",
	"desc": "National Guard deserters who declared their own provisional government. Neutral — for now.",
}
const COMPACT_STOCK = [
	{"id": "revolver", "tier": 0, "gun": "revolver", "price": {"materials": 16, "food": 10}},
	{"id": "dbarrel", "tier": 0, "gun": "dbarrel", "price": {"materials": 14, "food": 14}},
	{"id": "ammo", "tier": 0, "give": {"ammo": 60}, "price": {"food": 18}},
	{"id": "sniper", "tier": 0, "give": {"sniperAmmo": 6}, "price": {"medicine": 4}},
	{"id": "smg", "tier": 1, "gun": "smg", "price": {"materials": 26, "medicine": 6}},
	{"id": "hunting", "tier": 1, "gun": "hunting", "price": {"materials": 24, "food": 16}},
	{"id": "belts", "tier": 1, "give": {"turretAmmo": 40}, "price": {"food": 16}},
	{"id": "ak", "tier": 2, "gun": "ak", "price": {"materials": 34, "medicine": 10}},
]
const STANDING_PER_BUY = 8
