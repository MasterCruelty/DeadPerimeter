extends Node2D
## The drawing half of tools/actor_sheet.gd (loaded once the autoloads
## and the game classes exist).

var o: Dictionary
var _cells: Array[Dictionary] = []
var _cw := 84.0
var _ch := 90.0
var _cols := 8
var _ox := 34.0


func sheet_size() -> Vector2i:
	if _cells.is_empty():
		SpriteCache.set_screen_scale(float(o["zoom"]) / 1.5)
		_build()
	var k := float(o["zoom"])
	return Vector2i(ceili(_cols * _cw * k), ceili(ceilf(_cells.size() / float(_cols)) * _ch * k))


func _ready() -> void:
	material = LivePaint.shader_material()


func _sol(i: int, m: Dictionary = {}) -> Dictionary:
	var names := ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel", "India", "Juliet", "Kilo", "Lima", "Mike", "Nora", "Oscar", "Papa"]
	var s := {name = names[i % names.size()], id = 201 + i, weapon = "rifle", state = "idle", walkPhase = 0.0, facing = 1, hurtTimer = 0.0}
	s.merge(m, true)
	return s


func _add(draw: Callable) -> void:
	_cells.append({draw = draw})


func _human(s: Dictionary, now: float) -> void:
	_add(func(xf: Transform2D) -> void: People.draw_soldier_body(self, s, now, xf))


func _zombie(z: Dictionary, now: float) -> void:
	# In the game only one unprepared frame is painted per tick; a sheet
	# wants them all.
	if z["state"] != "dead":
		var af := Zombies.anim_frame(z, now)
		Zombies.frame_sprite(z["type"], Zombies.zombie_look(z["type"], z), af["anim"], af["frame"])
	_add(func(xf: Transform2D) -> void: Zombies.draw_zombie_body(self, z, now, xf))


