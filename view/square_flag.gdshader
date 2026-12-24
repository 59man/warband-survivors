shader_type spatial;
// The flag over a town's main square (SquareMark): one colour with a dark hem, its free end waving. UV.x 0 at the pole.
render_mode cull_disabled;
uniform vec3 colour : source_color;

void vertex() {
	VERTEX.z += sin(UV.x * 7.0 - TIME * 4.5 + UV.y) * 0.32 * UV.x;
	VERTEX.y += sin(UV.x * 5.0 - TIME * 3.0) * 0.12 * UV.x;
}

void fragment() {
	vec2 hem = min(UV, 1.0 - UV) * vec2(5.0, 3.0);
	ALBEDO = colour * (min(hem.x, hem.y) < 0.22 ? 0.45 : 1.0);
	ROUGHNESS = 0.9;
	EMISSION = ALBEDO * 0.25; // it must read against a grey sky
}
