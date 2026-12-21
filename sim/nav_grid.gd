class_name NavGrid
extends RefCounted
## Blocked ground and path finding on a grid of CELL metres over the arena. Walls, gates and buildings are rects of
## blocked cells; nobody stands in one. Paths are shared: units in the same PATH_CELL cell going to the same PATH_CELL
## cell use one cached path, and at most PATHS_PER_STEP new paths are made per step. Free cells are labelled by
## connected region, so an unreachable goal is known at once instead of by a search of the whole grid.
## Deterministic: no randomness, no unordered iteration.

const CELL := 2.0
const PATH_CELL := 8.0
const PATHS_PER_STEP := 24
const LOOK_AHEAD := 4 # path points past the nearest one a unit may head for
const MAX_CACHED := 4096 # ponytail: the cache is dropped whole when it grows past this; LRU if targets churn a lot

var _origin: Vector2
var _w := 0 # cells across and down
var _h := 0
var _count := PackedInt32Array() # per cell, how many blocked rects cover it (overlapping rects unblock separately)
# Rebuilt after set_blocked, when next needed: per cell, its connected region of free cells (-1 when blocked), and
# its clearance, the distance in cells (Chebyshev) to the nearest blocked cell (0 when blocked).
var _region := PackedInt32Array()
var _clear := PackedInt32Array()
var _dirty := true
var _astar := AStarGrid2D.new()
var _pw := 0 # PATH_CELL cells across and down
var _mixed := PackedByteArray() # per PATH_CELL cell, 1 if a blocked cell lies in it (BUG-35: goals there are keyed finely)
var _ph := 0
var _paths := { } # cache key (see _key) to PackedVector2Array of cell centres; empty = no path
var _made := 0


func _init(arena: Rect2) -> void:
	_origin = arena.position
	_w = maxi(ceili(arena.size.x / CELL), 1)
	_h = maxi(ceili(arena.size.y / CELL), 1)
	_count.resize(_w * _h)
	_region.resize(_w * _h)
	_clear.resize(_w * _h)
	_pw = ceili(arena.size.x / PATH_CELL) + 1
	_ph = ceili(arena.size.y / PATH_CELL) + 1
	_mixed.resize(_pw * _ph)
	_astar.region = Rect2i(0, 0, _w, _h)
	_astar.cell_size = Vector2(CELL, CELL)
	_astar.offset = _origin + Vector2(CELL, CELL) * 0.5 # point positions are cell centres
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.jumping_enabled = true # jump points: about 6x quicker, and sparse paths (straight runs between points)
	_astar.update()


## Blocks (or unblocks) every cell `rect` touches. Clears the path cache.
func set_blocked(rect: Rect2, on: bool) -> void:
	var a := Vector2i(((rect.position - _origin) / CELL).floor()).max(Vector2i.ZERO)
	var b := Vector2i(((rect.end - _origin) / CELL).ceil()).min(Vector2i(_w, _h))
	for y in range(a.y, b.y):
		for x in range(a.x, b.x):
			var i := y * _w + x
			_count[i] = maxi(_count[i] + (1 if on else -1), 0)
			_astar.set_point_solid(Vector2i(x, y), _count[i] > 0)
	_paths.clear()
	_dirty = true


## True in a blocked cell. A point outside the arena counts as the edge cell it is clamped to, as units are.
func is_blocked(p: Vector2) -> bool:
	return _count[_index(p)] > 0


## True if no point along the line from `a` to `b` (both ends included) is blocked: sampled every CELL / 2 metres
## next to blocked ground, and in longer steps where the clearance shows every cell within reach is free.
func line_clear(a: Vector2, b: Vector2) -> bool:
	if _dirty:
		_rebuild()
	var length := a.distance_to(b)
	var dir := (b - a) / length if length > 0.0 else Vector2.ZERO
	var t := 0.0
	while t < length:
		var k := _clear[_index(a + dir * t)]
		if k == 0:
			return false
		t += (k - 1) * CELL if k > 1 else CELL * 0.5 # every point that close is in a cell within k - 1 of this one
	return _count[_index(b)] == 0


