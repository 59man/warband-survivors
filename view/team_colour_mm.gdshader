shader_type spatial;
// The MultiMesh shader of the units (Settings.multimesh_units, audit OPT-27; phase 10 Part 2 animation). One material per
// look and side: side_color (sRGB as given: the Compatibility renderer writes ALBEDO unconverted). Per instance, in
// INSTANCE_CUSTOM (half precision there, so whole numbers stay under 2048: a colour packed into one was lost and every
// side's cloth was black until 2026-12-22): r = the clip that fades out or moves the legs + 64 x its share
// + 1024 while the pointer is on his regiment, g = the tint
// step (0 to 4) + 8 while flashing + 16 x the wheels' turn in 128ths, b = the clip id (0 none) + 64 x the other clip's time
// in 32nds, negative while a shooter holds his side arm, a = the clip time in seconds (UnitRenderer._write). COLOR stays the model's vertex colour with the team mask in
// its alpha; UV, UV2 and CUSTOM0 (its UV2 and UV3 in Blender) are the part tags of the model (tools/blender/units.py).
uniform vec3 side_color = vec3(0.5);
uniform float tint_jitter = 0.06;
uniform vec3 point_color = vec3(0.0); // the light on the regiment under the pointer (UnitRenderer.set_pointed)
#include "res://view/unit_anim.gdshaderinc"

varying float shade; // the man's own brightness
varying float flash;
varying float pointed;
varying float flame;

void vertex() {
	int g = int(INSTANCE_CUSTOM.g + 0.5);
	shade = 1.0 + (float(g & 7) / 2.0 - 1.0) * tint_jitter;
	pointed = step(1023.5, INSTANCE_CUSTOM.r);
	flash = float((g >> 3) & 1);
	flame = flame_flicker(VERTEX, UV.y, MODEL_MATRIX[3].x * 3.7 + MODEL_MATRIX[3].z * 5.3);
	unit_anim(VERTEX, NORMAL, UV, UV2, CUSTOM0, abs(INSTANCE_CUSTOM.b), INSTANCE_CUSTOM.r - 1024.0 * pointed, INSTANCE_CUSTOM.a, float(g >> 4) / 128.0);
	if (gear_hidden(UV.y, INSTANCE_CUSTOM.b < 0.0)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec3 albedo = mix(COLOR.rgb, side_color, COLOR.a) * shade;
	ALBEDO = mix(albedo, vec3(1.0), flash * 0.18); // a hint only: the man's own flinch or block shows the hit
	ROUGHNESS = 0.8;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = side_color * rim * 0.35 * COLOR.a + albedo * flame * (1.8 + 0.5 * sin(TIME * 13.0 + albedo.r * 9.0)); // flames glow
	EMISSION += point_color * pointed * (0.35 + 0.65 * rim);
}
