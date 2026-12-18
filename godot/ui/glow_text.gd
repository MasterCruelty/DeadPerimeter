class_name GlowText
extends Control
## One line of text with a soft glow and a drop shadow (CSS text-shadow
## "0 0 18px glow, 0 2px 0 #000"), drawn as stacked translucent outlines.

var text: String = "":
	set(v):
		text = v
		update_minimum_size()
		queue_redraw()
var font: Font
var font_size: int = 16
var color: Color = Color.WHITE
var glow: Color = Color(0, 0, 0, 0)
var glow_radius: float = 18.0
var shadow: Color = Color.BLACK
var shadow_offset: Vector2 = Vector2(0, 2)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	if font == null:
		return Vector2.ZERO
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) + Vector2(0, 4)


func _draw() -> void:
	if font == null or text.is_empty():
		return
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2((size.x - w) / 2.0, (size.y - font.get_height(font_size)) / 2.0 + font.get_ascent(font_size))
	if glow.a > 0.0:
		# Wide faint outlines first, narrow brighter ones last.
		var steps := 6
		for i in steps:
			var r := glow_radius * (1.0 - float(i) / steps)
			var a := glow.a * 0.5 / steps
			draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, int(r * 2.0), Color(glow, a))
	draw_string(font, pos + shadow_offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, shadow)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
