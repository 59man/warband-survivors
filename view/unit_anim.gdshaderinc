// Clips swung in the vertex shader (phase 10 Part 2, GameData.ANIM, UnitRenderer.anim_tables). The model's vertices carry a
// part id (UV.x, GameData.PARTS) and the part's joint (UV2 = pivot height, pivot depth, model space: Y up, +Z forward). A part
// turns about the axis through the joint parallel to X; forward is positive. clip_tex holds the clip table: texel (part, clip)
// = (amplitude in degrees, phase in turns, cycles per clip, slide in metres), texel (CLIP_PARTS, clip) = (length in s, 1 = loops, lean in degrees),
// texel (CLIP_PARTS + 1, clip) = (bob, the rise of the whole model in metres, bob cycles per clip, bob phase in turns). The clip time t also carries a
// wheel's roll: t = seconds + ROLL_STEP x floor(turns x ROLL_STEPS) (UnitRenderer._write), so a wheel keeps its angle while
// the clip changes; the WHEEL part turns by it about its hub.
uniform sampler2D clip_tex : filter_nearest, repeat_disable;
const int CLIP_PARTS = 12;
const int WHEEL_PART = 11;
const float ROLL_STEP = 16.0;
const float ROLL_STEPS = 256.0;

// Turns p (and its normal n) about the X axis through (y = py, z = pz) by a radians; a > 0 tips the top towards +Z.
void turn_x(inout vec3 p, inout vec3 n, float py, float pz, float a) {
	float c = cos(a);
	float s = sin(a);
	vec2 r = p.yz - vec2(py, pz);
	p.yz = vec2(r.x * c - r.y * s, r.x * s + r.y * c) + vec2(py, pz);
	n.yz = vec2(n.y * c - n.z * s, n.y * s + n.z * c);
}

// Flames (UV.y > 0.5 marks a flame vertex: UV.y = 1 + the height of the flame's base in the model, tools/blender/units.py
// Model.flame): they flicker whatever clip plays (even none): the tip stretches and sways about the base, by real time
// and a seed per instance (its place on the ground), so a regiment's torches do not beat together. Applied before
// unit_anim, so a flame on a pole still follows the arm. Returns 1 for a flame vertex (the fragment makes it glow).
float flame_flicker(inout vec3 p, float flag, float seed) {
	if (flag < 0.5) {
		return 0.0;
	}
	float k = max(p.y - (flag - 1.0), 0.0); // height above the base
	float tt = TIME * 9.0 + seed;
	float lick = sin(tt) * 0.5 + sin(tt * 1.7 + 1.3) * 0.3 + sin(tt * 2.9 + 0.4) * 0.2;
	p.y += k * 0.35 * lick;
	p.x += k * 0.40 * sin(tt * 0.8 + 2.0);
	p.z += k * 0.40 * sin(tt * 1.1);
	return 1.0;
}

void unit_anim(inout vec3 p, inout vec3 n, vec2 part_tag, vec2 pivot, float clip, float t) {
	int id = int(clip + 0.5);
	if (id <= 0) {
		return;
	}
	float roll_k = floor(t / ROLL_STEP);
	float roll = roll_k / ROLL_STEPS;
	t -= roll_k * ROLL_STEP;
	vec4 info = texelFetch(clip_tex, ivec2(CLIP_PARTS, id), 0);
	bool loops = info.y > 0.5;
	float u = loops ? fract(t / info.x) : clamp(t / info.x, 0.0, 1.0);
	int part = int(part_tag.x + 0.5);
	if (part == WHEEL_PART) {
		turn_x(p, n, pivot.x, pivot.y, 6.2831853 * roll);
	} else if (part > 0 && part < CLIP_PARTS) {
		vec4 w = texelFetch(clip_tex, ivec2(part, id), 0);
		if (w.x != 0.0) {
			float sw = sin(6.2831853 * (u * w.z + w.y));
			turn_x(p, n, pivot.x, pivot.y, -radians(w.x * sw));
			p.z += w.w * sw; // and slides forward by w.w metres at the same beat (a ram on its chains)
		}
	}
	if (info.z != 0.0) { // the whole body tips about its feet: held in a loop, a hump in a one-shot clip
		turn_x(p, n, 0.0, 0.0, radians(info.z * (loops ? 1.0 : sin(3.1415927 * u))));
	}
	vec4 bob = texelFetch(clip_tex, ivec2(CLIP_PARTS + 1, id), 0);
	if (bob.x != 0.0) { // the whole model rises and falls
		p.y += bob.x * (0.5 + 0.5 * sin(6.2831853 * (u * bob.y + bob.z)));
	}
}
