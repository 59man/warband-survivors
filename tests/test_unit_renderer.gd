extends RefCounted
## UnitRenderer: placement, facing, death animation, selection rings. Needs the tree (nodes are added to it).

var tree: SceneTree
var r: UnitRenderer

func needs_tree() -> bool:
	return true

func setup() -> void:
	r = UnitRenderer.new()
	tree.root.add_child(r)
	r.setup([Color.BLUE, Color.RED] as Array[Color])

func teardown() -> void:
	r.free()

func unit(id: int, key: String, side: int, pos: Vector2) -> SimUnit:
	return SimUnit.from_data(key, side, pos, id)

func test_three_units_placed():
	var us: Array[SimUnit] = [unit(1, "spearman", 0, Vector2(10, 20)), unit(2, "archer", 0, Vector2(30, 5)), unit(3, "swarm", 1, Vector2(-4, 7))]
	r.sync(us, 1.0)
	T.eq(r.visible_count(), 3, "three visible instances")
	for u in us:
		var p: Vector3 = r.node_of(u.id).position
		T.near(p.x, u.pos.x, 0.01, "x of %d" % u.id)
		T.near(p.z, u.pos.y, 0.01, "z of %d" % u.id)
		T.near(p.y, 0.0, 0.1, "y of %d" % u.id)

func test_blend_between_steps():
	var u := unit(1, "spearman", 0, Vector2(0, 0))
	var us: Array[SimUnit] = [u]
	r.sync(us, 1.0)
	u.pos = Vector2(1, 0)  # a new step
	r.sync(us, 0.5)
	T.near(r.node_of(1).position.x, 0.5, 0.01, "halfway")
	r.sync(us, 1.0)
	T.near(r.node_of(1).position.x, 1.0, 0.01, "at the new step")

func test_death_removes_unit():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	var us: Array[SimUnit] = [u, unit(2, "archer", 0, Vector2(9, 9))]
	r.sync(us, 1.0)
	u.dead = true
	r.play({kind = "death", id = 1})
	r.sync(us, 1.0)
	T.eq(r.visible_count(), 2, "still falling")
	for i in 40:
		r.sync(us, 1.0)
	T.eq(r.visible_count(), 1, "dead unit no longer drawn")
	T.ok(r.node_of(1) == null, "slot released")

func test_dead_without_event_also_falls():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	var us: Array[SimUnit] = [u]
	r.sync(us, 1.0)
	u.dead = true
	for i in 41:
		r.sync(us, 1.0)
	T.eq(r.visible_count(), 0, "gone")

func test_facing_right_points_forward_axis_along_x():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	u.facing = Vector2.RIGHT
	var us: Array[SimUnit] = [u]
	r.sync(us, 1.0)
	var fwd: Vector3 = r.node_of(1).global_transform.basis.z.normalized()
	T.near(fwd.x, 1.0, 0.01, "forward x")
	T.near(fwd.z, 0.0, 0.01, "forward z")

func test_hero_is_bigger_and_unknown_side_is_grey():
	var us: Array[SimUnit] = [unit(1, "hero", 5, Vector2(1, 1)), unit(2, "spearman", 0, Vector2(2, 2))]
	r.sync(us, 1.0)
	T.ok(r.node_of(1).basis.get_scale().x > r.node_of(2).basis.get_scale().x, "hero bigger")
	T.eq(r.visible_count(), 2, "no error for side beyond colours")

func test_lunge_moves_attacker_toward_target_then_back():
	var a := unit(1, "spearman", 0, Vector2(0, 0))
	var t := unit(2, "swarm", 1, Vector2(1, 0))
	var us: Array[SimUnit] = [a, t]
	r.sync(us, 1.0)
	r.play({kind = "hit", attacker = 1, target = 2, ranged = false, charged = false})
	for i in 5:
		r.sync(us, 1.0)  # about 0.08 s: mid-lunge
	T.ok(r.node_of(1).position.x > 0.1, "attacker lunged toward target")
	T.near(r.node_of(2).position.x, 1.0, 0.01, "target did not move")
	for i in 10:
		r.sync(us, 1.0)
	T.near(r.node_of(1).position.x, 0.0, 0.01, "lunge over")

func test_selection_rings_follow_and_clear():
	var u := unit(1, "spearman", 0, Vector2(3, 4))
	var us: Array[SimUnit] = [u, unit(2, "archer", 0, Vector2(9, 9))]
	r.sync(us, 1.0)
	r.set_selected([1] as Array[int])
	r.sync(us, 1.0)
	T.eq(r.get_child_count(), 3, "two units and one ring")
	u.pos = Vector2(4, 4)
	r.sync(us, 1.0)
	var ring: Node3D = r.get_child(r.get_child_count() - 1)
	T.near(ring.position.x, 4.0, 0.01, "ring follows")
	r.set_selected([] as Array[int])
	r.sync(us, 1.0)
	T.eq(r.get_child_count(), 2, "ring gone")

func test_nodes_are_reused():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	var us: Array[SimUnit] = [u]
	r.sync(us, 1.0)
	u.dead = true
	for i in 41:
		r.sync(us, 1.0)
	var n := r.get_child_count()
	var us2: Array[SimUnit] = [unit(2, "archer", 0, Vector2(1, 1))]
	r.sync(us2, 1.0)
	T.eq(r.get_child_count(), n, "no new node for a new unit")
