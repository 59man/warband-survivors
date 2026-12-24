shader_type canvas_item;
render_mode blend_add, unshaded;
// A flame on a square: noise that rises, narrow at the top. `seed` makes two fires burn differently.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float seed = 0.0;

void fragment() {
	float up = 1.0 - UV.y;
	float n = texture(noise, vec2(UV.x * 0.5 + seed, UV.y * 0.45 + TIME * 0.55)).r;
	float m = texture(noise, vec2(UV.x * 1.1 - seed, UV.y * 0.9 + TIME * 0.95)).r;
	float x = (UV.x - 0.5) + (n - 0.5) * 0.55 * up;
	float wide = 0.3 * pow(1.0 - up, 0.75) * smoothstep(-0.02, 0.1, up);
	float body = smoothstep(wide, wide * 0.25, abs(x)) * smoothstep(0.98, 0.3, up + (m - 0.5) * 0.9);
	vec3 colour = mix(vec3(0.85, 0.13, 0.02), vec3(1.0, 0.62, 0.16), smoothstep(0.1, 0.65, body));
	colour = mix(colour, vec3(1.0, 0.93, 0.66), smoothstep(0.7, 1.0, body) * (1.0 - up));
	COLOR *= vec4(colour, body); // times the tint: cold fire, a torch that is out by day
}
