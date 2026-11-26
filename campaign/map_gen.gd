class_name MapGen
extends RefCounted
## A generated campaign map (phase 6 Ruling 8): the shape of CampaignData.MAP (nodes {pos, city, ground}, cities first,
## then the road stops; roads as node pairs) plus `rect`, `rivers` (one PackedVector2Array each, running off the map
## edges), `features` ({ground, at, radius}: the circles the grounds came from) and `homes` (one city per faction, the
## farthest apart first). Same seed and size, same map: it draws only on
## its own RandomNumberGenerator. The number of factions only picks the homes (and, rarely, needs a further attempt).
##
## How: rivers first (smooth wobbly lines across the short way); cities by best-candidate sampling (a Poisson-disc
## approximation) away from the edge and the rivers; roads from the cities' Delaunay triangulation kept as a relative
## neighbourhood graph (connected, never crossing) plus the shortest Delaunay edges back for a city with one road; each
## river crossing is a "river" stop and each piece of road longer than MAP_STOP_LEN gets one stop halfway; grounds from
## drawn features; homes by farthest-point choice on road steps. An attempt that breaks a guarantee (node gap, home gap,
## room to start) is thrown away and the next one draws on from the same generator.

const EDGE := 70.0 # cities keep this far inside the map rect (room for the castle and its name)
const CANDIDATES := 60 # best-candidate sampling: points tried per city
const RIVER_STEP := 40.0 # distance between a river's points
const RIVER_WOBBLE := 40.0 # a river swings at most this far sideways from its line
const FEATURE_RADIUS := Vector2(80, 140) # a drawn feature's radius, from x to y
const TRIES := 100 # attempts per map before it gives up (200 seeds per size needed at most 17, large with 6 factions)


static func make(seed: int, size: String, factions: int) -> Dictionary:
	var spec: Dictionary = CampaignData.MAP_SIZES[size]
	factions = clampi(factions, spec.factions[0], spec.factions[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("map %d %s" % [seed, size])
	for attempt in TRIES:
		var m := _attempt(rng, spec, CampaignData.MAP_HOME_GAP[size], factions)
		if not m.is_empty():
			m.seed = seed
			m.size = size
			return m
	push_error("MapGen: no map for seed %d size %s factions %d" % [seed, size, factions])
	return { }


## One try; {} when a guarantee fails.
static func _attempt(
	rng: RandomNumberGenerator,
	spec: Dictionary,
	home_gap: int,
	factions: int,
) -> Dictionary:
	var rect := Rect2(Vector2.ZERO, spec.rect)
	var rivers := _rivers(rng, rect, spec.rivers)
	var cities := _cities(rng, rect, spec.cities, spec.city_gap, rivers)
	if cities.is_empty():
		return { }
	var names: Array = CampaignData.MAP_CITY_NAMES.duplicate()
	for i in range(names.size() - 1, 0, -1): # Fisher-Yates on our generator (Array.shuffle uses the global one)
		var j := rng.randi_range(0, i)
		var t = names[i]
		names[i] = names[j]
		names[j] = t
	var nodes: Array = []
	for i in cities.size():
		nodes.append({ pos = cities[i], city = names[i], ground = "" })
	var roads: Array = []
	for link: Vector2i in _links(cities):
		_lay_road(nodes, roads, link.x, link.y, rivers)
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			if nodes[i].pos.distance_to(nodes[j].pos) < CampaignData.MAP_MIN_GAP:
				return { }
	var features := _grounds(rng, nodes, rect, spec.features)
	var homes := _homes(nodes.size(), roads, cities.size(), factions, home_gap)
	if homes.is_empty():
		return { }
	return {
		rect = rect,
		nodes = nodes,
		roads = roads,
		rivers = rivers,
		features = features,
		homes = homes,
	}


## `count` rivers across the short way of the map (one river: either way, by seed), each in its own band, so they never
## meet: a drifting line plus two sine swings.
static func _rivers(rng: RandomNumberGenerator, rect: Rect2, count: int) -> Array:
	var down := rect.size.x >= rect.size.y if count > 1 else rng.randf() < 0.5 # flows from top to bottom
	var length := rect.size.y if down else rect.size.x
	var width := rect.size.x if down else rect.size.y
	var out: Array = []
	for i in count:
		var base := width * (i + 1) / (count + 1) + rng.randf_range(-0.05, 0.05) * width
		var drift := rng.randf_range(-0.05, 0.05) * width / count
		var f1 := rng.randf_range(1.0, 2.0)
		var f2 := rng.randf_range(2.5, 4.0)
		var p1 := rng.randf() * TAU
		var p2 := rng.randf() * TAU
		var steps := ceili((length + 20.0) / RIVER_STEP)
		var line := PackedVector2Array()
		for k in steps + 1:
			var t := float(k) / steps
			var u := -10.0 + t * (length + 20.0)
			var v := base + drift * (2.0 * t - 1.0)
			v += RIVER_WOBBLE * (0.7 * sin(TAU * f1 * t + p1) + 0.3 * sin(TAU * f2 * t + p2))
			line.append(Vector2(v, u) if down else Vector2(u, v))
		out.append(line)
	return out


static func _river_dist(p: Vector2, rivers: Array) -> float:
	var d := INF
	for line: PackedVector2Array in rivers:
		for k in line.size() - 1:
			d = minf(
				d,
				p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])),
			)
	return d


