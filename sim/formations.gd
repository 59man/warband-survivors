class_name Formations
extends RefCounted
## Slots for a side's bands (phase E: a band is a regiment). A man of a holding or following band who stands in ranks
## (in_ranks) has a rank and a file: index i of its band's `ranks`, rank i / width, file i % width; his slot is that place
## behind the band's moving anchor, turned with its facing (rank_slots, from BattleSim._march every step the band moves).
## FOLLOW: the following bands' goals are laid out round the hero (lay_bands). HOLD: the order lays out the goals. CHARGE:
## BattleSim._aim sets the goal at its target band (in ranks when BattleSim.charges_in_ranks, else loose). Every loose man
## (a wall-top, a ladder, the stairs, the town below, a rout): no rank. A ladder column is a file out
## from its ladder's foot. assign runs once per think cycle, not per unit.


## Units per rank for a block of `n`: about sqrt(n x aspect) wide, never narrower than a phase 0 rank (12).
static func rank_width(n: int) -> int:
	return clampi(
		ceili(sqrt(n * GameData.FORMATION_ASPECT)),
		GameData.FORMATION_RANK,
		GameData.FORMATION_RANK_MAX,
	)


## True when `u` of band `band` stands in ranks: its band holds or follows (or charges in ranks:
## BattleSim.charges_in_ranks), and not inside a town (the town behind its
## gate, the gateway, a breach: BattleSim.in_town), nor holds there; `u` is living, not routed, on the ground and on no
## siege errand (not on a wall or a ladder, on the stairs or on the way up them, come down into the town, or waiting in a
## ladder column). The rest of the band stands loose, as before phase E.
static func in_ranks(sim: BattleSim, u: SimUnit, band: Dictionary) -> bool:
	return (
		(band.order != BattleSim.Order.CHARGE or sim.charges_in_ranks(band)) and not u.dead and not u.routed and sim._wall[u.id] == 0 and u.stair <= 0.0
		and u.up_to == Vector2.INF and not u.went_down and u.column < 0 and not sim.in_town(u.pos)
		and not sim.in_town(band.goal)
	)


static func assign(sim: BattleSim, side: SimSide) -> void:
	var hero := side.hero
	if hero == null or hero.dead: # nobody to follow: each following band holds where it stands
		for b: int in side.bands.keys():
			if side.bands[b].order == BattleSim.Order.FOLLOW:
				sim.halt_units(side.index, _members(sim, side.index, b))
	var by := { } # band id to its living men, in id order
	var columns := { } # ladder to the men waiting in its column
	for bid: int in side.bands: # OPT-07: the band's own men list, not every unit of the battle
		for u: SimUnit in side.bands[bid].men:
			if u.dead:
				continue
			if not by.has(bid):
				by[bid] = []
			by[bid].append(u)
			if u.column >= 0 and not u.routed and sim._wall[u.id] == 0:
				if not columns.has(u.column):
					columns[u.column] = []
				columns[u.column].append(u)
	var follow: Array[int] = []
	var men := { }
	for b: int in side.bands:
		if by.has(b) and side.bands[b].order == BattleSim.Order.FOLLOW:
			follow.append(b)
			men[b] = 0
			for u: SimUnit in by[b]:
				men[b] += 1 if in_ranks(sim, u, side.bands[b]) else 0
	if not follow.is_empty() and hero != null and not hero.dead: # (a band all up on the wall-top stays following)
		var t := sim.nearest_enemy(side.index, hero.pos)
		if t != null:
			var f := side.facing.lerp(hero.pos.direction_to(t.pos), GameData.FORMATION_TURN)
			if f != Vector2.ZERO:
				side.facing = f.normalized()
		lay_bands(sim, side, follow, men, hero.pos, side.facing, 0, true)
	for b: int in side.bands:
		if by.has(b):
			sync(sim, side, b, by[b])
			if side.bands[b].dirty and not side.bands[b].ranks.is_empty(): # fresh slots at once (orders, deaths, shapes)
				rank_slots(sim, side, b)
	for k: int in columns: # a file straight out from the foot, the first at it, in the order the men stand from the foot
		# (a newcomer joins at the back, nobody walks back past another)
		var list: Array = columns[k]
		var foot := sim._foot(k)
		var out := sim.out_at(foot)
		list.sort_custom(
			func(a: SimUnit, b: SimUnit) -> bool:
				var da := a.pos.distance_squared_to(foot)
				var db := b.pos.distance_squared_to(foot)
				return da < db or (da == db and a.id < b.id),
		)
		for i in list.size():
			var back := i
			var aside := 0.0
			if i >= GameData.AI_LADDER_COLUMN: # a whole regiment sent up one ladder (BattleSim.climb): rows behind the file
				var j := i - GameData.AI_LADDER_COLUMN
				@warning_ignore("integer_division")
				back = GameData.AI_LADDER_COLUMN + j / GameData.LADDER_WAIT_ROW
				aside = j % GameData.LADDER_WAIT_ROW - (GameData.LADDER_WAIT_ROW - 1) / 2.0
			list[i].slot = foot + (out * back + out.orthogonal() * aside) * GameData.LADDER_QUEUE_GAP


