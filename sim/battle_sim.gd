class_name BattleSim
extends RefCounted
## The battle rules: fixed-step loop, spawning, targeting, movement, hits, events. No drawing.
## Deterministic: randomness only from `rng` (seeded from the setup), fixed STEP, units processed in spawn order.
## A unit's id is its index in `units`; dead units stay in the array.

const STEP := 1.0 / 30.0
enum Order {
	FOLLOW,
	HOLD,
	CHARGE,
}
enum Mode {
	FREE,
	FORMATION,
	HERO,
} # how a unit moves: after its nearest enemy, to its slot, by its side's hero_move

const THINK_EVERY := 6 # steps between re-thinks (0.2 s), staggered by unit id
const CELL := 2.4 # crowd grid cell, >= 2 x biggest unit radius
const TARGET_CELL := 8.0 # coarse per-side grid for the nearest-enemy search
const PUSH := 3.0 # metres per second per overlapping same-side neighbour
const STOP_AT := 0.9 # a unit stops at reach x this from its target
const CAV_PREFERS_RANGED := 0.2 # cavalry scales squared distance to ranged units by this
const SPAWN_GROUP := 8
const WAVE_TIME := 25.0 # a wave's groups arrive spread over this many seconds
const WAVE_DIST := 42.5
const WAVE_SPREAD := 0.35 # radians, standard deviation of a group's direction
const WAVE_JITTER := 3.5 # metres, each unit's offset from its group's point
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

## Dev aid: with `profile` on, step() adds the microseconds each phase took into `prof_us` (think is part of the
## unit update loop, move is the rest of it).
var profile := false
var prof_us := { grid = 0, orders = 0, think = 0, move = 0 }

var _step_index := 0
var _ai_steps := roundi(GameData.AI_THINK_EVERY / STEP)
var _orders_dirty := false # an order changed: slots are recomputed and every unit re-thinks in the next step
var _rethink := false
var _ai_due := { } # side index to true: a unit spawned for a computer side, which decides again this step
var _push := PackedVector2Array() # per unit id, crowd push from the last think
var _cells: Array = [] # per side, Dictionary Vector2i coarse cell to Array of living units, in units order
var _best: SimUnit # nearest-enemy search state, see _nearest
var _best_d := INF
var _grid := { } # Vector2i cell to Array of living units, in units order
var _waves: Array[Dictionary] = [] # {side, angle, next_t, gap, keys: Array (pop_back order)}


func _init(setup: BattleSetup) -> void:
	rng.seed = setup.seed
	var ats: Array[Vector2] = []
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
		for g: String in GameData.GROUPS:
			s.orders[g] = Order.FOLLOW
			s.anchors[g] = at
			s.facings[g] = Vector2.RIGHT
		if d.get("hero", "") != "":
			s.hero = spawn(d.hero, i, at) # hero first: alive(i)[0] is the hero
		_place(i, d.get("units", { }), at)
		ats.append(at)
	for w: Dictionary in setup.waves:
		var keys := _expand(w.units)
		for i in range(keys.size() - 1, 0, -1): # Fisher-Yates on our own rng
			var j := rng.randi_range(0, i)
			var tmp: String = keys[i]
			keys[i] = keys[j]
			keys[j] = tmp
		if not keys.is_empty():
			_waves.append(
				{
					side = w.side,
					angle = w.from_angle,
					next_t = w.at_time,
					keys = keys,
					gap = WAVE_TIME / ceilf(keys.size() / float(SPAWN_GROUP)),
				}
			)
	for i in sides.size(): # each side starts facing its nearest enemy
		var t := nearest_enemy(i, ats[i])
		if t != null:
			sides[i].facing = ats[i].direction_to(t.pos)
			for g: String in GameData.GROUPS:
				sides[i].facings[g] = sides[i].facing


## Units targeting each other form RefCounted cycles; break them when the sim goes away.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for u in units:
			u.target = null


func step() -> void:
	events.clear()
	_spawn_waves()
	var t0 := Time.get_ticks_usec() if profile else 0
	_cells.clear()
	for i in sides.size():
		_cells.append({ })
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
	var t1 := Time.get_ticks_usec() if profile else 0
	_orders_phase()
	var t2 := Time.get_ticks_usec() if profile else 0
	for u in units:
		if not u.dead:
			_update(u)
	if profile:
		var t3 := Time.get_ticks_usec()
		prof_us.grid += t1 - t0
		prof_us.orders += t2 - t1
		prof_us.move += t3 - t2
	_rethink = false
	time += STEP
	_step_index += 1


