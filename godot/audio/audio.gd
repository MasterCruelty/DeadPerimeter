extends Node
## Sound and music (autoload `Audio`).
##
## Game code never builds sounds: it sends event dictionaries, e.g.
## {t = "shot", w = "rifle", x = 812.0} or {t = "melee", m = "machete"},
## and the music state. The sounds are synthesized beforehand by
## tools/audio/render.py into Ogg files with several variations each
## (index: res://audio/sounds.json): this player picks a variation,
## applies throttles and voice limits, pans by the source's x, and drives
## the music steps, the cutscene scores and the ambiences.
##
## Web: effects use the default "sample" playback, which hands each
## sound to Web Audio (no bus effects there, so panning is done by
## AudioStreamPlayer2D against our own listener and every level is a
## player or bus volume); music and the looping beds are mixed by the
## engine ("stream" playback) for gapless loops.
## Nothing plays before the first click or key press (browsers block
## audio until then).

const INDEX := "res://audio/sounds.json"
const VOICES := 32

## World x the stereo pan is measured from (the camera's centre), and
## the camera zoom (pan = (x - listener_x) * listener_zoom / 450).
var listener_x: float = 450.0
var listener_zoom: float = 1.0

## False until the first click / key press on the web (always true
## elsewhere): until then nothing plays.
var unlocked: bool = false

## Sounds started so far (tests, debug).
var started: int = 0

var _idx: Dictionary = {}
var _streams: Dictionary = {}          # res path -> AudioStream
var _voices: Array[AudioStreamPlayer2D] = []
var _voice_end: PackedFloat64Array = PackedFloat64Array()
var _voice_at: PackedFloat64Array = PackedFloat64Array()
var _listener: AudioListener2D
var _pending: Array[Dictionary] = []   # {at, ev, v, pan, gain}
var _last_pick: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _clock: float = 0.0                 # seconds since start (the engine's audio clock)

# Throttles (AudioEngine.js), in seconds on _clock.
var _shots: Array[Dictionary] = []     # live gunshot voices {key, at, end}
var _last: Dictionary = {}             # throttle name -> last time
var _win: Dictionary = {}              # window name -> [start, count]
var _groan_gap: float = 0.0

# Faders: a player whose gain glides to `target` with time constant
# `tc` (as Web Audio's setTargetAtTime).
class Fader:
	var p: AudioStreamPlayer
	var g: float = 0.0
	var target: float = 0.0
	var tc: float = 0.5
	var db: float = 0.0                  # the file's own gain
	var kill: bool = false               # stop and free once silent
	var key: String = ""

var _loops: Dictionary = {}            # name -> Fader (heli, wind, static, cityHum, bed)
var _music: Array[Fader] = []          # music layers, current one last
var _low: Fader = null                 # siege low-wall voice
var _cue: Fader = null                 # score of the cutscene now playing
var _amb: Dictionary = {}              # ambience of the screen: loop name -> Fader
var _music_state: String = "none"
var _music_key: String = ""
var _music_I: float = 0.0
var _music_flags: Dictionary = {}
var _music_bed_on: bool = false
var _music_was_on: bool = true
var _victory_at: float = -1.0
var _bed_next: float = 0.0
var _bed_step: int = 0

# Ducking: master for the pause menu, music under radio voices.
var _pause_g: float = 1.0
var _pause_target: float = 1.0
var _duck_g: float = 1.0
var _voice_on: bool = false
var _voice_at_t: float = 0.0
var _pulse_until: float = 0.0

# Radio voice (radioVoice.js).
var _tts_ok: bool = false
var _tts_fails: int = 0
var _tts_broken: bool = false
var _tts_line: Dictionary = {}         # {id, started, failed, chatter, at}
var _tts_id: int = 0
var _hiss: Fader = null
var _tts_beep: bool = false            # Central Command signs off with a tone

var _sfx_bus: int = -1
var _music_bus: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	unlocked = not OS.has_feature("web")
	_load_index(INDEX)
	_setup_buses()
	_listener = AudioListener2D.new()
	add_child(_listener)
	_listener.make_current()
	for i in VOICES:
		var p := AudioStreamPlayer2D.new()
		p.bus = "SFX"
		p.attenuation = 0.0
		p.max_distance = 1.0e6
		p.panning_strength = 1.0 / maxf(0.01, float(ProjectSettings.get_setting("audio/general/2d_panning_strength", 0.5)))
		add_child(p)
		_voices.append(p)
	_voice_end.resize(VOICES)
	_voice_at.resize(VOICES)
	_rng.seed = Time.get_ticks_usec()
	Settings.changed.connect(_on_setting)
	_apply_settings()
	_tts_init()
	_web_test_hook()
	get_tree().node_added.connect(_on_node_added)


# Browser check of the web build (tools/audio/web-check.mjs): with
# ?audiotest in the address, window.dpAudio.play(json) sends sound
# events, state() reports the player and quiet() turns the ambience off. Absent otherwise.
var _js_cbs: Array[JavaScriptObject] = []
var _no_ambience: bool = false


func _web_test_hook() -> void:
	if not OS.has_feature("web") or str(JavaScriptBridge.eval("location.search")).find("audiotest") < 0:
		return
	var play_cb := JavaScriptBridge.create_callback(func(args: Array) -> void:
		var d: Variant = JSON.parse_string(str(args[0]))
		if d is Array:
			play_all(d)
		elif d is Dictionary:
			play(d))
	var state_cb := JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var st := music_debug()
		st["unlocked"] = unlocked
		st["live_shots"] = live_shots()
		st["started"] = started
		JavaScriptBridge.eval("window.dpAudioState = %s" % JSON.stringify(st)))
	var quiet_cb := JavaScriptBridge.create_callback(func(_args: Array) -> void: _no_ambience = true)
	_js_cbs = [play_cb, state_cb, quiet_cb]
	var o: JavaScriptObject = JavaScriptBridge.create_object("Object")
	o.set("play", play_cb)
	o.set("state", state_cb)
	o.set("quiet", quiet_cb)
	JavaScriptBridge.get_interface("window").set("dpAudio", o)


