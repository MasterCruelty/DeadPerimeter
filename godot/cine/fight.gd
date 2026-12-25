class_name CineFight
extends RefCounted
## A gunfight worked out before it is shown. Every round has somebody in
## front of it: it leaves the muzzle, arrives, and the body it hits
## staggers, then falls and stays where it fell. Guns with nobody to fire
## at stay quiet. The sounds are read from the same list, so what is heard
## is what is seen.
##
##   var F := CineFight.new()
##   F.gun({x, y, sc, w, who, times | burst, from, to, ...})
##   F.foe({id, type, x, y, sc, v, at, hp, ...})
##   F.solve()
##   F.cast(t, now)   [y, Callable(ci, v)] of everybody at t, to be sorted
##
## Times are ms of the shot (or of the cinematic); x and y shot space.

## px per ms of a round, and how long a hit holds a body back.
const ROUND := 6.5
const STAGGER := 190.0
const HARM := {shotgun = 3, sniper = 6}
const HP := {walker = 2, runner = 2, tank = 14, brute = 30}

var guns: Array[Dictionary] = []
var foes: Array[Dictionary] = []
## [ms, sound event], in order.
var sounds: Array = []
## Rounds reach no further than this.
var reach := 905.0
## Loudness of the guns.
var level := 1.0


## Somebody with a gun. w, x, y, sc; who = the rest of the record.
## times = when each round is fired, or burst = [gap, rounds, rest] from
## `from` to `to`. both = turns round as well. dry = the ms of the reload,
## or, with `blade`, of the knife.
func gun(o: Dictionary) -> void:
	var g := {w = "rifle", sc = 1.0, who = {}, name = "gun", from = 0.0, to = INF, falls = INF, hurt = INF, both = false, dry = INF, facing = 1.0, seed = guns.size() * 0.37, shots = [], loud = true}
	g.merge(o, true)
	guns.append(g)


## One of the dead. x at ms `at`, v px per ms, dir. prey = the gun it gets
## to: nobody stops it, and that one falls `lag` ms after. stop = where it
## ends its walk, doing `then`. rise = ms it takes to get up first. cut =
## the ms a blade gets it.
func foe(o: Dictionary) -> void:
	var f := {id = 7, type = "walker", sc = 1.0, at = 0.0, v = 0.03, dir = -1.0, hits = [], dead = INF, prey = -1, lag = 800.0, stop = INF, reached = INF, rise = 0.0, cut = INF, then = "idle"}
	f.merge(o, true)
	if not f.has("hp"):
		f["hp"] = HP[f["type"]]
	f["left"] = f["hp"]
	foes.append(f)


## Ground covered at t: a hit costs a step.
static func walked(f: Dictionary, t: float) -> float:
	var end := minf(t, f["dead"])
	var w := end - float(f["at"]) - float(f["rise"])
	for h: Dictionary in f["hits"]:
		if end > float(h["t"]):
			w -= minf(end - float(h["t"]), STAGGER)
	var d := maxf(0.0, w) * float(f["v"])
	return minf(d, absf(float(f["stop"]) - float(f["x"]))) if f["stop"] != INF else d


static func x_of(f: Dictionary, t: float) -> float:
	return float(f["x"]) + float(f["dir"]) * walked(f, t)


