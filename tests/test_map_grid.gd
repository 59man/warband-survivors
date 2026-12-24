extends RefCounted
## MapGrid (campaign/map_grid.gd, phase D Task 1): the land grid of a generated map and of a hand-made node map, its
## paths over ground costs, its crossings and its circles. Every expectation is checked by this file's own code.

const MapCheck := preload("res://tests/map_check.gd")
const SEEDS := 20
const SEEDS_NEAR := 50


func test_same_map_same_grid() -> void:
	var m := MapGen.make(7, "medium", 3)
	var a := MapGrid.of(m)
	var b := MapGrid.of(m)
	T.ok(a.ground == b.ground, "same ground")
	T.ok(a.height == b.height, "same height")
	T.ok(a.flags == b.flags, "same flags")


func test_every_town_reaches_every_home() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var factions: int = CampaignData.MAP_SIZES[size].factions[1]
		for s in SEEDS:
			var m := MapGen.make(s + 1, size, factions)
			var g := MapGrid.of(m)
			for town in m.nodes.size():
				for home: int in m.homes:
					var cells := g.path(g.town_cell(m, town), g.town_cell(m, home))
					T.ok(
						not cells.is_empty(),
						"%s seed %d: town %d does not reach home %d" % [size, s + 1, town, home],
					)


func test_river_crossed_only_at_bridge_or_ford() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var factions: int = CampaignData.MAP_SIZES[size].factions[1]
		for s in SEEDS:
			var m := MapGen.make(s + 1, size, factions)
			var g := MapGrid.of(m)
			for town in m.nodes.size():
				for home: int in m.homes:
					var cells := g.path(g.town_cell(m, town), g.town_cell(m, home))
					for c: Vector2i in cells:
						if g.has(c, MapGrid.RIVER):
							T.ok(
								g.has(c, MapGrid.BRIDGE) or g.has(c, MapGrid.FORD),
								"%s seed %d: crossed the river at %s without a bridge or ford"
								% [size, s + 1, c],
							)


func test_roads_join_linked_towns() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var factions: int = CampaignData.MAP_SIZES[size].factions[1]
		for s in 7:
			var m := MapGen.make(s + 1, size, factions)
			var g := MapGrid.of(m)
			for road: Array in m.roads:
				var a := g.town_cell(m, road[0])
				var b := g.town_cell(m, road[1])
				var cells := g.path(a, b)
				T.ok(
					not cells.is_empty(),
					"%s seed %d: road %s is not walkable" % [size, s + 1, road],
				)
				for c: Vector2i in cells:
					T.ok(
						g.has(c, MapGrid.ROAD) or g.has(c, MapGrid.TOWN) or g.has(c, MapGrid.BRIDGE),
						"%s seed %d: road %s leaves the road at %s" % [size, s + 1, road, c],
					)


func test_roads_are_one_cell_wide() -> void: # owner note 61
	for size: String in CampaignData.MAP_SIZES:
		for s in SEEDS:
			var m := MapGen.make(s + 1, size, CampaignData.MAP_SIZES[size].factions[1])
			var faults: Dictionary = MapCheck.road_faults(MapGrid.of(m), m)
			for kind: String in faults:
				T.ok(
					faults[kind].is_empty(),
					"%s seed %d: %s at %s" % [size, s + 1, kind, faults[kind]],
				)


## The search finds the cheapest way only when no cell weighs less than the 1 a cell it guesses for the rest of the way.
func test_no_cell_weighs_less_than_the_search_guesses() -> void:
	for key: String in CampaignData.MAP_TERRAIN:
		T.ok(
			MapGrid._weight(CampaignData.MAP_TERRAIN[key].cost) >= 1.0,
			"%s is cheaper than a road" % key,
		)
	for kind: String in GameData.WEATHER:
		T.ok(GameData.weather(kind).map_cost_mult >= 1.0, "%s makes ways cheaper" % kind)


func test_unreachable_is_empty() -> void:
	var m := _plain_map(
		[Vector2(100, 100), Vector2(500, 100)],
		[PackedVector2Array([Vector2(300, -100), Vector2(300, 300)])],
	)
	var g := MapGrid.of(m)
	T.ok(g.path(g.cell_of(Vector2(100, 100)), g.cell_of(Vector2(500, 100))).is_empty(), "a river with no crossing cuts the map in two")