## Stops every sound and the music at once.
func stop_all() -> void:
	_pending.clear()
	_loops.clear()
	_music.clear()
	_dying.clear()
	_low = null
	_cue = null
	_amb.clear()
	_hiss = null
	_music_state = "none"
	_music_key = ""
	for c in get_children():
		if c is AudioStreamPlayer:
			(c as AudioStreamPlayer).stop()
		elif c is AudioStreamPlayer2D:
			(c as AudioStreamPlayer2D).stop()
	for c in get_children():
		if c is AudioStreamPlayer:
			c.queue_free()


func _exit_tree() -> void:
	stop_all()


func _load_index(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("audio index missing: %s" % path)
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		_idx = d


# The buses come from res://default_bus_layout.tres: Master (with the
# React master limiter as a compressor, -10 dB, 6:1, 3 ms / 180 ms; the
# web's sample playback skips bus effects), SFX and Music. Do not create
# them with AudioServer.add_bus(): on the web (Godot 4.7.1) it puts the
# new bus in front of Master in the page's audio graph, which cuts
# Master off the speakers and silences every effect.
func _setup_buses() -> void:
	_sfx_bus = AudioServer.get_bus_index("SFX")
	_music_bus = AudioServer.get_bus_index("Music")


func _on_setting(key: String) -> void:
	if key == "sound" or key == "music":
		_apply_settings()


func _apply_settings() -> void:
	# React: the mute button silences everything (music included) and
	# the radio voice; MUSIC off silences only the music.
	AudioServer.set_bus_mute(0, not Settings.sound)
	if not Settings.sound:
		_stop_speech()
	if not Settings.music:
		cue_stop()
	if _music_state != "none":
		set_music(_music_state, _music_I, _music_flags)


func _input(event: InputEvent) -> void:
	if unlocked:
		return
	var pressed := (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
		or (event is InputEventKey and (event as InputEventKey).pressed) \
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	if pressed:
		unlock()


## Lets sound play (called on the first click or key; the browser only
## starts audio after a user gesture). web/shell.html primes speech.
func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	if _music_state != "none":
		var s := _music_state
		_music_state = "none"
		set_music(s, _music_I, _music_flags)


# ── Events ─────────────────────────────────────────────────────────

## One sound event. `x` is the world x of the source when it has one
## (panned against `listener_x`).
func play(e: Dictionary) -> void:
	if not unlocked or not Settings.sound or _idx.is_empty():
		return
	var t: String = str(e.get("t", ""))
	var p := _pan(e)
	match t:
		"shot", "fire":
			_shot(str(e.get("w", "rifle")), p, bool(e.get("in", false)), float(e.get("level", 1.0)))
			if not e.has("level"):
				_bullet_lands(p, t == "fire")
		"shell":
			_play("shell")
		"reload":
			_reload(str(e.get("w", "rifle")), float(e.get("dur", 1600.0)))
		"hit":
			if _throttle("hit", 0.085):
				_play("hit", p)
		"zdie":
			_zombie_die(str(e.get("zt", "walker")), p)
		"groan":
			_groan(str(e.get("zt", "walker")), p)
		"zatk":
			if _throttle("zatk", 0.14):
				_play("zatk", p)
		"hdie":
			_human_die(p, float(e.get("deep", _rng.randf())))
		"hshout":
			if _throttle("hshout", 0.9):
				_play("hshout.%d" % _deep(float(e.get("deep", _rng.randf()))), p)
		"hhurt":
			if _throttle("hhurt", 0.22):
				_play("hhurt", p)
		"melee", "slash":
			_melee(str(e.get("m", "knife")), p, false)
		"swish":
			_melee(str(e.get("m", "knife")), p, true)
		"mbreak":
			var m := str(e.get("m", "knife"))
			_play("mbreak.%s" % (m if m == "bat" or m == "axe" else "knife"), p)
		"explosion", "grenade", "pin", "roll", "swap", "spit", "bite", "door", "fall", "ricochet", "stone":
			_play(t, p, float(e.get("level", 1.0)))
		"step":
			_play("step.%s" % str(e.get("floor", "street")), p, float(e.get("level", 1.0)))
		"ui":
			_play("ui.%s" % str(e.get("n", "click")))
		"clink":
			if _throttle("clink", 0.06):
				_play("clink", p)
		"roar":
			if _throttle("roar", 0.6):
				_play("roar", p)
		"pickup", "wclr", "squelch", "siren", "scream", "crackle", "titleSting":
			_play(t, p, float(e.get("level", 1.0)))
		"thud", "bhit":
			_play(t, p)
		"loopStart":
			_loop_start(str(e.get("n", "")), float(e.get("level", 1.0)), float(e.get("tc", 0.6)))
		"loopStop":
			_loop_stop(str(e.get("n", "")), float(e.get("tc", 0.6)))
		"say":
			speak(str(e.get("line", "")), {}, e.get("who", {}))
		"staticStart":
			_loop_start("static", float(e.get("level", 0.5)), 0.4)
		"staticStop":
			_loop_stop("static", 0.3)
		"heliStart":
			_loop_start("heli", float(e.get("intensity", 0.8)), 0.6)
		"heliStop":
			_loop_stop("heli", 0.5)
		"windStart":
			_loop_start("wind", float(e.get("intensity", 0.6)), 1.0)
		"windStop":
			_loop_stop("wind", 0.8)
		"cityHum":
			_loop_start("cityHum", 1.0, 1.4)
		"cityHumStop":
			_loop_stop("cityHum", 1.0)
		"chatter":
			_chatter(e.get("pitch", "mid"), int(e.get("syllables", 4)), bool(e.get("urgent", false)))


## Several events at once (a frame's soundQ).
func play_all(events: Array) -> void:
	for e: Variant in events:
		if e is Dictionary:
			play(e)


func _pan(e: Dictionary) -> float:
	if not e.has("x"):
		return 0.0
	return clampf(((float(e["x"]) - listener_x) * listener_zoom) / 450.0, -1.0, 1.0)


func _deep(d: float) -> int:
	return clampi(roundi(clampf(d, 0.0, 1.0) * 3.0), 0, 3)


func _throttle(key: String, gap: float) -> bool:
	if _clock - float(_last.get(key, -1.0e9)) < gap:
		return false
	_last[key] = _clock
	return true


# Up to `n` in one `span`; the count restarts after it.
func _window(key: String, span: float, n: int) -> bool:
	var w: Array = _win.get(key, [-1.0e9, 0])
	if _clock - float(w[0]) > span:
		w = [_clock, 0]
	w[1] = int(w[1]) + 1
	_win[key] = w
	return int(w[1]) <= n


const GUN_BASE := {ak = "rifle", smg = "rifle", revolver = "pistol", hunting = "sniper", dbarrel = "shotgun"}

## The engine's gun key for a weapon (found guns fall back on their class).
func gun_key(w: String) -> String:
	var shots: Dictionary = _idx.get("shot", {})
	if shots.has(w):
		return w
	var b: String = GUN_BASE.get(w, w)
	return b if shots.has(b) else "rifle"


# Gunshots: two reports of the same gun in the same instant play once;
# past 8 live voices the extras (clatter, pump, bolt) drop, past 16 new
# shots are skipped (AudioEngine._shotGate).
func _shot(w: String, pan: float, indoor: bool, level: float = 1.0) -> void:
	var key := gun_key(w)
	_shots = _shots.filter(func(s: Dictionary) -> bool: return float(s["end"]) > _clock)
	if _shots.size() >= 16:
		return
	for s in _shots:
		if s["key"] == key and _clock - float(s["at"]) < 0.016:
			return
	var gate: float = float((_idx["shot"][key] as Dictionary).get("gate", 0.3))
	_shots.append({key = key, at = _clock, end = _clock + gate})
	var ev := "shot.%s.%s" % [key, "in" if indoor and _idx["events"].has("shot.%s.in" % key) else "out"]
	var v := _pick(ev)
	_start(ev, v, pan, level)
	if _shots.size() <= 8 and level >= 1.0 and _idx["events"].has("shotx." + key):
		_start("shotx." + key, v, pan)


# Where the bullet ends up: now and then a ricochet or a chipped wall
# after the report; hostile fire also cracks past the listener.
func _bullet_lands(pan: float, hostile: bool) -> void:
	if hostile and _throttle("whiz", 0.12):
		_later(0.03, "whiz", _pick("whiz"), clampf(pan * 0.3, -1.0, 1.0))
	if _rng.randf() < (0.35 if hostile else 0.14) and _throttle("lands", 0.35):
		var ev := "ricochet" if _rng.randf() < 0.45 else "stone"
		_later(_rng.randf_range(0.06, 0.16), ev, _pick(ev), clampf(pan + _rng.randf_range(-0.6, 0.6), -1.0, 1.0))


# ── Buttons ────────────────────────────────────────────────────────

## Every button of the game clicks; one with the metadata "snd" plays
## that ui sound instead ("" = none).
func _on_node_added(n: Node) -> void:
	if not n is BaseButton:
		return
	var b := n as BaseButton
	if b.pressed.is_connected(_on_button):
		return
	b.pressed.connect(_on_button.bind(b))
	b.mouse_entered.connect(_on_hover.bind(b))


func _on_button(b: BaseButton) -> void:
	var k := str(b.get_meta("snd", "click"))
	if k != "" and _throttle("ui", 0.04):
		play({t = "ui", n = k})


func _on_hover(b: BaseButton) -> void:
	if not b.disabled and b.is_visible_in_tree() and not ScreenFit.touch() and _throttle("hover", 0.05):
		play({t = "ui", n = "hover"})


## Number of gunshot voices the gate counts as live (tests, debug).
func live_shots() -> int:
	return _shots.filter(func(s: Dictionary) -> bool: return float(s["end"]) > _clock).size()


const RELOAD_CLASS := {ak = "rifle", smg = "rifle", hunting = "bolt", sniper = "bolt", revolver = "revolver", dbarrel = "break", pistol = "pistol", shotgun = "shotgun"}

## Reload layers, each started at its moment of the reload time `dur` (ms).
func _reload(w: String, dur: float) -> void:
	var cls: String = RELOAD_CLASS.get(w, RELOAD_CLASS.get(GUN_BASE.get(w, ""), "rifle"))
	var r: Dictionary = _idx["reload"].get(cls, {})
	var at: Array = r.get("at", [])
	var d := dur / 1000.0
	var v := _rng.randi_range(0, (_idx["events"]["reload.%s.0" % cls]["v"] as Array).size() - 1)
	for i in at.size():
		var a: Array = at[i]
		_later(float(a[0]) + float(a[1]) * d, "reload.%s.%d" % [cls, i], v, 0.0)


func _zombie_die(zt: String, pan: float) -> void:
	# A mine or a shotgun can drop several at once: voice two of them,
	# the rest just hit the ground.
	if not _window("zdie", 0.09, 2):
		_play("zdie.thud", pan)
		return
	_play("zdie.%s" % (zt if zt in ["runner", "brute", "tank"] else "walker"), pan)


func _human_die(pan: float, deep: float) -> void:
	if not _window("hdie", 0.09, 2):
		_play("zdie.thud", pan)
		return
	_play("hdie.%d" % _deep(deep), pan)


func _groan(zt: String, pan: float) -> void:
	if _clock - float(_last.get("groan", -1.0e9)) < _groan_gap:
		return
	_last["groan"] = _clock
	_groan_gap = 0.65 + _rng.randf() * 0.5
	var k := "walker"
	if zt == "runner" or zt == "spitter":
		k = zt
	elif zt == "tank" or zt == "brute":
		k = "brute"
	_play("groan." + k, pan)


# Melee: a pile-up of blows in one instant plays three at most.
func _melee(m: String, pan: float, miss: bool) -> void:
	if not _window("melee", 0.07, 3):
		return
	var k := m if m in ["bat", "machete", "axe"] else "knife"
	_play(("swish." if miss else "melee.") + k, pan)


## Plays a random variation of `ev` (a sounds.json event).
func _play(ev: String, pan: float = 0.0, gain: float = 1.0) -> void:
	if not _idx["events"].has(ev):
		push_warning("no sound for %s" % ev)
		return
	_start(ev, _pick(ev), pan, gain)


# A variation, not the one played last time.
func _pick(ev: String) -> int:
	var n := (_idx["events"][ev]["v"] as Array).size()
	if n <= 1:
		return 0
	var last := int(_last_pick.get(ev, -1))
	var v := _rng.randi_range(0, n - 2)
	if v >= last and last >= 0:
		v += 1
	_last_pick[ev] = v
	return v


func _later(delay: float, ev: String, v: int, pan: float) -> void:
	if delay <= 0.0:
		_start(ev, v, pan)
	else:
		_pending.append({at = _clock + delay, ev = ev, v = v, pan = pan})


# Plays variation `v` of `ev` from its bank on a free voice (or the
# oldest one).
func _start(ev: String, v: int, pan: float, gain: float = 1.0) -> void:
	# A variation is [bank, index of the sound in the bank].
	var bv: Array = _idx["events"][ev]["v"][v]
	var bank: Dictionary = _idx["banks"][bv[0]]
	var part: Array = bank["at"][int(bv[1])]
	var stream := _stream(str(bank["file"]))
	if stream == null:
		return
	var best := 0
	for i in VOICES:
		if not _voices[i].playing or _voice_end[i] <= _clock:
			best = i
			break
		if _voice_at[i] < _voice_at[best]:
			best = i
	var p := _voices[best]
	# Web sample playback keeps a stolen voice's Web Audio source running
	# to the end of the bank unless it is stopped first.
	if p.playing:
		p.stop()
	if p.stream != stream:
		p.stream = stream
	# The engine's stereo panner (equal power, ±0.8) as the 2D player's
	# linear pan, levelled so the louder side matches it.
	var q := clampf(pan, -1.0, 1.0) * 0.8
	var w := get_viewport().get_visible_rect().size.x if is_inside_tree() else 900.0
	p.position = _listener.position + Vector2(q * w, 0.0)
	var side := 0.5 + 0.5 * q
	var lin := gain * _eq_power(q) / maxf(side, 1.0 - side)
	p.volume_db = float(bank["db"]) + linear_to_db(maxf(lin, 1.0e-5))
	p.play(float(part[0]))
	started += 1
	_voice_end[best] = _clock + float(part[1]) + 0.02
	_voice_at[best] = _clock


# Louder channel of the engine's panner for a mono source at `q`
# (StereoPanner: cos/sin of (q + 1) π/4; centre: unpanned, 1).
static func _eq_power(q: float) -> float:
	if q == 0.0:
		return 1.0
	var a := (q + 1.0) * PI / 4.0
	return maxf(cos(a), sin(a))


func _stream(file: String) -> AudioStream:
	var path := "res://audio/" + file
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = load(path) as AudioStream
	_streams[path] = s
	return s


# ── Ambient loops ──────────────────────────────────────────────────

func _loop_start(name: String, level: float, tc: float) -> void:
	if _loops.has(name) and not (_loops[name] as Fader).kill:
		# Already running: it moves to the new level.
		(_loops[name] as Fader).target = level
		(_loops[name] as Fader).tc = tc
		return
	var l: Dictionary = _idx["loop"].get(name, {})
	if l.is_empty():
		return
	var f := _fader(str(l["file"]), float(l["db"]), "SFX", true, 0.0, float(l.get("loop_offset", 0.0)))
	f.target = level
	f.tc = tc
	_loops[name] = f


## Ambience of the screen, loop name -> level ({} = none). Call it a few
## times a second: what is not named fades out.
func set_ambience(want: Dictionary) -> void:
	if not unlocked or not Settings.sound or _no_ambience:
		want = {}
	for k: String in _amb.keys():
		if not want.has(k):
			var f: Fader = _amb[k]
			f.target = 0.0
			f.tc = 0.5
			f.kill = true
			_dying.append(f)
			_amb.erase(k)
	for k: String in want:
		if not _amb.has(k):
			var l: Dictionary = _idx["loop"].get(k, {})
			if l.is_empty():
				continue
			var len := float(l["len"]) - float(l.get("loop_offset", 0.0))
			_amb[k] = _fader(str(l["file"]), float(l["db"]), "SFX", true, _rng.randf() * len * 0.9, float(l.get("loop_offset", 0.0)))
			(_amb[k] as Fader).tc = 1.2
		(_amb[k] as Fader).target = float(want[k])


func _loop_stop(name: String, tc: float) -> void:
	if not _loops.has(name):
		return
	var f: Fader = _loops[name]
	f.target = 0.0
	f.tc = tc
	f.kill = true
	_loops.erase(name)
	_dying.append(f)


var _dying: Array[Fader] = []


# `loop_offset`: where the loop restarts (the files start with a short
# lead of the loop's end, see tools/audio/render.py); 0 for one-shots.
func _fader(file: String, db: float, bus: String, loop: bool, from: float = 0.0, loop_offset: float = 0.0) -> Fader:
	var f := Fader.new()
	f.p = AudioStreamPlayer.new()
	f.p.bus = bus
	# Music and beds are mixed by the engine even on the web: Web Audio
	# sample playback loops by restarting the source (an audible seam)
	# and copies the whole decoded file at each start.
	f.p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	var s := load("res://audio/" + file) as AudioStream
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = loop
		(s as AudioStreamOggVorbis).loop_offset = loop_offset
	f.p.stream = s
	f.db = db
	f.p.volume_db = -80.0
	add_child(f.p)
	f.p.play(from + loop_offset)
	return f


## Siege drum bed, the stand-in for the music when MUSIC is off
## (AudioEngine.startBg / stopBg): ignored while the music plays.
func bed(on: bool) -> void:
	if on:
		if Settings.music or not unlocked:
			return
		if _loops.has("bed"):
			return
		_loop_start("bed", 1.0, 1.4)
		_bed_step = 0
		_bed_next = _clock
	else:
		_loop_stop("bed", 1.2)


func _bed_tick() -> void:
	if not _loops.has("bed") or _clock < _bed_next:
		return
	# Strong, soft, medium, with loose gaps.
	var levels := [1.0, 0.46, 0.77]
	var gaps := [[0.86, 0.3], [0.51, 0.19], [0.68, 0.32]]
	var g: float = (_loops["bed"] as Fader).g
	_play("bedKick", 0.0, levels[_bed_step] * g)
	var gp: Array = gaps[_bed_step]
	_bed_next = _clock + float(gp[0]) + _rng.randf() * float(gp[1])
	_bed_step = (_bed_step + 1) % 3


## Pause: everything is lowered to a faint bed (AudioEngine.duck).
func pause(on: bool) -> void:
	_pause_target = 0.18 if on else 1.0


# ── Music ──────────────────────────────────────────────────────────

## Music state: "title", "command", "siege", "sortie", "finale",
## "victory", "defeat" or "none"; `intensity` 0..1 and the flags the
## siege and sortie tracks read ({boss = true, low = true}). Call it a
## few times a second (the React tickMusic ran every 250 ms): the
## intensity is smoothed per call as there (rise fast, settle slowly).
func set_music(state: String, intensity: float = 0.0, flags: Dictionary = {}) -> void:
	var want := state if unlocked and Settings.sound and Settings.music else "none"
	# MUSIC switched off during a siege: the old drum bed takes over.
	if not Settings.music and _music_was_on and state == "siege" and not bool(flags.get("paused", false)):
		bed(true)
	if Settings.music and _loops.has("bed"):
		bed(false)
	_music_was_on = Settings.music
	_music_flags = flags
	if want != _music_state:
		var prev := _music_state
		_music_state = want
		_music_fade_all(0.45)
		_music_key = ""
		_victory_at = -1.0
		_set_low(false)
		if want == "victory" or want == "defeat":
			var s: Dictionary = _idx["sting"][want]
			var f := _fader(str(s["file"]), float(s["db"]), "Music", false)
			f.target = 1.0
			f.tc = 0.01
			_music.append(f)
			if want == "victory":
				_victory_at = _clock + 6.5
		if prev == "none" and want == "none":
			return
	_music_I += (intensity - _music_I) * (0.3 if intensity > _music_I else 0.06)
	if want in ["title", "command", "siege", "sortie", "finale"]:
		_music_level(want)


func _music_level(state: String) -> void:
	var key := state
	var lvl := 0
	if state == "siege" or state == "sortie" or state == "finale":
		var th: Array = {siege = [0.3, 0.7], sortie = [0.22, 0.65], finale = [0.53]}[state]
		var cur := -1
		if _music_key.begins_with(state + "."):
			cur = int(_music_key.substr(state.length() + 1, 1))
		for i in th.size():
			var edge: float = float(th[i])
			# Hysteresis: hold the current step a little past its edge.
			if cur > i:
				edge -= 0.05
			elif cur >= 0 and cur <= i:
				edge += 0.05
			if _music_I >= edge:
				lvl = i + 1
		key = "%s.%d" % [state, lvl]
		if state == "siege" and bool(_music_flags.get("boss", false)):
			key += "b"
	if state == "siege":
		_set_low(bool(_music_flags.get("low", false)), lvl)
	if key == _music_key:
		return
	var m: Dictionary = _idx["music"].get(key, {})
	if m.is_empty():
		return
	# Same state, other intensity: cross-fade at the same point of the
	# phrase. New state: fade in from the top (Track: 0.7 s in, 0.45 s out).
	var from := 0.0
	var tc_in := 0.7
	if _music_key != "" and not _music.is_empty():
		var old: Fader = _music.back()
		var old_m: Dictionary = _idx["music"].get(old.key, {})
		if not old_m.is_empty():
			var pos := old.p.get_playback_position() - float(old_m.get("loop_offset", 0.0))
			var old_len := float(old_m["len"]) - float(old_m.get("loop_offset", 0.0))
			from = fposmod(pos / old_len, 1.0) * (float(m["len"]) - float(m.get("loop_offset", 0.0)))
		tc_in = 0.4
		_music_fade_all(0.4)
	_music_key = key
	var f := _fader(str(m["file"]), float(m["db"]), "Music", true, from, float(m.get("loop_offset", 0.0)))
	f.key = key
	f.target = 1.0
	f.tc = tc_in
	_music.append(f)


## The score of a cutscene, `at` seconds in: a one-shot written to its
## timeline ("cue" in the index), or a music loop. Stops with cue_stop().
func cue(name: String, at: float = 0.0) -> void:
	cue_stop()
	if not unlocked or not Settings.sound or not Settings.music or _idx.is_empty():
		return
	var m: Dictionary = _idx["cue"].get(name, {})
	var loop := m.is_empty()
	if loop:
		m = _idx["music"].get(name, {})
	if m.is_empty() or (not loop and at >= float(m["len"])):
		return
	_cue = _fader(str(m["file"]), float(m["db"]), "Music", loop, at, float(m.get("loop_offset", 0.0)))
	_cue.key = name
	_cue.target = 1.0
	_cue.tc = 0.02 if at < 0.5 else 0.3


func cue_stop() -> void:
	if _cue == null:
		return
	_cue.target = 0.0
	_cue.tc = 0.35
	_cue.kill = true
	_dying.append(_cue)
	_cue = null


func _set_low(on: bool, lvl: int = 0) -> void:
	var key := "siege.low.%d" % lvl
	if _low != null and (_low.key != key or not on):
		_low.target = 0.0
		_low.tc = 1.2
		_low.kill = true
		_dying.append(_low)
		_low = null
	if on and _low == null:
		var m: Dictionary = _idx["music"][key]
		_low = _fader(str(m["file"]), float(m["db"]), "Music", true, 0.0, float(m.get("loop_offset", 0.0)))
		_low.key = key
		_low.target = 1.0
		_low.tc = 1.2


func _music_fade_all(tc: float) -> void:
	for f in _music:
		f.target = 0.0
		f.tc = tc
		f.kill = true
		_dying.append(f)
	_music.clear()


## Lowers the music while a radio voice speaks (true) and restores it.
## A spoken line holds the duck until it ends (12 s at most).
func duck(on: bool) -> void:
	_voice_on = on
	_voice_at_t = _clock


func _duck_pulse(sec: float) -> void:
	_pulse_until = maxf(_pulse_until, _clock + sec)


## Music state and level now playing (tests, debug).
func music_debug() -> Dictionary:
	return {state = _music_state, key = _music_key, I = snappedf(_music_I, 0.01), layers = _music.size(),
		low = _low != null, cue = _cue.key if _cue != null else "", ambience = _amb.keys(), ducked = _duck_g < 0.99}


# ── Frame update ───────────────────────────────────────────────────

func _process(delta: float) -> void:
	tick(delta)


## Advances the audio clock by `dt` seconds: delayed layers, faders,
## ducking, the drum bed and the radio voice watchdog.
func tick(dt: float) -> void:
	_clock += dt
	if not _pending.is_empty():
		var keep: Array[Dictionary] = []
		for p in _pending:
			if float(p["at"]) <= _clock:
				_start(str(p["ev"]), int(p["v"]), float(p["pan"]))
			else:
				keep.append(p)
		_pending = keep
	for i in VOICES:
		if _voices[i].playing and _voice_end[i] <= _clock:
			_voices[i].stop()
	if _victory_at >= 0.0 and _clock >= _victory_at:
		_victory_at = -1.0
		_music_key = ""
		_music_level("title")
	var ducked := (_voice_on and _clock - _voice_at_t < 12.0) or _clock < _pulse_until
	_duck_g = _glide(_duck_g, 0.32 if ducked else 1.0, 0.06 if ducked else 0.5, dt)
	_pause_g = _glide(_pause_g, _pause_target, 0.08, dt)
	AudioServer.set_bus_volume_db(_music_bus, linear_to_db(maxf(_duck_g, 1.0e-4)))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(_pause_g, 1.0e-4)))
	for f in _music:
		_fade(f, dt)
	if _low != null:
		_fade(_low, dt)
	if _cue != null:
		_fade(_cue, dt)
	for k: String in _loops:
		_fade(_loops[k], dt)
	for k: String in _amb:
		_fade(_amb[k], dt)
	if _hiss != null:
		_fade(_hiss, dt)
	if not _dying.is_empty():
		var alive: Array[Fader] = []
		for f in _dying:
			_fade(f, dt)
			if f.g > 0.001:
				alive.append(f)
			else:
				f.p.stop()
				f.p.queue_free()
		_dying = alive
	_bed_tick()
	_tts_watch()


