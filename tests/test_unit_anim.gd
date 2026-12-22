extends RefCounted
## Phase 10 Part 2 Task 2: the clip a man plays (UnitRenderer.clip_of, _advance), the rig and attack clip of a troop, the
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
			return k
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
	var t := unit(2, "swordsman", Vector2(1, 0))
	var us: Array[SimUnit] = [a, t]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 1, target = 2 })
	frame(us, 1)
	T.eq(clip_name(r.clip_of(r._slots[1])), "thrust", "a spearman thrusts")
	T.eq(clip_name(r.clip_of(r._slots[2])), "flinch", "the target flinches")
	T.ok(r._slots[1].clip_t > 0.0, "the clip runs")
	for i in 40:
		frame(us, 2 + i)
	T.eq(clip_name(r.clip_of(r._slots[1])), "idle", "the blow ended")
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
	T.near(moved, fposmod(loops * a.length * 0.5, a.length), 0.1, "half a second of walking advances the loop by its stride share")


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
	T.ok(offsets.size() >= 4, "men of one band stand at different points of the idle loop: %d" % offsets.size())


func test_colour_packs_and_unpacks() -> void:
	for c: Color in [Color.RED, Color(0.2, 0.4, 0.9), Color(1, 1, 1), Color(0, 0, 0), Color8(255, 254, 1)]:
		var p := UnitRenderer.pack_colour(c)
		var rr := floorf(p / 65536.0)
		var gg := floorf((p - rr * 65536.0) / 256.0)
		var bb := p - rr * 65536.0 - gg * 256.0
		T.near(rr / 255.0, c.r, 1.0 / 255.0, "r")
		T.near(gg / 255.0, c.g, 1.0 / 255.0, "g")
		T.near(bb / 255.0, c.b, 1.0 / 255.0, "b")


func test_rig_and_attack_clip_defaults() -> void:
	var want := {
		archer = ["man", "shoot"], crossbowman = ["man", "shoot"], spearman = ["man", "thrust"], swordsman = ["man", "strike"],
		hunter = ["man", "shoot"], slinger = ["man", "throw"], lamp_sister = ["man", "cast"], rider = ["rider", "strike"],
		mangonel = ["engine", ""],
	}
	for k: String in want:
		T.eq(GameData.rig_of(k), want[k][0], "rig of " + k)
		T.eq(GameData.attack_clip_of(k), want[k][1], "attack clip of " + k)
	for k: String in GameData.UNITS:
		var c := GameData.attack_clip_of(k)
		T.ok(c == "" or GameData.ANIM.has(c), "%s names a clip that exists: %s" % [k, c])


func test_clip_table_is_consistent() -> void:
	var ids := { }
	for k: String in GameData.ANIM:
		var a: Dictionary = GameData.ANIM[k]
		T.ok(a.id > 0 and a.id < GameData.ANIM_MAX_CLIPS and not ids.has(a.id), "%s has its own id" % k)
		ids[a.id] = true
		for p: String in a.swings:
			T.ok(GameData.PARTS.has(p), "%s swings a known part: %s" % [k, p])
	var tex: ImageTexture = r.anim_tables().texture
	T.eq(tex.get_width(), GameData.PARTS.size() + 1, "table width")
	var walk := tex.get_image().get_pixel(GameData.PARTS.leg_l, GameData.ANIM.walk.id)
	T.near(walk.r, 32.0, 0.001, "the left leg's amplitude is in the table")
