extends RefCounted
## The map generator (campaign/map_gen.gd, phase 6 Ruling 8): its guarantees on 200 seeds per size, checked here by
## their own code (not the generator's), the same map from the same seed, and its time.

const SEEDS := 200


func test_small_keeps_its_guarantees() -> void:
	_guarantees("small")


func test_medium_keeps_its_guarantees() -> void:
	_guarantees("medium")


func test_large_keeps_its_guarantees() -> void:
	_guarantees("large")


func test_every_faction_count_gets_its_homes() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var range_: Array = CampaignData.MAP_SIZES[size].factions
		for f in range(range_[0], range_[1] + 1):
			for s in 5:
				var m := MapGen.make(s + 1, size, f)
				T.eq(m.homes.size(), f, "%s seed %d: one home per faction" % [size, s + 1])
				_check(m, f)


func test_same_seed_same_map_other_seed_other_map() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var a := MapGen.make(42, size, 2)
		T.ok(a == MapGen.make(42, size, 2), size + ": same seed, same map")
		T.ok(a.nodes != MapGen.make(43, size, 2).nodes, size + ": other seed, other map")


func test_make_is_fast() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var top: int = CampaignData.MAP_SIZES[size].factions[1]
		var worst := 0
		var total := 0
		for s in 20:
			var t := Time.get_ticks_usec()
			MapGen.make(1000 + s, size, top)
			var us := Time.get_ticks_usec() - t
			worst = maxi(worst, us)
			total += us
		print("MAPGEN size=%s ms=%.1f max_ms=%.1f" % [size, total / 20000.0, worst / 1000.0])
		if size == "large":
			T.ok(worst < 200000, "large map under 200 ms (worst %.1f ms)" % (worst / 1000.0))


func _guarantees(size: String) -> void:
	var top: int = CampaignData.MAP_SIZES[size].factions[1]
	for s in SEEDS:
		var before := T.failures
		_check(MapGen.make(s + 1, size, top), top)
		if T.failures > before:
			print("  (%s seed %d)" % [size, s + 1])
			return


## Ruling 8's guarantees on one map with `factions` homes.
func _check(m: Dictionary, factions: int) -> void:
	var size: String = m.size
	var spec: Dictionary = CampaignData.MAP_SIZES[size]
	var nodes: Array = m.nodes
	var roads: Array = m.roads
	var rect: Rect2 = m.rect
	T.eq(rect.size, spec.rect, "map rect")
	var cities := nodes.filter(
		func(n):
			return n.city != "",
	).size()
	T.eq(cities, spec.cities, "city count")
	for i in cities:
		T.ok(nodes[i].city != "", "cities come first")
	var names := { }
	for n in nodes:
		T.ok(rect.has_point(n.pos), "node inside the map")
		T.ok(CampaignData.GROUND.has(n.ground), "known ground " + str(n.ground))
		if n.city != "":
			T.ok(not names.has(n.city), "city names differ")
			names[n.city] = true
	# node gap
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			if nodes[i].pos.distance_to(nodes[j].pos) < CampaignData.MAP_MIN_GAP:
				T.ok(false, "nodes %d and %d closer than the gap" % [i, j])
				return
	# roads: valid, connected, never crossing
	var adj := []
	adj.resize(nodes.size())
	for i in nodes.size():
		adj[i] = []
	for r: Array in roads:
		T.ok(
			r[0] != r[1] and r[0] >= 0 and r[1] >= 0 and r[0] < nodes.size() and r[1] < nodes.size(),
			"road ends",
		)
		adj[r[0]].append(r[1])
		adj[r[1]].append(r[0])
	var steps := []
	for i in nodes.size():
		steps.append(_bfs(adj, i) if i < cities else [])
	T.ok(not steps[0].has(-1), "every node reachable")
	for a in roads.size():
		for b in range(a + 1, roads.size()):
			var ra: Array = roads[a]
			var rb: Array = roads[b]
			if ra.has(rb[0]) or ra.has(rb[1]):
				continue
			var x = Geometry2D.segment_intersects_segment(
				nodes[ra[0]].pos,
				nodes[ra[1]].pos,
				nodes[rb[0]].pos,
				nodes[rb[1]].pos,
			)
			if x != null:
				T.ok(false, "roads %s and %s cross" % [ra, rb])
				return
	# rivers: a road meets a river only at a river stop at its end, and every river stop stands on a river
	var rivers: Array = m.rivers
	T.eq(rivers.size(), spec.rivers, "river count")
	for r in roads:
		for river: PackedVector2Array in rivers:
			for k in river.size() - 1:
				var x = Geometry2D.segment_intersects_segment(
					nodes[r[0]].pos,
					nodes[r[1]].pos,
					river[k],
					river[k + 1],
				)
				if x == null:
					continue
				var at := -1
				for e in r:
					if nodes[e].pos.distance_to(x) < 0.5 and nodes[e].ground == "river":
						at = e
				T.ok(at >= 0, "road %s crosses a river at %s without a river stop" % [r, x])
	for n in nodes:
		if n.ground == "river":
			T.ok(n.city == "", "a river stop is no city")
			var d := INF
			for river: PackedVector2Array in rivers:
				for k in river.size() - 1:
					var on := Geometry2D.get_closest_point_to_segment(n.pos, river[k], river[k + 1])
					d = minf(d, n.pos.distance_to(on))
			T.ok(d < 0.5, "river stop on a river")
	# homes: one per faction, apart, with room to start
	var homes: Array = m.homes
	T.eq(homes.size(), factions, "homes")
	for i in homes.size():
		T.ok(homes.find(homes[i]) == i, "homes differ")
	var gap: int = CampaignData.MAP_HOME_GAP[size]
	for h in homes:
		for o in homes:
			T.ok(
				steps[h][o] <= steps[homes[0]][homes[1]],
				"the first two homes are the farthest apart",
			)
		T.ok(h >= 0 and h < cities, "home is a city")
		var room := false
		for c in cities:
			if c != h and not homes.has(c) and steps[h][c] <= 2:
				room = true
		T.ok(room, "home %d has a neutral city within 2 steps" % h)
		for o in homes:
			if o != h:
				T.ok(
					steps[h][o] >= gap,
					"homes %d and %d %d steps apart, want %d" % [h, o, steps[h][o], gap],
				)
				T.ok(steps[h][o] > 3, "no other faction's city within 3 steps")


func _bfs(adj: Array, from: int) -> Array:
	var d := []
	d.resize(adj.size())
	d.fill(-1)
	d[from] = 0
	var queue := [from]
	while not queue.is_empty():
		var n: int = queue.pop_front()
		for o: int in adj[n]:
			if d[o] < 0:
				d[o] = d[n] + 1
				queue.append(o)
	return d
