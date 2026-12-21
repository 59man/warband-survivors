class_name MapGen
extends RefCounted
## A generated campaign map (phase 6 Ruling 8; phase D Task 1): the shape of CampaignData.MAP (nodes {pos, city, ground},
## towns only; roads as node pairs) plus `rect`, `rivers` (one PackedVector2Array each, running off the map edges) and
## `homes` (one city per faction, the farthest apart first). `features` stays an empty list for the old ink previews.
## Same seed and size, same map: it draws only on its own RandomNumberGenerator. The number of factions only picks the
## homes (and, rarely, needs a further attempt).
##
## How: rivers first (smooth wobbly lines across the short way); towns by best-candidate sampling (a Poisson-disc
## approximation) away from the edge and the rivers; roads from the towns' Delaunay triangulation kept as a relative
## neighbourhood graph (connected) plus the shortest Delaunay edges back for a town with one road; homes by
## farthest-point choice on road steps. The land, the road cells, the bridges and the fords are built from this map by
## MapGrid.of. An attempt that breaks a guarantee (town gap, home gap, room to start) is thrown away and the next one
## draws on from the same generator.

const EDGE := 70.0 # towns keep this far inside the map rect (room for the castle and its name)
const CANDIDATES := 300 # best-candidate sampling: points tried per town
const RIVER_STEP := 40.0 # distance between a river's points
const RIVER_WOBBLE := 40.0 # a river swings at most this far sideways from its line
const TRIES := 200 # attempts per map before it gives up
const CAMP_MARGIN := 3 # cells a camp keeps inside the map rect
const CAMP_TRIES := 400 # camp placements tried per camp before it takes what it has