## Band `b` (living men `list`, in id order) brings its ranks up to date: under a loose CHARGE (not
## BattleSim.charges_in_ranks) nobody stands in them; else the men
## who left them (in_ranks) are dropped, the man behind stepping up (_drop), and the men who came back join at the end.
## A band that forms afresh lines its men up by where they stand, front rank first, its anchor where its front is. Men
## of a holding or following band who stand loose on the ground (in a town) stand as a block at its goal, as before
## phase E. Its pace is its slowest ranked man's speed.
static func sync(sim: BattleSim, side: SimSide, b: int, list: Array) -> void:
	var band: Dictionary = side.bands[b]
	var r: Array[int] = band.ranks
	if band.order == BattleSim.Order.CHARGE and not sim.charges_in_ranks(band):
		for id in r:
			_loose(sim.units[id])
		r.clear()
		return
	var i := 0
	while i < r.size():
		if in_ranks(sim, sim.units[r[i]], band):
			i += 1
		else:
			_drop(sim, band, i)
	var fresh := r.is_empty()
	var new: Array[SimUnit] = []
	var loose := []
	for u: SimUnit in list:
		if u.rank < 0 and in_ranks(sim, u, band):
			new.append(u)
		elif u.rank < 0 and not u.routed and sim._wall[u.id] == 0 and u.stair <= 0.0 and u.up_to == Vector2.INF and u.column < 0:
			loose.append(u) # loose on the ground (in a town): a block at the goal, as before phase E
	if fresh and not new.is_empty(): # a crowd has no facing: it forms up facing its goal's way at once
		if band.goal_facing != Vector2.ZERO:
			band.facing = band.goal_facing
		_line_up(band, new)
	for u in new:
		r.append(u.id)
		_set_index(u, r.size() - 1, band.width)
		band.dirty = true
	var pace := INF
	for id in r:
		pace = minf(pace, sim._speed[id])
	band.pace = pace if pace < INF else 0.0
	band.via = via(sim, side.index, band)
	if not loose.is_empty():
		_block(loose, band.goal, band.goal_facing, band.width)
		_keep_inside(sim, loose, band.goal)


## Band `b` forms afresh from its men of `list` who stand in ranks, in id order (deployment: they are put on their slots).
static func form(sim: BattleSim, side: SimSide, b: int, list: Array) -> void:
	var band: Dictionary = side.bands[b]
	var r: Array[int] = band.ranks
	for id in r:
		_loose(sim.units[id])
	r.clear()
	for u: SimUnit in list:
		if in_ranks(sim, u, band):
			r.append(u.id)
			_set_index(u, r.size() - 1, band.width)
	band.dirty = true
	sync(sim, side, b, list)


## Where `band`'s anchor heads for next on its way to its goal round blocked ground (a river, a wall): the nav grid's
## waypoint; Vector2.INF without blocked ground, at the goal, or with no way there (it then walks straight).
static func via(sim: BattleSim, side: int, band: Dictionary) -> Vector2:
	var g := sim.nav_for(side)
	if g == null or band.anchor == band.goal:
		return Vector2.INF
	return g.waypoint(band.anchor, band.goal)


