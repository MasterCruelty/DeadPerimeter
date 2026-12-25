class_name WorldView
extends Control
## Where a siege or a sortie draws its world: the layers go into
## `layers`, the light pass (`post`) lies over them, the HUD is added
## after this node.
##
## On high the layers draw into a viewport of their own, which the light
## pass reads; its bloom reads two small copies, a quarter and a
## sixteenth as wide. Reading the screen instead (postfx.gdshader, used
## where the picture is not ours alone) costs a copy of every pixel and a
## chain of blurs down from full size. On medium and low nothing reads
## the picture and the layers draw straight to the screen.
##
## Call refresh() whenever the world is drawn again, before
## Lighting.apply: the viewports render then and only then.

const SIZE := Vector2(World.CW, World.CH)
## Densest the world is drawn, in pixels per unit (a 4K window has 4):
## the painted scenery holds 2 at most, the figures' outlines are smooth.
const MAX_K := 3.0

var layers: Control
var post: ColorRect
var _far: SubViewport    # 1/16
var _near: SubViewport   # 1/4
var _port: SubViewport


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	layers = Control.new()
	layers.name = "Layers"
	layers.size = SIZE
	layers.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layers)
	post = ColorRect.new()
	post.name = "Post"
	post.size = SIZE
	post.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://render/postfx.gdshader")
	post.material = mat
	add_child(post)


## The light pass's material, or null when it is off.
func material_on() -> ShaderMaterial:
	return post.material as ShaderMaterial if post.visible else null


func refresh() -> void:
	if not is_inside_tree():
		return
	var own := post.visible and Gfx.level == Gfx.HIGH
	if own != (layers.get_parent() == _port and _port != null):
		_move(own)
	if not own:
		return
	var k := (get_tree().root.get_final_transform() * get_global_transform()).get_scale()
	var px := Vector2i((SIZE * k.min(Vector2(MAX_K, MAX_K))).round()).max(Vector2i(16, 16))
	if _port.size != px:
		_port.size = px
		_port.oversampling_override = float(px.x) / SIZE.x
		_near.size = Vector2i((Vector2(px) / 4.0).ceil())
		_far.size = Vector2i((Vector2(px) / 16.0).ceil())
		for vp: SubViewport in [_near, _far]:
			(vp.get_node("Copy") as Control).size = vp.size
	for vp: SubViewport in [_port, _near, _far]:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _move(own: bool) -> void:
	if own and _port == null:
		_build()
	if own:
		add_child(_far)
		layers.reparent(_port, false)
	else:
		layers.reparent(self, false)
		move_child(layers, 0)
		remove_child(_far)
	(post.material as ShaderMaterial).set_meta("own", own)


## One inside the other: a viewport renders before the one it is in.
func _build() -> void:
	_far = _viewport("Far")
	_near = _viewport("Near")
	_port = _viewport("World")
	_port.size_2d_override = Vector2i(SIZE)
	_port.size_2d_override_stretch = true
	_far.add_child(_near)
	_near.add_child(_port)
	_near.add_child(_copy(_port))
	_far.add_child(_copy(_near))
	var mat := post.material as ShaderMaterial
	mat.set_shader_parameter("view_tex", _port.get_texture())
	mat.set_shader_parameter("near_tex", _near.get_texture())
	mat.set_shader_parameter("far_tex", _far.get_texture())


static func _viewport(id: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = id
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return vp


static func _copy(of: SubViewport) -> ColorRect:
	var r := ColorRect.new()
	r.name = "Copy"
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://render/shrink.gdshader")
	mat.set_shader_parameter("tex", of.get_texture())
	r.material = mat
	return r


func _notification(what: int) -> void:
	# Out of the tree on medium and low: nobody else would free it.
	if what == NOTIFICATION_PREDELETE and _far != null and is_instance_valid(_far) and _far.get_parent() == null:
		_far.free()


# ── Order ──────────────────────────────────────────────────────────

static var _early: Node


## A place for viewports whose pictures the world shows (baked scenery,
## the sky, the light map): they render before it, in the same frame.
## Deeper viewports render first, and the world's is three deep.
static func early() -> Node:
	if _early == null or not is_instance_valid(_early):
		var at: Node = (Engine.get_main_loop() as SceneTree).root
		for i in 4:
			var vp := _viewport("Early%d" % i)
			vp.size = Vector2i(2, 2)
			at.add_child(vp)
			at = vp
		_early = at
	return _early
