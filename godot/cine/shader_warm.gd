class_name ShaderWarm
## The first draw with a shader compiles it, and holds the picture
## meanwhile. This draws a few pixels with one shader at a time, out of
## sight, while a screen is idle: a cinematic then opens without the wait.

const SHADERS := ["res://render/actor.gdshader", "res://render/lightmap.gdshader", "res://render/premult.gdshader",
	"res://render/postfx.gdshader", "res://render/postfx_lite.gdshader", "res://render/postfx_view.gdshader", "res://cine/canvas2d.gdshader", ""]

static var _next: int = 0
static var _vp: SubViewport
static var _item: Item


class Item:
	extends Node2D

	## The kinds of draw the shaders are compiled for.
	func _draw() -> void:
		var tri := PackedVector2Array([Vector2(1, 1), Vector2(6, 1), Vector2(6, 6)])
		draw_rect(Rect2(0, 0, 4, 4), Color(0.2, 0.2, 0.2))
		draw_colored_polygon(tri, Color(0.2, 0.2, 0.2))
		draw_primitive(tri, PackedColorArray([Color.WHITE]), tri)
		draw_multiline(tri.slice(0, 2), Color.WHITE)


static func pending() -> bool:
	return _next < SHADERS.size()


## One shader; the frame drawn next pays for it.
static func step() -> void:
	var path: String = SHADERS[_next]
	_next += 1
	if _vp == null or not is_instance_valid(_vp):
		_vp = SubViewport.new()
		_vp.size = Vector2i(8, 8)
		_vp.disable_3d = true
		_item = Item.new()
		_vp.add_child(_item)
		(Engine.get_main_loop() as SceneTree).root.add_child(_vp)
	var m: ShaderMaterial = null
	if path != "":
		m = ShaderMaterial.new()
		m.shader = load(path)
	_item.material = m
	_item.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
