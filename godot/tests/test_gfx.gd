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
	eq(Weapons.wpt("pistol", "grip"), Vector2(-1.4, 5.4) * 0.3)
	var r := People.arms_rig("rifle", "aim", 0, 0.0, 0.0, 1.0, 200.0)
	var G: Humanoid.Rig = r["G"]
	check((r["anchor"] as Vector2).distance_to(G.shoulder + People.POCKET - Weapons.wpt("rifle", "butt")) < 0.01, "stock on the shoulder")
	check((r["near"] as Humanoid.Arm).hand.x < (r["far"] as Humanoid.Arm).hand.x, "the near hand has the trigger, the far one the fore-end")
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


## Every gun is held where it is made to be held, in every pose and at
## every moment: the trigger hand on the grip, the other on the fore-end,
## or on its way to the pouch or the bolt while loading.
func test_hands_stay_on_the_gun() -> void:
	var now := 100000.0
	for w: String in Weapons.WSCALE:
		for who in 4:
			var s := {name = "Soldier%d" % who, id = 300 + who, weapon = w, state = "idle", walkPhase = 0.0, hurtTimer = 0.0}
			var cases := {idle = {}, aim = {shootAt = now - 1000.0}, shot = {state = "shoot", shootAt = now - 15.0}, walk = {state = "walk"}, kneel = {kneel = true}, hurt = {hurtTimer = 190.0}}
			for t in 12:
				cases["idle%d" % t] = {_now = now + t * 730.0}
				cases["walk%d" % t] = {state = "walk", _now = now + t * 160.0}
				cases["cycle%d" % t] = {state = "shoot", shootAt = now - t * 75.0}
				cases["reload%d" % t] = {state = "reload", reloadStart = now - t * 160.0}
			for c: String in cases:
				var m: Dictionary = cases[c]
				var P := People.armed_pose(s.merged(m, true), float(m.get("_now", now)))
				var far: Humanoid.Arm = P["far"]
				var near: Humanoid.Arm = P["near"]
				check(far.hand.distance_to(P["far_at"]) < 0.6, "%s %s: trigger hand off by %.1f" % [w, c, far.hand.distance_to(P["far_at"])])
				check(near.hand.distance_to(P["near_at"]) < 1.0, "%s %s: support hand off by %.1f" % [w, c, near.hand.distance_to(P["near_at"])])
				for a: Humanoid.Arm in [far, near]:
					check(absf(a.elbow.distance_to(a.hand) - 10.0) < 0.05 and absf(a.root.distance_to(a.elbow) - 10.5) < 0.05, "%s %s: bones keep their length" % [w, c])


func test_blade_is_in_both_fists() -> void:
	for m: String in ["knife", "bat", "machete", "axe"]:
		for t: float in [10.0, 90.0, 180.0, 290.0]:
			var P := People.armed_pose({name = "Echo", id = 205, weapon = "rifle", state = "knife", shootAt = 5000.0 - t, melee = {type = m, dur = 5}}, 5000.0)
			check((P["near"] as Humanoid.Arm).hand.distance_to(P["near_at"]) < 0.6, "%s at %d" % [m, int(t)])
			check(P["knife"] != null, "swings the blade")


## The gun fires from the same place whatever the stance: only idle poses
## differ between people.
func test_stances_share_the_aim() -> void:
	var seen := {}
	for i in 24:
		var s := {name = "Soldier%d" % i, id = i, weapon = "rifle", state = "shoot", shootAt = 9990.0}
		seen[People.soldier_look(s)["stance"]] = true
		eq(People.armed_pose(s, 10000.0)["anchor"], People.armed_pose({name = "Alpha", id = 201, weapon = "rifle", state = "shoot", shootAt = 9990.0}, 10000.0)["anchor"])
	eq(seen.size(), 4, "every stance is used")


