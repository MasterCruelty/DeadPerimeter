shader_type canvas_item;
render_mode unshaded;
// Lighting and grading of the world views, level high, on a rect over a
// picture that is part of the screen (the title, the cinematics). Bloom
// reads the screen's mip levels: wide, smooth, and three samples whatever
// the radius. The siege and the sorties use postfx_view.gdshader.
#include "res://render/postfx.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec3 light = light_at(UV);
	vec3 col = light_up(textureLod(screen_tex, SCREEN_UV, 0.0).rgb, light);
	col = add_bloom(col, textureLod(screen_tex, SCREEN_UV, 2.5).rgb, textureLod(screen_tex, SCREEN_UV, 4.2).rgb);
	COLOR = vec4(grade(col, UV, FRAGCOORD.xy), 1.0);
}
