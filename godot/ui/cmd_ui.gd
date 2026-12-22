class_name CUI
## Building blocks of the management screens (the inline styles of
## DeadPerimeter.jsx: wrap, panel, card, row, lbl, val, h1, h2, btn and
## the sub-components ReportCard, RadioLog, CompactPanel, DonateLink).
## Sizes are CSS pixels of the React screens = logical pixels here.

const CARD_BG := Plate.FACE
const WHITE_TXT := Color("#e8f0e0")
const GOLD := Color("#ffd54a")
const CIV := Color("#88ddff")


## Texts that say something is wrong (C.dng is made for bars and frames).
const BAD := Color("#ff7566")
const DIM := Color("#93a588")


## Sizes were chosen for a canvas shown larger than drawn. On a small
## screen a page is laid out in CSS pixels, one to one: small print grows
## there to what a hand-held screen needs.
static func fs(size: int) -> int:
	if not ScreenFit.small_page or size >= 14:
		return size
	return 11 if size <= 9 else size + 1


## The least height of a button under a finger.
static func touch_h() -> float:
	return 34.0 if ScreenFit.small_page else 0.0


static func rgba(r: int, g: int, b: int, a: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


# ── Layout ─────────────────────────────────────────────────────────

static func vbox(sep: int = 0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	return v


static func hbox(sep: int = 0, align: BoxContainer.AlignmentMode = BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = align
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	return h


## row: flex, wrap, gap 7px.
static func flow(gap: int = 7, vgap: int = -1) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", gap)
	f.add_theme_constant_override("v_separation", gap if vgap < 0 else vgap)
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	return f


static var _boxes: Dictionary = {}
static var _btn_styles: Dictionary = {}


## Style.box, shared: the pages rebuild often and never change a box.
static func sbox(bg: Color, border: Color, border_w: int, pad_x: float, pad_y: float, radius: int = 0) -> StyleBoxFlat:
	var key := "%s|%s|%d|%s|%s|%d" % [bg.to_html(), border.to_html(), border_w, pad_x, pad_y, radius]
	if not _boxes.has(key):
		_boxes[key] = Style.chamfer(Style.box(bg, border, border_w, pad_x, pad_y), 5) if radius == 0 and border_w > 0 else Style.box(bg, border, border_w, pad_x, pad_y, radius)
	return _boxes[key]


## Style.style_button with its style boxes and fonts made once per look.
static func style_button(b: Button, bg: Color, border: Color, fg: Color, size: int, bold: bool, pad_x: float, pad_y: float, spacing: float = 0.0) -> void:
	var key := "%s|%s|%s|%d|%s|%s|%s|%s" % [bg.to_html(), border.to_html(), fg.to_html(), size, bold, pad_x, pad_y, spacing]
	if not _btn_styles.has(key):
		var proto := Button.new()
		Style.style_button(proto, bg, border, fg, size, bold, pad_x, pad_y, spacing)
		var st := {}
		for k: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			st[k] = proto.get_theme_stylebox(k)
		st["font"] = proto.get_theme_font("font")
		proto.free()
		_btn_styles[key] = st
	var c: Dictionary = _btn_styles[key]
	for k: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, c[k])
	b.add_theme_font_override("font", c["font"])
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Style.ink(fg))
	b.add_theme_color_override("font_hover_color", Style._brighten(Style.ink(fg), 1.35))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# A finger that starts on a button can still scroll the page.
	b.mouse_filter = Control.MOUSE_FILTER_PASS


## A box with a background, a 1 px border and padding.
static func box(bg: Color, border: Color, pad_x: float, pad_y: float, min_w: float = 0.0, border_w: int = 1) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sbox(bg, border, border_w, pad_x, pad_y))
	p.custom_minimum_size = Vector2(min_w, 0)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## card: rgba(18,30,12,.9), border uib, padding 7px 11px, min 110px.
static func card(border: Color = Plate.LINE, min_w: float = 110.0, bg: Color = CARD_BG, edge: Color = Color.TRANSPARENT) -> Plate:
	var p := Plate.make("card", bg, border, edge, 9, 7)
	p.custom_minimum_size = Vector2(min_w, 0)
	return p


