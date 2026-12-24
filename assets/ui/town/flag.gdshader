shader_type canvas_item;
render_mode unshaded;
// A cloth that streams from a pole at its left edge, forked at the end.
uniform float seed = 0.0;

void fragment() {
	float t = TIME * 5.0 + seed;
	float wave = sin(UV.x * 7.0 - t) * 0.10 * UV.x + sin(UV.x * 13.0 - t * 1.7) * 0.03 * UV.x;
	float y = UV.y - 0.12 - wave - UV.x * 0.12;
	float in_y = step(0.0, y) * step(y, 0.62);
	float fork = step(UV.x, 0.97 - 0.28 * (1.0 - abs(y / 0.62 - 0.5) * 2.0));
	float shade = 0.82 + 0.30 * cos(UV.x * 7.0 - t);
	float stripe = mix(1.0, 0.55, step(0.78, y / 0.62));
	COLOR = vec4(COLOR.rgb * shade * stripe, in_y * fork);
}
