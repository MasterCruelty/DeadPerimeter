// Of postfx.gdshader (level high): light the picture with the light map, let lamps and flames keep their
// brightness, add the haze around the lights, grade.

const float RANGE = 4.0;

uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform vec3 amb = vec3(0.58, 0.62, 0.78);
uniform float bloom = 0.62;
uniform float threshold = 0.6;
uniform float scatter_k = 0.26;
uniform float vignette = 0.38;
uniform float grain = 0.035;
uniform float sat = 0.92;
uniform float flash = 0.0;
uniform float time = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 light_at(vec2 uv) {
	vec3 l = texture(light_tex, uv).rgb;
	return l * l * RANGE;
}

vec3 light_up(vec3 sc, vec3 light) {
	float mx = max(max(sc.r, sc.g), sc.b);
	vec3 l = mix(light, vec3(1.0), smoothstep(0.62, 0.92, mx));
	// Haze: the air glows where there is more light than the night's.
	vec3 extra = max(light - amb, vec3(0.0));
	return sc * l + extra * extra / (1.0 + 0.7 * extra) * scatter_k * 0.16 + extra * scatter_k * 0.055;
}

vec3 grade(vec3 col, vec2 uv, vec2 px) {
	col += vec3(1.0, 0.85, 0.6) * flash;
	// Filmic shoulder, then a cold toe and warm lights: shadows keep a
	// little blue light so shapes stay readable in them.
	col = col / (1.0 + col * 0.42) * 1.42;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, sat * 1.06);
	float toe = 1.0 - smoothstep(0.0, 0.3, luma);
	col += vec3(0.000, 0.008, 0.022) * toe;
	col += vec3(0.022, 0.008, -0.014) * smoothstep(0.4, 1.0, luma);
	vec2 d = (uv - 0.5) * vec2(1.0, 0.9);
	col *= 1.0 - vignette * smoothstep(0.28, 0.80, length(d));
	// Dither: hides the steps of dark gradients on an 8-bit screen.
	float n = hash(px + fract(time) * 61.7);
	col += (n - 0.5) * (1.6 / 255.0 + grain * (0.25 + 0.5 * luma));
	return clamp(col, 0.0, 1.0);
}

// What is bright spreads: b1 the picture blurred a little, b2 a lot.
vec3 add_bloom(vec3 col, vec3 b1, vec3 b2) {
	float t = threshold * 0.62;
	b1 *= smoothstep(t, t + 0.4, max(max(b1.r, b1.g), b1.b));
	b2 *= smoothstep(t * 0.4, t * 0.4 + 0.4, max(max(b2.r, b2.g), b2.b));
	// Added like light on film: what is bright already gains little.
	col += (b1 * 0.55 + b2 * 0.8) * bloom * max(vec3(1.0) - col * 0.85, vec3(0.0));
	return col;
}