## `new` (a band forming afresh) sorted front rank first by where its men stand, each rank by its place across; the
## band's anchor goes to the middle of that front, so nobody crosses the block to his place.
static func _line_up(band: Dictionary, new: Array[SimUnit]) -> void:
	var f: Vector2 = band.facing
	var across := f.orthogonal()
	new.sort_custom(
		func(a: SimUnit, c: SimUnit) -> bool:
			var da := a.pos.dot(f)
			var dc := c.pos.dot(f)
			return da > dc or (da == dc and a.id < c.id),
	)
	var w: int = band.width
	var centre := Vector2.ZERO
	for k in range(0, new.size(), w):
		var row := new.slice(k, mini(k + w, new.size()))
		row.sort_custom(
			func(a: SimUnit, c: SimUnit) -> bool:
				var da := a.pos.dot(across)
				var dc := c.pos.dot(across)
				return da < dc or (da == dc and a.id < c.id),
		)
		for j in row.size():
			new[k + j] = row[j]
	for u in new:
		centre += u.pos / new.size()
	var depth := ceili(new.size() / float(w))
	band.anchor = centre + f * (depth - 1) * 0.5 * _spacing(band).row


## The man at index `i` of `band`'s ranks leaves them: the men behind him in his file each step up a rank, and the last
## man of the band fills the hole left at the back of that file, so a regiment loses depth before width.
static func _drop(sim: BattleSim, band: Dictionary, i: int) -> void:
	var r: Array[int] = band.ranks
	var w: int = band.width
	var n := r.size()
	_loose(sim.units[r[i]])
	var j := i
	while j + w < n:
		r[j] = r[j + w]
		_set_index(sim.units[r[j]], j, w)
		j += w
	if j != n - 1:
		r[j] = r[n - 1]
		_set_index(sim.units[r[j]], j, w)
	r.resize(n - 1)
	band.dirty = true


## Band `b` of `side` closes its ranks over its dead and routed men (Ruling 3; BattleSim._die calls it). O(men) and
## nothing else changes; the next march step moves the slots.
static func step_up(sim: BattleSim, side: int, b: int) -> void:
	if b < 0:
		return
	var band: Dictionary = sim.sides[side].bands[b]
	var r: Array[int] = band.ranks
	var i := 0
	while i < r.size():
		var u := sim.units[r[i]]
		if u.dead or u.routed:
			_drop(sim, band, i)
		else:
			i += 1


## `band` stands `w` files wide (at least 1): every ranked man's rank and file follow his index.
static func set_width(sim: BattleSim, band: Dictionary, w: int) -> void:
	w = maxi(w, 1)
	if band.width == w:
		return
	band.width = w
	var r: Array[int] = band.ranks
	for i in r.size():
		_set_index(sim.units[r[i]], i, w)
	band.dirty = true


static func _set_index(u: SimUnit, i: int, w: int) -> void:
	@warning_ignore("integer_division")
	u.rank = i / w
	u.file = i % w


static func _loose(u: SimUnit) -> void:
	u.rank = -1
	u.file = -1
	u.rank_face = Vector2.ZERO


## The formation shape `band` stands in (its shape if its troop's class takes it, else the line): file and row spacing,
## and `figure` for a hollow square, ring or wedge.
static func _spacing(band: Dictionary) -> Dictionary:
	var sh: Dictionary = GameData.SHAPES[band.shape]
	var classes: Array = sh.get("classes", [])
	var cls: String = GameData.UNITS[band.key].cls
	return spacing_of(band.shape if classes.is_empty() or cls in classes else "line", band.key)


static var _roomy := { } # [shape, troop] to its spacing, for the troops with `room`


