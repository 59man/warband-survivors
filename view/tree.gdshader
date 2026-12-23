// A tree of the battlefield (BattleView._join with see_through): flat and matte like the other props, but what stands between the
// camera and `hero` (the Captain the camera follows) thins out to a sparse dot pattern, so that he and the fight round him
// stay in sight in a forest. What stands between him and the sun casts as thin a shadow, or they would stand in the dark.
shader_type spatial;

uniform vec3 albedo : source_color = vec3(0.5);
uniform vec3 hero = vec3(0.0); // world position
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0); // unit length
uniform float radius = 0.0; // metres round the hero kept clear; 0: every tree is whole
const float LEFT = 0.03; // share of the dots left in the middle (at 0.12 they speckled the men)

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (radius > 0.0) {
		float off = radius; // metres from the line that must stay clear
		if (IN_SHADOW_PASS) {
			off = length(cross(at - hero, to_sun));
		} else {
			vec3 line = hero - CAMERA_POSITION_WORLD;
			float along = dot(at - CAMERA_POSITION_WORLD, line) / dot(line, line); // 0 at the camera, 1 at the hero
			if (along > 0.0 && along < 1.0) {
				off = distance(at, CAMERA_POSITION_WORLD + line * along) / along; // a cone: the same width on screen all the way
			}
		}
		float dots = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (dots > mix(LEFT, 1.0, smoothstep(radius * 0.6, radius, off))) {
			discard;
		}
	}
	ALBEDO = albedo * COLOR.rgb;
	ROUGHNESS = 1.0;
}
