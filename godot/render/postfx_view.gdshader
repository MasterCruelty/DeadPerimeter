shader_type canvas_item;
render_mode unshaded, blend_disabled;
// postfx.gdshader for a world drawn into a viewport of its own
// (WorldView): the picture and its two small copies are plain textures.
#include "res://render/postfx.gdshaderinc"

uniform sampler2D view_tex : filter_linear, repeat_disable;
uniform sampler2D near_tex : filter_linear, repeat_disable;
uniform sampler2D far_tex : filter_linear, repeat_disable;

void fragment() {
	vec3 light = light_at(UV);
	vec3 col = light_up(texture(view_tex, UV).rgb, light);
	col = add_bloom(col, texture(near_tex, UV).rgb, texture(far_tex, UV).rgb);
	COLOR = vec4(grade(col, UV, FRAGCOORD.xy), 1.0);
}
