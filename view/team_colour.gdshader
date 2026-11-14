shader_type spatial;
// Vertex colour mixed with the side's colour by vertex alpha (alpha 1 = team area). Port of the perf spike's SHADER_B.
// side_color is sRGB as given (source_color): linear values render about 4x too dark in Compatibility.
uniform vec3 side_color : source_color;
// Hit flash, set per unit with set_instance_shader_parameter so the material stays shared.
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	ALBEDO = mix(mix(COLOR.rgb, side_color, COLOR.a), vec3(1.0), flash * 0.7);
	ROUGHNESS = 0.9;
}
