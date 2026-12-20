# Generated from src/data/waveMods.js by tools/data-to-godot.mjs — do not edit.
# Functions (bossHp, bossName, isBossWave, rollWaveMod) are ported in data/d_wave_mods.gd.

const WAVE_MODS = {
	"fog": {
		"name": "DENSE FOG",
		"icon": "🌫",
		"color": "#b8c4c8",
		"rangeMul": 0.65,
		"desc": "Visibility is down: every weapon range −35%. They will be on you before you see them.",
		"radio": "Fog rolling in, can't see past the cars!",
	},
	"night": {
		"name": "MOONLESS NIGHT",
		"icon": "🌑",
		"color": "#8098d0",
		"rangeMul": 0.8,
		"desc": "No moon, no floodlights: weapon range −20%.",
		"radio": "Lights are out. Eyes open, stay sharp.",
	},
	"rush": {
		"name": "RUNNER STAMPEDE",
		"icon": "🏃",
		"color": "#e8a848",
		"desc": "Most walkers replaced by runners, arriving in fast packs.",
		"radio": "Runners! A whole pack of them!",
	},
	"heavy": {
		"name": "HEAVY ASSAULT",
		"icon": "🛡",
		"color": "#e06a48",
		"desc": "Fewer dead, but tanks and brutes lead the charge.",
		"radio": "Big ones incoming. Focus fire!",
	},
	"acid": {
		"name": "SPITTER PACK",
		"icon": "☣",
		"color": "#8ad858",
		"desc": "A pack of spitters lobs acid from range. Push out and take them down.",
		"radio": "Spitters in the field! Watch the acid!",
	},
}
