class_name MapBand
extends Control
## The stretch of the city map around one place, filling whatever height
## its page has to spare (the result of a sortie): the town, the way
## from the fort and the place itself. Only a picture: nothing on it can
## be picked. Too low a stretch says nothing and is left empty.

const LEAST := 56.0

var map: CityMap
var _frame: Panel
var _place: String


func _init(city: Dictionary, dests: Array, index: int) -> void:
	name = "MapBand"
	_place = dests[index]["locId"]
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	map = CityMap.new(city, dests, index, [])
	map.remove_from_group("dp_hooks")
	map.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(map)
	# A frame over the cut edges.
	var f := Panel.new()
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	f.mouse_filter = MOUSE_FILTER_IGNORE
	f.add_theme_stylebox_override("panel", Style.box(Color.TRANSPARENT, Color("#3d6030")))
	add_child(f)
	_frame = f
	resized.connect(_fit)


func _fit() -> void:
	map.visible = size.y >= LEAST
	_frame.visible = map.visible
	if size.x < 10.0 or not map.visible:
		return
	map.least_h = size.y
	map.size = Vector2(size.x, 0)
	map._fit()
	map.size = Vector2(size.x, map.custom_minimum_size.y)
	var at := map.place_pos(_place)
	# The place in the middle, as far as the map reaches.
	map.position = Vector2(0, clampf(size.y / 2.0 - at.y, minf(0.0, size.y - map.size.y), 0.0)).round()
