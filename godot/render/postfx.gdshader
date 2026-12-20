shader_type canvas_item;
// HD lighting and grading of the siege (port of src/render/postfx.js):
// a 2D light map (ambient + point lights + cones), bright pixels kept as
// emissive, in-air scatter, bloom, a filmic grade with saturation,
// vignette and film grain. Drawn on a rect over the world, under the
// HUD, so the HUD is never darkened. Lights come in canvas units of the
// 900 x 530 view (render/lighting.gd). The sprites carry no normal map
// here: surfaces read as facing the camera, as the React flat pass.

const int MAX_LIGHTS = 48;
const int MAX_CONES = 6;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 res = vec2(900.0, 530.0);
uniform float ambient = 0.78;
uniform vec3 tint = vec3(0.74, 0.8, 1.0);
uniform vec4 lights[MAX_LIGHTS];
uniform vec3 light_cols[MAX_LIGHTS];
uniform int n_lights = 0;
uniform vec4 cones[MAX_CONES];
uniform vec3 cone_cols[MAX_CONES];
uniform vec2 cone_ri[MAX_CONES];
uniform int n_cones = 0;
uniform float bloom = 0.62;
uniform float threshold = 0.6;
uniform float scatter_k = 0.26;
uniform float vignette = 0.38;
uniform float grain = 0.035;
uniform float sat = 0.92;
uniform float flash = 0.0;
uniform float time = 0.0;
uniform float bloom_radius = 0.022;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

vec3 bright(vec2 uv) {
	vec3 c = texture(screen_tex, uv).rgb;
	float l = max(max(c.r, c.g), c.b);
	return c * smoothstep(threshold, threshold + 0.25, l);
}

void fragment() {
	vec2 suv = SCREEN_UV;
	vec2 p = UV * res;
	vec2 d = UV - 0.5;
	float ca = dot(d, d) * 0.006;
	vec3 sc;
	sc.r = texture(screen_tex, suv + d * ca * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0)).r;
	sc.g = texture(screen_tex, suv).g;
	sc.b = texture(screen_tex, suv - d * ca * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0)).b;
	vec3 light = tint * ambient;
	vec3 scat = vec3(0.0);
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= n_lights) break;
		vec4 L = lights[i];
		float a = clamp(1.0 - length(p - L.xy) / L.z, 0.0, 1.0);
		a = a * a;
		if (a <= 0.0) continue;
		float nd = normalize(vec3(L.xy - p, 55.0)).z;
		light += light_cols[i] * a * L.w * (0.4 + 0.95 * nd);
		scat += light_cols[i] * a * a * L.w;
	}
	for (int i = 0; i < MAX_CONES; i++) {
		if (i >= n_cones) break;
		vec4 K = cones[i];
		vec2 v = p - K.xy;
		float ang = abs(atan(v.y, v.x) - K.z);
		ang = min(ang, 6.2831853 - ang);
		float edge = 1.0 - smoothstep(K.w * 0.55, K.w, ang);
		float fall = clamp(1.0 - length(v) / cone_ri[i].x, 0.0, 1.0);
		float a = edge * fall * fall * cone_ri[i].y;
		float nd = normalize(vec3(K.xy - p, 55.0)).z;
		light += cone_cols[i] * a * (0.4 + 0.95 * nd);
		scat += cone_cols[i] * a * 0.55;
	}
	float mx = max(max(sc.r, sc.g), sc.b);
	light = mix(light, max(light, vec3(1.0)), smoothstep(0.55, 0.92, mx));
	vec3 col = sc * light + scat * scatter_k;
	// Bloom: a gaussian-weighted disc of bright-pass taps (the React
	// build blurred a quarter-size bright pass twice; this is one pass).
	vec3 bl = vec3(0.0);
	float wsum = 0.0;
	vec2 aspect = vec2(res.y / res.x, 1.0);
	// The tap pattern turns per pixel: a few taps then read as a soft
	// glow with fine grain instead of ghost copies of bright shapes.
	float rot = hash(floor(p * 2.0)) * 6.2831853;
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		float r = sqrt((fi + 0.5) / 7.0);
		float th = fi * 2.39996 + rot;
		vec2 o = vec2(cos(th), sin(th)) * r * bloom_radius * aspect;
		float w = exp(-r * r * 2.5);
		bl += bright(suv + o) * w;
		wsum += w;
	}
	col += bl / wsum * bloom * 1.6;
	col += vec3(1.0, 0.85, 0.6) * flash;
	col = col / (1.0 + col * 0.18) * 1.12;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, sat);
	col += vec3(-0.012, 0.004, 0.022) * (1.0 - smoothstep(0.0, 0.35, luma));
	col += vec3(0.020, 0.008, -0.016) * smoothstep(0.45, 1.0, luma);
	float vig = smoothstep(0.85, 0.25, length(d * vec2(1.0, 0.85)));
	col *= mix(1.0 - vignette, 1.0, vig);
	col += (hash(p + fract(time) * 91.7) - 0.5) * grain;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
