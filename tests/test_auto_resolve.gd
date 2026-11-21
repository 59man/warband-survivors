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
	# ratio between 1/6 and 3/8, so the share is 8.7 to 20.9 %; a field battle's winner pays that to the power
	# AUTO_FIELD_LOSS (2.0 since the battle pace, 2026-11-21: 1 to 5 of 100).
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var r := AutoResolve.resolve(_setup({ spearman = 100 }, { spearman = 50 }), rng)
	T.eq(r.winner, 0, "the bigger army wins")
	var lost: int = r.losses[0].get("spearman", 0)
	var lo := floori(100.0 * pow(0.087, CampaignData.AUTO_FIELD_LOSS))
	var hi := ceili(100.0 * pow(0.209, CampaignData.AUTO_FIELD_LOSS))
	T.ok(lost >= lo and lost <= hi, "lost %d of 100 in a field battle (%d to %d)" % [lost, lo, hi])
	T.eq(
		r.losses[1],
		{ spearman = 50 - floori(50 * CampaignData.AUTO_ROUT_KEEP) },
		"the loser loses all but its rout share",
	)


func test_morale_counts_in_a_field_only() -> void:
	# Task 11: a field battle counts hit points (morale / MORALE.default) ^ AUTO_MORALE_POWER; a siege has no morale.
	var steady := _setup({ spearman = 10 }, { spearman = 10 })
	var steady_siege := _setup({ spearman = 10 }, { spearman = 10 }, true)
	T.ok(
		AutoResolve.side_strength(steady, 0) > AutoResolve.side_strength(steady_siege, 0),
		"a steady troop (morale above the default) is worth more on a field",
	)
	var shaky := _setup({ recruit = 10 }, { spearman = 10 })
	var shaky_siege := _setup({ recruit = 10 }, { spearman = 10 }, true)
	T.ok(
		AutoResolve.side_strength(shaky, 0) < AutoResolve.side_strength(shaky_siege, 0),
		"a shaky one (below it) is worth less",
	)
	var hero := _setup({ }, { spearman = 10 })
	hero.sides[0].hero = "hero"
	T.near(
		AutoResolve.side_strength(hero, 0),
		AutoResolve.strength({ }, "hero"),
		0.001,
		"the hero has no morale: factor 1",
	)


func _walled(ladders: int) -> BattleSetup:
	var st := _setup({ spearman = 40 }, { spearman = 40, archer = 10 }, true)
	st.defender = 1
	st.ladders = ladders
	return st


func test_more_ladders_weaken_the_defender() -> void:
	var s0 := AutoResolve.side_strength(_walled(0), 1)
	var s2 := AutoResolve.side_strength(_walled(2), 1)
	var s4 := AutoResolve.side_strength(_walled(4), 1)
	T.ok(s0 > s2 and s2 > s4, "0 > 2 > 4 ladders: %f %f %f" % [s0, s2, s4])
	T.near(
		AutoResolve.side_strength(_walled(0), 0),
		AutoResolve.side_strength(_walled(4), 0),
		0.0001,
		"the attacker is not affected",
	)
	var open := _setup({ spearman = 40 }, { spearman = 40, archer = 10 })
	T.ok(AutoResolve.side_strength(open, 1) < s4, "even with every ladder the wall still counts")


func test_a_hungry_side_is_weaker_by_hungry_dmg() -> void:
	var st := _setup({ spearman = 30, archer = 10 }, { spearman = 30, archer = 10 })
	var fed := AutoResolve.side_strength(st, 1)
	st.sides[1].hungry = true
	# strength = dps x hp, only dps is cut
	T.near(
		AutoResolve.side_strength(st, 1),
		fed * GameData.HUNGRY_DMG,
		fed * 0.0001,
		"dps x HUNGRY_DMG",
	)
	T.near(AutoResolve.side_strength(st, 0), fed, fed * 0.0001, "the other side is not affected")


func test_a_fought_battle_scales_a_hungry_sides_damage() -> void:
	var st := _setup({ spearman = 5 }, { spearman = 5, archer = 2 })
	st.sides[1].hungry = true
	var sim := BattleSim.new(st)
	for u in sim.units:
		var want: float = GameData.dmg_of(GameData.UNITS[u.key]) * (GameData.HUNGRY_DMG if u.side == 1 else 1.0)
		T.near(u.dmg, want, 0.0001, "%s of side %d" % [u.key, u.side])


## Task 11: a calculated field battle's loser keeps AUTO_ROUT_KEEP of its troops (rounded down: none of a 1-man army);
## a siege's loser still loses everything.
func test_the_loser_of_a_field_battle_keeps_a_share() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var r := AutoResolve.resolve(_setup({ spearman = 100 }, { spearman = 50, archer = 1 }), rng)
	T.eq(r.winner, 0, "the bigger army wins")
	T.eq(
		r.survivors[1].get("spearman", 0),
		floori(50 * CampaignData.AUTO_ROUT_KEEP),
		"the loser keeps its share, rounded down",
	)
	T.eq(r.survivors[1].get("archer", 0), 0, "none of a 1-man troop")
	T.eq(r.losses[1].spearman + r.survivors[1].get("spearman", 0), 50, "nothing made up")
	T.ok(CampaignData.AUTO_ROUT_KEEP > 0.0 and CampaignData.AUTO_ROUT_KEEP < 1.0, "a share")


func test_the_loser_of_a_siege_loses_everything() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var st := _setup({ spearman = 400 }, { spearman = 50 }, true)
	var r := AutoResolve.resolve(st, rng)
	T.eq(r.winner, 0, "the bigger army wins")
	T.eq(r.survivors[1], { }, "a siege's loser keeps nothing")
