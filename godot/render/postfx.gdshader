shader_type canvas_item;
render_mode unshaded;
// Lighting and grading of the world views, level high: on a rect over
// the world, under the HUD. Bloom reads the screen's mip levels: wide,
// smooth, and three samples whatever the radius.
#include "res://render/postfx.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float threshold = 0.6;

void fragment() {
	vec3 light = light_at(UV);
	vec3 col = light_up(textureLod(screen_tex, SCREEN_UV, 0.0).rgb, light);
	vec3 b1 = textureLod(screen_tex, SCREEN_UV, 2.5).rgb;
	vec3 b2 = textureLod(screen_tex, SCREEN_UV, 4.2).rgb;
	float t = threshold * 0.62;
	b1 *= smoothstep(t, t + 0.4, max(max(b1.r, b1.g), b1.b));
	b2 *= smoothstep(t * 0.4, t * 0.4 + 0.4, max(max(b2.r, b2.g), b2.b));
	// Added like light on film: what is bright already gains little.
	col += (b1 * 0.55 + b2 * 0.8) * bloom * max(vec3(1.0) - col * 0.85, vec3(0.0));
	COLOR = vec4(grade(col, UV, FRAGCOORD.xy), 1.0);
}
