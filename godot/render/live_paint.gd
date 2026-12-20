class_name LivePaint
## Live (per frame) counterparts of the actor painter's primitives
## (render/paint.gd), drawn straight into a CanvasItem with the siege
## view's material (render/actor.gdshader). The React build drew the
## arms of every soldier live, locked to a gun that recoils and tilts;
## this keeps that without rasterising vectors each frame: the shading
## is done per pixel by the shader, the outline is an anti-aliased
## polyline. Coordinates are in the CanvasItem's current transform
## (actor space after draw_set_transform_matrix).

const OUTLINE := Color(8.0 / 255.0, 8.0 / 255.0, 6.0 / 255.0, 0.92)
const ARC_STEPS := 7
const BLOB_STEPS := 18

static var material: ShaderMaterial


## The siege view's material (shared).
static func shader_material() -> ShaderMaterial:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = load("res://render/actor.gdshader")
	return material


static func _arc(out: PackedVector2Array, c: Vector2, r: float, a0: float, a1: float) -> void:
	for i in ARC_STEPS + 1:
		var a := lerpf(a0, a1, float(i) / ARC_STEPS)
		out.append(c + Vector2(cos(a), sin(a)) * r)


## Tapered limb from (x1,y1,r1) to (x2,y2,r2) with rounded ends.
static func limb(ci: CanvasItem, x1: float, y1: float, r1: float, x2: float, y2: float, r2: float, col: Color, outline: bool = true) -> void:
	var d := Vector2(x2 - x1, y2 - y1)
	var l := maxf(d.length(), 0.001)
	var u := d / l
	var a := atan2(u.y, u.x)
	var pts := PackedVector2Array()
	_arc(pts, Vector2(x2, y2), r2, a - PI / 2.0, a + PI / 2.0)
	_arc(pts, Vector2(x1, y1), r1, a + PI / 2.0, a + PI * 1.5)
	var p := Vector2(-u.y, u.x)
	if p.y > 0.0:
		p = -p
	var c := Vector2(x1 + x2, y1 + y2) / 2.0
	var w := maxf(r1, r2)
	var uvs := PackedVector2Array()
	uvs.resize(pts.size())
	for i in pts.size():
		uvs[i] = Vector2(((pts[i] - c).dot(p) / w + 1.0) / 2.0, 12.0)
	ci.draw_polygon(pts, PackedColorArray([col]), uvs)
	if outline:
		var ring := pts.duplicate()
		ring.append(pts[0])
		ci.draw_polyline(ring, OUTLINE, 1.6, true)


static func _ellipse_pts(cx: float, cy: float, rx: float, ry: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cr := cos(rot)
	var sr := sin(rot)
	for i in BLOB_STEPS:
		var t := TAU * i / BLOB_STEPS
		var x := cos(t) * rx
		var y := sin(t) * ry
		pts.append(Vector2(cx + x * cr - y * sr, cy + x * sr + y * cr))
	return pts


## Rounded body (hand, head...): radial light from above-front.
static func blob(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, rot: float, col: Color, outline: bool = true) -> void:
	var pts := _ellipse_pts(cx, cy, rx, ry, rot)
	var r := maxf(rx, ry)
	var uvs := PackedVector2Array()
	uvs.resize(pts.size())
	for i in pts.size():
		uvs[i] = Vector2((pts[i].x - cx) / r, (pts[i].y - cy) / r - 20.0)
	ci.draw_polygon(pts, PackedColorArray([col]), uvs)
	if outline:
		var ring := pts.duplicate()
		ring.append(pts[0])
		ci.draw_polyline(ring, OUTLINE, 1.6, true)


## A flat ellipse (sandbags, shadows, glows that need no gradient).
static func ellipse(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, rot: float, col: Color) -> void:
	ci.draw_colored_polygon(_ellipse_pts(cx, cy, rx, ry, rot), col)


## An arm (paintArm without the claw), live.
static func arm(ci: CanvasItem, G: Humanoid.Rig, a: Humanoid.Arm, look: Dictionary, back: bool) -> void:
	var sleeve_base: Color = look.get("sleeve", look["shirt"])
	var sleeve := Paint.shade(sleeve_base, -0.16) if back else sleeve_base
	var skin0: Color = look["skin"]
	var skin := Paint.shade(skin0, -0.2) if back else skin0
	var s := G.shoulder
	var sleeves: String = look.get("sleeves", "long")
	var k: float = look.get("limbK", 1.0)
	limb(ci, s.x, s.y, 2.9 * k, a.elbow.x, a.elbow.y, 2.5 * k, sleeve if sleeves != "none" else skin)
	if look.get("armband") != null and sleeves != "none":
		var a0 := s.lerp(a.elbow, 0.32)
		var a1 := s.lerp(a.elbow, 0.5)
		var band: Color = look["armband"]
		limb(ci, a0.x, a0.y, 3.05 * k, a1.x, a1.y, 2.85 * k, Paint.shade(band, -0.2) if back else band)
	limb(ci, a.elbow.x, a.elbow.y, 2.4 * k, a.hand.x, a.hand.y, 2.0 * k, sleeve if sleeves == "long" else skin)
	var hand := skin
	if look.get("gloves") != null:
		var gl: Color = look["gloves"]
		hand = Paint.shade(gl, -0.2) if back else gl
	blob(ci, a.hand.x, a.hand.y, 2.2, 2.0, 0.0, hand)


## A cached frame drawn at the current transform, with the red hurt
## flash on top (blit() of paint.js): hurt 0..1.
static func blit(ci: CanvasItem, f: SpriteCache.Frame, xf: Transform2D, hurt: float = 0.0, modulate: Color = Color.WHITE) -> void:
	ci.draw_set_transform_matrix(xf)
	var r := f.rect()
	ci.draw_texture_rect(f.tex, r, false, modulate)
	if hurt > 0.0:
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var uvs := PackedVector2Array([Vector2(0, 4), Vector2(1, 4), Vector2(1, 5), Vector2(0, 5)])
		ci.draw_polygon(pts, PackedColorArray([Color(1, 1, 1, minf(1.0, hurt) * 0.45 * modulate.a)]), uvs, f.tex)