func _face_of(look: Dictionary) -> String:
	var o := ""
	for key: String in ["skin", "hair", "beard", "beardStyle", "eyeCol", "browK", "age", "scarKind", "paint", "plaster", "grime", "nose", "jaw", "mask", "eyewear", "soft", "stubble"]:
		o += "%s=%s;" % [key, look.get(key)]
	return o


## The radio shows the face of the man in the field.
func test_portrait_is_the_field_face() -> void:
	for i in 12:
		var s := {name = "Soldier%d" % i, id = 40 + i, weapon = "rifle"}
		if i > 8:
			s["civilian"] = true
		var made: Dictionary = (Portrait.look_for({soldier = s})[1] as Callable).call()
		eq(_face_of(made), _face_of(People.soldier_look(s)), str(s["name"]))
		var field := SpriteCache.render(People.BOX_HEAD, func(T: VecCanvas) -> void: Humanoid.paint_skull(T, People.head_rig(), People.soldier_look(s)), 2.0)
		var radio := SpriteCache.render(People.BOX_HEAD, func(T: VecCanvas) -> void: Humanoid.paint_skull(T, People.head_rig(), made), 2.0)
		check(field.get_data() == radio.get_data(), "same pixels")


func test_faces_tell_people_apart() -> void:
	var seen := {}
	for i in 24:
		seen[_face_of(Humanoid.human_look("recruit", Humanoid.hash_of("Soldier%d|%d" % [i, i])))] = true
	eq(seen.size(), 24, "no two alike")


func test_moods_change_the_face() -> void:
	Gfx.level = Gfx.LOW
	var look := People.soldier_look({name = "Alpha", id = 201})
	var seen := {}
	for m: String in Humanoid.MOODS:
		seen[People.head_frame(look, m).tex.get_image().get_data().hex_encode().hash()] = true
	eq(seen.size(), Humanoid.MOODS.size())


## Any day's pool of walkers shows every body type once.
func test_walker_pool_has_every_body() -> void:
	for day in range(1, 31):
		Zombies.set_walker_pool(day)
		var bodies := {}
		for i in 200:
			bodies[int(str(Zombies.zombie_look("walker", {id = i})["key"]).get_slice("|", 1)) % Zombies.BODIES.size()] = true
		eq(bodies.size(), Zombies.BODIES.size(), "day %d" % day)
	Zombies.set_walker_pool(1)


## Nothing painted is cut by the frame's box.
func test_paint_stays_in_the_box() -> void:
	Gfx.level = Gfx.LOW
	var scale := SpriteCache.screen_scale()
	SpriteCache.set_screen_scale(1.5)
	var looks := []
	for v in 8:
		looks.append(["walker", Zombies.zombie_look("walker", {id = v})])
	for t: String in ["runner", "spitter", "tank", "brute"]:
		looks.append([t, Zombies.zombie_look(t, {id = 3})])
	for b: String in ["THE BUTCHER", "GOLIATH", "THE WARDEN", "MOTHER", "THE OX"]:
		looks.append(["brute", Zombies.zombie_look("brute", {id = 1, bossName = b})])
	for l: Array in looks:
		for a: Array in [["walk", 3], ["walk", 11], ["attack", 2], ["attack", 6]]:
			var r := Zombies.frame_sprite(l[0], l[1], a[0], a[1]).rect()
			check(Zombies.BOX.grow(-0.6).encloses(r), "%s %s: %s" % [l[1]["key"], a, r])
		for f: int in [1, 3, 5]:
			check(Zombies.BOX_FALL.grow(-0.6).encloses(Zombies.frame_sprite(l[0], l[1], "fall", f).rect()), "%s falls %d" % [l[1]["key"], f])
		check(Zombies.BOX_DEAD.grow(-0.6).encloses(Zombies.corpse(l[0], l[1]).rect()), "%s lies" % l[1]["key"])
		for f: int in [2, 5]:
			check(Zombies.BOX_FALL_F.grow(-0.6).encloses(Zombies.frame_sprite(l[0], l[1], "fall_f", f).rect()), "%s pitches forward %d" % [l[1]["key"], f])
		check(Zombies.BOX_DEAD.grow(-0.6).encloses(Zombies.corpse(l[0], l[1], 1).rect()), "%s lies otherwise" % l[1]["key"])
		check(Zombies.BOX_DEAD_F.grow(-0.6).encloses(Zombies.corpse(l[0], l[1], 2).rect()), "%s lies prone" % l[1]["key"])
	for i in 6:
		var look := People.soldier_look({name = "Soldier%d" % i, id = i})
		check(People.BOX_DEAD.grow(-0.5).encloses(People.corpse_frame(look).rect()), "corpse %d" % i)
		check(People.BOX_FALL.grow(-0.5).encloses(People.fall_frame(look, 2).rect()), "fall %d" % i)
		check(People.BOX_HEAD.grow(-0.5).encloses(People.head_frame(look, "shout").rect()), "head %d" % i)
		for a: Array in [["walk", 4], ["melee", 2], ["hurt", 0], ["throw", 0], ["brace", 1]]:
			var r := People.trunk_frame(look, a[0], a[1]).rect()
			check(People.BOX_STAND.grow(-0.5).encloses(r), "trunk %s %s" % [a, r])
	SpriteCache.set_screen_scale(scale)


