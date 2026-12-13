// The map's fog of war, shared by every surface on the 3D campaign map (view/map_terrain.gdshader, view/water.gdshader,
// view/map_prop.gdshader): one texel per cell in an R8 texture, linear filtered for a soft edge (0 never seen, 0.5 seen before, 1 in sight), sampled by
// world position, so land, rivers, bridges, fords and trees all darken and grey the same way. `hint_default_white` means
// a material that never gets a fog texture (the battle's water) reads 1.0 and is left untouched.
uniform sampler2D fog_texture : hint_default_white, filter_linear, repeat_disable;
uniform vec2 grid_origin = vec2(0.0); // world (x, z) of cell (0, 0)'s corner
uniform vec2 grid_cells = vec2(1.0); // cells across and down
uniform float cell_size = 10.0; // metres per cell (CampaignData.MAP_CELL)
uniform vec3 fog_dark : source_color = vec3(0.02, 0.025, 0.03); // never seen: near black
uniform float fog_grey = 0.6; // seen before: this much brightness left, desaturated

// The fog at world (x, z) `wpos`: 0 never seen, 0.5 seen before, 1 in sight.
float map_fog_at(vec2 wpos) {
	return texture(fog_texture, (wpos - grid_origin) / (cell_size * grid_cells)).r;
}

// `c` the surface colour, `wpos` its world (x, z) position; returns the fogged colour.
vec3 map_fog(vec3 c, vec2 wpos) {
	float f = map_fog_at(wpos);
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 grey = mix(vec3(lum), c, 0.2) * fog_grey;
	vec3 dark = c * 0.08 + fog_dark;
	return f < 0.5 ? mix(dark, grey, f * 2.0) : mix(grey, c, (f - 0.5) * 2.0);
}
