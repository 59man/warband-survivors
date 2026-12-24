extends RefCounted
## One layout per city size (CityLayouts.BY_SIZE): a wall runs all round the town with one, two or three gates, the gates are
## the only ways in, streets lead from each to the square, towers stand on the wall, ladder places on its outer face clear of
## the gates and the towers, a small and a big battle both spawn on free ground and end.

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
	var rects: Array[Rect2] = CityLayouts.gate_rects(l) + CityLayouts.wall_rects(l) + CityLayouts.corner_rects(l)
	rects.append(l.keep.rect)
	for b: Dictionary in l.buildings:
		rects.append(b.rect)
	rects.append_array(l.places)
	for t: Vector2 in l.towers:
		rects.append(CityLayouts.tower_rect(l, t))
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
	T.ok(v.size.x < t.size.x and t.size.x < c.size.x and v.size.y < t.size.y and t.size.y < c.size.y, "bigger towns")
	T.ok(v.keep.rect.size.x < t.keep.rect.size.x and t.keep.rect.size.x < c.keep.rect.size.x, "bigger keeps")
	T.eq([v.gates.size(), t.gates.size(), c.gates.size()], [1, 2, 3], "gates (the owner, 2026-12-24)")
	T.eq([v.ladders_max, t.ladders_max, c.ladders_max], [2, 4, 6], "ladders at most")
	T.ok(_count(v, "house") < _count(t, "house") and _count(t, "house") < _count(c, "house"), "more houses")
	T.ok(_count(c, "house") >= 30, "a city is dense: %d houses" % _count(c, "house"))
	for l: Dictionary in [v, t, c]:
		T.ok(l.towers.size() >= CampaignData.BUILDINGS.towers.count[-1], "room for every tower")
		for s in 4:
			var here: Array = l.ladders.filter(func(p: Vector2) -> bool: return int(p.x) == s)
			T.ok(here.size() >= 2, "ladder places on every side, two at least")


func test_the_wall_runs_all_round() -> void:
	for size: String in CityLayouts.BY_SIZE:
		for n: int in COUNTS:
			var st := _setup(CityLayouts.BY_SIZE[size], n / 2, n / 2)
			var line := _pieces(st, ["wall", "corner", "gate", "tower"])
			var ring := st.inner.grow(CityLayouts.WALL_T * 0.5)
			var corners := [ring.position, Vector2(ring.end.x, ring.position.y), ring.end, Vector2(ring.position.x, ring.end.y)]
			var gaps := 0
			for s in 4:
				var a: Vector2 = corners[s]
				var b: Vector2 = corners[(s + 1) % 4]
				for i in int(a.distance_to(b)):
					var p := a.move_toward(b, i + 0.5)
					gaps += 0 if line.any(func(r: Rect2) -> bool: return r.has_point(p)) else 1
			T.eq(gaps, 0, "%s, %d troops: no gap in the wall" % [size, n])
			T.eq(st.gates.size(), CityLayouts.BY_SIZE[size].gates.size(), "%s: its gates" % size)
			T.ok(st.arena.grow(-GameData.DEPLOY_WALL_GAP - 10.0).encloses(ring), size + ": open field on every side of the town")


func test_the_gates_are_the_only_ways_in() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var st := _setup(CityLayouts.BY_SIZE[size], 1, 1)
		var a := st.arena
		var outside: Array[Vector2] = []
		for q: Vector2 in [Vector2(0.02, 0.5), Vector2(0.5, 0.02), Vector2(0.98, 0.5), Vector2(0.5, 0.98), Vector2(0.02, 0.02), Vector2(0.98, 0.98)]:
			outside.append(a.position + a.size * q)
		for k in st.gates.size() + 1: # all shut, then each gate alone open
			var n := _grid(st)
			if k > 0:
				n.set_blocked(st.gates[k - 1].rect, false)
			for from in outside:
				T.eq(n.waypoint(from, st.keep.pos) != Vector2.INF, k > 0, "%s: the way from %s with gate %d open" % [size, from, k])
				n.begin_step()


