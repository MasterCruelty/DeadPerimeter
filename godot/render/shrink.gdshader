shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A picture at a quarter of its width, every pixel of it counted
// (WorldView's copies for the bloom): a soft tent over 8 x 8 pixels.

uniform sampler2D tex : filter_linear, repeat_disable;

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(tex, 0));
	vec3 c = vec3(0.0);
	c += texture(tex, UV + vec2(-1.0, -1.0) * px).rgb;
	c += texture(tex, UV + vec2(1.0, -1.0) * px).rgb;
	c += texture(tex, UV + vec2(-1.0, 1.0) * px).rgb;
	c += texture(tex, UV + vec2(1.0, 1.0) * px).rgb;
	vec3 o = vec3(0.0);
	o += texture(tex, UV + vec2(-3.0, -1.0) * px).rgb;
	o += texture(tex, UV + vec2(3.0, 1.0) * px).rgb;
	o += texture(tex, UV + vec2(1.0, -3.0) * px).rgb;
	o += texture(tex, UV + vec2(-1.0, 3.0) * px).rgb;
	COLOR = vec4(c * 0.165 + o * 0.085, 1.0);
}