static func _glide(g: float, target: float, tc: float, dt: float) -> float:
	return target if absf(g - target) < 1.0e-5 else target + (g - target) * exp(-dt / maxf(tc, 1.0e-3))


func _fade(f: Fader, dt: float) -> void:
	f.g = _glide(f.g, f.target, f.tc, dt)
	# Only when it moves: each write swaps the player's volumes under the
	# mixer thread.
	var v := f.db + linear_to_db(maxf(f.g, 1.0e-5))
	if absf(v - f.p.volume_db) > 0.02:
		f.p.volume_db = v


# ── Radio voice ────────────────────────────────────────────────────

## `voice`: pitch and rate of the spoken voice.
const SPEAKERS := {
	reyes = {name = "Dr. Elena Reyes", pitch = "high", female = true, voice = [1.06, 1.02]},
	hale = {name = "Sgt. Marcus Hale", pitch = "low", voice = [0.82, 0.96]},
	jun = {name = "Jun Park", pitch = "mid", voice = [1.14, 1.12]},
	voss = {name = "Col. Adaeze Voss", pitch = "mid", female = true, voice = [0.9, 0.95]},
	command = {name = "Central Command", pitch = "low", voice = [0.86, 0.94]},
}
const NOVELTY := "albert|bad news|bahh|bells|boing|bubbles|cellos|deranged|good news|hysterical|organ|trinoids|whisper|wobble|zarvox|jester|superstar|junior|ralph|kathy|fred|princess|grand(ma|pa)|rocko|eddy|flo\\b|reed|sandy|shelley|espeak"
const MALE := "\\bmale\\b|maschile|luca|diego|giuseppe|cosimo|paolo|benigno|gianni|rinaldo|lorenzo|alessandro|giorgio|daniel|arthur|guy|ryan|christopher|eric|roger|steffan|thomas|aaron|oliver|george|david|mark|james|rishi|alex\\b|tom\\b|liam|brian|andrew|william|connor|mitchell|prabhat|davis|tony|jason"
const FEMALE := "female|femminile|alice|elsa|isabella|federica|paola|carla|fiamma|giulia|palmira|pierina|samantha|victoria|karen|zira|susan|hazel|aria|jenny|moira|tessa|fiona|libby|sonia|serena|ava|allison|emma|michelle|natasha|clara|google us english"
var _re_novelty: RegEx
var _re_male: RegEx
var _re_female: RegEx
var _re_good: RegEx
var _re_google: RegEx
var _re_en: RegEx
var _re_emoji: RegEx


