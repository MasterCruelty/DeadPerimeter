extends TestCase
## The gunfights of the cinematics (cine/fight.gd): what is fired arrives,
## who is killed falls and stays there, feet follow the ground.


func _plans() -> Dictionary:
	return {cop = CineIntroFall.cop_fight(), line = CineIntroFall.line_fight(), last = CineIntroFall.last_fight(), fort = CineIntroFort.fort_fight(),
		defeat = CineDefeat.battle(), evac = CineEvac.cover(), tx = CineTransmission.watch(), lz = CineExtraction.rooftop()}


func test_every_round_has_a_target() -> void:
	var plans := _plans()
	for k: String in plans:
		var F: CineFight = plans[k]
		var fired := 0
		var hits := 0
		for g: Dictionary in F.guns:
			var last := -1e9
			for s: Dictionary in g["shots"]:
				fired += 1
				var t: float = s["t"]
				check(t > last and t < float(g["falls"]) and t < float(g["hurt"]) and t < float(g["dry"]), "%s: fired by somebody able to" % k)
				last = t
		for f: Dictionary in F.foes:
			for h: Dictionary in f["hits"]:
				hits += 1 if f["cut"] == INF else 0
				check(float(h["t"]) <= float(f["dead"]), "%s: nobody shoots the dead" % k)
		check(fired > 0, "%s: shots" % k)
		eq(hits, fired, "%s: every round arrives" % k)
		eq(F.sounds.filter(func(s: Array) -> bool: return s[1]["t"] == "shot").size(), fired, "%s: every round is heard, and no other" % k)


func test_the_killed_fall_and_stay() -> void:
	var plans := _plans()
	for k: String in plans:
		var F: CineFight = plans[k]
		var down := 0
		for f: Dictionary in F.foes:
			if f["dead"] == INF:
				check(int(f["left"]) > 0, "%s: standing with rounds to spare" % k)
				continue
			down += 1
			check(is_equal_approx(CineFight.x_of(f, float(f["dead"]) + 1.0), CineFight.x_of(f, float(f["dead"]) + 9000.0)), "%s: a body does not move" % k)
		check(down > 0, "%s: some fall" % k)
		eq(F.sounds.filter(func(s: Array) -> bool: return s[1]["t"] == "zdie").size(), down, "%s: each is heard" % k)


## Only the one meant for him gets to a man.
func test_nobody_walks_through_the_line() -> void:
	var ends := {cop = 3500.0, line = 4000.0, last = 3000.0, fort = 7500.0, defeat = 17500.0, evac = 5400.0, tx = 1500.0}
	var plans := _plans()
	for k: String in ends:
		var F: CineFight = plans[k]
		for f: Dictionary in F.foes:
			if int(f["prey"]) >= 0:
				var g: Dictionary = F.guns[f["prey"]]
				check(float(g["falls"]) > float(f["reached"]), "%s: he falls after he is reached" % k)
				continue
			var t: float = f["at"]
			while t < minf(ends[k], f["dead"]):
				for g: Dictionary in F.guns:
					if t < float(g["falls"]) and absf(float(g["y"]) - float(f["y"])) < 4.0:
						check(absf(CineFight.x_of(f, t) - float(g["x"])) > 14.0, "%s: %d through %s at %d" % [k, f["id"], g["name"], t])
				t += 100.0


func test_steps_follow_the_ground() -> void:
	for type: String in ["walker", "runner", "tank", "brute"]:
		check(CineCast.dead_step(type, 7) > 20.0, type)
	# A hit costs a step, and nobody goes backwards.
	var f: Dictionary = CineIntroFall.cop_fight().foes[0]
	var last := -1.0
	for i in 40:
		var d := CineFight.walked(f, i * 90.0)
		check(d >= last, "forward only")
		last = d
