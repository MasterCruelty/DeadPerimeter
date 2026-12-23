extends SceneTree
## Draws a Canvas2D test card in a window and saves it:
##   xvfb-run -a godot --path godot -s res://tools/cine_canvas_check.gd -- out.png

var _f := 0
var _host: Control
var _ctx: Canvas2D


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_host = Control.new()
		_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(_host)
		SpriteCache.set_screen_scale(2.0)
		_ctx = Canvas2D.new(_host.get_canvas_item())
	if _f >= 2:
		var c := _ctx
		c.begin_frame()
		c.fill_style = Color("#203040")
		c.fill_rect(0, 0, 900, 530)
		var g := c.linear_gradient(0, 0, 0, 200)
		g.add_stop(0, Color("#ff0000")).add_stop(0.5, Color("#00ff00")).add_stop(1, Canvas2D.rgba(0, 0, 255, 0))
		c.fill_style = g
		c.fill_rect(20, 20, 200, 200)
		var r := c.radial_gradient(400, 120, 10, 400, 120, 100)
		r.add_stop(0, Canvas2D.rgba(255, 220, 150, 1)).add_stop(1, Canvas2D.rgba(255, 150, 80, 0))
		c.fill_style = r
		c.begin_path()
		c.arc(400, 120, 100, 0, TAU)
		c.fill()
		c.save()
		c.translate(650, 120)
		c.scale(1, 0.3)
		c.fill_style = r
		c.fill_rect(-150, -300, 300, 600)
		c.restore()
		c.fill_style = Color("#e0c040")
		c.begin_path()
		c.move_to(50, 300)
		c.bezier_to(100, 220, 200, 380, 250, 300)
		c.line_to(200, 420)
		c.quad_to(120, 360, 60, 420)
		c.close_path()
		c.fill()
		c.stroke_style = Color("#ffffff")
		c.line_width = 3
		c.stroke()
		c.stroke_style = Color("#88ff88")
		c.line_width = 1
		c.set_line_dash([14, 16])
		c.begin_path()
		c.move_to(300, 300)
		c.line_to(600, 330)
		c.stroke()
		c.set_line_dash([])
		c.font = "bold 18px monospace"
		c.fill_style = Color("#ffffff")
		c.text_align = "center"
		c.fill_text("FORT OMEGA ◉ ━━ +12 🥫 +3 💊 🎯 🔧 🚁", 450, 470)
		c.shadow_color = Color("#cc2222")
		c.shadow_blur = 18
		c.font = "bold 42px monospace"
		c.fill_text("HAS FALLEN", 450, 400)
		c.shadow_blur = 0
		c.global_composite_operation = "multiply"
		c.fill_style = Color("#ff8060")
		c.fill_rect(700, 300, 150, 100)
		c.global_composite_operation = "source-over"
		# self-intersecting
		c.fill_style = Color("#a040ff")
		c.begin_path()
		c.arc(760, 220, 20, 0, TAU)
		c.arc(830, 220, 20, 0, TAU)
		c.fill()
		c.end_frame()
	if _f == 6:
		var img := root.get_texture().get_image()
		img.save_png(OS.get_cmdline_user_args()[0])
		print("calls ", _ctx.calls)
		quit()
	return false
