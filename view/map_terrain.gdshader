// The campaign terrain (view/map_view.gd, phase D Task 6): vertex colours carry the ground kind blend and the road
// strength (COLOR.a); the map fog (view/map_fog.gdshaderinc) greys or darkens what a faction has not seen. Sampled by
// world position, so it costs nothing per object. Muted and grimdark on purpose: cold greens, browns and grey rock.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "res://view/map_fog.gdshaderinc"

uniform float road_darken : hint_range(0.0, 1.0) = 0.35; // how much the road track darkens the ground

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 c = COLOR.rgb * (1.0 - COLOR.a * road_darken); // the road is a darker track
	ALBEDO = map_fog(c, wpos);
	ROUGHNESS = 0.95;
}
