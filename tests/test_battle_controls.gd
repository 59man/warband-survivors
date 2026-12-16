extends RefCounted
## Phase D2 Task 9 (owner notes, docs/owner/user_task.md task 32): Space never moves the camera, a double click centres it,
## Alt keeps the formation, Shift queues waypoints, Ctrl + right drag draws a route, Ctrl + right click on a foe faces it,
## control groups start empty and Ctrl+N makes one. The order rules are tested on the sim, the keys on a Battle.

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


# ---------- helpers ----------


func start(preset: String) -> Battle:
	var b: Battle = load("res://game/battle.tscn").instantiate()
	vp.add_child(b)
	b.start(Presets.make(preset, 1))
	b._deploy_done()
	return b


func send(e: InputEvent) -> void:
	vp.push_input(e, true)


func key(code: Key, down: bool, ctrl := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.ctrl_pressed = ctrl
	e.pressed = down
	send(e)


func mouse(button: MouseButton, pos: Vector2, down: bool, ctrl := false, alt := false, shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = pos
	e.pressed = down
	e.ctrl_pressed = ctrl
	e.alt_pressed = alt
	e.shift_pressed = shift
	send(e)


func screen_of(b: Battle, p: Vector2) -> Vector2:
	return b.camera.camera.unproject_position(Vector3(p.x, 0.0, p.y))


func advance(b: Battle, seconds: float) -> void:
	for i in ceili(seconds / BattleSim.STEP):
		b._process(BattleSim.STEP)


## Side 0 `mine` at (60, 100), side 1 `theirs` at (230, 100), nobody gives the computer any order.
func battle(mine: Dictionary, theirs := { }) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.arena = Rect2(Vector2.ZERO, Vector2(300, 200))
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = mine, at = Vector2(60, 100) },
		{ faction = "dead", controller = "human", hero = "", units = theirs, at = Vector2(230, 100) },
	]
	return BattleSim.new(st)


func run(s: BattleSim, steps: int) -> void:
	for i in steps:
		s.step()


func men_of(s: BattleSim, side: int, b: int) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == side and not u.dead and u.band == b:
			out.append(u.id)
	return out


func bands_of(s: BattleSim, side: int) -> Array[int]:
	var out: Array[int] = []
	for b: int in s.sides[side].bands:
		if not men_of(s, side, b).is_empty():
			out.append(b)
	return out


## Every band of side 0 holds at its own point, facing east, and settles there.
func spread(s: BattleSim, points: Array[Vector2]) -> Array[int]:
	var bs := bands_of(s, 0)
	for i in bs.size():
		s.order_units(0, men_of(s, 0, bs[i]), BattleSim.Order.HOLD, points[i], Vector2.RIGHT)
	run(s, 600)
	return bs


func all_ids(s: BattleSim, side: int) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == side and not u.dead and u.band >= 0:
			out.append(u.id)
	return out


# ---------- the sim orders ----------


func test_alt_keeps_formation() -> void:
	var s := battle({ recruit = 80 })
	var at: Array[Vector2] = [Vector2(60, 70), Vector2(60, 110)]
	var bs := spread(s, at)
	T.eq(bs.size(), 2, "two regiments")
	var a0: Vector2 = s.sides[0].bands[bs[0]].anchor
	var a1: Vector2 = s.sides[0].bands[bs[1]].anchor
	var want := a1 - a0
	var pts := PackedVector2Array([Vector2(150, 100)])
	T.ok(s.move_route(0, all_ids(s, 0), pts, true), "the order is taken")
	run(s, 2400)
	var b0: Vector2 = s.sides[0].bands[bs[0]].anchor
	var b1: Vector2 = s.sides[0].bands[bs[1]].anchor
	T.ok(((b1 - b0) - want).length() < 2.0, "the regiments kept their places to each other (%s, was %s)" % [b1 - b0, want])
	T.ok(((b0 + b1) / 2.0).distance_to(Vector2(150, 100)) < 3.0, "and their middle stands at the point (%s)" % [(b0 + b1) / 2.0])
	# a plain order for comparison: one new line, the regiments side by side
	s.order_units(0, all_ids(s, 0), BattleSim.Order.HOLD, Vector2(200, 100), Vector2.RIGHT)
	run(s, 1200)
	var c0: Vector2 = s.sides[0].bands[bs[0]].anchor
	var c1: Vector2 = s.sides[0].bands[bs[1]].anchor
	T.ok(((c1 - c0) - want).length() > 10.0, "a plain move makes one new line")


