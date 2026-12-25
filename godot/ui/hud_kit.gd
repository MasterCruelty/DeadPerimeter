class_name HudKit
## Parts shared by the siege and the sortie HUD, the pause panel, the
## trade dialog and the radio: plates with cut corners, bars, key caps,
## icons and text. Everything is a handful of draw commands on `ci`;
## the style boxes and icons behind them are made once.

const TXT := Color("#cddcc0")
const DIM := Color("#9db092")
const OK := Color("#8fce58")
const WARN := Color("#f0c040")
const BAD := Color("#ff7566")
const FACE := Color(0.022, 0.036, 0.02, 0.88)
const EDGE := Color("#3d6030")

static var _boxes: Dictionary = {}


## `alpha` in steps, so a fading plate does not make a box per frame.
static func _box(bg: Color, line: Color, cut: int, alpha: float, width: int) -> StyleBoxFlat:
	var a := snappedf(clampf(alpha, 0.0, 1.0), 0.05)
	var key := hash([bg, line, cut, a, width])
	var s: StyleBoxFlat = _boxes.get(key)
	if s == null:
		s = Style.chamfer(Style.box(Color(bg, bg.a * a), Color(line, line.a * a), width), cut)
		_boxes[key] = s
	return s


static func plate(ci: CanvasItem, r: Rect2, line: Color = EDGE, alpha: float = 1.0, edge: Color = Color.TRANSPARENT, bg: Color = FACE, cut: int = 5, width: int = 1) -> void:
	ci.draw_style_box(_box(bg, line, cut, alpha, width), r)
	if edge.a > 0.0:
		ci.draw_rect(Rect2(r.position.x, r.position.y + cut, 3, r.size.y - cut * 2), Color(edge, edge.a * alpha))


## The band across the top of the view, with the lit line under it.
static func band(ci: CanvasItem, h: float) -> void:
	var w := float(World.CW)
	var a := Color(0.035, 0.058, 0.03, 0.96)
	var b := Color(0.014, 0.022, 0.012, 0.86)
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([a, a, b, b]))
	ci.draw_rect(Rect2(0, h, w, 1), Color(0.45, 0.74, 0.25, 0.5))
	ci.draw_rect(Rect2(0, h + 1, w, 3), Color(0, 0, 0, 0.25))


static func rule(ci: CanvasItem, x: float, y0: float, y1: float) -> void:
	ci.draw_rect(Rect2(x, y0, 1, y1 - y0), Color(0.55, 0.75, 0.42, 0.22))


## A level in a trough, lit along its top, cut in `ticks` parts.
static func bar(ci: CanvasItem, r: Rect2, pct: float, col: Color, ticks: int = 0, alpha: float = 1.0) -> void:
	ci.draw_rect(r.grow(1.0), Color(0, 0, 0, 0.75 * alpha))
	ci.draw_rect(r, Color(0.09, 0.115, 0.08, 0.95 * alpha))
	var w := r.size.x * clampf(pct, 0.0, 1.0)
	if w > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), Color(col.darkened(0.16), alpha))
		ci.draw_rect(Rect2(r.position, Vector2(w, maxf(1.0, r.size.y * 0.4))), Color(col.lightened(0.2), alpha))
	for i in range(1, ticks):
		ci.draw_rect(Rect2(r.position.x + r.size.x * i / ticks, r.position.y, 1, r.size.y), Color(0, 0, 0, 0.6 * alpha))


static func level_col(pct: float) -> Color:
	return OK if pct > 0.6 else WARN if pct > 0.3 else BAD


static func text(ci: CanvasItem, x: float, y: float, s: String, size: int, col: Color = TXT, bold: bool = false, align: int = -1) -> void:
	RichLine.draw(ci, Style.bold() if bold else Style.regular(), Vector2(x, y), s, size, col, align)


static func width(s: String, size: int, bold: bool = false) -> float:
	return RichLine.width(Style.bold() if bold else Style.regular(), s, size)


## Text over the picture itself, dark around the letters.
static func over(ci: CanvasItem, x: float, y: float, s: String, size: int, col: Color, bold: bool = false, align: int = -1) -> void:
	var f := Style.bold() if bold else Style.regular()
	if align != -1:
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		x -= w / 2.0 if align == 0 else w
	ci.draw_string_outline(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.01, 0.015, 0.01, 0.85 * col.a))
	ci.draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## The largest size up to `size` at which `s` fits in `w`.
static func fit(s: String, size: int, w: float, bold: bool = false, least: int = 7) -> int:
	while size > least and width(s, size, bold) > w:
		size -= 1
	return size


