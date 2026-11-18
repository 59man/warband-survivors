extends RefCounted
## Stair doors (phase C Ruling 8): doors on the town side of the wall (CityLayouts.stair_spots). A defender band ordered
## onto the wall during the battle walks to the nearest door, climbs for GameData.STAIR_TIME and takes the wall places
## nearest the point; an order to the ground brings it down through the nearest door; attackers on the wall-top go down
## by the nearest door. Nobody passes a door with a foe standing on it (Review Focus 3).


## A siege of the TOWN held by side 1 (`defenders`), attacked by side 0 (`attackers`) far outside; both sides "human",
## so nobody gives orders but the test.
func siege(attackers: Dictionary, defenders: Dictionary) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = attackers },
		{ faction = "dead", controller = "human", hero = "", units = defenders },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.sides[0].at = st.keep.pos + Vector2(-75, 0)
	return BattleSim.new(st)


func ids_of(s: BattleSim, side: int) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == side and not u.structure and not u.dead:
			out.append(u.id)
	return out


## The defender's units `ids`, placed on the ground in the town (deployment) `back` metres behind the wall's inner face.
func to_ground(s: BattleSim, ids: Array[int], back := 20.0) -> void:
	var p := Vector2(s.gate_rect.end.x + back, s.gate_rect.get_center().y + 30.0)
	T.ok(s.deploy_line(1, ids, p, p), "placed on the ground")
	for id in ids:
		T.ok(not s.units[id].on_wall, "unit %d on the ground" % id)


## A point on the wall-top north of the gate, between the towers.
func wall_point(s: BattleSim) -> Vector2:
	return Vector2(s.gate_rect.get_center().x, s.gate_rect.get_center().y + 30.0)


func nearest_door(s: BattleSim, p: Vector2) -> int:
	var best := -1
	for k in s.doors.size():
		if best < 0 or p.distance_squared_to(s.doors[k]) < p.distance_squared_to(s.doors[best]):
			best = k
	return best


func test_stair_spots() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var spots := CityLayouts.stair_spots(l)
		T.ok(spots.size() >= 2, "%s: %d doors" % [size, spots.size()])
		var face: float = l.wall_x + CityLayouts.WALL_T / 2.0
		for p in spots:
			T.ok(p.x > face and p.x <= face + 3.0, "%s: door %s on the town side within 3 m of the wall" % [size, p])
			T.ok(absf(p.y - l.gate_y) > CityLayouts.GATE_W / 2.0, "%s: door %s not in the gateway" % [size, p])
			for y: float in l.towers:
				T.ok(absf(p.y - y) > CityLayouts.TOWER_SIZE / 2.0, "%s: door %s not before a tower" % [size, p])
		var st := BattleSetup.new()
		st.sides = [{ units = { recruit = 5 } }, { units = { recruit = 5 } }]
		st.add_city(l, 1, 1, 3000.0)
		var s := BattleSim.new(st)
		T.eq(s.doors.size(), spots.size(), "%s: the battle has every door" % size)
		for p in s.doors:
			T.ok(s.inner.has_point(p) and not s.nav.is_blocked(p), "%s: door %s on free ground in the town" % [size, p])
		var none := BattleSetup.new()
		none.sides = st.sides
		none.add_city(l, 1, 0, 3000.0)
		T.eq(BattleSim.new(none).doors.size(), 0, "%s: no wall, no doors" % size)


