extends SceneTree
## Every code-drawn icon on one sheet, large and at the size the screens
## use it (16 px at 1.5 texels per pixel, shown twice as big):
##   godot --headless --path godot -s res://tools/render_icons.gd -- --out /tmp/icons.png

var _f := 0


# The icons are reached once the autoloads run (their scripts use them).
func _process(_d: float) -> bool:
	_f += 1
	if _f < 2:
		return false
	var out := "icons.png"
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "--out":
		out = args[1]
	var ids := ["beer", "music", "sound", "muted", "flag_en", "flag_it", "zombie"]
	for s: String in ["siege", "command", "sortie"]:
		var e: Dictionary = (load("res://ui/icons_%s.gd" % s) as GDScript).get_script_constant_map()["EMOJI"]
		for id: String in e.values():
			if not ids.has(id):
				ids.append(id)
	ids.append_array((load("res://ui/icons_gear.gd") as GDScript).get_script_constant_map()["IDS"])
	var icons: GDScript = load("res://ui/icons.gd")
	var cache: GDScript = load("res://render/sprite_cache.gd")
	var cell := Vector2i(150, 104)
	var cols := 12
	var rows := ceili(ids.size() / float(cols))
	var sheet := Image.create_empty(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#10170e"))
	for i in ids.size():
		var at := Vector2i(i % cols, i / cols) * cell + Vector2i(6, 6)
		for big: bool in [true, false]:
			cache.call("set_screen_scale", 2.0 if big else 1.5)
			var sz := Vector2i(44, 44) if big else Vector2i(16, 16)
			var tex: ImageTexture = icons.call("texture", ids[i], sz)
			if tex == null:
				print("no icon ", ids[i])
				continue
			var img := tex.get_image()
			if not big:
				img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at + (Vector2i.ZERO if big else Vector2i(92, 20)))
	print(error_string(sheet.save_png(out)), " ", out)
	quit()
	return true
