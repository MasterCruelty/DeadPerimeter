class_name Icons
## Icons drawn in code for the emoji the React screens show (the web
## build has no emoji font, and shipping one would add megabytes).
##
## Icons.texture("beer", Vector2i(14, 14)) returns a texture that lays
## out at 14 x 14 logical pixels but holds screen-resolution pixels, so
## it stays sharp at any window size. Screens fetch textures again when
## the window scale changes (SpriteCache clears its frames then).
##
## Strings keep their emoji (they are the dictionary keys); split()
## separates a leading emoji from the text so the screen can draw it.

## Emoji -> icon id.
const EMOJI := {"👁": "eye", 
	"🍺": "beer", "🎵": "music", "🔊": "sound", "🔇": "muted", "🧟": "zombie",
	"🇬🇧": "flag_en", "🇮🇹": "flag_it",
}


## "🍺 Buy me a beer" -> ["beer", "Buy me a beer"]; text without a
## leading emoji -> ["", text]. An emoji with no icon is dropped rather
## than shown as a missing-glyph box.
static func split(text: String) -> Array[String]:
	if text.is_empty() or not _is_emoji(text.unicode_at(0)):
		return ["", text]
	var i := 0
	while i < text.length() and (_is_emoji(text.unicode_at(i)) or text.unicode_at(i) == 0xFE0F or text.unicode_at(i) == 0x200D):
		i += 1
	var emoji := text.substr(0, i)
	var rest := text.substr(i).strip_edges(true, false)
	var id := id_of(emoji)
	if id.is_empty():
		push_warning("no icon for %s" % emoji)
	return [id, rest]


static func _is_emoji(c: int) -> bool:
	return (c >= 0x1F000 and c <= 0x1FAFF) or c == 0x2B50 or c == 0x23F8 or IconsCommand.EXTRA.has(c) or c == 0x231B or c == 0x26D3


## Icon id of an emoji ("" when none is drawn); the variation selector
## (U+FE0F) is ignored.
static func id_of(emoji: String) -> String:
	var e := emoji.replace("\uFE0F", "")
	return EMOJI.get(e, IconsSiege.EMOJI.get(e, IconsCommand.EMOJI.get(e, IconsSortie.EMOJI.get(e, ""))))


static func has(id: String) -> bool:
	return _painter(id).is_valid()


## Texture of icon `id`, laid out at `size` logical pixels. Every icon
## gets the same finish, whatever it shows: a dark contour like the one
## around the figures, and colours a shade drier than the paint.
static func texture(id: String, size: Vector2i) -> Texture2D:
	var paint := _painter(id)
	if not paint.is_valid():
		return null
	if _tex_scale != SpriteCache.screen_scale():
		_tex.clear()
		_tex_scale = SpriteCache.screen_scale()
	var key := "%s|%dx%d" % [id, size.x, size.y]
	var tex: ImageTexture = _tex.get(key)
	if tex != null:
		return tex
	var flat := FLAT.has(id)
	var w := float(size.x)
	var h := float(size.y)
	# Room for the contour inside the box.
	var m := 0.0 if flat else maxf(0.4, minf(w, h) * 0.045)
	var img := SpriteCache.render(Rect2(0, 0, w, h), func(T: VecCanvas) -> void:
		T.translate(m, m)
		T.scale((w - m * 2.0) / w, (h - m * 2.0) / h)
		paint.call(T, w, h), minf(SpriteCache.screen_scale(), SpriteCache.MAX_K))
	if not flat:
		img = finish(img, m * SpriteCache.screen_scale())
	tex = ImageTexture.create_from_image(img)
	tex.set_size_override(size)
	_tex[key] = tex
	return tex


## Icons with a frame of their own.
const FLAT: Array[String] = ["flag_en", "flag_it", "zombie", "pause"]
const CONTOUR := Color(0.03, 0.045, 0.025, 0.85)
static var _tex: Dictionary[String, ImageTexture] = {}
static var _tex_scale: float = 0.0


## The picture over its own dark silhouette, `r` pixels wider.
static func finish(img: Image, r: float) -> Image:
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var size := img.get_size()
	var all := Rect2i(Vector2i.ZERO, size)
	var dark := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	dark.fill(CONTOUR)
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var d := maxi(1, roundi(r))
	for o: Vector2i in [Vector2i(d, 0), Vector2i(-d, 0), Vector2i(0, d), Vector2i(0, -d), Vector2i(d, d), Vector2i(-d, -d), Vector2i(d, -d), Vector2i(-d, d)]:
		out.blend_rect_mask(dark, img, all, o)
	img.adjust_bcs(1.0, 1.04, 0.82)
	out.blend_rect(img, all, Vector2i.ZERO)
	return out


