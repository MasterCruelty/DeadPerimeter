shader_type canvas_item;
// Material of the siege view (render/live_paint.gd). Everything drawn
// normally passes through; LivePaint marks its own geometry with UVs
// outside [0, 1] to get the shaded fills of the actor painter
// (render/paint.gd) per pixel, so arms and other live parts look like
// the cached sprites without rasterising anything per frame:
//   UV.y >= 10   limb: cross gradient, UV.x = position across (0..1)
//   UV.y <= -10  blob: two-circle radial light, UV = local / r (y - 20)
//   UV.y in 4..6 hurt flash: the texture's silhouette in red (UV - 4)

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

vec3 shade(vec3 c, float k) {
	return k >= 0.0 ? c + (vec3(1.0) - c) * k : c * (1.0 + k);
}

void fragment() {
	if (UV.y >= 10.0) {
		float t = clamp(UV.x, 0.0, 1.0);
		vec3 c = vcol.rgb;
		vec3 a = shade(c, 0.28);
		vec3 d = shade(c, -0.35);
		vec3 e = shade(c, -0.55);
		vec3 o = t < 0.32 ? mix(a, c, t / 0.32) : (t < 0.78 ? mix(c, d, (t - 0.32) / 0.46) : mix(d, e, (t - 0.78) / 0.22));
		COLOR = vec4(o, vcol.a);
	} else if (UV.y <= -10.0) {
		// Canvas createRadialGradient(L, 0.1r, C, 1.25r) with L = C + (0.25, -0.45) r.
		vec2 p = vec2(UV.x, UV.y + 20.0);
		vec2 L = vec2(0.25, -0.45);
		vec2 cd = -L;
		float r0 = 0.1;
		float dr = 1.15;
		vec2 pd = p - L;
		float A = dot(cd, cd) - dr * dr;
		float B = dot(pd, cd) + r0 * dr;
		float C = dot(pd, pd) - r0 * r0;
		float t = (B - sqrt(max(B * B - A * C, 0.0))) / A;
		t = clamp(t, 0.0, 1.0);
		vec3 c = vcol.rgb;
		vec3 o = t < 0.45 ? mix(shade(c, 0.22), c, t / 0.45) : mix(c, shade(c, -0.5), (t - 0.45) / 0.55);
		COLOR = vec4(o, vcol.a);
	} else if (UV.y >= 4.0 && UV.y < 6.0) {
		float a = texture(TEXTURE, UV - vec2(0.0, 4.0)).a;
		COLOR = vec4(1.0, 0.231, 0.165, a * vcol.a);
	}
}
