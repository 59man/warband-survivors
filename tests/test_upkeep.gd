extends RefCounted
## Phase 4 Task 11, Ruling 13: every troop costs upkeep gold a turn, a faction's cities support so many troops (farms add),
## troops above that pay three times, and a faction that cannot pay loses a share of its troops. Same for every faction.


## Faction 0 with one army and no garrison, `units` in it; gold and every other city as given.
func _camp(units: Dictionary, garrison := { }) -> Campaign:
	var c := Campaign.create(1)
	c.state.armies[0].units = units
	c.state.cities[0].garrison = garrison
	for i in [2, 3]: # the Dead: nothing, so their gold does not matter here
		c.state.cities[i].garrison = { }
	return c


## Runs the round change (no turn of the computer in between) and returns.
func _round(c: Campaign) -> void:
	c.state.current = c.state.factions.size()
	c.advance()


func test_upkeep_rounds_up_per_ten_of_a_type() -> void:
	var u: Dictionary = GameData.UNITS
	var c := _camp({ recruit = 11, hunter = 1 })
	T.eq(
		c.upkeep(0),
		2 * int(u.recruit.upkeep) + int(u.hunter.upkeep),
		"11 recruits = 2 tens, 1 hunter = 1 ten",
	)
	T.eq(_camp({ }).upkeep(0), 0, "no troops, no upkeep")
	# the same type in the army and the garrison counts together: 6 + 4 recruits are one ten
	T.eq(
		_camp({ recruit = 6 }, { recruit = 4 }).upkeep(0),
		int(u.recruit.upkeep),
		"6 + 4 = one ten",
	)


func test_every_troop_has_upkeep_and_nothing_else_does() -> void:
	for k: String in GameData.UNITS:
		var b: Dictionary = GameData.UNITS[k]
		var troop: bool = b.cls != "hero" and b.cls != "structure"
		T.eq(int(b.get("upkeep", 0)) > 0, troop, "%s upkeep" % k)
		if b.has("cost"):
			T.ok(
				absf(b.upkeep * 0.1 / b.cost - 0.04) < 0.015,
				"%s upkeep is about 4 %% of its cost" % k,
			)


func test_support_and_over_support_triple() -> void:
	var c := _camp({ recruit = 300 })
	T.eq(c.support(0), CampaignData.SUPPORT_BASE, "one city")
	# 30 tens of recruits; 150 troops are supported, the other 150 pay three times
	var base: int = 30 * int(GameData.UNITS.recruit.upkeep)
	T.eq(c.upkeep(0), base / 2 + 3 * base / 2, "half at 1x, half at 3x")
	c.state.armies[0].units = { recruit = 150 }
	T.eq(c.upkeep(0), 15 * int(GameData.UNITS.recruit.upkeep), "exactly at the support: 1x")
	T.eq(c.support(1), 2 * CampaignData.SUPPORT_BASE, "the Dead hold two cities")


func test_a_farm_raises_support() -> void:
	var c := _camp({ recruit = 300 })
	var before := c.upkeep(0)
	for level in [1, 2, 3]:
		c.state.cities[0].buildings.farm = level
		T.eq(
			c.support(0),
			CampaignData.SUPPORT_BASE + int(CampaignData.BUILDINGS.farm.support[level]),
			"farm %d" % level,
		)
	T.ok(c.upkeep(0) < before, "more support, less upkeep")
	T.eq(
		c.upkeep(0),
		30 * int(GameData.UNITS.recruit.upkeep),
		"farm 3 (400 + 150) supports all 300: 1x",
	)
	T.eq(
		CampaignData.effect_text("farm", 2),
		"Supports %d more troops" % CampaignData.BUILDINGS.farm.support[2],
		"effect text",
	)


func test_a_farm_needs_a_place_and_the_keep() -> void:
	var c := _camp({ })
	T.eq(c.can_build(0, "farm"), "", "keep 1, free place: farm 1 may start")
	c.state.cities[0].buildings.farm = 1
	T.eq(c.can_build(0, "farm"), "Needs keep level 2", "farm 2 needs keep 2")
	c.state.cities[0].buildings = { keep = 1, barracks = 1, range = 1, stable = 1, market = 1 } # a town: 4 of 5 places
	c.state.cities[0].slots = { }
	T.eq(c.free_places(0), 1, "one place left")
	T.eq(c.can_build(0, "farm"), "", "takes it")


