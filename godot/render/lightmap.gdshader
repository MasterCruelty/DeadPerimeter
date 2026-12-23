shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The light on every point of the 900 x 530 view, for a surface facing
// the viewer: ambient, point lights and searchlight cones. Drawn into a
// small texture (render/lighting.gd): light changes slowly over the
// picture, and the loop over the lights then runs on 1/16 of the pixels.
// Stored as sqrt(light / RANGE), which keeps the dark end free of steps.

const int MAX_LIGHTS = 48;
const int MAX_CONES = 6;
const float RANGE = 4.0;

uniform vec2 res = vec2(900.0, 530.0);
uniform vec3 amb = vec3(0.58, 0.62, 0.78);
uniform vec4 lights[MAX_LIGHTS];
uniform vec3 light_cols[MAX_LIGHTS];
uniform int n_lights = 0;
uniform vec4 cones[MAX_CONES];
uniform vec3 cone_cols[MAX_CONES];
uniform vec2 cone_ri[MAX_CONES];
uniform int n_cones = 0;

void fragment() {
	vec2 p = UV * res;
	vec3 light = amb;
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= n_lights) break;
		vec2 d = lights[i].xy - p;
		float a = max(1.0 - length(d) / lights[i].z, 0.0);
		if (a <= 0.0) continue;
		light += light_cols[i] * a * a * lights[i].w * (0.4 + 0.95 * normalize(vec3(d, 55.0)).z);
	}
	for (int i = 0; i < MAX_CONES; i++) {
		if (i >= n_cones) break;
		vec2 v = p - cones[i].xy;
		float ang = abs(atan(v.y, v.x) - cones[i].z);
		ang = min(ang, 6.2831853 - ang);
		float edge = 1.0 - smoothstep(cones[i].w * 0.35, cones[i].w, ang);
		float fall = max(1.0 - length(v) / cone_ri[i].x, 0.0);
		light += cone_cols[i] * edge * fall * fall * cone_ri[i].y * (0.55 + 0.6 * smoothstep(0.0, 60.0, length(v)));
	}
	COLOR = vec4(sqrt(min(light / RANGE, vec3(1.0))), 1.0);
}
