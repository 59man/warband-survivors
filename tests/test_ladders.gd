extends RefCounted
## Ladders in a siege battle: the besieger's infantry climbs them onto the wall-top, fights there and goes down into the
## town; cavalry and ranged troops never climb; wall-top melee only meets wall-top enemies and climbers.

var tree: SceneTree


## Stands in for UnitRenderer (only the ladders are under test).
class StubRenderer extends Node3D:
	func setup(_colours: Array[Color]) -> void:
		pass


	func sync(_units: Array[SimUnit], _blend: float, _dt: float, _sim_time: float) -> void:
		pass


	func play(_event: Dictionary) -> void:
		pass


func needs_tree() -> bool:
	return true


## A siege of the TOWN held by side 1, attacked by side 0 from its attack_at, the attacker with `ladders`.
func siege(
	attackers: Dictionary,
	defenders: Dictionary,
	ladders: int,
	controller := "human",
) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 5
	st.sides = [
		{ faction = "humans", controller = controller, hero = "", units = attackers },
		{ faction = "dead", controller = controller, hero = "", units = defenders },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.ladders = ladders
	return BattleSim.new(st)


func first(s: BattleSim, side: int, key: String) -> SimUnit:
	for u in s.units:
		if u.side == side and u.key == key:
			return u
	return null


func test_ladder_count() -> void:
	T.eq(siege({ spearman = 1 }, { recruit = 1 }, 2).ladder_spots.size(), 2, "two ladders")
	T.eq(siege({ spearman = 1 }, { recruit = 1 }, 0).ladder_spots.size(), 0, "none")
	T.eq(
		siege({ spearman = 1 }, { recruit = 1 }, 99).ladder_spots.size(),
		CityLayouts.TOWN.ladders.size(),
		"no more than the layout's spots",
	)


func test_spearman_climbs_and_goes_down() -> void:
	var s := siege({ spearman = 1 }, { recruit = 1 }, 2)
	var u := first(s, 0, "spearman")
	s.order_units(0, [u.id], BattleSim.Order.HOLD, s.ladder_spots[0])
	var started := -1.0
	var up := -1.0
	while s.time < 60.0 and up < 0.0:
		s.step()
		if started < 0.0 and u.climb > 0.0:
			started = s.time
		if u.on_wall:
			up = s.time
	T.ok(started >= 0.0, "started to climb")
	T.ok(up >= 0.0, "on the wall-top")
	T.near(up - started, GameData.CLIMB_TIME, 0.2, "after CLIMB_TIME")
	while s.time < up + 5.0 and u.on_wall:
		s.step()
	T.ok(not u.on_wall, "went down")
	T.ok(s.inner.has_point(u.pos), "stands in the town: %s" % u.pos)
	T.ok(not s.nav.is_blocked(u.pos), "on free ground")


func test_riders_and_archers_never_climb() -> void:
	var s := siege({ rider = 1, archer = 1 }, { recruit = 1 }, 2)
	var ids: Array[int] = [first(s, 0, "rider").id, first(s, 0, "archer").id]
	s.order_units(0, ids, BattleSim.Order.HOLD, s.ladder_spots[0])
	var up := 0
	for i in 40 * 30:
		s.step()
		for id in ids:
			up += 1 if s.units[id].on_wall or s.units[id].climb > 0.0 else 0
	T.ok(s.units[ids[0]].pos.distance_to(s.ladder_spots[0]) < 8.0, "the rider got to the ladder")
	T.eq(up, 0, "steps a rider or an archer was on a ladder or the wall")


func test_no_ladders_nobody_climbs() -> void:
	var s := siege({ spearman = 60, recruit = 40 }, { archer = 30, spearman = 20 }, 0, "ai")
	s.gate.hp = 1.0e9
	var up := 0
	for i in 60 * 30:
		s.step()
		if i % 15 == 0:
			for u in s.units:
				up += 1 if u.side == 0 and (u.on_wall or u.climb > 0.0) else 0
	T.eq(up, 0, "attacker sightings on a ladder or the wall")


## The wall-top fight: defenders' guards (GameData.LADDER_GUARDS) and climbers hit each other; nobody on the ground hits
## anyone on the wall-top in melee, and nobody on the wall-top hits the ground in melee except a climber on its ladder.
func test_wall_top_melee() -> void:
	var s := siege({ spearman = 40 }, { spearman = 30 }, 1)
	s.gate.hp = 1.0e9
	var ids: Array[int] = []
	for u in s.units:
		if u.side == 0 and ids.size() < 6:
			ids.append(u.id)
	s.order_units(0, ids, BattleSim.Order.HOLD, s.ladder_spots[0]) # the computer keeps off the ladders while the gate stands, so a person's order
	var guards := 0
	for u in s.units:
		guards += 1 if u.side == 1 and u.on_wall and u.cls == "inf" else 0
	T.eq(guards, GameData.LADDER_GUARDS.inf, "infantry guards the ladder")
	var top := [0, 0] # wall-top hits by side
	var on_climber := 0
	var bad_up := 0
	var bad_down := 0
	for i in 60 * 30:
		s.step()
		for e in s.events:
			if e.kind != "hit" or e.ranged:
				continue
			var a: SimUnit = s.units[e.attacker]
			var t: SimUnit = s.units[e.target]
			if a.on_wall and t.on_wall:
				top[a.side] += 1
			elif a.on_wall and t.climb > 0.0:
				on_climber += 1
			elif a.on_wall:
				bad_down += 1
			elif t.on_wall:
				bad_up += 1
	T.ok(top[0] > 0 and top[1] > 0, "both sides hit on the wall-top: %s" % [top])
	T.ok(on_climber > 0, "guards hit climbers: %d" % on_climber)
	T.eq(bad_up, 0, "ground melee hits on the wall-top")
	T.eq(bad_down, 0, "wall-top melee hits on the ground")


## The computer sends men up the ladders only once the gate is down: a ladder feeds two at a time into the wall-top's
## fire, and the men lost there are missing from the gate (Phase B ladder fix).
func test_computer_leaves_the_ladders_while_the_gate_stands() -> void:
	var s := siege({ spearman = 20 }, { archer = 6 }, 4, "ai")
	var u := first(s, 0, "spearman")
	T.eq(s._ladder_for(u), -1, "gate standing: batter it")
	s.gate.dead = true
	T.ok(s._ladder_for(u) >= 0, "gate down: the nearest ladder")
	var r := siege({ rider = 1 }, { recruit = 1 }, 4)
	r.gate.dead = true
	T.eq(r._ladder_for(first(r, 0, "rider")), -1, "a rider never")


## A person's Captain walks where the person steers him; standing at a ladder foot does not pull him up. A
## computer side's Captain still climbs.
func test_a_steered_captain_is_not_pulled_up_a_ladder() -> void:
	for controller in ["human", "ai"]:
		var st := BattleSetup.new()
		st.seed = 5
		st.sides = [
			{ faction = "humans", controller = controller, hero = "hero", units = { spearman = 1 } },
			{ faction = "dead", controller = "human", hero = "", units = { recruit = 1 } },
		]
		st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
		st.ladders = 2
		var s := BattleSim.new(st)
		var h: SimUnit = s.sides[0].hero
		h.pos = s._foot(0)
		var climbed := false
		for i in 30:
			s.step()
			climbed = climbed or h.climb > 0.0 or h.on_wall
		T.eq(climbed, controller == "ai", "%s hero climbs: %s" % [controller, climbed])


func test_ladders_drawn() -> void:
	var s := siege({ spearman = 1 }, { recruit = 1 }, 3)
	var v := BattleView.new()
	v.renderer = StubRenderer.new()
	tree.root.add_child(v)
	v.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	T.eq(v.ladders.size(), 3, "one per ladder")
	var top := v.ladders[0].transform * Vector3(0.0, 1.0, 0.0)
	T.ok(v.ladders[0].position.x < s.ladder_spots[0].x, "the foot stands outside the wall")
	T.ok(top.y > 0.0, "and leans up")
	v.free()


## A battle of computer sides in a town (gate 30000 like a level 1 wall), the attacker with `ladders`, to its end: the
## attacker's share of troops lost and whether it won. Phase B ladder fix: men queueing at a ladder foot (it feeds two
## at a time) were missing from the gate, so a 15:1 attacker with ladders lost to a garrison it beat without them.
func fought(attackers: Dictionary, defenders: Dictionary, ladders: int, seed := 1) -> Dictionary:
	var st := BattleSetup.new()
	st.seed = seed
	st.sides = [
		{ faction = "dead", controller = "ai", hero = "", units = attackers.duplicate() },
		{ faction = "humans", controller = "ai", hero = "", units = defenders.duplicate() },
	]
	st.arena = BattleSetup.arena_for(st.total_units(), false)
	st.add_city(CityLayouts.TOWN, 1, 1, 30000.0, 2)
	st.ladders = ladders
	var s := BattleSim.new(st)
	while not s.over() and s.time < 400.0:
		s.step()
	var r := s.result()
	var lost := 0
	for c: int in r.losses[0].values():
		lost += c
	return { won = r.winner == 0, lost = lost, time = s.time }


func test_ladders_do_not_cost_the_attacker_the_siege() -> void:
	var att := { swarm = 514, charger = 51, shooter = 34 } # 15:1 against a garrison of 41
	var def := { spearman = 8, recruit = 11, archer = 8, hunter = 8, squire = 6 }
	var plain := fought(att, def, 0)
	var with := fought(att, def, 4)
	T.ok(plain.won, "wins without ladders")
	T.ok(with.won, "wins with four ladders too: lost %d, %.0f s" % [with.lost, with.time])
	T.ok(
		with.lost <= plain.lost * 1.15 + 5,
		"loses no more men with ladders: %d against %d" % [with.lost, plain.lost],
	)