## `s` at size, squeezed into `w` when it is longer.
static func squeezed(ci: CanvasItem, x: float, y: float, s: String, size: int, w: float, col: Color, bold: bool = false) -> void:
	var tw := width(s, size, bold)
	if tw <= w:
		text(ci, x, y, s, size, col, bold)
		return
	ci.draw_set_transform(Vector2(x, y), 0.0, Vector2(w / tw, 1.0))
	text(ci, 0, 0, s, size, col, bold)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func cut(s: String, size: int, w: float, bold: bool = false) -> String:
	if width(s, size, bold) <= w:
		return s
	while s.length() > 4 and width(s + "…", size, bold) > w:
		s = s.left(s.length() - 1)
	return s + "…"


static func icon(ci: CanvasItem, id: String, x: float, y: float, px: float, alpha: float = 1.0) -> void:
	var n := ceili(px)
	var t := Icons.texture(id, Vector2i(n, n))
	if t != null:
		ci.draw_texture_rect(t, Rect2(x, y, px, px), false, Color(1, 1, 1, alpha))


## A frame painted by UiArt at x, y.
static func art(ci: CanvasItem, f: SpriteCache.Frame, x: float, y: float, tint: Color = Color.WHITE) -> void:
	ci.draw_texture_rect(f.tex, Rect2(x, y, f.w, f.h), false, tint)


## A portrait in a thin frame.
static func face(ci: CanvasItem, who: Variant, x: float, y: float, px: float, ring: Color = EDGE, alpha: float = 1.0) -> void:
	ci.draw_texture_rect(Portrait.frame(who, px).tex, Rect2(x, y, px, px), false, Color(1, 1, 1, alpha))
	ci.draw_rect(Rect2(x - 0.5, y - 0.5, px + 1, px + 1), Color(ring, alpha), false, 1.0)


## A key cap; returns its width. `y` is the text's baseline.
static func key(ci: CanvasItem, x: float, y: float, k: String, size: int = 8, alpha: float = 1.0) -> float:
	k = Pad.label(k)
	var w := maxf(size + 3.0, width(k, size, true) + 6.0)
	var r := Rect2(x, y - size - 0.5, w, size + 4.0)
	ci.draw_style_box(_box(Color("#2a3a22"), Color("#7a9a62"), 2, alpha, 1), r)
	ci.draw_rect(Rect2(x + 1.5, r.end.y - 2.0, w - 3.0, 1.0), Color(0, 0, 0, 0.45 * alpha))
	text(ci, x + w / 2.0, y, k, size, Color(0.92, 1.0, 0.85, alpha), true, 0)
	return w


## "A/D MOVE · C JUMP" as key caps with their words; the whole line is
## squeezed into `max_w`. "[G] X" and "G X" both start with their key.
static func hints(ci: CanvasItem, x: float, y: float, s: String, size: int, max_w: float, alpha: float = 1.0) -> void:
	var parts := s.split(" · ")
	var total := 0.0
	for p in parts:
		var k := p.get_slice(" ", 0)
		total += maxf(size + 3.0, width(Pad.label(k), size, true) + 6.0) + 3.0 + width(p.substr(k.length() + 1), size) + 9.0
	var q := minf(1.0, max_w / maxf(1.0, total - 9.0))
	ci.draw_set_transform(Vector2(x, y), 0.0, Vector2(q, 1.0))
	var at := 0.0
	for p in parts:
		var k := p.get_slice(" ", 0)
		var rest := p.substr(k.length() + 1)
		at += key(ci, at, 0, k, size, alpha) + 3.0
		text(ci, at, 0, rest, size, Color(TXT, 0.92 * alpha))
		at += width(rest, size) + 9.0
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## A letter grade stamped on: large, tilted, landing with a small jolt.
static func grade(ci: CanvasItem, g: String, c: Vector2, px: int, col: Color, age: float, alpha: float = 1.0) -> void:
	var k := 1.0 if Motion.reduced() else 1.0 + 1.1 * pow(1.0 - clampf((age - 220.0) / 200.0, 0.0, 1.0), 2.0)
	var a := alpha if Motion.reduced() else alpha * clampf((age - 200.0) / 120.0, 0.0, 1.0)
	if a <= 0.0:
		return
	var f := Style.bold()
	var w := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	ci.draw_set_transform(c, -0.07, Vector2(k, k))
	ci.draw_arc(Vector2.ZERO, px * 0.62, 0, TAU, 40, Color(col, 0.85 * a), 2.5, true)
	ci.draw_arc(Vector2.ZERO, px * 0.70, 0, TAU, 40, Color(col, 0.35 * a), 1.0, true)
	ci.draw_string_outline(f, Vector2(-w / 2.0, px * 0.33), g, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.7 * a))
	ci.draw_string(f, Vector2(-w / 2.0, px * 0.33), g, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, a))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