func test_income_minus_upkeep() -> void:
	var c := _camp({ recruit = 100 }) # 10 tens, under the support
	var gold: int = c.state.factions[0].gold
	_round(c)
	T.eq(
		c.state.factions[0].gold,
		gold + c.income(0) - 10 * int(GameData.UNITS.recruit.upkeep),
		"income minus upkeep",
	)
	T.eq(c.state.armies[0].units.recruit, 100, "nobody left: gold was enough")


func test_desertion_at_zero_gold() -> void:
	var c := _camp({ recruit = 200, hunter = 40 }, { recruit = 100 })
	c.state.armies[0].hero = "hero"
	c.state.factions[0].gold = 0
	T.ok(c.upkeep(0) > c.income(0), "cannot pay")
	_round(c)
	T.eq(c.state.factions[0].gold, 0, "gold stays at 0")
	T.eq(c.state.armies[0].units.recruit, 190, "5 % of 200 leave")
	T.eq(c.state.armies[0].units.hunter, 38, "5 % of 40 leave")
	T.eq(c.state.cities[0].garrison.recruit, 95, "the garrison loses 5 % too")
	T.eq(c.state.armies[0].hero, "hero", "the hero stays")


func test_the_computer_deserts_by_the_same_rule() -> void:
	var c := _camp({ })
	c.state.cities[2].garrison = { swarm = 1000 }
	c.state.factions[1].gold = 0
	_round(c)
	T.eq(c.state.factions[1].gold, 0, "gold stays at 0")
	T.eq(c.state.cities[2].garrison.swarm, 950, "5 % of 1000")


func test_desertion_floor() -> void:
	var c := _camp({ recruit = 1, hunter = 3, squire = 20 }, { recruit = 2, charger = 400 }) # the chargers make it unaffordable
	c.state.armies[0].hero = "hero"
	c.state.cities[0].buildings = { keep = 1 } # no market: income 50
	c.state.factions[0].gold = 0
	_round(c)
	var a: Dictionary = c.state.armies[0]
	# a stack loses ceil(5 %): at least one troop, so a small stack is not immortal and a big one is not wiped
	T.ok(not a.units.has("recruit"), "the single recruit is gone (and its key with it)")
	T.eq(a.units.hunter, 2, "3 lose 1")
	T.eq(a.units.squire, 19, "20 lose 1")
	T.eq(c.state.cities[0].garrison.recruit, 1, "2 lose 1")
	T.eq(a.hero, "hero", "the hero stays")
	# many rounds: never a negative count, never a zero kept, the hero survives
	for i in 60:
		c.state.factions[0].gold = 0
		_round(c)
		for units: Dictionary in [a.units, c.state.cities[0].garrison]:
			for k: String in units:
				T.ok(units[k] > 0, "round %d: %s count %d" % [i, k, units[k]])
		T.eq(a.hero, "hero", "round %d: the hero stays" % i)
	# a hero is never in the unit counts and never deserts, even when only he is left
	T.ok(
		c.state.armies.size() >= 1 and c.state.armies[0].hero == "hero",
		"an army with only its hero stays",
	)


func test_an_army_of_ten_is_not_emptied_in_one_round() -> void:
	var c := _camp({ recruit = 8, hunter = 8, squire = 8 }, { charger = 400 })
	c.state.factions[0].gold = 0
	c.state.cities[0].buildings = { keep = 1 }
	_round(c)
	T.eq(Campaign.men(c.state.armies[0].units), 21, "one of each type left it")


func test_old_save_without_farm() -> void:
	var c := Campaign.create(1)
	for ct: Dictionary in c.state.cities:
		ct.buildings.erase("farm")
	var d := Campaign.from_state(CampaignState.from_dict(c.state.to_dict()))
	T.eq(d.support(0), CampaignData.SUPPORT_BASE, "no farm key is level 0")
	T.eq(d.can_build(0, "farm"), "", "and can be built")


func test_help_tells_the_upkeep_rule_from_the_data() -> void:
	var t := CampaignHelp.text()
	T.ok(t.contains("Upkeep") and t.contains("Farm"), "the help has the upkeep paragraph")
	T.ok(t.contains("supports %d troops" % CampaignData.SUPPORT_BASE), "support from the data")
	T.ok(
		t.contains("%d times" % CampaignData.OVER_SUPPORT_UPKEEP),
		"over-support factor from the data",
	)
	T.ok(
		t.contains("%d %%" % roundi(CampaignData.DESERT_SHARE * 100)),
		"desertion share from the data",
	)
