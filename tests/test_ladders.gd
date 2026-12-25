extends RefCounted
## Ladders in a siege battle: the besieger's infantry climbs them onto the wall-top, fights there and goes down into the
## town; cavalry and ranged troops never climb; wall-top melee only meets wall-top enemies and climbers.

var tree: SceneTree


## Stands in for UnitRenderer (only the ladders are under test).
class StubRenderer extends Node3D:
	var struck: Array[Dictionary] = []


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
	var r := first(s, 1, "recruit") # falls to a few hits as before the battle pace (else the spearman stays to fight it)
	r.hp = r.max_hp / GameData.BATTLE_PACE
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
	while s.time < up + 15.0 and u.on_wall: # walks to the nearest stair door, STAIR_TIME down (test_stairs.gd)
		s.step()
	T.ok(not u.on_wall, "went down")
	T.ok(s.time - up >= GameData.STAIR_TIME, "by the stairs: %.1f s" % (s.time - up))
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


## Charge in a siege (Ruling 6): a cut-off attacker of a CLIMB_GROUPS class goes to the nearer of the gate and the
## nearest ladder foot with a free place, whether or not the gate stands and whoever plays the side.
func test_ladder_for_picks_the_nearer_way() -> void:
	var s := siege({ spearman = 20 }, { archer = 6 }, 4, "ai")
	var u := first(s, 0, "spearman")
	u.pos = s.gate_outside(5.0)
	T.eq(s._ladder_for(u), -1, "at the gate: batter it")
	u.pos = s._foot(1) + s.out_at(s.ladder_spots[0]) * 3.0
	T.eq(s._ladder_for(u), 1, "beside a foot: that ladder, the gate standing")
	s._ladder_load[1] = GameData.LADDER_CLIMBERS
	T.ok(s._ladder_for(u) != 1, "a full ladder is passed by")
	s._ladder_load[1] = 0
	s.gate.dead = true
	u.pos = s.gate_outside(5.0)
	T.ok(s._ladder_for(u) >= 0, "gate down: the nearest ladder")
	var r := siege({ rider = 1 }, { recruit = 1 }, 4)
	T.eq(r._ladder_for(first(r, 0, "rider")), -1, "a rider never")


## An attacking spearman on Charge, nearer a free ladder foot than the gate, climbs while the gate stands.
func test_charge_takes_ladder() -> void:
	var s := siege({ spearman = 1 }, { recruit = 1 }, 2)
	s.gate.hp = 1.0e9
	var u := first(s, 0, "spearman")
	u.pos = s._foot(0) + s.out_at(s.ladder_spots[0]) * 12.0
	s.give_order(0, "inf", BattleSim.Order.CHARGE)
	var climbed := false
	while s.time < 20.0 and not climbed:
		s.step()
		climbed = u.climb > 0.0 or u.on_wall
	T.ok(climbed, "climbed by %.1f s" % s.time)
	T.ok(not s.gate.dead, "the gate stands")


## A siege whose attacker has `n` spearmen that went down into the town beside the gate (as off the wall-top), the
## defender `defenders` riders (on the ground: infantry would guard the ladders on the wall-top) held at `at`; the gate
## cannot be battered down.
func inside(n: int, defenders: int, at: Callable) -> BattleSim:
	var s := siege({ spearman = n }, { rider = defenders }, 2)
	s.gate.hp = 1.0e9
	s.gate.max_hp = 1.0e9
	var ids: Array[int] = []
	for u in s.units:
		if u.side == 1 and not u.structure:
			ids.append(u.id)
			u.pos = at.call(s)
			u.hp = 1.0e9
	s.order_units(1, ids, BattleSim.Order.HOLD, at.call(s))
	var y := s.gate_rect.get_center().y
	var i := 0
	for u in s.units:
		if u.side == 0:
			u.pos = Vector2(s.gate_rect.get_center().x, y + (i - n * 0.5) * 0.8)
			s._go_down(u, Vector2(s.gate_inside(1.0).x, u.pos.y)) # in the town beside the gate
			i += 1
	return s


## Runs `s` for `secs`, counting events by kind.
func run(s: BattleSim, secs: float) -> Dictionary:
	var seen := { }
	var end := s.time + secs
	while s.time < end:
		s.step()
		for e in s.events:
			seen[e.kind] = seen.get(e.kind, 0) + 1
	return seen


