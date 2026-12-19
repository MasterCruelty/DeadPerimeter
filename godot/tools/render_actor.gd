extends SceneTree
## Renders an actor to a PNG, for side-by-side checks against the React
## painters (tools/compare/). Runs without a GPU:
##
##   godot --headless --path godot -s res://tools/render_actor.gd -- \
##     --actor soldier --out /tmp/soldier.png --scale 6 --now 0
##
## Options: --actor soldier, --name Alpha, --id 201, --weapon rifle,
## --state idle|aim|shoot|walk, --now <ms>, --scale <texels per unit>.


func _init() -> void:
	var o := {actor = "soldier", out = "actor.png", scale = "6", now = "0", name = "Alpha", id = "201", weapon = "rifle", state = "idle"}
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1):
		if args[i].begins_with("--"):
			o[args[i].substr(2)] = args[i + 1]
	var k := float(o["scale"])
	var now := float(o["now"])
	var s := {name = o["name"], id = int(o["id"]), weapon = o["weapon"], state = o["state"]}
	if o["state"] == "aim":
		s["state"] = "idle"
		s["shootAt"] = now - 200.0
	elif o["state"] == "shoot":
		s["shootAt"] = now - 40.0
	var r := People.soldier_layers(s, now)
	var box := Rect2(-40, -80, 100, 88)
	var t0 := Time.get_ticks_usec()
	var img := SpriteCache.render(box, func(T: VecCanvas) -> void: People.paint_layers(T, r["layers"]), k)
	var err := img.save_png(o["out"])
	print("%s %dx%d in %d us -> %s (%s)" % [o["actor"], img.get_width(), img.get_height(), Time.get_ticks_usec() - t0, o["out"], error_string(err)])
	quit(0 if err == OK else 1)
