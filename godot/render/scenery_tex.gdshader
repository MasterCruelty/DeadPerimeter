shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The moving textures of the scenery, computed once each
// (Scenery.live_tex): flame frames, smoke, clouds and mist. Colours are
// premultiplied.

uniform int kind = 0;
const float FRAMES = 16.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Value noise with a period on both axes.
float pnoise(vec2 p, vec2 per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = mod(i, per);
	vec2 b = mod(i + 1.0, per);
	return mix(mix(hash(a), hash(vec2(b.x, a.y)), f.x), mix(hash(vec2(a.x, b.y)), hash(b), f.x), f.y);
}

float pfbm(vec2 p, vec2 per) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * pnoise(p, per);
		p *= 2.0;
		per *= 2.0;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	if (kind == 0) {
		// 8 x 2 frames of a fire: noise rising by one period per loop.
		vec2 g = UV * vec2(8.0, 2.0);
		vec2 cell = floor(g);
		vec2 uv = fract(g);
		float t = (cell.x + cell.y * 8.0) / FRAMES;
		float x = (uv.x - 0.5) * 2.0;
		float y = 1.0 - uv.y;
		vec2 q = vec2(uv.x * 5.0, uv.y * 4.0 + t * 8.0);
		float n = pfbm(q, vec2(16.0, 8.0));
		float w = pfbm(vec2(uv.x * 3.0 + 7.0, uv.y * 2.0 + t * 4.0), vec2(16.0, 4.0));
		x += (w - 0.5) * 0.9 * y;
		float body = 1.0 - abs(x) * (1.05 + 0.9 * y);
		float heat = body * 1.25 - y * 0.95 + (n - 0.5) * 1.7 * (0.35 + y);
		heat *= smoothstep(1.0, 0.86, abs(uv.x - 0.5) * 2.0) * smoothstep(0.0, 0.05, uv.y);
		float a = smoothstep(0.02, 0.30, heat);
		vec3 c = mix(vec3(0.62, 0.10, 0.02), vec3(1.0, 0.42, 0.07), smoothstep(0.05, 0.38, heat));
		c = mix(c, vec3(1.0, 0.80, 0.34), smoothstep(0.34, 0.68, heat));
		c = mix(c, vec3(1.0, 0.95, 0.74), smoothstep(0.70, 1.1, heat));
		COLOR = vec4(c * a, a * 0.85);
	} else if (kind == 1) {
		// A column of smoke, repeating upwards.
		vec2 uv = UV;
		float w = pfbm(uv * vec2(2.0, 4.0) + 3.0, vec2(2.0, 4.0));
		float x = (uv.x - 0.5) * 2.0 + (w - 0.5) * 0.7;
		float n = pfbm(uv * vec2(4.0, 8.0) + vec2(w * 1.2, 0.0), vec2(64.0, 8.0));
		float a = smoothstep(1.0, 0.25, abs(x)) * smoothstep(0.30, 0.72, n) * smoothstep(1.0, 0.8, abs(uv.x - 0.5) * 2.0);
		float lit = 0.55 + 0.9 * (pfbm(uv * vec2(4.0, 8.0) + vec2(w * 1.2 + 0.12, 0.10), vec2(64.0, 8.0)) - n) * 3.0;
		COLOR = vec4(vec3(clamp(lit, 0.2, 1.3)) * a, a);
	} else if (kind == 2) {
		// Cloud sheet, repeating sideways.
		vec2 uv = UV;
		float n = pfbm(uv * vec2(4.0, 6.0) + 11.0, vec2(4.0, 64.0));
		n += 0.35 * (pfbm(uv * vec2(8.0, 24.0), vec2(8.0, 64.0)) - 0.5);
		float a = smoothstep(0.46, 0.78, n) * smoothstep(0.0, 0.25, uv.y) * smoothstep(1.0, 0.7, uv.y);
		float up = pfbm(uv * vec2(4.0, 6.0) + vec2(11.0, 11.35), vec2(4.0, 64.0));
		float lit = clamp(0.62 + (n - up) * 2.6, 0.25, 1.25);
		COLOR = vec4(vec3(lit) * a, a);
	} else {
		// Low mist, repeating sideways.
		vec2 uv = UV;
		float n = pfbm(uv * vec2(6.0, 3.0), vec2(6.0, 64.0));
		float a = smoothstep(0.34, 0.80, n) * sin(clamp(uv.y, 0.0, 1.0) * 3.14159);
		COLOR = vec4(vec3(a), a);
	}
}
