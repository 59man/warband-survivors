extends RefCounted


func side(controller: String, units: Dictionary, at: Vector2, hero := "") -> Dictionary:
	return { faction = "humans", controller = controller, hero = hero, units = units, at = at }


func battle(sides: Array) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 11
	for d: Dictionary in sides:
		st.sides.append(d)
	return BattleSim.new(st)


## Side 0 human, 12 spearmen around (40, 50), no hero; side 1 empty.
func army_only() -> BattleSim:
	return battle(
		[side("human", { spearman = 12 }, Vector2(40, 50)), side("ai", { }, Vector2(140, 50))]
	)


## Side 0 human with spearmen, archers and riders; side 1 computer, 4 ghouls far away. `waves`: a wave far in the
## future makes it a wave battle, where the computer charges at once (a field battle plays SideAI._field instead).
func mixed_army_vs_far_enemy(waves := false) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 11
	st.sides.append(side("human", { spearman = 12, archer = 6, rider = 4 }, Vector2(40, 50)))
	st.sides.append(side("ai", { swarm = 4 }, Vector2(150, 50)))
	if waves:
		st.waves.append({ side = 1, at_time = 1000.0, units = { swarm = 1 }, from_angle = 0.0 })
	return BattleSim.new(st)


## Side 0 human with a hero, 12 spearmen and 6 archers at (40, 50); side 1 computer, 4 ghouls at enemy_x.
func army_with_hero(enemy_x := 150.0) -> BattleSim:
	return battle(
		[
			side("human", { spearman = 12, archer = 6 }, Vector2(40, 50), "hero"),
			side("ai", { swarm = 4 }, Vector2(enemy_x, 50)),
		]
	)


func army_with_hero_facing_enemy_at_right() -> BattleSim:
	return army_with_hero(100.0)


func run(s: BattleSim, steps: int) -> void:
	for i in steps:
		s.step()


func avg_x(s: BattleSim, cls: String) -> float:
	var sum := 0.0
	var n := 0
	for u in s.alive(0):
		if u.cls == cls:
			sum += u.pos.x
			n += 1
	return sum / n


func test_hold_keeps_units_at_point(): # 12 spearmen, hold at (40, 30), no enemies, 10 s
	var s := army_only()
	s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(40, 30))
	run(s, 300)
	for u in s.alive(0):
		if u.cls == "inf":
			T.ok(u.pos.distance_to(Vector2(40, 30)) < 10.0, "near anchor")


func test_hold_point_outside_arena_is_clamped():
	var s := army_only()
	s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(-500, 9999))
	run(s, 600)
	var anchor: Vector2 = s.anchor_of(0, "inf")
	T.ok(s.arena.has_point(anchor), "stored anchor inside the arena")
	T.eq(
		anchor,
		Vector2(GameData.HOLD_MARGIN, s.arena.end.y - GameData.HOLD_MARGIN),
		"anchor moved to the nearest allowed place",
	)
	var sum := Vector2.ZERO
	var n := 0
	for u in s.alive(0):
		T.ok(s.arena.has_point(u.pos), "inside")
		sum += u.pos
		n += 1
	T.near((sum / n).distance_to(anchor), 0.0, 2.0, "group centre at the clamped anchor")


func test_orders_are_per_group():
	var s := mixed_army_vs_far_enemy()
	s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(30, 50))
	s.give_order(0, "cav", BattleSim.Order.CHARGE)
	run(s, 150)
	T.ok(avg_x(s, "cav") > avg_x(s, "inf") + 15.0, "cavalry went, infantry stayed")


func test_all_targets_every_group():
	var s := mixed_army_vs_far_enemy()
	s.give_order(0, "all", BattleSim.Order.CHARGE)
	for g in ["inf", "rng", "cav"]:
		T.eq(s.order_of(0, g), BattleSim.Order.CHARGE, g)


func test_follow_moves_with_hero():
	var s := army_with_hero()
	s.set_hero_move(0, Vector2.RIGHT)
	run(s, 150) # 5 s
	T.ok(avg_x(s, "inf") > 40.0 + 25.0, "infantry kept up")


func test_follow_without_hero_holds(): # side has hero = ""
	var s := army_only()
	var before := avg_x(s, "inf")
	s.give_order(0, "inf", BattleSim.Order.FOLLOW)
	run(s, 150)
	T.near(avg_x(s, "inf"), before, 3.0, "stayed put")


