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
	var p := Vector2(s.gate_rect.end.x + back, s.gate_rect.get_center().y)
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
		var town := Rect2(l.size * -0.5, l.size)
		for p in spots:
			T.ok(town.has_point(p) and not town.grow(-3.0).has_point(p), "%s: door %s on the town side within 3 m of the wall" % [size, p])
			for r in CityLayouts.gate_rects(l):
				T.ok(not r.grow(2.0).has_point(p), "%s: door %s not in a gateway" % [size, p])
			for t: Vector2 in l.towers:
				T.ok(not CityLayouts.tower_rect(l, t).grow(1.9).has_point(p), "%s: door %s not before a tower" % [size, p])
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
	var used := { } # unit to the door it took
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
				used[id] = nearest_door(s, u.pos)
				T.ok(u.pos.distance_to(s.doors[used[id]]) <= GameData.STAIR_R, "unit %d at a door: %s" % [id, u.pos])
				T.ok(s.doors[used[id]].distance_to(p) < 12.0, "unit %d took a door by the point: %s" % [id, u.pos])
			if not up.has(id) and u.on_wall:
				up[id] = s.time
				T.ok(u.pos.distance_to(s._door_top(used[id])) < 0.5, "unit %d comes out at the door's top: %s" % [id, u.pos])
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
	var at_k := { } # door to its blockers
	for k in s.doors.size():
		# phase E Task 2: an order moves a whole regiment, so each blocker is a man of his own (a spawned regiment of one)
		var two: Array[int] = [s.spawn("spearman", 0, s.doors[k]).id, s.spawn("spearman", 0, s.doors[k]).id]
		at_k[k] = two
		for id in two:
			var u := s.units[id]
			u.hp = 1.0e9
			u.max_hp = 1.0e9
			u.dmg = 0.0
			s.order_units(0, [id] as Array[int], BattleSim.Order.HOLD, s.doors[k])
	var p := wall_point(s)
	T.ok(s.wall_order(1, ids, p, p), "a wall order")
	while s.time < 30.0:
		for k: int in at_k: # a foe in reach would draw them off the spot
			for id: int in at_k[k]:
				s._teleport(s.units[id], s.doors[k])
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


## A siege of the TOWN where side 1 (the defenders) has a person's Captain (`controller` "human"), standing on the ground
## in the town, 8 m east of the door `k`; the attackers (side 0) are `foes` far outside.
func captain_siege(k := 0) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "dead", controller = "human", hero = "", units = { spearman = 40 } },
		{ faction = "humans", controller = "human", hero = "hero", units = { archer = 2 } },
	]
	# phase E Task 2: the first spearman a regiment of his own, so a test can order him alone
	st.sides[0].regiments = [{ key = "spearman", men = 1, id = -1 }, { key = "spearman", men = 39, id = -1 }]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.sides[0].at = st.keep.pos + Vector2(-75, 0)
	var s := BattleSim.new(st)
	var h: SimUnit = s.sides[1].hero
	T.ok(h != null and not h.on_wall, "the Captain starts on the ground")
	s._teleport(h, s.doors[k] + Vector2(3.5, 0.0)) # on the street inside the wall
	return s


## Ruling 6: the Captain is in STAIR_GROUPS (and the posts' WALL_GROUPS leave him out).
func test_stair_groups() -> void:
	for g in ["rng", "inf", "hero"]:
		T.ok(g in GameData.STAIR_GROUPS, g + " takes the stairs")
	T.ok(not ("cav" in GameData.STAIR_GROUPS), "riders do not")
	T.ok(not ("hero" in GameData.WALL_GROUPS), "the deployment posts do not take the Captain")
	T.near(GameData.STAIR_ENTER, 0.5, 0.001, "half a second at a door")


## A wall order that has the Captain walks him to the door nearest the point and up it in STAIR_TIME; he stands on the
## wall-top at the door's top.
func test_captain_wall_order() -> void:
	var s := captain_siege()
	var h: SimUnit = s.sides[1].hero
	var p := wall_point(s)
	var k := nearest_door(s, p)
	T.ok(s.wall_order(1, [h.id] as Array[int], p, p), "a wall order with the Captain")
	var at_door := -1.0
	var up := -1.0
	while s.time < 40.0 and up < 0.0:
		s.step()
		if at_door < 0.0 and h.stair > 0.0:
			at_door = s.time
			T.ok(h.pos.distance_to(s.doors[k]) <= GameData.STAIR_R, "at the door: %s" % h.pos)
		if h.on_wall:
			up = s.time
	T.ok(up > 0.0, "the Captain is up within 40 s")
	T.ok(at_door > 0.0, "he used the door")
	T.ok(absf(up - at_door - GameData.STAIR_TIME) <= 0.1, "%.2f s on the stairs" % (up - at_door))
	T.ok(h.pos.distance_to(s._door_top(k)) < 0.5, "he comes out at the door's top: %s" % h.pos)
	T.ok(h.band == -1, "the Captain stays in no band")
	for i in 60: # nobody pulls him down again, and without steering he stays put
		s.step()
	T.ok(h.on_wall and h.stair <= 0.0, "still up")


