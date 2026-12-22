class_name CUI
## Building blocks of the management screens (the inline styles of
## DeadPerimeter.jsx: wrap, panel, card, row, lbl, val, h1, h2, btn and
## the sub-components ReportCard, RadioLog, CompactPanel, DonateLink).
## Sizes are CSS pixels of the React screens = logical pixels here.

const CARD_BG := Color(18 / 255.0, 30 / 255.0, 12 / 255.0, 0.9)
const WHITE_TXT := Color("#e8f0e0")
const GOLD := Color("#ffd54a")
const CIV := Color("#88ddff")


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
		_boxes[key] = Style.box(bg, border, border_w, pad_x, pad_y, radius)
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
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", Color(minf(fg.r * 1.35, 1), minf(fg.g * 1.35, 1), minf(fg.b * 1.35, 1), fg.a))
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
static func card(border: Color = C.uib, min_w: float = 110.0, bg: Color = CARD_BG) -> PanelContainer:
	return box(bg, border, 11, 7, min_w)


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


# ── Text ───────────────────────────────────────────────────────────

## One style of text: a plain Label (cheaper) unless it holds emoji,
## which need the Rich block's inline icons.
static func txt(text: String, size: int, color: Color, bold: bool = false, wrap: bool = false, spacing: float = 0.0) -> Control:
	if _has_emoji(text):
		return Rich.make(size, color, bold, wrap, spacing).add(text)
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
static func h1(text: String, color: Color = C.acc, size: int = 24) -> Control:
	return txt(text, size, color, true, false, 0.1)


## h2: 12px bold acc, .05em, 16px above and 7px below.
static func h2(text: String) -> Control:
	return pad(txt(text, 12, C.acc, true, false, 0.05), 0, 16, 0, 7)


## h2 holding a rich block (extra spans).
static func h2_rich(r: Rich) -> Control:
	return pad(r, 0, 16, 0, 7)


## lbl: 9px, txt at 60%, .04em, block, 2px below.
static func lbl(text: String, color: Color = C.txt) -> Control:
	return pad(Rich.make(9, Color(color, color.a * 0.6), false, false, 0.04).add(text), 0, 0, 0, 2)


## val: 17px bold acc.
static func val(text: String, color: Color = C.acc, size: int = 17) -> Control:
	return txt(text, size, color, true)


# ── Bars ───────────────────────────────────────────────────────────

class Bar extends Control:
	var frac: float = 0.0
	var fg: Color = Color.WHITE
	var bg: Color = Color("#1a1a1a")
	var border: Color = Color.TRANSPARENT

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), bg)
		draw_rect(Rect2(0, 0, size.x * clampf(frac, 0.0, 1.0), size.y), fg)
		if border.a > 0.0:
			draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), border, false, 1.0)