## Best-candidate sampling: each city is the one of CANDIDATES random points farthest from the cities before it.
## Empty when a city would come closer than `gap`.
static func _cities(
	rng: RandomNumberGenerator,
	rect: Rect2,
	count: int,
	gap: float,
	rivers: Array,
) -> PackedVector2Array:
	var inner := rect.grow(-EDGE)
	var out := PackedVector2Array()
	for i in count:
		var best := Vector2.ZERO
		var best_d := -1.0
		for k in CANDIDATES:
			var p := Vector2(
				rng.randf_range(inner.position.x, inner.end.x),
				rng.randf_range(inner.position.y, inner.end.y),
			)
			if _river_dist(p, rivers) < CampaignData.MAP_MIN_GAP:
				continue
			var d := INF
			for q in out:
				d = minf(d, p.distance_to(q))
			if d > best_d:
				best_d = d
				best = p
		if best_d < gap:
			return PackedVector2Array()
		out.append(best)
	return out


## City pairs joined by a road: the relative neighbourhood graph of the Delaunay edges (an edge stays when no city is
## nearer to both its ends than they are to each other), then the shortest other Delaunay edges for a city with fewer
## than 2 roads (none past 4 roads, none passing a city closer than the node gap).
static func _links(pts: PackedVector2Array) -> Array[Vector2i]:
	var tri := Geometry2D.triangulate_delaunay(pts)
	var edges := { }
	for t in range(0, tri.size(), 3):
		for e in 3:
			var a := tri[t + e]
			var b := tri[t + (e + 1) % 3]
			edges[Vector2i(mini(a, b), maxi(a, b))] = true
	var keep: Array[Vector2i] = []
	var rest: Array[Vector2i] = []
	var roads := PackedInt32Array()
	roads.resize(pts.size())
	for e: Vector2i in edges:
		var d := pts[e.x].distance_to(pts[e.y])
		var lune := false
		for r in pts.size():
			if (
				r != e.x and r != e.y
				and maxf(pts[r].distance_to(pts[e.x]), pts[r].distance_to(pts[e.y])) < d
			):
				lune = true
				break
		if lune:
			rest.append(e)
		else:
			keep.append(e)
			roads[e.x] += 1
			roads[e.y] += 1
	rest.sort_custom(
		func(a: Vector2i, b: Vector2i):
			return pts[a.x].distance_to(pts[a.y]) < pts[b.x].distance_to(pts[b.y]),
	)
	for e in rest:
		if (roads[e.x] >= 2 and roads[e.y] >= 2) or roads[e.x] >= 4 or roads[e.y] >= 4:
			continue
		var clear := true
		for r in pts.size():
			if r != e.x and r != e.y:
				var near := Geometry2D.get_closest_point_to_segment(pts[r], pts[e.x], pts[e.y])
				if pts[r].distance_to(near) < CampaignData.MAP_MIN_GAP:
					clear = false
		if clear:
			keep.append(e)
			roads[e.x] += 1
			roads[e.y] += 1
	return keep