func solve() -> CineFight:
	for f: Dictionary in foes:
		if int(f["prey"]) >= 0:
			var g: Dictionary = guns[f["prey"]]
			f["stop"] = float(g["x"]) - float(f["dir"]) * 25.0 * float(g["sc"])
			f["reached"] = float(f["at"]) + float(f["rise"]) + absf(float(f["stop"]) - float(f["x"])) / float(f["v"])
			g["hurt"] = minf(g["hurt"], float(f["reached"]) + 120.0)
			g["falls"] = minf(g["falls"], float(f["reached"]) + float(f["lag"]))
		elif f["stop"] != INF:
			f["reached"] = float(f["at"]) + float(f["rise"]) + absf(float(f["stop"]) - float(f["x"])) / float(f["v"])
		if f["cut"] != INF:
			var x := x_of(f, f["cut"])
			f.merge({dead = f["cut"], side = -float(f["dir"]), way = 0, hits = [{t = f["cut"], off = Vector2(0, -46.0 * float(f["sc"])), side = -float(f["dir"]), kill = true}]}, true)
			sounds.append([f["cut"], {t = "melee", m = "knife", zt = f["type"], kill = true, x = x}])
			sounds.append([float(f["cut"]) + 60.0, {t = "zdie", zt = f["type"], x = x}])
			sounds.append([float(f["cut"]) + 420.0, {t = "fall", x = x, level = 0.5}])
	var rounds: Array = []
	for i in guns.size():
		var g := guns[i]
		var last := minf(minf(g["to"], g["hurt"]), g["dry"])
		var ts: Array = []
		if g.has("times"):
			ts = g["times"]
		elif g.has("burst"):
			var b: Array = g["burst"]
			var cyc := float(b[0]) * float(b[1]) + float(b[2])
			var t := float(g["from"]) + fposmod(float(g["seed"]), 1.0) * cyc
			while t < minf(last, 60000.0):
				for k in int(b[1]):
					ts.append(t + k * float(b[0]))
				t += cyc
		for t: float in ts:
			if t < last:
				rounds.append([t, i])
	rounds.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
	for r: Array in rounds:
		_fire(guns[r[1]], r[0])
	for f: Dictionary in foes:
		if int(f["prey"]) >= 0:
			sounds.append([f["reached"], {t = "zatk", zt = f["type"], x = f["stop"]}])
			sounds.append([float(f["reached"]) + float(f["lag"]) * 0.6, {t = "bite", x = f["stop"], level = 0.7}])
	for g: Dictionary in guns:
		if g["falls"] != INF:
			sounds.append([g["falls"], {t = "hdie", x = g["x"]}])
			sounds.append([float(g["falls"]) + 420.0, {t = "fall", x = g["x"]}])
	sounds.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return self


func _fire(g: Dictionary, t: float) -> void:
	var best: Dictionary = {}
	var score := INF
	for f: Dictionary in foes:
		if int(f["left"]) <= 0 or int(f["prey"]) >= 0 or f["cut"] != INF or t < float(f["at"]) + float(f["rise"]):
			continue
		var x := x_of(f, t)
		var dx := x - float(g["x"])
		if x > reach or x < 0.0 or absf(dx) < 16.0 * float(g["sc"]) or not g["both"] and signf(dx) != float(g["facing"]):
			continue
		var s := absf(dx) + absf(float(f["y"]) - float(g["y"])) * 1.6 - (70.0 if is_same(f, g.get("on")) else 0.0)
		if g["both"] and dx < 0.0:
			s -= 60.0   # those at the back first
		if s < score:
			score = s
			best = f
	if best.is_empty():
		return
	g["on"] = best
	var x := x_of(best, t)
	var harm: int = HARM.get(Weapons.base_of(g["w"]), 1)
	best["left"] = int(best["left"]) - harm
	var kill: bool = int(best["left"]) <= 0
	var side := signf(x - float(g["x"]))
	var big := float(best["sc"]) * CineCast.bulk_of(best["type"])
	var n: int = (best["hits"] as Array).size()
	var lean := float(best["dir"]) * (9.0 if best["type"] == "runner" else 4.0)
	var at := Vector2(x + lean * big, float(best["y"]) - (61.0 if kill and n % 2 == 1 else 40.0 + 9.0 * CineAir.rnd(int(t), 3)) * big * (0.86 if best["type"] == "runner" else 1.0))
	var due := t + absf(x - float(g["x"])) / ROUND
	# The last to be fired may come from nearer: it falls with the last to land.
	if kill:
		for h: Dictionary in best["hits"]:
			due = maxf(due, h["t"])
	(best["hits"] as Array).append({t = due, off = at - Vector2(x, best["y"]), side = side, kill = kill})
	if kill:
		best["dead"] = due
		best["side"] = side
		# Runners go down on their face, the others mostly on their back.
		best["way"] = best.get("way", 2 if best["type"] == "runner" or side == float(best["dir"]) else int(CineAir.rnd(int(t), 5) * 2.0))
		sounds.append([due, {t = "zdie", zt = best["type"], x = x}])
		sounds.append([due + 400.0, {t = "fall", x = x, level = 0.5}])
	else:
		sounds.append([due, {t = "hit", zt = best["type"], x = x}])
	(g["shots"] as Array).append({t = t, to = at, side = side})
	if g["loud"]:
		sounds.append([t, {t = "shot", w = g["w"], x = g["x"], level = level}])


