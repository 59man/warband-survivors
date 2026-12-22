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

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float big = texture(noise, wpos * 0.011).r; // where the grass survived
	float mid = texture(noise, wpos * 0.065 + 0.37).g;
	float fine = texture(noise, wpos * 0.9).b;
	float rut = texture(noise, vec2(wpos.x * 0.12, wpos.y * 0.013) + 0.61).g * texture(noise, vec2(wpos.x * 0.011, wpos.y * 0.1) + 0.19).g; // long cart and boot ruts
	float cover = smoothstep(0.62 - grass_cover * 0.5, 0.74 - grass_cover * 0.5, big * 0.75 + mid * 0.35);
	if (ragged > 0.5 && UV.x > 0.86 + 0.14 * smoothstep(0.35, 0.65, mid * 0.6 + fine * 0.4)) {
		discard;
	}
	vec3 mud = mix(mud_dark, mud_light, clamp(mid * 0.9 + fine * 0.5 - rut * 0.5, 0.0, 1.0));
	vec3 grass = mix(grass_dark, grass_light, clamp(mid * 0.7 + fine * 0.6, 0.0, 1.0));
	vec3 c = mix(mud, grass, cover * (0.55 + 0.45 * fine));
	c *= 1.0 - puddles * smoothstep(0.66, 0.8, texture(noise, wpos * 0.03 + 0.83).r) * 0.4;
	ALBEDO = c * tint * COLOR.rgb;
	ROUGHNESS = roughness;
}
