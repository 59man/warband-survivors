extends RefCounted
## Phase 8 Part 3 Task 3: beast sieges. The Rock Thrower (a Beasts siege engine that hurls boulders: it shoots wall
## sections and towers like the Mangonel and its splash hurts every man of either side near where it lands, wall-top men
## included) and the Horned Colossus's raised gate blow. Review Focus 4 (the splash hurts both sides, friendly fire part of
## it, but never the thrower's own band at range) and 5 (auto-resolve counts it like the Mangonel for walls, so a
## computer horde siege does not stall).


## A siege of the town (wall 1, `towers` towers) by side 0 (the Beasts, computer-played) with `attackers`, side 1 holding
## it with `defenders`.
func _siege(attackers: Dictionary, defenders := { }, towers := 0) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{ faction = "beasts", controller = "ai", hero = "", units = attackers, at = Vector2.ZERO },
		{ faction = "humans", controller = "ai", hero = "", units = defenders, at = Vector2.ZERO },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, CampaignData.BUILDINGS.wall.gate_hp[1], towers)
	return BattleSim.new(st)


func _first(s: BattleSim, key: String, side := 0) -> SimUnit:
	for u in s.units:
		if u.key == key and u.side == side:
			return u
	return null


func test_the_rock_thrower_block() -> void:
	var r: Dictionary = GameData.UNITS.rock_thrower
	T.eq([r.cls, r.engine, r.breaks_walls], ["siege", true, true], "a wall-breaking siege engine")
	T.ok(r.reach >= GameData.RANGED_REACH, "it shoots like the Mangonel (so _engine_mark marks it)")
	T.ok(r.reach > GameData.UNITS.tower.reach, "out of a tower's reach (it never shoots troops)")
	T.ok(r.has("splash") and r.splash.radius > 0.0 and r.splash.dmg > 0.0, "it splashes")
	T.eq(r.recruit, { building = "stone_pit", level = 1 }, "the stone pit hires it")
	T.ok("rock_thrower" in GameData.FACTIONS.beasts.recruits.back(), "the Beasts hire it")
	T.ok(r.radius * 2.0 <= BattleSim.CELL, "fits the crowd grid")


## A rock thrower alone breaks a level 1 wall section, its march included, and each blow is a `rock` event for the view.
func test_rock_breaks_a_wall_section() -> void:
	var s := _siege({ rock_thrower = 1 })
	var rt := _first(s, "rock_thrower")
	var on_section := 0
	var rocks := 0
	while s.time < 500.0 and s.breaches.is_empty():
		s.step()
		for e in s.events:
			if e.kind == "rock":
				rocks += 1
			elif e.kind == "hit" and e.attacker == rt.id and s.units[e.target].key == "section":
				on_section += 1
	print("ROCK_SECTION level=1 s=%.1f rocks=%d" % [s.time, rocks])
	T.ok(on_section > 0, "the rock thrower shot a wall section (%d blows)" % on_section)
	T.ok(rocks > 0, "a rock event for the view (%d)" % rocks)
	T.ok(not s.breaches.is_empty(), "a section broke within 500 s")


## The splash drops the men standing on the wall-top near where the boulder lands.
func test_splash_hurts_men_on_the_wall() -> void:
	var s := _siege({ rock_thrower = 1 }, { archer = 6 })
	s.sides[1].controller = "human" # holds where it is put
	var rt := _first(s, "rock_thrower")
	var sec := s._engine_mark(rt)
	var r := s.section_rects[s.sections.find(sec)]
	var ids: Array[int] = []
	for u in s.alive(1):
		ids.append(u.id)
	T.ok(
		s.deploy_line(1, ids, r.get_center() + Vector2(0, -2), r.get_center() + Vector2(0, 2)),
		"archers put on the section",
	)
	var men: Array[SimUnit] = []
	for u in s.alive(1):
		if u.on_wall and r.has_point(u.pos):
			men.append(u)
	T.ok(not men.is_empty(), "archers stand on the section")
	var hp := { }
	for u in men:
		hp[u.id] = u.hp
	var rock := false
	while s.time < 500.0 and not rock:
		s.step()
		for e in s.events:
			if e.kind == "rock" and e.by == rt.id:
				rock = true
	T.ok(rock, "a boulder landed")
	var hurt := 0
	for u in men:
		if u.dead or u.hp < hp[u.id]:
			hurt += 1
	T.ok(hurt > 0, "%d of %d men on the wall hurt by the splash" % [hurt, men.size()])


