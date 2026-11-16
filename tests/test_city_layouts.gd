extends RefCounted
## One layout per city size (CityLayouts.BY_SIZE): the walls close the ring, the gate is the only way in, the buildings
## and the keep stand inside, towers stand on the wall, a big garrison and a big army both spawn on free ground, a
## battle ends, and the city screen's plan fits its panel.

const SCREEN := Rect2(0, 0, 1280, 800)
const STEP_CAP := 20 * 60 * 30 # 20 minutes of sim time at 30 Hz: the siege time limit may not be in every branch

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func _setup(layout: Dictionary, attackers: int, defenders: int, controller := "ai") -> BattleSetup:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{
			faction = "humans",
			controller = controller,
			hero = "",
			units = { recruit = attackers },
			at = Vector2.ZERO,
		},
		{
			faction = "dead",
			controller = controller,
			hero = "",
			units = { recruit = defenders },
			at = Vector2.ZERO,
		},
	]
	st.arena = BattleSetup.arena_for(attackers + defenders)
	st.add_city(layout, 1, 1, 3000.0, 9)
	return st


func _grid(st: BattleSetup) -> NavGrid:
	var n := NavGrid.new(st.arena)
	for b: Dictionary in st.blocks:
		n.set_blocked(b.rect, true)
	return n


func _tower_rect(p: Vector2) -> Rect2:
	return Rect2(
		p - Vector2.ONE * BattleSetup.TOWER_SIZE / 2.0,
		Vector2.ONE * BattleSetup.TOWER_SIZE,
	)


func _all_rects(l: Dictionary) -> Array[Rect2]:
	var rects: Array[Rect2] = [l.gate, l.keep.rect]
	rects.append_array(l.walls)
	for b: Dictionary in l.buildings:
		rects.append(b.rect)
	for p: Vector2 in l.towers:
		rects.append(_tower_rect(p))
	return rects


func _count(l: Dictionary, piece: String) -> int:
	return l.buildings.filter(
		func(b: Dictionary) -> bool:
			return b.piece == piece,
	).size()


func test_every_size_has_a_layout() -> void:
	for size in ["village", "town", "city"]:
		T.ok(CityLayouts.BY_SIZE.has(size), "a layout for " + size)
	var keys: Array = CityLayouts.TOWN.keys()
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		for k: String in keys:
			T.ok(l.has(k), "%s has %s" % [size, k])


func test_sizes_grow() -> void:
	var v: Dictionary = CityLayouts.VILLAGE
	var t: Dictionary = CityLayouts.TOWN
	var c: Dictionary = CityLayouts.CITY
	T.ok(v.inner.size.x < t.inner.size.x and t.inner.size.x < c.inner.size.x, "wider")
	T.ok(
		v.keep.rect.size.x < t.keep.rect.size.x and t.keep.rect.size.x < c.keep.rect.size.x,
		"bigger keeps",
	)
	T.eq(v.towers.size(), 2, "village tower places")
	T.eq(c.towers.size(), 6, "city tower places")
	T.eq(_count(v, "house"), 2, "village houses")
	T.eq(_count(c, "house"), 8, "city houses")
	for l: Dictionary in [v, t, c]:
		T.eq(_count(l, "barracks"), 1, "one barracks")
		T.eq(_count(l, "market"), 1, "one market")


func test_the_gate_is_the_only_way_in() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var st := _setup(l, 1, 1)
		var n := _grid(st)
		var from: Vector2 = st.keep.pos - l.keep.zone + l.attack_at
		T.eq(n.waypoint(from, st.keep.pos), Vector2.INF, size + ": the walls close the ring")
		n.set_blocked(st.gate.rect, false)
		T.ok(n.waypoint(from, st.keep.pos) != Vector2.INF, size + ": open gate, a way in")


func test_the_gate_faces_west() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var west := 0.0
		for w: Rect2 in l.walls:
			west = minf(west, w.position.x)
		T.eq(l.gate.position.x, west, size + ": gate on the west wall")
		T.near(l.gate.get_center().y, 0.0, 0.001, size + ": gate in the middle")
		T.ok(l.defend_at.x > l.gate.end.x, size + ": defenders start inside")
		T.ok(l.attack_at.x < l.gate.position.x, size + ": attackers start west of the gate")


func test_metres_are_even() -> void: # (the town predates this rule; the gate is 6 m wide like the kit's gate piece, edges at +-3)
	for size in ["village", "city"]:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var rects := _all_rects(l)
		rects.append(l.inner)
		for r in rects:
			for v: float in [r.position.x, r.position.y, r.end.x, r.end.y]:
				if absf(v) != 3.0:
					T.ok(
						is_zero_approx(fposmod(v, NavGrid.CELL)),
						"%s: %s on the 2 m grid" % [size, r],
					)


