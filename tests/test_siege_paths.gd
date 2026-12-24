extends RefCounted
## Walls all round a town (owner, 2026-12-24): whole regiments find their way round it, in through every gate and to
## every corner inside, and no free ground is sealed off. Every building place is built on, the hardest case.

const MEN := 40


func _siege(size: String, attackers: int, defenders: int) -> BattleSim:
	var l: Dictionary = CityLayouts.BY_SIZE[size]
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = "human", hero = "", units = { spearman = attackers }, at = Vector2.ZERO },
		{ faction = "dead", controller = "human", hero = "", units = { spearman = defenders }, at = Vector2.ZERO },
	]
	var keys: Array[String] = []
	for key: String in CampaignData.BUILDINGS:
		if CampaignData.needs_place(key):
			keys.append(key)
	var standing := { }
	for i in mini(l.places.size(), keys.size()):
		standing[keys[i]] = i
	st.add_city(l, 1, 1, 3000.0, 9, standing)
	return BattleSim.new(st)


func _men(s: BattleSim, side: int) -> Array[int]:
	var out: Array[int] = []
	for u in s.units:
		if u.side == side and not u.structure and not u.dead:
			out.append(u.id)
	return out


## Orders `ids` to `to` and steps until 95 % are within `near` metres (or `limit` s); the share that arrived.
func _march(s: BattleSim, side: int, ids: Array[int], to: Vector2, near: float, limit: float) -> float:
	s.order_units(side, ids, BattleSim.Order.HOLD, to)
	var end := s.time + limit
	var share := 0.0
	while s.time < end and share < 0.95:
		for i in 15:
			s.step()
		var n := 0
		for id in ids:
			n += 1 if s.units[id].pos.distance_to(to) < near else 0
		share = n / float(ids.size())
	return share


## Free ground is in two parts, the field and the town, joined only by the gates: no yard or lane is shut in by houses.
func test_no_ground_is_sealed_off() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var s := _siege(size, 1, 1)
		var parts := { }
		s.nav.line_clear(Vector2.ONE, Vector2.ONE) # builds the regions
		for r in s.nav._region:
			if r >= 0:
				parts[r] = parts.get(r, 0) + 1
		T.eq(parts.size(), 2, "%s: the field and the town, nothing else: %s" % [size, parts])


func test_a_regiment_marches_round_the_town() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var s := _siege(size, MEN, 1)
		var c := s.inner.get_center()
		var r := s.inner.size * 0.5 + Vector2(45, 45)
		for to: Vector2 in [c + Vector2(r.x, 0), c + Vector2(0, r.y), c + Vector2(-r.x, 0), c + Vector2(0, -r.y)]:
			var share := _march(s, 0, _men(s, 0), to, 32.0, 90.0)
			T.ok(share >= 0.95, "%s: %.0f %% of the regiment came to %s" % [size, share * 100.0, to - c])


func test_a_regiment_gets_in_by_every_gate() -> void:
	for size: String in CityLayouts.BY_SIZE:
		for k in CityLayouts.BY_SIZE[size].gates.size():
			var s := _siege(size, MEN, 1)
			s._open_gate(k, "gate_opened")
			for u in s.units: # nobody in the way
				if u.side == 1 and not u.structure:
					u.dmg = 0.0
			var share := _march(s, 0, _men(s, 0), s.keep.pos, 28.0, 100.0)
			T.ok(share >= 0.95, "%s: %.0f %% reach the square through gate %d" % [size, share * 100.0, k])


func test_the_garrison_reaches_every_corner() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var s := _siege(size, 1, MEN)
		var room := s.inner.grow(-10.0)
		for to: Vector2 in [room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y), s.keep.pos]:
			var share := _march(s, 1, _men(s, 1), to, 30.0, 60.0)
			T.ok(share >= 0.95, "%s: %.0f %% of the garrison came to %s" % [size, share * 100.0, to - s.inner.get_center()])
			for id in _men(s, 1):
				T.ok(s.inner.grow(CityLayouts.WALL_T).has_point(s.units[id].pos), "%s: nobody left the town" % size)
