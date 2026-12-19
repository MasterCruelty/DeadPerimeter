class_name DHumans
extends "res://data/tables/humans.gd"
## Hostile survivors (src/data/humans.js).


static func is_human_wave_number(n: int) -> bool:
	return n >= HUMAN_WAVE_FIRST and (n - HUMAN_WAVE_FIRST) % HUMAN_WAVE_EVERY == 0
