shader_type canvas_item;
render_mode unshaded;
// Material of the world views (render/live_paint.gd). Everything drawn
// normally passes through; LivePaint marks its own geometry with UVs
// outside [0, 1]:
//   UV.x in 2..3  lit sprite (UV.x - 2): the normal map next to the frame
//                 is shaded by the strongest lights around
//   UV.x in 6..7  cast shadow: the sprite's silhouette, fading with height
//   UV.y >= 10    limb: UV.x = position across (0..1)
//   UV.y <= -10   blob: UV = local / r (y - 20)
//   UV.y in 4..6  hurt flash: the texture's silhouette in red (UV - 4)
//
// Lights are in canvas units (as lightmap.gdshader). The light map
// multiplies the whole picture by the light on a surface facing the
// viewer, so a body is multiplied here by the ratio between the light on
// its real surface and that. With no screen pass (level low) gain = 1
// lets the lights brighten the body directly.

const int MAX_L = 8;
uniform int n_lights = 0;
uniform vec4 lights[MAX_L];
uniform vec3 light_cols[MAX_L];
uniform vec3 amb = vec3(1.0);
uniform vec3 moon_dir = vec3(0.45, -0.72, 0.53);
uniform vec3 rim_col = vec3(0.30, 0.40, 0.58);
uniform float shape = 0.0;    // 0: painted shading only
uniform float direct = 0.0;   // 1: no light map after us
uniform float cap = 1.0;      // brightest a lit surface may be
uniform float gain = 1.0;     // undoes the overlay's darkening (medium)

varying vec4 vcol;
varying vec2 wpos;
varying vec4 axes;

void vertex() {
	vcol = COLOR;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	axes = vec4(normalize(MODEL_MATRIX[0].xy + vec2(1e-6, 0.0)), normalize(MODEL_MATRIX[1].xy + vec2(0.0, 1e-6)));
}

vec3 shade(vec3 c, float k) {
	return k >= 0.0 ? c + (vec3(1.0) - c) * k : c * (1.0 + k);
}

// Light on albedo c at surface normal n (canvas space, y down, z to the
// viewer).
vec3 lit(vec3 c, vec3 n) {
	if (shape <= 0.0) return c;
	vec3 num = amb * (0.92 + 0.62 * max(dot(n, moon_dir), 0.0));
	vec3 den = amb;
	for (int i = 0; i < MAX_L; i++) {
		if (i >= n_lights) break;
		vec2 d = lights[i].xy - wpos;
		float a = max(1.0 - length(d) / lights[i].z, 0.0);
		if (a <= 0.0) continue;
		a = a * a * lights[i].w;
		vec3 l = normalize(vec3(d, 26.0));
		num += light_cols[i] * a * (0.10 + 1.9 * max(dot(n, l), 0.0));
		den += light_cols[i] * a * (0.4 + 0.95 * l.z);
	}
	// Close to a flash the light is several times the night's: a shoulder
	// above daylight and less of the lamp's tint keep cloth and skin
	// readable, the lit side still far brighter than the shaded one.
	float t = dot(num, vec3(0.299, 0.587, 0.114));
	float over = max(t - 0.95, 0.0);
	num = mix(num, vec3(t), 0.45 * smoothstep(0.0, 1.1, over)) * ((t - over + over / (1.0 + 1.9 * over)) / max(t, 0.001));
	// Moonlight catching the edge turned to it: nearly as strong on dark
	// hide as on pale cloth, so big dark bodies stand off the street;
	// the drawn outline stays dark.
	float edge = smoothstep(0.38, 1.0, dot(n.xy, normalize(moon_dir.xy)));
	vec3 o = c * num * gain / mix(den, vec3(1.0), direct) + rim_col * edge * (0.80 + 0.7 * c) * smoothstep(0.05, 0.16, dot(c, vec3(0.333)));
	// Pale cloth and skin stay under the brightness the screen pass takes
	// for a lamp; saturated bright colours (eyes) glow on purpose.
	float mx = max(max(c.r, c.g), c.b);
	float mn = min(min(c.r, c.g), c.b);
	float glow = step(0.88, mx) * step(0.6, mx - mn);
	float om = max(max(o.r, o.g), o.b);
	return mix(o * min(1.0, cap / max(om, 0.001)), c, glow);
}

vec3 to_canvas(vec2 n) {
	vec2 m = axes.xy * n.x + axes.zw * n.y;
	return vec3(m, sqrt(max(1.0 - dot(m, m), 0.0)));
}

void fragment() {
	if (UV.x > 1.5) {
		if (UV.x < 4.0) {
			vec2 uv = UV - vec2(2.0, 0.0);
			vec4 t = texture(TEXTURE, uv);
			if (t.a > 0.004) {
				vec2 n = texture(NORMAL_TEXTURE, uv).rg * 2.0 - 1.0;
				t.rgb = lit(t.rgb, to_canvas(vec2(n.x, -n.y)));
			}
			COLOR = t * vcol;
		} else {
			vec2 uv = UV - vec2(6.0, 0.0);
			COLOR = vec4(vcol.rgb, texture(TEXTURE, uv).a * vcol.a * (0.25 + 0.75 * uv.y));
		}
	} else if (UV.y >= 10.0) {
		float t = clamp(UV.x, 0.0, 1.0);
		vec3 c = vcol.rgb;
		vec3 a = shade(c, 0.18);
		vec3 d = shade(c, -0.28);
		vec3 o = t < 0.35 ? mix(a, c, t / 0.35) : mix(c, d, (t - 0.35) / 0.65);
		COLOR = vec4(o, vcol.a);
	} else if (UV.y <= -10.0) {
		vec2 p = vec2(UV.x, UV.y + 20.0);
		vec3 c = shade(vcol.rgb, 0.12 - 0.38 * clamp(length(p - vec2(0.2, -0.4)), 0.0, 1.0));
		COLOR = vec4(lit(c, to_canvas(p * 0.85)), vcol.a);
	} else if (UV.y >= 4.0 && UV.y < 6.0) {
		float a = texture(TEXTURE, UV - vec2(0.0, 4.0)).a;
		COLOR = vec4(0.60, 0.07, 0.05, a * vcol.a * 1.3);
	}
}