func _tts_init() -> void:
	_re_novelty = RegEx.create_from_string("(?i)" + NOVELTY)
	_re_male = RegEx.create_from_string("(?i)" + MALE)
	_re_female = RegEx.create_from_string("(?i)" + FEMALE)
	_re_good = RegEx.create_from_string("(?i)natural|neural|online|premium|enhanced")
	_re_google = RegEx.create_from_string("(?i)google")
	_re_en = RegEx.create_from_string("(?i)en[-_](us|gb|au|ie|ca)")
	_re_emoji = RegEx.create_from_string("[\\x{1F300}-\\x{1FAFF}\\x{2600}-\\x{27BF}★☆◆■◇▲▼]")
	_tts_ok = bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)) \
		and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)
	if _tts_ok:
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_STARTED, _tts_started)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _tts_ended)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _tts_canceled)


func _score(v: Dictionary) -> int:
	var n := str(v.get("name", ""))
	var sc := 0
	if _re_good.search(n):
		sc += 6
	if _re_google.search(n):
		sc += 2
	if _re_male.search(n):
		sc += 3
	if _re_female.search(n):
		sc -= 2
	if _re_en.search(str(v.get("language", ""))):
		sc += 1
	return sc


## The device's voices for a language ("en", "it"), best first.
func ranked_voices(lang: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _tts_ok:
		return out
	for v: Dictionary in DisplayServer.tts_get_voices():
		if str(v.get("language", "")).to_lower().begins_with(lang) and _re_novelty.search(str(v.get("name", ""))) == null:
			out.append(v)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _score(a) > _score(b))
	return out


