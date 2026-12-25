class_name Prewarm
## Spreads the rasterising of the siege's cached frames over idle frame
## time (zombiePrewarm of the React build, extended to everything the
## siege draws): the backdrop layers, the fort, barricades, guns, the
## squad's poses and the day's zombies. Screens call run() every frame
## with a time budget; the command center queues the next wave's needs
## so the first seconds of the wave don't stutter.

static var _jobs: Array[Callable] = []


static func pending() -> int:
	return _jobs.size()


static func clear() -> void:
	_jobs.clear()


## Runs queued jobs for up to `budget_ms` (at least one job when any).
static func run(budget_ms: float) -> void:
	if _jobs.is_empty():
		return
	SpriteCache.queue_ran = Engine.get_process_frames()
	var t0 := Time.get_ticks_usec()
	while not _jobs.is_empty():
		var j: Callable = _jobs.pop_front()
		j.call()
		if (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			break


## Everything the next wave of `gs` will draw. Replaces what an earlier
## screen still had waiting: queues used to pile up over a run.
static func queue_siege(gs: Dictionary) -> void:
	_jobs.clear()
	var mod: Variant = gs.get("waveMod") if gs.get("phase") == "siege" else gs.get("nextWaveMod")
	for id: String in Background.LAYERS:
		_jobs.append(Background.layer.bind(id, mod))
	var sky := Weather.of_siege({waveMod = mod, wave = gs["wave"], run = RunModes.of(gs)})
	Background.weather = sky
	var fit := FortKit.fit_of(gs, sky == "snow")
	for st in 4:
		_jobs.append(Base.texture.bind(st, fit))
	for st in 3:
		_jobs.append(SiegeFx.barricade_frame.bind(st))
	for w: String in Weapons.WSCALE:
		_jobs.append(People.weapon_frame.bind(w))
		for mag: bool in [true, false]:
			_jobs.append(People.gun_frame.bind(w, mag))
		_jobs.append(People.gun_part_frame.bind(w))
		_jobs.append(People.mag_frame.bind(w))
	for m: String in ["knife", "bat", "machete", "axe"]:
		_jobs.append(People.melee_frame.bind(m))
	_jobs.append(People.bags_frame)
	_jobs.append(SiegeFx.crate_frame)
	_jobs.append(SiegeFx.chute_frame)
	for gun: bool in [true, false]:
		_jobs.append(SiegeFx.turret_frame.bind(gun, DDifficulty.fort_level(gs, "turret")))
	_jobs.append(Decals._texture)
	for v in 4:
		_jobs.append(Fx.puff_frame.bind(v))
	_jobs.append(Fx.fire_frame.bind(3))
	for v in 3:
		for fr: Callable in [Fx.splat_frame, Fx.fire_frame, Fx.smoke_frame]:
			_jobs.append(fr.bind(v))
	for k: String in ["star", "ball", "cone", "plume"]:
		for v in 3:
			_jobs.append(Fx.flash_frame.bind(k, v))
	for s: Dictionary in gs["soldiers"]:
		if s["state"] == "dead":
			continue
		var look := People.soldier_look(s)
		_jobs.append_array(People.soldier_jobs(look, s["weapon"], s.get("onRoof", false)))
		for f in People.FALL_FRAMES:
			_jobs.append(People.fall_frame.bind(look, f))
		_jobs.append(People.corpse_frame.bind(look))
	if DHumans.is_human_wave_number(int(gs["wave"])):
		return
	_jobs.append_array(Zombies.prewarm_jobs(int(gs.get("day", 1))))


## Queues one job (another screen's needs, e.g. a sortie's frames).
static func add(job: Callable) -> void:
	_jobs.append(job)
