extends RefCounted
## One layout per city size (CityLayouts.BY_SIZE): one straight wall runs across the whole arena with one gate, the
## gate is the only way to the keep, the town lies east of the wall with the keep at the back, towers stand on the
## wall, ladder spots stand on its outer face clear of the gate and the towers, a small and a big battle both spawn on
## free ground and end, and the city screen's plan fits its panel.

const SCREEN := Rect2(0, 0, 1280, 800)
const STEP_CAP := 20 * 60 * 30 # 20 minutes of sim time at 30 Hz: the siege time limit may not be in every branch
const COUNTS := [20, 2000] # troops on the field, half a side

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


func _setup(
	layout: Dictionary,
	attackers: int,
	defenders: int,
	controller := "ai",
	standing: Dictionary = CityLayouts.DEFAULT_STANDING,
) -> BattleSetup:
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
	st.add_city(layout, 1, 1, 3000.0, 9, standing)
	return st


func _grid(st: BattleSetup) -> NavGrid:
	var n := NavGrid.new(st.arena)
	for b: Dictionary in st.blocks:
		n.set_blocked(b.rect, true)
	return n


## Every place built on: the building keys that take a place in order, then "reserve" for a city's spare places (the
## 7th place of a city has no building yet, it is room for later ones).
func _full(l: Dictionary) -> Dictionary:
	var keys: Array[String] = []
	for key: String in CampaignData.BUILDINGS:
		if CampaignData.needs_place(key):
			keys.append(key)
	var out := { }
	for i in l.places.size():
		out[keys[i] if i < keys.size() else "reserve%d" % i] = i
	return out


func _all_rects(l: Dictionary) -> Array[Rect2]:
	var rects: Array[Rect2] = [CityLayouts.gate_rect(l), l.keep.rect]
	for b: Dictionary in l.buildings:
		rects.append(b.rect)
	rects.append_array(l.places)
	for y: float in l.towers:
		rects.append(CityLayouts.tower_rect(l, y))
	return rects


func _count(l: Dictionary, piece: String) -> int:
	return l.buildings.filter(
		func(b: Dictionary) -> bool:
			return b.piece == piece,
	).size()


func _pieces(st: BattleSetup, pieces: Array) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b: Dictionary in st.blocks:
		if b.piece in pieces:
			out.append(b.rect)
	return out


func _dist(p: Vector2, r: Rect2) -> float:
	return p.distance_to(p.clamp(r.position, r.end))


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
	T.ok(v.depth < t.depth and t.depth < c.depth, "deeper")
	T.ok(
		v.keep.rect.size.x < t.keep.rect.size.x and t.keep.rect.size.x < c.keep.rect.size.x,
		"bigger keeps",
	)
	T.eq([v.towers.size(), t.towers.size(), c.towers.size()], [2, 4, 6], "tower places")
	T.eq([v.ladders.size(), t.ladders.size(), c.ladders.size()], [2, 4, 6], "ladder spots")
	T.eq(_count(v, "house"), 2, "village houses")
	T.eq(_count(c, "house"), 8, "city houses")
	for l: Dictionary in [v, t, c]:
		T.eq(_count(l, "barracks"), 1, "one barracks")
		T.eq(_count(l, "market"), 1, "one market")


## Walking the wall's line north to south in 1 m steps never leaves the wall, the gate or a tower, at any battle size.
func test_the_wall_runs_edge_to_edge() -> void:
	for size: String in CityLayouts.BY_SIZE:
		for n: int in COUNTS:
			var st := _setup(CityLayouts.BY_SIZE[size], n / 2, n / 2)
			var line := _pieces(st, ["wall", "gate", "tower"])
			var x: float = st.gate.rect.get_center().x
			var gaps := 0
			var y := st.arena.position.y + 0.5
			while y < st.arena.end.y:
				var p := Vector2(x, y)
				gaps += (
					0
					if line.any(
						func(r: Rect2) -> bool:
							return r.has_point(p),
					)
					else 1
				)
				y += 1.0
			T.eq(
				gaps,
				0,
				"%s, %d troops: the wall covers every metre of the arena's height" % [size, n],
			)
			T.eq(_pieces(st, ["gate"]).size(), 1, "%s: one gate" % size)


