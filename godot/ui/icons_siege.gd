class_name IconsSiege
## Icons for the emoji and symbols of the siege HUD, its effects and
## the pause screen (gun, target, turret belt, wrench, pills, crate,
## survivor, radio, knife, magnifier, star, pause), painted in a 16 x 16
## box like the painters of ui/icons.gd, which looks them up here.

const EMOJI := {
	"🔫": "gun", "🎯": "target", "🟠": "belt", "🔧": "wrench", "💊": "pills", "📦": "crate",
	"🧍": "person", "📻": "radio", "🔪": "knife", "🔍": "zoom", "⭐": "star", "⏸": "pause", "🪵": "log", "🛠": "tools", "🌫": "fog", "🌑": "moon", "🏃": "runner", "🛡": "shield",
}


static func painter(id: String) -> Callable:
	match id:
		"gun": return _gun
		"target": return _target
		"belt": return _belt
		"wrench": return _wrench
		"pills": return _pills
		"crate": return _crate
		"person": return _person
		"radio": return _radio
		"knife": return _knife
		"zoom": return _zoom
		"star": return _star
		"pause": return _pause
		"log": return _log
		"fog": return _fog
		"moon": return _moon
		"runner": return _runner
		"shield": return _shield
		"tools": return _tools
	return IconsSortie.painter(id)


