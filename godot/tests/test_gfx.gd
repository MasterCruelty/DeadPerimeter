extends TestCase
## The look of the actors and the light pass: what must hold whatever the
## painting is like. Identity per seed, the points other code hangs
## things on, frames inside their boxes, normal maps and graphics levels.

var _level: int


func before_each() -> void:
	_level = Gfx.level
	SpriteCache.clear()


func after_each() -> void:
	Gfx.level = _level
	SpriteCache.clear()
	Decals.reset()


func test_same_seed_same_person() -> void:
	for kind: String in ["recruit", "veteran", "civilian", "guard", "bandit"]:
		var a := Humanoid.human_look(kind, 123457)
		var b := Humanoid.human_look(kind, 123457)
		for key: String in a:
			if not a[key] is Callable:
				eq(str(a[key]), str(b[key]), "%s %s" % [kind, key])
	# A sortie copy (origId) is the same person as the one at the fort.
	eq(People.soldier_look({name = "Alpha", id = 201})["key"], People.soldier_look({name = "Alpha", id = 977, origId = 201})["key"])


## Values of humanLook() in React: the repaint keeps who has which skin,
## hair and shirt.
func test_identity_kept_from_react() -> void:
	var seed := Humanoid.hash_of("Alpha|201")
	var l := Humanoid.human_look("recruit", seed)
	eq(l["skin"], Color(Humanoid.SKINS[seed % 6]))
	eq(l["hair"], Color(Humanoid.HAIRS[(seed >> 3) % 5]))
	eq(l["shirt"], Color(Humanoid.CAMO[(seed >> 2) % 7]))
	eq(l["sleeves"], "short" if ((seed >> 9) & 3) == 0 else "long")


func test_people_differ_in_build_and_kit() -> void:
	var seen := {}
	for i in 24:
		var l := Humanoid.human_look("recruit", Humanoid.hash_of("Soldier%d|%d" % [i, i]))
		seen["%s|%s|%s|%s" % [l["limbK"], l["bulk"], l["pack"], l["holster"]]] = true
	check(seen.size() >= 12, "builds and kit vary (%d of 24)" % seen.size())


func test_weapon_points() -> void:
	# Bullets, lights and flashes start here.
	eq(Weapons.wpt("rifle", "muzzle"), Vector2(69, -7.5) * 0.42)
	eq(Weapons.wpt("pistol", "grip"), Vector2(2.5, 9) * 0.34)
	var r := People.arms_rig("rifle", "aim", 0, 0.0, 0.0, 1.0, 200.0)
	var G: Humanoid.Rig = r["G"]
	check((r["anchor"] as Vector2).distance_to(G.shoulder + Vector2(1.5, -2.5) - Weapons.wpt("rifle", "butt")) < 0.01, "stock on the shoulder")
	for side: String in ["far", "near"]:
		var a: Humanoid.Arm = r[side]
		check(absf(a.elbow.distance_to(a.hand) - 10.0) < 0.02, "forearm keeps its length")


func test_feet_on_the_ground() -> void:
	for f in People.WALK_FRAMES:
		var G := Humanoid.rig(People.pose_of("walk", f))
		var low := maxf(G.leg_f.ankle.y, G.leg_b.ankle.y)
		check(low > -1.5 and low < 3.5, "walk %d stands on the ground (%.2f)" % [f, low])


func test_frames_inside_their_boxes() -> void:
	Gfx.level = Gfx.HIGH
	var look := People.soldier_look({name = "Alpha", id = 201})
	var f := People.body_frame(look, "idle", 0)
	check(People.BOX_STAND.grow(1.0).encloses(f.rect()), "trimmed frame inside the box")
	check(f.rect().size.y > 50.0 and f.rect().size.y < 76.0, "a person's height (%.1f)" % f.rect().size.y)
	check(f.lit and f.tex is CanvasTexture, "has a normal map")
	var ct := f.tex as CanvasTexture
	eq(ct.normal_texture.get_width() * 2, ct.diffuse_texture.get_width(), "half resolution normals")
	# The body is round: its left and right edges face opposite ways.
	var nm := ct.normal_texture.get_image()
	var y := nm.get_height() * 2 / 5
	var left := 1.0
	var right := 0.0
	for x in nm.get_width():
		left = minf(left, nm.get_pixel(x, y).r)
		right = maxf(right, nm.get_pixel(x, y).r)
	check(left < 0.35 and right > 0.65, "normals span the form (%.2f..%.2f)" % [left, right])


