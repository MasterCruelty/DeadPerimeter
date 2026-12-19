class_name DRewards
extends "res://data/tables/rewards.gd"
## Loot values (src/data/rewards.js).


static func wave_mul(wave: int) -> float:
	return minf(1.8, 1 + 0.03 * maxi(0, wave - 1))


static func depth_mul(x: float, W: float) -> float:
	return 0.8 + 0.5 * clampf(x / W, 0.0, 1.0)


static func dest_value_mul(infest: float, travel: int) -> float:
	return (0.75 + 0.6 * infest) * (1 + 0.06 * maxi(0, travel - 1))


static func pickup_value(type: String, wave: int = 1, x: float = 0.0, W: float = 1900.0, mul: float = 1.0) -> int:
	var q: Array = PICKUP_QTY.get(type, [1, 3])
	return maxi(1, roundi(Rng.rng(q[0], q[1]) * wave_mul(wave) * depth_mul(x, W) * mul))


static func box_value(type: String, wave: int = 1, mul: float = 1.0) -> int:
	var q: Array = BOX_QTY.get(type, [1, 3])
	return maxi(1, roundi(Rng.rng(q[0], q[1]) * wave_mul(wave) * mul))


static func bundle_value(b: Dictionary) -> float:
	var s := 0.0
	for k: String in b:
		s += float(PRICE.get(k, 0)) * float(b[k] if b[k] else 0)
	return s