## A wall order of only a Captain already on the wall changes nothing and says so.
func test_captain_wall_order_does_not_move_him_on_the_wall() -> void:
	var s := captain_siege()
	var h: SimUnit = s.sides[1].hero
	s._put_on_wall(h, s._door_top(0))
	var p := wall_point(s)
	T.ok(not s.wall_order(1, [h.id] as Array[int], p, p), "nothing to order")
	T.ok(h.on_wall and h.up_to == Vector2.INF, "he stays")


## Captain mode: steering him into a door's spot climbs after STAIR_ENTER (not before), STAIR_TIME later he is on the
## wall-top at the door's top; steering him onto the top spot climbs down the same way, onto the door's spot.
func test_captain_mode_climbs_and_descends() -> void:
	var s := captain_siege()
	var h: SimUnit = s.sides[1].hero
	var k := 0
	s.set_hero_move(1, Vector2.LEFT) # west, to the door
	var enter := -1.0
	var started := -1.0
	var up := -1.0
	while s.time < 20.0 and up < 0.0:
		s.step()
		if enter < 0.0 and h.pos.distance_to(s.doors[k]) <= GameData.STAIR_R:
			enter = s.time
			s.set_hero_move(1, Vector2.ZERO) # stops in the spot: the stairs count only while he stands still
		if started < 0.0 and h.stair > 0.0:
			started = s.time
		if h.on_wall:
			up = s.time
	T.ok(enter > 0.0 and started > 0.0, "he walked into the door's spot and the stairs began")
	T.ok(absf(started - enter - GameData.STAIR_ENTER) <= 0.1, "%.2f s at the door before the stairs" % (started - enter))
	T.ok(absf(up - started - GameData.STAIR_TIME) <= 0.1, "%.2f s on the stairs" % (up - started))
	T.ok(h.pos.distance_to(s._door_top(k)) < 0.5, "at the door's top: %s" % h.pos)
	# he stands on the top spot and does not go straight down again
	for i in 60:
		s.step()
	T.ok(h.on_wall and h.stair <= 0.0, "he does not ride back down while still at the top")
	# walks away along the wall-top, then back onto the top spot: down after STAIR_ENTER
	s.set_hero_move(1, Vector2.DOWN)
	for i in 45: # 1.5 s at 9.5 m/s: well past STAIR_R
		s.step()
	T.ok(h.on_wall and h.stair <= 0.0 and h.pos.distance_to(s._door_top(k)) > GameData.STAIR_R, "away on the wall")
	T.ok(h.pos.x > s.gate_rect.position.x and h.pos.x < s.gate_rect.end.x, "on the wall-top: %s" % h.pos)
	enter = -1.0
	started = -1.0
	var down := -1.0
	while s.time < 40.0 and down < 0.0:
		if enter < 0.0:
			s.set_hero_move(1, h.pos.direction_to(s._door_top(k))) # steers at the top spot
		s.step()
		if enter < 0.0 and h.pos.distance_to(s._door_top(k)) <= GameData.STAIR_R:
			enter = s.time
			s.set_hero_move(1, Vector2.ZERO) # stands on the spot
		if started < 0.0 and h.stair > 0.0:
			started = s.time
		if not h.on_wall:
			down = s.time
	T.ok(enter > 0.0 and started > 0.0 and down > 0.0, "he walked onto the top spot and came down")
	T.ok(absf(started - enter - GameData.STAIR_ENTER) <= 0.1, "%.2f s at the top spot" % (started - enter))
	T.ok(absf(down - started - GameData.STAIR_TIME) <= 0.1, "%.2f s on the stairs down" % (down - started))
	T.ok(h.pos.distance_to(s.doors[k]) < 0.5, "on the door's spot: %s" % h.pos)


## A foe on the ground at the door stops him (up and down): he waits, and goes when it is gone.
func test_foe_at_the_door_stops_the_captain() -> void:
	var s := captain_siege()
	var h: SimUnit = s.sides[1].hero
	var k := 0
	var foe := s.units[ids_of(s, 0)[0]] # a regiment of one (captain_siege), as an order moves a whole regiment
	foe.hp = 1.0e9
	foe.max_hp = 1.0e9
	foe.dmg = 0.0
	foe.pos = s.doors[k] + Vector2(0.0, 1.0)
	s.order_units(0, [foe.id] as Array[int], BattleSim.Order.HOLD, foe.pos)
	s.set_hero_move(1, Vector2.LEFT)
	while h.pos.distance_to(s.doors[k]) > GameData.STAIR_R and s.time < 6.0:
		s.step()
	s.set_hero_move(1, Vector2.ZERO) # stands in the spot
	var end0 := s.time + 6.0
	while s.time < end0:
		s.step()
		T.ok(not h.on_wall and h.stair <= 0.0, "no stairs with a foe on the door at %.1f s" % s.time)
	T.ok(h.pos.distance_to(s.doors[k]) <= GameData.STAIR_R, "he waits in the door's spot: %s" % h.pos)
	s._die(foe)
	var end := s.time + 5.0
	while s.time < end and not h.on_wall:
		s.step()
	T.ok(h.on_wall, "up once the door is clear")