static func _gun(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.linear_gradient(0, 4, 0, 9).add_stop(0, Color("#9aa2aa")).add_stop(1, Color("#4a5058"))
	T.begin_path()
	T.move_to(1.5, 4.5)
	T.line_to(14.5, 4.5)
	T.line_to(14.5, 8.0)
	T.line_to(7.5, 8.0)
	T.line_to(6.6, 9.2)
	T.line_to(1.5, 9.2)
	T.close_path()
	T.fill()
	T.fill_style = T.linear_gradient(0, 8, 0, 14).add_stop(0, Color("#6a4a2e")).add_stop(1, Color("#3a2614"))
	T.begin_path()
	T.move_to(2.0, 8.6)
	T.line_to(6.2, 8.6)
	T.line_to(5.2, 14.5)
	T.line_to(1.4, 14.5)
	T.close_path()
	T.fill()
	T.stroke_style = Color("#2a2e34")
	T.line_width = 0.9
	T.begin_path()
	T.arc(8.2, 9.6, 1.6, 0, PI)
	T.stroke()
	T.fill_style = Color("#c8d0d8")
	T.fill_rect(2.5, 5.2, 11.0, 0.8)


static func _target(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	for r: Array in [[7.2, "#e8e4dc"], [5.6, "#d83a2a"], [4.0, "#e8e4dc"], [2.4, "#d83a2a"]]:
		T.fill_style = Color(r[1])
		T.begin_path()
		T.arc(8, 8, r[0], 0, TAU)
		T.fill()
	T.stroke_style = Color("#2a2a2a")
	T.line_width = 1.2
	T.begin_path()
	T.move_to(14.5, 1.5)
	T.line_to(8.4, 7.6)
	T.stroke()


static func _belt(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.radial_gradient(6.5, 6.0, 1.0, 8, 8, 7.5).add_stop(0, Color("#ffb060")).add_stop(1, Color("#d86010"))
	T.begin_path()
	T.arc(8, 8, 7, 0, TAU)
	T.fill()


static func _wrench(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.linear_gradient(0, 0, 16, 16).add_stop(0, Color("#d8dde2")).add_stop(1, Color("#7a8088"))
	T.save()
	T.translate(8, 8)
	T.rotate(-PI / 4)
	T.fill_rect(-1.4, -1.0, 2.8, 8.0)
	T.begin_path()
	T.arc(0, -3.6, 3.4, 0, TAU)
	T.fill()
	T.fill_style = Color(0, 0, 0, 0)
	T.restore()
	T.fill_style = Color("#1a1e22")
	T.save()
	T.translate(8, 8)
	T.rotate(-PI / 4)
	T.fill_rect(-1.1, -7.2, 2.2, 3.4)
	T.restore()


static func _pills(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.save()
	T.translate(8, 8)
	T.rotate(-0.7)
	T.fill_style = Color("#e04a3a")
	T.begin_path()
	T.arc(-3, 0, 3, PI / 2, PI * 1.5)
	T.line_to(0, -3)
	T.line_to(0, 3)
	T.close_path()
	T.fill()
	T.fill_style = Color("#f0ece4")
	T.begin_path()
	T.move_to(0, -3)
	T.arc(3, 0, 3, -PI / 2, PI / 2)
	T.line_to(0, 3)
	T.close_path()
	T.fill()
	T.restore()


static func _crate(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.linear_gradient(0, 3, 0, 14).add_stop(0, Color("#c8a060")).add_stop(1, Color("#8a6030"))
	T.fill_rect(2, 4, 12, 10)
	T.fill_style = Color("#e0c080")
	T.begin_path()
	T.move_to(2, 4)
	T.line_to(4.5, 1.5)
	T.line_to(16, 1.5)
	T.line_to(14, 4)
	T.close_path()
	T.fill()
	T.fill_style = Color(0, 0, 0, 0.3)
	T.fill_rect(7.3, 4, 1.4, 10)


static func _person(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = Color("#e0b296")
	T.begin_path()
	T.arc(8, 3.2, 2.4, 0, TAU)
	T.fill()
	T.fill_style = Color("#4a7a9a")
	T.fill_rect(5.6, 6, 4.8, 5.4)
	T.fill_style = Color("#2a3448")
	T.fill_rect(5.8, 11.2, 1.8, 4.3)
	T.fill_rect(8.4, 11.2, 1.8, 4.3)


static func _radio(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#9aa0a8")
	T.line_width = 1
	T.begin_path()
	T.move_to(4, 5)
	T.line_to(12.5, 1)
	T.stroke()
	T.fill_style = T.linear_gradient(0, 5, 0, 15).add_stop(0, Color("#7a6a50")).add_stop(1, Color("#4a3e2a"))
	T.fill_rect(1.5, 5, 13, 10)
	T.fill_style = Color("#2a2418")
	T.begin_path()
	T.arc(5.5, 10, 2.8, 0, TAU)
	T.fill()
	T.fill_style = Color("#c8e0a0")
	T.fill_rect(9.5, 7, 4, 2.4)
	T.fill_style = Color("#2a2418")
	T.fill_rect(10, 11, 1.2, 1.2)
	T.fill_rect(12, 11, 1.2, 1.2)


static func _knife(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.save()
	T.translate(8, 8)
	T.rotate(-PI / 4)
	T.fill_style = Color("#5a3418")
	T.fill_rect(-7, -1.4, 5, 2.8)
	T.fill_style = Color("#9a9aa2")
	T.fill_rect(-2, -2, 1, 4)
	T.fill_style = T.linear_gradient(0, -1.6, 0, 1.6).add_stop(0, Color("#f0f2f6")).add_stop(1, Color("#8a8c96"))
	T.begin_path()
	T.move_to(-1, -1.5)
	T.line_to(6, -0.6)
	T.line_to(7.5, 0.4)
	T.line_to(-1, 1.5)
	T.close_path()
	T.fill()
	T.restore()


static func _zoom(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#7a5a3a")
	T.line_width = 2.6
	T.line_cap = "round"
	T.begin_path()
	T.move_to(10.5, 10.5)
	T.line_to(14.5, 14.5)
	T.stroke()
	T.fill_style = Paint.rgba(150, 200, 230, 0.55)
	T.begin_path()
	T.arc(6.5, 6.5, 4.6, 0, TAU)
	T.fill()
	T.stroke_style = Color("#b8c0c8")
	T.line_width = 1.5
	T.stroke()


static func _star(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.begin_path()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		var r := 7.4 if i % 2 == 0 else 3.1
		if i == 0:
			T.move_to(8 + cos(a) * r, 8.6 + sin(a) * r)
		else:
			T.line_to(8 + cos(a) * r, 8.6 + sin(a) * r)
	T.close_path()
	T.fill_style = T.linear_gradient(0, 1, 0, 15).add_stop(0, Color("#ffe27a")).add_stop(1, Color("#e8a020"))
	T.fill()


static func _pause(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = C.acc
	T.fill_rect(3.5, 2.5, 3.2, 11)
	T.fill_rect(9.3, 2.5, 3.2, 11)


static func _log(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.linear_gradient(0, 5, 0, 12).add_stop(0, Color("#a07040")).add_stop(1, Color("#5a3a1c"))
	T.fill_rect(2, 5, 11, 7)
	T.fill_style = Color("#d8b080")
	T.begin_path()
	T.ellipse(13, 8.5, 2.2, 3.5, 0, 0, TAU)
	T.fill()
	T.stroke_style = Color("#8a6030")
	T.line_width = 0.6
	T.begin_path()
	T.ellipse(13, 8.5, 1.1, 1.8, 0, 0, TAU)
	T.stroke()


static func _tools(T: VecCanvas, w: float, h: float) -> void:
	_wrench(T, w, h)
	T.save()
	T.translate(8, 8)
	T.rotate(PI / 4)
	T.fill_style = Color("#6a4a2a")
	T.fill_rect(-1.1, -1, 2.2, 7.5)
	T.fill_style = Color("#a8b0b8")
	T.fill_rect(-3.5, -6.5, 7, 3)
	T.restore()


static func _fog(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.stroke_style = Color("#c8d0d4")
	T.line_width = 1.6
	T.line_cap = "round"
	for row: Array in [[3.5, 2.0, 13.0], [7.5, 4.0, 14.5], [11.5, 1.5, 12.0]]:
		T.begin_path()
		T.move_to(row[1], row[0])
		T.line_to(row[2], row[0])
		T.stroke()


static func _moon(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.radial_gradient(6.5, 6.0, 1.0, 8, 8, 7).add_stop(0, Color("#4a5068")).add_stop(1, Color("#1a1e2c"))
	T.begin_path()
	T.arc(8, 8, 6.8, 0, TAU)
	T.fill()
	T.stroke_style = Color("#8098d0")
	T.line_width = 0.8
	T.stroke()


static func _runner(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = Color("#e8a848")
	T.begin_path()
	T.arc(10, 2.8, 2, 0, TAU)
	T.fill()
	T.stroke_style = Color("#e8a848")
	T.line_width = 2
	T.line_cap = "round"
	for seg: Array in [[9, 5, 7, 10], [7, 10, 10, 14.5], [7, 10, 3, 13], [8.6, 6, 12.5, 8], [8.6, 6, 4.5, 7]]:
		T.begin_path()
		T.move_to(seg[0], seg[1])
		T.line_to(seg[2], seg[3])
		T.stroke()


static func _shield(T: VecCanvas, w: float, h: float) -> void:
	T.scale(w / 16.0, h / 16.0)
	T.fill_style = T.linear_gradient(0, 1, 0, 15).add_stop(0, Color("#9aa4b0")).add_stop(1, Color("#4a5260"))
	T.begin_path()
	T.move_to(8, 1)
	T.line_to(14, 3)
	T.quad_to(14, 11, 8, 15)
	T.quad_to(2, 11, 2, 3)
	T.close_path()
	T.fill()
	T.stroke_style = Color("#e06a48")
	T.line_width = 1
	T.stroke()
