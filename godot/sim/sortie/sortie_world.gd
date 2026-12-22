class_name SortieWorld
## The sortie's world width (MISSION_W / setMissionWidth of
## src/data/expeditions.js): a module-level variable in the React code,
## set from the current world (street or room) before anything reads it.

const BASE_MISSION_W := 1900.0
const MISSION_VIEW := 900.0
const MGY := 400.0

static var W: float = BASE_MISSION_W


static func set_mission_width(w: Variant) -> void:
	W = float(w) if w != null and float(w) != 0.0 else BASE_MISSION_W