func test_the_gate_is_the_only_way_in() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var st := _setup(CityLayouts.BY_SIZE[size], 1, 1)
		var n := _grid(st)
		var a := st.arena
		var west: Array[Vector2] = [
			# the west half: its middle and both corners
			a.position + a.size * Vector2(0.25, 0.5),
			a.position + Vector2(2, 2),
			Vector2(a.position.x + 2, a.end.y - 2),
		]
		for from in west:
			T.eq(
				n.waypoint(from, st.keep.pos),
				Vector2.INF,
				"%s: the shut gate closes the way from %s" % [size, from],
			)
		n.set_blocked(st.gate.rect, false)
		for from in west:
			T.ok(
				n.waypoint(from, st.keep.pos) != Vector2.INF,
				"%s: open gate, a way in from %s" % [size, from],
			)


func test_the_keep_stands_at_the_back() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var st := _setup(CityLayouts.BY_SIZE[size], 1, 1)
		var keep: Rect2 = _pieces(st, ["keep"])[0]
		T.ok(keep.position.x > st.gate.rect.end.x, size + ": the keep is east of the wall")
		for b: Dictionary in st.blocks:
			T.ok(b.rect.end.x <= keep.end.x, "%s: %s not east of the keep" % [size, b.piece])
		T.ok(
			st.inner.position.x == st.gate.rect.end.x,
			size + ": the town starts at the wall's inner face",
		)
		T.ok(st.inner.end.x == st.arena.end.x, size + ": and runs to the arena's east edge")
		T.ok(
			st.inner.size.x >= CityLayouts.BY_SIZE[size].depth,
			size + ": as deep as the layout says",
		)


func test_ladder_spots_stand_on_the_outer_face() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var st := _setup(l, 1, 1)
		T.eq(st.ladder_spots.size(), l.ladders.size(), size + ": a spot per ladder place")
		var face: float = st.gate.rect.position.x
		var towers := _pieces(st, ["tower"])
		T.eq(towers.size(), l.towers.size(), size + ": every tower stands")
		for p in st.ladder_spots:
			T.eq(p.x, face, "%s: ladder %s on the west face" % [size, p])
			T.ok(st.arena.has_point(p), "%s: ladder %s in the arena" % [size, p])
			T.ok(_dist(p, st.gate.rect) >= 6.0, "%s: ladder %s clear of the gate" % [size, p])
			for r in towers:
				T.ok(_dist(p, r) >= 6.0, "%s: ladder %s clear of the tower at %s" % [size, p, r])
		var none := BattleSetup.new()
		none.add_city(l, 1, 0, 0.0)
		T.eq(none.ladder_spots.size(), 0, size + ": no wall, no ladder spots")


func test_the_gate_faces_west() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var g := CityLayouts.gate_rect(l)
		T.near(g.get_center().x, l.wall_x, 0.001, size + ": gate in the wall")
		T.near(g.get_center().y, l.gate_y, 0.001, size + ": gate at gate_y")
		T.ok(l.defend_at.x > g.end.x, size + ": defenders start inside")
		T.ok(l.attack_at.x < g.position.x, size + ": attackers start west of the gate")
		for b: Dictionary in l.buildings:
			T.ok(b.rect.position.x > g.end.x, "%s: %s east of the wall" % [size, b.piece])


func test_metres_are_even() -> void: # (the gate is 6 m wide like the kit's gate piece, edges at +-3)
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var rects := _all_rects(l)
		if size == "town": # the town's buildings predate this rule
			for b: Dictionary in l.buildings:
				rects.erase(b.rect)
		for r in rects:
			for v: float in [r.position.x, r.position.y, r.end.x, r.end.y]:
				if absf(v - l.gate_y) != 3.0:
					T.ok(
						is_zero_approx(fposmod(v, NavGrid.CELL)),
						"%s: %s on the 2 m grid" % [size, r],
					)


func test_buildings_and_keep_inside_and_apart() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var face: float = CityLayouts.gate_rect(l).end.x
		var town := Rect2(face, -l.min_arena.y / 2.0, l.depth, l.min_arena.y)
		T.ok(town.encloses(l.keep.rect), size + ": keep inside")
		var rects: Array[Rect2] = [l.keep.rect]
		for b: Dictionary in l.buildings:
			T.ok(town.encloses(b.rect), "%s: %s inside" % [size, b.piece])
			rects.append(b.rect)
		for i in rects.size():
			for j in range(i + 1, rects.size()):
				T.ok(not rects[i].intersects(rects[j]), "%s: blocks %d and %d apart" % [size, i, j])
		var places: Array[Rect2] = [l.keep.rect]
		places.append_array(l.places)
		for i in places.size():
			T.ok(i == 0 or town.encloses(places[i]), "%s: place %d inside the town" % [size, i])
			for j in range(i + 1, places.size()):
				T.ok(not places[i].intersects(places[j]), "%s: place blocks %d and %d apart" % [size, i, j])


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


