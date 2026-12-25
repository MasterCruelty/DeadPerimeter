class_name DWaveMods
extends "res://data/tables/wave_mods.gd"
## Wave conditions and mini-bosses (src/data/waveMods.js).

const MIN_WAVE := {fog = 3, night = 3, rush = 5, heavy = 8, acid = 6}
const HUMAN_OK := ["fog", "night"]
const BOSS_NAMES := ["THE BUTCHER", "GOLIATH", "THE WARDEN", "MOTHER", "THE OX"]


static func roll_wave_mod(wave: int, is_human: bool, prev: Variant = null, max_waves: int = 30) -> Variant:
	if wave < 3 or wave >= max_waves:
		return null
	if Rng.rand() > 0.6:
		return null
	var pool := []
	for k: String in WAVE_MODS:
		if wave >= int(MIN_WAVE[k]) and k != prev and (not is_human or HUMAN_OK.has(k)):
			pool.append(k)
	return pool[Rng.pick(pool.size())] if pool.size() else null


static func is_boss_wave(wave: int, max_waves: int = 30) -> bool:
	return wave % 5 == 0 and wave != max_waves


static func boss_name(wave: int) -> String:
	return BOSS_NAMES[posmod(int(floor(wave / 5.0)) - 1, BOSS_NAMES.size())]


static func boss_hp(wave: int) -> int:
	return 400 + wave * 30