# One consistent voice per speaker among the best few; women on the net
# get a female voice when the device has one.
func _pick_voice(key: String, lang: String, female: bool) -> String:
	var pool := ranked_voices(lang)
	if pool.is_empty() and lang == "en" and _tts_ok:
		for v: Dictionary in DisplayServer.tts_get_voices():
			if _re_novelty.search(str(v.get("name", ""))) == null:
				pool.append(v)
	if female:
		var fem: Array[Dictionary] = []
		for v in pool:
			var n := str(v.get("name", ""))
			if _re_female.search(n) and not _re_male.search(n):
				fem.append(v)
		if not fem.is_empty():
			pool = fem
	if pool.is_empty():
		return ""
	var top := pool.slice(0, mini(4, pool.size()))
	var h := 0
	for c in key.to_utf8_buffer():
		h = (h * 31 + c) & 0xFFFFFFFF
		if h >= 0x80000000:
			h -= 0x100000000
	return str(top[absi(h) % top.size()].get("id", ""))


## Pitch of the spoken voice for a preset or a soldier's voice (Hz,
## 115-235): wide enough to tell the squad apart, short of the range
## where device voices turn into cartoons.
static func tts_pitch(pitch: Variant) -> float:
	if pitch is float or pitch is int:
		return clampf(0.84 + (float(pitch) - 115.0) / 120.0 * 0.32, 0.84, 1.16)
	match str(pitch):
		"low":
			return 0.86
		"high":
			return 1.1
	return 0.98