## The last round of a gun at t, or {}.
static func last_round(g: Dictionary, t: float) -> Dictionary:
	var o: Dictionary = {}
	for s: Dictionary in g["shots"]:
		if float(s["t"]) > t:
			break
		o = s
	return o


## The gun's record for the painters at t.
func man(g: Dictionary, t: float, now: float) -> Dictionary:
	var s := CineCast.who(g["name"], {weapon = g["w"], facing = g["facing"]})
	s.merge(g["who"], true)
	if t >= float(g["falls"]):
		var last := last_round(g, t)
		s.merge({state = "dead", deadAt = now - (t - float(g["falls"])), facing = last.get("side", g["facing"])}, true)
		return s
	var shot := last_round(g, t)
	var age := t - float(shot.get("t", -1e9))
	var next := INF
	var side: float = shot.get("side", g["facing"])
	for q: Dictionary in g["shots"]:
		if float(q["t"]) > t:
			next = float(q["t"]) - t
			if next < 260.0:
				side = q["side"]
			break
	s["facing"] = side
	s["shootAt"] = now - age if age < 1e6 else 0.0
	if t >= float(g["dry"]):
		s.merge({state = "knife", shootAt = now - fposmod(t - float(g["dry"]), 430.0)} if g.get("blade", false) else {state = "reload", reloadStart = now - (t - float(g["dry"]))}, true)
	else:
		s["state"] = "shoot" if age < 700.0 or next < 650.0 else "idle"
	if t >= float(g["hurt"]):
		s.merge({state = "knife" if s["state"] == "knife" else "idle", hurtTimer = 110.0 + 80.0 * sin(t / 70.0)}, true)
	return s


func draw_gun(ci: CanvasItem, v: Transform2D, g: Dictionary, t: float, now: float) -> void:
	var s := man(g, t, now)
	var x: float = g["x"]
	var y: float = g["y"]
	var sc: float = g["sc"]
	CineCast.soldier(ci, v, s, x, y, sc, now)
	var shot := last_round(g, t)
	if t < float(g["falls"]) and not shot.is_empty():
		var age := t - float(shot["t"])
		if age < 260.0:
			var m := CineCast.muzzle(s, x, y, sc, now)
			tracer(ci, v, m, shot["to"], age)
	if t > float(g["hurt"]) and t < float(g["falls"]) + 300.0:
		CineCast.spurt(ci, v, Vector2(x + 5.0 * sc * float(s["facing"]), y - 44.0 * sc), -0.7, 0.75 * sc, fposmod(t - float(g["hurt"]), 420.0), 3)


## A round's streak on its way; it ends in what it hits.
static func tracer(ci: CanvasItem, v: Transform2D, from: Vector2, to: Vector2, age: float, col: Color = Color(1.0, 0.86, 0.5)) -> void:
	var d := (to - from).length()
	var a := age * ROUND
	if age < 0.0 or a > d + 90.0 or d < 1.0:
		return
	var u := (to - from) / d
	ci.draw_set_transform_matrix(v)
	var p0 := from + u * clampf(a - 90.0, 0.0, d)
	var p1 := from + u * clampf(a, 0.0, d)
	ci.draw_line(p0, p1, Color(col, 0.35), 3.4)
	ci.draw_line(p0.lerp(p1, 0.4), p1, col, 1.3)