## A group of the page: header strip (icon, title, tools on the right)
## over a body. Returns the body; `tools` receives the header's right end.
static func section(parent: Container, icon: String, title: Variant, accent: Color = C.acc, tools: Control = null) -> VBoxContainer:
	var p := Plate.make("section", Plate.DEEP, Plate.LINE, accent, 0, 0)
	p.head_h = 30.0 if ScreenFit.small_page else Plate.HEAD_H
	var v := vbox(0)
	p.add_child(v)
	var head := hbox(7)
	head.custom_minimum_size = Vector2(0, p.head_h)
	if icon != "":
		head.add_child(UiArt.icon(icon, 17))
	var t: Control = title if title is Control else txt(str(title), 12, accent.lerp(Color.WHITE, 0.12), true, false, 0.05)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if t is Label:
		(t as Label).clip_text = false
	head.add_child(t)
	if tools != null:
		tools.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tools)
	v.add_child(pad(head, 9, 0, 9, 0))
	var body := vbox(0)
	v.add_child(pad(body, 9, 8, 9, 10))
	parent.add_child(pad(p, 0, 9, 0, 0))
	return body


## Columns of equal width.
static func grid(cols: int, gap: int = 7) -> GridContainer:
	var g := GridContainer.new()
	g.columns = maxi(1, cols)
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.mouse_filter = Control.MOUSE_FILTER_PASS
	return g


## "🔫 ARMORY" -> "ARMORY": the section header draws its own icon.
static func bare(text: String) -> String:
	return Icons.split(text)[1]


## A box with an explicit padding per side.
static func pad(c: Control, l: float, t: float, r: float, b: float) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", int(l))
	m.add_theme_constant_override("margin_top", int(t))
	m.add_theme_constant_override("margin_right", int(r))
	m.add_theme_constant_override("margin_bottom", int(b))
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(c)
	return m


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A strip with one line to say, coloured on its edge.
static func note(edge: Color, c: Control, bg: Color = Plate.FACE) -> Plate:
	var p := Plate.make("note", bg, Color(edge, 0.45), edge, 10, 6)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if c is Rich or c is Label:
		c.set("autowrap_mode", TextServer.AUTOWRAP_WORD_SMART)
	p.add_child(c)
	return p


# ── Text ───────────────────────────────────────────────────────────

## One style of text: a plain Label (cheaper) unless it holds emoji,
## which need the Rich block's inline icons.
static func txt(text: String, size: int, color: Color, bold: bool = false, wrap: bool = false, spacing: float = 0.0) -> Control:
	if _has_emoji(text):
		return Rich.make(size, color, bold, wrap, spacing).add(text)
	size = fs(size)
	color = Style.ink(BAD if color == C.dng else color)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Style.font(bold, spacing, size))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", roundi(size * 0.12))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _has_emoji(text: String) -> bool:
	for i in text.length():
		if Icons._is_emoji(text.unicode_at(i)):
			return true
	return false


## A wrapping paragraph (min width so it never collapses inside a flow).
static func para(text: String, size: int, color: Color, min_w: float = 0.0) -> Control:
	var r := txt(text, size, color, false, true)
	r.custom_minimum_size = Vector2(min_w, 0)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


## h1: 24px bold acc, letter-spacing .1em.
static func h1(text: String, color: Color = C.acc, size: int = 22) -> Control:
	return txt(text, size, color, true, false, 0.1)


## h2: 12px bold acc, .05em, 16px above and 7px below.
static func h2(text: String) -> Control:
	return pad(txt(text, 12, C.acc, true, false, 0.05), 0, 16, 0, 7)


## h2 holding a rich block (extra spans).
static func h2_rich(r: Rich) -> Control:
	return pad(r, 0, 16, 0, 7)


## lbl: 9px, txt at 60%, .04em, block, 2px below.
static func lbl(text: String, color: Color = C.txt) -> Control:
	return pad(txt(text, 9, Color(color, color.a * 0.75), false, false, 0.04), 0, 0, 0, 2)


## val: 17px bold acc.
static func val(text: String, color: Color = C.acc, size: int = 17) -> Control:
	return txt(text, size, color, true)