func test_towers_stand_on_the_wall() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var g := CityLayouts.gate_rect(l)
		for y: float in l.towers:
			var r := CityLayouts.tower_rect(l, y)
			T.eq(r.end.x, g.end.x, "%s: tower at %s flush with the wall's inner face" % [size, y])
			T.ok(
				r.position.x <= g.position.x - 2.0,
				"%s: tower at %s juts out at least 2 m west of the wall" % [size, y],
			)
			T.ok(
				_dist(Vector2(g.get_center().x, y), g) >= 6.0,
				"%s: tower at %s clear of the gate" % [size, y],
			)
		var st := _setup(l, 1, 1)
		T.eq(st.towers.size(), l.towers.size(), size + ": every place becomes a tower")


func test_the_city_fits_the_arena() -> void:
	for size: String in CityLayouts.BY_SIZE:
		for n: int in COUNTS:
			var st := _setup(CityLayouts.BY_SIZE[size], n / 2, n / 2)
			for b: Dictionary in st.blocks:
				T.ok(st.arena.encloses(b.rect), "%s: %s inside the arena" % [size, b.piece])
			for d in st.sides:
				T.ok(st.arena.grow(-4.0).has_point(d.at), "%s: a side starts inside the arena"
					% size)


func test_nobody_spawns_in_blocked_ground() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		for n: int in COUNTS:
			for full: bool in [false, true]: # the default two buildings, then every place built on
				var s := BattleSim.new(_setup(l, n / 2, n / 2, "ai", _stand(l, full)))
				var bad := 0
				var troops := 0
				for u in s.units:
					if not u.structure:
						troops += 1
						bad += 1 if s.nav_for(u.side).is_blocked(u.pos) else 0
				var tag := "%s%s, %d troops" % [size, " all places" if full else "", n]
				T.eq(troops, n, tag + ": all there")
				T.eq(bad, 0, tag + ": nobody in blocked ground")


func _stand(l: Dictionary, full: bool) -> Dictionary:
	return _full(l) if full else CityLayouts.DEFAULT_STANDING


## Every size at 20 and at 2000 troops (the 2000-troop town and city stalled to the time limit until the attackers
## inside charged instead of holding the keep's yard, Phase B Task 2; about 10 s of wall clock each now).
## One test per size: tools/selfcheck.sh runs them side by side.
func test_a_battle_ends_village() -> void:
	_battle_ends("village")


func test_a_battle_ends_town() -> void:
	_battle_ends("town")


func test_a_battle_ends_city() -> void:
	_battle_ends("city")


func test_every_size_has_a_battle_test() -> void:
	for size: String in CityLayouts.BY_SIZE:
		T.ok(has_method("test_a_battle_ends_" + size), size)


func _battle_ends(size: String) -> void:
	var l: Dictionary = CityLayouts.BY_SIZE[size]
	for n: int in COUNTS:
		for full: bool in [false, true]:
			var s := BattleSim.new(_setup(l, n / 2, n / 2, "ai", _stand(l, full)))
			var steps := 0
			while not s.over() and steps < STEP_CAP:
				s.step()
				steps += 1
			T.ok(s.over(), "%s%s, %d troops: ended after %.0f s" % [size, " all places" if full else "", n, s.time])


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
		for r in _all_rects(l):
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
				if s._is_ghost(keys[i]) or s._is_ghost(keys[j]): # a building with no place of its own only carries the cursor
					continue
				T.ok(
					not b.get_global_rect().intersects(o.get_global_rect()),
					"%s: places %s and %s overlap" % [size, keys[i], keys[j]],
				)
		s.free()


func test_the_wall_is_8_m_thick() -> void: # the owner, 2026-11-16: so troops are easy to place on it
	T.eq(CityLayouts.WALL_T, 8.0, "WALL_T")
	T.ok(CityLayouts.TOWER_SIZE > CityLayouts.WALL_T, "a tower's block is wider than the wall")


func test_walls_are_wall_t_thick() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var st := _setup(CityLayouts.BY_SIZE[size], 1, 1)
		for r in _pieces(st, ["wall", "gate"]):
			T.eq(r.size.x, CityLayouts.WALL_T, size + ": a wall or gate is WALL_T thick")