func draw_foe(ci: CanvasItem, v: Transform2D, f: Dictionary, t: float, now: float) -> void:
	var x := x_of(f, t)
	var y: float = f["y"]
	var sc: float = f["sc"]
	var dir: float = f["dir"]
	var o := {facing = dir, dist = walked(f, t)}
	var dead := t - float(f["dead"])
	if dead >= 0.0:
		# Thrown a little by the round; a runner's own weight carries him on.
		var k := CineAir.ease_out(dead / 460.0)
		x += (float(f["side"]) * 9.0 * sc if int(f["way"]) != 2 else dir * (8.0 * sc + float(f["v"]) * 190.0)) * k
		o.merge({state = "dead", deadAt = now - dead, way = f["way"]}, true)
	elif t < float(f["at"]) + float(f["rise"]):
		o.merge({rise = (t - float(f["at"])) / float(f["rise"]), way = 0})
	elif t >= float(f["reached"]) and int(f["prey"]) < 0:
		o["state"] = f["then"]
	elif t >= float(f["reached"]):
		o["state"] = "attack"
		var prey: int = f["prey"]
		if prey >= 0 and t > float(guns[prey]["falls"]) + 350.0:
			# Down on what it caught; the body lies behind its feet.
			var g := guns[prey]
			var fall := man(g, t, now)
			var on := float(g["x"]) - float(fall["facing"]) * 30.0 * float(g["sc"]) - dir * 14.0 * sc
			var k := CineAir.ease((t - float(g["falls"]) - 350.0) / 500.0)
			x = lerpf(x, on, k)
			if k > 0.5:
				o["state"] = "feed"
	for h: Dictionary in f["hits"]:
		var age := t - float(h["t"])
		if age >= 0.0 and age < 180.0 and dead < 0.0:
			o["hurtTimer"] = 180.0 - age
	CineCast.zombie(ci, v, f["id"], f["type"], x, y + (1.0 if o.get("state") in ["attack", "feed"] else 0.0), sc, now, o)
	for i in (f["hits"] as Array).size():
		var h: Dictionary = f["hits"][i]
		var age := t - float(h["t"])
		if age >= 0.0 and age < 520.0:
			var p := Vector2(x_of(f, h["t"]), y) + (h["off"] as Vector2)
			CineCast.spurt(ci, v, p, -PI / 2.0 + float(h["side"]) * 1.15, 0.85 * sc, age, i * 7 + int(f["id"]))


## Everybody at t: [y, Callable(ci, v)]; the dead under the living.
func cast(t: float, now: float, with_guns: bool = true) -> Array:
	var o: Array = []
	for f: Dictionary in foes:
		var x := x_of(f, t)
		if t < float(f["at"]) or x < -90.0 or x > 1000.0:
			continue
		o.append([float(f["y"]) - (9.0 if t > float(f["dead"]) + 300.0 else 0.0), draw_foe.bind(f, t, now)])
	if with_guns:
		for g: Dictionary in guns:
			o.append([float(g["y"]) - (9.0 if t > float(g["falls"]) + 300.0 else 0.0), draw_gun.bind(g, t, now)])
	return o


static func play(ci: CanvasItem, v: Transform2D, all: Array) -> void:
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q: Array in all:
		(q[1] as Callable).call(ci, v)


## The light of the muzzles.
func lights(st: CineStage, t: float, k: float = 1.1, r: float = 185.0) -> void:
	for g: Dictionary in guns:
		var s := last_round(g, t)
		if s.is_empty() or t >= float(g["falls"]) or t - float(s["t"]) > 95.0:
			continue
		var sc: float = g["sc"]
		st.light(Vector2(float(g["x"]) + 42.0 * sc * float(s["side"]), float(g["y"]) - 44.0 * sc), r * sc, k * CineIntroFall.flash_k(t - float(s["t"])), Lighting.MUZZLE)


## Age of the last round of anybody, for the shake of the camera.
func since_shot(t: float) -> float:
	var o := 1e9
	for g: Dictionary in guns:
		var s := last_round(g, t)
		if not s.is_empty():
			o = minf(o, t - float(s["t"]))
	return o


# ── Plans ──────────────────────────────────────────────────────────

static var _plans: Dictionary[String, CineFight] = {}


## The plan `key`, made once; crowds follow the graphics level.
static func plan(key: String, make: Callable) -> CineFight:
	key += "|%d" % Gfx.level
	if not _plans.has(key):
		_plans[key] = make.call()
	return _plans[key]


## Sends the sounds of the plan due by t to the queue of a cinematic;
## `from` = when the plan's clock starts.
static func sound(state: Dictionary, key: String, F: CineFight, t: float) -> void:
	var at: Dictionary = state.get_or_add("_plan_at", {})
	var i: int = at.get(key, 0)
	while i < F.sounds.size() and float(F.sounds[i][0]) <= t:
		(state["soundQ"] as Array).append((F.sounds[i][1] as Dictionary).duplicate())
		i += 1
	at[key] = i
