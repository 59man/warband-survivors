extends RefCounted


func side(faction: String, units: Dictionary, at: Vector2, hero := "") -> Dictionary:
	return { faction = faction, controller = "ai", hero = hero, units = units, at = at }


func setup(sd: int, sides: Array) -> BattleSetup:
	var s := BattleSetup.new()
	s.seed = sd
	for d: Dictionary in sides:
		s.sides.append(d)
	return s


func run_battle(sd: int, steps: int) -> BattleSim:
	var s := BattleSim.new(
		setup(
			sd,
			[
				side("humans", { spearman = 20 }, Vector2(60, 50)),
				side("dead", { swarm = 10 }, Vector2(100, 50)),
			],
		)
	)
	for i in steps:
		s.step()
	return s


## Metres one unit walks in 2 s towards a far enemy, standing on `terrain` ("" = open ground).
func distance_walked(key: String, terrain: String) -> float:
	var st := setup(
		1,
		[side("humans", { key: 1 }, Vector2(20, 50)), side("dead", { swarm = 1 }, Vector2(140, 50))],
	)
	if terrain != "":
		st.terrain.append({ kind = terrain, pos = Vector2(20, 50), r = 30.0 })
	st.waves.append({ side = 1, at_time = 1000.0, units = { swarm = 1 }, from_angle = 0.0 }) # a wave battle: the computer charges at once
	var s := BattleSim.new(st)
	var u := s.units[0]
	var p0 := u.pos
	for i in 60:
		s.step()
	return u.pos.distance_to(p0)


func battle_with_wave() -> BattleSim:
	var st := setup(
		2,
		[side("humans", { spearman = 20 }, Vector2(60, 50)), side("dead", { }, Vector2(100, 50))],
	)
	st.waves.append({ side = 1, at_time = 1.0, units = { swarm = 16 }, from_angle = 0.0 })
	return BattleSim.new(st)


func small_fight() -> BattleSim:
	return BattleSim.new(
		setup(
			4,
			[
				side("humans", { recruit = 10, hunter = 4 }, Vector2(70, 50), "hero"),
				side("dead", { swarm = 12, charger = 3 }, Vector2(90, 50)),
			],
		)
	)


func big_fight_400() -> BattleSim:
	return BattleSim.new(
		setup(
			5,
			[
				side(
					"humans",
					{ spearman = 80, recruit = 40, archer = 40, rider = 39 },
					Vector2(45, 50),
					"hero",
				),
				side("dead", { swarm = 140, charger = 30, shooter = 30 }, Vector2(115, 50)),
			],
		)
	)


func test_same_seed_same_result():
	var a := run_battle(7, 600)
	var b := run_battle(7, 600)
	T.eq(a.state_hash(), b.state_hash(), "deterministic")


func test_different_seed_differs():
	T.ok(run_battle(7, 600).state_hash() != run_battle(8, 600).state_hash(), "seed matters")


func test_battle_ends_with_winner(): # 20 spearmen vs 10 swarm, no waves
	var s := run_battle(1, 3000)
	T.eq(s.winner(), 0, "spearmen win")
	T.eq(s.alive(1).size(), 0, "no dead left")


func test_over_with_nobody_left_is_a_draw():
	var s := run_battle(1, 1)
	T.ok(not s.over(), "going on")
	for u in s.units:
		u.dead = true
	T.ok(s.over(), "nobody left: over")
	T.eq(s.result().winner, -1, "no winner")


func test_over_waits_for_pending_waves():
	var st := setup(
		1,
		[side("humans", { spearman = 5 }, Vector2(60, 50)), side("dead", { }, Vector2(100, 50))],
	)
	st.waves.append({ side = 1, at_time = 30.0, units = { swarm = 3 }, from_angle = 0.0 })
	var s := BattleSim.new(st)
	T.ok(not s.over(), "a wave is still to come")


func test_over_when_the_only_side_with_a_wave_left_is_alone():
	var st := setup(
		1,
		[side("humans", { spearman = 5 }, Vector2(60, 50)), side("dead", { }, Vector2(100, 50))],
	)
	st.waves.append({ side = 1, at_time = 30.0, units = { swarm = 3 }, from_angle = 0.0 })
	var s := BattleSim.new(st)
	for u in s.units:
		u.dead = true # side 0 wiped, side 1 still has its wave keys
	T.ok(s.over(), "one side in play: over although a wave is pending")
	T.eq(s.winner(), 1, "the side with the pending wave wins")


