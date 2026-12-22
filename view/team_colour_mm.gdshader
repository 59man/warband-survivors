shader_type spatial;
// The MultiMesh shader of the units (Settings.multimesh_units, audit OPT-27; phase 10 Part 2 animation). Per instance, in
// INSTANCE_CUSTOM: r = the side's colour packed as r * 65536 + g * 256 + b (each 0 to 255; sRGB as given: the Compatibility
// renderer writes ALBEDO unconverted), g = the tint, plus 2.0 while flashing, b = the clip id (0 none), a = the clip time in
// seconds (UnitRenderer._write). COLOR stays the model's vertex colour with the team mask in its alpha; UV and UV2 are
// the part tags of the model (tools/blender/units.py). One material serves every side.
#include "res://view/unit_anim.gdshaderinc"

varying vec4 unit;
varying float flame;

void vertex() {
	float packed = INSTANCE_CUSTOM.r;
	float r = floor(packed / 65536.0);
	float g = floor((packed - r * 65536.0) / 256.0);
	float b = packed - r * 65536.0 - g * 256.0;
	unit = vec4(vec3(r, g, b) / 255.0, INSTANCE_CUSTOM.g);
	flame = flame_flicker(VERTEX, UV.y, MODEL_MATRIX[3].x * 3.7 + MODEL_MATRIX[3].z * 5.3);
	unit_anim(VERTEX, NORMAL, UV, UV2, INSTANCE_CUSTOM.b, INSTANCE_CUSTOM.a);
}

void fragment() {
	float flash = step(1.5, unit.a);
	float tint = unit.a - 2.0 * flash;
	vec3 albedo = mix(COLOR.rgb, unit.rgb, COLOR.a) * tint;
	ALBEDO = mix(albedo, vec3(1.0), flash * 0.55); // like the white overlay of the single-node path
	ROUGHNESS = 0.8;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = unit.rgb * rim * 0.35 * COLOR.a + albedo * flame * (1.8 + 0.5 * sin(TIME * 13.0 + albedo.r * 9.0)); // flames glow
}
