extends RefCounted
## UnitRenderer: placement, step interpolation, facing, death animation, selection rings. Needs the tree.
## Time is explicit (dt per sync, sim_time per step), so nothing here depends on wall time.

const DT := 1.0 / 60.0
const STEP := 1.0 / 30.0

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


## One frame inside sim step number `step` (a new number means a new sim step).
func frame(us: Array[SimUnit], step: int, blend := 1.0, dt := DT) -> void:
	r.sync(us, blend, dt, step * STEP)


func test_three_units_placed():
	var us: Array[SimUnit] = [
		unit(1, "spearman", 0, Vector2(10, 20)),
		unit(2, "archer", 0, Vector2(30, 5)),
		unit(3, "swarm", 1, Vector2(-4, 7)),
	]
	frame(us, 0)
	T.eq(r.visible_count(), 3, "three visible instances")
	for u in us:
		var p: Vector3 = r.node_of(u.id).position
		T.near(p.x, u.pos.x, 0.01, "x of %d" % u.id)
		T.near(p.z, u.pos.y, 0.01, "z of %d" % u.id)
		T.near(p.y, 0.0, 0.1, "y of %d" % u.id)


func test_blend_between_steps():
	var u := unit(1, "spearman", 0, Vector2(0, 0))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	u.pos = Vector2(1, 0)
	frame(us, 1, 0.5)
	T.near(r.node_of(1).position.x, 0.5, 0.01, "halfway")
	frame(us, 1, 1.0)
	T.near(r.node_of(1).position.x, 1.0, 0.01, "at the new step")


func test_stopped_unit_stays_put_and_stops_bobbing():
	var u := unit(1, "spearman", 0, Vector2(0, 0))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	u.pos = Vector2(1, 0)
	var bob := 0.0
	for i in 10:
		frame(us, 1, i / 10.0, 0.013)
		bob = maxf(bob, r.node_of(1).position.y)
	T.ok(bob > 0.0, "bobs while moving")
	for step in range(2, 6): # the unit now stands: same pos in every later step
		for i in 10:
			frame(us, step, i / 10.0, 0.013)
			var p: Vector3 = r.node_of(1).position
			T.near(p.x, 1.0, 0.001, "x constant at step %d blend %d" % [step, i])
			T.eq(p.y, 0.0, "no bob while standing")


func test_turn_in_place_settles_on_new_facing():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	u.facing = Vector2.RIGHT
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	u.facing = Vector2.DOWN # (0, 1)
	frame(us, 1, 0.0)
	T.near(
		r.node_of(1).transform.basis.z.normalized().x,
		1.0,
		0.01,
		"still the old facing at blend 0",
	)
	frame(us, 1, 1.0)
	T.near(r.node_of(1).transform.basis.z.normalized().z, 1.0, 0.01, "new facing at blend 1")
	for step in range(2, 5): # later steps with the same facing: no re-turn
		for i in 5:
			frame(us, step, i / 5.0)
			var fwd := r.node_of(1).transform.basis.z.normalized()
			T.near(fwd.z, 1.0, 0.01, "settled z at step %d" % step)
			T.near(fwd.x, 0.0, 0.01, "settled x at step %d" % step)


func test_death_removes_unit_within_bounded_syncs():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	var us: Array[SimUnit] = [u, unit(2, "archer", 0, Vector2(9, 9))]
	frame(us, 0)
	u.dead = true
	r.play({ kind = "death", id = 1 })
	for i in 5:
		frame(us, 1, 1.0, STEP)
	T.eq(r.visible_count(), 2, "still falling after 0.17 s")
	for i in 40: # 45 syncs of 1/30 s = 1.5 s in all
		frame(us, 1, 1.0, STEP)
	T.eq(r.visible_count(), 1, "dead unit no longer drawn")
	T.ok(r.node_of(1) == null, "slot released")


func test_dead_without_event_also_falls():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	u.dead = true
	for i in 40:
		frame(us, 1, 1.0, STEP)
	T.eq(r.visible_count(), 0, "gone")


