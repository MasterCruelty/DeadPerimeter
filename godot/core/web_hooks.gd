class_name WebHooks
## What the page around the web build can see of the game, for the
## browser smoke test (tools/web-smoke.mjs): window.dpState =
## {screen, lang, buttons: {name: [x, y]}} with button centres in canvas
## pixels. Nothing personal is published; outside the browser it does
## nothing.


static func publish(tree: SceneTree, screen: Control) -> void:
	if not OS.has_feature("web") or screen == null:
		return
	var win := Vector2(tree.root.size)
	var k := minf(win.x / World.CW, win.y / World.CH)
	var off := (win - Vector2(World.CW, World.CH) * k) / 2.0
	var buttons := {}
	for b: Node in screen.find_children("*", "Button", true, false):
		var btn := b as Button
		if btn.is_visible_in_tree():
			var c := btn.get_global_rect().get_center() * k + off
			buttons[str(btn.name)] = [roundf(c.x), roundf(c.y)]
	var state := {screen = str(screen.name), lang = I18n.lang, buttons = buttons, music = Settings.music}
	# The siege reports its frame times and how busy it is (perf check).
	var fm: Variant = screen.get("frame_ms")
	if fm is PackedFloat32Array and (fm as PackedFloat32Array).size() > 10:
		var a: PackedFloat32Array = fm
		var n := mini(a.size(), 120)
		var sum := 0.0
		var worst := 0.0
		for i in range(a.size() - n, a.size()):
			sum += a[i]
			worst = maxf(worst, a[i])
		var gs: Dictionary = screen.get("gs")
		var live := 0
		for z: Dictionary in gs.get("zombies", []):
			if z["state"] != "dead":
				live += 1
		state["perf"] = {fps = roundf(1000.0 * n / maxf(1.0, sum)), worstMs = worst, zombies = live, bodies = (gs.get("zombies", []) as Array).size(), wave = gs.get("wave"), frames = SpriteCache.count(), scriptMs = snappedf(float(screen.get("script_ms")), 0.1)}
	JavaScriptBridge.eval("window.dpState = %s" % JSON.stringify(state))


## A test switch the smoke test sets with window.dpTest = {...} before
## the page loads (e.g. {wave: 20} to measure a crowded wave). Absent
## everywhere else.
static func test_option(key: String) -> Variant:
	if not OS.has_feature("web"):
		return null
	return JavaScriptBridge.eval("(function(){var t=window.dpTest;return t&&(%s in t)?t[%s]:null})()" % [JSON.stringify(key), JSON.stringify(key)], true)