## Walking past a door at full speed does not take the stairs (they count only while he stands still in the spot), on
## the ground and on the wall-top, through the middle of the spot and 0.8 m beside it.
func test_captain_walking_past_a_door_does_not_take_the_stairs() -> void:
	for on_wall in [false, true]:
		for off: float in [0.0, 0.8]:
			var s := captain_siege(4) # a door with 8 m of wall street on both sides
			var h: SimUnit = s.sides[1].hero
			var spot: Vector2 = s._door_top(4) if on_wall else s.doors[4]
			var from := spot + Vector2(off, -8.0)
			if on_wall:
				s._put_on_wall(h, from)
			else:
				s._teleport(h, from)
			s.set_hero_move(1, Vector2.DOWN)
			var passed := false
			for i in 60: # 2 s at 9.5 m/s: through the spot and out of it
				s.step()
				passed = passed or h.pos.y > spot.y + 3.0
				T.ok(
					h.stair <= 0.0 and h.on_wall == on_wall,
					"wall %s offset %.1f: no stairs at %.2f s, at %s" % [on_wall, off, s.time, h.pos],
				)
			T.ok(passed, "wall %s offset %.1f: he walked through the spot (%s)" % [on_wall, off, h.pos])


## A siege where side 0 has a foe (unkillable, harmless) standing on every door's spot and the Captain has a wall order
## to the nearest door; every door is blocked, so he waits in the spot of one.
func blocked_wall_order() -> Array:
	var s := captain_siege()
	var h: SimUnit = s.sides[1].hero
	var foes: Array[SimUnit] = []
	for k in s.doors.size():
		var foe := s.units[ids_of(s, 0)[k]]
		foe.hp = 1.0e9
		foe.max_hp = 1.0e9
		foe.dmg = 0.0
		s._teleport(foe, s.doors[k] + Vector2(0.0, 1.0))
		s.order_units(0, [foe.id] as Array[int], BattleSim.Order.HOLD, foe.pos)
		foes.append(foe)
	var p := wall_point(s)
	T.ok(s.wall_order(1, [h.id] as Array[int], p, p), "a wall order with the Captain")
	var end := s.time + 8.0
	while s.time < end:
		for k in foes.size():
			s._teleport(foes[k], s.doors[k] + Vector2(0.0, 1.0)) # the Captain's push would shove them off the spots
		s.step()
	T.ok(not h.on_wall and h.stair <= 0.0 and h.up_to != Vector2.INF, "stuck at a blocked door on his way up")
	return [s, foes]


## A Captain on his way up a wall order can be steered at once: the order ends, he moves.
func test_steering_frees_the_captain_from_a_wall_order() -> void:
	var r := blocked_wall_order()
	var s: BattleSim = r[0]
	var h: SimUnit = s.sides[1].hero
	var before := h.pos
	s.set_hero_move(1, Vector2.RIGHT)
	T.ok(h.up_to == Vector2.INF, "steering ends the wall order")
	for i in 30:
		s.step()
	T.ok(h.pos.x > before.x + 5.0, "he walks where he is steered: %s from %s" % [h.pos, before])
	s.set_hero_move(1, Vector2.ZERO)
	var at := h.pos
	for i in 60:
		s.step()
	T.ok(h.pos.distance_to(at) < 0.5 and not h.on_wall, "and is not pulled back to the door: %s" % h.pos)


## On his way up a wall order the Captain hits a foe in reach (the foe on the door blocks the stairs).
func test_captain_hits_a_foe_on_his_way_up() -> void:
	var r := blocked_wall_order()
	var dealt := 0.0
	for foe: SimUnit in r[1]:
		dealt += 1.0e9 - foe.hp
	# 8 s next to the foes: about 525 damage dealt; the one opening hit before the order's walk takes hold is 195
	# (both times TROOP_DMG_SCALE at the battle pace: 105 and 39, 89 measured)
	T.ok(dealt > 300.0 * GameData.TROOP_DMG_SCALE, "the Captain kept hitting foes in reach while waiting at the door: %.0f damage" % dealt)


## A foe standing on the wall-top at a door's top stops the Captain going down, as one on the ground does.
func test_foe_on_the_door_top_stops_the_captain_going_down() -> void:
	var s := captain_siege()
	var h: SimUnit = s.sides[1].hero
	var k := 0
	var foe := s.units[ids_of(s, 0)[0]]
	foe.hp = 1.0e9
	foe.max_hp = 1.0e9
	foe.dmg = 0.0
	s._put_on_wall(foe, s._door_top(k) + Vector2(0.0, 1.0))
	s._put_on_wall(h, s._door_top(k) + Vector2(0.0, -1.0))
	T.ok(foe.on_wall and h.on_wall, "both on the wall-top")
	var end := s.time + 4.0
	while s.time < end:
		s.step()
		T.ok(h.on_wall and h.stair <= 0.0, "no stairs with a foe on the door's top at %.1f s" % s.time)
	s._die(foe)
	end = s.time + 5.0
	while s.time < end and h.on_wall:
		s.step()
	T.ok(not h.on_wall, "down once the top is clear")
