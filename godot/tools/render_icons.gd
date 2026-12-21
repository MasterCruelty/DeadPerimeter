extends SceneTree
## Renders every code-drawn icon large into one PNG, to look at them:
##   godot --headless --path godot -s res://tools/render_icons.gd -- --out /tmp/icons.png


func _init() -> void:
	var out := "icons.png"
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "--out":
		out = args[1]
	var ids := ["beer", "music", "sound", "muted", "flag_en", "flag_it", "zombie"]
	ids.append_array(IconsSiege.EMOJI.values())
	ids.append_array(IconsCommand.EMOJI.values())
	var sizes := {flag_en = Vector2(24, 16), flag_it = Vector2(24, 16), zombie = Vector2(52, 52)}
	var k := 3.5
	var cols := 12
	var rows := ceili(ids.size() / float(cols))
	var sheet := Image.create_empty(int(60 * k * cols), int(60 * k * rows), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#1a2a12"))
	var x := 0
	var y := 0
	for id: String in ids:
		var sz: Vector2 = sizes.get(id, Vector2(48, 48))
		var paint := Icons._painter(id)
		var img := SpriteCache.render(Rect2(Vector2.ZERO, sz), func(T: VecCanvas) -> void: paint.call(T, sz.x, sz.y), k)
		sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x + 20, y + 20))
		x += int(60 * k)
		if x >= int(60 * k * cols):
			x = 0
			y += int(60 * k)
	print(error_string(sheet.save_png(out)), " ", out)
	quit()
