// Murky river water for BattleView: a PlaneMesh over the strip (UV x across the river, y along it), world-space noise like
// ground.gdshader. `shallow` 0 = deep water, 1 = a ford (gravel and mud under thin water, fading into deep water at both
// ends). Both banks darken to mud so the river cuts into the ground.
shader_type spatial;
render_mode specular_disabled; // murky water: the sun's mirror image was a white patch with hard steps; the sky still shows in it

#include "res://view/map_fog.gdshaderinc"

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_dark : source_color = vec3(0.05, 0.075, 0.06);
uniform vec3 deep_light : source_color = vec3(0.095, 0.12, 0.09);
uniform vec3 gravel_dark : source_color = vec3(0.21, 0.155, 0.08);
uniform vec3 gravel_light : source_color = vec3(0.40, 0.30, 0.16);
uniform vec3 bank : source_color = vec3(0.07, 0.05, 0.035);
uniform float shallow : hint_range(0.0, 1.0) = 0.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float big = texture(noise, wpos * 0.02).r;
	float mid = texture(noise, wpos * 0.11 + 0.3).g;
	float fine = texture(noise, wpos * 0.8).b;
	// the deep water: murky green-brown, patchy across and along
	vec3 c = mix(deep_dark, deep_light, clamp(big * 0.8 + mid * 0.5, 0.0, 1.0));
	// sparse, soft, irregular flow streaks (stretched along the river)
	float streak = texture(noise, vec2(wpos.x * 0.45, wpos.y * 0.035) + 0.6).g;
	c += vec3(0.035, 0.045, 0.03) * smoothstep(0.62, 0.8, streak) * (0.4 + fine);
	// the ford: gravel and mud showing through, fading into the deep water at both ends
	float ends = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.78, 1.0, UV.y));
	vec3 g = mix(gravel_dark, gravel_light, clamp(mid * 0.7 + fine * 0.7, 0.0, 1.0));
	g = mix(g, c * 1.6, 0.15); // thin water over it
	c = mix(c, g, shallow * ends);
	// muddy banks
	float edge = min(UV.x, 1.0 - UV.x);
	float mud = 1.0 - smoothstep(0.0, 0.16 + 0.08 * mid, edge);
	c = mix(c, bank * (0.8 + fine * 0.6), mud * 0.85);
	ALBEDO = map_fog(c, wpos);
	ROUGHNESS = mix(0.25, 0.8, shallow * ends);
}
