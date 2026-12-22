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
	# Phase E Task 11 re-fit the power to 0: morale then counts nowhere, and field and siege strength are equal.
	var p := CampaignData.AUTO_MORALE_POWER
	var steady := _setup({ spearman = 10 }, { spearman = 10 })
	var steady_siege := _setup({ spearman = 10 }, { spearman = 10 }, true)
	var shaky := _setup({ recruit = 10 }, { spearman = 10 })
	var shaky_siege := _setup({ recruit = 10 }, { spearman = 10 }, true)
	if p == 0.0:
		T.near(AutoResolve.side_strength(steady, 0), AutoResolve.side_strength(steady_siege, 0), 0.001, "power 0: no morale")
		T.near(AutoResolve.side_strength(shaky, 0), AutoResolve.side_strength(shaky_siege, 0), 0.001, "power 0: no morale")
	else:
		T.ok(
			AutoResolve.side_strength(steady, 0) > AutoResolve.side_strength(steady_siege, 0),
			"a steady troop (morale above the default) is worth more on a field",
		)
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


## Who climbs over needs no gate: ladders on every spot take AUTO_LADDER_GATE of its counted hit points, half of them half.
func test_ladders_lower_the_counted_gate() -> void:
	var st := _walled(4)
	var full := AutoResolve.side_strength(st, 1)
	var gate: float = st.gate.hp
	st.gate.hp = gate * (1.0 - CampaignData.AUTO_LADDER_GATE)
	T.near(AutoResolve.side_strength(st, 1, { ladder_gate = 0.0 }), full, full * 0.0001, "= that much less gate")
	st.gate.hp = gate * (1.0 - CampaignData.AUTO_LADDER_GATE / 2.0)
	var half := AutoResolve.side_strength(_walled(2), 1)
	st.ladders = 2
	T.near(AutoResolve.side_strength(st, 1, { ladder_gate = 0.0 }), half, half * 0.0001, "half the ladders, half of it")


func test_more_towers_never_weaken_the_defender() -> void:
	var st := _walled(0)
	var last := 0.0
	for n in 5:
		st.towers.resize(n)
		var s := AutoResolve.side_strength(st, 1)
		T.ok(s > last, "%d towers: %f after %f" % [n, s, last])
		last = s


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


## Phase 7 Task 11 (Rulings 17, 18): a mage counts its spell's ai_dps times the mage weight, in the field and in a siege.
func test_a_mage_counts_its_ai_dps() -> void:
	for key: String in ["lamp_sister", "chaplain", "corpse_candle", "rot_cantor"]:
		var u: Dictionary = GameData.UNITS[key]
		var want: float = GameData.SPELLS[u.spell].ai_dps
		T.near(
			AutoResolve._totals({ key: 2 }, "").dps,
			2.0 * want * CampaignData.AUTO_CLASS_DPS.mage,
			0.0001,
			"%s in a siege" % key,
		)
		T.near(
			AutoResolve._totals({ key: 2 }, "", true).dps,
			2.0 * want * CampaignData.AUTO_FIELD_CLASS_DPS.mage,
			0.0001,
			"%s in the field" % key,
		)


## A sapper fights with the siege weight; the computer's odds count it as infantry (Ruling 17).
func test_a_sapper_counts_with_the_siege_weight() -> void:
	var u: Dictionary = GameData.UNITS.gravedigger
	var one: float = GameData.dmg_of(u) / u.attack_time
	T.near(
		AutoResolve._totals({ gravedigger = 10 }, "").dps,
		10.0 * one * CampaignData.AUTO_CLASS_DPS.siege,
		0.0001,
		"siege",
	)
	T.near(
		AutoResolve._totals({ gravedigger = 10 }, "", true).dps,
		10.0 * one * CampaignData.AUTO_FIELD_CLASS_DPS.siege,
		0.0001,
		"field",
	)
	T.eq(
		GameData.AI_CLASS_DPS.siege,
		GameData.AI_CLASS_DPS.inf,
		"the computer's odds: a sapper is infantry",
	)


func test_an_engine_counts_nothing_in_the_field() -> void:
	var plain := _setup({ spearman = 10 }, { spearman = 10 })
	var rams := _setup({ spearman = 10, ram = 2 }, { spearman = 10 })
	T.near(
		AutoResolve.side_strength(rams, 0),
		AutoResolve.side_strength(plain, 0),
		0.0001,
		"own strength",
	)
	T.near(
		AutoResolve.side_strength(rams, 1),
		AutoResolve.side_strength(plain, 1),
		0.0001,
		"nor the foe's armour",
	)


func _rammed(rams: int) -> BattleSetup:
	var a := { spearman = 40 }
	if rams > 0:
		a.ram = rams
	var st := _setup(a, { spearman = 40, archer = 10 }, true)
	st.defender = 1
	return st