func test_order_to_empty_group_is_harmless():
	var s := army_only() # no cavalry in it
	var before: int = s.order_of(0, "cav")
	s.give_order(0, "cav", BattleSim.Order.CHARGE)
	s.halt(0, "cav")
	run(s, 30)
	T.eq(s.group_count(0, "cav"), 0, "still empty, no error")
	T.eq(s.order_of(0, "cav"), before, "empty group's order unchanged")


func test_infantry_in_front_of_ranged_when_following():
	var s := army_with_hero_facing_enemy_at_right()
	run(s, 90)
	T.ok(avg_x(s, "inf") > avg_x(s, "rng"), "infantry between enemy and archers")


func test_war_cry():
	var s := army_with_hero()
	T.ok(s.use_ability(0), "first use")
	T.ok(not s.use_ability(0), "not ready again")
	T.ok(s.alive(0)[1].fx.get("war_cry", 0.0) > 4.9, "buffed")


func test_war_cry_without_hero():
	T.ok(not army_only().use_ability(0), "no hero, no cry")


func test_ai_side_attacks():
	var s := mixed_army_vs_far_enemy(true) # side 1 controller "ai", a wave battle
	run(s, 60)
	T.eq(s.order_of(1, "inf"), BattleSim.Order.CHARGE, "ai ordered charge")


## Side 0 human with `a` spearman, side 1 human (so it holds) with one ghoul `dx` metres to the right.
func spearman_holding_vs_ghoul(dx: float) -> BattleSim:
	return battle(
		[
			side("human", { spearman = 1 }, Vector2(40, 50)),
			side("human", { swarm = 1 }, Vector2(40 + dx, 50)),
		]
	)


func test_hero_dies_while_following_groups_hold():
	var s := army_with_hero()
	run(s, 30)
	s.sides[0].hero.dead = true
	var before := avg_x(s, "inf")
	run(s, 90)
	T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "infantry holds")
	T.eq(s.order_of(0, "rng"), BattleSim.Order.HOLD, "archers hold")
	T.near(avg_x(s, "inf"), before, 3.0, "infantry stayed where it was")


func test_ai_side_orders_charge_after_one_step():
	var s := mixed_army_vs_far_enemy(true)
	s.step()
	for g in ["inf", "rng", "cav"]:
		if s.group_count(1, g) > 0:
			T.eq(s.order_of(1, g), BattleSim.Order.CHARGE, "ai " + g)
	T.ok(s.order_of(0, "inf") != BattleSim.Order.CHARGE, "human side not ordered by the ai")


func test_ai_wave_units_charge_at_once(): # side 1 has no cavalry until a wave brings it, mid-second
	var st := BattleSetup.new()
	st.seed = 5
	st.sides.append(side("human", { spearman = 12 }, Vector2(40, 50)))
	st.sides.append(side("ai", { swarm = 2 }, Vector2(140, 50)))
	st.waves.append({ side = 1, at_time = 1.4, units = { charger = 4 }, from_angle = 0.0 })
	var s := BattleSim.new(st)
	var steps := 0
	while s.units.size() < 15 and steps < 100:
		s.step()
		steps += 1
	T.eq(s.group_count(1, "cav"), 4, "wave spawned")
	T.eq(s.order_of(1, "cav"), BattleSim.Order.CHARGE, "ordered in the step it spawned")
	var x0 := 0.0
	for u in s.alive(1):
		if u.cls == "cav":
			x0 += u.pos.x
	run(s, 15)
	var x1 := 0.0
	for u in s.alive(1):
		if u.cls == "cav":
			x1 += u.pos.x
	T.ok(x1 < x0 - 4.0 * 3.0, "cavalry moved towards the enemy (left) at once")


func test_hold_ignores_far_enemy():
	var s := spearman_holding_vs_ghoul(20.0)
	var u := s.units[0]
	var g := s.units[1]
	var p0 := u.pos
	run(s, 150)
	T.ok(u.pos.distance_to(p0) < 0.5, "stayed on its slot")
	T.eq(g.hp, g.max_hp, "far enemy untouched")


