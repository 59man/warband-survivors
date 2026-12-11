// A campaign map prop (view/map_view.gd, phase D Task 6): the bridge, the ford stones and the trees. A flat matte colour
// that reads the map fog (view/map_fog.gdshaderinc) at its world position, so every prop darkens and greys with the land
// it stands on, and is not drawn on land never seen. MODEL_MATRIX includes a MultiMesh instance's transform, so the trees work as one MultiMesh.
shader_type spatial;
render_mode specular_schlick_ggx;

#include "res://view/map_fog.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.5);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (map_fog_at(wpos) < 0.25) {
		discard; // land never seen shows no tree, bridge or ford
	}
	ALBEDO = map_fog(albedo, wpos);
	ROUGHNESS = 1.0;
}
