// The campaign terrain (view/map_view.gd): what the ground is comes from `kinds`, one texel per cell (r hills, g forest,
// b marsh; none = plain), read at a place bent by noise and cut sharp, so the edges of a wood or a marsh are crisp and
// uneven instead of a blur between cells. Grain at three scales, bare rock on steep land. The map fog
// (view/map_fog.gdshaderinc) greys or darkens what a faction has not seen. Muted and grimdark on purpose.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "res://view/map_fog.gdshaderinc"

uniform sampler2D kinds : filter_linear, repeat_disable;
uniform sampler2D roads : filter_linear, repeat_disable; // 1 on a road's middle, falling to 0 beside it (MapView._roads_image)
uniform sampler2D noise : filter_linear_mipmap, repeat_enable; // MapView._get_noise: broad, medium, fine
uniform vec3 plain_a : source_color = vec3(0.29, 0.34, 0.19);
uniform vec3 plain_b : source_color = vec3(0.43, 0.42, 0.25);
uniform vec3 hills_a : source_color = vec3(0.36, 0.33, 0.25);
uniform vec3 hills_b : source_color = vec3(0.50, 0.47, 0.38);
uniform vec3 forest_a : source_color = vec3(0.13, 0.18, 0.09);
uniform vec3 forest_b : source_color = vec3(0.21, 0.26, 0.13);
uniform vec3 marsh_a : source_color = vec3(0.12, 0.20, 0.20);
uniform vec3 marsh_b : source_color = vec3(0.26, 0.31, 0.20);
uniform vec3 road : source_color = vec3(0.52, 0.43, 0.29);
uniform vec3 rock : source_color = vec3(0.40, 0.39, 0.38);

varying vec2 wpos;
varying vec3 up;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	up = NORMAL;
}

float grain(vec2 p) {
	return texture(noise, p * 0.012).g * 0.5 + texture(noise, p * 0.06).b * 0.3 + texture(noise, p * 0.25).b * 0.2;
}

void fragment() {
	vec3 far = texture(noise, wpos * 0.0021).rgb;
	vec3 mid = texture(noise, wpos * 0.011).rgb;
	float g = grain(wpos);
	vec2 bend = (vec2(mid.g, texture(noise, wpos * 0.011 + 0.43).g) - 0.5) * 14.0 + (vec2(mid.b, far.b) - 0.5) * 6.0;
	vec3 k = texture(kinds, (wpos + bend - grid_origin) / (cell_size * grid_cells)).rgb;
	float ragged = (g - 0.5) * 0.35;
	float tone = smoothstep(0.3, 0.7, far.r * 0.45 + g * 0.55);
	vec3 c = mix(plain_a, plain_b, tone);
	c = mix(c, mix(hills_a, hills_b, tone), smoothstep(0.38, 0.56, k.r + ragged));
	c = mix(c, mix(forest_a, forest_b, tone), smoothstep(0.42, 0.52, k.g + ragged));
	float wet = smoothstep(0.40, 0.50, k.b + ragged);
	float pool = wet * smoothstep(0.52, 0.56, mid.g * 0.6 + mid.b * 0.4);
	c = mix(c, mix(marsh_b, marsh_a, pool), wet);
	float steep = smoothstep(0.90, 0.78, normalize(up).y + (g - 0.5) * 0.12);
	c = mix(c, rock * (0.75 + g * 0.5), steep);
	float way = texture(roads, (wpos + bend * 0.2 - grid_origin) / (cell_size * grid_cells)).r + ragged * 0.3;
	float track = smoothstep(0.62, 0.70, way);
	c = mix(c, c * 0.7, smoothstep(0.40, 0.58, way)); // its trodden verge
	c = mix(c, road * (0.8 + g * 0.4), track);
	c *= 0.80 + 0.40 * g;
	// small bumps, so the land catches the light between two corners of the mesh
	vec2 slope = vec2(grain(wpos + vec2(1.2, 0.0)) - g, grain(wpos + vec2(0.0, 1.2)) - g) * (1.0 - pool);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-slope.x, 0.0, -slope.y, 0.0)).xyz * 2.2);
	ALBEDO = map_fog(c, wpos);
	ROUGHNESS = mix(0.95, 0.35, pool);
	SPECULAR = mix(0.2, 0.5, pool);
}