func test_shift_queues_waypoints() -> void:
	var s := battle({ recruit = 30 })
	var b := bands_of(s, 0)[0]
	var pts := PackedVector2Array([Vector2(100, 100), Vector2(100, 150), Vector2(160, 150)])
	T.ok(s.move_route(0, men_of(s, 0, b), pts, false), "the order is taken")
	var band: Dictionary = s.sides[0].bands[b]
	var next := 0
	for i in 3000:
		s.step()
		if next < pts.size() and band.anchor.distance_to(pts[next]) < 1.5:
			next += 1
	T.eq(next, 3, "the regiment passed every point in order")
	T.ok(band.anchor.distance_to(pts[2]) < 1.5, "and stands at the last")
	# a plain order drops the rest of the route
	s.move_route(0, men_of(s, 0, b), pts, false)
	run(s, 30)
	s.order_units(0, men_of(s, 0, b), BattleSim.Order.HOLD, Vector2(40, 40), Vector2.RIGHT)
	run(s, 2400)
	T.ok(band.anchor.distance_to(Vector2(40, 40)) < 1.5, "a plain order replaces the route: it stands at the new point")


func test_ctrl_drag_route_followed() -> void:
	var raw := PackedVector2Array()
	for i in 41: # a wobbling drag from (80, 100) to (200, 140)
		var t := i / 40.0
		raw.append(Vector2(80.0 + 120.0 * t, 100.0 + 40.0 * t + (3.0 if i % 2 == 0 else -3.0)))
	var route := Battle.route_points(raw)
	T.ok(route.size() >= 3, "the drag gives several points (%d)" % route.size())
	T.eq(route[0], raw[0], "it starts where the drag did")
	T.eq(route[route.size() - 1], raw[raw.size() - 1], "it ends where the drag did")
	for i in range(1, route.size() - 1):
		T.ok(route[i].distance_to(route[i - 1]) <= GameData.ROUTE_STEP * 1.5, "points %d are about ROUTE_STEP apart" % i)
	var wobble := 0.0
	for i in range(1, route.size() - 1):
		var t := (route[i].x - 80.0) / 120.0 # the straight line's y at that x
		wobble = maxf(wobble, absf(route[i].y - (100.0 + 40.0 * t)))
	T.ok(wobble < 2.0, "smoothed: the jitter of 3 m is gone (%.2f)" % wobble)
	var s := battle({ recruit = 30 })
	var b := bands_of(s, 0)[0]
	T.ok(s.move_route(0, men_of(s, 0, b), route, false), "the order is taken")
	var band: Dictionary = s.sides[0].bands[b]
	var seen := 0
	for i in 4000:
		s.step()
		if seen < route.size() and band.anchor.distance_to(route[seen]) < 1.5:
			seen += 1
	T.eq(seen, route.size(), "the regiment followed the drawn route point by point")


func test_ctrl_click_faces_foe() -> void:
	var s := battle({ recruit = 30 }, { swarm = 20 })
	var mine := bands_of(s, 0)[0]
	var foe := bands_of(s, 1)[0]
	var key := 100000 + foe
	T.ok(s.face(0, men_of(s, 0, mine), key), "the order is taken")
	T.ok(not s.face(0, men_of(s, 0, mine), -1), "no such band: nothing")
	run(s, 1500)
	var band: Dictionary = s.sides[0].bands[mine]
	T.eq(band.order, BattleSim.Order.HOLD, "a hold, not a charge")
	var nearest := INF
	for id in men_of(s, 0, mine):
		for fid in men_of(s, 1, foe):
			nearest = minf(nearest, s.units[id].pos.distance_to(s.units[fid].pos))
	T.ok(nearest <= GameData.FACE_GAP + 3.0, "it stands up to the foe (%.1f m)" % nearest)
	T.ok(nearest > 3.0, "and not in melee (%.1f m)" % nearest)
	var fc := Vector2.ZERO
	for fid in men_of(s, 1, foe):
		fc += s.units[fid].pos
	fc /= men_of(s, 1, foe).size()
	var want: Vector2 = band.anchor.direction_to(fc)
	T.ok(rad_to_deg(absf(band.facing.angle_to(want))) < 15.0, "facing the foe (%.1f deg)" % rad_to_deg(band.facing.angle_to(want)))
	var hp := 0.0
	for u in s.units:
		hp += u.hp
	run(s, 150)
	var after := 0.0
	for u in s.units:
		after += u.hp
	T.near(after, hp, 0.001, "no blow struck in 5 s")


