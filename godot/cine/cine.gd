extends Node
## Cinematics (autoload `Cine`): the opening intro, the transmissions at
## waves 10/20/25, the helicopter evac, the extraction and the defeat.
##
## Screens ask for a cinematic by name and get called back when it ends
## (naturally or skipped with Space / Esc / click). The cinematics stage
## fills this in; until then a cinematic ends at once.

signal finished(name: String)

## names: "intro", "transmission", "evac", "extraction", "defeat".
## `params` carries what the React build passed to the scene (e.g. the
## evac's civilian count, the extraction tier and crew).
func play(cine_name: String, _params: Dictionary = {}, on_done: Callable = Callable()) -> void:
	if on_done.is_valid():
		on_done.call_deferred()
	finished.emit.call_deferred(cine_name)


func is_playing() -> bool:
	return false
