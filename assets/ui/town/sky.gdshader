shader_type canvas_item;
render_mode unshaded;
// The sky over the painted town: a pale horizon, moving clouds, stars at night. `light` is the hour's colour.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 light = vec4(1.0);
uniform float cloud = 0.4;
uniform float night = 0.0;

float dots(vec2 p) {
	vec2 cell = floor(p);
	float r = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float d = length(fract(p) - 0.5 - (vec2(fract(r * 7.0), fract(r * 13.0)) - 0.5) * 0.6);
	return step(0.93, r) * smoothstep(0.12, 0.0, d) * (0.6 + 0.4 * sin(TIME * 2.0 + r * 40.0));
}

void fragment() {
	vec3 high = vec3(0.42, 0.47, 0.53), low = vec3(0.66, 0.67, 0.66);
	vec3 c = mix(high, low, smoothstep(0.0, 0.5, UV.y));
	vec2 p = vec2(UV.x * 1.6, UV.y * 1.9 / (1.15 - UV.y));
	float n = texture(noise, p * 0.55 + vec2(TIME * 0.0035, 0.0)).r * 0.65 + texture(noise, p * 1.4 + vec2(TIME * 0.006, 0.3)).r * 0.35;
	float k = smoothstep(0.72 - cloud * 0.5, 0.95 - cloud * 0.35, n + 0.12);
	c = mix(c, mix(vec3(0.52, 0.54, 0.57), vec3(0.84, 0.82, 0.79), n), k);
	c *= light.rgb;
	c += vec3(0.85, 0.9, 1.0) * dots(UV * vec2(170.0, 53.0)) * night * (1.0 - k) * smoothstep(0.6, 0.1, UV.y);
	COLOR = vec4(c, 1.0);
}