func test_fled_unit_is_released_at_once_without_falling():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	var us: Array[SimUnit] = [u, unit(2, "archer", 0, Vector2(9, 9))]
	frame(us, 0)
	T.eq(r.visible_count(), 2, "both drawn")
	u.fled = true
	u.dead = true
	frame(us, 1)
	T.eq(r.visible_count(), 1, "the one that fled is gone in the very next frame")
	T.ok(r.node_of(1) == null, "slot released")
	frame(us, 2)
	T.eq(r.visible_count(), 1, "stays gone")


func test_facing_right_points_forward_axis_along_x():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	u.facing = Vector2.RIGHT
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	var fwd: Vector3 = r.node_of(1).global_transform.basis.z.normalized()
	T.near(fwd.x, 1.0, 0.01, "forward x")
	T.near(fwd.z, 0.0, 0.01, "forward z")


func test_hero_is_bigger_and_unknown_side_is_grey():
	var us: Array[SimUnit] = [
		unit(1, "hero", 5, Vector2(1, 1)),
		unit(2, "spearman", 0, Vector2(2, 2)),
	]
	frame(us, 0)
	T.ok(r.node_of(1).basis.get_scale().x > r.node_of(2).basis.get_scale().x, "hero bigger")
	T.eq(r.visible_count(), 2, "no error for side beyond colours")


func test_second_setup_recolours_existing_units():
	var us: Array[SimUnit] = [unit(1, "spearman", 0, Vector2(1, 1))]
	frame(us, 0)
	var before: Material = r.node_of(1).material_override
	r.setup([Color.GREEN] as Array[Color])
	T.ok(r.node_of(1).material_override != before, "material replaced")
	T.eq(
		(r.node_of(1).material_override as ShaderMaterial).get_shader_parameter("side_color"),
		Color.GREEN,
		"new colour",
	)


func test_lunge_moves_attacker_toward_target_then_back():
	var a := unit(1, "spearman", 0, Vector2(0, 0))
	var t := unit(2, "swarm", 1, Vector2(1, 0))
	var us: Array[SimUnit] = [a, t]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 1, target = 2, ranged = false, charged = false })
	for i in 5:
		frame(us, 0) # 0.083 s: mid-lunge
	T.ok(r.node_of(1).position.x > 0.1, "attacker lunged toward target")
	T.near(r.node_of(2).position.x, 1.0, 0.01, "target did not move")
	for i in 10:
		frame(us, 0)
	T.near(r.node_of(1).position.x, 0.0, 0.01, "lunge over")


func test_ranged_hit_does_not_lunge_and_long_frame_still_flashes_once():
	var a := unit(1, "spearman", 0, Vector2(0, 0))
	var t := unit(2, "swarm", 1, Vector2(1, 0))
	var us: Array[SimUnit] = [a, t]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 1, target = 2, ranged = true, charged = false })
	frame(us, 0, 1.0, 0.5) # a frame hitch longer than FLASH_TIME
	T.near(r.node_of(1).position.x, 0.0, 0.01, "an archer does not lunge")
	T.ok(r.node_of(2).material_overlay != null, "the hit still shows for one frame")
	frame(us, 0, 1.0, 0.5)
	T.eq(r.node_of(2).material_overlay, null, "and ends the next")


func test_dying_unit_does_not_freeze_mid_flash():
	var u := unit(1, "spearman", 0, Vector2(0, 0))
	var us: Array[SimUnit] = [u, unit(2, "swarm", 1, Vector2(1, 0))]
	frame(us, 0)
	r.play({ kind = "hit", attacker = 2, target = 1, ranged = false, charged = false })
	u.dead = true
	r.play({ kind = "death", id = 1 })
	frame(us, 1)
	frame(us, 1, 1.0, 0.2) # longer than FLASH_TIME
	T.eq(r.node_of(1).material_overlay, null, "flash ended while dying")


