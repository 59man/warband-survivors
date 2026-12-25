class_name OrderPreview
extends RefCounted
## Where the men would stand for a HOLD or deployment order (owner note 67), without giving it. It runs the order's own
## layout (BattleSim._hold_spot / _deploy_fit, Formations.lay_bands and rank_slots, BattleSim._deploy_spots) on copies of
## the band data; the men's slots are written to read them and put back, so the battle does not change. Every function
## adds to `out` (empty()): `places` (ground), `faces` (the way each man of `places` looks), `top` (wall-top places) and
## `arrows` ([front middle, facing] per regiment).


static func empty() -> Dictionary:
	return { places = PackedVector2Array(), faces = PackedVector2Array(), top = PackedVector2Array(), arrows = [] }


## BattleSim.order_units(side, ids, HOLD, point, facing, width).
static func hold(sim: BattleSim, side: int, ids: Array[int], point: Vector2, facing: Vector2, width: int, out: Dictionary) -> void:
	var own := sim._band_members(side, sim._own_ids(side, ids))
	if own.is_empty():
		return
	var c := _copy(sim, side, own)
	var spot := sim._hold_spot(side, point, facing)
	Formations.lay_bands(sim, c.side, c.bands, c.men, spot[0], spot[1], width)
	for b: int in c.bands:
		var got := _band(sim, c.side, b, own, false)
		var g := sim.nav_for(side)
		var first: int = out.places.size()
		for i in got.places.size():
			if g == null or not g.is_blocked(got.places[i]): # a slot in the water or a house: nobody will stand there
				out.places.append(got.places[i])
				out.faces.append(got.faces[i])
		_arrow(out, first, c.side.bands[b].goal_facing)


## One regiment's arrow: in the middle of its front, `f` the way it faces. Its places are out.places from `first` on.
static func _arrow(out: Dictionary, first: int, f: Vector2) -> void:
	var n: int = out.places.size() - first
	if n <= 0:
		return
	var mid := Vector2.ZERO
	for i in n:
		mid += out.places[first + i] / n
	var front := 0.0
	for i in n:
		front = maxf(front, (out.places[first + i] - mid).dot(f))
	out.arrows.append([mid + f * front, f])


## BattleSim.wall_order(side, ids, a, b); false (nothing added) when that is no wall order.
static func wall(sim: BattleSim, side: int, ids: Array[int], a: Vector2, b: Vector2, out: Dictionary) -> bool:
	var plan := sim._wall_plan(side, ids, a, b)
	if plan.is_empty():
		return false
	var places: Array[Vector2] = plan.places
	out.top.append_array(PackedVector2Array(places))
	var rest: Array[int] = []
	rest.assign(plan.rest + plan.up.slice(places.size()))
	if not rest.is_empty():
		rest.sort()
		hold(sim, side, rest, sim.doors[sim._door_for(a, side)], Vector2.ZERO, 0, out)
	return true


## BattleSim.deploy_line(side, ids, a, b).
static func deploy(sim: BattleSim, side: int, ids: Array[int], a: Vector2, b: Vector2, out: Dictionary) -> void:
	if sim.time > 0.0:
		return
	var own := sim._own_ids(side, sim._deploy_own(side, ids))
	if own.is_empty():
		return
	if sim.kind == "siege" and side == sim.defender and sim._on_wall_block(a):
		var split := sim._deploy_split(own)
		var up: Array[int] = split[0]
		var free := sim._free_places(up.size(), a, b, own)
		out.top.append_array(PackedVector2Array(free))
		own.assign(split[1] + up.slice(free.size()))
		own.sort()
		if own.is_empty():
			return
	var zone := sim.deploy_zone(side)
	var fit := sim._deploy_fit(side, own.size(), a, b)
	var c := _copy(sim, side, own)
	var spot := sim._hold_spot(side, fit.mid, fit.facing)
	Formations.lay_bands(sim, c.side, c.bands, c.men, spot[0], spot[1], fit.width)
	sim._widen(c.side, c.bands, c.men, fit.ranks, fit.mid, fit.facing)
	var taken := { }
	for bid: int in c.bands:
		var got := _band(sim, c.side, bid, own, true)
		var first: int = out.places.size()
		out.places.append_array(sim._deploy_spots(got.places, zone, sim.deploy_hole(side), taken))
		out.faces.append_array(got.faces)
		_arrow(out, first, c.side.bands[bid].goal_facing)


## Copies of the bands of `own` on a stand-in side, holding: {side, bands (ids, sorted), men (band to its count)}.
static func _copy(sim: BattleSim, side: int, own: Array[int]) -> Dictionary:
	var men := { }
	for id in own:
		men[sim.units[id].band] = men.get(sim.units[id].band, 0) + 1
	var bands: Array[int] = []
	bands.assign(men.keys())
	bands.sort()
	var t := SimSide.new()
	t.index = side
	for b in bands:
		var band: Dictionary = sim.sides[side].bands[b].duplicate()
		band.ranks = [] as Array[int] # empty, so a new width touches no man
		band.offs = PackedVector2Array()
		band.order = BattleSim.Order.HOLD
		t.bands[b] = band
	return { side = t, bands = bands, men = men }


## The places band `b` of the stand-in side gives its men of `own` at its goal, in id order, and the way each looks.
## `deploying`: men on a wall come down first.
static func _band(sim: BattleSim, t: SimSide, b: int, own: Array[int], deploying: bool) -> Dictionary:
	var band: Dictionary = t.bands[b]
	band.anchor = band.goal
	band.facing = band.goal_facing
	var list: Array[SimUnit] = []
	for id in own:
		if sim.units[id].band == b:
			list.append(sim.units[id])
	var saved := []
	var ranks: Array[int] = []
	var loose := []
	for u in list:
		var id := u.id
		saved.append([u.slot, u.slot_face, u.rank_face, u.column, u.up_to, sim._wall[id], sim._lo[id], sim._hi[id]])
		u.column = -1 # the order ends a ladder column and a way up the stairs
		u.up_to = Vector2.INF
		if deploying and sim._wall[id] == 1:
			sim._wall[id] = 0
			sim._free_bounds(u)
		if Formations.in_ranks(sim, u, band):
			ranks.append(id)
		elif not u.routed and u.stair <= 0.0:
			loose.append(u) # in a town (or still up on a wall): a block at the goal
	band.ranks = ranks
	if not ranks.is_empty():
		Formations.rank_slots(sim, t, b)
	if not loose.is_empty():
		Formations._block(loose, band.goal, band.goal_facing, band.width)
		Formations._keep_inside(sim, loose, band.goal)
	var figure: String = Formations._spacing(band).get("figure", "")
	var places := PackedVector2Array()
	var faces := PackedVector2Array()
	for i in list.size():
		var u := list[i]
		if u.id in ranks or u in loose:
			places.append(u.slot)
			faces.append(u.slot_face if figure != "" and u.id in ranks else band.goal_facing)
		u.slot = saved[i][0]
		u.slot_face = saved[i][1]
		u.rank_face = saved[i][2]
		u.column = saved[i][3]
		u.up_to = saved[i][4]
		sim._wall[u.id] = saved[i][5]
		sim._lo[u.id] = saved[i][6]
		sim._hi[u.id] = saved[i][7]
	return { places = places, faces = faces }
