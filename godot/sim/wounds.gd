class_name Wounds
## Hits that change how a zombie moves, and how it goes down. Chance
## comes from the zombie's id and the hit, never from the run's dice.
##
##   z.crawl      legs gone: on its belly from here on
##   z.tripAt     a stumble started then
##   z.way        how it dies (Zombies.FALLS), z.fling {dx, h, spin} when it is thrown

const CRAWL := 0.45
const TRIP_MS := 620.0
const LEG_CHANCE := 0.1
const TRIP_CHANCE := 0.16
const LIGHT := ["walker", "runner"]


static func cripple(z: Dictionary, now: float) -> void:
	if z.get("crawl", false) or not z["type"] in LIGHT:
		return
	z["crawl"] = true
	z["crawlAt"] = now


## A round that did not kill it: a leg goes, or it stumbles.
static func on_hit(z: Dictionary, dmg: float, now: float) -> void:
	if not z["type"] in LIGHT or z.get("crawl", false):
		return
	z["hits"] = int(z.get("hits", 0)) + 1
	var h := Volunteers.hash01("leg|%d|%d" % [int(z["id"]), int(z["hits"])])
	var heavy := clampf(dmg / 24.0, 0.4, 1.6)
	if h < LEG_CHANCE * heavy:
		cripple(z, now)
	elif h > 1.0 - TRIP_CHANCE * heavy and z["state"] == "walk":
		z["tripAt"] = now


static func tripping(z: Dictionary, now: float) -> bool:
	return z.has("tripAt") and now - float(z["tripAt"]) < TRIP_MS


static func pace(z: Dictionary, now: float) -> float:
	return 0.0 if tripping(z, now) else CRAWL if z.get("crawl", false) else 1.0


## How it falls: `by` the weapon ("shotgun", "sniper", "blast", "knife",
## ""), `push` the way the hit came (1 = towards the right).
static func fell(z: Dictionary, by: String, push: int) -> void:
	if not DZombies.ZTP.has(z["type"]):
		return
	var h := Volunteers.hash01("way|%d" % int(z["id"]))
	var from_front := push == 0 or push != int(z.get("facing", -1))
	if z.get("crawl", false):
		z["way"] = 2
		return
	match by:
		"blast":
			z["way"] = 0 if h < 0.6 else 1
			z["fling"] = {dx = (push if push != 0 else 1) * (30.0 + 34.0 * h), h = 34.0 + 30.0 * h, spin = 1.0}
		"shotgun":
			z["way"] = 0 if from_front else 2
			z["fling"] = {dx = push * (16.0 + 18.0 * h), h = 7.0, spin = 0.0}
		"sniper":
			z["way"] = (1 if h < 0.55 else 3) if from_front else 2
			z["fling"] = {dx = push * (6.0 + 8.0 * h), h = 2.0, spin = 0.0}
		"spikes", "wire":
			z["way"] = 2
		"knife":
			z["way"] = 3 if h < 0.5 else 1
		_:
			z["way"] = (0 if h < 0.35 else 1 if h < 0.6 else 3) if from_front else 2
	if z["type"] in ["tank", "brute"]:
		z.erase("fling")
