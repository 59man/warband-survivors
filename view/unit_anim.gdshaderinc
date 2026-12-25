// Clips played in the vertex shader (phase 10 Part 2, GameData.ANIM, UnitRenderer.anim_tables). The model's vertices carry a
// part id (UV.x, GameData.PARTS) and the part's joint (UV2 = pivot height, pivot depth, model space: Y up, +Z forward).
// clip_tex holds the clips as sampled poses: CLIP_ROWS rows per clip, CLIP_FRAMES + 1 columns from the clip's start to its
// end. Row 0 = (length in s, 1 = loops, hip height in m, height of the fist that leads a weapon in ARMS: a taller model moves it further); row 1 to 11 = that part's pose (pitch in degrees, forward
// positive; sweep in degrees, across the body from the right positive; slide forward in m; bend of the knee in degrees);
// row 24 = the body (lean of the whole model about its feet, twist and bow of what is above the hips, rise in m).
// A part id over 15 is 16 x a kind + the part it goes with (Model.loose): row 11 + kind moves it first: 12 the middle of a
// bowstring and 13 what leaves at a shot (metres up, across to the left, forward; over 0.5 = gone), 14 a forearm and 15 the upper
// arm of an arm with an elbow (each a quaternion), 16 a weapon in both hands or a spear (a quaternion about the right fist, which row 20
// moves), 17 and 18 the left arm's halves, 19 a flail's chain and ball (a quaternion about the end of the handle, which goes with 16; the
// fist is the vertex's shoulder); 22 the arrow or bolt a hand fetches (a quaternion about the fist, row 23 moves it; 1 in its w = seen). A string and a load on
// part 0 go with a led weapon: a crossbow. These belong to the trunk (part 0): no arm row touches them, so no gait swings a hand off the shaft. grip (CUSTOM0, only some models have it) = a joint of its own (x, height, depth;
// height 0 = none): the elbow, or the fist a weapon hangs from, which goes where row 20 puts the hand (metres up, left, forward) and
// turns by row 21 (pitch, sweep) alone, whatever the arm and the trunk do: a sling, a javelin. grip.w = 2 + the depth of the axis a
// centaur's upper body turns about, -1 on its horse half, 10 + the shoulder's x on an arm with an elbow.
// Every number per man must stay under 2048: the Compatibility renderer keeps INSTANCE_CUSTOM in half precision, exact for
// whole numbers up to there. code = clip + 64 x the other clip's time in 32nds; blend = other clip + 64 x k. k 0 to 14: the
// other clip fades out (k / 14 is its share); k 15: the other clip is a gait and moves the legs, while the first moves the
// rest. roll = a wheel's turn, 0 to 1: the WHEEL part turns by it about its hub.
uniform sampler2D clip_tex : filter_nearest, repeat_disable;
uniform int clip_page = 0; // GameData.clip_page: added to the 6-bit clip ids of this model's rig
const int CLIP_ROWS = 25;
const int BODY_ROW = 24;
const int SPARE_AT_ROW = 23;
const int WEAPON_ROW = 21;
const int HAND_ROW = 20;
const int POLE_ROW = 16;
const int LOAD_KIND = 2;
const int FORE_KIND = 3;
const int UPPER_KIND = 4;
const int POLE_KIND = 5;
const int FORE_L_KIND = 6;
const int UPPER_L_KIND = 7;
const int BALL_KIND = 8;
const int SPARE_KIND = 9;
const int SPARE_ROW = 22;
const float CLIP_FRAMES = 32.0;
const int WHEEL_PART = 11;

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

// The two sets of arms of a shooter (UV.y .25 = bow or crossbow, .4 = side arm; tools/blender/units.py Model.gear): true for a
// vertex of the set he does not use now, which the caller folds into one point.
bool gear_hidden(float flag, bool armed) {
	return flag > 0.2 && flag < 0.5 && (flag > 0.32) != armed;
}

// Turns p and n about the vertical axis at depth pz; a > 0 brings the model's right side forward.
void turn_y(inout vec3 p, inout vec3 n, float pz, float a) {
	float c = cos(a);
	float s = sin(a);
	vec2 r = vec2(p.x, p.z - pz);
	p.xz = vec2(r.x * c + r.y * s, r.y * c - r.x * s + pz);
	n.xz = vec2(n.x * c + n.z * s, n.z * c - n.x * s);
}

