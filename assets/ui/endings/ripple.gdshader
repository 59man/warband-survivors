shader_type canvas_item;
// The cloth of a standard (ui/war_banner.gd) in a light wind: it hangs still at the bar and stirs more the lower down.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float fall = UV.y * UV.y;
	float wave = sin(UV.y * 8.0 - TIME * 3.0 + UV.x * 6.0);
	vec2 uv = UV + vec2(wave * 0.018, sin(UV.x * 11.0 - TIME * 2.2) * 0.008) * fall;
	vec4 c = texture(TEXTURE, uv);
	COLOR = vec4(c.rgb * (1.0 + 0.16 * wave * fall), c.a) * tint;
}
