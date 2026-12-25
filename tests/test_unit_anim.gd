extends RefCounted
## Phase 10 Part 2 Tasks 2 to 4 (Task 3: riders, beasts, giants; Task 4: engines): the clip a man plays (UnitRenderer.clip_of, _advance), the rig and attack clip of a troop, the
## colour packed into one float, the clip table the shader reads. Needs the tree.

const DT := 1.0 / 60.0
const STEP := 1.0 / 30.0

var tree: SceneTree
var r: UnitRenderer


func needs_tree() -> bool:
	return true


func setup() -> void:
	r = UnitRenderer.new()
	r.multimesh = true
	tree.root.add_child(r)
	r.setup([Color.BLUE, Color.RED] as Array[Color])


func teardown() -> void:
	r.free()


func unit(id: int, key: String, pos: Vector2) -> SimUnit:
	return SimUnit.from_data(key, 0, pos, id)


func frame(us: Array[SimUnit], step: int) -> void:
	r.sync(us, 1.0, DT, step * STEP)


## Moves `u` by `speed` metres per second along x for `steps` sim steps (two frames each) and returns the next step number.
func march(u: SimUnit, speed: float, steps: int, from: int) -> int:
	var us: Array[SimUnit] = [u]
	for i in steps:
		u.pos.x += speed * STEP
		frame(us, from + i)
		frame(us, from + i)
	return from + steps


func clip_name(id: int) -> String:
	for k: String in GameData.ANIM:
		if GameData.ANIM[k].id == id:
			var tail := k.get_slice("_", k.get_slice_count("_") - 1)
			return k.trim_suffix("_" + tail) if tail.is_valid_int() else k # strike_2 is a strike
	return "none"


func test_clip_of_motion() -> void:
	var u := unit(1, "swordsman", Vector2(5, 5))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	frame(us, 1)
	T.eq(clip_name(r.clip_of(r._slots[1])), "idle", "standing")
	var step := march(u, u.speed * GameData.WALK_MULT, 10, 2)
	T.eq(clip_name(r.clip_of(r._slots[1])), "walk", "at a walking pace")
	step = march(u, u.speed, 10, step)
	T.eq(clip_name(r.clip_of(r._slots[1])), "run", "at full speed")
	r._slots[1].climb_y = 3.0
	T.eq(clip_name(r.clip_of(r._slots[1])), "climb", "on a ladder")


func test_one_shot_plays_then_ends_and_the_target_flinches() -> void:
	var a := unit(1, "spearman", Vector2(0, 0))
	var t := unit(2, "archer", Vector2(1, 0))
	var us: Array[SimUnit] = [a, t]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 1, target = 2 })
	frame(us, 1)
	T.eq(clip_name(r.clip_of(r._slots[1])), "thrust", "a spearman thrusts")
	T.eq(clip_name(r.clip_of(r._slots[2])), "flinch", "the target flinches")
	T.ok(r._slots[1].clip_t > 0.0, "the clip runs")
	for i in 50:
		frame(us, 2 + i)
	T.eq(clip_name(r.clip_of(r._slots[1])), "guard", "the blow ended, he stands ready")
	T.eq(clip_name(r.clip_of(r._slots[2])), "idle", "the flinch ended")


func test_a_mage_casts_on_a_spell_event() -> void:
	var m := unit(1, "lamp_sister", Vector2(0, 0))
	var us: Array[SimUnit] = [m]
	frame(us, 0)
	r.play({ kind = "spell", caster = 1 })
	frame(us, 1)
	T.eq(clip_name(r.clip_of(r._slots[1])), "cast", "a mage casts")


func test_walk_keeps_pace_with_the_ground() -> void:
	var u := unit(1, "swordsman", Vector2(5, 5))
	var step := march(u, u.speed * GameData.WALK_MULT, 4, 0)
	var t0: float = r._slots[1].clip_t
	march(u, u.speed * GameData.WALK_MULT, 15, step)
	var a: Dictionary = GameData.ANIM.walk
	var loops: float = u.speed * GameData.WALK_MULT / a.stride
	var moved: float = fposmod(r._slots[1].clip_t - t0, a.length)
	T.near(
		moved,
		fposmod(loops * a.length * 0.5, a.length),
		0.1,
		"half a second of walking advances the loop by its stride share",
	)


