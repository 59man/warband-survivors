class_name BattleSim
extends RefCounted
## The battle rules: fixed-step loop, spawning, targeting, movement, hits, events. No drawing.
## Deterministic: randomness only from `rng` (seeded from the setup), fixed STEP, units processed in spawn order.
## A unit's id is its index in `units`; dead units stay in the array.

const STEP := 1.0 / 30.0
enum Order { FOLLOW, HOLD, CHARGE }

const THINK_EVERY := 6  # steps between re-thinks (0.2 s), staggered by unit id
const CELL := 2.4  # crowd grid cell, >= 2 x biggest unit radius
const TARGET_CELL := 8.0  # coarse per-side grid for the nearest-enemy search
const PUSH := 3.0  # metres per second per overlapping same-side neighbour
const STOP_AT := 0.9  # a unit stops at reach x this from its target
const CAV_PREFERS_RANGED := 0.2  # cavalry scales squared distance to ranged units by this
const SPAWN_GROUP := 8
const WAVE_TIME := 25.0  # a wave's groups arrive spread over this many seconds
const WAVE_DIST := 42.5
const WAVE_SPREAD := 0.35  # radians, standard deviation of a group's direction
const WAVE_JITTER := 3.5  # metres, each unit's offset from its group's point
const RANK := 12  # units per rank when a side is placed
const SPACING := 1.5
const PLACE_JITTER := 0.2

var units: Array[SimUnit] = []
var sides: Array[SimSide] = []
var arena: Rect2
var terrain: Array[Dictionary] = []
var time := 0.0
var rng := RandomNumberGenerator.new()
## Filled during a step, emptied at the start of the next. Spawn events from _init and from spawn() calls
## between steps are cleared by the next step() unseen, so a view builds its first picture from `units`.
var events: Array[Dictionary] = []

var _step_index := 0
var _push := PackedVector2Array()  # per unit id, crowd push from the last think
var _cells: Array = []  # per side, Dictionary Vector2i coarse cell to Array of living units, in units order
var _best: SimUnit  # nearest-enemy search state, see _nearest
var _best_d := INF
var _grid := {}  # Vector2i cell to Array of living units, in units order
var _waves: Array[Dictionary] = []  # {side, angle, next_t, gap, keys: Array (pop_back order)}


func _init(setup: BattleSetup) -> void:
	rng.seed = setup.seed
	arena = setup.arena
	terrain = setup.terrain
	for i in setup.sides.size():
		var d: Dictionary = setup.sides[i]
		var s := SimSide.new()
		s.index = i
		s.faction = d.get("faction", "")
		s.controller = d.get("controller", "ai")
		sides.append(s)
		var at: Vector2 = d.get("at", arena.get_center())
		if d.get("hero", "") != "":
			s.hero = spawn(d.hero, i, at)  # hero first: alive(i)[0] is the hero
		_place(i, d.get("units", {}), at)
	for w: Dictionary in setup.waves:
		var keys := _expand(w.units)
		for i in range(keys.size() - 1, 0, -1):  # Fisher-Yates on our own rng
			var j := rng.randi_range(0, i)
			var tmp: String = keys[i]
			keys[i] = keys[j]
			keys[j] = tmp
		if not keys.is_empty():
			_waves.append({side = w.side, angle = w.from_angle, next_t = w.at_time, keys = keys,
				gap = WAVE_TIME / ceilf(keys.size() / float(SPAWN_GROUP))})


## Units targeting each other form RefCounted cycles; break them when the sim goes away.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for u in units:
			u.target = null


func step() -> void:
	events.clear()
	_spawn_waves()
	_cells.clear()
	for i in sides.size():
		_cells.append({})
	_grid.clear()
	for u in units:
		if u.dead:
			continue
		var side_cells: Dictionary = _cells[u.side]
		var tk := _cell(u.pos, TARGET_CELL)
		if side_cells.has(tk):
			side_cells[tk].append(u)
		else:
			side_cells[tk] = [u]
		var k := _cell(u.pos, CELL)
		if _grid.has(k):
			_grid[k].append(u)
		else:
			_grid[k] = [u]
	for u in units:
		if not u.dead:
			_update(u)
	time += STEP
	_step_index += 1


