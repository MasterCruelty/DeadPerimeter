class_name Sortie
## Small helpers shared by the sortie modules (gear.js gearName /
## gearIcon, constants.js voiceOf, volunteers.js sortieReady).


static func gear_name(item: Dictionary) -> String:
	if item.get("kind") == "gun":
		return DWeapons.WPN[item["w"]]["name"]
	return DWeapons.MELEE[item["type"]]["name"]


static func gear_icon(item: Dictionary) -> String:
	return "🔫" if item.get("kind") == "gun" else str(DWeapons.MELEE[item["type"]]["icon"])


## Stable 0..1 voice depth per enemy, so a raider keeps the same voice.
static func voice_of(e: Dictionary) -> float:
	return fmod(float(e.get("id", 0)) * 0.618034, 1.0)


## Civilians in the squad man the wall but are not sent on sorties
## unless they volunteered (volunteers.js).
static func sortie_ready(s: Dictionary) -> bool:
	return not s.get("civilian", false) or s.get("volunteer", false)


static func f(d: Dictionary, k: String, def: float = 0.0) -> float:
	var v: Variant = d.get(k)
	return float(v) if v != null else def


## A number as JS prints it (whole values without ".0").
static func num(v: Variant) -> String:
	if v is float and is_equal_approx(v, roundf(v)):
		return str(int(v))
	return str(v)
