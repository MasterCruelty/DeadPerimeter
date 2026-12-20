# Generated from src/data/progression.js by tools/data-to-godot.mjs — do not edit.
# Functions (addXp, levelOf, skillEffect, spendSkill, xpForLevel) are ported in data/d_progression.gd.

const BOSS_XP = 80
const KILL_XP = {"walker": 4, "runner": 5, "spitter": 7, "tank": 14, "brute": 30, "knifeman": 8, "gunman": 10}
const MAX_LEVEL = 10
const SKILLS = [
	{"id": "aim", "icon": "🎯", "name": "Marksman", "desc": "+6% damage per rank"},
	{"id": "reload", "icon": "⚡", "name": "Fast Hands", "desc": "−6% reload time per rank"},
	{"id": "tough", "icon": "🛡", "name": "Toughness", "desc": "+12 max HP per rank"},
	{
		"id": "melee",
		"icon": "🪓",
		"name": "Brawler",
		"desc": "+15% melee damage, −15% weapon wear per rank",
	},
	{"id": "endurance", "icon": "🫁", "name": "Endurance", "desc": "+20% stamina and recovery per rank"},
]
const SKILL_MAX = 5
const WAVE_XP = 10
