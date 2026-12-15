extends RefCounted
## Phase 8 Part 4 Task 2: the Cult's three heroes are whole, and the two new effect kinds reach the sim: `spell_power` makes
## a mage's spell stronger, `summon_max` lets a summoner keep one more called troop alive.


func _sim(bonus: Dictionary) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 1
	st.sides = [
		{
			faction = "cult",
			controller = "human",
			hero = "",
			units = { },
			at = Vector2(40, 50),
			bonus = bonus,
		},
		{ faction = "humans", controller = "human", hero = "", units = { }, at = Vector2(120, 50) },
	]
	return BattleSim.new(st)


func test_the_three_heroes_are_whole() -> void:
	for k: String in GameData.FACTIONS.cult.heroes:
		var d: Dictionary = GameData.UNITS[k]
		T.eq(d.cls, "hero", "%s is a hero" % k)
		T.eq(d.faction, "cult", "%s is the Cult's" % k)
		T.ok(FileAccess.file_exists("res://assets/models/%s.glb" % k), "%s has its model" % k)
		T.ok(InkIcons.has(d.icon), "%s has its icon" % k)
		for e: String in d.start:
			T.ok(e in Heroes.EFFECT_KEYS, "%s: %s is a known effect" % [k, e])


func test_spell_power_strengthens_a_mage_and_only_a_mage() -> void:
	var plain := _sim({ })
	var boosted := _sim({ spell_power = 0.2 })
	T.near(
		boosted.spawn("pyre_priest", 0, Vector2(50, 50)).dmg,
		plain.spawn("pyre_priest", 0, Vector2(50, 50)).dmg * 1.2,
		0.001,
		"a mage casts 20 % stronger",
	)
	T.near(
		boosted.spawn("zealot", 0, Vector2(50, 60)).dmg,
		plain.spawn("zealot", 0, Vector2(50, 60)).dmg,
		0.001,
		"a zealot's blow is the same",
	)


func test_summon_max_lets_a_summoner_keep_one_more() -> void:
	var s := _sim({ summon_max = 1 })
	var m := s.spawn("fiend_caller", 0, Vector2(50, 50))
	s.spawn("spearman", 1, Vector2(100, 50))
	var sp: Dictionary = GameData.SPELLS.call_fiends
	for _i in 4:
		m.cooldown = 0.0
		s._build_grids()
		s._cast(m)
		s.step()
	var called := 0
	for u in s.units:
		if u.summoned and u.summoner == m.id and not u.dead:
			called += 1
	T.eq(called, sp.max_alive + 1, "one more than the spell's max_alive")