func test_band_is_out_of_step() -> void:
	var us: Array[SimUnit] = []
	for i in 6:
		us.append(unit(i, "swordsman", Vector2(i, 0)))
	frame(us, 0)
	frame(us, 1)
	var offsets := { }
	for g in r.get_children():
		if g is MultiMeshInstance3D:
			var buf: PackedFloat32Array = g.multimesh.buffer
			for k in g.multimesh.visible_instance_count:
				offsets[snappedf(buf[k * UnitRenderer.MM_STRIDE + 19], 0.001)] = true
	T.ok(
		offsets.size() >= 4,
		"men of one band stand at different points of the idle loop: %d" % offsets.size(),
	)


## The Compatibility renderer keeps the per-instance numbers in half precision: whole numbers are exact only up to 2048.
func test_instance_numbers_survive_half_precision() -> void:
	var u := unit(1, "knight", Vector2(5, 5))
	var m := unit(2, "ram", Vector2(5, 20))
	var us: Array[SimUnit] = [u, m]
	for i in 60:
		if i % 9 == 0:
			r.play({ kind = "hit", attacker = 1, target = -1 })
		u.pos.x += u.speed * STEP
		m.pos.x += m.speed * STEP
		frame(us, i)
		for g: UnitRenderer.Group in r._groups.values():
			for at in g.n:
				for c in 3:
					var v: float = g.mm.buffer[at * UnitRenderer.MM_STRIDE + 16 + c]
					T.ok(
						v >= 0.0 and v < 2048.0 and v == floorf(v),
						"a whole number under 2048: %s" % v,
					)


func test_rig_and_attack_clip_defaults() -> void:
	var want := {
		archer = ["man", "shoot"],
		crossbowman = ["man", "crossbow"],
		spearman = ["man", "thrust"],
		swordsman = ["man", "strike"],
		hunter = ["man", "shoot"],
		slinger = ["man", "throw"],
		lamp_sister = ["man", "cast"],
		rider = ["rider", "thrust"],
		squire = ["rider", "thrust"],
		barrow_rider = ["rider", "thrust"],
		doom_rider = ["rider", "thrust"],
		outrider = ["rider", "strike"],
		mangonel = ["engine", "fire"],
		ram = ["engine", "ram"],
		knight = ["rider", "thrust"],
		charger = ["beast", "strike"],
		rock_thrower = ["giant", "throw"],
		colossus = ["giant", "strike"],
		brood_chief = ["rider", "thrust"],
	}
	for k: String in want:
		T.eq(GameData.rig_of(k), want[k][0], "rig of " + k)
		T.eq(GameData.attack_clip_of(k), want[k][1], "attack clip of " + k)
	for k: String in GameData.UNITS:
		var c := GameData.attack_clip_of(k)
		T.ok(
			c == "" or GameData.clip_for(GameData.rig_of(k), c) != "",
			"%s names a clip that exists: %s" % [k, c],
		)


func test_clip_table_is_consistent() -> void:
	var ids := { }
	for k: String in GameData.ANIM:
		var a: Dictionary = GameData.ANIM[k]
		T.ok(
			a.id > 0 and a.id < GameData.ANIM_MAX_CLIPS and not ids.has(a.id),
			"%s has its own id" % k,
		)
		T.eq(a.id - a.id % GameData.CLIP_PAGE, GameData.clip_page(a.rig), "%s is on its rig's page" % k)
		T.ok(a.id % GameData.CLIP_PAGE > 0, "%s: 0 on a page means no clip" % k)
		ids[a.id] = true
		for p: String in a.swings:
			T.ok(GameData.PARTS.has(p), "%s swings a known part: %s" % [k, p])
	var tex: ImageTexture = r.anim_tables().texture
	T.eq(
		tex.get_size(),
		Vector2(UnitRenderer.CLIP_FRAMES + 1, GameData.ANIM_MAX_CLIPS * UnitRenderer.CLIP_ROWS),
		"table size",
	)
	var walk := tex.get_image().get_pixel(
		UnitRenderer.CLIP_FRAMES / 4,
		GameData.ANIM.walk.id * UnitRenderer.CLIP_ROWS + GameData.PARTS.leg_l,
	)
	T.near(
		walk.r,
		32.0 + GameData.ANIM.walk.keys.leg_l[0][1],
		0.001,
		"a quarter into the walk the left leg is all the way forward",
	)


## The clip `u` draws now, by name.
func now(id: int) -> String:
	return clip_name(r.clip_of(r._slots[id]))