# ── Bars ───────────────────────────────────────────────────────────

class Bar extends Control:
	var frac: float = 0.0
	var fg: Color = Color.WHITE
	var bg: Color = Color("#1a1a1a")
	var border: Color = Color.TRANSPARENT
	## Marks that cut the bar in this many parts.
	var ticks: int = 0

	## A trough with the level in it, lit along its top edge.
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#070a06"))
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), border if border.a > 0.0 else Color("#2b3626"), false, 1.0)
		var w := (size.x - 2.0) * clampf(frac, 0.0, 1.0)
		if w > 0.0:
			draw_rect(Rect2(1, 1, w, size.y - 2.0), fg.darkened(0.12))
			draw_rect(Rect2(1, 1, w, maxf(1.0, (size.y - 2.0) * 0.4)), fg.lightened(0.18))
			draw_rect(Rect2(maxf(1.0, w - 0.5), 0.5, 1.0, size.y - 1.0), fg.lightened(0.55))
		if ticks > 1:
			for i in range(1, ticks):
				var x := roundf(size.x * i / ticks) + 0.5
				draw_line(Vector2(x, 1), Vector2(x, size.y - 1), Color(0, 0, 0, 0.55), 1.0)


static func bar(frac: float, fg: Color, h: float, w: float = 0.0, bg: Color = Color("#1a1a1a"), border: Color = Color.TRANSPARENT) -> Bar:
	var b := Bar.new()
	b.frac = frac
	b.fg = fg
	b.bg = bg
	b.border = border
	b.custom_minimum_size = Vector2(w, maxf(5.0, h))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w <= 0.0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## A horizontal rule (hr).
static func hr() -> Control:
	return Style.hr()


# ── Buttons ────────────────────────────────────────────────────────

