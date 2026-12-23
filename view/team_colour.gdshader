shader_type spatial;
// Vertex colour mixed with the side's colour by vertex alpha (alpha 1 = team area). Port of the perf spike's SHADER_B.
// side_color is sRGB as given (source_color): linear values render about 4x too dark in Compatibility.
// The hit flash is a shared white material_overlay on the node (UnitRenderer), not a per-instance shader variable:
// Godot allows only 4096 instance variable slots and a siege has about 2000 units.
uniform vec3 side_color : source_color;
// Brightness factor of one tint material (UnitRenderer.TINTS of them per side): the small per-man jitter of a regiment.
uniform float tint = 1.0;

void vertex() {
	if (UV.y > 0.32 && UV.y < 0.5) { // a shooter's drawn side arm: only the MultiMesh shader shows it
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = mix(COLOR.rgb, side_color, COLOR.a) * tint;
	ROUGHNESS = 0.8;
	// A thin rim in the side's colour on the team-coloured parts: friend and foe still read under the overcast light.
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = side_color * rim * 0.35 * COLOR.a;
}
