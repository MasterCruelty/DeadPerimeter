class_name SquadView
extends Control
## The squad standing at ease on a strip of ground, drawn with the actor
## painters through the sprite cache (the stage-2 placeholder shows it).
## One soldier fires a burst now and then, so the aim, recoil and the
## cached arm frames are exercised.

var soldiers: Array = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(420, 96)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var now := float(Time.get_ticks_msec())
	var gy := size.y - 14.0
	# ground strip
	draw_rect(Rect2(0, gy, size.x, size.y - gy), Color("#1d1b11"))
	draw_line(Vector2(0, gy), Vector2(size.x, gy), Color("#2a271a"), 1.0)
	var n := soldiers.size()
	for i in n:
		var s: Dictionary = (soldiers[i] as Dictionary).duplicate()
		if s.get("state") == "dead":
			continue
		s["walkPhase"] = i * 1.7
		if i == 1:
			# a short burst every 3 s
			var t := fmod(now, 3000.0)
			if t < 600.0:
				s["state"] = "shoot"
				s["shootAt"] = now - fmod(t, 120.0)
			else:
				s["shootAt"] = now - (t - 600.0) - 200.0
		var x := size.x * (i + 0.5) / n
		var feet := Transform2D(0.0, Vector2(x, gy + 1.0))
		People.draw_layers(self, [People.shadow_layer(15.0)], feet)
		var r := People.soldier_layers(s, now)
		People.draw_layers(self, r["layers"], feet)