## SHAPES[shape] with the file and row that troop `key` needs (`room` of its block, else of its class: riders and steam carts
## stand wider and deeper).
static func spacing_of(shape: String, key: String) -> Dictionary:
	var sh: Dictionary = GameData.SHAPES[shape]
	var d: Dictionary = GameData.UNITS[key]
	var room: Vector2 = d.get("room", GameData.CLASSES.get(d.cls, { }).get("room", Vector2.ONE))
	if room == Vector2.ONE:
		return sh
	var k := [shape, key]
	if not _roomy.has(k):
		_roomy[k] = sh.merged({ file = sh.file * room.x, row = sh.row * room.y }, true)
	return _roomy[k]


## Slots of the ranked men of band `b`, from its anchor and facing (BattleSim._march, every step it moves or its ranks
## changed): each man's place in the grid of ranks and files, the last rank centred (a figure shape lays its men out round
## the anchor in rank order instead). Sets each man's rank_face, and the band's `slack`: true while a man not fighting is
## more than RANK_SLACK_MAX from his slot (the anchor waits for him), unless a slot is on blocked ground (crossing a river
## by a bridge, the men waiting at the bank would block the laggers: the anchor walks on). Per man O(1).
static func rank_slots(sim: BattleSim, side: SimSide, b: int) -> void:
	var band: Dictionary = side.bands[b]
	var r: Array[int] = band.ranks
	var n := r.size()
	var a: Vector2 = band.anchor
	var f: Vector2 = band.facing
	var sh := _spacing(band)
	var fig: String = sh.get("figure", "")
	var units := sim.units
	if fig != "":
		var list := []
		for id in r:
			list.append(units[id])
		if fig == "wedge":
			_wedge(list, a, f, sh)
		else:
			_hollow(list, a, f, sh, fig == "square")
	var inside := sim.inner.has_point(a) # a formation inside the walls keeps its slots inside them (see _keep_inside)
	var room := sim.inner.grow(-BattleSim.PLACE_EDGE)
	var lag := false
	var slack2 := GameData.RANK_SLACK_MAX * GameData.RANK_SLACK_MAX
	var g := sim.nav_for(side.index)
	var wet := false # a slot on blocked ground (a river crossing): the band walks on, its men stream after it
	if fig == "":
		if band.dirty or band.offs.size() != n:
			band.offs = offsets(n, band.width, sh)
		var offs: PackedVector2Array = band.offs
		var across := f.orthogonal()
		for i in n: # the hot loop of a marching band: one pass, no calls without blocked ground
			var u := units[r[i]]
			var o := offs[i]
			var p := (a + across * o.x + f * o.y).clamp(sim._lo[u.id], sim._hi[u.id]) # PLAY-11: a slot off the field is unreachable, the band would wait on it for good
			if inside:
				p = p.clamp(room.position, room.end)
			u.slot = p
			u.rank_face = f
			if not lag and u.target == null and not u.routed and u.pos.distance_squared_to(p) > slack2:
				lag = true
			if g != null and not wet:
				wet = g.is_blocked(p)
	else:
		for id in r:
			var u := units[id]
			u.slot = u.slot.clamp(sim._lo[id], sim._hi[id])
			if inside:
				u.slot = u.slot.clamp(room.position, room.end)
			u.rank_face = f
			if not lag and u.target == null and not u.routed and u.pos.distance_squared_to(u.slot) > slack2:
				lag = true
			if g != null and not wet:
				wet = g.is_blocked(u.slot)
	band.dirty = false
	band.slack = lag and not wet