func spawn(key: String, side: int, pos: Vector2) -> SimUnit:
	var r: float = GameData.UNITS[key].radius
	var u := SimUnit.from_data(
		key,
		side,
		pos.clamp(arena.position + Vector2(r, r), arena.end - Vector2(r, r)),
		units.size(),
	)
	u.terrain = terrain_at(u.pos)
	u.mods = GameData.TERRAIN.get(u.terrain, { })
	units.append(u)
	_push.append(Vector2.ZERO)
	events.append({ kind = "spawn", id = u.id })
	if sides[side].controller == "ai":
		_ai_due[side] = true
	return u

# ---------- orders ----------


## Give `order` to a group ("inf", "rng", "cav" or "all"). `point` is where HOLD stands (moved inside the arena).
## A group with no living units is left alone. The hero belongs to no group.
func give_order(side: int, group: String, order: int, point := Vector2.ZERO) -> void:
	var s := sides[side]
	var counts := _group_counts(side)
	var gs: Array = []
	for g: String in _groups(group):
		if counts.get(g, 0) > 0 and (order == Order.HOLD or s.orders[g] != order):
			gs.append(g)
	if gs.is_empty():
		return
	if order == Order.HOLD:
		var m := Vector2(GameData.HOLD_MARGIN, GameData.HOLD_MARGIN)
		var p := point.clamp(arena.position + m, arena.end - m)
		var t := nearest_enemy(side, p)
		var f: Vector2 = p.direction_to(t.pos) if t != null else s.facing
		for g: String in gs:
			s.facings[g] = f
			var off: float = GameData.FORMATION[g].offset if group == "all" else 0.0
			s.anchors[g] = (p + f * off).clamp(arena.position + m, arena.end - m)
			if GameData.FORMATION[g].get("flank", false):
				s.cav_flank = group == "all"
	for g: String in gs:
		s.orders[g] = order
	_orders_dirty = true


## The group holds at the centre of its living units, facing as it did. No-op for an empty group.
func halt(side: int, group: String) -> void:
	var s := sides[side]
	for g: String in _groups(group):
		var sum := Vector2.ZERO
		var n := 0
		for u in units:
			if u.side == side and u.cls == g and not u.dead:
				sum += u.pos
				n += 1
		if n == 0:
			continue
		if s.orders[g] != Order.HOLD:
			s.facings[g] = s.facing
		s.anchors[g] = sum / n
		s.orders[g] = Order.HOLD
		if GameData.FORMATION[g].get("flank", false):
			s.cav_flank = false
		_orders_dirty = true


## `dir` (length 0 to 1) times the hero's speed; read for a "human" side only.
func set_hero_move(side: int, dir: Vector2) -> void:
	sides[side].hero_move = dir.limit_length(1.0)


## War cry: own units within WAR_CRY_RADIUS of the hero attack twice as fast for WAR_CRY_TIME.
## False if the side has no living hero or the cry is not ready.
func use_ability(side: int) -> bool:
	var s := sides[side]
	if s.hero == null or s.hero.dead or s.ability_wait > 0.0:
		return false
	s.ability_wait = GameData.WAR_CRY_WAIT
	var r2 := GameData.WAR_CRY_RADIUS * GameData.WAR_CRY_RADIUS
	for u in units:
		if u.side == side and not u.dead and u.pos.distance_squared_to(s.hero.pos) < r2:
			u.buff_time = GameData.WAR_CRY_TIME
	return true


func group_count(side: int, group: String) -> int:
	var n := 0
	var counts := _group_counts(side)
	for g: String in _groups(group):
		n += counts.get(g, 0)
	return n


## Nearest living unit not on `side`, plain distance. A linear scan: for orders, not for the per-unit search.
func nearest_enemy(side: int, p: Vector2) -> SimUnit:
	var best: SimUnit = null
	var bd := INF
	for u in units:
		if u.dead or u.side == side:
			continue
		var d := p.distance_squared_to(u.pos)
		if d < bd:
			bd = d
			best = u
	return best


