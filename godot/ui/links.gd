class_name Links
## Opening pages outside the game.

const DONATE_URL := "https://paypal.me/mastercruelty"


## In the browser a new tab (window.open, from the click that asked for
## it); elsewhere the system browser.
static func open(url: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open(%s, '_blank', 'noopener')" % JSON.stringify(url))
	else:
		OS.shell_open(url)
