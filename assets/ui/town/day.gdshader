shader_type canvas_item;
render_mode unshaded;
// A layer by daylight. Its shadow on the ground is black with some alpha; where the shadows of several layers lie on one
// another they would add up to a black hole, so each is drawn lighter.
void fragment() {
	float solid = max(smoothstep(0.0, 0.05, max(COLOR.r, max(COLOR.g, COLOR.b))), step(0.97, COLOR.a));
	COLOR.a *= mix(0.62, 1.0, solid);
}