# ---------- the keys ----------


func test_space_keeps_camera() -> void:
	var b := start("field")
	b.select_group("rng")
	b.camera.distance = 40.0
	b.camera.focus = Vector2(100, 60)
	var distance := b.camera.distance
	var focus := b.camera.focus
	key(KEY_SPACE, true)
	T.ok(b.ranges_held, "Space shows the rings")
	T.eq(b.camera.distance, distance, "held: the distance is the same")
	T.eq(b.camera.focus, focus, "held: the focus is the same")
	key(KEY_SPACE, false)
	T.ok(not b.ranges_held, "released")
	T.eq(b.camera.distance, distance, "released: the distance is the same")
	T.eq(b.camera.focus, focus, "released: the focus is the same")


func test_double_click_centres_camera() -> void:
	var b := start("skirmish")
	var u: SimUnit = null
	for v in b.sim.units:
		if v.side == 0 and not v.dead and v.band != -1 and v != b.sim.sides[0].hero:
			u = v
			break
	var centre := Vector2.ZERO
	var n := 0
	for id in b.sim.band_ids(0, u.id):
		centre += b.sim.units[id].pos
		n += 1
	centre /= n
	b.camera.focus = centre + Vector2(25, 0)
	b.camera.distance = 40.0
	var at := b.camera.camera.unproject_position(Vector3(u.pos.x, b.view.ground_height_at(u.pos) + 1.0, u.pos.y))
	for i in 2:
		mouse(MOUSE_BUTTON_LEFT, at, true)
		mouse(MOUSE_BUTTON_LEFT, at, false)
	T.ok(b.camera.focus.distance_to(centre) < 1.0, "the camera is on the regiment (%s, regiment %s)" % [b.camera.focus, centre])
	T.eq(b.camera.distance, 40.0, "the distance is kept")


func test_groups_start_empty() -> void:
	var b := start("skirmish")
	T.ok(b.group_slots.is_empty(), "no group in a new battle")
	b.select_units([] as Array[int])
	key(KEY_1, true)
	key(KEY_1, false)
	T.ok(b.selection.is_empty(), "N selects nothing while its group is empty")


func test_ctrl_number_saves_group() -> void:
	var b := start("skirmish")
	b.select_group("inf")
	var ids := b.selection.duplicate()
	T.ok(not ids.is_empty(), "infantry selected")
	key(KEY_2, true, true)
	key(KEY_2, false, true)
	T.eq(b.group_slots.get(2), ids, "Ctrl+2 saved the selection as group 2")
	b.select_units([] as Array[int])
	key(KEY_2, true)
	key(KEY_2, false)
	T.eq(b.selection, ids, "2 selects it")
	var heads: Array[int] = []
	for g in b.hud.card_groups():
		heads.append(g.slot)
	T.ok(2 in heads, "its box shows under its number")
	T.ok(0 in heads, "the regiments in no group are boxed as Ungrouped (slot 0)")
	T.ok(b.hud.bar.head(2).text.begins_with("2"), "the heading of group 2 is numbered")
	T.eq(b.hud.bar.head(0).text, "Ungrouped", "and the rest are Ungrouped")


func test_ctrl_right_click_on_foe_faces_it() -> void:
	var b := start("field")
	b.select_group("inf")
	var foe: SimUnit = null
	for v in b.sim.units:
		if v.side != 0 and not v.dead and v.band != -1:
			foe = v
			break
	var from := Vector2.ZERO
	for id in b.selection:
		from += b.sim.units[id].pos / b.selection.size()
	var at := b.camera.camera.unproject_position(Vector3(foe.pos.x, b.view.ground_height_at(foe.pos) + 1.0, foe.pos.y))
	mouse(MOUSE_BUTTON_RIGHT, at, true, true)
	mouse(MOUSE_BUTTON_RIGHT, at, false, true)
	T.eq(b.sim.order_of(0, "inf"), BattleSim.Order.HOLD, "Ctrl + right click on a foe: a hold, no charge")
	var band: Dictionary = b.sim.sides[0].bands[b.sim.units[b.selection[0]].band]
	var centre := Vector2.ZERO
	var n := 0
	for v in b.sim.units:
		if v.side == foe.side and v.band == foe.band and not v.dead:
			centre += v.pos
			n += 1
	centre /= n
	T.ok(band.goal_facing.dot(from.direction_to(centre)) > 0.99, "turned to the foe regiment")