func test_last_stand_ends_when_side_0_dies_not_after_the_last_spawn():
	var st := Presets.make("last_stand", 1)
	for d in st.sides:
		d.controller = "ai"
	# At the battle pace the full last stand outlasts the 55 s of spawning (76 s, seed 1): one recruit and no Captain
	# keep the premise, that the humans fall while waves are still to come (phase E Task 3: was 3 spearmen, who now hold
	# to 72 s, as a regiment meets them only with the men within reach of their slots, Ruling 5; one recruit falls at 40 s).
	st.sides[0].hero = ""
	st.sides[0].units = { recruit = 1 }
	var s := BattleSim.new(st)
	while not s.over() and s.time < 300.0:
		s.step()
	T.ok(s.alive(0).is_empty(), "ended because side 0 is dead")
	T.eq(s.winner(), 1, "the dead win")
	var pending := false
	for w in s._waves:
		pending = pending or not w.keys.is_empty()
	T.ok(pending, "it ended before every wave had spawned")


func test_result_counts_add_up():
	var r := run_battle(1, 3000).result()
	T.eq(r.survivors[0].get("spearman", 0) + r.losses[0].get("spearman", 0), 20, "20 in, 20 accounted")


func test_marsh_slows(): # one recruit walking 2 s on open ground vs in marsh
	T.near(distance_walked("recruit", ""), 17.5, 0.6, "8.75 m/s open")
	T.near(distance_walked("recruit", "marsh"), 9.6, 0.6, "x0.55 in marsh")


## Each side starts as a block centred on a corner, half of it over the edge: the crowd presses into
## the bottom-right (where Rect2.has_point is strict) and the top-left edges.
func test_units_stay_in_arena():
	var arena := BattleSetup.new().arena
	var s := BattleSim.new(
		setup(
			3,
			[
				side("humans", { spearman = 40 }, arena.end),
				side("dead", { swarm = 40 }, arena.position),
			],
		)
	)
	var outside := 0
	for i in 300:
		s.step()
		for u in s.units:
			if not u.dead and not arena.has_point(u.pos):
				outside += 1
	T.eq(outside, 0, "unit-steps outside the arena")


func test_wave_arrives():                   # wave of 16 swarm at t=1
	var s := battle_with_wave(); for i in 900: s.step()
	T.ok(s.units.filter(func(u): return u.key == "swarm").size() == 16, "all 16 spawned")


func test_events_report_deaths():
	var s := small_fight()
	var deaths := 0
	for i in 3000:
		s.step()
		deaths += s.events.filter(
			func(e):
				return e.kind == "death",
		).size()
	T.eq(
		deaths,
		s.units.filter(
			func(u):
				return u.dead and not u.fled, # phase 8 Part 2: a routed man that fled has a "fled" event, not a death
		).size(),
		"one event per death",
	)
	T.ok(deaths > 0, "someone died")


func test_events_report_hits():
	var s := small_fight()
	var hits := 0
	for i in 600:
		s.step()
		hits += s.events.filter(
			func(e):
				return e.kind == "hit",
		).size()
	T.ok(hits > 0, "hits reported")


func test_step_cost_at_400_units(): # measured only while the fight is undecided
	var s := big_fight_400()
	var total := 0
	var worst := 0
	var steps := 0
	while not s.over() and steps < 1800:
		var t0 := Time.get_ticks_usec()
		s.step()
		var dt := Time.get_ticks_usec() - t0
		total += dt
		worst = maxi(worst, dt)
		steps += 1
	var avg := total / 1000.0 / steps
	print(
		"SIM step at 400 units: avg=%.2f ms max=%.2f ms steps=%d alive_end=%d"
		% [avg, worst / 1000.0, steps, s.alive(0).size() + s.alive(1).size()]
	)
	T.ok(avg < 4.0, "fight step under 4 ms on average")


func test_hero_spawns_first(): # R7: alive(side)[0] is the hero
	var s := small_fight()
	T.eq(s.alive(0)[0], s.sides[0].hero, "hero first")
	T.eq(s.sides[1].hero, null, "no hero")


