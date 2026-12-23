extends RefCounted
## Rivers in the sim (phase 3 Task 5): a blocked north-south strip with a bridge and a ford, found by the existing
## path finding. The view draws nothing of it yet (Task 6).

const ARENA := Rect2(0, 0, 320, 200)


## A person's side by default: the computer would give its troops its own orders.
func side(faction: String, units: Dictionary, at: Vector2, controller := "human") -> Dictionary:
	return { faction = faction, controller = controller, hero = "", units = units, at = at }


## A field battle with a river across an arena of 320 x 200 m; `fords` = 0 leaves the bridge the only crossing.
func river_battle(a: Dictionary, b: Dictionary, fords := 1, seed := 1) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = seed
	st.arena = ARENA
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	st.add_river(rng, fords)
	st.sides.append(a)
	st.sides.append(b)
	return BattleSim.new(st)


func in_a_crossing(s: BattleSim, p: Vector2) -> bool:
	for c: Dictionary in s.crossings:
		if c.rect.has_point(p):
			return true
	return false


func test_the_river_is_blocked_everywhere_but_in_the_crossings() -> void:
	for seed in range(1, 6):
		var s := river_battle(side("humans", { }, Vector2(60, 100)), side("dead", { }, Vector2(260, 100)), 1, seed)
		T.ok(s.river.has_area(), "a river with seed %d" % seed)
		T.near(s.river.size.x, GameData.RIVER.width, 0.001, "as wide as RIVER.width")
		T.near(s.river.position.x, ARENA.size.x * GameData.RIVER.at, 8.0, "in the middle of the field")
		T.eq(s.crossings.size(), 2, "a bridge and a ford")
		for x: float in [s.river.position.x + 0.5, s.river.get_center().x, s.river.end.x - 0.5]:
			for y in range(0, 200):
				var p := Vector2(x, y + 0.5)
				T.eq(s.nav.is_blocked(p), not in_a_crossing(s, p), "x %.1f y %d at seed %d" % [x, y, seed])
		var kinds: Array[String] = []
		for c: Dictionary in s.crossings:
			kinds.append(c.kind)
			var want: float = GameData.RIVER.bridge_w if c.kind == "bridge" else GameData.RIVER.ford_w
			T.eq(c.rect.size.y, want, "%s is %d m" % [c.kind, want])
			T.eq(c.rect.size.x, s.river.size.x, "as wide as the river")
			T.eq(fposmod(c.rect.position.y, NavGrid.CELL), 0.0, c.kind + " starts on a cell")
			T.eq(fposmod(c.rect.size.y, NavGrid.CELL), 0.0, c.kind + " is whole cells")
			var mid: float = c.rect.get_center().y
			if c.kind == "bridge":
				T.ok(absf(mid - 100.0) <= 20.0 + NavGrid.CELL, "the bridge is mid-field: %.1f" % mid)
			else:
				var near_edge := minf(absf(mid - 40.0), absf(mid - 160.0))
				T.ok(near_edge <= NavGrid.CELL, "the ford is at 20 or 80 %%: %.1f" % mid)
		kinds.sort()
		T.eq(kinds, ["bridge", "ford"] as Array[String], "one of each")


func test_banks_and_crossing_mouths() -> void:
	var s := river_battle(side("humans", { }, Vector2(60, 100)), side("dead", { }, Vector2(260, 100)))
	T.eq(s.bank_of(Vector2(100, 10)), -1, "west bank")
	T.eq(s.bank_of(Vector2(250, 10)), 1, "east bank")
	for k in s.crossings.size():
		var r: Rect2 = s.crossings[k].rect
		T.eq(s.crossing_mouth(k, -1, 5.0), Vector2(r.position.x - 5.0, r.get_center().y), "west mouth of %d" % k)
		T.eq(s.crossing_mouth(k, 1, 5.0), Vector2(r.end.x + 5.0, r.get_center().y), "east mouth of %d" % k)
		T.ok(not s.nav.is_blocked(s.crossing_mouth(k, 1, 3.0)), "the mouth is dry ground")


func test_the_same_seed_gives_the_same_crossings() -> void:
	var runs: Array = []
	for i in 2:
		var st := BattleSetup.new()
		st.arena = ARENA
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		st.add_river(rng)
		runs.append(st.crossings)
	T.eq(runs[0], runs[1], "identical crossings")
	T.eq(runs[0].size(), 2, "two of them")