func spawn(key: String, side: int, pos: Vector2) -> SimUnit:
	var r: float = GameData.UNITS[key].radius
	var u := SimUnit.from_data(key, side, pos.clamp(arena.position + Vector2(r, r), arena.end - Vector2(r, r)), units.size())
	u.terrain = terrain_at(u.pos)
	u.mods = GameData.TERRAIN.get(u.terrain, {})
	units.append(u)
	_push.append(Vector2.ZERO)
	events.append({kind = "spawn", id = u.id})
	return u


func terrain_at(p: Vector2) -> String:
	for f in terrain:
		if p.distance_squared_to(f.pos) < f.r * f.r:
			return f.kind
	return ""


func alive(side: int) -> Array[SimUnit]:
	return units.filter(func(u: SimUnit) -> bool: return u.side == side and not u.dead)


func winner() -> int:
	for w in _waves:
		if not w.keys.is_empty():
			return -1
	var found := -1
	for u in units:
		if u.dead or u.side == found:
			continue
		if found != -1:
			return -1
		found = u.side
	return found


func result() -> BattleResult:
	var r := BattleResult.new()
	r.winner = winner()
	r.duration = time
	for i in sides.size():
		r.survivors.append({})
		r.losses.append({})
	for u in units:
		var d: Dictionary = r.losses[u.side] if u.dead else r.survivors[u.side]
		d[u.key] = d.get(u.key, 0) + 1
	return r


func state_hash() -> int:
	var h := 0
	for u in units:
		h = hash([h, u.id, u.pos, u.hp, u.dead])
	return h


# ---------- one unit, one step ----------

func _update(u: SimUnit) -> void:
	u.cooldown -= STEP
	u.buff_time -= STEP
	var think := (_step_index + u.id) % THINK_EVERY == 0
	if u.target != null and u.target.dead:
		u.target = null
		think = true
	if think:
		_think(u)

	var speed: float = u.speed * u.mods.get("speed", 1.0) * (u.mods.get("cav_speed", 1.0) if u.cls == "cav" else 1.0)
	var vel := Vector2.ZERO
	var t := u.target
	if t != null:
		var rch: float = u.reach * (u.mods.get("range", 1.0) if u.ranged else 1.0)
		var dist := u.pos.distance_to(t.pos)
		if dist > rch * STOP_AT:
			vel = u.pos.direction_to(t.pos) * speed
		if u.cooldown <= 0.0 and dist <= rch + t.radius:
			_hit(u, t)
	if vel != Vector2.ZERO:
		u.facing = vel.normalized()
	elif t != null and t.pos != u.pos:
		u.facing = u.pos.direction_to(t.pos)
	u.run = u.run + speed * STEP if vel != Vector2.ZERO else 0.0
	var r := u.radius
	u.pos = (u.pos + (vel + _push[u.id] * PUSH) * STEP).clamp(arena.position + Vector2(r, r), arena.end - Vector2(r, r))


func _hit(u: SimUnit, t: SimUnit) -> void:
	var charged := Combat.charge_applies(u, t)
	var dmg := Combat.damage(u, t)
	u.cooldown = u.attack_time * (0.5 if u.buff_time > 0.0 else 1.0)
	u.run = 0.0
	events.append({kind = "hit", attacker = u.id, target = t.id, ranged = u.ranged, charged = charged})
	t.hp -= dmg
	if t.hp <= 0.0:
		t.dead = true
		events.append({kind = "death", id = t.id})


## Terrain under the unit, nearest enemy as target, push away from overlapping same-side units.
func _think(u: SimUnit) -> void:
	u.terrain = terrain_at(u.pos)
	u.mods = GameData.TERRAIN.get(u.terrain, {})
	u.target = _nearest(u)
	var push := Vector2.ZERO
	var c := _cell(u.pos, CELL)
	for x in range(c.x - 1, c.x + 2):
		for y in range(c.y - 1, c.y + 2):
			var cell = _grid.get(Vector2i(x, y))
			if cell == null:
				continue
			for o: SimUnit in cell:
				if o == u or o.side != u.side or o.dead:
					continue
				var d := u.pos - o.pos
				var m := u.radius + o.radius
				if d.length_squared() < m * m:
					push += d.normalized() if d != Vector2.ZERO else Vector2.RIGHT.rotated(rng.randf() * TAU)
	_push[u.id] = push