func test_a_rider_picks_its_gait_by_speed() -> void:
	for key in ["squire", "charger", "brood_chief"]:
		var u := unit(1, key, Vector2(5, 5))
		var us: Array[SimUnit] = [u]
		frame(us, 0)
		frame(us, 1)
		T.eq(now(1), "mount_idle", key + " stands")
		var step := march(u, u.speed * GameData.WALK_MULT * 0.3, 10, 2)
		T.eq(now(1), "mount_walk", key + " walks")
		step = march(u, u.speed * 0.5, 10, step)
		T.eq(now(1), "trot", key + " trots")
		step = march(u, u.speed, 10, step)
		T.eq(now(1), "gallop", key + " gallops")
		r._slots.erase(1)


func test_mounts_have_mount_legs_and_a_rig_with_gaits() -> void:
	var parts = load("res://tests/test_unit_parts.gd").new()
	var seen := 0
	for k: String in GameData.UNITS:
		var rig := GameData.rig_of(k)
		if rig not in ["rider", "beast"]:
			continue
		seen += 1
		var ids: Dictionary = parts \
				._parts_of("res://assets/models/%s_ss.glb" % GameData.model_of(k)) \
				.ids
		for p in [5, 6, 7, 8]:
			T.ok(ids.has(p), "%s (%s) has the mount leg %d" % [k, rig, p])
		if rig == "beast":
			T.ok(not ids.has(3) and not ids.has(4), k + " has no rider's arms")
		T.ok(GameData.GAITS.has(rig), rig + " has gaits")
	T.ok(seen >= 12, "riders, centaurs and beasts: %d" % seen)
	for k in ["charger", "ghoul_hound", "war_hound"]:
		T.eq(GameData.rig_of(k), "beast", k)
	for k in [
		"centaur",
		"centaur_lancer",
		"centaur_bow",
		"stampede_lord",
		"brood_chief",
		"knight",
		"squire",
	]:
		T.eq(GameData.rig_of(k), "rider", k)


func test_a_rider_strikes_thrusts_and_the_horse_flinches() -> void:
	var a := unit(1, "knight", Vector2(0, 0))
	var b := unit(2, "charger", Vector2(1, 0))
	var c := unit(3, "colossus", Vector2(4, 0))
	var us: Array[SimUnit] = [a, b, c]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 1, target = 2 })
	r.play({ kind = "hit", attacker = 3, target = 1 })
	frame(us, 1)
	T.eq(
		now(1),
		"rider_thrust",
		"a knight thrusts his lance and is not interrupted by the blow he takes",
	)
	T.eq(now(2), "beast_flinch", "a horse flinches")
	T.eq(now(3), "giant_strike", "a giant strikes with both hands")
	for i in 40:
		frame(us, 2 + i)
	T.eq(now(1), "mount_idle", "and stands again")
	r.play({ kind = "hit", attacker = 1, target = 3 })
	frame(us, 50)
	T.eq(now(1), "rider_thrust", "a knight thrusts his lance")


func test_giants_walk_heavy_and_a_rock_thrower_throws() -> void:
	var g := unit(1, "colossus", Vector2(5, 5))
	var t := unit(2, "rock_thrower", Vector2(40, 5))
	var us: Array[SimUnit] = [g, t]
	frame(us, 0)
	frame(us, 1)
	T.eq(now(1), "giant_idle", "a giant stands")
	var step := 2
	for i in 10:
		g.pos.x += g.speed * 0.8 / 30.0
		frame(us, step)
		frame(us, step)
		step += 1
	T.eq(now(1), "giant_walk", "a giant walks")
	r.play({ kind = "hit", attacker = 2, target = -1, ranged = true })
	frame(us, step)
	T.eq(now(2), "giant_throw", "the rock thrower throws with its engine arm")
	T.ok(GameData.ANIM.giant_throw.keys.has("engine_arm"), "the throw swings part 10")


func test_an_engine_fires_then_winds_back() -> void:
	var m := unit(1, "mangonel", Vector2(5, 5))
	var us: Array[SimUnit] = [m]
	frame(us, 0)
	frame(us, 1)
	T.eq(now(1), "engine_idle", "an engine stands")
	r.play({ kind = "hit", attacker = 1, target = -1, ranged = true })
	frame(us, 2)
	T.eq(now(1), "engine_fire", "the arm is flung")
	var step := 3
	for i in 36: # 0.6 s: the fling (0.4 s) is over
		frame(us, step)
		step += 1
	T.eq(now(1), "engine_wind", "and winds back")
	for i in 480: # 8 s of the attack time
		frame(us, step)
		step += 1
	T.eq(now(1), "engine_idle", "then waits cocked")


