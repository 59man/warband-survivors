shader_type spatial;
// The ring round a town's main square (SquareMark): the holder's colour, filled clockwise from the north by the attacker's
// while he alone stands in it, flashing pale while both stand there. The mesh is a flat square, UV over it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 holder : source_color;
uniform vec3 taker : source_color;
uniform float fill = 0.0;
uniform bool contested = false;
uniform float radius = 10.0; // metres to the ring's outer edge: the edge of the square that counts
uniform float size = 24.0; // metres the mesh is wide
uniform float band = 0.9; // metres the ring is thick

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float d = length(p);
	float edge = fwidth(d);
	float ring = smoothstep(radius - band - edge, radius - band + edge, d) * (1.0 - smoothstep(radius - edge, radius + edge, d));
	float turn = fract(atan(p.x, -p.y) / TAU);
	vec3 c = turn < fill ? taker : holder;
	float wash = (1.0 - smoothstep(radius - band, radius, d)) * (turn < fill ? 0.2 : 0.06);
	if (contested) {
		c = mix(c, vec3(1.0, 0.86, 0.5), 0.5 + 0.5 * sin(TIME * 9.0));
	}
	ALBEDO = c;
	ALPHA = max(ring * 0.85, wash);
}
