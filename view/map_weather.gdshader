// One region's weather on the campaign map (view/map_view.gd set_weather, phase 10 Part 3 Task 4): a flat sheet above the
// land, tinted by `tint` (alpha = strength) with soft edges so neighbouring regions blend, and a slow drift of thick and thin.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.2, 0.22, 0.26, 0.3);
uniform sampler2D noise : filter_linear_mipmap, repeat_enable; // the land's own (MapView._get_noise): frays the bank's outline
uniform float drift = 0.6; // how much the thick and thin patches move the strength

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// a round bank with a frayed outline: a square sheet read as a broken picture
	float fray = texture(noise, wpos * 0.0011).r - 0.5 + (texture(noise, wpos * 0.004).g - 0.5) * 0.5;
	float soft = 1.0 - smoothstep(0.3, 1.0, length(UV * 2.0 - 1.0) + fray * 0.7);
	float wave = 0.5 + 0.5 * sin(wpos.x * 0.021 + TIME * 0.15) * sin(wpos.y * 0.017 - TIME * 0.11);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * soft * mix(1.0, 0.5 + wave, drift);
}