func test_wheels_turn_only_with_the_ground_covered() -> void:
	var m := unit(1, "ram", Vector2(5, 5))
	var us: Array[SimUnit] = [m]
	frame(us, 0)
	frame(us, 1)
	var s: UnitRenderer.Slot = r._slots[1]
	T.near(s.roll, 0.0, 0.0001, "no roll while it stands")
	var step := march(m, m.speed, 30, 2)
	T.eq(now(1), "engine_push", "the crew push")
	var moved := m.speed * 1.0
	T.near(
		s.roll,
		fposmod(moved / GameData.WHEEL_CIRCUMFERENCE, 1.0),
		0.05,
		"a wheel turns by the ground covered",
	)
	var before := s.roll
	for i in 10:
		frame(us, step + i)
	T.near(s.roll, before, 0.0001, "and stops with the engine")
	T.eq(now(1), "engine_idle", "the crew stop")


func test_a_ram_swings_on_a_gate_hit() -> void:
	var m := unit(1, "ram", Vector2(5, 5))
	var us: Array[SimUnit] = [m]
	frame(us, 0)
	r.play({ kind = "gate_hit", attacker = 1 })
	frame(us, 1)
	T.eq(now(1), "engine_ram", "the beam swings")
	T.ok(GameData.ANIM.engine_ram.swings.has("engine_arm"), "it swings part 10 (the beam on its chains)")
	for i in 60:
		frame(us, 2 + i)
	T.eq(now(1), "engine_idle", "and rests")


func test_every_clip_names_the_rig_that_has_it() -> void:
	for rig: String in GameData.GAITS:
		for g: Array in GameData.GAITS[rig]:
			T.ok(GameData.ANIM.has(g[1]), "%s gait %s exists" % [rig, g[1]])
			T.eq(
				GameData.ANIM[g[1]].rig,
				"mount" if rig in ["rider", "beast"] else rig,
				"%s gait %s is of the rig" % [rig, g[1]],
			)
	for k: String in GameData.ANIM:
		var a: Dictionary = GameData.ANIM[k]
		if a.has("then"):
			T.ok(GameData.ANIM.has(a.then), k + " is followed by a clip that exists")
		T.ok(a.get("bob", [0, 0, 0]).size() == 3, k + " bob is metres, cycles, phase")


## Owner 2026-12-22: "the unit moves but its weapon stays on the same spot". Every blow clip swings or slides the weapon arm far
## enough to read from the battle camera (a slide of 0.3 m or a swing of 60 degrees).
func test_blows_move_the_weapon_arm_visibly() -> void:
	for base: String in ["strike", "thrust"]:
		for rig: String in ["", "rider_"]:
			var first: Dictionary = GameData.ANIM[rig + base]
			if first.has("arm"):
				continue # led by the weapon: test_a_led_weapon_moves_and_keeps_its_hands
			for name: String in [rig + base] + first.get("alts", []):
				var lo := Color(0, 0, 0, 0)
				var hi := Color(0, 0, 0, 0)
				for i in 33:
					var pose := UnitRenderer.pose_at(GameData.ANIM[name], "arm_r", i / 32.0)
					for c in 3:
						lo[c] = minf(lo[c], pose[c])
						hi[c] = maxf(hi[c], pose[c])
				T.ok(
					hi.r - lo.r >= 60.0 or hi.g - lo.g >= 60.0 or hi.b - lo.b >= 0.6,
					"%s moves the weapon arm visibly" % name,
				)


## Notes 18, 19 (owner 2026-12-23): a pole weapon, spear, great sword or flail leads its arms. Its point travels far enough to be seen, a
## thrust goes forward and stays level, and in no frame does a hand come off the shaft or the left hand meet the right.
func test_a_led_weapon_moves_and_keeps_its_hands() -> void:
	var seen := 0
	for name: String in GameData.ANIM:
		var a: Dictionary = GameData.ANIM[name]
		if not a.has("arm") or not GameData.ARMS[a.arm].has("shaft"):
			continue
		seen += 1
		var arm: Dictionary = GameData.ARMS[a.arm]
		var rest := UnitRenderer.wield(a, 0.0)
		T.ok(rest.fist.distance_to(arm.hand) < (0.12 if name in ["crossbow", "musket"] else 0.01), "%s starts at rest" % name) # these two start with the kick
		var travel := 0.0
		for i in 33:
			var w := UnitRenderer.wield(a, i / 32.0)
			travel = maxf(
				travel,
				(w.fist + w.turn.z * 1.5).distance_to(rest.fist + rest.turn.z * 1.5),
			)
			var k := UnitRenderer._keyed(a, "hand_r", i / 32.0)
			T.ok(w.fist.distance_to(arm.hand + Vector3(k.y, k.x, k.z)) < 0.03, "%s at %.2f: the right arm reaches"
				% [name, i / 32.0])
			if arm.has("left"):
				T.ok(
					w.left.distance_to(arm.left.shoulder) <= arm.left.upper + arm.left.fore,
					"%s at %.2f: the left arm reaches" % [name, i / 32.0],
				)
				T.ok(
					a.arm == "crossbow" or w.left.distance_to(w.fist) > 0.12,
					"%s at %.2f: the hands have room" % [name, i / 32.0],
				)
		T.ok(travel > 0.6, "%s moves its point (%.2f m)" % [name, travel])
	T.ok(seen >= 9, "the led clips are found (%d)" % seen)
	for name: String in ["thrust", "thrust_2", "push"]:
		var a: Dictionary = GameData.ANIM[name]
		var w := UnitRenderer.wield(a, a.land)
		T.ok(w.fist.z - GameData.ARMS[a.arm].hand.z > 0.15, "%s drives the hand forward" % name)
		var body := UnitRenderer.pose_at(a, "body", a.land)
		var level := rad_to_deg(asin(w.turn.z.y)) - body.r - body.b
		T.ok(absf(level) < 20.0, "%s lands level, not in the ground (%.0f degrees)" % [name, level])