func _build() -> void:
	var now := float(o["now"])
	var guns: Array = Weapons.WSCALE.keys()
	match o["sheet"]:
		"squad":
			for i in 16:
				_human(_sol(i, {weapon = guns[i % guns.size()]}), now)
		"roles":
			_cols = 6
			for r: String in DRoles.ROLES:
				for lv: int in [1, 3, 5]:
					for i in 2:
						_human(_sol(3 + i * 4 + lv, {weapon = ["rifle", "shotgun"][i], role = r, level = lv, name = ["Alpha", "Iris"][i], shootAt = now - 500.0}), now)
		"states":
			for w: String in ["rifle", "pistol", "shotgun", "sniper"]:
				for st: Dictionary in [{state = "idle"}, {state = "idle", shootAt = now - 400.0}, {state = "shoot", shootAt = now - 30.0}, {state = "shoot", shootAt = now - 110.0},
						{state = "reload", reloadStart = now - 500.0}, {state = "reload", reloadStart = now - 1000.0}, {state = "knife", shootAt = now - 60.0}, {state = "knife", shootAt = now - 240.0}]:
					_human(_sol(1, {weapon = w}).merged(st, true), now)
		"hold":
			_cols = 9
			for st: Dictionary in [{state = "idle", shootAt = now - 500.0}, {state = "idle"}]:
				for i in guns.size():
					_human(_sol(i + 2, {weapon = guns[i]}).merged(st, true), now)
		"hands":
			for m: String in ["knife", "bat", "machete", "axe"]:
				for t: float in [20.0, 280.0]:
					_human(_sol(4, {state = "knife", weapon = "ak", melee = {type = m}, shootAt = now - t}), now)
			for t: float in [40.0, 130.0, 240.0, 350.0]:
				_human(_sol(6, {throwAt = now - t}), now)
			for w: String in ["rifle", "pistol", "sniper", "smg"]:
				_human(_sol(9, {weapon = w, kneel = true, shootAt = now - 500.0}), now)
			for w: String in ["sniper", "hunting"]:
				for t: float in [300.0, 550.0, 800.0]:
					_human(_sol(2, {weapon = w, shootAt = now - t}), now)
			for w: String in ["shotgun", "dbarrel"]:
				_human(_sol(3, {weapon = w, state = "reload", reloadStart = now - 1200.0}), now)
		"walk":
			_cols = 10
			for f in 10:
				_human(_sol(0, {state = "walk"}), (f + 0.5) / 10.0 * TAU * 300.0)
			for f in 10:
				_human(_sol(3, {state = "walk", weapon = "pistol", civilian = true, unarmed = true}), (f + 0.5) / 10.0 * TAU * 300.0)
		"reload":
			for f in 8:
				_human(_sol(2, {state = "reload", reloadStart = now - 1900.0 * (f + 0.5) / 8.0}), now)
			for f in 8:
				_human(_sol(4, {state = "reload", weapon = "pistol", reloadStart = now - 1200.0 * (f + 0.5) / 8.0}), now)
		"people":
			for i in 8:
				_human(_sol(i, {civilian = true, unarmed = i % 2 == 0, weapon = "smg", state = "idle"}), now)
			for i in 8:
				_human(_sol(i, {compact = true, weapon = "ak", colonel = i == 7}), now)
			for i in 4:
				_human(_sol(i, {veteran = true, weapon = "hunting"}), now)
			_human(_sol(3, {police = true, weapon = "pistol"}), now)
			_human(_sol(4, {police = true, swat = true, weapon = "smg"}), now)
			_human(_sol(5, {bandit = true, weapon = "dbarrel"}), now)
			_human(_sol(6, {bandit = true, weapon = "revolver"}), now)
			for i in 8:
				var h := {id = 40 + i, type = "gunman" if i % 2 else "knifeman", state = "attack" if i > 3 else "walk", facing = 1, walkPhase = 0.0, lastShot = 0.0, hurtTimer = 0.0, compact = i > 5}
				_add(func(xf: Transform2D) -> void: People.draw_hostile_body(self, h, now, xf))
		"zombies":
			Zombies.set_walker_pool(1)
			_cw = 90.0
			var seen := {}
			for d in range(1, 25):
				Zombies.set_walker_pool(d)
				for i in 200:
					var l := Zombies.zombie_look("walker", {id = i})
					if not seen.has(l["key"]) and seen.size() < 24:
						seen[l["key"]] = true
						_add(func(xf: Transform2D) -> void:
							LivePaint.blit(self, Zombies.frame_sprite("walker", l, "walk", 3), xf))
			for t: String in ["runner", "spitter", "tank", "brute"]:
				for a: String in ["walk", "attack"]:
					_zombie({id = 3, type = t, state = a, walkPhase = 0.0}, now)
		"gait":
			_cols = 10
			_cw = 90.0
			for t: String in ["walker", "runner", "spitter", "tank", "brute"]:
				for f in 10:
					var sp := 230.0 if t == "runner" else 420.0
					_zombie({id = 5, type = t, state = "walk", walkPhase = 0.0}, (f + 0.5) / 10.0 * TAU * sp)
		"threats":
			# Climber, digger and bomber: every anim they have.
			_cw = 100.0
			_ox = 50.0
			_cols = 9
			for t: String in DThreats.KINDS:
				var sp := 230.0 if t == "climber" else 420.0
				for f in 9:
					_zombie({id = 5, type = t, state = "walk", walkPhase = 0.0}, (f + 0.5) / 9.0 * TAU * sp)
				for f in 4:
					_zombie({id = 5, type = t, state = "attack", walkPhase = 0.0}, (f + 0.5) / 4.0 * TAU * 260.0)
				for f in 5:
					_zombie({id = 5, type = t, state = "dead", walkPhase = 0.0, deadAt = now - 100.0 * (f + 0.5)}, now)
			for f in 8:
				_zombie({id = 5, type = "climber", state = "attack", walkPhase = 0.0, climb = {k = f / 56.0, t = 0.0}}, now)
		"bosses":
			_cols = 5
			_cw = 96.0
			_ox = 44.0
			for a: String in ["walk", "attack", "dead"]:
				for b: String in ["THE BUTCHER", "GOLIATH", "THE WARDEN", "MOTHER", "THE OX"]:
					_zombie({id = 5, type = "brute", boss = true, bossName = b, state = a, walkPhase = 0.0, deadAt = 1.0}, now)
		"death":
			_cw = 100.0
			_ox = 60.0
			for f in 8:
				_human(_sol(0, {state = "dead", deadAt = now - 70.0 * (f + 0.5)}), now)
			for t: String in ["walker", "runner", "tank"]:
				for f in 8:
					_zombie({id = 5, type = t, state = "dead", walkPhase = 0.0, deadAt = now - 70.0 * (f + 0.5)}, now)
		"down":
			# On its knees and then its face, thrown by a blast, crawling, stumbling.
			_cw = 100.0
			_ox = 50.0
			for t: String in ["walker", "runner"]:
				for f in 8:
					_zombie({id = 5, type = t, state = "dead", way = 3, walkPhase = 0.0, deadAt = now - 70.0 * (f + 0.5)}, now)
				for f in 8:
					_zombie({id = 6, type = t, state = "dead", way = 0, fling = {dx = 40.0, h = 45.0, spin = 1.0}, walkPhase = 0.0, deadAt = now - 70.0 * (f + 0.5)}, now)
				for f in 8:
					_zombie({id = 8, type = t, state = "walk", crawl = true, crawlAt = 0.0, walkPhase = f / 8.0}, now)
				for f in 8:
					_zombie({id = 7, type = t, state = "walk", tripAt = now - 75.0 * (f + 0.5), walkPhase = 0.0}, now)
		"heads":
			# Every mood of eight soldiers, then of the other kinds.
			_cw = 32.0
			_ch = 36.0
			_ox = 15.0
			_cols = 15
			for i in 24:
				var l := People.soldier_look(_sol(i, {civilian = true} if i > 15 else {veteran = true} if i > 12 else {compact = true} if i > 10 else {bandit = true} if i > 8 else {}))
				for m: String in Humanoid.MOODS:
					_add(func(xf: Transform2D) -> void: LivePaint.blit(self, People.head_frame(l, m), xf * Transform2D(0.0, Vector2(0, 6))))
		"portraits":
			_cw = 56.0
			_ch = 56.0
			_ox = 0.0
			for who: Dictionary in [{npc = "reyes"}, {npc = "hale"}, {npc = "jun"}, {npc = "voss"}, {npc = "command"}, {npc = "unknown"}]:
				_add(func(xf: Transform2D) -> void: _portrait(who, xf, 52.0))
			for i in 18:
				var w2 := {soldier = _sol(i, {civilian = true} if i > 13 else {veteran = true} if i > 11 else {})}
				_add(func(xf: Transform2D) -> void: _portrait(w2, xf, 52.0 if i < 10 else 30.0))
		"women":
			_cols = 7
			_cw = 90.0
			_ox = 40.0
			for kind: Dictionary in [{}, {civilian = true}, {veteran = true}]:
				for i in 7:
					var w3 := {soldier = _sol(3 + i, kind).merged({name = People.WOMEN[i]}, true)}
					_add(func(xf: Transform2D) -> void: _portrait(w3, xf, 52.0))
					_human(w3["soldier"], now)
		"life":
			# One soldier idle for eight seconds; a grenade throw; a hit.
			for f in 16:
				_human(_sol(int(o.get("who", "0"))), now + f * 500.0)
			for f in 8:
				_human(_sol(2, {throwAt = now - 48.0 * f}), now)
			for t: float in [200.0, 140.0, 80.0]:
				_human(_sol(4, {hurtTimer = t}), now)
			for m: String in ["bat", "axe", "machete"]:
				_human(_sol(5, {state = "knife", shootAt = now - 60.0, melee = {type = m, dur = 9}}), now)
			_human(_sol(6, {kneel = true, weapon = "sniper"}), now)
		"corpses":
			# Neighbours of one look, lying as they fell; then the falls.
			_cw = 150.0
			_ox = 78.0
			_cols = 6
			_ch = 44.0
			for t: String in ["runner", "walker", "tank", "brute"]:
				var want := str(Zombies.zombie_look(t, {id = 3})["key"])
				var n := 0
				for id in range(3, 900):
					if n < 6 and Zombies.zombie_look(t, {id = id})["key"] == want:
						n += 1
						_zombie({id = id, type = t, state = "dead", walkPhase = 0.0, deadAt = 1.0}, now)
		"prone":
			_cw = 110.0
			_ox = 40.0
			for t: String in ["walker", "runner", "tank"]:
				var l := Zombies.zombie_look(t, {id = 3})
				for f in 8:
					_add(func(xf: Transform2D) -> void: LivePaint.blit(self, Zombies.frame_sprite(t, l, "fall_f", f) if f < 6 else Zombies.corpse(t, l, 2), xf))
		"idlers":
			# Six standing zombies (rows) over four seconds.
			_cols = 10
			_cw = 80.0
			for id: int in [3, 4, 5, 7, 9, 12]:
				for f in 10:
					var z := {id = id, type = ["walker", "walker", "walker", "runner", "tank", "spitter"][[3, 4, 5, 7, 9, 12].find(id)], state = "idle", walkPhase = 0.0, hurtTimer = 0.0}
					_zombie(z, now + f * 420.0)
		"raiders":
			_cols = 8
			for i in 8:
				_human(_sol(i, {bandit = true, weapon = ["dbarrel", "ak", "revolver", "smg"][i % 4]}), now)
			for i in 16:
				var h := {id = 40 + i, type = "gunman" if i % 2 else "knifeman", state = "attack" if i % 4 > 1 else "walk", facing = 1, walkPhase = 0.0, lastShot = 0.0, hurtTimer = 0.0}
				_add(func(xf: Transform2D) -> void: People.draw_hostile_body(self, h, now, xf))
		"blast":
			# Four blasts (rows), twelve moments of each.
			_cols = 12
			_cw = 120.0
			_ch = 110.0
			_ox = 60.0
			for k in 4:
				for f in 12:
					var fx := {type = "blast", x = 40.0 + k * 97.0, y = -6.0, at = 5000.0 + k * 1371.0, r = 90.0, dur = 720.0}
					var t2 := float(fx["at"]) + 720.0 * (f + 0.3) / 12.0
					_add(func(xf: Transform2D) -> void: SiegeFx.d_fx(self, xf * Transform2D(0.0, Vector2(-float(fx["x"]), 0.0)), fx, t2, 0.0))
		"effects":
			# Film strips: blood, spark, blast, flashes, casing.
			_cols = 9
			_cw = 110.0
			_ch = 90.0
			_ox = 50.0
			var drops := []
			for d in 7:
				drops.append({x = 0.0, y = 0.0, vx = 1.0 + sin(d * 2.1) * 1.6, vy = -1.2 + cos(d * 1.7) * 1.3, r = 1.2 + d % 3})
			for e: Dictionary in [{type = "blood", dur = 680.0, drops = drops}, {type = "hit", dur = 200.0}, {type = "blast", r = 90.0, dur = 720.0}]:
				for f in 9:
					var fx := e.merged({x = 0.0, y = -30.0 if e["type"] != "blast" else -6.0, at = 5000.0})
					var t := 5000.0 + float(e["dur"]) * (f + 0.4) / 9.0
					_add(func(xf: Transform2D) -> void: SiegeFx.d_fx(self, xf, fx, t, 0.0))
			for g: String in ["rifle", "pistol", "shotgun", "sniper"]:
				for f in 4 if g != "sniper" else 6:
					_add(func(xf: Transform2D) -> void:
						draw_set_transform_matrix(xf)
						Fx.muzzle_flash(self, 0.0, -30.0, 15.0, 1.0 - (f + 0.3) / 6.0, g, 7.0))
		"guns":
			_cols = 3
			_cw = 48.0
			_ch = 26.0
			_ox = 14.0
			for w: String in guns:
				_add(func(xf: Transform2D) -> void: LivePaint.blit(self, People.weapon_frame(w), xf * Transform2D(0.0, Vector2(0, 0.0))))


func _portrait(who: Dictionary, xf: Transform2D, size: float) -> void:
	var f := Portrait.frame(who, size)
	draw_set_transform_matrix(xf)
	draw_texture_rect(f.tex, Rect2(2, 14 - _ch, size, size), false)


func _draw() -> void:
	var k := float(o["zoom"])
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, Vector2(sheet_size())), Color(str(o["bg"])))
	var base := _ch - (12.0 if _ch > 40.0 else 6.0)
	for i in _cells.size():
		var c := Vector2((i % _cols) * _cw + _ox, floorf(i / float(_cols)) * _ch + base) * k
		(_cells[i]["draw"] as Callable).call(Transform2D(Vector2(k, 0), Vector2(0, k), c))
	draw_set_transform_matrix(Transform2D.IDENTITY)