## Standing zombies move, and not together: over ten seconds neighbours
## show the same pose no more often than chance has it.
func test_idlers_keep_their_own_time() -> void:
	var together := 0
	var moments := 0
	for id in 20:
		var poses := {}
		for k in 100:
			var now := 50000.0 + k * 100.0
			var f := Zombies.idle_frame(id, now)
			check(f >= 0 and f < int(Zombies.FR["idle"]), "a painted frame")
			poses[f] = true
			if f != 0:
				moments += 1
				together += int(f == Zombies.idle_frame(id + 1, now))
		check(poses.size() >= 4, "zombie %d moves (%d poses)" % [id, poses.size()])
	check(together < moments * 0.45, "out of step (%d of %d)" % [together, moments])


## A row of one look falls in different ways, each always the same.
func test_corpses_differ() -> void:
	var ways := {}
	var rests := {}
	for id in 12:
		ways[Zombies.way_of({id = id})] = true
		rests[Zombies._lying_xf({id = id})] = true
		eq(Zombies.way_of({id = id}), Zombies.way_of({id = id}))
	eq(ways.size(), Zombies.FALLS.size(), "every way to fall")
	check(rests.size() >= 10, "and to lie (%d)" % rests.size())
	# The way must not follow the look: runners pick theirs from the id too.
	for v in 3:
		var seen := {}
		for id in 90:
			if str(Zombies.zombie_look("runner", {id = id})["key"]).get_slice("|", 1) == str(v):
				seen[Zombies.way_of({id = id})] = true
		eq(seen.size(), Zombies.FALLS.size(), "runner %d" % v)


## Raiders spawned in a row do not wear the same clothes.
func test_raiders_differ() -> void:
	for kind: String in ["knifeman", "gunman"]:
		var seen := {}
		for id in range(40, 60):
			var l := Humanoid.human_look(kind, Humanoid.hash_of("h%d" % id), {color = "#7a5a3a"})
			eq(l["shirt"], Color("#7a5a3a"), "the kind keeps its colour")
			seen["%s|%s|%s|%s|%s" % [l["gear"], l["shoulder"], l["pants"], l["taped"], l["pack"]]] = true
		check(seen.size() >= 14, "%s: %d outfits of 20" % [kind, seen.size()])


## A blast is lopsided and no two are the same shape.
func test_blast_shapes() -> void:
	var seen := {}
	for i in 12:
		var m := SiegeFx._blast_masses({at = 1000.0 + i * 313.0, x = 100.0 + i * 41.0})
		check(float(m[0][2]) > float(m[1][2]) * 1.2, "one mass carries the fire")
		seen[str(m)] = true
	eq(seen.size(), 12)