## btn(bg, bd) with the font size and padding the React button had.
## Text may hold inline emoji; `sub` adds a smaller second line.
static func btn(text: String, bg: Color = Color("#243e12"), bd: Color = C.acc, size: int = 12, pad_x: float = 18, pad_y: float = 8, bold: bool = true, fg: Color = WHITE_TXT, sub: String = "", h_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> RichButton:
	var face: Control
	if sub == "" and not _has_emoji(text):
		face = txt(text, size, fg, bold, false, 0.05 if bold else 0.0)
	else:
		var r := Rich.make(size, fg, bold, false, 0.05 if bold else 0.0).add(text)
		if sub != "":
			r.nl().add(sub, null, false, maxi(7, size - 1), false, 0.7)
		face = r
	var b := RichButton.new(face, h_align)
	style_button(b, bg, bd, fg, size, bold, pad_x, pad_y, 0.05 if bold else 0.0)
	return b


## The small button of the cards (fontSize 8-10, tight padding).
static func sbtn(text: String, bg: Color, bd: Color, size: int, pad_x: float, pad_y: float) -> RichButton:
	return btn(text, bg, bd, size, pad_x, pad_y)


## mbtn: the secondary button (11px, #1a2a12).
static func mbtn(text: String) -> RichButton:
	var r := Rich.make(11, C.txt).add(text)
	var b := RichButton.new(r)
	Style.mbtn(b)
	return b


## Sets enabled / disabled with the faded look.
static func able(b: RichButton, on: bool, tip: String = "") -> RichButton:
	b.set_enabled(on)
	if tip != "":
		b.tooltip_text = tip
	return b


# ── Pieces ─────────────────────────────────────────────────────────

## ReportCard.jsx: grade letter + stats grid, with the record line.
static func report_card(rep: Variant, title: String, record: Variant = null, compact: bool = false) -> Control:
	if not (rep is Dictionary):
		return Control.new()
	var r: Dictionary = rep
	var col := Color(Report.GRADE_COL.get(r.get("grade", ""), C.txt.to_html()))
	var outer: PanelContainer = box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0, 0, 0) if compact else box(rgba(6, 12, 6, 0.9), Plate.LINE, 12, 8)
	var wrap := pad(outer, 0, 0 if compact else 8, 0, 0)
	var h := hbox(10)
	outer.add_child(h)
	var left := vbox(0)
	left.custom_minimum_size = Vector2(44 if compact else 62, 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var gl := txt(I18n.t("GRADE"), 9, Color(C.txt, 0.6), false, false, 0.08)
	gl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(gl)
	var g := GlowText.new()
	g.text = str(r.get("grade", ""))
	g.font_size = 34 if compact else 44
	g.font = Style.bold()
	g.color = col
	g.glow = Color(col, 0.33)
	g.glow_radius = 12
	g.shadow = Color(0, 0, 0, 0)
	left.add_child(g)
	h.add_child(left)
	var sep := ColorRect.new()
	sep.color = Plate.LINE
	sep.custom_minimum_size = Vector2(1, 0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sep)
	var right := vbox(0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	if title != "":
		right.add_child(pad(txt(title, 10, C.acc, true, false, 0.06), 0, 0, 0, 4))
	var grid := flow(12, 2)
	right.add_child(grid)
	for row: Array in Report.report_rows(r):
		var cell := hbox(6)
		cell.custom_minimum_size = Vector2(118, 16)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(txt(str(row[0]), 10, Color(C.txt, 0.65)))
		cell.add_child(spacer())
		cell.add_child(txt(Report.num(row[1]), 10, C.txt, true))
		grid.add_child(cell)
	if record is Dictionary:
		var rec: Dictionary = record
		var best: Variant = rec.get("best")
		if rec.get("isNew", false):
			var line := I18n.t("★ NEW RECORD — was {g} · {s}", {g = best["grade"], s = Report.num(best["score"])}) if best is Dictionary else I18n.t("★ NEW RECORD")
			right.add_child(pad(txt(line, 11, GOLD, true, false, 0.08), 0, 4, 0, 0))
		elif best is Dictionary:
			right.add_child(pad(txt(I18n.t("Best here: {g} · {s}", {g = best["grade"], s = Report.num(best["score"])}), 10, Color(C.txt, 0.7)), 0, 4, 0, 0))
	return wrap


## RadioLog.jsx: the last lines heard on the net, each with its speaker.
static func radio_log(open: bool, on_toggle: Callable) -> Control:
	var log := Radio.radio_log()
	if log.is_empty():
		return Control.new()
	var t: Button = null
	if log.size() > 4:
		t = Button.new()
		t.name = "RadioLogToggle"
		t.text = I18n.t("▴ latest only") if open else I18n.t("▾ all {n}", {n = log.size()})
		Style.style_button(t, Color("#142030"), Color("#3a5a7a"), C.txt, fs(9), false, 8, 1)
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		t.pressed.connect(on_toggle)
	var host := vbox(0)
	var v := section(host, "radio", bare(I18n.t("📻 RADIO LOG")), Color("#7ab8f0"), t)
	var rows: Array = log if open else log.slice(0, 4)
	for i in rows.size():
		var e: Dictionary = rows[i]
		var sp := Radio.speaker_info(e)
		var line := hbox(9)
		var face := Face.new(e.get("who"), 34)
		face.ring = Color(sp["color"]).lerp(Color("#3a4a30"), 0.5)
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(face)
		var say := vbox(0)
		say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		say.add_child(txt(str(sp["name"]), 10, Color(sp["color"]), true))
		say.add_child(para(I18n.t(e["line"], e.get("params", {}) if e.get("params") is Dictionary else {}), 10, C.txt))
		line.add_child(say)
		v.add_child(pad(line, 0, 0 if i == 0 else 6, 0, 0))
	return host


## CompactPanel.jsx: relations, intel, trade stock, the assault note.
## It looks like their paper, not like our terminal: khaki, stencil
## band, the colonel's photograph clipped to it, crates with a price.
static func compact_panel(gs: Dictionary, at_fort: bool, on_change: Callable) -> Control:
	var c := Faction.ensure_compact(gs)
	var CP: Dictionary = DFaction.COMPACT
	var ccol := Color(CP["color"])
	var outer := Dossier.new()
	outer.mouse_filter = Control.MOUSE_FILTER_PASS
	var pd := 14 if ScreenFit.small_page else 18
	var sb := Style.box(Color("#221c10"), Color("#8a7038"), 1, pd, 12)
	outer.add_theme_stylebox_override("panel", sb)
	var wrap := pad(outer, 0, 9, 0, 0)
	if c["status"] == "destroyed":
		outer.add_child(Rich.make(10, C.txt, false, true).add("🏴 ").add(CP["name"], ccol, true).add(" " + I18n.t("— gone. Only their empty depot remains.")))
		return wrap
	sb.content_margin_top = 18
	var hostile: bool = c["status"] == "hostile"
	var tier := DFaction.tier_of(float(c["standing"]))
	var v := vbox(0)
	outer.add_child(v)
	var top := hbox(12)
	v.add_child(top)
	var face := Face.new({npc = "voss"}, 62)
	face.ring = ccol.lerp(Color("#3a3018"), 0.3)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(face)
	var a := vbox(3)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(a)
	var nm := flow(10, 0)
	nm.add_child(Rich.make(15, ccol, true).add("%s %s" % [CP["icon"], CP["name"]]))
	var stamp := txt(I18n.t(str(c["status"]).to_upper()), 11, BAD if hostile else Color("#b8e080"), true, false, 0.12)
	stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.add_child(stamp)
	a.add_child(nm)
	a.add_child(para(I18n.t(CP["desc"]) + " " + I18n.t("Led by {name}.", {name = CP["leader"]}), 9, Color("#d8ccaa"), 120))
	var st := I18n.t("Standing {n}/100 · tier {tier}/3", {n = int(c["standing"]), tier = tier + 1})
	if tier >= 2:
		st += " · " + I18n.t("15% discount")
	a.add_child(txt(st, 10, ccol, true))
	a.add_child(Standing.new(float(c["standing"]) / 100.0, BAD if hostile else ccol))
	var intel := Rich.make(9, Color("#ffcc88"), false, true)
	intel.add(I18n.t("Intel: about {n} guns in their armory · treasury ≈ {treasury}", {n = int(c["guns"]), treasury = Faction.fmt(c["treasury"])}))
	intel.add(" (%s)" % I18n.t("everything you pay them ends up there"), null, null, 0, false, 0.8)
	v.add_child(pad(intel, 0, 8, 0, 0))
	if c["status"] == "neutral":
		var env := I18n.t("The first purchase today sends an envoy: {n} 🥫 for the trip, no sortie used.", {n = Faction.envoy_food()}) if Faction.envoy_needed(gs) else I18n.t("Envoy already at the compound today: buy freely.")
		v.add_child(pad(para(env, 9, Color("#d8ccaa")), 0, 5, 0, 6))
		var stock := flow(6)
		for it: Dictionary in Faction.stock_for(gs):
			stock.add_child(_lot(gs, it, int(c["guns"]) > 0, ccol, on_change))
		v.add_child(stock)
		v.add_child(pad(para(I18n.t("Better stock at standing 25 and 60. Or pick a squad and launch an assault: kill the colonel or 80% of the garrison to take everything — and lose them as a trade partner for good. Fail, and they turn hostile."), 9, Color("#d8ccaa")), 0, 8, 0, 0))
		if at_fort:
			v.add_child(pad(para(I18n.t("Assaults leave from the EXPEDITION screen, on a sortie day."), 9, Color("#d8ccaa")), 0, 3, 0, 0))
	else:
		v.add_child(pad(para(I18n.t("Hostile. They raid the fort every 5 days. Assault the compound and finish them to make it stop."), 10, C.dng), 0, 6, 0, 0))
	return wrap


## One lot of the Compact's stock: what it is, drawn, and its price.
static func _lot(gs: Dictionary, it: Dictionary, has_guns: bool, ccol: Color, on_change: Callable) -> RichButton:
	var price := Faction.price_of(gs, it)
	var ok := Faction.can_afford(gs, Faction.with_envoy(gs, price)) and (not it.has("gun") or has_guns)
	var v := vbox(3)
	var pic: Control
	if it.has("gun"):
		pic = UiArt.gun_pic(it["gun"], 88, 28, Color(1.25, 1.22, 1.15))
	else:
		pic = hbox(4, BoxContainer.ALIGNMENT_CENTER)
		pic.add_child(UiArt.BuildPic.new("crate", Vector2(34, 28)))
		pic.add_child(UiArt.icon(Icons.id_of(Faction.ICON[(it["give"] as Dictionary).keys()[0]]), 20))
	v.add_child(pic)
	var label := txt(I18n.t(DWeapons.WPN[it["gun"]]["name"]) if it.has("gun") else Faction.fmt(it["give"]), 10, WHITE_TXT, true)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(label)
	var cost := txt(Faction.fmt(price), 10, Color("#ffdf9a"))
	cost.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(cost)
	var b := RichButton.new(v)
	b.name = "Buy_" + str(it["id"])
	style_button(b, Color("#33290f"), ccol.darkened(0.25), C.txt, 9, false, 8, 5)
	b.min_width = 104
	b.set_enabled(ok)
	var id: String = it["id"]
	b.pressed.connect(func() -> void:
		if Faction.buy(gs, id) != "":
			on_change.call())
	return b


## The Compact's sheet: a stencilled band across the top, a worn fold
## and rivets.
class Dossier:
	extends PanelContainer

	func _draw() -> void:
		var w := size.x
		draw_rect(Rect2(1, 1, w - 2, 7), Color("#3a2e14"))
		var x := 2.0
		while x < w - 12:
			draw_colored_polygon(PackedVector2Array([Vector2(x + 5, 1), Vector2(x + 11, 1), Vector2(x + 6, 8), Vector2(x, 8)]), Color("#b08a3a"))
			x += 14.0
		var hi := Color(1.0, 0.8, 0.45, 0.07)
		var lo := Color(1.0, 0.8, 0.45, 0.0)
		draw_polygon(PackedVector2Array([Vector2(1, 8), Vector2(w - 1, 8), Vector2(w - 1, 70), Vector2(1, 70)]), PackedColorArray([hi, hi, lo, lo]))
		for q: Vector2 in [Vector2(7, size.y - 7), Vector2(w - 7, size.y - 7)]:
			draw_circle(q, 2.4, Color("#8a7038"))
			draw_circle(q + Vector2(-0.6, -0.6), 0.9, Color("#e0c888"))


## The standing with the Compact, with the marks where the stock grows.
class Standing:
	extends Control
	var frac: float
	var col: Color

	func _init(f: float, c: Color) -> void:
		frac = clampf(f, 0.0, 1.0)
		col = c
		custom_minimum_size = Vector2(0, 10)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 1, size.x, 7), Color("#120e06"))
		draw_rect(Rect2(0, 1, size.x * frac, 7), col.darkened(0.15))
		draw_rect(Rect2(0, 1, size.x * frac, 3), col.lightened(0.15))
		draw_rect(Rect2(0, 1, size.x, 7), Color("#6a5628"), false, 1.0)
		for t: float in [0.25, 0.6]:
			draw_line(Vector2(size.x * t, 0), Vector2(size.x * t, 10), Color("#ffe0a0") if frac >= t else Color("#7a6a40"), 1.5)