func test_every_way_of_the_town_is_open() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var st := _setup(l, 1, 1, "ai", _stand(l, true))
		var n := _grid(st)
		for g: Dictionary in st.gates: # from inside every gate and every stair door to the square
			var p: Vector2 = g.rect.get_center() - CityLayouts.OUT[CityLayouts.side_at(st.inner, g.rect.get_center())] * 6.0
			T.ok(n.line_clear(p, Vector2(st.keep.pos.x, p.y) if absf(p.y - st.keep.pos.y) < 1.0 else Vector2(p.x, st.keep.pos.y)), "%s: a straight street from the gate at %s" % [size, p])
		for p in st.stair_spots:
			T.ok(n.waypoint(p, st.keep.pos) != Vector2.INF, "%s: a way from the door at %s" % [size, p])
			n.begin_step()


func test_ladder_places_stand_on_the_outer_face() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var st := _setup(l, 1, 1)
		T.eq(st.ladder_spots.size(), l.ladders.size(), size + ": every ladder place")
		T.eq(st.ladders_max, l.ladders_max, size + ": as many ladders at most")
		var towers := _pieces(st, ["tower"])
		T.eq(towers.size(), l.towers.size(), size + ": every tower stands")
		var ring := st.inner.grow(CityLayouts.WALL_T)
		for p in st.ladder_spots:
			var out := CityLayouts.OUT[CityLayouts.side_at(st.inner, p)]
			T.ok(not ring.has_point(p + out * 0.1) and ring.has_point(p - out * 0.1), "%s: ladder %s on the outer face" % [size, p])
			for g: Dictionary in st.gates:
				T.ok(_dist(p, g.rect) >= 6.0, "%s: ladder %s clear of the gates" % [size, p])
			for r in towers:
				T.ok(_dist(p, r) >= 4.0, "%s: ladder %s clear of the tower at %s" % [size, p, r])
		var none := BattleSetup.new()
		none.add_city(l, 1, 0, 0.0)
		T.eq(none.ladder_spots.size(), 0, size + ": no wall, no ladder places")


func test_the_main_gate_faces_the_attacker() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		T.eq(int(l.gates[0].x), CityLayouts.WEST, size + ": the main gate is the west one")
		var g := CityLayouts.gate_rects(l)[0]
		T.ok(l.defend_at.x > g.end.x, size + ": defenders start inside")
		T.ok(l.attack_at.x < g.position.x, size + ": attackers start west of the gate")


func test_side_at() -> void:
	var r := Rect2(0, 0, 100, 80)
	T.eq(CityLayouts.side_at(r, Vector2(-30, 40)), CityLayouts.WEST, "west of the town")
	T.eq(CityLayouts.side_at(r, Vector2(50, -30)), CityLayouts.NORTH, "north of it")
	T.eq(CityLayouts.side_at(r, Vector2(120, 70)), CityLayouts.EAST, "east of it")
	T.eq(CityLayouts.side_at(r, Vector2(60, 75)), CityLayouts.SOUTH, "inside, by the south wall")


func test_metres_are_even() -> void: # (the gate is 6 m wide like the kit's gate piece, edges at +-3)
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var rects := _all_rects(l)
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
		var town := Rect2(l.size * -0.5, l.size)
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
		var town := Rect2(l.size * -0.5, l.size)
		for t: Vector2 in l.towers:
			var r := CityLayouts.tower_rect(l, t)
			T.ok(not r.intersects(town) and r.grow(0.1).intersects(town), "%s: tower at %s flush with the wall's inner face" % [size, t])
			T.ok(not town.grow(CityLayouts.WALL_T + 1.9).encloses(r), "%s: tower at %s juts out" % [size, t])
			for g in CityLayouts.gate_rects(l):
				T.ok(_dist(r.get_center(), g) >= 6.0, "%s: tower at %s clear of the gates" % [size, t])
			for c in CityLayouts.corner_rects(l):
				T.ok(not r.intersects(c), "%s: tower at %s clear of the corners" % [size, t])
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


func test_the_wall_is_8_m_thick() -> void: # the owner, 2026-11-16: so troops are easy to place on it
	T.eq(CityLayouts.WALL_T, 8.0, "WALL_T")
	T.ok(CityLayouts.TOWER_SIZE > CityLayouts.WALL_T, "a tower's block is wider than the wall")


func test_walls_are_wall_t_thick() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var st := _setup(CityLayouts.BY_SIZE[size], 1, 1)
		for r in _pieces(st, ["wall", "gate"]):
			T.eq(absf(r.size.dot(CityLayouts.OUT[CityLayouts.side_at(st.inner, r.get_center())])), CityLayouts.WALL_T, size + ": a wall or gate is WALL_T thick")
