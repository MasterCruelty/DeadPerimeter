extends TestCase
## Every character the title screen shows has a glyph in the fonts, or
## its emoji has an icon drawn in code (the web build has no system
## fonts to fall back on).

const TITLE_STRINGS := [
	"● PRIORITY CHANNEL — CENTRAL COMMAND", "FORT OMEGA · 30 WAVES · ONE WALL", "Hold",
	"across three depth lanes.", "Scavenge the dead city between waves, build, research —", "and get the",
	"vaccine", "out when the 30th night ends.", "↻ CONTINUE — WAVE {n}/{max}",
	"day {day} · {alive} soldiers · {kills} kills · saved {ago}", "just now", "{m} min ago", "{h}h ago", "{d}d ago",
	"Start a new operation? Your saved run will be overwritten.", "NEW OPERATION", "BEGIN OPERATION",
	"▴ HIDE FIELD MANUAL", "▾ FIELD MANUAL (controls)", "🔊 click once to enable audio · auto-saves between waves",
	"SIEGE", "SORTIE", "CINEMATICS", "Click lane", "move squad / selected soldier", "1 – 9", "select a soldier",
	"← → / A D", "pan camera (or click the radar)", "toggle 2× speed", "pause", "A D / ← →", "move",
	"Space / hold mouse", "fire — hold while backing off to strafe", "W S / ↑ ↓",
	"move in depth (toward the buildings / the kerb)", "jump (costs stamina)",
	"climb stairs or a ladder · enter / leave a room", "dodge roll — brief invulnerability, costs stamina",
	"throw a grenade (loud: draws the dead)", "melee attack", "reload", "swap gun / melee weapon",
	"accept / refuse a trade", "Space / Esc / click", "skip", "🎵 MUSIC", "🎵 MUSIC OFF", "Music on / off",
	"🍺 Buy me a beer", "CANCEL", "⚔ ", "DEAD PERIMETER", "English", "Italiano", "COMMAND CENTER",
	"DAY {day} — Wave {n}/{max} incoming", "THE SIEGE IS BEING REBUILT",
	"This build reaches the wall in the next update. Your operation is saved: CONTINUE picks it up from here.",
	"◂ TITLE SCREEN",
]


func test_title_strings_render() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/translations.json"))
	var it: Dictionary = d["dicts"]["it"]
	for f: Font in [Style.regular(), Style.bold()]:
		for s: String in TITLE_STRINGS:
			for text: String in [s, str(it.get(s, s))]:
				var parts := Icons.split(text)
				check(parts[0] == "" or Icons.has(parts[0]), "icon for %s" % text)
				var rest: String = parts[1]
				for i in rest.length():
					var c := rest.unicode_at(i)
					check(_has(f, c), "glyph U+%X (%s) in \"%s\"" % [c, rest[i], text])


static func _has(f: Font, c: int) -> bool:
	if f.has_char(c):
		return true
	for fb in f.fallbacks:
		if fb.has_char(c):
			return true
	return false
