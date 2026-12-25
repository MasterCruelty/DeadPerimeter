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


## An arm, live: the look's upper arm and forearm (cached in bone space)
## placed on the joints. Pass `xf`, the actor's transform, so the light
## pass knows how the arm lies; without it the arm is drawn under the
## item's current transform (looks the same, lit as if level).
## hand: see Humanoid.paint_hand; "none" when the hand is drawn apart, on
## what it holds.
static func arm(ci: CanvasItem, G: Humanoid.Rig, a: Humanoid.Arm, look: Dictionary, back: bool, xf: Variant = null, hand: String = "fist") -> void:
	var s := a.from(G)
	_bone(ci, People.upper_frame(look, back), s, a.elbow - s, xf)
	_bone(ci, People.fore_frame(look, back, hand), a.elbow, a.hand - a.elbow, xf)
	if xf is Transform2D:
		ci.draw_set_transform_matrix(xf)


static func _bone(ci: CanvasItem, f: SpriteCache.Frame, at: Vector2, bone: Vector2, xf: Variant) -> void:
	var m := Transform2D(bone.angle(), at)
	if xf is Transform2D:
		blit(ci, f, (xf as Transform2D) * m)
		return
	var r := f.rect()
	var pts := PackedVector2Array([m * r.position, m * Vector2(r.end.x, r.position.y), m * r.end, m * Vector2(r.position.x, r.end.y)])
	var u := 2.0 if f.lit else 0.0
	ci.draw_polygon(pts, PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2(u, 0), Vector2(u + 1.0, 0), Vector2(u + 1.0, 1), Vector2(u, 1)]), f.tex)


## A cached frame drawn at the current transform, with the red hurt
## flash on top (blit() of paint.js): hurt 0..1.
static func blit(ci: CanvasItem, f: SpriteCache.Frame, xf: Transform2D, hurt: float = 0.0, modulate: Color = Color.WHITE) -> void:
	ci.draw_set_transform_matrix(xf)
	var r := f.rect()
	if f.lit:
		# u + 2 tells the shader to light it (actor.gdshader).
		var ts := f.tex.get_size()
		ci.draw_texture_rect_region(f.tex, r, Rect2(ts.x * 2.0, 0.0, ts.x, ts.y), modulate, false, false)
	else:
		ci.draw_texture_rect(f.tex, r, false, modulate)
	if hurt > 0.0:
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var uvs := PackedVector2Array([Vector2(0, 4), Vector2(1, 4), Vector2(1, 5), Vector2(0, 5)])
		ci.draw_polygon(pts, PackedColorArray([Color(1, 1, 1, minf(1.0, hurt) * 0.32 * modulate.a)]), uvs, f.tex)


## A body sunk into the ground by `sunk` (0..1): lowered, and cut off at
## its feet line.
static func blit_above(ci: CanvasItem, f: SpriteCache.Frame, xf: Transform2D, sunk: float) -> void:
	var s := clampf(sunk, 0.0, 1.0) * 66.0
	var h := f.oy - s
	if h <= 1.0:
		return
	ci.draw_set_transform_matrix(xf)
	var ts := f.tex.get_size()
	ci.draw_texture_rect_region(f.tex, Rect2(-f.ox, -h, f.w, h), Rect2(ts.x * 2.0 if f.lit else 0.0, 0.0, ts.x, ts.y * h / f.h), Color.WHITE, false, false)