## Nearest living enemy; cavalry counts ranged units as closer. Scans the enemy cell nearest to `u` first, then
## only cells whose closest edge could still beat the best found. Cell distances are inlined: calls are slow in GDScript.
func _nearest(u: SimUnit) -> SimUnit:
	var p := (u.pos - arena.position) / TARGET_CELL - Vector2(0.5, 0.5)  # in cells, relative to cell centres
	var f := CAV_PREFERS_RANGED if u.cls == "cav" else 1.0
	var dists := PackedFloat32Array()
	var lists := []
	var first := -1
	var fd := INF
	for s in _cells.size():
		if s == u.side:
			continue
		var cells: Dictionary = _cells[s]
		for k: Vector2i in cells:
			var dx := maxf(absf(k.x - p.x) - 0.5, 0.0)
			var dy := maxf(absf(k.y - p.y) - 0.5, 0.0)
			var d := (dx * dx + dy * dy) * (TARGET_CELL * TARGET_CELL)
			if d < fd:
				fd = d
				first = dists.size()
			dists.append(d * f)
			lists.append(cells[k])
	_best = null
	_best_d = INF
	if first == -1:
		return null
	_scan(u, lists[first])
	for i in dists.size():
		if dists[i] < _best_d and i != first:
			_scan(u, lists[i])
	return _best


func _scan(u: SimUnit, cell: Array) -> void:
	var cav := u.cls == "cav"
	for o: SimUnit in cell:
		if o.dead:
			continue
		var d := u.pos.distance_squared_to(o.pos)
		if cav and o.cls == "rng":
			d *= CAV_PREFERS_RANGED
		if d < _best_d:
			_best_d = d
			_best = o


## Grid cell of `p` for a grid of `size` metres anchored at the arena's corner.
func _cell(p: Vector2, size: float) -> Vector2i:
	return Vector2i(((p - arena.position) / size).floor())


# ---------- spawning ----------

func _spawn_waves() -> void:
	for w in _waves:
		if w.keys.is_empty() or time + STEP * 0.5 < w.next_t:
			continue
		w.next_t += w.gap
		var p := _centre_of_others(w.side) + Vector2.RIGHT.rotated(w.angle + rng.randfn(0.0, WAVE_SPREAD)) * WAVE_DIST
		for i in mini(SPAWN_GROUP, w.keys.size()):
			spawn(w.keys.pop_back(), w.side, p + Vector2(rng.randf_range(-WAVE_JITTER, WAVE_JITTER), rng.randf_range(-WAVE_JITTER, WAVE_JITTER)))


## Centre of the living units of every side except `side`; the arena centre if there are none.
func _centre_of_others(side: int) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for u in units:
		if not u.dead and u.side != side:
			sum += u.pos
			n += 1
	return sum / n if n > 0 else arena.get_center()


## A side's units in a block of ranks centred on `at`, keys in sorted order.
func _place(side: int, counts: Dictionary, at: Vector2) -> void:
	var list := _expand(counts)
	var ranks := ceili(list.size() / float(RANK))
	for i in list.size():
		var row := floori(i / float(RANK))
		var in_row := mini(RANK, list.size() - row * RANK)
		var off := Vector2((row - (ranks - 1) * 0.5) * SPACING, (i % RANK - (in_row - 1) * 0.5) * SPACING)
		var jitter := Vector2(rng.randf_range(-PLACE_JITTER, PLACE_JITTER), rng.randf_range(-PLACE_JITTER, PLACE_JITTER))
		spawn(list[i], side, at + off + jitter)


func _expand(counts: Dictionary) -> Array:
	var keys := counts.keys()
	keys.sort()
	var out := []
	for k: String in keys:
		for n in counts[k]:
			out.append(k)
	return out
