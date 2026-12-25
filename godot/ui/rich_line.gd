class_name RichLine
## One line of canvas text with emoji drawn as icons (ui/icons.gd), for
## the HUD and the floating numbers: "🔫 150", "+15 🔧  +30 AMMO".
## Icons are 1.1 x the font size, on the text's baseline box.


const KEEP := 1500
## Lines read once: text -> its runs, and [font, size] -> text -> width.
## The same lines are drawn every frame. Emptied when they pile up
## (counters, scores).
static var _read: Dictionary[String, Array] = {}
static var _widths: Dictionary[int, Dictionary] = {}


static func _runs(text: String) -> Array:
	var known: Variant = _read.get(text)
	if known != null:
		return known
	if _read.size() >= KEEP:
		_read.clear()
	var runs := _split(text)
	_read[text] = runs
	return runs


static func _split(text: String) -> Array:
	var runs := []
	var cur := ""
	var i := 0
	while i < text.length():
		var c := text.unicode_at(i)
		if Icons._is_emoji(c):
			var j := i
			while j < text.length() and (Icons._is_emoji(text.unicode_at(j)) or text.unicode_at(j) == 0xFE0F or text.unicode_at(j) == 0x200D):
				j += 1
			if cur != "":
				runs.append(cur)
				cur = ""
			var e := text.substr(i, j - i)
			runs.append({icon = Icons.id_of(e)})
			i = j
			continue
		if c != 0xFE0F:
			cur += char(c)
		i += 1
	if cur != "":
		runs.append(cur)
	return runs


static func width(font: Font, text: String, size: int) -> float:
	var id := font.get_instance_id() * 256 + size
	var known: Dictionary = _widths.get_or_add(id, {})
	var got: Variant = known.get(text)
	if got != null:
		return got
	if known.size() >= KEEP:
		known.clear()
	var w := _measure(font, text, size)
	known[text] = w
	return w


static func _measure(font: Font, text: String, size: int) -> float:
	var w := 0.0
	for r: Variant in _runs(text):
		if r is String:
			w += font.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		elif (r as Dictionary)["icon"] != "":
			w += size * 1.1
	return w


## Draws `text` with its baseline at pos; align -1 left, 0 centre, 1 right.
static func draw(ci: CanvasItem, font: Font, pos: Vector2, text: String, size: int, col: Color, align: int = -1) -> void:
	var x := pos.x
	if align != -1:
		var w := width(font, text, size)
		x -= w / 2.0 if align == 0 else w
	var runs := _runs(text)
	for r: Variant in runs:
		if r is String:
			ci.draw_string(font, Vector2(x, pos.y), r, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
			if runs.size() > 1:
				x += font.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		else:
			var id: String = (r as Dictionary)["icon"]
			if id == "":
				continue
			var s := size * 1.1
			var px := maxi(8, ceili(s))
			var tex := Icons.texture(id, Vector2i(px, px))
			if tex != null:
				ci.draw_texture_rect(tex, Rect2(x, pos.y - s * 0.85, s, s), false, Color(1, 1, 1, col.a))
			x += s
