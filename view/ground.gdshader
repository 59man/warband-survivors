// Muddy, trampled earth with grass patches, from world-space noise (a small seamless noise texture BattleView makes
// at start-up, no texture files; sampled at several scales, so any arena size and map generator work). `tint` multiplies everything (and the mesh's vertex colour), so the hill, forest floor and
// marsh reuse it with their own look. Fog from the Environment still applies.
shader_type spatial;
render_mode specular_schlick_ggx;

// r: broad patches, g: medium, b: fine grain; three independent seamless fractal noises.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 mud_dark : source_color = vec3(0.175, 0.130, 0.085);
uniform vec3 mud_light : source_color = vec3(0.350, 0.270, 0.175);
uniform vec3 grass_dark : source_color = vec3(0.195, 0.195, 0.100);
uniform vec3 grass_light : source_color = vec3(0.295, 0.295, 0.150);
uniform vec3 tint : source_color = vec3(1.0);
uniform float grass_cover : hint_range(0.0, 1.0) = 0.45; // share of the ground that is grass
uniform float roughness : hint_range(0.0, 1.0) = 1.0;
uniform float puddles : hint_range(0.0, 1.0) = 0.0; // darkening of low, wet patches

uniform float ragged : hint_range(0.0, 1.0) = 0.0; // 1: UV.x is the share of the way to the feature's edge, which frays there
uniform float blend : hint_range(0.0, 1.0) = 0.0; // 1: towards that edge the patch turns into the open ground round it (no visible rim)
uniform float bog : hint_range(0.0, 1.0) = 0.0; // 1: pools of standing water between moss and wet mud
uniform vec3 water_dark : source_color = vec3(0.045, 0.065, 0.055);
uniform vec3 moss : source_color = vec3(0.200, 0.235, 0.085);
uniform vec4 field = vec4(0.0); // the arena (min x, min z, max x, max z) for the land beyond it, which darkens with the distance
const float OPEN_COVER = 0.3; // BattleView._build_ground's grass_cover: what a blended rim turns into

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float big = texture(noise, wpos * 0.011).r; // where the grass survived
	float mid = texture(noise, wpos * 0.065 + 0.37).g;
	float fine = texture(noise, wpos * 0.9).b;
	float rut = texture(noise, vec2(wpos.x * 0.12, wpos.y * 0.013) + 0.61).g * texture(noise, vec2(wpos.x * 0.011, wpos.y * 0.1) + 0.19).g; // long cart and boot ruts
	float rim = blend * smoothstep(0.55, 0.95, UV.x + (mid - 0.5) * 0.5 + (fine - 0.5) * 0.2); // 0 inside, 1 at the edge
	float gc = mix(grass_cover, OPEN_COVER, rim);
	float cover = smoothstep(0.62 - gc * 0.5, 0.74 - gc * 0.5, big * 0.75 + mid * 0.35);
	if (ragged > 0.5 && UV.x > 0.86 + 0.14 * smoothstep(0.35, 0.65, mid * 0.6 + fine * 0.4)) {
		discard;
	}
	vec3 mud = mix(mud_dark, mud_light, clamp(mid * 0.9 + fine * 0.5 - rut * 0.5, 0.0, 1.0));
	vec3 grass = mix(grass_dark, grass_light, clamp(mid * 0.7 + fine * 0.6, 0.0, 1.0));
	vec3 c = mix(mud, grass, cover * (0.55 + 0.45 * fine));
	c *= 1.0 - mix(puddles, 1.0, rim) * smoothstep(0.66, 0.8, texture(noise, wpos * 0.03 + 0.83).r) * 0.4;
	c *= mix(tint * COLOR.rgb, vec3(1.0), rim);
	float rough = mix(roughness, 1.0, rim);
	if (bog > 0.0) {
		float wet = texture(noise, wpos * 0.045 + 0.11).g * 0.75 + mid * 0.25 - rim * 0.45; // pools lie in the middle
		float pool = smoothstep(0.47, 0.51, wet);
		float shore = smoothstep(0.38, 0.47, wet) * (1.0 - pool);
		c = mix(c, moss * (0.65 + 0.8 * fine), (1.0 - rim) * (1.0 - pool) * smoothstep(0.35, 0.6, mid) * 0.85);
		c = mix(c, mud_dark * 0.55, shore * 0.8);
		vec3 w = water_dark * (0.8 + 0.6 * big) + moss * 0.35 * smoothstep(0.62, 0.72, fine * 0.5 + mid * 0.5); // duckweed
		c = mix(c, w, pool);
		rough = mix(mix(rough, 0.55, shore), 0.12, pool);
	}
	if (field.z > field.x) {
		vec2 off = max(max(field.xy - wpos, wpos - field.zw), vec2(0.0));
		c *= mix(0.82, 0.42, smoothstep(0.0, 130.0, length(off)));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
}
