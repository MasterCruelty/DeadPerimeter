class_name CineIcons
## The emoji the cinematics print inline (🚁 🥫 💊 🎯 🔧), drawn in code
## on a 16 x 16 grid: the web build ships no emoji font. Each icon is a
## retained Canvas2D group, so it costs one draw call per use.


static func draw(ctx: Canvas2D, emoji: String, x: float, y: float, size: float) -> void:
	var p := _painter(emoji)
	if not p.is_valid():
		# The other emoji: the UI icons (ui/icons.gd), as a texture at
		# screen resolution.
		var id: String = Icons.EMOJI.get(emoji, IconsSiege.EMOJI.get(emoji, IconsSortie.EMOJI.get(emoji, "")))
		if id == "" or not Icons.has(id):
			return
		var px := maxi(8, ceili(size * ctx._scale_of(ctx.get_transform())))
		var tex := Icons.texture(id, Vector2i(px, px))
		if tex != null:
			ctx.draw_texture(tex, Rect2(x, y, size, size))
		return
	ctx.save()
	ctx.translate(x, y)
	ctx.scale(size / 16.0, size / 16.0)
	ctx.group("emoji|" + emoji, p)
	ctx.restore()


static func _painter(emoji: String) -> Callable:
	match emoji:
		"🚁": return _heli
		"🥫": return _can
		"💊": return _pill
		"🎯": return _target
		"🔧": return _wrench
	return Callable()


static func _heli(g: Canvas2D) -> void:
	g.fill_style = Color("#3d6a8e")
	g.begin_path()
	g.move_to(2.0, 8.0)
	g.quad_to(3.0, 5.0, 8.0, 5.0)
	g.line_to(11.0, 5.0)
	g.quad_to(14.5, 5.5, 14.5, 9.0)
	g.quad_to(14.0, 12.0, 10.0, 12.0)
	g.line_to(6.0, 12.0)
	g.quad_to(3.0, 12.0, 2.0, 8.0)
	g.fill()
	g.fill_rect(0.0, 7.5, 3.0, 1.4)
	g.fill_style = Color("#bfe3f7")
	g.begin_path()
	g.move_to(10.0, 6.2)
	g.quad_to(13.4, 6.6, 13.6, 9.0)
	g.line_to(10.0, 9.0)
	g.close_path()
	g.fill()
	g.fill_style = Color("#2a2f36")
	g.fill_rect(1.5, 3.0, 13.0, 1.2)
	g.fill_rect(7.6, 3.6, 1.0, 1.8)
	g.fill_rect(5.0, 12.0, 1.0, 2.0)
	g.fill_rect(10.0, 12.0, 1.0, 2.0)
	g.fill_rect(4.0, 13.6, 8.0, 1.0)


static func _can(g: Canvas2D) -> void:
	var body := g.linear_gradient(3.0, 0.0, 13.0, 0.0)
	body.add_stop(0.0, Color("#9aa3ab")).add_stop(0.45, Color("#e4e9ee")).add_stop(1.0, Color("#7d868e"))
	g.fill_style = body
	g.fill_rect(3.0, 3.0, 10.0, 11.0)
	g.fill_style = Color("#c8402e")
	g.fill_rect(3.0, 5.5, 10.0, 6.0)
	g.fill_style = Color("#f3d27a")
	g.fill_rect(5.0, 7.2, 6.0, 2.6)
	g.fill_style = Color("#c9d0d6")
	g.begin_path()
	g.ellipse(8.0, 3.0, 5.0, 1.4, 0.0, 0.0, TAU)
	g.fill()


static func _pill(g: Canvas2D) -> void:
	g.save()
	g.translate(8.0, 8.0)
	g.rotate(-0.75)
	g.fill_style = Color("#e8473a")
	g.begin_path()
	g.arc(-3.0, 0.0, 3.2, PI * 0.5, PI * 1.5)
	g.line_to(0.0, -3.2)
	g.line_to(0.0, 3.2)
	g.close_path()
	g.fill()
	g.fill_style = Color("#f2eee6")
	g.begin_path()
	g.arc(3.0, 0.0, 3.2, -PI * 0.5, PI * 0.5)
	g.line_to(0.0, 3.2)
	g.line_to(0.0, -3.2)
	g.close_path()
	g.fill()
	g.fill_style = Canvas2D.rgba(255, 255, 255, 0.5)
	g.fill_rect(-5.0, -2.2, 3.4, 1.0)
	g.restore()


static func _target(g: Canvas2D) -> void:
	for i in 3:
		g.fill_style = Color("#d8322a") if i % 2 == 0 else Color("#f4f0e8")
		g.begin_path()
		g.arc(8.0, 8.0, 7.0 - i * 2.3, 0.0, TAU)
		g.fill()
	g.fill_style = Color("#d8322a")
	g.begin_path()
	g.arc(8.0, 8.0, 1.2, 0.0, TAU)
	g.fill()
	g.stroke_style = Color("#3a2a1a")
	g.line_width = 1.2
	g.begin_path()
	g.move_to(8.0, 8.0)
	g.line_to(15.0, 1.0)
	g.stroke()


static func _wrench(g: Canvas2D) -> void:
	g.save()
	g.translate(8.0, 8.0)
	g.rotate(-0.78)
	g.fill_style = Color("#9aa4ad")
	g.fill_rect(-1.4, -5.0, 2.8, 11.0)
	g.begin_path()
	g.arc(0.0, -5.2, 3.4, 0.0, TAU)
	g.fill()
	g.begin_path()
	g.arc(0.0, 6.0, 2.4, 0.0, TAU)
	g.fill()
	g.fill_style = Color("#2a2f36")
	g.fill_rect(-1.1, -9.0, 2.2, 4.0)
	g.restore()
