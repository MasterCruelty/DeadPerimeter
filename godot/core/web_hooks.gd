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
	JavaScriptBridge.eval("window.dpState = %s" % JSON.stringify(state))