## A band on the ground ordered onto the wall: each unit reaches the door nearest the point (within STAIR_R), is on the
## wall-top STAIR_TIME later at that door's top, and walks to the free wall places nearest the point.
func test_order_up_stairs() -> void:
	T.near(GameData.STAIR_TIME, 3.0, 0.001, "three seconds on the stairs")
	var s := siege({ spearman = 4 }, { archer = 6 })
	var ids := ids_of(s, 1)
	to_ground(s, ids)
	var p := wall_point(s)
	var k := nearest_door(s, p)
	var want: Array[Vector2] = []
	for q in s.wall_spots + s.tower_spots:
		want.append(q)
	want.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(p) < b.distance_squared_to(p))
	want.resize(ids.size())
	T.ok(s.wall_order(1, ids, p, p), "a wall order")
	var at_door := { }
	var up := { }
	while s.time < 60.0 and up.size() < ids.size():
		s.step()
		for id in ids:
			var u := s.units[id]
			if not at_door.has(id) and u.stair > 0.0:
				at_door[id] = s.time
				T.ok(u.pos.distance_to(s.doors[k]) <= GameData.STAIR_R, "unit %d at the door: %s" % [id, u.pos])
			if not up.has(id) and u.on_wall:
				up[id] = s.time
				var top := Vector2(s.gate_rect.get_center().x, s.doors[k].y)
				T.ok(u.pos.distance_to(top) < 0.5, "unit %d comes out at the door's top: %s" % [id, u.pos])
	T.eq(up.size(), ids.size(), "all up within 60 s")
	for id in ids:
		T.ok(at_door.has(id), "unit %d used the door" % id)
		var dt: float = up.get(id, 0.0) - at_door.get(id, 0.0)
		T.ok(dt >= GameData.STAIR_TIME - 0.05 and dt <= GameData.STAIR_TIME + 0.1, "unit %d %.2f s on the stairs" % [id, dt])
	var end := s.time + 20.0
	while s.time < end:
		s.step()
	for id in ids:
		var u := s.units[id]
		T.ok(u.on_wall, "unit %d still up" % id)
		T.ok(u.slot in want, "unit %d takes a place nearest the point: %s" % [id, u.slot])
		T.ok(u.pos.distance_to(u.slot) < 0.6, "unit %d stands at its place: %s / %s" % [id, u.pos, u.slot])
	T.eq(s.band_ids(1, ids[0]).size(), ids.size(), "one band on the wall, it takes orders")


## Wall units take orders now: an order to the ground brings them down through the nearest door, STAIR_TIME after they
## reach its top, onto the door's spot, and then they go to their order. Halt keeps them on the wall. The computer's
## group orders (group_ids without with_wall) still leave them alone.
func test_order_down_stairs() -> void:
	var s := siege({ spearman = 4 }, { archer = 6 })
	var ids := ids_of(s, 1)
	for id in ids:
		T.ok(s.units[id].on_wall, "posted on the wall")
	T.eq(s.group_ids(1, "rng").size(), 0, "the computer's group orders pass wall units by")
	T.eq(s.group_ids(1, "rng", true).size(), ids.size(), "a person's selection has them")
	T.eq(s.band_ids(1, ids[0]).size(), ids.size(), "the posted wall units are one band")
	s.halt_units(1, ids)
	for i in 30:
		s.step()
	for id in ids:
		T.ok(s.units[id].on_wall, "halted: still on the wall")
	var hold: Vector2 = s.keep.pos
	s.order_units(1, ids, BattleSim.Order.HOLD, hold)
	var down := { }
	while s.time < 60.0 and down.size() < ids.size():
		s.step()
		for id in ids:
			var u := s.units[id]
			if not down.has(id) and not u.on_wall:
				down[id] = s.time
				var k := nearest_door(s, u.pos)
				T.ok(u.pos.distance_to(s.doors[k]) < 0.5, "unit %d comes out at a door: %s" % [id, u.pos])
				T.ok(s.time >= GameData.STAIR_TIME, "not before STAIR_TIME: %.2f" % s.time)
	T.eq(down.size(), ids.size(), "all down within 60 s")
	var end := s.time + 30.0
	while s.time < end:
		s.step()
	for id in ids:
		T.ok(s.units[id].pos.distance_to(hold) < 10.0, "unit %d at its hold: %s" % [id, s.units[id].pos])


