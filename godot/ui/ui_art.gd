class_name UiArt
## Pictures of the game's things for the screens: guns, melee weapons,
## the dead, emplacements, drawn by the painters of the battlefield and
## fitted to the box asked for. Cached frames, painted once per size.

## Where each thing's paint lies in its own space (found once).
static var _used: Dictionary[String, Rect2] = {}


static func _bounds(key: String, box: Rect2, painter: Callable) -> Rect2:
	if not _used.has(key):
		var r := SpriteCache.render(box, painter, 1.0).get_used_rect()
		if r.size.x <= 0 or r.size.y <= 0:
			r = Rect2i(0, 0, int(box.size.x), int(box.size.y))
		_used[key] = Rect2(box.position + Vector2(r.position), Vector2(r.size)).grow(0.6)
	return _used[key]


## `painter`'s picture at the largest size that fits `size`; `feet`: it
## stands on the bottom edge instead of floating in the middle.
static func fitted(key: String, box: Rect2, painter: Callable, size: Vector2, feet: bool = false, max_k: float = 9.0) -> SpriteCache.Frame:
	return SpriteCache.frame("art|%s|%dx%d" % [key, roundi(size.x), roundi(size.y)], Rect2(Vector2.ZERO, size), func(T: VecCanvas) -> void:
		var b := _bounds(key, box, painter)
		var k := minf(max_k, minf(size.x / b.size.x, size.y / b.size.y))
		var at := (size - b.size * k) / 2.0
		if feet:
			at.y = size.y - b.size.y * k
		T.translate(at.x, at.y)
		T.scale(k, k)
		T.translate(-b.position.x, -b.position.y)
		painter.call(T), 1.0)


static func gun(w: String, size: Vector2) -> SpriteCache.Frame:
	return fitted("gun|" + w, People.BOX_WPN, func(T: VecCanvas) -> void: Weapons.draw(T, w, 0.0), size, false, 2.6)


static func melee(type: String, size: Vector2) -> SpriteCache.Frame:
	return fitted("mel|" + type, People.BOX_MELEE, func(T: VecCanvas) -> void: People.paint_melee(T, type), size, false, 2.6)


## One of the enemies of the intel panel, standing: "walkers",
## "runners"... as Siege.wave_intel names them, or a boss by name.
static func foe(kind: String, size: Vector2, boss: String = "") -> SpriteCache.Frame:
	if kind == "knifemen" or kind == "gunmen":
		var id := "gunman" if kind == "gunmen" else "knifeman"
		var meta: Dictionary = DHumans.HTP[id]
		return fitted("foe|" + kind, People.BOX_STAND, func(T: VecCanvas) -> void:
			var look := People.look_of(id, 11, {color = meta["color"], cap = meta["cap"]})
			People.paint_body(T, Humanoid.rig(People.pose_of("aim", 0)), look), size, true)
	var type := kind.trim_suffix("s")
	var z := {id = 5}
	if boss != "":
		type = "brute"
		z["bossName"] = boss
	return fitted("foe|%s|%s" % [type, boss], Zombies.BOX, func(T: VecCanvas) -> void:
		var look := Zombies.zombie_look(type, z)
		Zombies.paint_zombie(T, look, Zombies.pose_for(type, look, "walk", 1)), size, true)


## An emplacement or a crate, from the frames the battlefield uses.
class BuildPic:
	extends Control
	var kind: String

	func _init(k: String, size_px: Vector2) -> void:
		kind = k
		custom_minimum_size = size_px
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var frames: Array[SpriteCache.Frame] = []
		match kind:
			"barricade": frames = [SiegeFx.barricade_frame(0)]
			"crate": frames = [SiegeFx.crate_frame()]
			"wire", "spikes", "mine", "light": frames = [TrapsArt.frame(kind, 0)]
			_: frames = [SiegeFx.turret_frame(false), SiegeFx.turret_frame(true)]
		var r := frames[0].rect()
		for f in frames:
			r = r.merge(f.rect())
		var want := custom_minimum_size
		var k := minf(want.x / r.size.x, want.y / r.size.y)
		var o := (size - want) / 2.0 + Vector2((want.x - r.size.x * k) / 2.0, want.y - r.size.y * k)
		for f in frames:
			var q := f.rect()
			draw_texture_rect(f.tex, Rect2(o + (q.position - r.position) * k, q.size * k), false, Color(1.5, 1.5, 1.4))


## A picture in a page.
class Pic:
	extends Control
	var make: Callable
	var tint: Color = Color.WHITE

	func _init(m: Callable, size_px: Vector2, t: Color = Color.WHITE) -> void:
		make = m
		tint = t
		custom_minimum_size = size_px
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var want := custom_minimum_size
		var f: SpriteCache.Frame = make.call(want)
		draw_texture_rect(f.tex, Rect2(((size - want) / 2.0).max(Vector2.ZERO), want), false, tint)


static func pic(make: Callable, w: float, h: float, tint: Color = Color.WHITE) -> Pic:
	return Pic.new(make, Vector2(w, h), tint)


static func gun_pic(w: String, sx: float, sy: float, tint: Color = Color.WHITE) -> Pic:
	return pic(func(s: Vector2) -> SpriteCache.Frame: return gun(w, s), sx, sy, tint)


static func melee_pic(t: String, sx: float, sy: float, tint: Color = Color.WHITE) -> Pic:
	return pic(func(s: Vector2) -> SpriteCache.Frame: return melee(t, s), sx, sy, tint)


## An icon as a control of `px` pixels.
static func icon(id: String, px: int, tint: Color = Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.texture(id, Vector2i(px, px))
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