## Ruling 7: GATE_OPENERS climbers in the town at the inner gate point with no defender there open the gate after
## GATE_OPEN_TIME, for good: the way is open, one gate_opened event, the gate keeps its hit points (it was not broken).
func test_climbers_open_gate() -> void:
	var s := inside(
		GameData.GATE_OPENERS,
		1,
		func(b: BattleSim) -> Vector2:
			return b.keep.pos,
	)
	T.eq(GameData.GATE_OPENERS, 6, "six openers")
	T.near(GameData.GATE_OPEN_TIME, 5.0, 0.001, "five seconds")
	var early := run(s, GameData.GATE_OPEN_TIME - 0.5)
	T.eq(early.get("gate_opened", 0), 0, "not before GATE_OPEN_TIME")
	var seen := run(s, 1.5)
	T.eq(seen.get("gate_opened", 0), 1, "one gate_opened event")
	T.eq(seen.get("gate_break", 0), 0, "no gate_break")
	T.ok(s.gate.dead, "out of the fight")
	T.ok(s.gate_opened[0] == 1 and s.gate_open(), "open")
	T.ok(not s.nav.is_blocked(s.gate_rect.get_center()), "the way is open")
	T.ok(not s.nav_for(1).is_blocked(s.gate_rect.get_center()), "for the defender too")
	T.ok(s.result().gate_hp > 0.0, "not broken: %s" % s.result().gate_hp)
	var later := run(s, 5.0)
	T.eq(later.get("gate_opened", 0), 0, "once")
	T.ok(s.gate_open(), "open for good")


func test_defender_stops_opening() -> void:
	var s := inside(
		GameData.GATE_OPENERS + 2,
		1,
		func(b: BattleSim) -> Vector2:
			return b.gate_inside(BattleSim.GATE_HOLD_OFF),
	)
	var seen := run(s, GameData.GATE_OPEN_TIME * 2.0)
	T.eq(seen.get("gate_opened", 0), 0, "no gate_opened")
	T.ok(not s.gate.dead and s.gate_opened[0] == 0, "shut")


## Openers at the inner gate point fight a defender who comes to stand within GATE_OPEN_R of it (else it stalls the
## opening for good while it shoots them): a ground archer arrives 4 m further into the town once they have gathered.
func test_openers_fight_a_defender_at_the_point() -> void:
	var s := siege({ spearman = GameData.GATE_OPENERS }, { archer = 1 }, 2)
	s.gate.hp = 1.0e9
	var p := s.gate_inside(BattleSim.GATE_HOLD_OFF)
	var d := first(s, 1, "archer")
	d.hp = d.max_hp / GameData.BATTLE_PACE # falls to as few hits as before the battle pace
	s.deploy_line(1, [d.id], s.keep.pos, s.keep.pos) # on the ground, far off
	var y := s.gate_rect.get_center().y
	var i := 0
	for u in s.units:
		if u.side == 0:
			u.pos = Vector2(s.gate_rect.get_center().x, y + (i - 3) * 0.8)
			s._go_down(u, Vector2(s.gate_inside(1.0).x, u.pos.y)) # in the town beside the gate
			i += 1
	run(s, 2.5)
	var at := p + (p - s.gate_rect.get_center()).normalized() * 4.0
	d.pos = at
	s.order_units(1, [d.id], BattleSim.Order.HOLD, at)
	var end := s.time + 5.0
	while s.time < end and not d.dead and not s.gate.dead:
		s.step()
	T.ok(d.dead or s.gate.dead, "the archer fell or the gate opened by %.1f s" % (s.time - end + 5.0))
	var lost := 0
	for u in s.units:
		lost += 1 if u.side == 0 and u.dead else 0
	T.eq(lost, 0, "openers lost")


