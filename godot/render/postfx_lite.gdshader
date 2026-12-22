shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Light of the world views, level medium: one blended rect, no copy of
// the screen (the costly part on weak GPUs). It darkens the picture to
// the night's level and vignette, and adds the light above that level
// as if it fell on the street's mean colour, plus the haze around it.
// The actors, which know their own colour and normals, take the lights
// directly (actor.gdshader, direct = 1, gain = 1 / what we darken).

uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform vec3 amb = vec3(0.58, 0.62, 0.78);
uniform float scatter_k = 0.26;
uniform float vignette = 0.38;
uniform float flash = 0.0;

void fragment() {
	vec3 l = texture(light_tex, UV).rgb;
	vec3 light = l * l * 4.0;
	vec2 d = (UV - 0.5) * vec2(1.0, 0.9);
	float vig = 1.0 - vignette * smoothstep(0.28, 0.80, length(d));
	vec3 extra = max(light - amb, vec3(0.0));
	float base = dot(amb, vec3(0.299, 0.587, 0.114)) * 1.16;
	float keep = min(base + dot(extra, vec3(0.16)), 1.0) * vig;
	vec3 add = extra * (0.055 + scatter_k * 0.12) + (amb - vec3(dot(amb, vec3(0.333)))) * 0.05 + vec3(0.0, 0.004, 0.010) + vec3(1.0, 0.85, 0.6) * flash;
	COLOR = vec4(add * vig, 1.0 - keep);
}
