shader_type canvas_item;
render_mode unshaded;
// Drifting mist, thickest far off and near the ground.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float amount = 0.0;

void fragment() {
	float n = texture(noise, UV * vec2(1.2, 1.6) + vec2(TIME * 0.008, 0.0)).r * 0.6 + texture(noise, UV * vec2(2.6, 3.4) - vec2(TIME * 0.012, 0.2)).r * 0.4;
	float a = amount * clamp(0.35 + n * 1.1, 0.0, 1.3) * mix(1.25, 0.55, smoothstep(0.15, 0.95, UV.y));
	COLOR = vec4(COLOR.rgb, clamp(a, 0.0, 0.92));
}
