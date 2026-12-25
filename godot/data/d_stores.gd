class_name DStores
## How much the fort can keep. The store room is a fort upgrade; what does
## not fit is lost.

const BASE := {food = 180, ammo = 450, medicine = 110, materials = 160, sniperAmmo = 45, turretAmmo = 240, smoke = 5}
const MUL := [1.0, 1.5, 2.1, 3.0]


static func at(level: int, k: String) -> int:
	return int(BASE.get(k, 999)) if k == "smoke" else roundi(float(BASE.get(k, 999)) * float(MUL[clampi(level, 0, MUL.size() - 1)]))


static func cap(gs: Dictionary, k: String) -> int:
	return at(DDifficulty.fort_level(gs, "stores"), k)


## Puts `n` of `k` in the store, as far as it fits. A run saved with more
## than that keeps it, but gets nothing on top. Returns what went in.
static func add(gs: Dictionary, k: String, n: int) -> int:
	var r: Dictionary = gs["resources"]
	var have := int(r.get(k, 0))
	var now := maxi(have, mini(cap(gs, k), have + n)) if n > 0 else maxi(0, have + n)
	r[k] = now
	return now - have