## Centre of the free cell nearest `p` (ties: the first in ring order); `p`'s own cell if it is free.
## Vector2.INF if every cell is blocked.
func nearest_free(p: Vector2) -> Vector2:
	var c := _cell(p)
	var best := Vector2.INF
	var bd := INF
	for k in maxi(_w, _h):
		if (k - 0.5) * CELL * (k - 0.5) * CELL > bd: # every cell k rings out is at least (k - 0.5) cells away
			break
		for y in range(c.y - k, c.y + k + 1):
			var edge := y == c.y - k or y == c.y + k
			var x := c.x - k
			while x <= c.x + k:
				if x >= 0 and y >= 0 and x < _w and y < _h and _count[y * _w + x] == 0:
					var q := _astar.get_point_position(Vector2i(x, y))
					var d := p.distance_squared_to(q)
					if d < bd:
						bd = d
						best = q
				x += 1 if edge or k == 0 else 2 * k
	return best


## Where a unit at `from` should head to reach `to`: `to` itself if the line is clear; else the farthest of the next
## LOOK_AHEAD points of the cached path that `from` can see; Vector2.INF if no path exists; `to` when this step's budget
## of new paths is spent (the unit slides along the wall and asks again at its next think; waiting in place instead stalled
## the defence preset, BUG-35).
## A goal in blocked ground (a gate, a wall) is reached as near as the free ground allows.
func waypoint(from: Vector2, to: Vector2) -> Vector2:
	if line_clear(from, to):
		return to
	var a := _cell(nearest_free(from) if is_blocked(from) else from)
	var r := _region[a.y * _w + a.x]
	var b := _cell(to)
	var wet := _count[b.y * _w + b.x] > 0
	if wet: # a goal in blocked ground: back from it towards `from`, the first cell of r
		var n := maxi(ceili(to.distance_to(from) / (CELL * 0.5)), 1)
		for i in n + 1:
			b = _cell(to.lerp(from, i / float(n)))
			if _region[b.y * _w + b.x] == r:
				break
		b = b if _region[b.y * _w + b.x] == r else a
	if _region[b.y * _w + b.x] != r:
		return Vector2.INF
	var tc := _path_cell(to)
	var fc := _path_cell(from)
	var path = _path(_key(fc.y * _pw + fc.x, tc, false, wet, b), a, b)
	if path == null:
		return to
	var w := _visible(path, from)
	if w != Vector2.INF or path.is_empty():
		return w
	# `from` sees none of the shared path (it came from across a wall in the same PATH_CELL cell): a path of its own
	path = _path(_key(a.y * _w + a.x, tc, true, wet, b), a, b)
	if path == null:
		return to
	w = _visible(path, from)
	if w != Vector2.INF or path.is_empty():
		return w
	return path[mini(_nearest_index(path, from) + 1, path.size() - 1)]


## Resets the budget of new paths; call at the start of every step.
func begin_step() -> void:
	_made = 0


## New paths made in this step.
func paths_made() -> int:
	return _made


## The cached path for `key`, made from cell `a` to cell `b` if missing; null when the budget is spent.
func _path(key: int, a: Vector2i, b: Vector2i) -> Variant:
	if _paths.has(key):
		return _paths[key]
	if _made >= PATHS_PER_STEP:
		return null
	_made += 1
	if _paths.size() >= MAX_CACHED:
		_paths.clear()
	var path := _astar.get_point_path(a, b, false)
	_paths[key] = path
	return path


