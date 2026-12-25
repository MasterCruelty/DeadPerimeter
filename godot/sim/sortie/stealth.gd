class_name Stealth
## Moving quietly on a sortie (X): slower, and the sleeping dead only
## wake when the man in front walks into what they see. Behind them a
## blade kills at once and wakes nobody. A shot or a blast gives the
## squad away: everybody around wakes and it takes a while to hide again.
##
##   m.sneak        on or off
##   m._loudUntil   no hiding before this (sim ms)
##   m.quiet        the dead and the hostiles killed in their sleep

const SPEED := 0.6
## What a sleeper notices in front of it and behind; a step across the
## road counts double.
const SEES := 130.0
const HEARS := 30.0
## Hostile people see a sneaking squad from this share of their reach.
const PEOPLE := 0.5
const LOUD_MS := 4000.0
## Followers hold their fire until an awake enemy is this close.
const HOLD_FIRE := 170.0
const TURN_MS := 5200.0


static func on(m: Dictionary) -> bool:
	return m.get("sneak", false)


static func toggle(m: Dictionary, now: float) -> bool:
	if on(m):
		m["sneak"] = false
		return true
	if now < Sortie.f(m, "_loudUntil", -1.0):
		return false
	m["sneak"] = true
	return true


## A shot or a blast.
static func loud(m: Dictionary, now: float) -> void:
	if on(m):
		m["sneak"] = false
		var s: Dictionary = m["soldier"]
		m["effects"].append({type = "txt", x = s["x"], y = Depth.MGY - 96 + Depth.dep(s) + Depth.sy(s), v = I18n.t("THEY HEARD US"), col = "#ff9944", at = now, dur = 1300.0})
	m["_loudUntil"] = now + LOUD_MS
	Heat.shot(m)


## Where a sleeper looks: it turns round every few seconds.
static func looks(z: Dictionary, now: float) -> int:
	var id := int(z["id"])
	return 1 if (int(floor((now + id * 1370) / TURN_MS)) + id) % 2 == 0 else -1


## True when sleeper `z` notices the man in front.
static func seen(m: Dictionary, z: Dictionary, now: float) -> bool:
	var s: Dictionary = m["soldier"]
	if absf(Depth.sy(z) - Depth.sy(s)) >= 22:
		return false
	var dx := float(s["x"]) - float(z["x"])
	var reach := SEES if dx * looks(z, now) > 0 else HEARS
	return absf(dx) + 2.0 * Depth.d_gap(z, s) < reach


## The damage of a blade on somebody who has not noticed.
static func stab(m: Dictionary, tgt: Dictionary, dmg: float) -> float:
	if not on(m) or tgt.get("activated", false):
		return dmg
	return dmg * (3.0 if tgt.get("type", "") in ["tank", "brute"] or tgt.get("colonel", false) else 7.0)
