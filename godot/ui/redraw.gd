class_name Redraw
extends RefCounted
## When a world screen has to draw its picture again. While its clock
## runs, once per step and no more: a 144 Hz screen shows the same step
## more than once. Held (pause, screenshots), when something it shows
## changed, and a few frames after that for the pictures that come
## through a little later (the sky, baked scenery).

const SETTLE := 12
## A radio line keeps typing over a pause; this often is enough.
const TYPING := 0.05

var _seen: Array = []
var _left: int = SETTLE
var _wait: float = 0.0


## Something was pressed or pointed at: show it, held or not.
func nudge() -> void:
	_left = SETTLE


## `stepped`: the clock moved. `running`: it will move by itself.
## `shown`: what else the picture depends on. `radio`: the line on the net.
func due(stepped: bool, running: bool, shown: Array, radio: Variant, delta: float) -> bool:
	if shown != _seen:
		_seen = shown
		_left = SETTLE
	if stepped:
		_left = SETTLE
		return true
	if running:
		return false
	_wait += delta
	if _wait >= TYPING and not Hud.radio_line(radio).is_empty():
		_left = maxi(_left, 2)
		_wait = 0.0
	if _left <= 0:
		return false
	_left -= 1
	return true