func test_a_setup_without_a_river_has_none() -> void:
	var st := Presets.make("field", 1, 0.1)
	T.ok(st.rivers.is_empty() and st.crossings.is_empty(), "the field has no river")
	var s := BattleSim.new(st)
	T.ok(not s.river.has_area(), "a zero-size river")
	T.ok(s.crossings.is_empty(), "no crossings")
	T.eq(st.holder, -1, "no holder by default")


func test_the_ford_terrain_comes_from_the_crossings() -> void:
	var s := river_battle(side("humans", { }, Vector2(60, 100)), side("dead", { }, Vector2(260, 100)))
	var fords := 0
	for f in s.terrain:
		if f.kind == "ford":
			fords += 1
			T.near(f.r, GameData.RIVER.width / 2.0 + 1.0, 0.001, "radius from the river width")
			T.near(f.pos.x, s.river.get_center().x, 0.001, "on the river")
	T.ok(fords >= 3, "a ford of %d circles" % fords)
	for c: Dictionary in s.crossings:
		if c.kind == "ford":
			var gap: Rect2 = c.rect
			for y in range(int(gap.position.y), int(gap.end.y)):
				T.eq(s.terrain_at(Vector2(gap.get_center().x, y + 0.5)), "ford", "ford all along y %d" % y)
		else:
			T.eq(s.terrain_at(c.rect.get_center()), "", "the bridge is plain ground")


func test_random_terrain_skips_placed_kinds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for f in BattleSetup.random_terrain(rng, ARENA, 30, Vector2.ZERO):
		T.ok(f.kind != "ford", "a random feature is never a ford")
	T.eq(GameData.TERRAIN.ford.placed, "river", "the ford is placed by the river")
	T.eq(GameData.TERRAIN.ford.speed, 0.5, "ford speed")
	T.ok(GameData.TERRAIN.ford.no_charge, "no charge in a ford")
	T.eq(GameData.TERRAIN.ford.dmg_out, 0.8, "ford damage out")


func test_the_help_tells_the_river_and_the_ford() -> void:
	var pages := BattleHud.help_pages()
	T.ok(pages.any(func(p: String) -> bool: return p.begins_with("FIELD RULES (continued)") and p.contains(GameData.RIVER.desc)), "a page has the river rule")
	T.ok(pages.any(func(p: String) -> bool: return p.begins_with("TERRAIN") and p.contains(GameData.TERRAIN.ford.desc)), "the terrain page has the ford")


func test_ground_terrain_keeps_off_the_river() -> void:
	for seed in range(1, 6):
		var st := BattleSetup.new()
		st.arena = ARENA
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		st.add_river(rng)
		var strip := st.rivers[0]
		var clear := st.river_clear()
		T.eq(clear.size(), 1, "one rect to keep clear")
		T.ok(clear[0].encloses(strip.grow(GameData.RIVER.terrain_gap)), "the strip and its gap")
		var feats := BattleSetup.ground_terrain(rng, ARENA, CampaignData.GROUND.hills, clear)
		feats.append_array(BattleSetup.random_terrain(rng, ARENA, 12, Vector2.ZERO, clear))
		T.ok(feats.size() > 5, "features exist")
		for f in feats:
			var edge := TerrainShape.outline(f) # uneven (phase 10 Part 4)
			var d := INF
			for i in edge.size():
				var p: Vector2 = f.pos + Vector2.from_angle(TAU * i / edge.size()) * edge[i]
				d = minf(d, p.clamp(strip.position, strip.end).distance_to(p))
			T.ok(d >= GameData.RIVER.terrain_gap and not strip.has_point(f.pos), "%s r=%.1f: its edge is %.1f from the river" % [f.kind, f.r, d])


