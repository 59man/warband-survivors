class_name MapGrid
extends RefCounted
## The campaign land as square cells (phase D Task 1): each cell has a ground kind, a height in metres and flags for a
## road, a river, a bridge, a ford, a town and a camp. Built from a map Dictionary every time (never saved): a generated map
## (has `size`) gets noise land, a hand-made node map (CampaignData.MAP, no `size`) is rasterised from its nodes and
## roads. Paths are cheapest routes over the ground costs; a river is crossed only at a bridge or a ford.
##
## Everything is deterministic: the noise is seeded from `map.seed` and AStarGrid2D breaks ties the same way every run.

const ROAD := 1
const RIVER := 2
const BRIDGE := 4
const FORD := 8
const TOWN := 16
const CAMP := 32

const DIAGONAL := 1.41421356237 # a diagonal step's share of a cell's cost
const EDGE_PAD := 8 # cells of land around a hand-made map's nodes

var size := Vector2i.ZERO # cells
var origin := Vector2.ZERO # map units of cell (0, 0)'s corner
var ground := PackedByteArray() # index into CampaignData.MAP_TERRAIN.keys()
var height := PackedFloat32Array() # metres, 0 = low ground
var flags := PackedByteArray()
## One Array[Vector2i] of the cells of a river, in order along it (the RIVER flag is also set on each). MapView draws
## each chain as one ribbon. Empty on a map with no rivers.
var rivers: Array = []

var _keys: Array = []
var _index := { }
var _plain := 0
var _hills := 0
var _forest := 0
var _marsh := 0
var _astar: AStarGrid2D
var _wsize := 0 # the weather region's side in cells (0 = no weather: every cell clear), set by set_weather
var _wkinds: Array[String] = [] # a GameData.WEATHER key per region, row by row
var _wmult := PackedFloat32Array() # the kind's map_cost_mult per region


func _init() -> void:
	_keys = CampaignData.MAP_TERRAIN.keys()
	for i in _keys.size():
		_index[String(_keys[i])] = i
	_plain = _index.plain
	_hills = _index.hills
	_forest = _index.forest
	_marsh = _index.marsh


## The grid of `map`: a generated map is the land from its seed; a hand-made one is rasterised.
static func of(map: Dictionary) -> MapGrid:
	var g := MapGrid.new()
	if map.has("size"):
		g._generated(map)
	else:
		g._rasterised(map)
	g._astar = g._make_astar(false)
	return g


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(
		floori((p.x - origin.x) / CampaignData.MAP_CELL),
		floori((p.y - origin.y) / CampaignData.MAP_CELL),
	)