func _groups(group: String) -> Array:
	if group == "all":
		return GameData.GROUPS
	return [group] if group in GameData.GROUPS else []


func _group_counts(side: int) -> Dictionary:
	var counts := { }
	for u in units:
		if u.side == side and not u.dead:
			counts[u.cls] = counts.get(u.cls, 0) + 1
	return counts


## Computer sides decide once per AI_THINK_EVERY; slots are refreshed every think cycle and when an order changed.
func _orders_phase() -> void:
	for s in sides:
		s.ability_wait = maxf(s.ability_wait - STEP, 0.0)
	var every := _step_index % _ai_steps == 0
	for s in sides:
		if s.controller == "ai" and (every or _ai_due.has(s.index)):
			SideAI.think(self, s.index) # a side with new units thinks at once, so they do not stand in FOLLOW
	_ai_due.clear()
	if _orders_dirty or _step_index % THINK_EVERY == 0:
		for s in sides:
			Formations.assign(self, s)
		_rethink = _orders_dirty # also set by a hero's death turning FOLLOW into HOLD inside assign
		_orders_dirty = false


func terrain_at(p: Vector2) -> String:
	for f in terrain:
		if p.distance_squared_to(f.pos) < f.r * f.r:
			return f.kind
	return ""


func alive(side: int) -> Array[SimUnit]:
	return units.filter(
		func(u: SimUnit) -> bool:
			return u.side == side and not u.dead,
	)


## Sides that still count: living units or wave units still to spawn.
func _sides_in_play() -> Dictionary:
	var in_play := { }
	for u in units:
		if not u.dead:
			in_play[u.side] = true
	for w in _waves:
		if not w.keys.is_empty():
			in_play[w.side] = true
	return in_play


## True when the battle cannot go on: at most one side has living units or waves still to spawn (none = a draw).
func over() -> bool:
	return _sides_in_play().size() <= 1


## The side left standing, -1 while the battle goes on and also when nobody is left (use over() to tell them apart).
func winner() -> int:
	var in_play := _sides_in_play()
	return in_play.keys()[0] if in_play.size() == 1 else -1


func result() -> BattleResult:
	var r := BattleResult.new()
	r.winner = winner()
	r.duration = time
	for i in sides.size():
		r.survivors.append({ })
		r.losses.append({ })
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
	var think := _rethink or (_step_index + u.id) % THINK_EVERY == 0
	if u.target != null and u.target.dead:
		u.target = null
		think = true
	if think:
		if profile:
			var t0 := Time.get_ticks_usec()
			_think(u)
			var dt := Time.get_ticks_usec() - t0
			prof_us.think += dt
			prof_us.move -= dt # step() adds the whole loop to move; think is taken out of it
		else:
			_think(u)

	var speed: float = u.speed * u.mods.get("speed", 1.0) * (u.mods.get("cav_speed", 1.0)
		if u.cls == "cav"
		else 1.0)
	var vel := Vector2.ZERO
	var t := u.target
	if u.mode == Mode.HERO:
		vel = sides[u.side].hero_move * speed
	elif u.mode == Mode.FORMATION and (t == null or u.ranged): # ranged units keep their slot and shoot from it
		var to_slot := u.slot - u.pos
		var d := to_slot.length()
		if d > GameData.SLOT_TOLERANCE:
			vel = to_slot / d * minf(speed, d / STEP) # never overshoots the slot
	if t != null:
		var rch: float = u.reach * (u.mods.get("range", 1.0) if u.ranged else 1.0)
		var dist := u.pos.distance_to(t.pos)
		if (
			dist > rch * STOP_AT
			and (u.mode == Mode.FREE or (u.mode == Mode.FORMATION and not u.ranged))
		):
			vel = u.pos.direction_to(t.pos) * speed
		if u.cooldown <= 0.0 and dist <= rch + t.radius:
			_hit(u, t)
	if vel != Vector2.ZERO:
		u.facing = vel.normalized()
	elif t != null and t.pos != u.pos:
		u.facing = u.pos.direction_to(t.pos)
	u.run = u.run + speed * STEP if vel != Vector2.ZERO else 0.0
	var r := u.radius
	u.pos = (u.pos + (vel + _push[u.id] * PUSH) * STEP).clamp(
		arena.position + Vector2(r, r),
		arena.end - Vector2(r, r),
	)


