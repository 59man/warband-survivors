class_name Formations
extends RefCounted
## Slot positions for a side's bands. FOLLOW: every following unit in one formation around the hero, by class,
## turned towards the hero's nearest enemy. HOLD: each band at its anchor, turned as ordered ("army": by class,
## "block": one block), its `width` units per rank (0 = rank_width), spaced by the band's shape (GameData.SHAPES). CHARGE: no slots. Call once per think cycle, not
## per unit.


## Units per rank for a block of `n`: about sqrt(n x aspect) wide, never narrower than a phase 0 rank (12).
static func rank_width(n: int) -> int:
	return clampi(
		ceili(sqrt(n * GameData.FORMATION_ASPECT)),
		GameData.FORMATION_RANK,
		GameData.FORMATION_RANK_MAX,
	)


static func assign(sim: BattleSim, side: SimSide) -> void:
	var hero := side.hero
	if hero == null or hero.dead: # nobody to follow: each following band holds where it stands
		for b: int in side.bands.keys():
			if side.bands[b].order == BattleSim.Order.FOLLOW:
				sim.halt_units(side.index, _members(sim, side.index, b))
	var follow := { } # class to its following units
	for g: String in GameData.GROUPS:
		follow[g] = []
	var holds := { } # holding band id to its units
	for u in sim.units:
		if u.side != side.index or u.dead or u.routed or u.band == -1: # a routed unit takes no slot
			continue
		if u.on_wall or u.up_to != Vector2.INF: # its place on the wall, or a stair door on the way there (BattleSim)
			continue
		var order: int = side.bands[u.band].order
		if order == BattleSim.Order.FOLLOW:
			follow[u.cls].append(u)
		elif order == BattleSim.Order.HOLD:
			if not holds.has(u.band):
				holds[u.band] = []
			holds[u.band].append(u)
	var following := false
	for g: String in GameData.GROUPS:
		following = following or not follow[g].is_empty()
	if following:
		var t := sim.nearest_enemy(side.index, hero.pos)
		if t != null:
			var f := side.facing.lerp(hero.pos.direction_to(t.pos), GameData.FORMATION_TURN)
			if f != Vector2.ZERO:
				side.facing = f.normalized()
		_classes(follow, hero.pos, side.facing, Rect2())
		for g: String in GameData.GROUPS:
			_keep_inside(sim, follow[g], hero.pos)
	for b: int in holds:
		hold(sim, side, b, holds[b])


## Slots of the holding band `b` of `side`, whose living units are `list`.
static func hold(sim: BattleSim, side: SimSide, b: int, list: Array) -> void:
	var band: Dictionary = side.bands[b]
	var w: int = band.get("width", 0)
	if band.layout == "army":
		var m := Vector2(GameData.HOLD_MARGIN, GameData.HOLD_MARGIN)
		var lists := { }
		for g: String in GameData.GROUPS:
			lists[g] = []
		for u: SimUnit in list:
			lists[u.cls].append(u)
		_classes(
			lists,
			band.anchor,
			band.facing,
			Rect2(sim.arena.position + m, sim.arena.size - m * 2.0),
			w,
		)
	else:
		_block(list, band.anchor, band.facing, w)
	_keep_inside(sim, list, band.anchor)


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
	for u in sim.units:
		if u.side == side and not u.dead and u.band == b:
			out.append(u.id)
	return out


## Several classes as one formation turned along `f`: each class a block at `c` plus its offset along `f` (kept in
## `inside` unless that is empty), flank classes split left and right outside the widest rank. `w`: units per rank of
## every block, 0 = rank_width.
static func _classes(lists: Dictionary, c: Vector2, f: Vector2, inside: Rect2, w := 0) -> void:
	var half_w := 0.0 # half the width of the widest rank; flank groups stand outside it
	for g: String in GameData.GROUPS:
		if not GameData.FORMATION[g].get("flank", false):
			half_w = maxf(
				half_w,
				minf(lists[g].size(), w if w > 0 else rank_width(lists[g].size()))
				* _shape(lists[g]).file * 0.5,
			)
	half_w += GameData.FLANK_MARGIN
	var across := f.orthogonal()
	for g: String in GameData.GROUPS:
		var list: Array = lists[g]
		if list.is_empty():
			continue
		var gc: Vector2 = c + f * GameData.FORMATION[g].offset
		if inside.has_area():
			gc = gc.clamp(inside.position, inside.end)
		if GameData.FORMATION[g].get("flank", false):
			for i in list.size():
				var j := i >> 1
				var lr := 1.0 if i % 2 == 0 else -1.0
				list[i].slot = gc + across * lr * (
					half_w + (j % GameData.FLANK_FILES) * GameData.FLANK_STEP
				) - f * floori(j / float(GameData.FLANK_FILES)) * GameData.FLANK_STEP
		else:
			_block(list, gc, f, w)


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
	return GameData.SHAPES[list[0].shape if not list.is_empty() else "line"]
