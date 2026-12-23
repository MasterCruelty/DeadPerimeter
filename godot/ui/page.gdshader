shader_type canvas_item;
// Backdrop of the pages: the painted steel of the terminal, darker at
// the edges, with a faint engineering grid. Nothing in it moves.

uniform vec2 size = vec2(900.0, 530.0);   // logical size of the rect
uniform float px = 1.0;                    // screen pixels per logical one

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = UV * size;
	vec2 q = UV - vec2(0.5, 0.35);
	vec3 col = mix(vec3(0.036, 0.058, 0.032), vec3(0.012, 0.019, 0.011), smoothstep(0.05, 0.85, length(q)));
	vec2 g = abs(fract(p / 32.0 - 0.5) - 0.5) * 32.0;
	float line = 1.0 - smoothstep(0.0, 1.0 / px, min(g.x, g.y) - 0.25 / px);
	col += vec3(0.010, 0.020, 0.008) * line;
	// The grain of old paint, still.
	col *= 0.94 + 0.12 * hash(floor(p * px));
	COLOR = vec4(col, 1.0);
}
