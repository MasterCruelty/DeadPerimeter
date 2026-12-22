shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Light added while baking (Scenery.Pen): it leaves the layer's alpha
// alone, so over an empty part of a layer it stays light and does not
// turn into a dark patch.

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * vcol;
	COLOR = vec4(c.rgb * c.a, 0.0);
}
