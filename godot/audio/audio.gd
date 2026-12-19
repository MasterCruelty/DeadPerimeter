extends Node
## Sound and music (autoload `Audio`).
##
## Game code never builds sounds: it sends the same event dictionaries
## the React build pushed on its soundQ, e.g. {t = "shot", w = "rifle",
## x = 812.0} or {t = "melee", m = "machete"}, and the music state the
## React tickMusic() derived. The audio stage fills this in with sounds
## synthesized by our code at build time; until then these calls do
## nothing, so callers can be written against the final interface.

## One sound event. `x` is the world x of the source when it has one
## (panned against `listener_x`).
func play(_event: Dictionary) -> void:
	pass


## Several events at once (a frame's soundQ).
func play_all(events: Array) -> void:
	for e: Variant in events:
		if e is Dictionary:
			play(e)


## World x the stereo pan is measured from (the camera's centre).
var listener_x: float = 450.0

## Music state: "title", "command", "siege", "sortie", "finale",
## "victory", "defeat" or "none"; `intensity` 0..1 and the flags the
## siege and sortie tracks read ({boss = true, low = true}).
func set_music(_state: String, _intensity: float = 0.0, _flags: Dictionary = {}) -> void:
	pass


## Lowers the music while a radio voice speaks (true) and restores it.
func duck(_on: bool) -> void:
	pass


## A radio line spoken by a voice: `line` is the English key, `params`
## its placeholders, `who` the speaker ({npc = "hale"} or {soldier = {...}}).
func speak(_line: String, _params: Dictionary = {}, _who: Dictionary = {}) -> void:
	pass
