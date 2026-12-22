shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Layers whose colours carry their alpha (Scenery): alpha 0 adds light,
// alpha 1 covers.

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * vcol;
}