static func make(seed: int, size: String, factions: int) -> Dictionary:
	var spec: Dictionary = CampaignData.MAP_SIZES[size]
	factions = clampi(factions, spec.factions[0], spec.factions[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("map %d %s" % [seed, size])
	for attempt in TRIES:
		var m := _attempt(rng, spec, CampaignData.MAP_HOME_GAP[size], factions, CampaignData.CAMPS[size])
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
	camps: Dictionary,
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
		nodes.append({ pos = cities[i], city = names[i], ground = "plain" })
	var roads: Array = []
	for link: Vector2i in _links(cities):
		roads.append([link.x, link.y])
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			if nodes[i].pos.distance_to(nodes[j].pos) < CampaignData.MAP_MIN_GAP:
				return { }
	var homes := _homes(nodes.size(), roads, cities.size(), factions, home_gap)
	if homes.is_empty():
		return { }
	return {
		rect = rect,
		nodes = nodes,
		roads = roads,
		rivers = rivers,
		features = [],
		homes = homes,
		camps = _camps(rng, rect, rivers, cities, homes, camps),
	}


## Neutral camps (phase D Part 2 Task 4): `camps.count` cells at least `camps.gap` cells (Chebyshev) from every town and
## from each other and off the rivers, holding `camps.strength` men in all (the nearest to a home the least, the
## farthest the most: stronger farther from homes) as 1 to 3 troop types of any faction's roster (even one kept out of
## the campaign). Loot is rolled here, from `camps.loot` odds, so a save and the computer see the same.
static func _camps(
	rng: RandomNumberGenerator,
	rect: Rect2,
	rivers: Array,
	cities: PackedVector2Array,
	homes: Array[int],
	camps: Dictionary,
) -> Array:
	var count: int = int(camps.count)
	var gap: int = int(camps.gap)
	var town_cells: Array[Vector2i] = []
	for p: Vector2 in cities:
		town_cells.append(_cell_of(p, rect))
	var home_cells: Array[Vector2i] = []
	for h: int in homes:
		home_cells.append(_cell_of(cities[h], rect))
	var w := ceili(rect.size.x / CampaignData.MAP_CELL)
	var hgt := ceili(rect.size.y / CampaignData.MAP_CELL)
	var cells: Array[Vector2i] = []
	var tries := count * CAMP_TRIES
	while cells.size() < count and tries > 0:
		tries -= 1
		var c := Vector2i(
			rng.randi_range(CAMP_MARGIN, maxi(CAMP_MARGIN, w - 1 - CAMP_MARGIN)),
			rng.randi_range(CAMP_MARGIN, maxi(CAMP_MARGIN, hgt - 1 - CAMP_MARGIN)),
		)
		if _within(c, town_cells, gap) or _within(c, cells, gap):
			continue
		var centre := rect.position + (Vector2(c) + Vector2(0.5, 0.5)) * CampaignData.MAP_CELL
		if _river_dist(centre, rivers) < CampaignData.MAP_MIN_GAP:
			continue
		cells.append(c)
	var dists: Array[int] = []
	var dmin := 1 << 30
	var dmax := -1
	for c: Vector2i in cells:
		var d := 1 << 30
		for hc: Vector2i in home_cells:
			d = mini(d, maxi(absi(c.x - hc.x), absi(c.y - hc.y)))
		dists.append(d)
		dmin = mini(dmin, d)
		dmax = maxi(dmax, d)
	var pool := _troop_pool()
	var out: Array = []
	for i in cells.size():
		var t := 0.0 if dmax <= dmin else float(dists[i] - dmin) / float(dmax - dmin)
		var men := maxi(roundi(lerpf(float(camps.strength[0]), float(camps.strength[1]), t)), 1)
		var guards := _guard_pool(pool, t >= 0.5)
		out.append({ cell = cells[i], units = _guard_units(rng, guards, men), loot = _camp_loot(rng, camps, men, pool, t) })
	return out


## The map cell a map-unit point falls in (the same as MapGrid.cell_of, rect.position its origin).
static func _cell_of(p: Vector2, rect: Rect2) -> Vector2i:
	return Vector2i(
		floori((p.x - rect.position.x) / CampaignData.MAP_CELL),
		floori((p.y - rect.position.y) / CampaignData.MAP_CELL),
	)


## True when `c` is within `gap` cells (Chebyshev) of any cell in `cells`.
static func _within(c: Vector2i, cells: Array[Vector2i], gap: int) -> bool:
	for o: Vector2i in cells:
		if maxi(absi(c.x - o.x), absi(c.y - o.y)) < gap:
			return true
	return false


## Every troop key any faction hires (the classes in CLASSES, engines and summoned troops left out): a camp's guards
## and recruits may be of any faction's roster, even one kept out of the campaign.
static func _troop_pool() -> Array[String]:
	var pool: Array[String] = []
	for k: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[k]
		if not GameData.CLASSES.has(u.get("cls", "")) or u.get("engine", false) or u.get("summoned", false):
			continue
		pool.append(k)
	return pool


## A camp's guard troops (phase D2 Task 8: a camp a start army can beat): no mages or siege troops; the camps nearer the
## homes only troops hired at a level-1 building, the far half (`far`) also level-2 hires and their tier-2 promotions.
static func _guard_pool(pool: Array[String], far: bool) -> Array[String]:
	var out: Array[String] = []
	for k in pool:
		var u: Dictionary = GameData.UNITS[k]
		if u.cls == "mage" or u.cls == "siege":
			continue
		var level := int(u.recruit.level) if u.has("recruit") else 3
		if level <= 1 or far and (level <= 2 or int(u.get("tier", 1)) == 2):
			out.append(k)
	return out


## `men` guards as 1 to 3 distinct troop keys of `pool` (any faction), split evenly, larger first.
static func _guard_units(rng: RandomNumberGenerator, pool: Array[String], men: int) -> Dictionary:
	var n := mini(rng.randi_range(1, 3), mini(pool.size(), men))
	var avail := pool.duplicate()
	var keys: Array[String] = []
	for _i in n:
		var at := rng.randi_range(0, avail.size() - 1)
		keys.append(avail[at])
		avail.remove_at(at)
	var units := { }
	var left := men
	for i in keys.size():
		var share := maxi(left / (keys.size() - i), 1)
		units[keys[i]] = share
		left -= share
	return units


## A camp's loot, rolled from `camps.loot` odds: gold (x CAMP_GOLD_PER_MEN men), experience (x CAMP_XP_PER_MEN), an item
## (an ITEMS key) and a recruit regiment (a full regiment of a troop key). Kinds not rolled stay empty. PLAY-13: the
## camp's tier `t` (0 near the homes, 1 far) scales the prizes: a near camp gives cheap items and the guards' own kind of
## recruits (`_guard_pool`), a far one the dear items and the level-2 troops too.
static func _camp_loot(rng: RandomNumberGenerator, camps: Dictionary, men: int, pool: Array[String], t := 0.5) -> Dictionary:
	var odds: Dictionary = camps.loot
	var loot := { gold = 0, xp = 0, item = "", recruits = { } }
	if rng.randf() < float(odds.get("gold", 0.0)):
		loot.gold = roundi(men * CampaignData.CAMP_GOLD_PER_MEN)
	if rng.randf() < float(odds.get("xp", 0.0)):
		loot.xp = roundi(men * CampaignData.CAMP_XP_PER_MEN)
	if rng.randf() < float(odds.get("item", 0.0)):
		var items: Array = GameData.ITEMS.keys()
		items.sort_custom(func(a: String, b: String) -> bool: return GameData.ITEMS[a].value < GameData.ITEMS[b].value)
		var n := items.size()
		var hi := clampi(roundi(lerpf(n * 0.4, float(n), t)) - 1, 0, n - 1) # the dearest item a camp of this tier may give
		var lo := clampi(roundi(lerpf(0.0, n * 0.5, t)), 0, hi)
		loot.item = String(items[rng.randi_range(lo, hi)])
	if rng.randf() < float(odds.get("recruits", 0.0)):
		var from := _guard_pool(pool, t >= 0.5)
		var key: String = from[rng.randi_range(0, from.size() - 1)]
		loot.recruits = { key = key, men = Regiments.size_of(key) }
	return loot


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
			if j != i and steps[i][j] >= 0 and steps[i][j] <= 2:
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