func test_a_unit_ordered_across_walks_through_the_bridge_never_the_water() -> void:
	var s := river_battle(side("humans", { spearman = 3 }, Vector2(120, 20)), side("dead", { }, Vector2(290, 20)), 0)
	T.eq(s.crossings.size(), 1, "the bridge alone")
	var bridge: Rect2 = s.crossings[0].rect
	var ids := s.group_ids(0, "inf")
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(220, 20))
	var over_bridge := 0
	var wet := 0
	var off_bridge := 0
	for i in 2400:
		s.step()
		for id in ids:
			var u := s.units[id]
			if s.nav.is_blocked(u.pos):
				wet += 1
			if u.pos.x > s.river.position.x and u.pos.x < s.river.end.x:
				over_bridge += 1
				if not bridge.has_point(u.pos):
					off_bridge += 1
	T.eq(wet, 0, "steps in water")
	T.eq(off_bridge, 0, "steps inside the river's strip but off the bridge")
	T.ok(over_bridge > 0, "they went over the bridge")
	for id in ids:
		T.ok(s.units[id].pos.x > s.river.end.x, "on the far bank: %s" % s.units[id].pos)


## Seconds from the first to the last of `n` spearmen ordered across the bridge (INF: not all over in 240 s).
func crossing_span(n: int) -> float:
	var s := river_battle(side("humans", { spearman = n }, Vector2(110, 100)), side("dead", { }, Vector2(300, 190)), 0)
	var ids := s.group_ids(0, "inf")
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(235, 100))
	var first := -1.0
	while s.time < 240.0:
		s.step()
		var across := 0
		for id in ids:
			if s.units[id].pos.x > s.river.end.x:
				across += 1
		if across > 0 and first < 0.0:
			first = s.time
		if across == ids.size():
			return s.time - first
	return INF


func test_the_bridge_is_a_choke() -> void:
	var few := crossing_span(40)
	var many := crossing_span(400)
	T.ok(few < INF, "40 spearmen cross in a column: %.1f s from first to last" % few)
	T.ok(many < INF, "400 get over too: %.1f s" % many)
	T.ok(many > few + 2.0, "400 take longer than 40: %.1f s against %.1f s" % [many, few])


func test_a_rider_in_the_ford_has_no_charge_and_half_speed() -> void:
	var s := river_battle(side("humans", { rider = 1 }, Vector2(60, 10)), side("dead", { archer = 1 }, Vector2(260, 10)))
	var r := s.units[0]
	var a := s.units[1]
	var ford: Rect2 = s.crossings.filter(func(c: Dictionary) -> bool: return c.kind == "ford")[0].rect
	s._teleport(r, Vector2(60, 10))
	var plain_speed: float = s._speed[r.id]
	r.run = GameData.CHARGE_RUN + 1.0
	T.ok(Combat.charge_applies(r, a), "a charge on the plain")
	var plain_damage := Combat.damage(r, a)
	s._teleport(r, ford.get_center())
	T.eq(r.terrain, "ford", "in the ford")
	T.near(s._speed[r.id], plain_speed * 0.5, 0.001, "half speed")
	T.ok(not Combat.charge_applies(r, a), "no charge bonus")
	r.run = 0.0
	var ford_damage := Combat.damage(r, a)
	s._teleport(r, Vector2(60, 10))
	T.near(ford_damage, Combat.damage(r, a) * 0.8, 0.001, "x0.8 damage dealt in the ford")
	T.ok(plain_damage > ford_damage, "the charge was worth something")


func test_an_archer_shoots_across_the_river() -> void:
	var s := river_battle(side("humans", { archer = 1 }, Vector2(60, 10)), side("dead", { spearman = 1 }, Vector2(260, 10)))
	var a := s.units[0]
	var t := s.units[1]
	s._teleport(a, Vector2(s.river.position.x - 0.3, 10))
	s._teleport(t, Vector2(s.river.end.x + 0.3, 10))
	var gap := a.pos.distance_to(t.pos)
	T.ok(gap > s.river.size.x, "the river is between them: %.1f m" % gap)
	T.ok(gap <= s._reach[a.id] + t.radius, "in reach")
	T.ok(not s.nav.line_clear(a.pos, t.pos), "the river blocks the line for walkers")
	T.ok(not s.over_wall(a, t), "but not for arrows")
	T.ok(s.can_shoot(a, t), "the archer may shoot")
	for i in 120:
		s.step()
	T.ok(t.hp < t.max_hp or t.dead, "the target was hit across the water: %.1f" % t.hp)


