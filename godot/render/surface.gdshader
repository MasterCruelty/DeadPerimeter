shader_type canvas_item;
render_mode unshaded;
// Wall, floor and roof materials of the baked scenery (render/scenery.gd).
// Runs once, while a layer is baked into its texture. UV = position in
// logical units, COLOR = the base colour, `kind` = the material.

uniform int kind = 1;

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * noise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return s;
}

// Thin branching lines: where two smooth fields cross.
float cracks(vec2 p, float width) {
	float a = abs(fbm(p) - 0.47);
	float gate = smoothstep(0.50, 0.62, noise(p * 0.45 + 40.0));
	return (1.0 - smoothstep(0.0, width, a)) * gate;
}

void fragment() {
	vec2 p = UV;
	vec3 c = vcol.rgb;
	float big = fbm(p * 0.018);
	float mid = fbm(p * 0.075 + 5.0);
	float fine = hash(floor(p * 1.7)) - 0.5;
	// Water stains running down.
	float streak = fbm(vec2(p.x * 0.22, p.y * 0.012));
	if (kind == 1) {          // concrete
		c *= 0.80 + 0.42 * big;
		c *= 1.0 - 0.34 * smoothstep(0.48, 0.72, streak);
		c *= 1.0 + 0.14 * (mid - 0.5) + 0.07 * fine;
		c = mix(c, c * 0.35, cracks(p * 0.032, 0.006));
	} else if (kind == 2) {   // brick
		float row = floor(p.y / 5.0);
		vec2 b = vec2(p.x / 12.0 + 0.5 * mod(row, 2.0), p.y / 5.0);
		vec2 f = fract(b);
		float id = hash(floor(b) + 3.0);
		float mortar = 1.0 - step(0.07, f.x) * step(0.16, f.y);
		vec3 brick = c * (0.72 + 0.5 * id) * vec3(1.0 + 0.08 * id, 1.0, 1.0 - 0.06 * id);
		brick *= 1.0 + 0.16 * smoothstep(0.34, 0.16, f.y) - 0.18 * smoothstep(0.80, 1.0, f.y);
		c = mix(brick, c * 0.50, mortar);
		c *= 0.76 + 0.46 * big + 0.05 * fine;
		// Render left on parts of the wall.
		float r = fbm(p * 0.028 + 31.0);
		float on = smoothstep(0.56, 0.575, r);
		c = mix(c, vcol.rgb * vec3(1.05, 1.1, 1.12) * (0.82 + 0.4 * mid), on);
		c *= 1.0 - 0.30 * (smoothstep(0.545, 0.56, r) - on);
		c *= 1.0 - 0.28 * smoothstep(0.50, 0.74, streak);
	} else if (kind == 3) {   // painted plaster, peeling
		float r = fbm(p * 0.045 + 11.0);
		float off = smoothstep(0.605, 0.615, r);
		c *= 0.86 + 0.26 * big + 0.03 * fine;
		vec3 under = mix(c, vec3(dot(c, vec3(0.4))) + 0.05, 0.55) * (0.58 + 0.4 * mid);
		c = mix(c, under, off);
		c *= 1.0 + 0.16 * (smoothstep(0.59, 0.605, r) - off);
		c *= 1.0 - 0.32 * smoothstep(0.50, 0.75, streak);
		c = mix(c, c * 0.4, cracks(p * 0.03 + 3.0, 0.005));
	} else if (kind == 4) {   // wall tiles
		vec2 b = p / 9.0;
		vec2 f = fract(b);
		float id = hash(floor(b));
		float grout = 1.0 - step(0.09, f.x) * step(0.09, f.y);
		vec3 t = c * (0.90 + 0.16 * id) * (1.10 - 0.22 * f.y);
		t = mix(t, c * 0.42, step(0.965, id));
		c = mix(t, c * 0.55, grout);
		c *= 0.80 + 0.36 * big;
		c *= 1.0 - 0.34 * smoothstep(0.50, 0.74, streak);
	} else if (kind == 5) {   // asphalt, seen from above at a low angle
		vec2 q = vec2(p.x, p.y * 3.2);
		float a = fbm(q * 0.02);
		c *= 0.70 + 0.62 * a;
		c *= 1.0 + 0.30 * (hash(floor(q * vec2(1.4, 0.9))) - 0.5);
		c += vec3(0.05) * step(0.985, hash(floor(q * vec2(1.1, 0.7)) + 9.0));
		float ck = cracks(q * 0.016, 0.0065);
		c = mix(c, c * 0.30, ck);
		c *= 1.0 - 0.25 * smoothstep(0.52, 0.70, fbm(q * vec2(0.008, 0.03) + 70.0));
	} else if (kind == 6) {   // planks, along x
		float row = floor(p.y / 7.0);
		float id = hash(vec2(row, 4.0));
		float x = p.x + id * 200.0;
		float cell = floor(x / 70.0);
		float id2 = hash(vec2(cell, row));
		float grain = fbm(vec2(p.x * 0.05, p.y * 1.3) + id * 30.0);
		c *= 0.66 + 0.36 * id2 + 0.44 * grain;
		c *= 1.0 - 0.6 * (1.0 - step(0.12, fract(p.y / 7.0))) - 0.5 * (1.0 - step(0.012, fract(x / 70.0)));
		c *= 0.82 + 0.32 * big;
	} else if (kind == 7) {   // corrugated sheet, rusting
		float w = sin(p.x * 1.1);
		c *= 0.90 + 0.22 * w + 0.05 * fine;
		float rust = smoothstep(0.50, 0.66, fbm(vec2(p.x * 0.06, p.y * 0.03) + 8.0));
		c = mix(c, vec3(0.30, 0.15, 0.07) * (0.7 + 0.5 * mid + 0.2 * w), rust * 0.8);
		c *= 0.80 + 0.36 * big;
	} else if (kind == 8) {   // wallpaper
		float s = step(0.5, fract(p.x / 14.0));
		c *= 0.93 + 0.10 * s;
		vec2 m = vec2(fract(p.x / 14.0) - 0.5, fract(p.y / 16.0 + 0.5 * floor(p.x / 14.0)) - 0.5);
		c *= 1.0 + 0.14 * (1.0 - smoothstep(0.10, 0.16, length(m * vec2(1.0, 0.8))));
		float r = fbm(p * vec2(0.05, 0.022) + 21.0);
		float off = smoothstep(0.60, 0.61, r);
		c = mix(c, vec3(0.30, 0.28, 0.25) * (0.6 + 0.5 * mid), off);
		c *= 1.0 - 0.35 * (smoothstep(0.585, 0.60, r) - off);
		c *= 0.82 + 0.30 * big;
		c *= 1.0 - 0.34 * smoothstep(0.48, 0.72, streak);
	} else if (kind == 9) {   // floor tiles, foreshortened
		vec2 b = vec2(p.x / 34.0, p.y / 11.5);
		vec2 f = fract(b);
		float id = hash(floor(b) + 7.0);
		float grout = 1.0 - step(0.022, f.x) * step(0.07, f.y);
		vec3 t = c * (0.84 + 0.24 * id) * (1.05 - 0.10 * f.y);
		c = mix(t, c * 0.45, grout);
		vec2 q = vec2(p.x, p.y * 3.0);
		c *= 0.68 + 0.62 * fbm(q * 0.02 + 3.0);
		c = mix(c, c * 0.4, cracks(q * 0.02 + 9.0, 0.005));
	} else if (kind == 10) {  // chequered floor
		vec2 b = floor(vec2(p.x / 26.0, p.y / 9.0));
		float s = mod(b.x + b.y, 2.0);
		c *= mix(0.42, 1.05, s) * (0.9 + 0.16 * hash(b));
		vec2 q = vec2(p.x, p.y * 3.0);
		c *= 0.62 + 0.70 * fbm(q * 0.02 + 3.0);
	} else if (kind == 11) {  // floorboards, foreshortened
		float row = floor(p.y / 5.0);
		float id = hash(vec2(row, 8.0));
		float cell = floor((p.x + id * 300.0) / 90.0);
		c *= 0.66 + 0.34 * hash(vec2(cell, row)) + 0.40 * fbm(vec2(p.x * 0.03, p.y * 1.5) + id * 20.0);
		c *= 1.0 - 0.5 * (1.0 - step(0.16, fract(p.y / 5.0))) - 0.4 * (1.0 - step(0.012, fract((p.x + id * 300.0) / 90.0)));
		c *= 0.74 + 0.46 * big;
	} else if (kind == 12) {  // trampled earth and grit
		vec2 q = vec2(p.x, p.y * 3.0);
		c *= 0.62 + 0.80 * fbm(q * 0.03);
		c *= 1.0 + 0.45 * (hash(floor(q * vec2(1.0, 0.6))) - 0.5);
		c += vec3(0.05, 0.045, 0.04) * step(0.97, hash(floor(q * vec2(0.6, 0.35)) + 4.0));
	} else if (kind == 13) {  // painted steel plate
		c *= 0.86 + 0.30 * big + 0.05 * fine;
		c *= 1.0 + 0.05 * sin(p.y * 0.9 + 6.0 * mid);
		float rust = smoothstep(0.58, 0.68, fbm(p * vec2(0.09, 0.05) + 50.0));
		c = mix(c, vec3(0.28, 0.13, 0.06) * (0.7 + 0.6 * mid), rust * 0.75);
		c *= 1.0 - 0.30 * smoothstep(0.50, 0.72, streak);
	} else if (kind == 14) {  // facade panels, seen from afar
		c *= 0.86 + 0.30 * big + 0.16 * (mid - 0.5);
		c *= 1.0 - 0.22 * smoothstep(0.48, 0.7, streak);
	}
	COLOR = vec4(c, vcol.a);
}