## A clip that ends starts and ends at rest (a loop where it began), so nothing jumps; keys are in order and name known parts.
func test_keyed_clips_close() -> void:
	for name: String in GameData.ANIM:
		var a: Dictionary = GameData.ANIM[name]
		for part: String in a.get("keys", { }):
			T.ok(GameData.PARTS.has(part) or part in ["grip_l", "hand_l"], "%s keys a known part: %s"
				% [name, part])
			var last := -1.0
			for k: Array in a.keys[part]:
				T.ok(
					k[0] > last and k[0] <= 1.0 and k.size() <= 5,
					"%s %s: keys in order" % [name, part],
				)
				last = k[0]
			if a.loop:
				var d := UnitRenderer.pose_at(a, part, 0.0) - UnitRenderer.pose_at(a, part, 1.0)
				T.ok(
					absf(d.r) + absf(d.g) + absf(d.b) + absf(d.a) < 0.01,
					"%s %s closes" % [name, part],
				)
		for other: String in a.get("alts", []):
			T.ok(GameData.ANIM.has(other), "%s goes round %s" % [name, other])


func test_a_man_goes_round_his_blows_and_blocks_with_a_shield() -> void:
	var a := unit(1, "swordsman", Vector2(0, 0))
	var t := unit(2, "archer", Vector2(1, 0))
	var us: Array[SimUnit] = [a, t]
	frame(us, 0)
	var seen := { }
	for i in 3:
		r.play({ kind = "hit", attacker = 1, target = 2 })
		seen[r._slots[1].once] = true
	T.eq(seen.size(), 3, "three blows, three ways")
	r._slots[1].once = ""
	r.play({ kind = "hit", attacker = 2, target = 1 })
	frame(us, 1)
	T.eq(now(1), "block", "a shield goes up")
	for i in 40:
		frame(us, 2 + i)
	T.eq(now(1), "guard", "then he stands ready")
	for i in 110:
		frame(us, 50 + i)
	T.eq(now(1), "idle", "and at ease")


## A blow on the move: the gait keeps the legs (code 15 in the packed number), and a stance is dropped.
func test_legs_go_on_under_a_blow() -> void:
	var u := unit(1, "knight", Vector2(5, 5))
	var step := march(u, u.speed, 10, 0)
	r.play({ kind = "hit", attacker = 1, target = -1 })
	march(u, u.speed, 4, step)
	var code := r._blend_code(r._slots[1])
	T.eq(now(1), "rider_thrust", "he thrusts")
	T.eq(code >> 6, 15, "over a gait")
	T.eq(code & 63, GameData.ANIM.gallop.id, "at the gallop")


func test_the_fallen_do_not_all_fall_alike() -> void:
	var us: Array[SimUnit] = []
	for i in 12:
		us.append(unit(i, "swordsman", Vector2(i, 0)))
	frame(us, 0)
	var ways := { }
	for i in 12:
		r.play({ kind = "death", id = i })
		ways[snappedf(r._fall_of(r._slots[i]), 0.2)] = true
		T.ok(r._slots[i].once.begins_with("die"), "a dying man plays his fall")
	T.ok(ways.size() >= 5, "directions: %d" % ways.size())