## Phase E Task 3 (Ruling 5): a man in ranks strikes only within his reach + SLOT_SLACK of his slot; he no longer walks out
## to a foe within HOLD_ENGAGE (was test_hold_engages_near_enemy_then_returns, a ghoul 6 m off engaged and killed).
func test_hold_keeps_its_slot_by_a_near_enemy():
	var s := spearman_holding_vs_ghoul(6.0)
	var u := s.units[0]
	var g := s.units[1]
	var p0 := u.pos
	run(s, 30 * 10)
	T.eq(g.hp, g.max_hp, "a foe 6 m off is not struck")
	T.ok(u.pos.distance_to(p0) < 0.5, "he keeps his slot")


func scripted_battle_hash() -> int:
	var s := battle(
		[
			side("human", { spearman = 12, archer = 6, rider = 4 }, Vector2(50, 50), "hero"),
			side("ai", { swarm = 20, charger = 4 }, Vector2(110, 50)),
		]
	)
	for i in 600:
		if i == 20:
			s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(70, 40))
		if i == 40:
			s.set_hero_move(0, Vector2(1, 0.5))
		if i == 60:
			s.use_ability(0)
		if i == 200:
			s.give_order(0, "all", BattleSim.Order.FOLLOW)
		s.step()
	return s.state_hash()


func test_orders_ai_hero_and_war_cry_are_deterministic():
	T.eq(scripted_battle_hash(), scripted_battle_hash(), "same seed, same state")


func test_spawned_unit_slot_is_its_position():
	var s := army_only()
	var u := s.spawn("spearman", 0, Vector2(70, 20))
	T.eq(u.slot, u.pos, "slot starts at the unit's position, never (0, 0)")


func test_idle_hold_units_face_the_band():
	var s := army_only() # side 1 empty: nothing to fight
	for way: Vector2 in [Vector2.UP, Vector2.DOWN]:
		s.order_units(0, s.group_ids(0, "inf"), BattleSim.Order.HOLD, Vector2(40, 30), way)
		run(s, 150) # long enough to walk to the slots
		var n := 0
		for u in s.alive(0):
			if u.pos.distance_to(u.slot) <= GameData.SLOT_TOLERANCE:
				n += 1
				T.near(u.facing.distance_to(way), 0.0, 0.01, "faces the band's way %s, got %s" % [way, u.facing])
		T.ok(n >= 6, "most of the band stands at its slots: %d" % n)


func test_follow_units_face_the_formation():
	var s := army_with_hero() # no enemy near: the follow formation faces side.facing
	run(s, 90)
	var n := 0
	for u in s.alive(0):
		if u != s.sides[0].hero and u.cls == "inf" and u.pos.distance_to(u.slot) <= GameData.SLOT_TOLERANCE:
			n += 1
			T.near(u.facing.distance_to(s.sides[0].facing), 0.0, 0.01, "faces the formation")
	T.ok(n > 0, "some infantry stands at its slot: %d" % n)


func test_hit_event_carries_the_side():
	var s := spearman_holding_vs_ghoul(1.0)
	var seen := []
	for i in 120:
		s.step()
		for e: Dictionary in s.events:
			if e.kind == "hit":
				seen.append(e)
	T.ok(not seen.is_empty(), "somebody hit somebody")
	for e: Dictionary in seen:
		T.ok(e.has("side") and e.side in [Combat.FRONT, Combat.FLANK, Combat.REAR], "hit has a side: %s" % e)


func test_flank_hit_is_reported_and_hurts_more():
	var s := battle(
		[side("human", { spearman = 1 }, Vector2(40, 50)), side("human", { swarm = 1 }, Vector2(40, 52))]
	)
	var sp := s.units[0]
	var g := s.units[1]
	sp.pos = Vector2(40, 50)
	g.pos = Vector2(40, 51.5) # beside the spearman, which faces +x
	sp.facing = Vector2.RIGHT
	sp.hp = 1e6
	sp.max_hp = 1e6
	g.hp = 1e6
	g.max_hp = 1e6
	g.cooldown = 0.0
	var hp0 := sp.hp
	s._hit(g, sp)
	var e: Dictionary = s.events.back()
	T.eq(e.side, Combat.FLANK, "event side")
	T.near(hp0 - sp.hp, g.dmg * Combat.hit_multiplier(g, sp) * GameData.FLANK_DMG, 0.001, "flank damage")
