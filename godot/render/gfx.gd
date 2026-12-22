class_name Gfx
## The graphics level: what the light pass, the actors and the effects may
## spend. The player's choice (Settings.graphics: "auto", "high",
## "medium", "low"); on "auto" it starts high and steps down one level
## when frames stay slow, so a weak machine loses the most expensive
## effects first instead of the whole look.
##
##   high    light map, normal-mapped actors (8 lights), wide bloom,
##           shadows from fixed lights and gun flashes, film grain
##   medium  light map, normal-mapped actors (4 lights), glow from the
##           lights only, shadows from the strongest light
##   low     no screen pass, no normal maps; painted shading, contact and
##           moon shadows, fewer smoke puffs and decals

const LOW := 0
const MEDIUM := 1
const HIGH := 2
const NAMES := ["low", "medium", "high"]

## Frames slower than this (ms), for STEP_MS in total, cost a level.
const SLOW_MS := 34.0
const STEP_MS := 1500.0

static var level: int = HIGH:
	set(v):
		level = clampi(v, LOW, HIGH)
## A level was chosen this session (a later screen keeps the level an
## earlier one stepped down to).
static var settled: bool = false
static var _slow: float = 0.0
static var _forced: bool = false


## Applies the setting ("auto" restarts from high). Frames painted
## without normal maps are dropped when the level now wants them.
static func choose(setting: String) -> void:
	var had := normal_maps()
	settled = true
	_forced = setting in NAMES
	level = NAMES.find(setting) if _forced else HIGH
	_slow = 0.0
	if normal_maps() and not had:
		SpriteCache.clear()


## For a world screen that opens: keeps the level the session has, or
## takes the setting the first time (the browser tests may ask for one).
static func settle() -> void:
	var want: Variant = WebHooks.test_option("quality")
	if want is String and want != "":
		if not _forced:
			choose(want)
	elif not settled:
		choose(Settings.graphics)


## Call once per frame with the frame time while the world is on screen.
## Returns true when the level just changed.
static func adapt(dt_ms: float) -> bool:
	if _forced or level == LOW:
		return false
	# One very long frame (a tab switch, a load) is not a slow machine.
	_slow = _slow + minf(dt_ms, 250.0) if dt_ms > SLOW_MS else maxf(0.0, _slow - dt_ms)
	if _slow < STEP_MS:
		return false
	_slow = 0.0
	level -= 1
	return true


## The full-screen light and grading pass.
static func screen_pass() -> bool:
	return level > LOW


static func normal_maps() -> bool:
	return level > LOW


## Lights that shape an actor's body, at most.
static func actor_lights() -> int:
	return 8 if level == HIGH else 4 if level == MEDIUM else 0


## Share of the optional particles (smoke, embers, dust) to draw.
static func particles() -> float:
	return 1.0 if level == HIGH else 0.7 if level == MEDIUM else 0.4


## Blood stains and casings kept on the ground.
static func decals() -> int:
	return 160 if level == HIGH else 110 if level == MEDIUM else 60
