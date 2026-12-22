shader_type canvas_item;
render_mode unshaded;
// Lighting and grading of the world views, level medium: the light map,
// the haze around the lights and the grade, without bloom.
#include "res://render/postfx.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;

void fragment() {
	vec3 col = light_up(textureLod(screen_tex, SCREEN_UV, 0.0).rgb, light_at(UV));
	COLOR = vec4(grade(col, UV, FRAGCOORD.xy), 1.0);
}
