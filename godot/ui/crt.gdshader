shader_type canvas_item;
// Title screen backdrop (the React menu's CSS): radial green-black
// gradient, CRT scanlines and an inset vignette.

uniform vec2 size = vec2(900.0, 530.0);   // logical size of the rect
uniform float px = 1.0;                    // screen pixels per scanline unit
uniform vec4 c0 : source_color = vec4(0.0549, 0.1020, 0.0471, 1.0); // #0e1a0c
uniform vec4 c1 : source_color = vec4(0.0196, 0.0314, 0.0196, 1.0); // #050805
uniform vec4 c2 : source_color = vec4(0.0078, 0.0118, 0.0078, 1.0); // #020302

void fragment() {
	vec2 p = UV * size;
	// radial-gradient(ellipse at 50% 35%): the ellipse reaches the farthest corner.
	vec2 c = vec2(0.5, 0.35) * size;
	vec2 r = max(c, size - c) * sqrt(2.0);
	float t = length((p - c) / r);
	vec3 col = t < 0.55 ? mix(c0.rgb, c1.rgb, t / 0.55) : mix(c1.rgb, c2.rgb, clamp((t - 0.55) / 0.45, 0.0, 1.0));
	// 1 dark line every 3 (screen-pixel aligned, so it never shimmers).
	float line = mod(floor(FRAGCOORD.y / px), 3.0) < 1.0 ? 0.22 : 0.0;
	col *= 1.0 - line;
	// inset 0 0 180px rgba(0,0,0,0.9)
	vec2 e = min(p, size - p);
	float v = (1.0 - smoothstep(0.0, 180.0, e.x)) + (1.0 - smoothstep(0.0, 180.0, e.y));
	col *= 1.0 - 0.9 * clamp(v * 0.6, 0.0, 1.0);
	COLOR = vec4(col, 1.0);
}
