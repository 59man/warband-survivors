extends RefCounted
## AutoResolve's strength: Lanchester's square law, (sum of count x dps) x (sum of count x hp), with the gate and
## towers added to the defender's sums. Whether it follows fought battles is measured by tests/auto_resolve_check.gd.


func _setup(a: Dictionary, b: Dictionary, walls := false) -> BattleSetup:
	var st := BattleSetup.new()
	st.sides = [
		{ faction = "humans", hero = "", units = a },
		{ faction = "dead", hero = "", units = b },
	]
	if walls:
		st.add_city(CityLayouts.TOWN, 1, 1, 30000.0, 2)
	return st


func _wins_of_first(a: Dictionary, b: Dictionary, n: int) -> int:
	var wins := 0
	for s in range(1, n + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		wins += 1 if AutoResolve.resolve(_setup(a, b), rng).winner == 0 else 0
	return wins


func test_equal_armies_are_about_even() -> void:
	var u := { spearman = 40, archer = 20, squire = 10 }
	T.near(
		AutoResolve.strength(u, ""),
		AutoResolve.strength(u.duplicate(), ""),
		0.0001,
		"same strength",
	)
	var wins := _wins_of_first(u, u.duplicate(), 200)
	T.ok(wins >= 60 and wins <= 140, "the first side wins %d of 200" % wins)


func test_numbers_count_quadratically() -> void:
	var one := AutoResolve.strength({ spearman = 10, archer = 5 }, "")
	T.near(
		AutoResolve.strength({ spearman = 20, archer = 10 }, ""),
		4.0 * one,
		one * 0.0001,
		"twice the troops, four times",
	)
	T.near(
		AutoResolve.strength({ spearman = 30, archer = 15 }, ""),
		9.0 * one,
		one * 0.0001,
		"three times, nine times",
	)


func test_one_strong_troop_is_not_many_weak_ones() -> void:
	# The old linear rule rated a spearman as 29 ghouls; squared, 6 ghouls out-fight one and 5 do not.
	var s := AutoResolve.strength({ spearman = 1 }, "")
	T.ok(AutoResolve.strength({ swarm = 6 }, "") > s, "6 ghouls out-fight one spearman")
	T.ok(AutoResolve.strength({ swarm = 5 }, "") < s, "5 ghouls do not")


func test_hero_counts() -> void:
	T.ok(
		AutoResolve.strength({ spearman = 5 }, "hero") > AutoResolve.strength({ spearman = 5 }, ""),
		"a hero adds",
	)


func test_walls_add_strength() -> void:
	var a := { swarm = 100 }
	var b := { spearman = 10 }
	var open := _setup(a, b)
	open.defender = 1
	var walled := _setup(a, b, true)
	T.near(
		AutoResolve.side_strength(walled, 0),
		AutoResolve.side_strength(open, 0),
		0.0001,
		"the attacker gets none",
	)
	T.ok(
		AutoResolve.side_strength(walled, 1) > AutoResolve.side_strength(open, 1),
		"the defender's gate and towers count",
	)
	walled.gate.hp = 0.0
	var no_gate := AutoResolve.side_strength(walled, 1)
	walled.gate.hp = 30000.0
	T.ok(AutoResolve.side_strength(walled, 1) > no_gate, "more gate hit points, more strength")


func test_winner_loss_share_follows_the_square_law() -> void:
	# 100 against 50 spearmen: strengths 4 : 1, the winner keeps sqrt(1 - 1/4) = 87 %. The jitter (0.2) moves the
	# ratio between 1/6 and 3/8, so its loss is 9 to 21 of 100.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var r := AutoResolve.resolve(_setup({ spearman = 100 }, { spearman = 50 }), rng)
	T.eq(r.winner, 0, "the bigger army wins")
	var lost: int = r.losses[0].get("spearman", 0)
	T.ok(lost >= 8 and lost <= 21, "lost %d of 100" % lost)
	T.eq(r.losses[1], { spearman = 50 }, "the loser loses everything")
