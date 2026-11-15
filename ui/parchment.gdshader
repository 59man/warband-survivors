// Old, stained parchment for the drawn map and town plan (ui/ink.gd draws on top). Value noise only, no textures:
// large blotches, darker stain rings, paper fibres and grain, and burnt, darkened edges. `size` is the rect in pixels,
// so the stains keep their size on any rect; `seed` moves the pattern; `burn` scales the dark edge.
shader_type canvas_item;

uniform float seed = 0.0;
uniform vec4 tint : source_color = vec4(0.75, 0.65, 0.47, 1.0);
uniform float burn = 1.0;
uniform vec2 size = vec2(930.0, 650.0);

float hash(vec2 p) {
	p += vec2(seed * 17.13, seed * 31.71);
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 5; k++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 px = UV * size;
	vec3 c = tint.rgb * (0.86 + 0.24 * fbm(px / 260.0));
	// stains: dark blotches with a darker rim, like old wine or water marks
	float s = fbm(px / 110.0 + vec2(41.0, 7.0));
	float stain = smoothstep(0.56, 0.68, s);
	float rim = smoothstep(0.54, 0.57, s) * (1.0 - smoothstep(0.57, 0.62, s));
	c *= 1.0 - 0.09 * stain - 0.13 * rim;
	// small spots and grime
	float spots = smoothstep(0.72, 0.8, fbm(px / 38.0 + vec2(3.0, 91.0)));
	c *= 1.0 - 0.18 * spots;
	// fibres along the sheet and grain
	c *= 0.96 + 0.06 * noise(px * vec2(0.015, 0.4));
	c -= 0.05 * hash(floor(px));
	// burnt, darkened edges with a ragged line
	float d = min(min(px.x, size.x - px.x), min(px.y, size.y - px.y));
	float ragged = 26.0 + 30.0 * fbm(px / 45.0 + vec2(5.0, 5.0));
	float edge = 1.0 - smoothstep(0.0, ragged * 2.6, d);
	c = mix(c, vec3(0.20, 0.12, 0.06), edge * edge * 0.85 * burn);
	c = mix(c, vec3(0.07, 0.04, 0.02), (1.0 - smoothstep(0.0, ragged * 0.35, d)) * burn);
	COLOR = vec4(c, 1.0);
}