static func bar(frac: float, fg: Color, h: float, w: float = 0.0, bg: Color = Color("#1a1a1a"), border: Color = Color.TRANSPARENT) -> Bar:
	var b := Bar.new()
	b.frac = frac
	b.fg = fg
	b.bg = bg
	b.border = border
	b.custom_minimum_size = Vector2(w, h)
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
	var outer := box(rgba(6, 12, 6, 0.9), C.uib, 10 if compact else 12, 6 if compact else 8)
	var wrap := pad(outer, 0, 8, 0, 0)
	var h := hbox(10)
	outer.add_child(h)
	var left := vbox(0)
	left.custom_minimum_size = Vector2(44 if compact else 62, 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var gl := txt(I18n.t("GRADE"), 8, Color(C.txt, 0.6), false, false, 0.08)
	gl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(gl)
	var g := GlowText.new()
	g.text = str(r.get("grade", ""))
	g.font_size = 26 if compact else 40
	g.font = Style.bold()
	g.color = col
	g.glow = Color(col, 0.33)
	g.glow_radius = 12
	g.shadow = Color(0, 0, 0, 0)
	left.add_child(g)
	h.add_child(left)
	var sep := ColorRect.new()
	sep.color = C.uib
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
	var outer := box(rgba(8, 14, 8, 0.7), C.uib, 10, 6)
	var v := vbox(0)
	outer.add_child(v)
	var head := hbox(0)
	head.add_child(txt(I18n.t("📻 RADIO LOG"), 9, Color("#9ad0ff"), true, false, 0.05))
	head.add_child(spacer())
	if log.size() > 4:
		var t := Button.new()
		t.name = "RadioLogToggle"
		t.text = I18n.t("▴ latest only") if open else I18n.t("▾ all {n}", {n = log.size()})
		Style.style_button(t, Color.TRANSPARENT, Color.TRANSPARENT, Color(C.txt, 0.7), 9, false, 0, 0)
		t.pressed.connect(on_toggle)
		head.add_child(t)
	v.add_child(head)
	var rows: Array = log if open else log.slice(0, 4)
	for e: Dictionary in rows:
		var sp := Radio.speaker_info(e)
		var line := hbox(7)
		line.add_child(Face.new(e.get("who")))
		var r := Rich.make(9, C.txt, false, true)
		r.add(str(sp["name"]), Color(sp["color"]), true).add("  " + I18n.t(e["line"], e.get("params", {}) if e.get("params") is Dictionary else {}))
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(r)
		v.add_child(pad(line, 0, 4, 0, 0))
	return pad(outer, 0, 8, 0, 0)


## CompactPanel.jsx: relations, intel, trade stock, the assault note.
static func compact_panel(gs: Dictionary, at_fort: bool, on_change: Callable) -> Control:
	var c := Faction.ensure_compact(gs)
	var CP: Dictionary = DFaction.COMPACT
	var ccol := Color(CP["color"])
	var outer := box(rgba(30, 24, 10, 0.9), ccol, 12, 8)
	var wrap := pad(outer, 0, 6, 0, 0)
	if c["status"] == "destroyed":
		outer.add_child(Rich.make(9, C.txt).add("🏴 ").add(CP["name"], ccol, true).add(" " + I18n.t("— gone. Only their empty depot remains.")))
		return wrap
	var tier := DFaction.tier_of(float(c["standing"]))
	var v := vbox(0)
	outer.add_child(v)
	var top := flow(6)
	var a := vbox(0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.custom_minimum_size = Vector2(300, 0)
	a.add_child(Rich.make(9, C.txt).add("%s %s" % [CP["icon"], CP["name"]], ccol, true, 11)
		.add("  " + I18n.t(str(c["status"]).to_upper()), C.dng if c["status"] == "hostile" else Color("#a8e070"), true))
	a.add_child(para(I18n.t(CP["desc"]) + " " + I18n.t("Led by {name}.", {name = CP["leader"]}), 9, Color(C.txt, 0.75), 300))
	top.add_child(a)
	var b := vbox(2)
	b.custom_minimum_size = Vector2(170, 0)
	var st := I18n.t("Standing {n}/100 · tier {tier}/3", {n = int(c["standing"]), tier = tier + 1})
	if tier >= 2:
		st += " · " + I18n.t("15% discount")
	b.add_child(txt(st, 9, C.txt))
	b.add_child(bar(float(c["standing"]) / 100.0, ccol, 4))
	top.add_child(b)
	v.add_child(top)
	var intel := Rich.make(9, Color("#ffcc88"), false, true)
	intel.add(I18n.t("Intel: about {n} guns in their armory · treasury ≈ {treasury}", {n = int(c["guns"]), treasury = Faction.fmt(c["treasury"])}))
	intel.add(" (%s)" % I18n.t("everything you pay them ends up there"), null, null, 0, false, 0.7)
	v.add_child(pad(intel, 0, 5, 0, 0))
	if c["status"] == "neutral":
		var env := I18n.t("The first purchase today sends an envoy: {n} 🥫 for the trip, no sortie used.", {n = Faction.envoy_food()}) if Faction.envoy_needed(gs) else I18n.t("Envoy already at the compound today: buy freely.")
		v.add_child(pad(para(env, 9, Color(C.txt, 0.8)), 0, 6, 0, 0))
		var stock := flow(4)
		for it: Dictionary in Faction.stock_for(gs):
			var price := Faction.price_of(gs, it)
			var ok := Faction.can_afford(gs, Faction.with_envoy(gs, price)) and (not it.has("gun") or int(c["guns"]) > 0)
			var label := ("🔫 " + I18n.t(DWeapons.WPN[it["gun"]]["name"])) if it.has("gun") else ("📦 " + Faction.fmt(it["give"]))
			var r := Rich.make(9, C.txt).add(label).nl().add(Faction.fmt(price), null, null, 0, false, 0.75)
			var btn := RichButton.new(r)
			btn.name = "Buy_" + str(it["id"])
			style_button(btn, Color("#2a2410"), ccol, C.txt, 9, false, 8, 3)
			btn.set_enabled(ok)
			var id: String = it["id"]
			btn.pressed.connect(func() -> void:
				if Faction.buy(gs, id) != "":
					on_change.call())
			stock.add_child(btn)
		v.add_child(pad(stock, 0, 4, 0, 0))
		v.add_child(pad(para(I18n.t("Better stock at standing 25 and 60. Or pick a squad and launch an assault: kill the colonel or 80% of the garrison to take everything — and lose them as a trade partner for good. Fail, and they turn hostile."), 9, Color(C.txt, 0.7)), 0, 6, 0, 0))
		if at_fort:
			v.add_child(pad(para(I18n.t("Assaults leave from the EXPEDITION screen, on a sortie day."), 9, Color(C.txt, 0.7)), 0, 3, 0, 0))
	else:
		v.add_child(pad(para(I18n.t("Hostile. They raid the fort every 5 days. Assault the compound and finish them to make it stop."), 9, C.dng), 0, 6, 0, 0))
	return wrap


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
	var room := page_w - 34.0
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
static func page(host: Control, max_w: float) -> Array:
	var bg := ColorRect.new()
	bg.color = Color("#030504")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var sbar := scroll.get_v_scroll_bar()
	sbar.add_theme_stylebox_override("scroll", Style.box(Color(0, 0, 0, 0.4), Color.TRANSPARENT, 0, 3, 0))
	sbar.add_theme_stylebox_override("grabber", Style.box(C.uib, Color.TRANSPARENT, 0, 3, 0, 2))
	sbar.add_theme_stylebox_override("grabber_highlight", Style.box(Color("#2e5a1e"), Color.TRANSPARENT, 0, 3, 0, 2))
	sbar.add_theme_stylebox_override("grabber_pressed", Style.box(C.acc, Color.TRANSPARENT, 0, 3, 0, 2))
	host.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", Style.box(C.ui, C.uib, 1, 34, 26))
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.scroll_deadzone = 8
	center.add_child(panel)
	var content := vbox(0)
	panel.add_child(content)
	var fit := func() -> void:
		# CSS content-box: max-width / width are the content's, the
		# padding (34 px a side, less on a phone) comes on top.
		var px := 34.0 if host.size.x >= 560 else 12.0
		panel.add_theme_stylebox_override("panel", Style.box(C.ui, C.uib, 1, px, minf(26.0, px)))
		var w := minf(minf(max_w, host.size.x * 0.94), host.size.x - px * 2 - (0.0 if px > 12 else 8.0))
		panel.custom_minimum_size = Vector2(w + px * 2, 0)
		content.custom_minimum_size = Vector2(w, 0)
		center.custom_minimum_size = Vector2(0, host.size.y - 20)
	host.resized.connect(fit)
	fit.call()
	return [scroll, content, center]
