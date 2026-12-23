class_name Plate
extends PanelContainer
## A plate of the terminal: cut corners, light falling on it from above,
## and marks that say what it is. Kinds:
##   card     a cell of a list, with an optional coloured edge
##   section  a group of the page: header strip with icon, title, tools
##   note     a one-line strip with a coloured edge
## Drawn once and kept by the engine; nothing here runs per frame.

const LINE := Color("#2f4a24")
const FACE := Color(0.055, 0.083, 0.045, 0.96)
const DEEP := Color(0.030, 0.047, 0.026, 0.96)
const HEAD_H := 25.0

var kind: String = "card"
## Coloured edge on the left; transparent for none.
var edge: Color = Color.TRANSPARENT
var line: Color = LINE
var head_h: float = 0.0

static var _styles: Dictionary = {}


static func make(k: String, bg: Color = FACE, border: Color = LINE, edge_col: Color = Color.TRANSPARENT, pad_x: float = 10, pad_y: float = 8) -> Plate:
	var p := Plate.new()
	p.kind = k
	p.edge = edge_col
	p.line = border
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", _style(bg, border, pad_x, pad_y, 7 if k == "section" else 5, edge_col.a > 0.0))
	return p


static func _style(bg: Color, border: Color, px: float, py: float, cut: int, edged: bool) -> StyleBoxFlat:
	var key := "%s|%s|%s|%s|%d|%s" % [bg.to_html(), border.to_html(), px, py, cut, edged]
	if not _styles.has(key):
		var s := Style.chamfer(Style.box(bg, border, 1, px, py), cut)
		if edged:
			s.content_margin_left = px + 3.0
		_styles[key] = s
	return _styles[key]


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cut := 7.0 if kind == "section" else 5.0
	if kind == "section":
		# Header strip: a lighter band, the group's colour as a tab, and
		# hazard ticks at the far end.
		var top := PackedVector2Array([Vector2(cut, 1), Vector2(w - cut, 1), Vector2(w - 1, cut), Vector2(w - 1, head_h), Vector2(1, head_h), Vector2(1, cut)])
		var a := edge if edge.a > 0.0 else C.acc
		draw_colored_polygon(top, Color(a.lerp(Color("#1a2614"), 0.86), 0.95))
		draw_rect(Rect2(1, head_h, w - 2, 1), Color(a, 0.45))
		draw_colored_polygon(PackedVector2Array([Vector2(1, cut), Vector2(4, cut - 3), Vector2(4, head_h), Vector2(1, head_h)]), a)
	else:
		var g := minf(40.0, h - cut - 1.0)
		var hi := Color(0.75, 1.0, 0.62, 0.075)
		var lo := Color(0.75, 1.0, 0.62, 0.0)
		var mid := hi.lerp(lo, (cut - 1.0) / maxf(1.0, g))
		draw_polygon(PackedVector2Array([Vector2(cut, 1), Vector2(w - cut, 1), Vector2(w - 1, cut), Vector2(w - 1, g), Vector2(1, g), Vector2(1, cut)]), PackedColorArray([hi, hi, mid, lo, lo, mid]))
		draw_line(Vector2(cut, 1.0), Vector2(w - cut, 1.0), Color(1, 1, 1, 0.05), 1.0)
		if edge.a > 0.0:
			draw_colored_polygon(PackedVector2Array([Vector2(0, cut), Vector2(3, cut - 3), Vector2(3, h - cut + 3), Vector2(0, h - cut)]), edge)
