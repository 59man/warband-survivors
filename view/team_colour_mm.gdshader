shader_type spatial;
// The MultiMesh twin of team_colour.gdshader (Settings.multimesh_units, audit OPT-27): the side colour, the tint and the hit
// flash come per instance in INSTANCE_CUSTOM (rgb = the side's colour as given (sRGB: the Compatibility renderer writes ALBEDO unconverted, like team_colour.gdshader), a = the tint, plus 2.0 while flashing)
// because one material serves every side. COLOR stays the model's vertex colour with the team mask in its alpha.
varying vec4 unit;

void vertex() {
	unit = INSTANCE_CUSTOM;
}

void fragment() {
	float flash = step(1.5, unit.a);
	float tint = unit.a - 2.0 * flash;
	vec3 albedo = mix(COLOR.rgb, unit.rgb, COLOR.a) * tint;
	ALBEDO = mix(albedo, vec3(1.0), flash * 0.55); // like the white overlay of the single-node path
	ROUGHNESS = 0.8;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = unit.rgb * rim * 0.35 * COLOR.a;
}