func test_buildings_and_keep_inside_and_apart() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		T.ok(l.inner.encloses(l.keep.rect), size + ": keep inside")
		var rects: Array[Rect2] = [l.keep.rect]
		for b: Dictionary in l.buildings:
			T.ok(l.inner.encloses(b.rect), "%s: %s inside" % [size, b.piece])
			rects.append(b.rect)
		for i in rects.size():
			for j in range(i + 1, rects.size()):
				T.ok(not rects[i].intersects(rects[j]), "%s: blocks %d and %d apart" % [size, i, j])


func test_keep_zone_is_free() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var st := _setup(l, 1, 1)
		var n := _grid(st)
		for i in 8:
			var p: Vector2 = st.keep.pos + Vector2.RIGHT.rotated(TAU * i / 8.0) * st.keep.r * 0.9
			T.ok(not n.is_blocked(p), "%s: keep zone free at %s" % [size, p])
		T.ok(not n.is_blocked(st.keep.pos), size + ": keep.pos free")
		T.ok(st.inner.has_point(st.keep.pos), size + ": keep.pos inside")


func test_towers_stand_on_a_wall() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		for p: Vector2 in l.towers:
			T.ok(
				l.walls.any(
					func(w: Rect2) -> bool:
						return w.has_point(p),
				),
				"%s: tower %s on a wall" % [size, p],
			)
		var st := _setup(l, 1, 1)
		T.eq(st.towers.size(), l.towers.size(), size + ": every place becomes a tower")


func test_the_city_fits_the_arena() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var st := _setup(CityLayouts.BY_SIZE[size], 1000, 1000)
		for b: Dictionary in st.blocks:
			T.ok(st.arena.encloses(b.rect), "%s: %s inside the arena" % [size, b.piece])
		for d in st.sides:
			T.ok(st.arena.grow(-4.0).has_point(d.at), "%s: a side starts inside the arena" % size)


func test_nobody_spawns_in_blocked_ground() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var s := BattleSim.new(_setup(CityLayouts.BY_SIZE[size], 1000, 1000))
		var bad := 0
		var n := 0
		for u in s.units:
			if not u.structure:
				n += 1
				bad += 1 if s.nav_for(u.side).is_blocked(u.pos) else 0
		T.eq(n, 2000, size + ": 2000 troops")
		T.eq(bad, 0, size + ": nobody in blocked ground")


func test_a_battle_ends() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var s := BattleSim.new(_setup(CityLayouts.BY_SIZE[size], 60, 60))
		var steps := 0
		while not s.over() and steps < STEP_CAP:
			s.step()
			steps += 1
		T.ok(s.over(), "%s: ended after %.0f s" % [size, s.time])


func test_the_start_cities_use_the_sizes() -> void:
	var sizes: Array = CampaignData.START.cities.map(
		func(c: Dictionary) -> String:
			return c.size,
	)
	T.eq(sizes[1], "village", "node 1, unowned")
	T.eq(sizes[2], "city", "node 2, the Dead's home")
	for s: String in sizes:
		T.ok(CityLayouts.BY_SIZE.has(s), "a layout for " + s)


func test_the_plan_fits_the_panel() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		for r in _all_rects(l).slice(0, _all_rects(l).size() - l.towers.size()): # a tower place's button is clamped
			var px := CityScreen.plan_px(l, r)
			T.ok(
				CityScreen.PLAN_RECT.encloses(px),
				"%s: %s drawn inside the plan, at %s" % [size, r, px],
			)
		var c := Campaign.create(1)
		c.state.cities[0].size = size
		var s := CityScreen.new()
		vp.add_child(s)
		s.open(c, 0)
		var keys: Array = CampaignData.BUILDINGS.keys()
		for i in keys.size():
			var b := s.build_button(keys[i])
			T.ok(
				SCREEN.encloses(b.get_global_rect()),
				"%s: place %s inside 1280x800" % [size, keys[i]],
			)
			T.ok(CityScreen.PLAN_RECT.encloses(b.get_global_rect()), "%s: place %s inside the plan"
				% [size, keys[i]])
			for j in range(i + 1, keys.size()):
				var o := s.build_button(keys[j])
				T.ok(
					not b.get_global_rect().intersects(o.get_global_rect()),
					"%s: places %s and %s overlap" % [size, keys[i], keys[j]],
				)
		s.free()


func test_walls_are_wall_t_thick() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		for r: Rect2 in l.walls:
			T.eq(minf(r.size.x, r.size.y), CityLayouts.WALL_T, size + ": a wall is WALL_T thick")
		T.eq(minf(l.gate.size.x, l.gate.size.y), CityLayouts.WALL_T, size + ": the gate is WALL_T thick")