## The splash hurts every man of either side near the landing point: friendly fire is part of it.
func test_splash_hits_both_sides() -> void:
	var s := _siege({ rock_thrower = 1 }, { recruit = 1 })
	var rt := _first(s, "rock_thrower")
	var sec := s._engine_mark(rt)
	var foe := _first(s, "recruit", 1)
	var own := s.spawn("brute", 0, Vector2(1.0, 1.0))
	own.pos = sec.pos + Vector2(-5.0, 0.0) # just outside the wall, within splash.radius of the mark
	foe.pos = sec.pos + Vector2(-5.0, 1.0)
	s._build_grids()
	var hp_foe := foe.hp
	var hp_own := own.hp
	s._hit(rt, sec)
	T.ok(foe.hp < hp_foe, "a foe man near the landing point is hurt")
	T.ok(own.hp < hp_own, "an own man there is hurt too (friendly fire)")
	var rocks := 0
	for e in s.events:
		rocks += 1 if e.kind == "rock" else 0
	T.eq(rocks, 1, "one rock event")


## Review Focus 4: the thrower's own band at range is never hit.
func test_splash_spares_the_thrower() -> void:
	var s := _siege({ rock_thrower = 1 })
	var rt := _first(s, "rock_thrower")
	var sec := s._engine_mark(rt)
	var mate := s.spawn("brute", 0, rt.pos + Vector2(2.0, 0.0)) # the thrower's own band beside it
	s._build_grids()
	var hp_mate := mate.hp
	var hp_rt := rt.hp
	s._hit(rt, sec)
	T.eq(mate.hp, hp_mate, "the thrower's own band beside it is spared at range")
	T.eq(rt.hp, hp_rt, "the thrower itself is spared")
	T.ok(
		rt.pos.distance_to(sec.pos) > GameData.UNITS.rock_thrower.splash.radius,
		"the mark is well out of splash range (%.1f m)" % rt.pos.distance_to(sec.pos),
	)


## A Colossus alone batters a level 1 gate in about the time one ram does (150 to 210 s, test_siege_class).
func test_colossus_breaks_the_gate() -> void:
	var s := _siege({ colossus = 1 })
	while not s.gate.dead and s.time < 500.0:
		s.step()
	print("COLOSSUS_GATE level=1 s=%.1f" % s.time)
	T.ok(s.gate.dead, "broken")
	T.ok(s.time >= 150.0 and s.time <= 215.0, "in %.1f s (about the ram's 150 to 210)" % s.time)


## Review Focus 5: auto-resolve counts the rock thrower like the Mangonel (it breaks a way in and the towers), never twice as a ram.
func test_auto_resolve_counts_the_rock_thrower() -> void:
	T.eq(AutoResolve._mangonels({ rock_thrower = 1 }), 1, "counts as a shooter (Mangonel) for the wall")
	T.eq(AutoResolve._rams({ rock_thrower = 1 }), 0, "not as a ram for the gate")
	T.eq(AutoResolve._rams({ ram = 2 }), 2, "a ram still counts")
	var st := BattleSetup.new()
	st.sides = [
		{ faction = "beasts", controller = "ai", hero = "", units = { brute = 100 }, at = Vector2.ZERO },
		{ faction = "humans", controller = "ai", hero = "", units = { archer = 100 }, at = Vector2.ZERO },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, CampaignData.BUILDINGS.wall.gate_hp[1], 0)
	var base := AutoResolve.side_strength(st, 1)
	st.sides[0].units = { brute = 100, rock_thrower = 1 }
	var one := AutoResolve.side_strength(st, 1)
	T.ok(one < base, "a rock thrower lowers the counted wall")
	st.sides[0].units = { brute = 100, mangonel = 1 }
	var mag := AutoResolve.side_strength(st, 1)
	T.near(one, mag, 0.001, "counts exactly like a Mangonel")


func test_sim_deterministic_with_rocks() -> void:
	var h: Array[int] = []
	for run in 2:
		var s := _siege({ rock_thrower = 2, brute = 20 }, { archer = 10, spearman = 20 })
		while s.time < 150.0 and not s.over():
			s.step()
		h.append(s.state_hash())
	T.eq(h[0], h[1], "the same state_hash")
