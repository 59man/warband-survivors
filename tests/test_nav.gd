extends RefCounted

const WALL := Rect2(50, 30, 4, 40)


func wall_grid() -> NavGrid:
	var n := NavGrid.new(Rect2(0, 0, 160, 100))
	n.set_blocked(WALL, true)
	return n


func side(controller: String, units: Dictionary, at: Vector2) -> Dictionary:
	return { faction = "humans", controller = controller, hero = "", units = units, at = at }


func sim(sides: Array, blocks: Array) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 7
	for d: Dictionary in sides:
		st.sides.append(d)
	for r: Rect2 in blocks:
		st.blocks.append({ rect = r, piece = "wall" })
	return BattleSim.new(st)


func none_blocked(s: BattleSim) -> bool:
	for u in s.units:
		if s.nav.is_blocked(u.pos):
			return false
	return true


func test_cells_and_lines():
	var n := wall_grid()
	T.ok(n.is_blocked(Vector2(52, 50)), "in")
	T.ok(not n.is_blocked(Vector2(45, 50)), "out")
	T.ok(not n.line_clear(Vector2(40, 50), Vector2(64, 50)), "through")
	T.ok(n.line_clear(Vector2(40, 20), Vector2(64, 20)), "past")


func test_unblocking_keeps_overlapping_blocks():
	var n := wall_grid()
	var gate := Rect2(51, 49, 2, 2) # inside the wall, shares its cells
	n.set_blocked(gate, true)
	n.set_blocked(gate, false)
	T.ok(n.is_blocked(Vector2(52, 50)), "the wall still blocks where the gate was")


func test_waypoint_goes_round():
	var n := wall_grid()
	var w := n.waypoint(Vector2(40, 50), Vector2(64, 50))
	T.ok(w != Vector2(64, 50) and w != Vector2.INF, "not straight through")
	T.ok(n.line_clear(Vector2(40, 50), w), "a visible corner")
	T.eq(n.waypoint(Vector2(40, 20), Vector2(64, 20)), Vector2(64, 20), "clear line goes straight")
	T.eq(n.paths_made(), 1, "one path")


func test_nearest_free_leaves_the_wall():
	var n := wall_grid()
	var p := n.nearest_free(Vector2(51.5, 50))
	T.ok(not n.is_blocked(p), "free")
	T.ok(p.distance_to(Vector2(51.5, 50)) < 3.0, "near")


func test_enclosed_goal_is_unreachable():
	var n := NavGrid.new(Rect2(0, 0, 160, 100))
	for r in [
		Rect2(90, 40, 20, 2),
		Rect2(90, 58, 20, 2),
		Rect2(90, 40, 2, 20),
		Rect2(108, 40, 2, 20),
	]:
		n.set_blocked(r, true)
	T.eq(n.waypoint(Vector2(30, 50), Vector2(100, 50)), Vector2.INF, "no way in")


func test_blocked_goal_gets_as_close_as_it_can():
	var n := wall_grid()
	var w := n.waypoint(Vector2(30, 50), Vector2(52, 50)) # the goal is in the wall: the free cell before it
	T.ok(
		w != Vector2.INF and w.x < 50.0 and w.distance_to(Vector2(52, 50)) < 4.0,
		"this side of the wall: %s" % w,
	)


func test_unit_walks_round_a_wall():
	var s := sim([side("human", { recruit = 1 }, Vector2(30, 50))], [WALL])
	s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(70, 50))
	var ok := true
	for i in 600:
		s.step()
		ok = ok and none_blocked(s)
	T.ok(ok, "never inside the wall")
	T.ok(s.units[0].pos.distance_to(Vector2(70, 50)) < 2.0, "arrived: %s" % s.units[0].pos)


func test_spawn_in_a_wall_is_moved_out():
	var block := Rect2(40, 30, 30, 40)
	var s := sim([side("human", { spearman = 60 }, Vector2(55, 50))], [block, WALL])
	for u in s.units:
		T.ok(not block.has_point(u.pos) and not WALL.has_point(u.pos), "outside: %s" % u.pos)
	T.ok(none_blocked(s), "no unit in a blocked cell")


func test_push_never_into_a_wall():
	var s := sim([side("human", { spearman = 60 }, Vector2(40, 50))], [WALL])
	s.give_order(0, "all", BattleSim.Order.HOLD, Vector2(52, 50)) # the hold point is inside the wall
	var ok := true
	for i in 300:
		s.step()
		ok = ok and none_blocked(s)
	T.ok(ok, "never inside the wall")


func test_field_battle_has_no_nav():
	T.ok(BattleSim.new(Presets.make("field", 1)).nav == null, "no nav")


func test_path_budget():
	var s := sim(
		[
			side("human", { recruit = 500 }, Vector2(25, 50)),
			side("human", { swarm = 300 }, Vector2(110, 50)),
		],
		[Rect2(50, 4, 4, 92)],
	)
	s.give_order(0, "all", BattleSim.Order.CHARGE) # (a field battle's computer holds at first)
	s.give_order(1, "all", BattleSim.Order.CHARGE)
	s.step()
	print("NAV paths in the first step: %d" % s.nav.paths_made())
	T.ok(
		s.nav.paths_made() > 0 and s.nav.paths_made() <= NavGrid.PATHS_PER_STEP,
		"within the budget",
	)