## Each ram takes AUTO_RAM_GATE of the gate's counted hit points, AUTO_RAM_GATE_MAX at most; the attacker's own strength
## does not change (an engine is no fighter).
func test_rams_lower_the_counted_gate() -> void:
	var s0 := AutoResolve.side_strength(_rammed(0), 1)
	var s1 := AutoResolve.side_strength(_rammed(1), 1)
	var s9 := AutoResolve.side_strength(_rammed(9), 1)
	T.ok(s0 > s1 and s1 > s9, "0 > 1 > 9 rams: %f %f %f" % [s0, s1, s9])
	var st := _rammed(0)
	st.gate.hp *= 1.0 - CampaignData.AUTO_RAM_GATE
	T.near(
		s1,
		AutoResolve.side_strength(st, 1),
		s1 * 0.0001,
		"one ram = the gate x (1 - AUTO_RAM_GATE)",
	)
	var capped := ceili(CampaignData.AUTO_RAM_GATE_MAX / CampaignData.AUTO_RAM_GATE)
	T.near(
		s9,
		AutoResolve.side_strength(_rammed(capped), 1),
		s9 * 0.0001,
		"capped at AUTO_RAM_GATE_MAX",
	)
	st = _rammed(0)
	st.gate.hp *= 1.0 - CampaignData.AUTO_RAM_GATE_MAX
	T.near(
		s9,
		AutoResolve.side_strength(st, 1),
		s9 * 0.0001,
		"the cap leaves 1 - AUTO_RAM_GATE_MAX",
	)
	T.ok(CampaignData.AUTO_RAM_GATE_MAX < 1.0, "a gate is never rammed to nothing in the count")
	T.near(
		AutoResolve.side_strength(_rammed(2), 0),
		AutoResolve.side_strength(_rammed(0), 0),
		0.0001,
		"the rams add nothing to the attacker's own strength",
	)


## A Charger breaks walls in the campaign but is no ram: it leaves the counted gate alone.
func test_a_charger_is_no_ram() -> void:
	var st := _setup({ charger = 10 }, { spearman = 40 }, true)
	st.defender = 1
	var with_chargers := AutoResolve.side_strength(st, 1)
	st.sides[0].units = { spearman = 1 }
	T.near(AutoResolve.side_strength(st, 1), with_chargers, with_chargers * 0.0001, "same gate")


## Review fix L4: a beaten side loses its engines in a calculated field battle too (a fought one does: BattleSim.result).
func test_the_loser_of_a_field_battle_loses_its_engines() -> void:
	var st := _setup({ spearman = 100 }, { spearman = 40, ram = 8 })
	for seed in range(1, 6):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var r := AutoResolve.resolve(st, rng)
		T.eq(r.winner, 0, "the spearmen win")
		T.eq(r.survivors[1].get("ram", 0), 0, "no ram survives the loss")


## Phase 8 Part 5: fear counts in a calculated field battle. A fearing band makes the foe's men count for less, but only
## those who can feel it (undead feel none); a siege counts no fear.
func test_fear_lowers_the_fearful_foes_strength() -> void:
	var dead := { swarm = 60 } # `swarm` has fear in the data
	var living := { spearman = 60 }
	T.ok(GameData.UNITS.swarm.get("fear", 0.0) > 0.0, "the Dead swarm has fear")
	var with_fear := AutoResolve.side_strength(_setup(living, dead), 0)
	var none := AutoResolve.side_strength(_setup(living, { spearman = 60 }), 0)
	T.ok(with_fear < none, "living men facing fear count for less (%f < %f)" % [with_fear, none])
	# undead foes feel nothing: the Dead facing the Dead are not worn down
	var dead_vs_dead := AutoResolve.side_strength(_setup({ swarm = 60 }, dead), 0)
	var dead_vs_men := AutoResolve.side_strength(_setup({ swarm = 60 }, { spearman = 60 }), 0)
	T.near(dead_vs_dead, dead_vs_men, 0.0001, "undead are immune")
	# a siege has no fear step in the numbers
	var siege := AutoResolve.side_strength(_setup(living, dead, true), 0)
	var siege_plain := AutoResolve.side_strength(_setup(living, { spearman = 60 }, true), 0)
	T.near(siege, siege_plain, 0.0001, "no fear in a siege")


## Audit BUG-29: the hero's hero_hp / hero_dmg and the mages' spell_power count in the calculated strength.
func test_hero_bonus_counts_in_the_strength() -> void:
	var hero: String = GameData.FACTIONS.humans.heroes[0]
	var st := _setup({ spearman = 20, lamp_sister = 4 }, { spearman = 20 })
	st.sides[0].hero = hero
	var plain := AutoResolve.side_strength(st, 0)
	st.sides[0].bonus = { hero_hp = 1.0, hero_dmg = 1.0 }
	T.ok(AutoResolve.side_strength(st, 0) > plain * 1.001, "a stronger Captain is a stronger army")
	st.sides[0].bonus = { spell_power = 1.0 }
	var mages: bool = GameData.UNITS.lamp_sister.has("spell")
	T.ok(not mages or AutoResolve.side_strength(st, 0) > plain, "spell power lifts the mages")


## Audit BUG-29: a lone non-engine regiment of the winner can fall; only the winner raises, never from engines or heroes.
func test_a_lone_monster_can_fall_and_only_the_winner_raises() -> void:
	var fell := false
	for foes in [2, 3, 4, 5, 6]:
		for seed_i in 20:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_i
			var r := AutoResolve.resolve(_setup({ colossus = 1 }, { spearman = foes }), rng)
			if r.winner == 0 and r.losses[0].get("colossus", 0) == 1:
				fell = true
	T.ok(fell, "in some seed the winning colossus is lost")
	var st2 := _setup({ spearman = 100 }, { rot_cantor = 3, swarm = 5 })
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 3
	var r2 := AutoResolve.resolve(st2, rng2)
	T.eq(r2.raised[1 - r2.winner], 0, "the loser raises nothing")