## Review Focus 3: a foe on every door. The band waits at a door (no teleport through foes, nobody on the stairs) until
## one door is clear, then goes up through it.
func test_stair_blocked() -> void:
	var s := siege({ spearman = 40 }, { archer = 6 })
	var ids := ids_of(s, 1)
	to_ground(s, ids)
	var foes := ids_of(s, 0)
	var at_k := { } # door to its blockers
	for k in s.doors.size():
		var two: Array[int] = [foes[2 * k], foes[2 * k + 1]]
		at_k[k] = two
		for id in two:
			var u := s.units[id]
			u.hp = 1.0e9
			u.max_hp = 1.0e9
			u.dmg = 0.0
			u.pos = s.doors[k]
		s.order_units(0, two, BattleSim.Order.HOLD, s.doors[k])
	var p := wall_point(s)
	T.ok(s.wall_order(1, ids, p, p), "a wall order")
	while s.time < 30.0:
		s.step()
		for id in ids:
			var u := s.units[id]
			T.ok(not u.on_wall and u.stair <= 0.0, "unit %d stays off the stairs at %.1f s" % [id, s.time])
	for id in ids:
		var u := s.units[id]
		var k := nearest_door(s, u.pos)
		T.ok(u.pos.distance_to(s.doors[k]) < 8.0, "unit %d waits at a door: %s" % [id, u.pos])
	var free := nearest_door(s, p)
	for id: int in at_k[free]:
		s._die(s.units[id])
	var end := s.time + 30.0
	while s.time < end:
		s.step()
	for id in ids:
		T.ok(s.units[id].on_wall, "unit %d up once the door is clear" % id)


## An attacker on the wall-top with nobody to fight there walks to the nearest door's top and comes down onto its spot
## STAIR_TIME later, `went_down` (it opens the gate from inside, see test_ladders.gd).
func test_attackers_go_down_by_a_door() -> void:
	var s := siege({ spearman = 1 }, { rider = 1 })
	var u := s.units[ids_of(s, 0)[0]]
	var rider := s.units[ids_of(s, 1)[0]]
	rider.pos = s.keep.pos
	s.order_units(1, [rider.id], BattleSim.Order.HOLD, s.keep.pos)
	s._put_on_wall(u, Vector2(s.gate_rect.get_center().x, s.gate_rect.get_center().y + 20.0))
	var k := nearest_door(s, u.pos)
	var t0 := s.time
	while s.time < 30.0 and u.on_wall:
		s.step()
	T.ok(not u.on_wall, "down within 30 s")
	T.ok(u.went_down, "went_down")
	T.ok(u.pos.distance_to(s.doors[k]) < 0.5, "at the nearest door: %s" % u.pos)
	T.ok(s.time - t0 >= GameData.STAIR_TIME, "took the stairs: %.2f s" % (s.time - t0))


## Review fix (phase C close): a ground shooter's weak melee (min_reach) never reaches a unit on the wall-top: arrows
## from the wall foot stay arrows (WALL_TOP: "melee from the ground cannot reach it").
func test_no_weak_melee_against_the_wall_top() -> void:
	var s := siege({ archer = 1 }, { spearman = 6 })
	var ids := ids_of(s, 1)
	to_ground(s, ids)
	var p := wall_point(s)
	T.ok(s.wall_order(1, ids, p, p), "a wall order")
	while s.time < 60.0 and not s.units[ids[0]].on_wall:
		s.step()
	var d := s.units[ids[0]]
	T.ok(d.on_wall, "the defender is up")
	var a: SimUnit = null
	for u in s.units:
		if u.side == 0 and u.ranged:
			a = u
	a.pos = d.pos + Vector2(-2.0, 0.0) # at the wall foot, inside min_reach
	T.ok(a.pos.distance_to(d.pos) <= a.min_reach + d.radius, "inside min_reach")
	T.ok(not s.hits_melee(a, d), "no weak melee up onto the wall-top")
	var g := s.units[ids[1]]
	if g.on_wall:
		s._land(g, a.pos + Vector2(-2.0, 0.0))
	T.ok(s.hits_melee(a, g), "the same shooter does fight a foe on the ground")


## Review fix (phase C close): shapes do not stack with the wall-top's guard; a shape order to wall troops leaves
## them in line (half arrow damage once, not twice), and they keep their wall speed.
func test_no_shape_on_the_wall_top() -> void:
	var s := siege({ spearman = 1 }, { spearman = 4 })
	var ids := ids_of(s, 1)
	to_ground(s, ids)
	var p := wall_point(s)
	T.ok(s.wall_order(1, ids, p, p), "a wall order")
	while s.time < 60.0:
		s.step()
		var all_up := true
		for id in ids:
			all_up = all_up and s.units[id].on_wall
		if all_up:
			break
	s.set_shape(1, ids, "wall")
	for id in ids:
		T.ok(s.units[id].on_wall, "unit %d up" % id)
		T.eq(s.units[id].shape, "line", "unit %d stays in line on the wall-top" % id)
