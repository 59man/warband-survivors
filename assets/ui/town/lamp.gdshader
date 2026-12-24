shader_type canvas_item;
render_mode blend_add, unshaded;
// The light a layer's own fires and windows throw, faded out at the edge of its cut-out so no straight edge shows.
void fragment() {
	vec2 px = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 edge = min(UV, 1.0 - UV) * px;
	vec3 c = COLOR.rgb;
	COLOR = vec4(c * smoothstep(0.0, 26.0, min(edge.x, edge.y)), 1.0);
}