## Looks are remembered by zombie: never one kind for another, and a new
## day's crowd is looked up again.
func test_remembered_looks() -> void:
	var was := Zombies.pool_offset
	for day: int in [1, 4]:
		Zombies.pool_offset = (day * 5) % Zombies.WALKER_VARIANTS
		for id in range(1, 40):
			for type: String in Zombies.KINDS:
				var z := {id = id}
				var first: String = Zombies.zombie_look(type, z)["key"]
				eq(Zombies.zombie_look(type, z)["key"], first)
				eq(Zombies._look_of(type, id, z)["key"], first, "%s %d, day %d" % [type, id, day])
	for type: String in DZombies.ZTP:
		check(Zombies.KINDS.has(type), "%s has its place among the kinds" % type)
	var boss := Zombies.zombie_look("brute", {id = 7, bossName = "MOTHER"})
	check(boss["key"] != Zombies.zombie_look("brute", {id = 7})["key"], "a boss is not the brute with its number")
	Zombies.pool_offset = was


func test_frames_leave_by_last_use() -> void:
	var paint := func(_T: VecCanvas) -> void: pass
	for i in SpriteCache.MAX_FRAMES:
		SpriteCache.frame("t|%d" % i, Rect2(0, 0, 4, 4), paint, 1.0)
	check(SpriteCache.painted("t|0") != null, "the first is still there, and just used")
	SpriteCache.frame("t|more", Rect2(0, 0, 4, 4), paint, 1.0)
	check(SpriteCache.count() <= SpriteCache.MAX_FRAMES, "%d kept" % SpriteCache.count())
	check(SpriteCache.painted("t|0") != null, "what is in use stays")
	check(SpriteCache.painted("t|1") == null, "the oldest went")
	check(SpriteCache.painted("t|more") != null)


func test_redraw_rules() -> void:
	var r := Redraw.new()
	check(r.due(true, true, [1], null, 0.016), "a step is drawn")
	check(not r.due(false, true, [1], null, 0.004), "the same step is not drawn twice")
	for i in Redraw.SETTLE:
		check(r.due(false, false, [1], null, 0.016), "a pause settles")
	check(not r.due(false, false, [1], null, 0.016), "then nothing")
	check(r.due(false, false, [2], null, 0.016), "a change is shown")
	for i in Redraw.SETTLE:
		r.due(false, false, [2], null, 0.016)
	check(not r.due(false, false, [2], null, 0.016))
	r.nudge()
	check(r.due(false, false, [2], null, 0.016), "so is an order")


## On high the world has a viewport of its own; below, it draws straight
## to the screen. The layers survive the changes.
func test_world_view_levels() -> void:
	var v := WorldView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	var mark := Control.new()
	v.layers.add_child(mark)
	for level: int in [Gfx.HIGH, Gfx.MEDIUM, Gfx.HIGH, Gfx.LOW, Gfx.HIGH, Gfx.LOW]:
		Gfx.level = level
		v.post.visible = Gfx.screen_pass()
		v.refresh()
		eq(v.layers.get_parent() == v, level != Gfx.HIGH, "level %d" % level)
		check(mark.is_inside_tree() and v.is_ancestor_of(mark), "the layers are in the tree")
		if level == Gfx.HIGH:
			var port := v.layers.get_parent() as SubViewport
			check(port.size.x <= WorldView.SIZE.x * WorldView.MAX_K, "no denser than it shows")
		else:
			check(v.layers.get_index() < v.post.get_index(), "the light lies over the world")
	v.free()
	check(not is_instance_valid(mark))


## A line's measure is remembered per font and size.
func test_line_widths() -> void:
	for text: String in ["12/30", "🔧 REPAIR", "FORT OMEGA"]:
		for px: int in [7, 11]:
			for f: Font in [Style.regular(), Style.bold()]:
				var first := RichLine.width(f, text, px)
				eq(RichLine.width(f, text, px), first)
				eq(RichLine._measure(f, text, px), first, text)
