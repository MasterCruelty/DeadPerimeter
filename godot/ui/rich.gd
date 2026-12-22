class_name Rich
extends RichTextLabel
## A text block of the HTML screens: runs of differently styled text
## (colour, bold, size, italic, opacity) with emoji drawn inline as
## icons (ui/icons.gd). Fits its content; wraps when `wrap` is on.
##
##   Rich.make(10, C.txt).add("🛰 INTEL", C.acc, true).add("  12 walkers")

var base_size: int = 10
var base_color: Color = Color.WHITE
var base_bold: bool = false
var spacing: float = 0.0

static var _italic: Dictionary[String, FontVariation] = {}
## Emoji met with no icon (tests read it; they are dropped on screen).
static var missing: Dictionary = {}


static func make(size: int, color: Color, bold: bool = false, wrap: bool = false, letter_spacing: float = 0.0) -> Rich:
	var r := Rich.new()
	size = CUI.fs(size)
	r.base_size = size
	r.base_color = color
	r.base_bold = bold
	r.spacing = letter_spacing
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = false
	r.bbcode_enabled = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("line_separation", roundi(size * 0.12))
	r.add_theme_color_override("default_color", Style.ink(color))
	r.add_theme_font_override("normal_font", Style.font(bold, letter_spacing, size))
	r.add_theme_font_size_override("normal_font_size", size)
	return r


## Appends `text`: color / bold null = the block's own; size 0 = the
## block's size; alpha multiplies the colour.
func add(text: String, color: Variant = null, bold: Variant = null, size: int = 0, italic: bool = false, alpha: float = 1.0) -> Rich:
	var col: Color = color if color is Color else (Color(color) if color is String else base_color)
	if col == C.dng:
		col = CUI.BAD
	var faded := col.a * alpha
	col = Style.ink(Color(col, faded))
	var b: bool = bold if bold is bool else base_bold
	var sz := CUI.fs(size) if size > 0 else base_size
	var font := Style.font(b, spacing, sz)
	if italic:
		font = _italic_of(b)
	for r: Variant in _runs(text):
		if r is String:
			push_font(font, sz)
			push_color(col)
			add_text(r)
			pop()
			pop()
		else:
			var id: String = r
			var px := roundf(sz * 1.3)
			var tex := Icons.texture(id, Vector2i(maxi(8, ceili(px)), maxi(8, ceili(px))))
			if tex != null:
				add_image(tex, int(px), int(px), Color(1, 1, 1, maxf(0.8, faded)), INLINE_ALIGNMENT_CENTER)
	return self


func nl() -> Rich:
	add_text("\n")
	return self


## Splits text into strings and icon ids ({"🔫 150"} → ["gun", " 150"]).
static func _runs(text: String) -> Array:
	var out := []
	var cur := ""
	var i := 0
	while i < text.length():
		var c := text.unicode_at(i)
		if Icons._is_emoji(c):
			var j := i
			while j < text.length() and (Icons._is_emoji(text.unicode_at(j)) or text.unicode_at(j) == 0xFE0F or text.unicode_at(j) == 0x200D):
				j += 1
			if cur != "":
				out.append(cur)
				cur = ""
			var id := Icons.id_of(text.substr(i, j - i))
			if id != "":
				out.append(StringName(id))
			else:
				missing[text.substr(i, j - i)] = true
				push_warning("no icon for %s" % text.substr(i, j - i))
			i = j
			continue
		if c != 0xFE0F:
			cur += char(c)
		i += 1
	if cur != "":
		out.append(cur)
	return out


static func _italic_of(bold: bool) -> Font:
	var key := "b" if bold else "r"
	if not _italic.has(key):
		var v := FontVariation.new()
		v.base_font = Style.bold() if bold else Style.regular()
		v.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
		_italic[key] = v
	return _italic[key]