func test_low_level_paints_no_normals() -> void:
	Gfx.level = Gfx.LOW
	var f := People.body_frame(People.soldier_look({name = "Bravo", id = 202}), "idle", 0)
	check(not f.lit and not f.tex is CanvasTexture, "plain texture")


func test_every_zombie_paints() -> void:
	Gfx.level = Gfx.LOW
	for v in Zombies.WALKER_VARIANTS:
		var W := Zombies.walker_variant(v)
		check(W["shirt"] in Zombies.ARCHETYPES[v % 10]["shirts"], "variant %d keeps its archetype" % v)
	for t: String in ["walker", "runner", "spitter", "tank", "brute"]:
		var look := Zombies.zombie_look(t, {id = 7})
		for a: String in ["walk", "attack", "idle", "fall"]:
			check(Zombies.frame_sprite(t, look, a, 0).rect().get_area() > 400.0, "%s %s" % [t, a])
		check(Zombies.corpse(t, look).rect().size.x > 50.0, "%s lies down" % t)
	for b: String in ["THE BUTCHER", "GOLIATH", "THE WARDEN", "MOTHER", "THE OX"]:
		check(Zombies.corpse("brute", Zombies.zombie_look("brute", {id = 1, bossName = b})).rect().get_area() > 400.0, b)


func test_unprepared_crowd_does_not_stall() -> void:
	Gfx.level = Gfx.LOW
	var look := Zombies.zombie_look("walker", {id = 7})
	var prefix := "z|%s|walk|" % look["key"]
	Zombies.frame_sprite("walker", look, "walk", 2)
	SpriteCache._paint_tick = -1
	eq(SpriteCache.ready_frame(prefix, 2, 16), 2, "painted: drawn as is")
	eq(SpriteCache.ready_frame(prefix, 5, 16), 5, "one new frame may be painted")
	eq(SpriteCache.ready_frame(prefix, 6, 16), 2, "then the nearest one before it")


func test_levels_step_down() -> void:
	Gfx.choose("auto")
	eq(Gfx.level, Gfx.HIGH)
	for i in 200:
		Gfx.adapt(16.0)
	eq(Gfx.level, Gfx.HIGH, "fast machine stays")
	var steps := 0
	for i in 200:
		if Gfx.adapt(60.0):
			steps += 1
	eq(Gfx.level, Gfx.LOW)
	eq(steps, 2, "one level at a time")
	Gfx.choose("medium")
	for i in 200:
		Gfx.adapt(60.0)
	eq(Gfx.level, Gfx.MEDIUM, "a chosen level stays")
	Gfx.choose("auto")


func test_decals_are_bounded() -> void:
	Gfx.level = Gfx.LOW
	for i in 500:
		Decals.blood(i, 400, 20, i)
	eq(Decals.count(), Gfx.decals())
	var e := {type = "blood", x = 10.0, y = 20.0, at = 1000.0, dur = 680.0, drops = []}
	check(Decals.first_seen(e), "new effect")
	check(not Decals.first_seen(e), "marks once")


func test_shadow_falls_away_from_the_light() -> void:
	Lighting.strong = [[100.0, 350.0, 200.0, 1.2, Lighting.MUZZLE]]
	check(float(Lighting.caster_at(Vector2(160, 400))["dir"]) > 0.0, "right of the light")
	check(float(Lighting.caster_at(Vector2(40, 400))["dir"]) < 0.0, "left of it")
	eq(float(Lighting.caster_at(Vector2(700, 400))["k"]), 0.0, "out of reach")
	Lighting.strong = []