## Speaking rate: everyone has their own, steady pace.
static func tts_rate(key: String) -> float:
	return 0.96 + float(absi(key.hash()) % 5) * 0.03


## A radio line spoken by a voice: `line` is the English key, `params`
## its placeholders, `who` the speaker ({npc = "hale"} or {soldier =
## {...}}). Optional in `who`: `pitch` (preset or the soldier's voice
## Hz), `urgent`, `name`. Spoken by the device's text-to-speech in the
## game language when it has a voice for it (else the English line),
## with the radio click and hiss around it; the procedural radio chatter
## plays instead when there is no voice or speech fails.
func speak(line: String, params: Dictionary = {}, who: Dictionary = {}) -> void:
	if not unlocked or not Settings.sound or line == "":
		return
	var npc: Dictionary = SPEAKERS.get(str(who.get("npc", "")), {})
	var soldier: Dictionary = who.get("soldier", {}) if who.get("soldier") is Dictionary else {}
	var pitch: Variant = who.get("pitch", soldier.get("voicePitch", npc.get("pitch", null)))
	if pitch == null:
		var h := 0
		for c in line.to_utf8_buffer():
			h = (h * 31 + c) & 0xFFFFFFFF
			if h >= 0x80000000:
				h -= 0x100000000
		pitch = ["low", "mid", "high"][absi(h) % 3]
	var urgent := bool(who.get("urgent", false))
	var name := str(who.get("name", soldier.get("name", npc.get("name", ""))))
	var sl := I18n.speech_lang()
	var local := I18n.t_if_any(line, params) if sl != "en" and not ranked_voices(sl).is_empty() else ""
	var say := local if local != "" else I18n.fill(line, params)
	var lang := sl if local != "" else "en"
	say = say.replace("\"", "")
	var v: Array = npc.get("voice", [tts_pitch(pitch), tts_rate(name)])
	_tts_beep = str(who.get("npc", "")) == "command"
	if not _speak_tts(say, pitch, urgent, name, lang, bool(npc.get("female", false)), v):
		_chatter(pitch, clampi(roundi(line.length() / 5.0), 2, 6), urgent)