func test_a_hold_in_the_water_ends_on_a_bank() -> void:
	var s := river_battle(side("humans", { spearman = 5 }, Vector2(120, 20)), side("dead", { }, Vector2(290, 20)))
	var ids := s.group_ids(0, "inf")
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(s.river.get_center().x, 20))
	var p := s.anchor_of(0, "inf")
	T.ok(not s.nav.is_blocked(p), "the hold point is on free ground: %s" % p)
	T.ok(not s.river.has_point(p), "outside the strip")
	for i in 600:
		s.step()
	for id in ids:
		T.ok(not s.nav.is_blocked(s.units[id].pos), "standing on dry ground: %s" % s.units[id].pos)


func test_a_routed_unit_with_the_river_behind_it_neither_loops_nor_blocks_the_end() -> void:
	var s := river_battle(side("humans", { spearman = 1 }, Vector2(150, 20)), side("dead", { swarm = 3 }, Vector2(100, 20), "ai"), 0)
	var u := s.units[0]
	s._teleport(u, Vector2(s.river.position.x - 3.0, 20))
	for i in 3:
		s._teleport(s.units[1 + i], Vector2(s.river.position.x - 30.0 + i, 20 + i))
	s._build_grids()
	s._shake(u, 1000000.0)
	T.ok(u.routed, "routed")
	T.ok(s.over(), "its side has nobody fighting: over")
	var last := u.pos
	var moved := 0.0
	var wet := 0
	for i in 600:
		s.step()
		if s.nav.is_blocked(u.pos):
			wet += 1
		if i >= 300:
			moved += u.pos.distance_to(last)
		last = u.pos
	T.eq(wet, 0, "steps in the water")
	T.ok(u.pos.x < s.river.position.x, "stopped at the bank: %s" % u.pos)
	T.ok(moved < 10.0, "it does not jitter on: %.1f m in 10 s" % moved)
	T.eq(s.winner(), 1, "the foes win")


func test_the_crossing_preset_ends_with_a_winner_and_nobody_stands_in_water() -> void:
	T.ok(Presets.names().has("crossing"), "a crossing preset")
	for seed in range(1, 4):
		var st := Presets.make("crossing", seed)
		T.eq(st.holder, 0, "the humans hold")
		for d in st.sides:
			d.controller = "ai"
		var s := BattleSim.new(st)
		T.ok(s.river.has_area(), "the preset has a river")
		var wet := 0
		while not s.over() and s.time < 600.0:
			s.step()
			if s._step_index % 15 == 0:
				for u in s.units:
					if not u.dead and not u.structure and s.nav.is_blocked(u.pos):
						wet += 1
		T.ok(s.over() and s.winner() >= 0, "seed %d ends with a winner at %.1f s" % [seed, s.time])
		T.eq(wet, 0, "seed %d: nobody stood in water" % seed)


func test_the_crossing_preset_works_with_20_and_2000_units() -> void:
	for size in [0.035, 3.2]:
		var s := BattleSim.new(Presets.make("crossing", 1, size))
		var n := 0
		for u in s.units:
			n += 0 if u.structure else 1
		T.ok(n >= 20 and n <= 2000, "size %.2f has %d units" % [size, n])
		for i in 240:
			s.step()
		var wet := 0
		for u in s.units:
			if not u.dead and not u.structure and s.nav.is_blocked(u.pos):
				wet += 1
		T.eq(wet, 0, "size %.2f: nobody in water" % size)


## Playtest round 2 (2026-12): the order lines ran straight through deep water.
func test_an_order_line_goes_over_a_crossing() -> void:
	var s := BattleSim.new(Presets.make("crossing", 1))
	var c: Rect2 = s.crossings[0].rect
	var a := Vector2(s.river.position.x - 30.0, c.get_center().y + 5.0)
	var b := Vector2(s.river.end.x + 30.0, c.get_center().y + 5.0)
	var way := s.way_along(PackedVector2Array([a, b]))
	T.eq(way.size(), 4, "two points more: %s" % [way])
	T.ok(is_equal_approx(way[1].y, c.get_center().y) and is_equal_approx(way[2].y, c.get_center().y), "over the nearest crossing")
	T.eq(s.way_along(PackedVector2Array([a, a + Vector2(0, 20)])).size(), 2, "straight on one bank")