## Flames flicker in the vertex shader, keyed by UV.y (1 + base height); a vertex with UV.y 0 is left alone, whatever the clip.
func test_flame_flicker_touches_only_flame_vertices() -> void:
	var inc := FileAccess.get_file_as_string("res://view/unit_anim.gdshaderinc")
	var sh := FileAccess.get_file_as_string("res://view/team_colour_mm.gdshader")
	var f := inc.substr(inc.find("float flame_flicker"))
	f = f.substr(0, f.find("\n}"))
	T.ok(
		f.contains("if (flag < 0.5) {\n\t\treturn 0.0;"),
		"a non-flame vertex returns before any change",
	)
	T.ok(
		f.contains("TIME") and f.contains("seed"),
		"the flicker runs on real time with a seed per instance",
	)
	T.ok(f.find("flag < 0.5") < f.find("p.y +="), "the early return comes before the vertex moves")
	T.ok(sh.contains("flame_flicker(VERTEX, UV.y"), "the vertex shader flickers by UV.y")
	T.ok(
		sh.find("flame_flicker") < sh.find("unit_anim(VERTEX"),
		"the flame is lit and flickered before the arm clip moves it (it follows its arm)",
	)
	T.ok(sh.contains("albedo * flame"), "a flame vertex glows")


## Owner 2026-12-23: a shooter takes a sword or an axe when a foe reaches him, with a motion for it, and goes back to his bow.
func test_a_shooter_changes_to_his_side_arm_and_back() -> void:
	var a := unit(1, "archer", Vector2(5, 5))
	var us: Array[SimUnit] = [a]
	var code := func() -> float:
		var g: UnitRenderer.Group = r._slots[1].group
		return g.buf[18]
	frame(us, 0)
	frame(us, 1)
	T.ok(code.call() > 0.0, "the bow at first")
	a.brawl = true
	frame(us, 2)
	frame(us, 3)
	T.eq(clip_name(r.clip_of(r._slots[1])), "switch", "he reaches for it")
	T.ok(code.call() > 0.0, "still the bow")
	for i in 30:
		frame(us, 4 + i)
	T.ok(code.call() < 0.0, "the side arm is drawn")
	a.brawl = false
	for i in 60:
		frame(us, 40 + i)
	T.ok(code.call() > 0.0, "and put away when the foe is gone")
	r.play({ kind = "hit", attacker = 1, target = 1, ranged = false })
	frame(us, 110)
	T.ok(code.call() < 0.0, "a blow at once has it in hand")


## A blow is heard as the drawn weapon lands, not when the sim counts it.
func test_a_blow_reports_as_it_lands() -> void:
	var us: Array[SimUnit] = [
		unit(1, "swordsman", Vector2(5, 5)),
		unit(2, "swordsman", Vector2(5, 6)),
	]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 1, target = 2, ranged = false })
	var t := 0.0
	var at := []
	for i in 30:
		r.sync(us, 1.0, 0.02, 0.0)
		t += 0.02
		for b in r.struck:
			at.append([b.by, b.on, t])
	T.eq(at.size(), 1, "one blow, one sound")
	var clip: Dictionary = GameData.ANIM.strike
	T.near(at[0][2] + UnitRenderer.SOUND_LEAD, clip.land * clip.length, 0.05, "with the stroke")


## Owner 2026-12-23 (note 34, the audit of the clips): the models stand with the left foot forward (tools/blender/units.py legs, about
## 8 degrees each way), and a walk that only adds its swing to that limps: one long step, one short.
func test_men_do_not_limp() -> void:
	const STANCE := 8.0
	for name: String in ["walk", "run"]:
		var far := { leg_l = [-INF, INF], leg_r = [-INF, INF] }
		for leg: String in far:
			for i in 33:
				var a: float = UnitRenderer.pose_at(GameData.ANIM[name], leg, i / 32.0).r + (
					STANCE if leg == "leg_l" else -STANCE
				)
				far[leg] = [maxf(far[leg][0], a), minf(far[leg][1], a)]
		T.near(far.leg_l[0], far.leg_r[0], 1.0, name + ": both feet reach as far forward")
		T.near(far.leg_l[1], far.leg_r[1], 1.0, name + ": and as far back")


## The clips that end in a shot, by the name of the shot's own.
func shots() -> Array:
	return [
		"shoot",
		"rider_shoot",
		"crossbow",
		"throw",
		"rider_throw",
		"giant_throw",
		"engine_fire",
	]


