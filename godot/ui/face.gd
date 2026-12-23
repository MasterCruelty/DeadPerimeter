class_name Face
extends Control
## Small portrait with CRT scanlines (port of src/ui/Face.jsx): the
## soldiers in the command center and the speakers of the radio log.
## who = {soldier = s} | {npc = id} | null (render/portrait.gd).

var who: Variant
var px: float = 26.0
## Frame colour, a letter in the corner (the lane), and a dead man's
## grey picture.
var ring: Color = Color("#4a6238")
var tag: String = ""
var gone: bool = false


func _init(w: Variant = null, size_px: float = 26.0) -> void:
	who = w
	px = size_px
	custom_minimum_size = Vector2(px + 2, px + 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var f := Portrait.frame(who, px)
	draw_texture_rect(f.tex, Rect2(1, 1, px, px), false, Color(0.42, 0.36, 0.34) if gone else Color.WHITE)
	var u := 1.0 / SpriteCache.screen_scale()
	var step := maxf(2.0, roundf(2.0 / u)) * u
	var lines := PackedVector2Array()
	var y := 0.0
	while y < px:
		lines.append(Vector2(1, 1 + y + u / 2.0))
		lines.append(Vector2(1 + px, 1 + y + u / 2.0))
		y += step
	draw_multiline(lines, Color(0, 0, 0, 0.16), u)
	draw_rect(Rect2(0.5, 0.5, px + 1, px + 1), ring, false, 1.0)
	if px >= 40:
		# Corner marks of a file photograph.
		var c := ring.lightened(0.35)
		var l := px * 0.14
		for q: Array in [[Vector2(0, 0), 1, 1], [Vector2(px + 2, 0), -1, 1], [Vector2(0, px + 2), 1, -1], [Vector2(px + 2, px + 2), -1, -1]]:
			var o: Vector2 = q[0] + Vector2(q[1], q[2]) * 0.5
			draw_line(o, o + Vector2(l * float(q[1]), 0), c, 1.0)
			draw_line(o, o + Vector2(0, l * float(q[2])), c, 1.0)
	if gone:
		draw_line(Vector2(px * 0.62, 1), Vector2(px + 1, px * 0.38), Color(0, 0, 0, 0.85), px * 0.13)
	if tag != "":
		var b := Rect2(px - 11, px - 12, 13, 14)
		draw_rect(b, Color("#0c140a"))
		draw_rect(b, ring, false, 1.0)
		draw_string(Style.bold(), Vector2(b.position.x, b.end.y - 3.5), tag, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 10, Style.ink(C.acc))