## Clearance by a breadth-first search out from every blocked cell (8 neighbours), then regions by a flood fill from
## each unlabelled free cell in index order (4 neighbours: a diagonal step needs both of them free anyway).
## About 8 ms on a 260 x 160 m arena (measured); runs once at the start and after each set_blocked (a gate breaking).
func _rebuild() -> void:
	_dirty = false
	var n := _w * _h
	var queue := PackedInt32Array()
	queue.resize(n) # OPT-09: a cell enters the clearance search once at most, so n is room enough: no append growth
	var tail := 0
	_clear.fill(_w + _h)
	_mixed.fill(0)
	for i in n:
		if _count[i] > 0:
			_clear[i] = 0
			_mixed[int(i / _w * CELL / PATH_CELL) * _pw + int(i % _w * CELL / PATH_CELL)] = 1
			queue[tail] = i
			tail += 1
	var head := 0
	while head < tail:
		var i := queue[head]
		head += 1
		var x := i % _w
		var y := i / _w
		var d := _clear[i] + 1
		for yy in range(maxi(y - 1, 0), mini(y + 2, _h)):
			for xx in range(maxi(x - 1, 0), mini(x + 2, _w)):
				var j := yy * _w + xx
				if _clear[j] > d:
					_clear[j] = d
					queue[tail] = j
					tail += 1
	_region.fill(-1)
	var r := 0
	for start in n:
		if _count[start] > 0 or _region[start] != -1:
			continue
		_region[start] = r
		queue.clear()
		queue.append(start)
		head = 0
		while head < queue.size():
			var i := queue[head]
			head += 1
			var x := i % _w
			if x > 0 and _clear[i - 1] > 0 and _region[i - 1] == -1:
				_region[i - 1] = r
				queue.append(i - 1)
			if x < _w - 1 and _clear[i + 1] > 0 and _region[i + 1] == -1:
				_region[i + 1] = r
				queue.append(i + 1)
			if i >= _w and _clear[i - _w] > 0 and _region[i - _w] == -1:
				_region[i - _w] = r
				queue.append(i - _w)
			if i + _w < n and _clear[i + _w] > 0 and _region[i + _w] == -1:
				_region[i + _w] = r
				queue.append(i + _w)
		r += 1


## The farthest of the path's point nearest `from` and the LOOK_AHEAD after it that `from` can see; INF if none.
func _visible(path: PackedVector2Array, from: Vector2) -> Vector2:
	if path.is_empty():
		return Vector2.INF
	var i := _nearest_index(path, from)
	for j in range(mini(i + LOOK_AHEAD, path.size() - 1), i - 1, -1):
		if line_clear(from, path[j]):
			return path[j]
	return Vector2.INF


func _nearest_index(path: PackedVector2Array, p: Vector2) -> int:
	var best := 0
	var bd := INF
	for i in path.size():
		var d := p.distance_squared_to(path[i])
		if d < bd:
			bd = d
			best = i
	return best


## Shared paths are keyed by the PATH_CELL cells of both ends; a unit's own path by its CELL cell instead. A goal in
## blocked ground (`wet`) has keys of its own: its path stops short on this side, and one cached for it must never
## serve a free goal in the same PATH_CELL cell (phase E: a slot walking off a river left a man on the bank for good).
## BUG-35: a goal in a PATH_CELL cell that holds blocked ground is keyed by its own CELL cell `b`, since two goals there
## may lie either side of a thin wall and must not share a path.
func _key(from_cell: int, to: Vector2i, own: bool, wet: bool, b: Vector2i) -> int:
	var fine := _mixed[to.y * _pw + to.x] == 1
	var code := b.y * _w + b.x if fine else to.y * _pw + to.x
	return ((from_cell * _w * _h + code) << 3) | (4 if fine else 0) | (2 if wet else 0) | (1 if own else 0)


func _index(p: Vector2) -> int:
	var x := clampi(floori((p.x - _origin.x) / CELL), 0, _w - 1)
	return clampi(floori((p.y - _origin.y) / CELL), 0, _h - 1) * _w + x


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - _origin) / CELL).floor()).clamp(Vector2i.ZERO, Vector2i(_w - 1, _h - 1))


func _path_cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - _origin) / PATH_CELL).floor()).clamp(
		Vector2i.ZERO,
		Vector2i(_pw - 1, _ph - 1),
	)