func centre(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * CampaignData.MAP_CELL


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y


func idx(c: Vector2i) -> int:
	return c.y * size.x + c.x


func ground_at(c: Vector2i) -> String:
	if not inside(c):
		return ""
	return String(_keys[ground[idx(c)]])


func has(c: Vector2i, bit: int) -> bool:
	return inside(c) and (flags[idx(c)] & bit) != 0


## The cost to walk into `c`: a road's or a ford's own cost, else its ground's, times its weather's map_cost_mult; INF where a river is not crossed.
func cost(c: Vector2i) -> float:
	if not inside(c):
		return INF
	var f := flags[idx(c)]
	if (f & RIVER) != 0 and (f & BRIDGE) == 0 and (f & FORD) == 0:
		return INF
	var base: float
	if (f & FORD) != 0:
		base = float(CampaignData.MAP_TERRAIN.ford.cost)
	elif (f & ROAD) != 0:
		base = float(CampaignData.MAP_TERRAIN.road.cost)
	else:
		base = float(CampaignData.MAP_TERRAIN[ground_at(c)].cost)
	return base * (_wmult[region_of(c)] if _wsize > 0 else 1.0)


## The number of weather regions across and down for squares of `side` cells.
func regions(side: int) -> Vector2i:
	return Vector2i(ceili(float(size.x) / side), ceili(float(size.y) / side))


## The weather region index (row by row) of a cell, for the side given to set_weather.
@warning_ignore("integer_division")
func region_of(c: Vector2i) -> int:
	return (c.y / _wsize) * regions(_wsize).x + c.x / _wsize


## The weather of every cell: `kinds` holds one GameData.WEATHER key per region of `side` cells square, row by row
## (campaign weather, phase 10 Part 3). Moves cost map_cost_mult times more and the path grid's weights follow.
## An empty `kinds` is clear everywhere.
func set_weather(side: int, kinds: Array[String]) -> void:
	_wsize = side if not kinds.is_empty() else 0
	_wkinds = kinds.duplicate()
	_wmult.resize(kinds.size())
	for i in kinds.size():
		_wmult[i] = float(GameData.weather(kinds[i]).map_cost_mult)
	if _astar == null:
		return
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if not _astar.is_point_solid(c):
				_astar.set_point_weight_scale(c, _base_weight(c))


## The GameData.WEATHER key at `c` ("clear" with no weather set or off the map).
func weather_at(c: Vector2i) -> String:
	return _wkinds[region_of(c)] if _wsize > 0 and inside(c) else "clear"


## The cheapest path from `from` to `to`, both ends included (8 directions, no corner cutting past an impassable cell).
## Cells in `avoid` (cell -> true) cannot be walked, except `to`. Empty when there is no way.
## `unknown` (one byte per cell, 1 = the walker has seen it) prices a cell it is not set for as plain and lets it be
## passed: a walker that has not seen the land knows neither its river nor its cost. An empty array is every cell seen.
func path(
	from: Vector2i,
	to: Vector2i,
	avoid: Dictionary = { },
	unknown := PackedByteArray(),
) -> Array[Vector2i]:
	if not inside(from) or not inside(to):
		return []
	if from == to:
		return [from]
	var made_solid: Array[Vector2i] = [] # set solid, to set open again
	var made_open: Array[Vector2i] = [] # set open, to set solid again
	var weighed: Array[Vector2i] = [] # priced plain, to give back its own weight
	if unknown.size() == size.x * size.y:
		for y in size.y:
			for x in size.x:
				var c := Vector2i(x, y)
				if unknown[idx(c)] != 0:
					continue
				if _astar.is_point_solid(c):
					_astar.set_point_solid(c, false)
					made_open.append(c)
				var w := _weight(CampaignData.MAP_TERRAIN.plain.cost)
				if not is_equal_approx(_astar.get_point_weight_scale(c), w):
					_astar.set_point_weight_scale(c, w)
					weighed.append(c)
	for c: Vector2i in avoid:
		if c == to or not inside(c) or _astar.is_point_solid(c):
			continue
		_astar.set_point_solid(c, true)
		made_solid.append(c)
	var found := _astar.get_id_path(from, to)
	var cells: Array[Vector2i] = []
	cells.assign(found)
	for c in made_solid:
		_astar.set_point_solid(c, false)
	for c in made_open:
		_astar.set_point_solid(c, true)
	for c in weighed:
		_astar.set_point_weight_scale(c, _base_weight(c))
	return cells # OPT-13: no update() either way: solid and weight changes take effect at once (update is for the region)


## The weight the path grid gives a cell: `_weight` of its cost, or 1 for an impassable one (AStarGrid2D wants a positive weight).
func _base_weight(c: Vector2i) -> float:
	var k := cost(c)
	return 1.0 if k == INF else _weight(k)


## A cost as a path grid's weight, counted in roads, the cheapest ground: AStarGrid2D guesses 1 a cell for the way still to go
## and finds the cheapest way only when no cell weighs less (with a road at 0.6 two ways in three were not the cheapest).
static func _weight(k: float) -> float:
	return k / float(CampaignData.MAP_TERRAIN.road.cost)


## The sum of `cost` over every cell but the first; a diagonal step costs DIAGONAL times its cell.
func path_cost(cells: Array[Vector2i]) -> float:
	var total := 0.0
	for i in range(1, cells.size()):
		var step := cells[i] - cells[i - 1]
		var k := DIAGONAL if step.x != 0 and step.y != 0 else 1.0
		total += cost(cells[i]) * k
	return total


## Cells whose centre is within `radius` cells of `c`'s centre, in row order.
func circle(c: Vector2i, radius: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var reach := ceili(maxf(radius, 0.0))
	var r2 := radius * radius
	for y in range(c.y - reach, c.y + reach + 1):
		for x in range(c.x - reach, c.x + reach + 1):
			var o := Vector2i(x, y)
			if inside(o) and Vector2(o - c).length_squared() <= r2 + 0.0001:
				out.append(o)
	return out


## The cell of a map node's pos.
func town_cell(map: Dictionary, node: int) -> Vector2i:
	return cell_of(map.nodes[node].pos)


func _generated(map: Dictionary) -> void:
	_init_grid(map.rect)
	_land(int(map.get("seed", 0)))
	_towns(map)
	rivers = _rasterise_rivers(map.get("rivers", []))
	_roads(map)
	_fords(map, rivers)
	_camps(map)


func _rasterised(map: Dictionary) -> void:
	_init_grid(_node_bounds(map.nodes).grow(CampaignData.MAP_CELL * EDGE_PAD))
	for n: Dictionary in map.nodes:
		var c := cell_of(n.pos)
		if not inside(c):
			continue
		var key := String(n.get("ground", "plain"))
		if key == "river":
			key = "plain"
		if not _index.has(key):
			key = "plain"
		var gi: int = _index[key]
		for o in circle(c, 3.0):
			ground[idx(o)] = gi
	for n: Dictionary in map.nodes:
		if String(n.get("city", "")) != "":
			flags[idx(cell_of(n.pos))] = flags[idx(cell_of(n.pos))] | TOWN
		if String(n.get("ground", "")) == "river":
			var f := flags[idx(cell_of(n.pos))]
			flags[idx(cell_of(n.pos))] = (f | FORD | ROAD) & ~BRIDGE
	rivers = _rasterise_rivers(map.get("rivers", []))
	_roads(map)
	for n: Dictionary in map.nodes: # a river stop is a ford, whatever a road laid over it
		if String(n.get("ground", "")) == "river":
			var f := flags[idx(cell_of(n.pos))]
			flags[idx(cell_of(n.pos))] = (f | FORD | ROAD) & ~BRIDGE
	_camps(map)


## Marks the CAMP flag on every camp cell of `map` (a view reads it; the rules use Campaign.camp_at).
func _camps(map: Dictionary) -> void:
	for camp: Dictionary in map.get("camps", []):
		var c: Vector2i = camp.get("cell", Vector2i(-1, -1))
		if inside(c):
			flags[idx(c)] = flags[idx(c)] | CAMP


func _init_grid(rect: Rect2) -> void:
	origin = rect.position
	size = Vector2i(
		maxi(1, ceili(rect.size.x / CampaignData.MAP_CELL)),
		maxi(1, ceili(rect.size.y / CampaignData.MAP_CELL)),
	)
	var n := size.x * size.y
	ground.resize(n)
	ground.fill(_plain)
	height.resize(n)
	height.fill(0.0)
	flags.resize(n)
	flags.fill(0)


## Two seeded noise fields: a rolling height, and patches of wood and wet ground.
func _land(seed: int) -> void:
	var land := FastNoiseLite.new()
	land.seed = seed
	land.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	land.frequency = 0.035
	land.fractal_type = FastNoiseLite.FRACTAL_FBM
	land.fractal_octaves = 4
	var wet := FastNoiseLite.new()
	wet.seed = seed + 1013
	wet.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wet.frequency = 0.07
	wet.fractal_type = FastNoiseLite.FRACTAL_FBM
	wet.fractal_octaves = 3
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			var h := (land.get_noise_2d(x, y) + 1.0) * 0.5
			var w := (wet.get_noise_2d(x, y) + 1.0) * 0.5
			height[i] = maxf(0.0, h - 0.3) * 70.0
			if h > 0.7:
				ground[i] = _hills
			elif h < 0.33 and w > 0.62:
				ground[i] = _marsh
			elif w > 0.6:
				ground[i] = _forest


func _towns(map: Dictionary) -> void:
	for i in map.nodes.size():
		var c := cell_of(map.nodes[i].pos)
		if not inside(c):
			continue
		flags[idx(c)] = flags[idx(c)] | TOWN
		ground[idx(c)] = _plain


func _rasterise_rivers(rivers: Array) -> Array:
	var out: Array = []
	for line: PackedVector2Array in rivers:
		var cells: Array[Vector2i] = []
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var steps := maxi(1, ceili(a.distance_to(b) / (CampaignData.MAP_CELL * 0.5)))
			for s in steps + 1:
				var c := cell_of(a.lerp(b, float(s) / steps))
				if not inside(c):
					continue
				flags[idx(c)] = flags[idx(c)] | RIVER
				if not cells.has(c):
					cells.append(c)
		out.append(cells)
	return out


## Lays every road link's cheapest way over the land, a bridge where it meets a river. A probe route (rivers crossable
## anywhere) finds the crossing; the road is then laid on a grid where only its bridges cross, so the road itself is
## always walkable under the public rules.
func _roads(map: Dictionary) -> void:
	var probe := _make_astar(true)
	var strict := _make_astar(false)
	for link: Array in map.roads:
		var a := cell_of(map.nodes[link[0]].pos)
		var b := cell_of(map.nodes[link[1]].pos)
		if _bridge_crossings(map, map.nodes[link[0]].pos, map.nodes[link[1]].pos, strict):
			strict.update()
		var cells := _search(strict, a, b)
		if cells.is_empty(): # a river corner the straight line missed: bridge where the probe crosses
			var across := _search(probe, a, b)
			var bridged := false
			for c: Vector2i in across:
				for o in circle(c, 2.5):
					if has(o, RIVER) and not has(o, FORD) and not has(o, BRIDGE):
						flags[idx(o)] = flags[idx(o)] | BRIDGE
						strict.set_point_solid(o, false)
						strict.set_point_weight_scale(o, _base_weight(o))
						bridged = true
			if bridged:
				strict.update()
			cells = _search(strict, a, b)
		if cells.is_empty():
			push_error("MapGrid: no road from %s to %s" % [a, b])
			continue
		for c: Vector2i in cells:
			var f := flags[idx(c)]
			flags[idx(c)] = f | ROAD
			if (f & RIVER) != 0 and (f & FORD) == 0:
				flags[idx(c)] = flags[idx(c)] | BRIDGE
			if ground[idx(c)] == _marsh:
				ground[idx(c)] = _plain
		for c: Vector2i in cells:
			probe.set_point_weight_scale(c, _base_weight(c))
			strict.set_point_weight_scale(c, _base_weight(c))
		probe.update()
		strict.update()
	_settle_roads(map)


## Marks the cheapest cells between each linked pair as road until every link's own path is all road, so a road is the
## cheapest way between the towns it joins (a later road can make part of an earlier one skip a bend). The cells no link's
## way uses any more are land again: left as road they lay beside the new way, a road several cells wide (owner note 61).
func _settle_roads(map: Dictionary) -> void:
	var walk := _make_astar(false)
	var used := { }
	for round in 8:
		var changed := false
		used.clear()
		for link: Array in map.roads:
			var a := cell_of(map.nodes[link[0]].pos)
			var b := cell_of(map.nodes[link[1]].pos)
			for c: Vector2i in _search(walk, a, b):
				used[c] = true
				if has(c, ROAD):
					continue
				flags[idx(c)] = flags[idx(c)] | ROAD
				if ground[idx(c)] == _marsh:
					ground[idx(c)] = _plain
				walk.set_point_weight_scale(c, _base_weight(c))
				changed = true
		walk.update() # BUG-39: once per round, not per link (weights apply to the next search without it anyway)
		if not changed:
			break
	for i in flags.size():
		@warning_ignore("integer_division")
		if (flags[i] & (ROAD | FORD)) == ROAD and not used.has(Vector2i(i % size.x, i / size.x)):
			flags[i] = flags[i] & ~ROAD


## Marks a bridge on each river the straight link from `from` to `to` crosses; true when one was added.
func _bridge_crossings(map: Dictionary, from: Vector2, to: Vector2, strict: AStarGrid2D) -> bool:
	var added := false
	for line: PackedVector2Array in map.get("rivers", []):
		for k in line.size() - 1:
			var x = Geometry2D.segment_intersects_segment(from, to, line[k], line[k + 1])
			if x == null:
				continue
			for o in circle(cell_of(x), 1.5):
				if has(o, RIVER) and not has(o, FORD) and not has(o, BRIDGE):
					flags[idx(o)] = flags[idx(o)] | BRIDGE
					strict.set_point_solid(o, false)
					strict.set_point_weight_scale(o, _base_weight(o))
					added = true
	return added


## Fords on each river where no road crosses it.
func _fords(map: Dictionary, rivers: Array) -> void:
	var count := int(CampaignData.MAP_FORDS.get(String(map.get("size", "")), 0))
	for cells: Array in rivers:
		var usable: Array[Vector2i] = []
		for c: Vector2i in cells:
			if not has(c, FORD) and not _near_road(c, 3):
				usable.append(c)
		var spots: Array[Vector2i] = [] # BUG-39: spaced along the whole stretch, before any is taken out of `usable`
		for i in mini(count, usable.size()):
			spots.append(
				usable[
					clampi(int((i + 1) * usable.size() / float(count + 1)), 0, usable.size() - 1)
				]
			)
		for c: Vector2i in spots:
			flags[idx(c)] = flags[idx(c)] | FORD


func _near_road(c: Vector2i, reach: int) -> bool:
	for y in range(c.y - reach, c.y + reach + 1):
		for x in range(c.x - reach, c.x + reach + 1):
			if has(Vector2i(x, y), ROAD):
				return true
	return false


func _make_astar(cross_rivers: bool) -> AStarGrid2D:
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.jumping_enabled = false
	astar.update()
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			var f := flags[idx(c)]
			var river := (f & RIVER) != 0 and (f & BRIDGE) == 0 and (f & FORD) == 0
			astar.set_point_solid(c, river and not cross_rivers)
			if cross_rivers and river:
				astar.set_point_weight_scale(c, _weight(CampaignData.MAP_TERRAIN.ford.cost))
			else:
				astar.set_point_weight_scale(c, _base_weight(c))
	astar.update()
	return astar


func _search(astar: AStarGrid2D, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if not inside(from) or not inside(to):
		return []
	var found := astar.get_id_path(from, to)
	var cells: Array[Vector2i] = []
	cells.assign(found)
	return cells


func _node_bounds(nodes: Array) -> Rect2:
	if nodes.is_empty():
		return Rect2(Vector2.ZERO, Vector2(100, 100))
	var lo: Vector2 = nodes[0].pos
	var hi: Vector2 = nodes[0].pos
	for n: Dictionary in nodes:
		lo = lo.min(n.pos)
		hi = hi.max(n.pos)
	return Rect2(lo, hi - lo)