func _chatter(pitch: Variant, syllables: int, urgent: bool) -> void:
	_duck_pulse(1.1)
	var p := "mid"
	if pitch is float or pitch is int:
		# Soldier voice 115–235 Hz → the engine's 95–165 Hz; nearest preset.
		var f := 95.0 + clampf((float(pitch) - 115.0) / 120.0, 0.0, 1.0) * 70.0
		p = "low" if f < 111.0 else ("mid" if f < 136.0 else "high")
	elif str(pitch) in ["low", "high"]:
		p = str(pitch)
	_play("chatter.%s.%d%s" % [p, clampi(syllables, 2, 6), "u" if urgent else ""])


func _speak_tts(text: String, pitch: Variant, urgent: bool, key: String, lang: String, female: bool, tone: Array = [1.0, 1.0]) -> bool:
	if not _tts_ok or _tts_broken:
		return false
	var c := _re_emoji.sub(text, "", true).strip_edges()
	while c.find("  ") >= 0:
		c = c.replace("  ", " ")
	if c == "":
		return false
	var voice := _pick_voice(key if key != "" else str(pitch), lang, female)
	if voice == "":
		return false
	_stop_speech()
	_play("squelch", 0.0, 1.2 if urgent else 1.0)
	_hiss_on(1.3 if urgent else 1.0)
	_tts_id += 1
	_tts_line = {id = _tts_id, started = false, failed = false, at = _clock, chatter = [pitch, clampi(roundi(text.length() / 5.0), 2, 6), urgent]}
	DisplayServer.tts_speak(c, voice, 95, float(tone[0]) * (1.04 if urgent else 1.0), float(tone[1]) * (1.13 if urgent else 1.0), _tts_id, true)
	return true


