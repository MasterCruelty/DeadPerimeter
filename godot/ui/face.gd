class_name Face
extends Control
## Small portrait with CRT scanlines (port of src/ui/Face.jsx): the
## soldiers in the command center and the speakers of the radio log.
## who = {soldier = s} | {npc = id} | null (render/portrait.gd).

var who: Variant
var px: float = 26.0


func _init(w: Variant = null, size_px: float = 26.0) -> void:
	who = w
	px = size_px
	custom_minimum_size = Vector2(px + 2, px + 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var f := Portrait.frame(who, px)
	draw_texture_rect(f.tex, Rect2(1, 1, px, px), false)
	var step := maxf(2.0, roundf(2.0 * SpriteCache.screen_scale()) ) / SpriteCache.screen_scale()
	var y := 0.0
	while y < px:
		draw_rect(Rect2(1, 1 + y, px, 1.0 / SpriteCache.screen_scale()), Color(0, 0, 0, 0.22))
		y += step
	draw_rect(Rect2(0.5, 0.5, px + 1, px + 1), Color("#3a4a30"), false, 1.0)
