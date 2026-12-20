shader_type canvas_item;
render_mode blend_premul_alpha;
// Baked Canvas2D layers: their texture holds premultiplied colour (it
// was drawn over a transparent background); the draw alpha fades all
// four channels.

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(t.rgb * vcol.rgb * vcol.a, t.a * vcol.a);
}