func test_avoid_blocks_but_target_allowed() -> void:
	var m := _plain_map([Vector2(100, 100), Vector2(200, 100), Vector2(300, 100)], [])
	var g := MapGrid.of(m)
	var a := g.cell_of(Vector2(100, 100))
	var mid := g.cell_of(Vector2(200, 100))
	var b := g.cell_of(Vector2(300, 100))
	var around := g.path(a, b, { mid: true })
	T.ok(not around.is_empty(), "a way round the blocked cell")
	T.ok(not around.has(mid), "the blocked cell is not walked")
	var to_mid := g.path(a, mid, { mid: true })
	T.ok(not to_mid.is_empty(), "the blocked target is allowed")
	T.eq(to_mid[to_mid.size() - 1], mid, "and the path ends on it")


func test_circle() -> void:
	var g := MapGrid.of(CampaignData.MAP)
	T.eq(g.circle(Vector2i(5, 5), 1.5).size(), 9, "a circle of 1.5 cells holds nine")
	var one := g.circle(Vector2i(5, 5), 0.0)
	T.eq(one.size(), 1, "a circle of no radius holds one")
	T.eq(one[0], Vector2i(5, 5), "the cell itself")


func test_fixed_map_rasterises() -> void:
	var m := CampaignData.MAP
	var g := MapGrid.of(m)
	for n: Dictionary in m.nodes:
		T.ok(g.inside(g.cell_of(n.pos)), "node at %s is inside" % n.pos)
	for road: Array in m.roads:
		var cells := g.path(g.cell_of(m.nodes[road[0]].pos), g.cell_of(m.nodes[road[1]].pos))
		T.ok(not cells.is_empty(), "the fixed map's road %s is walkable" % [road])


## The nearest town's march must be about two turns: turns = path_cost / ARMY_POINTS. Over 50 seeds per size the
## median of every town's nearest-town turns sits in [1.6, 2.4] and no nearest town is under 1.0 turn away.
func test_towns_about_two_turns_apart() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var factions: int = CampaignData.MAP_SIZES[size].factions[1]
		var turns: Array[float] = []
		for s in SEEDS_NEAR:
			var m := MapGen.make(s + 1, size, factions)
			var g := MapGrid.of(m)
			for town in m.nodes.size():
				var nearest := INF
				for other in m.nodes.size():
					if other == town:
						continue
					var cost := g.path_cost(g.path(g.town_cell(m, town), g.town_cell(m, other)))
					nearest = minf(nearest, cost / CampaignData.ARMY_POINTS)
				T.ok(
					nearest >= 1.0,
					"%s seed %d: town %d is %.2f turns from its nearest town"
					% [size, s + 1, town, nearest],
				)
				turns.append(nearest)
		var med := _median(turns)
		print("MAPGRID %s nearest-town turns median=%.2f min=%.2f" % [size, med, turns.min()])
		T.ok(
			med >= 1.6 and med <= 2.4,
			"%s: median nearest-town turns %.2f is not in 1.6..2.4" % [size, med],
		)


func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var n := sorted.size()
	if n % 2 == 1:
		return sorted[n / 2]
	return (sorted[n / 2 - 1] + sorted[n / 2]) * 0.5


func test_grid_build_time() -> void:
	var m := MapGen.make(5, "large", 4)
	var t := Time.get_ticks_usec()
	var g := MapGrid.of(m)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	print("MAPGRID build large ms=%.1f" % ms)
	T.ok(ms < 300.0, "large grid built under 300 ms (%.1f ms)" % ms)
	var a := Vector2i.ZERO
	var b := g.size - Vector2i.ONE
	t = Time.get_ticks_usec()
	for i in 100:
		g.path(a, b)
	var paths := (Time.get_ticks_usec() - t) / 1000.0
	print("MAPGRID 100 paths ms=%.1f" % paths)
	T.ok(paths < 500.0, "100 corner-to-corner paths under 500 ms (%.1f ms)" % paths)


func _plain_map(points: Array, rivers: Array) -> Dictionary:
	var nodes: Array = []
	for i in points.size():
		nodes.append({ pos = points[i], city = "Place %d" % i, ground = "plain" })
	return { nodes = nodes, roads = [], rivers = rivers }