func _stop_speech() -> void:
	if _tts_ok and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()
	_hiss_off()
	_tts_line = {}


# The hiss under live speech: the radio static bed.
func _hiss_on(level: float) -> void:
	_hiss_off()
	var l: Dictionary = _idx["loop"].get("static", {})
	if l.is_empty():
		return
	_hiss = _fader(str(l["file"]), float(l["db"]), "SFX", true, 0.0, float(l.get("loop_offset", 0.0)))
	_hiss.target = level
	_hiss.tc = 0.015


func _hiss_off() -> void:
	if _hiss == null:
		return
	_hiss.target = 0.0
	_hiss.tc = 0.03
	_hiss.kill = true
	_dying.append(_hiss)
	_hiss = null


func _tts_started(id: int) -> void:
	if _tts_line.get("id", -1) != id:
		return
	if bool(_tts_line["failed"]):
		DisplayServer.tts_stop()
		return
	_tts_line["started"] = true
	_tts_fails = 0
	duck(true)


func _tts_ended(id: int) -> void:
	if _tts_line.get("id", -1) != id:
		return
	_play("squelch", 0.0, 0.9)
	if _tts_beep:
		_later(0.09, "ui.beep", 0, 0.0)
	_hiss_off()
	duck(false)
	_tts_line = {}


# Our own cancels clear the line first: a cancel of the current line
# before it started is the engine giving up on it (a failed line).
func _tts_canceled(id: int) -> void:
	if _tts_line.get("id", -1) != id:
		return
	if not bool(_tts_line["started"]):
		_tts_fail()
		return
	_hiss_off()
	duck(false)
	_tts_line = {}


# speak() can succeed and still say nothing: no start within 3 s hands
# the line to the chatter; after two such lines speech is given up.
func _tts_watch() -> void:
	if _tts_line.is_empty() or bool(_tts_line["started"]) or bool(_tts_line["failed"]):
		return
	if _clock - float(_tts_line["at"]) > 3.0:
		_tts_fail()


func _tts_fail() -> void:
	if _tts_line.is_empty() or bool(_tts_line["started"]) or bool(_tts_line["failed"]):
		return
	_tts_line["failed"] = true
	_hiss_off()
	duck(false)
	_tts_fails += 1
	if _tts_fails >= 2:
		_tts_broken = true
	var ch: Array = _tts_line["chatter"]
	_chatter(ch[0], int(ch[1]), bool(ch[2]))
