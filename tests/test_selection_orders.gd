extends RefCounted
## Orders addressed to a selection of units: bands (phase 1, Task 5).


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


## Phase E Task 2: side 0 human, 12 spearmen at (40, 50) as two regiments of 6 (ids 0 to 5 and 6 to 11), no hero.
func two_regiments() -> BattleSim:
	var regs := [{ key = "spearman", men = 6, id = 1 }, { key = "spearman", men = 6, id = 2 }]
	var d := side("human", { spearman = 12 }, Vector2(40, 50))
	d.regiments = regs
	return battle([d, side("ai", { }, Vector2(140, 50))])


## Side 0 human with spearmen, archers and riders; side 1 computer, 4 ghouls far away.
func mixed_army_vs_far_enemy() -> BattleSim:
	return battle(
		[
			side("human", { spearman = 12, archer = 6, rider = 4 }, Vector2(40, 50)),
			side("ai", { swarm = 4 }, Vector2(150, 50)),
		]
	)


## Side 0 human with a hero, 12 spearmen and 6 archers at (40, 50); side 1 computer, 4 ghouls far away.
func army_with_hero() -> BattleSim:
	return battle(
		[
			side("human", { spearman = 12, archer = 6 }, Vector2(40, 50), "hero"),
			side("ai", { swarm = 4 }, Vector2(150, 50)),
		]
	)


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


func test_order_units_moves_only_those(): # two regiments of 6 at (40, 50): an order moves its regiment, not the other
	var s := two_regiments()
	var ids := s.group_ids(0, "inf").slice(0, 6)
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(40, 20))
	run(s, 300)
	for u in s.alive(0): # no hero: the rest halt where they stand, a block of 6 just beside (40, 50)
		var home := Vector2(40, 20) if u.id in ids else Vector2(40, 50)
		T.ok(u.pos.distance_to(home) < (8.0 if u.id in ids else 10.0), "unit %d" % u.id)


func test_group_order_reported_per_group():
	var s := mixed_army_vs_far_enemy()
	s.give_order(0, "inf", BattleSim.Order.HOLD, Vector2(30, 50))
	T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "inf")
	T.eq(s.order_of(0, "rng"), BattleSim.Order.FOLLOW, "rng")


func test_split_group_reports_mixed():
	var s := two_regiments()
	s.order_units(0, s.group_ids(0, "inf").slice(0, 4), BattleSim.Order.CHARGE)
	T.eq(s.order_of(0, "inf"), -1, "mixed")


func test_band_is_its_regiment(): # phase E Task 2: a band is a regiment, an order neither splits nor merges it
	var s := two_regiments()
	var ids := s.group_ids(0, "inf").slice(0, 5)
	s.order_units(0, ids, BattleSim.Order.HOLD, Vector2(40, 30))
	T.eq(s.band_ids(0, ids[2]), s.group_ids(0, "inf").slice(0, 6), "one clicked, his whole regiment back")
	T.eq(s.band_ids(0, 11).size(), 6, "the other regiment")


func test_mixed_selection_holds_as_army(): # enemy to the east: infantry stands east of the archers
	var s := mixed_army_vs_far_enemy()
	s.order_units(0, s.group_ids(0, "all"), BattleSim.Order.HOLD, Vector2(60, 50))
	run(s, 300)
	T.ok(avg_x(s, "inf") > avg_x(s, "rng"), "infantry in front")


func test_foreign_dead_and_hero_ids_ignored():
	var s := army_with_hero()
	s.units[1].dead = true
	s.order_units(0, [0, 1, s.alive(1)[0].id], BattleSim.Order.HOLD, Vector2(20, 20))
	T.eq(s.hold_marks(0).size(), 0, "nothing ordered")
	T.eq(s.order_of(0, "inf"), BattleSim.Order.FOLLOW, "untouched")


func test_repeated_same_order_keeps_bands():
	var s := mixed_army_vs_far_enemy()
	run(s, 120)
	T.eq(s.sides[1].bands.size(), 1, "one band after four computer decisions")


func test_hold_marks_one_per_holding_band():
	var s := two_regiments()
	var ids := s.group_ids(0, "inf")
	s.order_units(0, ids.slice(0, 6), BattleSim.Order.HOLD, Vector2(30, 30))
	s.order_units(0, ids.slice(6), BattleSim.Order.HOLD, Vector2(60, 70))
	T.eq(s.hold_marks(0).size(), 2, "two markers")


func test_order_to_empty_selection_is_harmless():
	var s := army_only()
	s.order_units(0, [], BattleSim.Order.CHARGE)
	T.eq(s.order_of(0, "inf"), BattleSim.Order.FOLLOW, "unchanged")
	run(s, 30) # no hero: the follow band halts in the first step, as in phase 0
	T.eq(s.order_of(0, "inf"), BattleSim.Order.HOLD, "no error")


func test_hero_has_no_band():
	var s := army_with_hero()
	T.eq(s.sides[0].hero.band, -1, "hero in no band")
	T.eq(s.band_ids(0, s.sides[0].hero.id).size(), 0, "empty for the hero")
	T.eq(s.sides[0].bands.size(), 2, "one band per class group at the start")
