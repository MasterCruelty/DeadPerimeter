shader_type canvas_item;
render_mode blend_mul;
// Canvas2D fills: a texture one pixel high is a gradient strip, looked
// up per pixel from UV (linear: x when y is the 1000 marker, radial: the
// distance from the centre in radii). Any other texture (font atlas,
// sprite frame) draws as usual.

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	if (textureSize(TEXTURE, 0).y == 1) {
		float t = UV.y > 900.0 ? UV.x : length(UV);
		COLOR = texture(TEXTURE, vec2(clamp(t, 0.0, 1.0) * (126.0 / 128.0) + 1.0 / 128.0, 0.5)) * vcol;
	}
}
