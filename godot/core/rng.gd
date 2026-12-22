class_name Rng
## The game's random numbers (Math.random / rng() / uid() of the React
## code), from one seedable generator so a siege can be replayed in
## tests: Rng.seed(42) then the same inputs give the same wave.

static var _r: RandomNumberGenerator = RandomNumberGenerator.new()
static var _id: int = 200
## Replay mode: rand() draws from mulberry32 instead (seed_mulberry).
static var _mb: Mulberry = null


## Seeds the generator; with ids too, uid() restarts at 200 (replays).
static func seed(s: int, ids: bool = false) -> void:
	_mb = null
	_r.seed = s
	_r.state = s
	if ids:
		_id = 200


## Replay mode for comparisons with the React build: rand() becomes
## mulberry32(s), the generator the React reference scripts put in place
## of Math.random (tools/compare/sortie-ref.mjs), and ids restart at 200
## as on a page load, so the same calls give the same numbers in both.
## seed() leaves it.
static func seed_mulberry(s: int) -> void:
	_mb = Mulberry.new(s)
	_id = 200


## Numbers drawn since seed_mulberry (to find where two replays part).
static func draws() -> int:
	return _mb.n if _mb != null else 0


## mulberry32 of the React code (cityMission.js, rooms.js): the seeded
## stream that lays out a city location and its rooms.
class Mulberry:
	extends RefCounted
	var a: int
	var n: int = 0

	func _init(s: int) -> void:
		a = s & 0xFFFFFFFF

	func next() -> float:
		n += 1
		a = (a + 0x6D2B79F5) & 0xFFFFFFFF
		var t := Rng.imul(a ^ (a >> 15), 1 | a)
		t = ((t + Rng.imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0


## Math.imul on unsigned 32-bit values (result unsigned).
static func imul(a: int, b: int) -> int:
	a &= 0xFFFFFFFF
	b &= 0xFFFFFFFF
	return ((a & 0xFFFF) * b + ((((a >> 16) * b) & 0xFFFF) << 16)) & 0xFFFFFFFF


## Math.random(): [0, 1).
static func rand() -> float:
	if _mb != null:
		return _mb.next()
	var v := _r.randf()
	return v if v < 1.0 else 0.0


## Runs `f` without touching the game's stream: counting what a wave will
## hold (a preview on screen) must not change what comes next.
static func aside(f: Callable) -> Variant:
	var keep := _r
	var keep_mb := _mb
	_r = RandomNumberGenerator.new()
	_r.seed = 1
	_mb = null
	var out: Variant = f.call()
	_r = keep
	_mb = keep_mb
	return out


## rng(a, b) of constants.js: integer in [a, b].
static func rng(a: int, b: int) -> int:
	return int(floor(rand() * (b - a + 1))) + a


## Index into an array of n items.
static func pick(n: int) -> int:
	return int(floor(rand() * n))


## uid() of constants.js: ids for actors, bullets, barricades.
static func uid() -> int:
	_id += 1
	return _id


## After loading a save, new ids start past every id it holds (the React
## counter restarts at 200 on each page load and could reuse one).
static func bump_uid(past: int) -> void:
	_id = maxi(_id, past)


## Fisher-Yates in place, as the React code shuffles.
static func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := pick(i + 1)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t