## Review Focus 2: only attackers who went down open it, and never a gate already broken.
func test_gate_open_only_attackers() -> void:
	# the defender's own troops at the inner gate point, and no attacker inside
	var s := siege({ spearman = 1 }, { recruit = 8 }, 2)
	s.gate.hp = 1.0e9
	var ids: Array[int] = []
	for u in s.units:
		if u.side == 1 and not u.structure:
			ids.append(u.id)
			u.pos = s.gate_inside(BattleSim.GATE_HOLD_OFF)
	s.order_units(1, ids, BattleSim.Order.HOLD, s.gate_inside(BattleSim.GATE_HOLD_OFF))
	var seen := run(s, GameData.GATE_OPEN_TIME * 2.0)
	T.eq(seen.get("gate_opened", 0), 0, "defenders do not open it")
	T.ok(s.gate_opened[0] == 0, "shut")
	# the side decides, not the went_down flag: defenders marked as come down off the wall do not open it either
	var w := siege({ spearman = 1 }, { recruit = GameData.GATE_OPENERS }, 2)
	w.gate.hp = 1.0e9
	var wids: Array[int] = []
	for u in w.units:
		if u.side == 1 and not u.structure:
			wids.append(u.id)
			u.pos = w.gate_inside(BattleSim.GATE_HOLD_OFF)
			u.went_down = true
	w.order_units(1, wids, BattleSim.Order.HOLD, w.gate_inside(BattleSim.GATE_HOLD_OFF))
	T.eq(run(w, GameData.GATE_OPEN_TIME * 2.0).get("gate_opened", 0), 0, "went_down defenders do not open it")
	# broken first, then openers in the town: no second event
	var b := inside(
		GameData.GATE_OPENERS,
		1,
		func(x: BattleSim) -> Vector2:
			return x.keep.pos,
	)
	b.gate.hp = 0.5
	var a := first(b, 0, "spearman")
	b._hit(a, b.gate)
	var broke := 0
	for e in b.events:
		broke += 1 if e.kind == "gate_break" else 0
	T.eq(broke, 1, "broken")
	var after := run(b, GameData.GATE_OPEN_TIME * 2.0)
	T.eq(after.get("gate_opened", 0) + after.get("gate_break", 0), 0, "no second event")
	T.ok(b.gate_opened[0] == 0, "broken, not opened")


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
	while not s.over() and s.time < GameData.SIEGE_TIME_LIMIT: # 400 s before the gate became x4 tougher in battle
		s.step()
	var r := s.result()
	var lost := 0
	for c: int in r.losses[0].values():
		lost += c
	var hurt := 0.0 # the attacker's wounds in men's worth (a dead man is 1): the dead alone are few and coarse at the battle pace
	for u in s.units:
		if u.side == 0 and not u.structure:
			hurt += (u.max_hp - maxf(u.hp, 0.0)) / u.max_hp
	return { won = r.winner == 0, lost = lost, hurt = hurt, time = s.time }


## Since Charge uses the ladders while the gate stands (phase C Ruling 6), the men sent up them are missing from the gate:
## losses over seeds 1 and 2 (three before the battle pace), as one seed swings (seed 1 lost 17 % more with ladders, seeds 2 to 5 lost 3 to 6 % more).
## Phase 4 Task 5: the computer now sends ladder columns from the start (SideAI.column_men), so the limit went 1.15 ->
## 1.25 x the loss without ladders. Lost per seed: 0 ladders 314/311/316; before Task 5, 4 ladders 326/325/329; Task 5
## (8 a column, ranged at the gate) 379/371/383 = 1.20 x, with the columns refilled 376/379/358 = 1.18 x; 0.4 of the
## infantry in uncapped columns lost all 599 and the siege. Losing the siege with ladders still fails the test.
## Battle pace (owner 2026-11-21): men lost fell to 17 a battle without ladders and 27 to 29 with four (a garrison of 41 hurts
## 10 x tougher men), too few and coarse for a ratio, so the sum is the wounds in men's worth (`hurt`), dead men counted 1.
## One test per seed: tools/selfcheck.sh runs them side by side (a battle takes 100 to 200 s). Seed 3 gave the same as these.
func test_ladders_cost_no_siege_seed_1() -> void:
	_ladders_cost_no_siege(1)


func test_ladders_cost_no_siege_seed_2() -> void:
	_ladders_cost_no_siege(2)


func _ladders_cost_no_siege(sd: int) -> void:
	var att := { swarm = 514, charger = 51, shooter = 34 } # 15:1 against a garrison of 41
	var def := { spearman = 8, recruit = 11, archer = 8, hunter = 8, squire = 6 }
	var plain := fought(att, def, 0, sd)
	var with := fought(att, def, 4, sd)
	T.ok(plain.won, "seed %d wins without ladders" % sd)
	T.ok(with.won, "seed %d wins with four ladders too: lost %d, %.0f s" % [sd, with.lost, with.time])
	print("LADDERS seed=%d hurt=%.1f without=%.1f" % [sd, with.hurt, plain.hurt])
	T.ok(
		with.hurt <= plain.hurt * 1.25 + 2.5,
		"loses no more men with ladders: %.1f against %.1f (men's worth, wounds counted)" % [with.hurt, plain.hurt],
	)


