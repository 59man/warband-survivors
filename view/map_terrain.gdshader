// The campaign terrain (view/map_view.gd, phase D Task 6): vertex colours carry the ground kind blend and the road
// strength (COLOR.a), and a fog texture with one texel per cell greys or darkens what a faction has not seen. Sampled by
// world position, so it costs nothing per object. Muted and grimdark on purpose: cold greens, browns and grey rock.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D fog_texture : filter_nearest, repeat_disable;
uniform vec2 grid_origin = vec2(0.0); // world (x, z) of cell (0, 0)'s corner
uniform vec2 grid_cells = vec2(1.0); // cells across and down
uniform float cell_size = 10.0; // metres per cell (CampaignData.MAP_CELL)
uniform float road_darken : hint_range(0.0, 1.0) = 0.35; // how much the road track darkens the ground
uniform vec3 fog_dark : source_color = vec3(0.02, 0.025, 0.03); // never seen: near black
uniform float fog_grey = 0.6; // seen before: this much brightness left, desaturated

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 c = COLOR.rgb * (1.0 - COLOR.a * road_darken); // the road is a darker track
	vec2 uv = (wpos - grid_origin) / (cell_size * grid_cells);
	float f = texture(fog_texture, uv).r; // 0 dark, 0.5 greyed, 1 clear
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 grey = mix(vec3(lum), c, 0.2) * fog_grey;
	vec3 dark = c * 0.08 + fog_dark;
	ALBEDO = f < 0.5 ? mix(dark, grey, f * 2.0) : mix(grey, c, (f - 0.5) * 2.0);
	ROUGHNESS = 0.95;
}