## DonateLink.jsx
static func donate() -> Button:
	var d := Button.new()
	d.name = "Donate"
	var parts := Icons.split(I18n.t("🍺 Buy me a beer"))
	d.text = parts[1]
	d.icon = Icons.texture(parts[0], Vector2i(14, 14))
	Style.style_button(d, Color("#2a2410"), Color("#7a6420"), Color("#e8c860"), 11, false, 12, 5, 0.04)
	d.tooltip_text = "paypal.me/mastercruelty"
	d.pressed.connect(func() -> void: Links.open(Links.DONATE_URL))
	return d


## A stat cell of the end screens: label over a big value.
static func stat(label: String, value: String, size: int = 20) -> Control:
	var c := card()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := vbox(0)
	c.add_child(v)
	var l := Rich.make(9, Color(C.txt, 0.6), false, false, 0.04).add(I18n.t(label))
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pad(l, 0, 0, 0, 2))
	var x := val(value, C.acc, size)
	x.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(x)
	return c


## Narrow windows (a phone: the page is laid out in CSS pixels): lines
## that would not fit wrap, as they did in the browser.
static func reflow(box: Control, page_w: float) -> void:
	if page_w >= 600:
		return
	var room := page_w - 62.0
	for n: Node in box.find_children("*", "Control", true, false):
		if n is Label or n is RichTextLabel:
			var c := n as Control
			var button := n.get_parent() as RichButton
			var limit := room - (44.0 if button != null else 0.0)
			if c.get_combined_minimum_size().x <= limit:
				continue
			c.set("autowrap_mode", TextServer.AUTOWRAP_WORD_SMART)
			if c.size_flags_horizontal == Control.SIZE_SHRINK_CENTER:
				c.set("horizontal_alignment", HORIZONTAL_ALIGNMENT_CENTER)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if button != null:
				c.custom_minimum_size.x = limit
			elif c.custom_minimum_size.x > limit:
				c.custom_minimum_size.x = 0


