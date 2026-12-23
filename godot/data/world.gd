class_name World
## Canvas and world constants (port of src/constants.js). The Godot
## viewport is the React canvas: CW x CH logical pixels, so every
## coordinate in the React code means the same here.

const CW := 900
const CH := 530
const WORLD_W := 1980
const GY := 400
const WX := 162

## Depth lanes: 0 = front (nearest, biggest), 2 = back.
const LANES: Array[Dictionary] = [
	{dy = 0, sc = 1.00, gshade = Color("#1d1b11")},
	{dy = -34, sc = 0.80, gshade = Color("#171510")},
	{dy = -64, sc = 0.64, gshade = Color("#111008")},
]

const ZOOM_MIN := 1.0
const ZOOM_MAX := 2.0
const ZOOM_FY := GY - 20


static func lane_y(lane: int) -> float:
	return GY + LANES[lane]["dy"]


static func lane_sc(lane: int) -> float:
	return LANES[lane]["sc"]
