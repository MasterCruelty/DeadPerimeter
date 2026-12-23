class_name RichButton
extends Button
## A Button whose face is any Control (a Rich text block with inline
## icons, several lines): sized to it plus the style's padding. It stays
## a Button, so focus, keys, disabled and the web test hooks work.

var content: Control
var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER


func _init(c: Control, h_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	content = c
	align = h_align
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.minimum_size_changed.connect(_sync)
	if c is RichTextLabel:
		(c as RichTextLabel).finished.connect(_sync)
	c.resized.connect(_sync)
	resized.connect(_layout)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		_layout()
	elif what == NOTIFICATION_ENTER_TREE:
		_sync.call_deferred()


## Button sizes itself from its own text (empty here), so the face's
## size goes into custom_minimum_size; `min_width` is the floor.
var min_width: float = 0.0


func _sync() -> void:
	var sb := get_theme_stylebox("normal")
	var m := sb.get_minimum_size() if sb != null else Vector2.ZERO
	var want := content.get_combined_minimum_size() + m
	want.x = maxf(want.x, min_width)
	want.y = maxf(want.y, CUI.touch_h())
	if want.y > 0.0 and ScreenFit.small_page:
		want.x = maxf(want.x, 34.0)
	if not want.is_equal_approx(custom_minimum_size):
		custom_minimum_size = want


## Enabled / disabled: a hollow key with its text faded, still readable.
func set_enabled(on: bool) -> void:
	disabled = not on
	content.modulate.a = 1.0 if on else 0.62
	add_theme_color_override("font_disabled_color", get_theme_color("font_color"))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW


func _layout() -> void:
	var dm := get_draw_mode()
	var sb := get_theme_stylebox("pressed" if dm == DRAW_PRESSED or dm == DRAW_HOVER_PRESSED else "normal")
	var left := sb.get_margin(SIDE_LEFT) if sb != null else 0.0
	var top := sb.get_margin(SIDE_TOP) if sb != null else 0.0
	var right := sb.get_margin(SIDE_RIGHT) if sb != null else 0.0
	var bottom := sb.get_margin(SIDE_BOTTOM) if sb != null else 0.0
	var cm := content.get_combined_minimum_size()
	var avail := size - Vector2(left + right, top + bottom)
	var x := left
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x = left + maxf(0.0, (avail.x - cm.x) / 2.0)
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x = left + maxf(0.0, avail.x - cm.x)
	content.position = Vector2(x, top + maxf(0.0, (avail.y - cm.y) / 2.0))
	content.size = Vector2(minf(cm.x, avail.x) if align != HORIZONTAL_ALIGNMENT_FILL else avail.x, cm.y)
