extends RefCounted
## UnitRenderer with `multimesh` (audit OPT-27): the same poses written into one MultiMesh buffer per look. Needs the tree.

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


func unit(id: int, key: String, side: int, pos: Vector2) -> SimUnit:
	return SimUnit.from_data(key, side, pos, id)


func frame(us: Array[SimUnit], step: int, blend := 1.0) -> void:
	r.sync(us, blend, DT, step * STEP)


func groups() -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for c in r.get_children():
		if c is MultiMeshInstance3D:
			out.append(c)
	return out


func test_one_instance_per_man_in_few_nodes() -> void:
	var us: Array[SimUnit] = []
	for i in 40:
		us.append(unit(i, "spearman", i % 2, Vector2(i, 3)))
	frame(us, 0)
	T.eq(r.visible_count(), 40, "40 drawn")
	var total := 0
	for g in groups():
		total += g.multimesh.visible_instance_count
	T.eq(total, 40, "all 40 are instances")
	T.ok(groups().size() <= 2 * r.variant_count("spearman"), "one node per look and side, not per man: %d" % groups().size())
	T.ok(r.node_of(0) == null, "no node per man")


func test_position_and_side_colour_in_the_buffer() -> void:
	var u := unit(7, "spearman", 1, Vector2(12, 5))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	var g := groups()[0]
	var b := g.multimesh.buffer
	T.near(b[3], 12.0, 0.01, "x")
	T.near(b[11], 5.0, 0.01, "z")
	T.eq(groups()[0].material_override.get_shader_parameter("side_color"), Color.RED, "the side colour is the group's")
	T.ok(b[17] >= 0.0 and b[17] < 8.0, "tint step, no flash")


func test_flash_and_death_and_release() -> void:
	var u := unit(1, "spearman", 0, Vector2(2, 2))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 9, target = 1 })
	frame(us, 1)
	T.ok(groups()[0].multimesh.buffer[17] >= 8.0, "flashing: tint step + 8")
	r.play({ kind = "death", id = 1 })
	u.dead = true
	for i in 100:
		frame(us, 2 + i, 1.0)
	T.eq(r.visible_count(), 0, "the corpse is gone after the fall")
	T.eq(groups()[0].multimesh.visible_instance_count, 0, "nothing left to draw")


func test_ring_follows_the_unit() -> void:
	var u := unit(3, "spearman", 0, Vector2(4, 6))
	var us: Array[SimUnit] = [u]
	r.set_selected([3] as Array[int])
	frame(us, 0)
	var ring := r.ring_of(3)
	T.ok(ring != null, "ring made")
	T.near(ring.position.x, 4.0, 0.01, "ring x")