## Owner 2026-12-23 (note 35): the string is not used, the javelin stays in the hand, the stone in the cup. What leaves at the shot
## is gone at once and back by the end of the clip (or of the one that follows it).
func test_what_is_shot_leaves_and_is_loaded_again() -> void:
	for name: String in shots():
		var a: Dictionary = GameData.ANIM[name]
		T.ok(UnitRenderer.pose_at(a, "load", 0.0).a < 0.5, name + ": there at the shot")
		T.ok(UnitRenderer.pose_at(a, "load", 0.05).a > 0.5, name + ": gone right after it")
		if a.has("then"):
			T.ok(UnitRenderer.pose_at(a, "load", 1.0).a > 0.5, name + ": still gone at its end")
			a = GameData.ANIM[a.then]
			T.ok(
				UnitRenderer.pose_at(a, "load", 0.5).a > 0.5,
				"nothing in the cup while the arm comes down",
			)
			T.near(
				UnitRenderer.pose_at(a, "engine_arm", 0.8).r,
				0.0,
				1.0,
				"the arm is down before the stone is lifted in",
			)
		T.eq(UnitRenderer.pose_at(a, "load", 1.0), Color(0, 0, 0, 0), name + ": loaded again")


## The clip before a shot ends in the very pose the shot starts from.
func test_the_draw_runs_into_the_shot() -> void:
	for name: String in shots():
		if name in ["crossbow", "engine_fire"]:
			continue # they wait spanned and loaded
		var a: Dictionary = GameData.ANIM[name]
		T.ok(a.has("aim"), name + " is led up to")
		for part: String in GameData.PARTS:
			var d := UnitRenderer.pose_at(GameData.ANIM[a.aim], part, 1.0) - UnitRenderer.pose_at(
				a,
				part,
				0.0,
			)
			T.ok(
				absf(d.r) + absf(d.g) + absf(d.b) + absf(d.a) < 0.001,
				"%s %s: %s" % [name, part, d],
			)


## The hand and the arrow go back with the string, and the string alone snaps forward.
func test_the_string_is_drawn_by_the_hand() -> void:
	var bow: Dictionary = GameData.ARMS.bow
	var shoulder := Vector3(0.25, 1.4, 0.0)
	var draw: Dictionary = GameData.ANIM.shoot_aim
	for i in 33:
		var u := i / 32.0
		var s := UnitRenderer.pose_at(draw, "string", u)
		T.eq(UnitRenderer.pose_at(draw, "load", u), s, "the arrow lies on the string")
		var at: Vector3 = shoulder + (bow.hand + Vector3(s.g, s.r, s.b) - shoulder).rotated(
			Vector3.RIGHT,
			-deg_to_rad(UnitRenderer.pose_at(draw, "arm_l", u).r),
		)
		var h := UnitRenderer.pose_at(draw, "hand_r", u)
		T.ok(
			at.distance_to(bow.hand + Vector3(h.g, h.r, h.b)) < 0.05,
			"the hand is at the string at %.2f: %s"
			% [u, at.distance_to(bow.hand + Vector3(h.g, h.r, h.b))],
		)
	var full := UnitRenderer.pose_at(draw, "string", 1.0)
	T.ok(Vector3(full.r, full.g, full.b).length() > 0.4, "a full draw")
	T.eq(UnitRenderer.pose_at(GameData.ANIM.shoot, "string", 0.05), Color(0, 0, 0, 0), "loosed")
	T.ok(
		UnitRenderer.pose_at(GameData.ANIM.crossbow, "string", 0.1).b > 0.4,
		"a crossbow's string is forward after the shot",
	)
	T.eq(
		UnitRenderer.pose_at(GameData.ANIM.crossbow, "string", 0.7),
		Color(0, 0, 0, 0),
		"and hauled back",
	)


## Three turns round the head, faster and faster, and the stone goes as it comes past the right side.
func test_a_sling_is_whirled() -> void:
	var a: Dictionary = GameData.ANIM.throw_aim
	var turn := func(u: float) -> float:
		return UnitRenderer.pose_at(a, "weapon", u).g
	T.near(turn.call(1.0) - turn.call(0.0), 1080.0, 0.1, "three turns")
	T.near(fposmod(turn.call(1.0), 360.0), 270.0, 0.1, "let go on the right")
	T.ok(
		turn.call(1.0) - turn.call(0.9) > 2.0 * (turn.call(0.2) - turn.call(0.1)),
		"faster and faster",
	)
	T.ok(
		UnitRenderer.pose_at(a, "weapon", 0.6).r > 75.0
		and UnitRenderer.pose_at(a, "hand_r", 0.6).r > 0.8,
		"level, over the head",
	)