## The scrolling page every management screen sits on (wrap + panel):
## returns [scroll, panel content box]. The panel is `max_w` wide at
## most (94% of the view) plus the panel padding, centred.
static func page(host: Control, max_w: float, framed: bool = false) -> Array:
	var bg := ColorRect.new()
	bg.color = Color("#070b06")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Gfx.level != Gfx.LOW:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://ui/page.gdshader")
		bg.material = mat
	host.add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_look(scroll)
	host.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.scroll_deadzone = 8
	center.add_child(panel)
	var content := vbox(0)
	panel.add_child(content)
	var fit := func() -> void:
		# The width is the content's, the padding comes on top.
		var narrow := host.size.x < 560
		var px := (12.0 if narrow else 28.0) if framed else (7.0 if narrow else 14.0)
		if framed:
			var sb := Style.panel_box(px)
			sb.content_margin_top = 14.0 if narrow else 22.0
			sb.content_margin_bottom = sb.content_margin_top
			panel.add_theme_stylebox_override("panel", sb)
		else:
			panel.add_theme_stylebox_override("panel", sbox(Color.TRANSPARENT, Color.TRANSPARENT, 0, px, 10.0))
		var w := minf(max_w, host.size.x - px * 2 - 8.0)
		panel.custom_minimum_size = Vector2(w + px * 2, 0)
		content.custom_minimum_size = Vector2(w, 0)
		var mat := bg.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("size", host.size)
			mat.set_shader_parameter("px", SpriteCache.screen_scale())
	host.resized.connect(fit)
	scroll.resized.connect(func() -> void: center.custom_minimum_size = Vector2(0, scroll.size.y) if framed else Vector2.ZERO)
	fit.call()
	return [scroll, content, center]


