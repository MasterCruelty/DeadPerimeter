class_name Fx
## Gradient textures and small live effects for the siege view: the
## Canvas 2D radial / linear gradients of the React renderers become
## GradientTexture2D resources made once (keyed by their stops) and
## drawn stretched, so a glow or a muzzle flash costs one textured quad.

static var _tex: Dictionary[String, Texture2D] = {}


## Radial gradient texture: stops = [[offset, Color], ...] from the
## centre (0) to the rim (1).
static func radial(stops: Array) -> Texture2D:
	return _make("r" + str(stops), stops, true)


## Linear gradient texture, left (0) to right (1).
static func linear(stops: Array) -> Texture2D:
	return _make("l" + str(stops), stops, false)


static func _make(key: String, stops: Array, radial_fill: bool) -> Texture2D:
	var t: Texture2D = _tex.get(key)
	if t != null:
		return t
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s: Array) -> float: return float(s[0])))
	g.colors = PackedColorArray(stops.map(func(s: Array) -> Color: return s[1]))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64 if radial_fill else 128
	gt.height = 64 if radial_fill else 4
	if radial_fill:
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
	_tex[key] = gt
	return gt


## A radial glow of radius r at c (the current transform applies).
static func glow(ci: CanvasItem, c: Vector2, r: float, stops: Array, modulate: Color = Color.WHITE) -> void:
	ci.draw_texture_rect(radial(stops), Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), false, modulate)


## An elliptic glow (rx, ry) at c.
static func glow_ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, stops: Array, modulate: Color = Color.WHITE) -> void:
	ci.draw_texture_rect(radial(stops), Rect2(c.x - rx, c.y - ry, rx * 2.0, ry * 2.0), false, modulate)


## Gun muzzle flash in weapon space at (mx, my): forward-biased cone of
## flame, white core, four sparks (dSoldier). fa = 1..0 over 90 ms.
static func muzzle_flash(ci: CanvasItem, mx: float, my: float, fr: float, fa: float) -> void:
	var a := Color(1, 1, 1, fa)
	glow_ellipse(ci, Vector2(mx + fr * 0.35, my), fr, fr * 0.6, FLASH, a)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(mx, my - 2), Vector2(mx + fr * 1.1, my), Vector2(mx, my + 2)]), Color(1, 0.965, 0.816, fa))
	for sp in 4:
		var ang := (sp - 1.5) * 0.5 + (fa - 0.5) * 0.3
		ci.draw_rect(Rect2(mx + cos(ang) * fr * 0.8, my + sin(ang) * fr * 0.8, 1.5, 1.5), Color(1, 0.533, 0, fa))


## Round flash with a white core (turret, rooftop sniper).
static func round_flash(ci: CanvasItem, c: Vector2, r: float, core: float, fa: float) -> void:
	glow(ci, c, r, FLASH, Color(1, 1, 1, fa))
	ci.draw_circle(c, core, Color(1, 1, 1, fa))


const FLASH := [[0.0, Color(1, 230 / 255.0, 80 / 255.0, 1)], [0.4, Color(1, 100 / 255.0, 0, 0.7)], [1.0, Color(1, 50 / 255.0, 0, 0)]]
const SHADOW := [[0.0, Color(0, 0, 0, 0.55)], [1.0, Color(0, 0, 0, 0)]]


## Soft contact shadow under an actor's feet (dContactShadow).
static func contact_shadow(ci: CanvasItem, x: float, y: float, sc: float = 1.0, w: float = 16.0) -> void:
	glow_ellipse(ci, Vector2(x, y), w * sc, w * sc * 0.28, SHADOW)