func _hit(u: SimUnit, t: SimUnit) -> void:
	var charged := Combat.charge_applies(u, t)
	var dmg := Combat.damage(u, t)
	u.cooldown = u.attack_time * (0.5 if u.buff_time > 0.0 else 1.0)
	u.run = 0.0
	events.append(
		{ kind = "hit", attacker = u.id, target = t.id, ranged = u.ranged, charged = charged }
	)
	t.hp -= dmg
	if t.hp <= 0.0:
		t.dead = true
		events.append({ kind = "death", id = t.id })


## Terrain under the unit, target, push away from overlapping same-side units.
## Target by mode: a human side's hero hits the nearest enemy in reach and never walks to it; a unit in formation
## (FOLLOW or HOLD) only fights enemies near its slot; everyone else takes the nearest enemy anywhere.
func _think(u: SimUnit) -> void:
	u.terrain = terrain_at(u.pos)
	u.mods = GameData.TERRAIN.get(u.terrain, { })
	var s := sides[u.side]
	var rch: float = u.reach * (u.mods.get("range", 1.0) if u.ranged else 1.0)
	if u == s.hero and s.controller == "human":
		u.mode = Mode.HERO
		var t := _nearest(u, u.pos)
		u.target = t if t != null and u.pos.distance_to(t.pos) <= rch + t.radius else null
	elif s.orders.get(u.cls, Order.CHARGE) != Order.CHARGE:
		u.mode = Mode.FORMATION
		var lim := maxf(rch, GameData.HOLD_ENGAGE)
		var t := _nearest(u, u.slot)
		u.target = t if t != null and u.slot.distance_squared_to(t.pos) <= lim * lim else null
	else:
		u.mode = Mode.FREE
		u.target = _nearest(u, u.pos)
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
					push += (
						d.normalized()
						if d != Vector2.ZERO
						else Vector2.RIGHT.rotated(rng.randf() * TAU)
					)
	_push[u.id] = push


## Nearest living enemy to `from`; cavalry counts ranged units as closer. Scans the enemy cell nearest to `from` first, then
## only cells whose closest edge could still beat the best found. Cell distances are inlined: calls are slow in GDScript.
func _nearest(u: SimUnit, from: Vector2) -> SimUnit:
	var p := (from - arena.position) / TARGET_CELL - Vector2(0.5, 0.5) # in cells, relative to cell centres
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
	_scan(u, from, lists[first])
	for i in dists.size():
		if dists[i] < _best_d and i != first:
			_scan(u, from, lists[i])
	return _best


func _scan(u: SimUnit, from: Vector2, cell: Array) -> void:
	var cav := u.cls == "cav"
	for o: SimUnit in cell:
		if o.dead:
			continue
		var d := from.distance_squared_to(o.pos)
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
		var p := _centre_of_others(w.side) + Vector2.RIGHT.rotated(
			w.angle + rng.randfn(0.0, WAVE_SPREAD)
		) * WAVE_DIST
		for i in mini(SPAWN_GROUP, w.keys.size()):
			spawn(
				w.keys.pop_back(),
				w.side,
				p
				+ Vector2(
					rng.randf_range(-WAVE_JITTER, WAVE_JITTER),
					rng.randf_range(-WAVE_JITTER, WAVE_JITTER),
				),
			)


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
	var rw := Formations.rank_width(list.size())
	var ranks := ceili(list.size() / float(rw))
	for i in list.size():
		var row := floori(i / float(rw))
		var in_row := mini(rw, list.size() - row * rw)
		var off := Vector2(
			(row - (ranks - 1) * 0.5) * SPACING,
			(i % rw - (in_row - 1) * 0.5) * SPACING,
		)
		var jitter := Vector2(
			rng.randf_range(-PLACE_JITTER, PLACE_JITTER),
			rng.randf_range(-PLACE_JITTER, PLACE_JITTER),
		)
		spawn(list[i], side, at + off + jitter)


func _expand(counts: Dictionary) -> Array:
	var keys := counts.keys()
	keys.sort()
	var out := []
	for k: String in keys:
		for n in counts[k]:
			out.append(k)
	return out
