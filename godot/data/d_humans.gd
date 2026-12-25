class_name DHumans
extends "res://data/tables/humans.gd"
## Hostile survivors (src/data/humans.js).


## The next gang wave from wave `n` on (n included).
static func next_human_wave(n: int) -> int:
	var w := maxi(n, HUMAN_WAVE_FIRST)
	while not is_human_wave_number(w):
		w += 1
	return w


static func is_human_wave_number(n: int) -> bool:
	return n >= HUMAN_WAVE_FIRST and (n - HUMAN_WAVE_FIRST) % HUMAN_WAVE_EVERY == 0