## The two strips of a page that do not scroll: [top, foot]. The page
## in `scroll` keeps the room between them.
static func strips(host: Control, scroll: ScrollContainer) -> Array:
	var out := []
	for top: bool in [true, false]:
		var p := PanelContainer.new()
		p.name = "Top" if top else "Foot"
		p.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		var s := Style.box(Color("#0c130a"), Color("#3d6030"), 0, 10, 5)
		if top:
			s.border_width_bottom = 1
		else:
			s.border_width_top = 1
			p.grow_vertical = Control.GROW_DIRECTION_BEGIN
		s.shadow_color = Color(0, 0, 0, 0.6)
		s.shadow_size = 6
		p.add_theme_stylebox_override("panel", s)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		host.add_child(p)
		p.resized.connect(func() -> void:
			if top:
				scroll.offset_top = p.size.y
			else:
				scroll.offset_bottom = -p.size.y)
		out.append(p)
	return out


## Empties a strip (its parts are rebuilt).
static func clear(c: Control) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()


## The scroll bar of the pages.
static func scroll_look(scroll: ScrollContainer) -> void:
	var sbar := scroll.get_v_scroll_bar()
	sbar.add_theme_stylebox_override("scroll", Style.box(Color(0, 0, 0, 0.45), Color.TRANSPARENT, 0, 3, 0))
	for q: Array in [["grabber", "#3a5a2c"], ["grabber_highlight", "#5a8a40"], ["grabber_pressed", "#72bc40"]]:
		sbar.add_theme_stylebox_override(q[0], Style.box(Color(str(q[1])), Color.TRANSPARENT, 0, 3, 0, 3))