## Owner 2026-12-23 (note 35): the bow is drawn before the sim's shot, so the arrow leaves a drawn bow.
func test_a_shooter_draws_before_he_shoots() -> void:
	var a := unit(1, "archer", Vector2(0, 0))
	var foe := unit(2, "swordsman", Vector2(20, 0))
	var us: Array[SimUnit] = [a, foe]
	a.cooldown = 2.0
	var step := 0
	var run := func(until: float) -> void:
		while a.cooldown > until:
			a.cooldown -= STEP
			frame(us, step)
			frame(us, step)
			step += 1
	run.call(0.5)
	T.eq(now(1), "idle", "nobody to shoot at")
	a.target = foe
	a.cooldown = 2.0
	run.call(1.2)
	T.eq(now(1), "idle", "too early")
	run.call(0.02)
	T.eq(now(1), "shoot_aim", "drawn")
	T.near(
		r._slots[1].once_t,
		GameData.ANIM.shoot_aim.length,
		0.1,
		"to the full as the shot is due",
	)
	a.cooldown = a.attack_time
	frame(us, step)
	r.play({ kind = "hit", attacker = 1, target = -1, ranged = true })
	frame(us, step)
	T.eq(now(1), "shoot", "loosed")
	T.eq(r._slots[1].fade, 0.0, "from the drawn bow, with no other pose between")
	for i in 60: # 2 s: the shot is over
		frame(us, step + 1 + i)
		frame(us, step + 1 + i)
	a.cooldown = 0.6
	step += 70
	run.call(0.4)
	T.eq(now(1), "shoot_aim", "again")
	a.target = null
	frame(us, step + 1)
	T.eq(now(1), "idle", "the foe is gone: he lowers it")


## A crossbow is spanned at the foot: it goes down in front, never up over the head as an archer's hand does to his quiver.
func test_a_crossbow_is_spanned_low() -> void:
	var a: Dictionary = GameData.ANIM.crossbow
	T.ok(UnitRenderer.wield(a, 0.3).turn.z.y < -0.7, "its nose is on the ground while the string is hauled")
	var mouth := Vector3(0.14, 1.1, -0.1) # of the bolt case on the left hip, tools/blender/units.py
	T.ok(UnitRenderer.wield(a, 0.64).left.distance_to(mouth) < 0.12, "the left hand goes into the bolt case (note 40)")
	T.ok(UnitRenderer.pose_at(a, "spare_at", 0.72).a > 0.5 and UnitRenderer.pose_at(a, "spare_at", 0.5).a < 0.5, "and comes out with a bolt")
	T.ok(UnitRenderer.pose_at(a, "load", 0.77).a > 0.5 and UnitRenderer.pose_at(a, "load", 0.85).a < 0.5, "which then lies in the groove")


## Owner 2026-12-24 (note 41): the hand came to the quiver level. It goes over the shoulder, down on the arrows and draws one up.
func test_an_archer_draws_his_arrow_upwards() -> void:
	var a: Dictionary = GameData.ANIM.shoot
	var above := UnitRenderer.pose_at(a, "hand_r", 0.29)
	var on := UnitRenderer.pose_at(a, "hand_r", 0.4)
	var out := UnitRenderer.pose_at(a, "hand_r", 0.54)
	T.ok(above.r - on.r > 0.15 and absf(above.b - on.b) < 0.2, "down on the arrows from above")
	T.ok(out.r - on.r > 0.25 and absf(out.b - on.b) < 0.05, "straight up out of the quiver")
	T.ok(UnitRenderer.pose_at(a, "spare_at", 0.5).a > 0.5, "with an arrow in the hand")


func test_a_crossbowman_spans_after_his_shot_and_a_squire_thrusts() -> void:
	var us: Array[SimUnit] = [
		unit(1, "crossbowman", Vector2(0, 0)),
		unit(2, "squire", Vector2(9, 0)),
	]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 1, target = -1, ranged = true })
	r.play({ kind = "hit", attacker = 2, target = -1 })
	frame(us, 1)
	T.eq(now(1), "crossbow", "the shot is followed by the spanning")
	T.eq(now(2), "rider_thrust", "a lance is thrust")


## A walking horse sets its feet down one after another (left hind, left fore, right hind, right fore); in pairs it trots.
func test_a_horse_walks_in_four_beats() -> void:
	var beats: Array = ["mount_bl", "mount_fl", "mount_br", "mount_fr"].map(
		func(p: String) -> float:
			return fposmod(0.25 - GameData.ANIM.mount_walk.swings[p][1], 1.0),
	)
	for i in 4:
		T.near(
			fposmod(beats[(i + 1) % 4] - beats[i], 1.0),
			0.25,
			0.001,
			"a quarter of the round later",
		)
