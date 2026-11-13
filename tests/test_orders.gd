extends RefCounted

func side(controller: String, units: Dictionary, at: Vector2, hero := "") -> Dictionary:
	return {faction = "humans", controller = controller, hero = hero, units = units, at = at}

func battle(sides: Array) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 11
	for d: Dictionary in sides:
		st.sides.append(d)
	return BattleSim.new(st)

## Side 0 human, 12 spearmen around (40, 50), no hero; side 1 empty.
func army_only() -> BattleSim:
	return battle([side("human", {spearman = 12}, Vector2(40, 50)), side("ai", {}, Vector2(140, 50))])

## Side 0 human with spearmen, archers and riders; side 1 computer, 4 ghouls far away.
func mixed_army_vs_far_enemy() -> BattleSim:
	return battle([side("human", {spearman = 12, archer = 6, rider = 4}, Vector2(40, 50)), side("ai", {swarm = 4}, Vector2(150, 50))])

## Side 0 human with a hero, 12 spearmen and 6 archers at (40, 50); side 1 computer, 4 ghouls at enemy_x.
func army_with_hero(enemy_x := 150.0) -> BattleSim:
	return battle([side("human", {spearman = 12, archer = 6}, Vector2(40, 50), "hero"), side("ai", {swarm = 4}, Vector2(enemy_x, 50))])

func army_with_hero_facing_enemy_at_right() -> BattleSim:
	return army_with_hero(100.0)

func run(s: BattleSim, steps: int) -> void:
	for i in steps:
		s.step()

func avg_x(s: BattleSim, cls: String) -> float:
	var sum := 0.0; var n := 0
	for u in s.alive(0):
		if u.cls == cls:
			sum += u.pos.x; n += 1
	return sum / n

func test_hold_keeps_units_at_point():      # 12 spearmen, hold at (40, 30), no enemies, 10 s
	var s := army_only(); s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(40, 30)); run(s, 300)
	for u in s.alive(0):
		if u.cls == "inf": T.ok(u.pos.distance_to(Vector2(40, 30)) < 10.0, "near anchor")
func test_hold_point_outside_arena_is_clamped():
	var s := army_only(); s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(-500, 9999)); run(s, 600)
	for u in s.alive(0): T.ok(s.arena.has_point(u.pos), "inside")
func test_orders_are_per_group():
	var s := mixed_army_vs_far_enemy()
	s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(30, 50)); s.give_order(0, "cav", BattleSim.Order.CHARGE)
	run(s, 150)
	T.ok(avg_x(s, "cav") > avg_x(s, "inf") + 15.0, "cavalry went, infantry stayed")
func test_all_targets_every_group():
	var s := mixed_army_vs_far_enemy(); s.give_order(0, "all", BattleSim.Order.CHARGE)
	for g in ["inf", "rng", "cav"]: T.eq(s.sides[0].orders[g], BattleSim.Order.CHARGE, g)
func test_follow_moves_with_hero():
	var s := army_with_hero(); s.set_hero_move(0, Vector2.RIGHT); run(s, 150)   # 5 s
	T.ok(avg_x(s, "inf") > 40.0 + 25.0, "infantry kept up")
func test_follow_without_hero_holds():      # side has hero = ""
	var s := army_only(); var before := avg_x(s, "inf")
	s.give_order(0, "inf", BattleSim.Order.FOLLOW); run(s, 150)
	T.near(avg_x(s, "inf"), before, 3.0, "stayed put")
func test_order_to_empty_group_is_harmless():
	var s := army_only()                        # no cavalry in it
	s.give_order(0, "cav", BattleSim.Order.CHARGE); s.halt(0, "cav"); run(s, 30)
	T.eq(s.group_count(0, "cav"), 0, "still empty, no error")
func test_infantry_in_front_of_ranged_when_following():
	var s := army_with_hero_facing_enemy_at_right(); run(s, 90)
	T.ok(avg_x(s, "inf") > avg_x(s, "rng"), "infantry between enemy and archers")
func test_war_cry():
	var s := army_with_hero(); T.ok(s.use_ability(0), "first use")
	T.ok(not s.use_ability(0), "not ready again"); T.ok(s.alive(0)[1].buff_time > 4.9, "buffed")
func test_war_cry_without_hero():
	T.ok(not army_only().use_ability(0), "no hero, no cry")
func test_ai_side_attacks():
	var s := mixed_army_vs_far_enemy()          # side 1 controller "ai"
	run(s, 60); T.eq(s.sides[1].orders["inf"], BattleSim.Order.CHARGE, "ai ordered charge")