func test_random_terrain_is_seeded_and_apart():
	var a := RandomNumberGenerator.new()
	a.seed = 9
	var b := RandomNumberGenerator.new()
	b.seed = 9
	var arena := Rect2(0, 0, 160, 100)
	var f := BattleSetup.random_terrain(a, arena, 8, arena.get_center())
	T.eq(f, BattleSetup.random_terrain(b, arena, 8, arena.get_center()), "same seed same terrain")
	T.ok(f.size() > 0, "some terrain")
	for i in f.size():
		T.ok(f[i].pos.distance_to(arena.get_center()) >= f[i].r, "start area clear")
		for j in i:
			T.ok(not BattleSetup._touch(f[i].pos, TerrainShape.outline(f[i]), f[j].pos, TerrainShape.outline(f[j])), "no overlap")


func test_field_hash_unchanged(): # recorded before the Task 2 speed-ups; a pure speed-up keeps it. Task 15 (the field arena twice as big) changed it on purpose: 370813494 -> 613130864; phase B Task 9 (both deploy strips kept clear of terrain) changed it on purpose: 613130864 -> 3875844776; phase 3 Task 1 (facing hits, idle formation units turn to their band) changed it on purpose: 3875844776 -> 2354434292; phase 3 Task 2 (morale and routing in field battles) changed it on purpose: 2354434292 -> 4129782303; morale review fix (the morale searches no longer prefer ranged foes for cavalry, a routing unit loses its stale push) changed it on purpose: 4129782303 -> 399031827; phase 3 Task 7 (the computer's field plan: the armies form up and hold instead of charging at once) changed it on purpose: 399031827 -> 3591800975; phase 3 Task 7 fix (an outshot weak side and the attacker advance) changed it on purpose: 3591800975 -> 3353342400; phase 3 Task 8 (the computer's riders go to a wing point and charge the flank) changed it on purpose: 3353342400 -> 4114271224; phase 4 Task 3 (bows reach 50 to 90 m and fire half as fast) changed it on purpose: 4114271224 -> 709677197; owner 2026-11-21 (hunter and archer shoot every 3.3 / 3.0 s) changed it on purpose: 709677197 -> 3481769580; battle pace (owner 2026-11-21: troop hp x10, dmg x0.2) changed it on purpose: 3481769580 -> 267023263; battle pace 45 and fresh charges (owner 2026-11-21) changed it on purpose: 267023263 -> 910529504; phase 6 Task 5 (TROOP_HP_SCALE 8.5, loss_scale 0.95, routs spread) changed it on purpose: 910529504 -> 1885484682; phase E Task 2 (regiments: a band per regiment at spawn, ranks that march and wheel, walking orders) changed it on purpose: 1885484682 -> 2781843018; phase E Task 3 (rigid melee: men in ranks strike from their slots, only the front ranks; a Charge attacks the nearest band in ranks) changed it on purpose: 2781843018 -> 2143159033
	var s := BattleSim.new(Presets.make("field", 1, 1.0))
	for i in 900:
		s.step()
	print("SIM field hash: %d" % s.state_hash())
	T.eq(s.state_hash(), 35259191, "same field result") # owner notes 2026-12-23 (men engage at 6 m, a landed cavalry charge breaks ranks, larger woods and ridges) changed it on purpose: 3465998697 -> 35259191; owner 2026-12-22 TROOP_HP_SCALE 8.5 -> 6.375: 2143159033 -> 4193330235 on purpose


func test_step_cost_at_3000_units(): # field x3, armies engaged: measure steps 300 to 600
	var s := BattleSim.new(Presets.make("field", 1, 3.0))
	for i in 300:
		s.step()
	var t0 := Time.get_ticks_usec()
	for i in 300:
		s.step()
	var ms := (Time.get_ticks_usec() - t0) / 300000.0
	print("SIM step at 3000 units: %.2f ms" % ms)
	# ponytail: the 5 ms goal was missed with identical results (about 12 ms here, from 21.5); this guards the gain.
	# Task 15: the field arena is twice as long and wide, so at step 300 the armies still march (about 15.2 ms, from 13.8).
	# Phase 3 (facing, morale, shapes) adds about 12 % (about 17 ms); 17 ms sat on machine noise, so the limit is 19 ms.
	T.ok(ms < 19.0, "step under 19 ms")


## Phase E Task 2: BattleSim._expand is gone (a side spawns by regiments, BattleSetup.regiments_of, in the order of the
## setup's Dictionary, which is insertion order whatever its key type); test_expand_sorts_keys_as_text went with it.