## Owner task F: `guards` recruits on the wall beside ladder 0, twelve spearmen sent up it; nobody dies of blows.
func pushed(guards: int, seconds: float, stop_at_fall := false, sd := 1) -> Dictionary:
	# with no guards one archer keeps the battle going: a recruit walked up to the wall by himself and pushed
	var s := siege({ spearman = 12 }, { recruit = guards } if guards > 0 else { archer = 1 }, 1)
	s.rng.seed = sd
	var top := s._top(0)
	for u in s.units:
		if u.structure:
			continue
		u.dmg = 0.0
		if u.side == 1 and guards > 0:
			s._put_on_wall(u, top + s.out_at(top).orthogonal() * (u.id % 4 - 1.5) * 1.2)
			u.wall_post = true
			u.slot = u.pos
	s.climb(0, s.group_ids(0, "inf"), 0)
	var out := { sim = s, falls = [], ups = [], most = 0, close = INF, start = -1.0 }
	while s.time < seconds and not (stop_at_fall and not out.falls.is_empty()):
		s.step()
		var on: Array[SimUnit] = []
		for u in s.units:
			if s._wall[u.id] == 2:
				on.append(u)
		if out.start < 0.0 and not on.is_empty():
			out.start = s.time # the first man steps on
		out.most = maxi(out.most, on.size())
		for i in on.size():
			for j in range(i + 1, on.size()):
				out.close = minf(out.close, absf(on[i].climb - on[j].climb))
		for e in s.events:
			if e.kind == "ladder_fall":
				out.falls.append(s.time)
			elif e.kind == "ladder_up":
				out.ups.append(s.time)
	return out


func test_three_climb_one_behind_the_other() -> void:
	T.eq(GameData.LADDER_CLIMBERS, 3, "three men on a ladder")
	var r := pushed(0, 25.0)
	T.eq(r.most, 3, "three at once")
	T.near(r.close, GameData.CLIMB_TIME / 3.0, 0.05, "a third of the climb apart, never on one rung")
	T.eq(r.falls.size(), 0, "nobody up there pushes it over")


func test_infantry_on_the_wall_pushes_a_ladder_off() -> void:
	var r := pushed(4, 60.0, true)
	var s: BattleSim = r.sim
	T.eq(r.falls.size(), 1, "it fell")
	T.eq(s.ladder_down[0], BattleSim.Ladder.LYING, "it lies on the ground")
	T.eq(s._ladder_load[0], 0, "nobody on it")
	var hurt := 0
	for u in s.units:
		T.ok(s._wall[u.id] != 2, "nobody hangs in the air")
		if u.side == 0 and u.hp < u.max_hp:
			hurt += 1
			T.near(u.hp, u.max_hp * (1.0 - GameData.LADDER_FALL), 0.01, "the fall's share")
			T.ok(not s.inner.has_point(u.pos), "he lies outside")
	T.ok(hurt >= 1 and hurt <= 3, "those on it fell: %d" % hurt)
	var fell := s.time
	while s.time < fell + 30.0 and s.ladder_down[0] != BattleSim.Ladder.UP:
		s.step()
	T.near(s.time - fell, GameData.LADDER_RAISE_TIME, 2.0, "the men at its foot raise it")


## A ladder pushed over LADDER_FALLS times is broken for good, and nobody waits at it any more.
func test_a_ladder_breaks_at_its_last_fall() -> void:
	var r := pushed(4, 300.0, true)
	var s: BattleSim = r.sim
	var falls := 1
	while s.time < 300.0 and s.ladder_down[0] != BattleSim.Ladder.GONE:
		s.step()
		falls += s.events.filter(func(e: Dictionary) -> bool: return e.kind == "ladder_fall").size()
	T.eq(s.ladder_down[0], BattleSim.Ladder.GONE, "it broke")
	T.eq(falls, GameData.LADDER_FALLS, "at its last fall")
	T.eq(s._ladder_load[0], 0, "nobody on it")
	T.eq(s._ladder_want[0], 0, "nobody holds a place at it")
	T.ok(s.units.all(func(u: SimUnit) -> bool: return u.column != 0), "nobody waits in its file")
	T.ok(not s.climb(0, s.group_ids(0, "inf"), 0), "nobody can be sent up it")
	for i in 60: # two seconds more: the freed men find something else to do without an error
		s.step()
	T.eq(s.ladder_down[0], BattleSim.Ladder.GONE, "and nobody raises it")


## Pushing is a chance, not a count: some ladders go over before a man is up, some later, about LADDER_PUSH_WORK man-seconds
## on average. So a little more or less work changes a siege a little, never from "nobody gets up" to "all do".
func test_a_ladder_falls_sooner_or_later() -> void:
	var early := 0
	var sum := 0.0
	var runs := 40
	for sd in runs:
		var r := pushed(4, 40.0, true, sd + 1)
		var s: BattleSim = r.sim
		var held: float = s.time - r.start
		early += 1 if held < GameData.CLIMB_TIME else 0
		sum += held
	var mean := GameData.LADDER_PUSH_WORK / GameData.LADDER_PUSH_MEN
	T.ok(early > runs / 4 and early < runs, "some fall before the first man is up: %d of %d" % [early, runs])
	T.near(sum / runs, mean, mean * 0.5, "the average")