// v turned by the quaternion q (any length).
vec3 turned(vec3 v, vec4 q) {
	q = normalize(q);
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

// Row `row` of clip `id` at u = 0 to 1 along it.
vec4 clip_at(int id, int row, float u) {
	float f = u * CLIP_FRAMES;
	int k = min(int(f), int(CLIP_FRAMES) - 1);
	int y = id * CLIP_ROWS + row;
	return mix(texelFetch(clip_tex, ivec2(k, y), 0), texelFetch(clip_tex, ivec2(k + 1, y), 0), f - float(k));
}

void unit_anim(inout vec3 p, inout vec3 n, vec2 part_tag, vec2 pivot, vec4 grip, float code, float blend, float t, float roll) {
	int c = int(code + 0.5);
	int id = c & 63;
	if (id == 0) {
		return;
	}
	int b = int(blend + 0.5);
	int other = b & 63;
	id += clip_page;
	other += other > 0 ? clip_page : 0;
	int k = b >> 6;
	float other_u = float(c >> 6) / 32.0;
	int part = int(part_tag.x + 0.5);
	int kind = part >> 4;
	part &= 15;
	if (part == WHEEL_PART) {
		turn_x(p, n, pivot.x, pivot.y, 6.2831853 * roll);
	}
	vec4 info = texelFetch(clip_tex, ivec2(0, id * CLIP_ROWS), 0);
	float u = info.y > 0.5 ? fract(t / info.x) : clamp(t / info.x, 0.0, 1.0);
	bool leg = part == 1 || part == 2 || (part >= 5 && part <= 8);
	bool limb = part > 0 && part < WHEEL_PART;
	vec4 w = limb ? clip_at(id, part, u) : vec4(0.0);
	vec4 body = clip_at(id, BODY_ROW, u);
	bool led = part == 0 && grip.y > 0.0 && (kind == 1 || kind == LOAD_KIND);
	bool hung = grip.y > 0.0 && kind < FORE_KIND && !led;
	int own_row = kind == SPARE_KIND ? SPARE_ROW : 11 + kind;
	vec4 own = kind > 0 ? clip_at(id, own_row, u) : vec4(0.0);
	vec4 weapon = hung ? clip_at(id, WEAPON_ROW, u) : vec4(0.0);
	vec4 hand = hung ? clip_at(id, HAND_ROW, u) : vec4(0.0);
	bool fore = kind == FORE_KIND || kind == FORE_L_KIND;
	bool pole = kind == POLE_KIND || kind == BALL_KIND || led;
	int lead = kind == BALL_KIND || led ? POLE_ROW : 12 + kind; // the row that moves this part's joint: a forearm's upper arm, a ball's handle
	vec4 upper = fore || kind == BALL_KIND || led ? clip_at(id, lead, u) : vec4(0.0);
	if (pole) {
		hand = clip_at(id, HAND_ROW, u) * (info.w > 0.0 ? (kind == BALL_KIND ? pivot.x : grip.y) / info.w : 1.0);
	}
	if (other > 0 && k > 0) {
		vec4 ob = clip_at(other, BODY_ROW, other_u);
		if (k == 15) { // the gait goes on under a blow
			if (leg) {
				w = clip_at(other, part, other_u);
			}
			body.x += ob.x;
			body.w = ob.w;
		} else {
			float share = float(k) / 14.0;
			if (limb) {
				w = mix(w, clip_at(other, part, other_u), share);
			}
			body = mix(body, ob, share);
			if (kind > 0) {
				own = mix(own, clip_at(other, own_row, other_u), share);
			}
			if (hung) {
				weapon = mix(weapon, clip_at(other, WEAPON_ROW, other_u), share);
			}
			if (hung || pole) {
				hand = mix(hand, clip_at(other, HAND_ROW, other_u), share);
			}
			if (fore || kind == BALL_KIND || led) {
				upper = mix(upper, clip_at(other, lead, other_u), share);
			}
		}
	}
	vec3 away = vec3(0.0); // from the fist to a point of what hangs in it
	vec3 away_n = n;
	if (kind == SPARE_KIND) {
		vec4 at = clip_at(id, SPARE_AT_ROW, u);
		if (at.w < 0.5) {
			p = vec3(0.0);
			return;
		}
		p = grip.xyz + at.yxz + turned(p - grip.xyz, own);
		n = turned(n, own);
	} else if (kind == POLE_KIND) {
		p = grip.xyz + hand.yxz + turned(p - grip.xyz, own);
		n = turned(n, own);
	} else if (kind == BALL_KIND) {
		vec3 fist = vec3(grip.w - 10.0, pivot);
		p = fist + hand.yxz + turned(grip.xyz - fist, upper) + turned(p - grip.xyz, own);
		n = turned(n, own);
	} else if (kind >= FORE_KIND) {
		vec3 shoulder = vec3(grip.w - 10.0, pivot);
		p = !fore ? shoulder + turned(p - shoulder, own) : shoulder + turned(grip.xyz - shoulder, upper) + turned(p - grip.xyz, own);
		n = turned(n, own);
	} else if (kind > 0) {
		if (kind == LOAD_KIND && own.w > 0.5) {
			p = vec3(0.0);
			return;
		}
		p += own.yxz;
		if (led) {
			p = grip.xyz + hand.yxz + turned(p - grip.xyz, upper);
			n = turned(n, upper);
		}
	}
	if (hung) {
		away = p - grip.xyz;
		turn_x(away, away_n, 0.0, 0.0, -radians(weapon.x));
		turn_y(away, away_n, 0.0, radians(weapon.y));
		p = grip.xyz + hand.yxz;
	}
	if (limb) {
		if (leg && w.w != 0.0) { // the knee, half way down: the shin folds back
			float knee = pivot.x * 0.5;
			turn_x(p, n, knee, pivot.y, radians(w.w) * (1.0 - smoothstep(knee - 0.05, knee + 0.05, p.y)));
		}
		turn_x(p, n, pivot.x, pivot.y, -radians(w.x));
		turn_y(p, n, pivot.y, radians(w.y));
		p.z += w.z;
	}
	if (!leg && part != 9 && part != WHEEL_PART) { // the arms follow the trunk whole, the trunk itself from the hips up
		float up = grip.w < -0.5 ? 0.0 : part == 0 && kind < FORE_KIND ? smoothstep(info.z * 0.85, info.z * 1.3, p.y) : 1.0;
		float axis = kind == BALL_KIND ? 0.0 : grip.w > 5.0 ? pivot.y : grip.w > 1.5 ? grip.w - 2.0 : 0.0;
		turn_y(p, n, axis, radians(body.y) * up);
		turn_x(p, n, info.z, axis, radians(body.z) * up);
	}
	if (hung) {
		p += away;
		n = away_n;
	}
	turn_x(p, n, 0.0, 0.0, radians(body.x));
	p.y += body.w;
}