## Lays the road from city a to city b: a "river" stop on each river crossing, one stop halfway along each piece
## between them longer than MAP_STOP_LEN, the road pairs in order from a.
static func _lay_road(nodes: Array, roads: Array, a: int, b: int, rivers: Array) -> void:
	var from: Vector2 = nodes[a].pos
	var to: Vector2 = nodes[b].pos
	var length := from.distance_to(to)
	var cuts: Array[float] = []
	for line: PackedVector2Array in rivers:
		for k in line.size() - 1:
			var x = Geometry2D.segment_intersects_segment(from, to, line[k], line[k + 1])
			if x != null:
				cuts.append(from.distance_to(x))
	cuts.sort()
	cuts.append(length) # the far end
	var path: Array[int] = [a]
	var last := 0.0
	for c in cuts:
		if c - last > CampaignData.MAP_STOP_LEN:
			path.append(nodes.size())
			nodes.append({ pos = from.lerp(to, (last + c) * 0.5 / length), city = "", ground = "" })
		if c < length:
			path.append(nodes.size())
			nodes.append({ pos = from.lerp(to, c / length), city = "", ground = "river" })
		last = c
	path.append(b)
	for i in path.size() - 1:
		roads.append([path[i], path[i + 1]])


## Drawn features (a mountain range, a wood, a marsh: circles of FEATURE_RADIUS) give the ground of every node not on a
## river: the feature it lies deepest in, else plain. Returns the features ({ground, at, radius}) for the map screen
## to draw mountains, woods and marsh in the same circles.
static func _grounds(
	rng: RandomNumberGenerator,
	nodes: Array,
	rect: Rect2,
	features: Dictionary,
) -> Array:
	var drawn: Array = []
	for ground: String in features:
		for i in features[ground]:
			var at := Vector2(rng.randf_range(0, rect.size.x), rng.randf_range(0, rect.size.y))
			drawn.append(
				{
					ground = ground,
					at = at,
					radius = rng.randf_range(FEATURE_RADIUS.x, FEATURE_RADIUS.y),
				}
			)
	for n in nodes:
		if n.ground != "":
			continue
		n.ground = "plain"
		var deepest := 1.0
		for f in drawn:
			var depth: float = n.pos.distance_to(f.at) / f.radius
			if depth < deepest:
				deepest = depth
				n.ground = f.ground
	return drawn


## Road steps from `from` to every node.
static func _steps(adj: Array, from: int) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(adj.size())
	d.fill(-1)
	d[from] = 0
	var queue: Array[int] = [from]
	var head := 0
	while head < queue.size():
		var n := queue[head]
		head += 1
		for o: int in adj[n]:
			if d[o] < 0:
				d[o] = d[n] + 1
				queue.append(o)
	return d


## `factions` home cities as far apart in road steps as farthest-point choice finds (tried from every city), each with
## another city within 2 steps (room to start). Ordered: the farthest pair first, then each the farthest from those
## before it. Empty when two homes would be closer than `gap` steps.
static func _homes(count: int, roads: Array, cities: int, factions: int, gap: int) -> Array[int]:
	var adj: Array = []
	adj.resize(count)
	for i in count:
		adj[i] = []
	for r: Array in roads:
		adj[r[0]].append(r[1])
		adj[r[1]].append(r[0])
	var steps: Array[PackedInt32Array] = []
	for i in cities:
		steps.append(_steps(adj, i))
	var roomy: Array[int] = []
	for i in cities:
		for j in cities:
			if j != i and steps[i][j] <= 2:
				roomy.append(i)
				break
	var best: Array[int] = []
	var best_score := Vector2i(-1, -1) # (closest pair, sum of all pairs)
	for start in roomy:
		var picked: Array[int] = [start]
		while picked.size() < factions:
			var pick := _farthest(steps, roomy, picked)
			if pick < 0:
				break
			picked.append(pick)
		if picked.size() < factions:
			continue
		var score := Vector2i(1 << 30, 0)
		for i in picked.size():
			for j in range(i + 1, picked.size()):
				score.x = mini(score.x, steps[picked[i]][picked[j]])
				score.y += steps[picked[i]][picked[j]]
		if score > best_score:
			best_score = score
			best = picked
	if best_score.x < gap:
		return []
	var first := Vector2i(best[0], best[1])
	for i in best.size():
		for j in range(i + 1, best.size()):
			if steps[best[i]][best[j]] > steps[first.x][first.y]:
				first = Vector2i(best[i], best[j])
	var out: Array[int] = [first.x, first.y]
	while out.size() < factions:
		out.append(_farthest(steps, best, out))
	return out


## The one of `pool` not in `picked` whose nearest picked city is the most road steps away (-1: none left).
static func _farthest(steps: Array[PackedInt32Array], pool: Array[int], picked: Array[int]) -> int:
	var pick := -1
	var pick_d := -1
	for c in pool:
		if picked.has(c):
			continue
		var d := 1 << 30
		for p in picked:
			d = mini(d, steps[p][c])
		if d > pick_d:
			pick_d = d
			pick = c
	return pick