func test_flash_uses_overlay():
	var us: Array[SimUnit] = [unit(1, "spearman", 0, Vector2(0, 0)), unit(2, "swarm", 1, Vector2(1, 0))]
	frame(us, 0)
	T.eq(r.node_of(1).material_overlay, null, "no flash before a hit")
	r.play({ kind = "hit", attacker = 2, target = 1, ranged = false, charged = false })
	frame(us, 1, 1.0, 0.02)
	T.ok(r.node_of(1).material_overlay != null, "overlay while flashing")
	T.eq(r.node_of(2).material_overlay, null, "attacker does not flash")
	frame(us, 1, 1.0, UnitRenderer.FLASH_TIME)
	T.eq(r.node_of(1).material_overlay, null, "overlay gone after FLASH_TIME")
	var src := FileAccess.get_file_as_string("res://view/team_colour.gdshader")
	T.ok(not src.contains("instance uniform"), "shader has no instance uniform")


func test_selection_rings_follow_and_clear():
	var u := unit(1, "spearman", 0, Vector2(3, 4))
	var us: Array[SimUnit] = [u, unit(2, "archer", 0, Vector2(9, 9))]
	frame(us, 0)
	r.set_selected([1] as Array[int])
	frame(us, 0)
	T.ok(r.ring_of(1) != null, "selected unit has a ring")
	T.ok(r.ring_of(2) == null, "unselected has none")
	u.pos = Vector2(4, 4)
	frame(us, 1)
	T.near(r.ring_of(1).position.x, 4.0, 0.01, "ring follows")
	r.set_selected([] as Array[int])
	frame(us, 1)
	T.ok(r.ring_of(1) == null, "ring gone")


func test_nodes_are_reused():
	var u := unit(1, "spearman", 0, Vector2(5, 5))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	var first := r.node_of(1)
	u.dead = true
	for i in 40:
		frame(us, 1, 1.0, STEP)
	var us2: Array[SimUnit] = [unit(2, "archer", 0, Vector2(1, 1))]
	frame(us2, 2)
	T.ok(r.node_of(2) == first, "the released node is reused for a new unit")


func test_corpse_does_not_slide_back_while_falling():
	var u := unit(1, "spearman", 0, Vector2(0, 0))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	u.pos = Vector2(1, 0)
	frame(us, 1) # moved one step, now at x = 1
	u.dead = true
	r.play({ kind = "death", id = 1 })
	frame(us, 2, 0.0, STEP) # a new step at blend 0 would show prev_pos if it were not reset
	T.near(r.node_of(1).position.x, 1.0, 0.001, "corpse stays where it fell")
	u.pos = Vector2(1, 0)
	frame(us, 3, 0.0, STEP)
	T.near(r.node_of(1).position.x, 1.0, 0.001, "and keeps staying")


func test_unit_found_dead_in_sync_also_stays_put():
	var u := unit(1, "spearman", 0, Vector2(0, 0))
	var us: Array[SimUnit] = [u]
	frame(us, 0)
	u.pos = Vector2(1, 0)
	frame(us, 1)
	u.dead = true # no event: sync itself notices
	frame(us, 2, 0.0, STEP)
	T.near(r.node_of(1).position.x, 1.0, 0.001, "corpse stays where it fell")


func test_units_stand_on_the_ground_height():
	r.ground_height = func(_p: Vector2) -> float:
		return 1.5
	var us: Array[SimUnit] = [unit(1, "spearman", 0, Vector2(5, 5))]
	frame(us, 1)
	T.near(r.node_of(1).position.y, 1.5, 0.0001, "unit lifted by the ground height")


func test_every_model_is_one_surface_with_team_faces():
	for key: String in GameData.UNITS:
		if GameData.UNITS[key].get("structure", false):
			continue
		var root: Node = (load("res://assets/models/%s_ss.glb" % GameData.model_of(key)) as PackedScene).instantiate()
		var mesh: Mesh = (root.find_children("*", "MeshInstance3D")[0] as MeshInstance3D).mesh
		root.free()
		T.eq(mesh.get_surface_count(), 1, "%s: one surface" % key)
		var cols: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var top := 0.0
		var bottom := 1.0
		for c in cols:
			top = maxf(top, c.a)
			bottom = minf(bottom, c.a)
		T.ok(top > 0.9, "%s: has team faces (alpha near 1)" % key)
		T.eq(bottom, 0.0, "%s: has faces outside the team colour" % key)
