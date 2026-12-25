extends TestCase
## Drawing foundation: VecCanvas, SpriteCache, the rig's hash.


func test_hash_matches_react() -> void:
	# Values from hashOf() in src/render/actors/humanoid.js.
	eq(Humanoid.hash_of("Alpha|201"), 1411453429)
	eq(Humanoid.hash_of("Bravo|202"), 1457010466)
	eq(Humanoid.hash_of("Zoë|7"), 86653425)
	eq(Humanoid.hash_of("a-very-long-name-to-overflow-the-hash|123456"), 1081538432)


func test_shade_rounds_like_the_browser() -> void:
	eq(Paint.shade(Color("#556644"), 0.3).to_html(false), "88947c")
	eq(Paint.shade(Color("#556644"), -0.4).to_html(false), "333d29")


func test_canvas_paths() -> void:
	var c := VecCanvas.new()
	c.translate(10, 0)
	c.begin_path()
	c.arc(0, 0, 5, 0, TAU)
	c.fill_style = Color.RED
	c.fill()
	var svg := c.to_svg(20, 20)
	check(svg.contains('fill="#ff0000"'), "fill colour")
	check(svg.contains("M15.00 0.00"), "arc starts at (r, 0), translated")
	eq(svg.count("C"), 4, "full circle = 4 cubic segments")
	var img := c.rasterize(20, 20)
	eq(img.get_size(), Vector2i(20, 20))
	check(img.get_pixel(10, 2).r > 0.9 and img.get_pixel(10, 2).a > 0.9, "inside is red")
	check(img.get_pixel(1, 18).a < 0.01, "outside is clear")


func test_canvas_state_and_clip() -> void:
	var c := VecCanvas.new()
	c.save()
	c.begin_path()
	c.rect(0, 0, 5, 10)
	c.clip()
	c.fill_style = Color.WHITE
	c.fill_rect(0, 0, 10, 10)
	c.restore()
	c.fill_style = c.linear_gradient(0, 0, 10, 0).add_stop(0, Color.BLACK).add_stop(1, Color(1, 1, 1, 0.5))
	c.global_alpha = 0.5
	c.fill_rect(0, 0, 1, 1)
	var svg := c.to_svg(10, 10)
	eq(svg.count("<g "), svg.count("</g>"), "clip groups closed")
	check(svg.contains("linearGradient"), "gradient")
	check(svg.contains('fill-opacity="0.5"'), "global alpha")
	var img := c.rasterize(10, 10)
	check(img.get_pixel(2, 5).a > 0.9, "inside the clip is painted")
	check(img.get_pixel(8, 5).a < 0.01, "outside the clip is not")


func test_sprite_cache() -> void:
	SpriteCache.clear()
	var calls := [0]
	var draw := func(T: VecCanvas) -> void:
		calls[0] += 1
		T.fill_rect(-2, -2, 4, 4)
	var a := SpriteCache.frame("test|a", Rect2(-5, -10, 10, 12), draw)
	var b := SpriteCache.frame("test|a", Rect2(-5, -10, 10, 12), draw)
	check(a == b, "second call is a cache hit")
	eq(calls[0], 1, "drawn once")
	eq(a.rect(), Rect2(-5, -10, 10, 12))
	eq(a.tex.get_width(), ceili(10 * a.k), "texture at k texels per unit")
	for i in SpriteCache.MAX_FRAMES + 5:
		SpriteCache.frame("test|%d" % i, Rect2(0, 0, 1, 1), func(_T: VecCanvas) -> void: pass)
	check(SpriteCache.count() <= SpriteCache.MAX_FRAMES, "bounded: %d" % SpriteCache.count())
	SpriteCache.clear()


func test_soldier_layers() -> void:
	var r := People.soldier_layers({name = "Alpha", id = 201, weapon = "rifle", state = "idle"}, 0.0)
	var layers: Array = r["layers"]
	eq(layers.size(), 2, "body + arms")
	var img := SpriteCache.render(Rect2(-40, -80, 100, 88), func(T: VecCanvas) -> void: People.paint_layers(T, layers), 2.0)
	var opaque := 0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			if img.get_pixel(x, y).a > 0.5:
				opaque += 1
	check(opaque > 150, "the soldier covers the frame (%d samples)" % opaque)
