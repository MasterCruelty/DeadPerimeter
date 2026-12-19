class_name Rng
## The game's random numbers (Math.random / rng() / uid() of the React
## code), from one seedable generator so a siege can be replayed in
## tests: Rng.seed(42) then the same inputs give the same wave.

static var _r: RandomNumberGenerator = RandomNumberGenerator.new()
static var _id: int = 200


## Seeds the generator; with ids too, uid() restarts at 200 (replays).
static func seed(s: int, ids: bool = false) -> void:
	_r.seed = s
	_r.state = s
	if ids:
		_id = 200


## Math.random(): [0, 1).
static func rand() -> float:
	var v := _r.randf()
	return v if v < 1.0 else 0.0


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
