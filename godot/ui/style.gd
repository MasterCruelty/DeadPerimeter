class_name Style
## Look of the menus and panels (port of the inline styles in
## DeadPerimeter.jsx: wrap, panel, btn, mbtn, h1, h2, hr), so every screen
## that arrives in later stages is built from the same parts.
##
## Sizes are CSS pixels of the React screens = logical pixels here.
## Fonts: Liberation Mono (metric-compatible with the Courier New the
## React build asks for, and what browsers on Linux draw for it), with
## DejaVu Sans Mono behind it for the symbols it lacks (arrows, stars,
## dingbats). Emoji are drawn in code by Icons.

const REGULAR_PATH := "res://fonts/LiberationMono-Regular.ttf"
const BOLD_PATH := "res://fonts/LiberationMono-Bold.ttf"
const SYMBOLS_PATH := "res://fonts/DejaVuSansMono.ttf"
const SYMBOLS_BOLD_PATH := "res://fonts/DejaVuSansMono-Bold.ttf"

static var _regular: Font
static var _bold: Font
static var _spaced: Dictionary[String, FontVariation] = {}


static func regular() -> Font:
	if _regular == null:
		_regular = _with_fallback(REGULAR_PATH, SYMBOLS_PATH)
	return _regular


static func bold() -> Font:
	if _bold == null:
		_bold = _with_fallback(BOLD_PATH, SYMBOLS_BOLD_PATH)
	return _bold


static func _with_fallback(main: String, symbols: String) -> Font:
	var f: FontFile = load(main)
	if f.fallbacks.is_empty():
		f.fallbacks = [load(symbols) as Font]
	return f


## Font with CSS letter-spacing (in em of `size`).
static func font(is_bold: bool = false, letter_spacing_em: float = 0.0, size: int = 12) -> Font:
	var base := bold() if is_bold else regular()
	if letter_spacing_em == 0.0:
		return base
	var px := roundi(letter_spacing_em * size * 4.0) / 4.0
	var key := "%s|%.2f" % [is_bold, px]
	var v: FontVariation = _spaced.get(key)
	if v == null:
		v = FontVariation.new()
		v.base_font = base
		v.spacing_glyph = int(roundf(px))
		_spaced[key] = v
	return v


## A label with a CSS-like text style.
static func label(text: String, size: int, color: Color, is_bold: bool = false, spacing_em: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_override("font", font(is_bold, spacing_em, size))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink(color))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## The darkest surface texts are judged against, and the contrast every
## text keeps on it (WCAG AA for small text, with a margin for the
## lighter plates).
const PAPER := Color("#141d10")
const MIN_CONTRAST := 5.0
static var _inks: Dictionary[Color, Color] = {}


## A text colour made readable: translucent colours become the solid
## colour they look like on a panel, then are lightened until they stand
## out enough. Quieter texts stay quieter, none becomes hard to read.
static func ink(c: Color) -> Color:
	if _inks.has(c):
		return _inks[c]
	var o := PAPER.lerp(Color(c, 1.0), c.a)
	for i in 24:
		if contrast(o, PAPER) >= MIN_CONTRAST:
			break
		o = o.lerp(Color.WHITE, 0.05)
	_inks[c] = o
	return o


## WCAG contrast ratio of two solid colours.
static func contrast(a: Color, b: Color) -> float:
	var la := _luma(a)
	var lb := _luma(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luma(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


## Corners cut at 45 degrees, `px` deep: the shape of every plate and
## button of the terminal.
static func chamfer(s: StyleBoxFlat, px: int) -> StyleBoxFlat:
	s.set_corner_radius_all(px)
	s.corner_detail = 1
	s.anti_aliasing = true
	s.anti_aliasing_size = 0.6
	return s


static func box(bg: Color, border: Color = Color.TRANSPARENT, border_w: int = 1, pad_x: float = 0.0, pad_y: float = 0.0, radius: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w if border.a > 0.0 else 0)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.set_corner_radius_all(radius)
	s.anti_aliasing = radius > 0
	return s


## panel: the dark plate of the title and the dialogs.
static func panel_box(pad: float = 34) -> StyleBoxFlat:
	var s := chamfer(box(Color(0.022, 0.036, 0.02, 0.93), Color("#35552a"), 1, pad, minf(26, pad)), 10)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 18
	return s


## Applies the button look: normal, hover (brighter, a lit edge on the
## left), pressed (1 px down, darker), focus (an outline a little apart)
## and disabled (hollow, the text still readable).
static func style_button(b: Button, bg: Color, border: Color, fg: Color, size: int, is_bold: bool, pad_x: float, pad_y: float, spacing_em: float = 0.0, radius: int = 0) -> void:
	var cut := radius if radius > 0 else 5 if pad_y >= 8 else 3
	var solid := bg.a > 0.0
	var normal := box(bg, border, 1, pad_x, pad_y)
	var hover := box(_brighten(bg, 1.45) if solid else Color(1, 1, 1, 0.06), _brighten(border, 1.4), 1, pad_x, pad_y)
	var pressed := box(bg.darkened(0.35) if solid else Color(0, 0, 0, 0.3), _brighten(border, 1.4), 1, pad_x, pad_y)
	pressed.content_margin_top = pad_y + 1.0
	pressed.content_margin_bottom = pad_y - 1.0
	var disabled := box(Color(bg.lerp(Color("#0c110a"), 0.7), bg.a * 0.7), Color(border.lerp(Color("#30382a"), 0.6), border.a), 1, pad_x, pad_y)
	for s: StyleBoxFlat in [normal, hover, pressed, disabled]:
		chamfer(s, cut)
	if solid and border.a > 0.0:
		# The lower edge is thicker: a key that can go down.
		normal.border_width_bottom = 2
		hover.border_width_bottom = 2
		hover.border_width_left = 3
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("#c8f0a0")
	focus.set_border_width_all(1)
	focus.set_expand_margin_all(3)
	chamfer(focus, cut + 2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_font_override("font", font(is_bold, spacing_em, size))
	b.add_theme_font_size_override("font_size", size)
	for k: String in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, ink(fg))
	b.add_theme_color_override("font_hover_color", _brighten(ink(fg), 1.35))
	b.add_theme_color_override("font_disabled_color", Color(ink(fg), 0.6))
	b.add_theme_constant_override("h_separation", 6)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## btn(bg, bd): the main action button.
static func btn(b: Button, bg: Color = Color("#274514"), border: Color = C.acc) -> void:
	style_button(b, bg, border, Color("#e8f0e0"), 12, true, 18, 8, 0.05)


## mbtn: the small secondary button.
static func mbtn(b: Button) -> void:
	style_button(b, Color("#182413"), Color("#3a5a2c"), C.txt, 11, false, 12, 5)


## hr: a 1 px green rule with 12 px above and below.
static func hr() -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	var r := ColorRect.new()
	r.color = Color("#2c4720")
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(r)
	return m


## Vertical gap of `px` logical pixels.
static func gap(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func _brighten(c: Color, k: float) -> Color:
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0), c.a)