## Local offsets of `n` men `w` files wide (x across, y along the facing: 0 for the first rank, negative behind it), `sh`
## spacing; each rank centred on the anchor's line, the last one too.
static func offsets(n: int, w: int, sh: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	if n == 0:
		return out
	@warning_ignore("integer_division")
	var last := (n - 1) / w
	var last_count := n - last * w
	for i in n:
		@warning_ignore("integer_division")
		var rank := i / w
		var count := w if rank < last else last_count
		out[i] = Vector2((i % w - (count - 1) * 0.5) * sh.file, -rank * sh.row)
	return out


## The goals of the bands `bs` of `side` (`men`: band id to its men in ranks) for one order at `c` facing `f`: each class's
## bands side by side, BAND_GAP apart, in a row centred on `c` plus the class's offset along `f`, in id order; flank classes'
## bands outside the widest row, by turns right and left. The offsets apply when the bands are of more than one class or
## `offsets` (the follow formation round the hero); one class alone stands centred on `c`. `width` > 0: the files of each
## class's row (its gaps taken off), shared by men; 0: each keeps its own. Sets each band's goal, goal_facing, point (`c`) and width.
static func lay_bands(
	sim: BattleSim,
	side: SimSide,
	bs: Array[int],
	men: Dictionary,
	c: Vector2,
	f: Vector2,
	width := 0,
	offsets_on := false,
) -> void:
	var rows := { }
	var total := { } # class to its men
	for g: String in GameData.GROUPS:
		rows[g] = []
		total[g] = 0
	for b in bs:
		var g: String = GameData.UNITS[side.bands[b].key].cls
		rows[g].append(b)
		total[g] += men[b]
	var classes := 0
	for g: String in GameData.GROUPS:
		classes += 0 if rows[g].is_empty() else 1
	var multi := offsets_on or classes > 1
	var front := { } # band id to the width its first rank takes
	for g: String in GameData.GROUPS:
		var row: Array = rows[g]
		# `width` files for each class's row (as one block of it stood before phase E), less the gaps between its bands,
		# shared by men
		var files := maxi(width - roundi((row.size() - 1) * GameData.BAND_GAP / GameData.FORMATION_FILE), row.size())
		for b: int in row:
			var band: Dictionary = side.bands[b]
			if width > 0:
				set_width(sim, band, roundi(files * men[b] / float(maxi(total[g], 1))) if row.size() > 1 else width)
			front[b] = mini(maxi(men[b], 1), band.width) * _spacing(band).file
	var half_w := 0.0
	for g: String in GameData.GROUPS:
		if not multi or not GameData.CLASSES[g].get("flank", false):
			half_w = maxf(half_w, _row_width(rows[g], front) * 0.5)
	half_w += GameData.FLANK_MARGIN
	var across := f.orthogonal()
	var m := Vector2(GameData.HOLD_MARGIN, GameData.HOLD_MARGIN)
	var lo := sim.arena.position + m
	var hi := sim.arena.end - m
	if sim.inner.has_point(c): # an order inside the walls: a band beside it does not stand beyond them
		lo = sim.inner.position + m
		hi = sim.inner.end - m
	for g: String in GameData.GROUPS:
		var row: Array = rows[g]
		if row.is_empty():
			continue
		var gc: Vector2 = c + f * GameData.CLASSES[g].offset if multi else c
		var goals: Array[Vector2] = []
		if multi and GameData.CLASSES[g].get("flank", false):
			var cur := [half_w, half_w]
			for i in row.size():
				var lr := i % 2
				goals.append(gc + across * (cur[lr] + front[row[i]] * 0.5) * (1.0 if lr == 0 else -1.0))
				cur[lr] += front[row[i]] + GameData.BAND_GAP
		else:
			var x := -_row_width(row, front) * 0.5
			for b: int in row:
				goals.append(gc + across * (x + front[b] * 0.5))
				x += front[b] + GameData.BAND_GAP
		for i in row.size():
			var band: Dictionary = side.bands[row[i]]
			band.goal = goals[i].clamp(lo, hi) if bs.size() > 1 else goals[i]
			band.goal_facing = f
			band.point = c


static func _row_width(row: Array, front: Dictionary) -> float:
	var w := 0.0
	for b: int in row:
		w += front[b]
	return w + GameData.BAND_GAP * maxi(row.size() - 1, 0)


## `list` on the edge of a hollow square (`square`) or ring centred on `c`, turned along `f`: R = max(1, round(sqrt(n)
## x HOLLOW_DEPTH)) nested ranks `row` apart, each with units in proportion to its length, `file` apart along it, the
## first one in the middle of the front; each unit's slot_face points out. Returns the outer half size.
static func _hollow(list: Array, c: Vector2, f: Vector2, sh: Dictionary, square: bool) -> float:
	var n := list.size()
	var file: float = sh.file
	var row: float = sh.row
	var ranks := maxi(1, roundi(sqrt(n) * GameData.HOLLOW_DEPTH))
	var k := 8.0 if square else TAU # perimeter per unit of half size (half side or radius)
	# outer half size so that the ranks' perimeters hold n units `file` apart; never under half a file
	var h0 := maxf((n * file / k + row * ranks * (ranks - 1) / 2.0) / ranks, file * 0.5)
	var total := 0.0
	for j in ranks:
		total += h0 - j * row
	var across := f.orthogonal()
	var done := 0 # units placed in the outer ranks
	var sum := 0.0
	for j in ranks:
		var h := h0 - j * row
		sum += h
		var count := roundi(n * sum / total) - done
		for i in count:
			var t := float(i) / count # 0..1 round the rank, from the front middle
			var p: Vector2 # local: x forward, y across
			var out: Vector2
			if square:
				var a := t * 8.0 * h # metres along the edge: front half, left side, back, right side, front half
				if a < h:
					p = Vector2(h, a)
					out = Vector2.RIGHT
				elif a < 3.0 * h:
					p = Vector2(h - (a - h), h)
					out = Vector2.DOWN
				elif a < 5.0 * h:
					p = Vector2(-h, h - (a - 3.0 * h))
					out = Vector2.LEFT
				elif a < 7.0 * h:
					p = Vector2(-h + (a - 5.0 * h), -h)
					out = Vector2.UP
				else:
					p = Vector2(h, -h + (a - 7.0 * h))
					out = Vector2.RIGHT
			else:
				out = Vector2.from_angle(t * TAU)
				p = out * h
			var u: SimUnit = list[done + i]
			u.slot = c + f * p.x + across * p.y
			u.slot_face = f * out.x + across * out.y
		done += count
	return h0


## `list` as a wedge turned along `f`: one unit at `c` (the point), each rank behind it one wider (`file` apart, `row`
## behind), the last rank centred. Returns how far it reaches behind `c`.
static func _wedge(list: Array, c: Vector2, f: Vector2, sh: Dictionary) -> float:
	var across := f.orthogonal()
	var i := 0
	var rank := 0
	while i < list.size():
		var count := mini(rank + 1, list.size() - i)
		for j in count:
			list[i + j].slot = c + across * (j - (count - 1) / 2.0) * sh.file - f * rank * sh.row
		i += count
		rank += 1
	return (rank - 1) * sh.row


## A formation centred inside the walls keeps its slots inside them: a slot beyond a wall would send its unit out
## through a gate its side may pass (and round the outside) instead of to the wall's inner face.
static func _keep_inside(sim: BattleSim, list: Array, c: Vector2) -> void:
	if not sim.inner.has_point(c):
		return
	var room := sim.inner.grow(-BattleSim.PLACE_EDGE)
	for u: SimUnit in list:
		u.slot = u.slot.clamp(room.position, room.end)


## Living units of `side` in band `b`, in id order.
static func _members(sim: BattleSim, side: int, b: int) -> Array[int]:
	var out: Array[int] = []
	for u: SimUnit in sim.sides[side].bands[b].men:
		if not u.dead:
			out.append(u.id)
	return out


## One block centred on `c` (its first rank's middle), turned along `f`, `w` units per rank (0 = rank_width(n)).
static func _block(list: Array, c: Vector2, f: Vector2, w := 0) -> void:
	var across := f.orthogonal()
	var rw := w if w > 0 else rank_width(list.size())
	var sh := _shape(list)
	for i in list.size():
		var rank := floori(i / float(rw))
		var count := mini(rw, list.size() - rank * rw)
		list[i].slot = c + across * ((i % rw) - (count - 1) / 2.0) * sh.file - f * rank * sh.row


## The shape the units of one class block stand in (all of them share their band's): its file and row spacing.
static func _shape(list: Array) -> Dictionary:
	return spacing_of(list[0].shape, list[0].key) if not list.is_empty() else GameData.SHAPES.line