static func _painter(id: String) -> Callable:
	match id:
		"beer": return _beer
		"music": return _music
		"sound": return _sound.bind(false)
		"muted": return _sound.bind(true)
		"flag_en": return _flag_en
		"flag_it": return _flag_it
		"zombie": return _zombie
	var p := IconsSiege.painter(id)
	if not p.is_valid():
		p = IconsGear.painter(id)
	return p if p.is_valid() else IconsCommand.painter(id)


# ── Painters (box 0..w x 0..h) ─────────────────────────────────────

static func _beer(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	# handle
	T.stroke_style = Color("#c9d2d6")
	T.line_width = 1.6
	T.begin_path()
	T.move_to(11.5, 6.0)
	T.bezier_to(15.6, 6.0, 15.6, 12.0, 11.5, 12.0)
	T.stroke()
	# glass with beer
	T.begin_path()
	T.move_to(2.5, 4.5)
	T.line_to(12.0, 4.5)
	T.line_to(11.6, 14.4)
	T.quad_to(11.5, 15.3, 10.6, 15.3)
	T.line_to(3.9, 15.3)
	T.quad_to(3.0, 15.3, 2.9, 14.4)
	T.close_path()
	T.stroke_style = Color("#3a2a10")
	T.line_width = 0.8
	T.stroke()
	T.fill_style = T.linear_gradient(2.5, 0.0, 12.0, 0.0) \
		.add_stop(0.0, Color("#f6c445")).add_stop(0.45, Color("#e89a1a")).add_stop(1.0, Color("#b8670c"))
	T.fill()
	# glass shine + bubbles
	T.fill_style = Paint.rgba(255, 250, 220, 0.55)
	T.fill_rect(4.0, 6.5, 1.0, 7.0)
	T.fill_style = Paint.rgba(255, 240, 190, 0.8)
	for b: Vector3 in [Vector3(7.5, 9.0, 0.6), Vector3(9.0, 12.0, 0.5), Vector3(6.6, 12.8, 0.45)]:
		T.begin_path()
		T.arc(b.x, b.y, b.z, 0.0, TAU)
		T.fill()
	# foam
	T.fill_style = T.linear_gradient(0.0, 1.0, 0.0, 6.0).add_stop(0.0, Color("#ffffff")).add_stop(1.0, Color("#e6e0d2"))
	T.begin_path()
	T.arc(3.6, 4.6, 2.0, PI * 0.5, PI * 1.6)
	T.arc(6.2, 2.9, 2.3, PI * 1.05, PI * 1.85)
	T.arc(9.4, 3.1, 2.2, PI * 1.15, PI * 1.95)
	T.arc(11.4, 4.8, 1.7, PI * 1.4, PI * 2.5)
	T.close_path()
	T.fill()


static func _music(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	var col := Color("#c8d8f0")
	T.fill_style = col
	# beamed eighth notes
	T.begin_path()
	T.move_to(5.0, 3.6)
	T.line_to(14.0, 1.6)
	T.line_to(14.0, 4.0)
	T.line_to(5.0, 6.0)
	T.close_path()
	T.fill()
	T.fill_rect(5.0, 4.0, 1.3, 8.6)
	T.fill_rect(12.7, 2.0, 1.3, 8.6)
	for c: Vector2 in [Vector2(3.6, 12.8), Vector2(11.3, 10.8)]:
		T.begin_path()
		T.ellipse(c.x, c.y, 2.5, 1.8, -0.4, 0.0, TAU)
		T.fill()


static func _sound(T: VecCanvas, w: float, h: float, muted: bool) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = Color("#b8c4cc")
	T.begin_path()
	T.move_to(1.5, 6.0)
	T.line_to(4.5, 6.0)
	T.line_to(8.5, 2.5)
	T.line_to(8.5, 13.5)
	T.line_to(4.5, 10.0)
	T.line_to(1.5, 10.0)
	T.close_path()
	T.fill()
	T.line_cap = "round"
	T.line_width = 1.3
	if muted:
		T.stroke_style = Color("#cc3333")
		T.begin_path()
		T.move_to(10.5, 5.5)
		T.line_to(15.0, 10.5)
		T.move_to(15.0, 5.5)
		T.line_to(10.5, 10.5)
		T.stroke()
		return
	T.stroke_style = Color("#b8c4cc")
	for r: float in [3.0, 5.6]:
		T.begin_path()
		T.arc(9.0, 8.0, r, -0.85, 0.85)
		T.stroke()


static func _flag_frame(T: VecCanvas, w: float, h: float) -> void:
	T.begin_path()
	T.rect(0.5, 0.5, w - 1.0, h - 1.0)
	T.clip()


static func _flag_it(T: VecCanvas, w: float, h: float) -> void:
	T.save()
	_flag_frame(T, w, h)
	var third := (w - 1.0) / 3.0
	T.fill_style = Color("#009246")
	T.fill_rect(0.5, 0.5, third, h - 1.0)
	T.fill_style = Color("#f1f2f1")
	T.fill_rect(0.5 + third, 0.5, third, h - 1.0)
	T.fill_style = Color("#ce2b37")
	T.fill_rect(0.5 + third * 2.0, 0.5, third, h - 1.0)
	T.restore()
	_flag_shine(T, w, h)


static func _flag_en(T: VecCanvas, w: float, h: float) -> void:
	T.save()
	_flag_frame(T, w, h)
	T.translate(0.5, 0.5)
	T.scale((w - 1.0) / 60.0, (h - 1.0) / 30.0)
	T.fill_style = Color("#012169")
	T.fill_rect(0.0, 0.0, 60.0, 30.0)
	# white saltire, then the red one offset counter-clockwise
	T.stroke_style = Color("#ffffff")
	T.line_width = 6.0
	T.begin_path()
	T.move_to(0.0, 0.0)
	T.line_to(60.0, 30.0)
	T.move_to(60.0, 0.0)
	T.line_to(0.0, 30.0)
	T.stroke()
	T.stroke_style = Color("#c8102e")
	T.line_width = 2.0
	for s: Array in [[Vector2(0, 0), Vector2(30, 15), Vector2(0, -1)], [Vector2(60, 30), Vector2(30, 15), Vector2(0, 1)],
			[Vector2(60, 0), Vector2(30, 15), Vector2(1, 0)], [Vector2(0, 30), Vector2(30, 15), Vector2(-1, 0)]]:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var o: Vector2 = s[2]
		T.begin_path()
		T.move_to(a.x + o.x * 1.3, a.y + o.y * 1.3)
		T.line_to(b.x + o.x * 1.3, b.y + o.y * 1.3)
		T.stroke()
	# white cross, red cross
	T.fill_style = Color("#ffffff")
	T.fill_rect(25.0, 0.0, 10.0, 30.0)
	T.fill_rect(0.0, 10.0, 60.0, 10.0)
	T.fill_style = Color("#c8102e")
	T.fill_rect(27.0, 0.0, 6.0, 30.0)
	T.fill_rect(0.0, 12.0, 60.0, 6.0)
	T.restore()
	_flag_shine(T, w, h)


static func _flag_shine(T: VecCanvas, w: float, h: float) -> void:
	T.fill_style = T.linear_gradient(0.0, 0.0, 0.0, h) \
		.add_stop(0.0, Paint.rgba(255, 255, 255, 0.18)).add_stop(0.5, Paint.rgba(255, 255, 255, 0.0)).add_stop(1.0, Paint.rgba(0, 0, 0, 0.2))
	T.fill_rect(0.5, 0.5, w - 1.0, h - 1.0)
	T.stroke_style = Paint.rgba(0, 0, 0, 0.6)
	T.line_width = 1.0
	T.stroke_rect(0.5, 0.5, w - 1.0, h - 1.0)


## The title screen's zombie: a rotting walker reaching out, drawn with
## the actor rig, over a soft green glow.
static func _zombie(T: VecCanvas, w: float, h: float) -> void:
	T.fill_style = T.radial_gradient(w * 0.5, h * 0.5, 0.0, w * 0.5, h * 0.5, w * 0.5) \
		.add_stop(0.0, Paint.rgba(120, 200, 80, 0.32)).add_stop(0.6, Paint.rgba(120, 200, 80, 0.1)).add_stop(1.0, Paint.rgba(120, 200, 80, 0.0))
	T.fill_rect(0.0, 0.0, w, h)
	var skin := Color("#7d9668")
	var shirt := Color("#8a8678")
	var look := {
		skin = skin, hair = Color("#2a2418"), shirt = shirt, sleeve = shirt, sleeves = "short", pants = Color("#3a4a66"),
		boots = Color("#1d1712"), face = Zombies.face(), dead = true, jawDrop = 0.08, skullShape = Vector2(7.4 * 0.98, 7.4 * 1.06),
		torsoDetail = Zombies.rags({skin = skin, tears = [[3, 8, 3.5, 2.6], [-3, 15, 2.6, 3]], ribs = true}),
		headgear = Zombies.hair_for(Color("#2a2418"), "short"),
	}
	# Frame rig space x -16..34, y -68..-18 (head, chest, reaching hands).
	T.scale(w / 50.0, h / 50.0)
	T.translate(16.0, 68.0)
	var G := Humanoid.rig({lean = 0.32, head = 0.12, legF = Vector2(0.3, 0.4), legB = Vector2(-0.2, 0.1), drop = 0.0})
	Humanoid.paint_arm(T, G, Humanoid.fk_arm(G, 1.25, 0.25), look, true, true)
	Humanoid.paint_torso(T, G, look)
	Humanoid.paint_head(T, G, look, {open = 0.7})
	Humanoid.paint_arm(T, G, Humanoid.fk_arm(G, 1.45, 0.15), look, false, true)
