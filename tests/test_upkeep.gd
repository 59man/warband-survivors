extends RefCounted
## Phase 4 Task 11, Ruling 13: every troop costs upkeep gold a turn, a faction's cities support so many troops (farms add),
## troops above that pay three times, and a faction that cannot pay loses a share of its troops. Same for every faction.


## Faction 0 with one army and no garrison, `units` in it; gold and every other city as given.
func setup() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)


func _camp(units: Dictionary, garrison := { }) -> Campaign:
	var c := Campaign.create(1)
	_army(c, 0, units)
	_garrison(c, 0, garrison)
	for i in [2, 3]: # the Dead: nothing, so their gold does not matter here
		_garrison(c, i, { })
	return c


## Sets army `i` / city `city` from unit counts (phase E: the counts become regiments).
func _army(c: Campaign, i: int, counts: Dictionary) -> void:
	c.state.armies[i].regiments = c.state.new_regiments(counts)


func _garrison(c: Campaign, city: int, counts: Dictionary) -> void:
	c.state.cities[city].garrison_regiments = c.state.new_regiments(counts)


## The men per key of a regiment list.
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


## Every count of `counts` doubled.
func _doubled(counts: Dictionary) -> Dictionary:
	var out := { }
	for k: String in counts:
		out[k] = counts[k] * 2
	return out


## Runs the round change (no turn of the computer in between) and returns.
func _round(c: Campaign) -> void:
	c.state.current = c.state.factions.size()
	c.advance()


func test_upkeep_rounds_up_per_ten_of_a_type() -> void:
	var u: Dictionary = GameData.UNITS
	var c := _camp({ recruit = 11, hunter = 1 })
	# 11 recruits = 2 tens, 1 hunter = 1 ten
	T.eq(
		c.upkeep(0),
		ceili(2 * u.recruit.upkeep + u.hunter.upkeep),
		"11 recruits = 2 tens, 1 hunter = 1 ten",
	)
	# phase D Part 2 Task 2: an army with no troops keeps its hero, who pays HERO_UPKEEP
	T.eq(_camp({ }).upkeep(0), ceili(CampaignData.HERO_UPKEEP), "no troops: only the hero's upkeep")
	# the same type in the army and the garrison counts together: 6 + 4 recruits are one ten
	T.eq(
		_camp({ recruit = 6 }, { recruit = 4 }).upkeep(0),
		ceili(u.recruit.upkeep),
		"6 + 4 = one ten",
	)


func test_every_troop_has_upkeep_and_nothing_else_does() -> void:
	for k: String in GameData.UNITS:
		var b: Dictionary = GameData.UNITS[k]
		var troop: bool = b.cls != "hero" and b.cls != "structure" and not b.get("summoned", false) # a summoned troop is never hired
		T.eq(float(b.get("upkeep", 0.0)) > 0.0, troop, "%s upkeep" % k)
		if b.has("cost") and b.cls == "mage": # phase 7 Ruling 8: a mage costs 6 a turn per 10, about 1 % of its price
			T.eq(b.upkeep, 6.0, "%s mage upkeep" % k)
		elif b.has("cost") and b.cls == "siege": # Rulings 8 and 9: an engine 15 per 10 (1 % of its price), a sapper 0.3 (the Ghoul's)
			var big: bool = k in ["mangonel", "rock_thrower", "great_cannon"] # 20 (Ruling 8; the Beasts' rock thrower like the Mangonel)
			T.eq(b.upkeep, (20.0 if big else 15.0) if b.get("engine", false) else 0.3, "%s siege upkeep" % k)
		elif b.has("cost") and not b.has("bones"): # a bones troop (the Dead) pays no upkeep, so its upkeep stays the old number while its gold price fell to a third (phase 8 Part 2)
			T.ok(
				absf(b.upkeep * 0.1 / b.cost - 0.004) < 0.0015,
				"%s upkeep is about 0.4 %% of its cost a turn" % k,
			)


func test_support_and_over_support_triple() -> void:
	var c := _camp({ recruit = 2 * CampaignData.SUPPORT_BASE })
	T.eq(c.support(0), CampaignData.SUPPORT_BASE, "one city")
	# half the troops are supported, the other half pay three times: twice the plain upkeep
	var plain: float = 2 * CampaignData.SUPPORT_BASE / 10 * GameData.UNITS.recruit.upkeep
	T.eq(c.upkeep(0), ceili(2.0 * plain), "half at 1x, half at 3x")
	_army(c, 0, { recruit = CampaignData.SUPPORT_BASE })
	T.eq(c.upkeep(0), ceili(plain / 2.0), "exactly at the support: 1x")
	T.eq(c.support(1), 2 * CampaignData.SUPPORT_BASE, "the Dead hold two cities")


func test_a_farm_raises_support() -> void:
	var c := _camp({ recruit = 2 * CampaignData.SUPPORT_BASE })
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
		ceili(2 * CampaignData.SUPPORT_BASE / 10 * GameData.UNITS.recruit.upkeep),
		"farm 3 supports all of them: 1x",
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
	var c := _camp({ recruit = 120 }) # 12 tens, full regiments (no refill), under the support
	var gold: int = c.state.factions[0].gold
	_round(c)
	T.eq(
		c.state.factions[0].gold,
		gold + c.income(0) - ceili(12 * GameData.UNITS.recruit.upkeep),
		"income minus upkeep",
	)
	T.eq(_counts(c.state.armies[0].regiments).recruit, 120, "nobody left: gold was enough")


func test_desertion_at_zero_gold() -> void:
	var c := _camp({ recruit = 200, hunter = 40 }, { recruit = 100, charger = 4000 }) # the chargers make it unaffordable
	c.state.armies[0].hero = "hero"
	c.state.factions[0].gold = 0
	T.ok(c.upkeep(0) > c.income(0), "cannot pay")
	_round(c)
	T.eq(c.state.factions[0].gold, 0, "gold stays at 0")
	T.eq(_counts(c.state.armies[0].regiments).recruit, 190, "5 % of 200 leave")
	T.eq(_counts(c.state.armies[0].regiments).hunter, 38, "5 % of 40 leave")
	T.eq(_counts(c.state.cities[0].garrison_regiments).recruit, 95, "the garrison loses 5 % too")
	T.eq(c.state.armies[0].hero, "hero", "the hero stays")


func test_the_computer_deserts_by_the_same_rule() -> void:
	var c := _camp({ })
	c.state.factions[1].key = "humans" # a computer faction of a food economy: a faction with no upkeep never deserts (phase 8 Part 2; tests/test_bones.gd)
	_garrison(c, 2, { recruit = 20000 })
	c.state.factions[1].gold = 0
	_round(c)
	T.eq(c.state.factions[1].gold, 0, "gold stays at 0")
	T.eq(_counts(c.state.cities[2].garrison_regiments).recruit, 19000, "5 % of 20000")


func test_desertion_floor() -> void:
	var c := _camp({ recruit = 1, hunter = 3, squire = 20 }, { recruit = 2, charger = 4000 }) # the chargers make it unaffordable
	c.state.armies[0].hero = "hero"
	c.state.cities[0].buildings = { keep = 1 } # no market: income 50
	c.state.factions[0].gold = 0
	_round(c)
	var a: Dictionary = c.state.armies[0]
	# a stack loses ceil(5 %): at least one troop, so a small stack is not immortal and a big one is not wiped
	T.ok(not _counts(a.regiments).has("recruit"), "the single recruit is gone (and its key with it)")
	T.eq(_counts(a.regiments).hunter, 2, "3 lose 1")
	T.eq(_counts(a.regiments).squire, 19, "20 lose 1")
	T.eq(_counts(c.state.cities[0].garrison_regiments).recruit, 1, "2 lose 1")
	T.eq(a.hero, "hero", "the hero stays")
	# many rounds: never a negative count, never a zero kept, the hero survives
	for i in 60:
		c.state.factions[0].gold = 0
		_round(c)
		for regs: Array in [a.regiments, c.state.cities[0].garrison_regiments]:
			for k: String in _counts(regs):
				T.ok(_counts(regs)[k] > 0, "round %d: %s count %d" % [i, k, _counts(regs)[k]])
		T.eq(a.hero, "hero", "round %d: the hero stays" % i)
	# a hero is never in the unit counts and never deserts, even when only he is left
	T.ok(
		c.state.armies.size() >= 1 and c.state.armies[0].hero == "hero",
		"an army with only its hero stays",
	)


func test_an_army_of_ten_is_not_emptied_in_one_round() -> void:
	var c := _camp({ recruit = 8, hunter = 8, squire = 8 }, { charger = 4000 })
	c.state.factions[0].gold = 0
	c.state.cities[0].buildings = { keep = 1 }
	_round(c)
	T.eq(Regiments.men(c.state.armies[0].regiments), 21, "one of each type left it")


const SAVES := "user://test_upkeep_saves"


## A SAVE_OLDEST shape (no `farm`, no `slots`) of a village with more buildings than places: CampaignState.from_dict
## fills its defaults. (SaveGame itself now refuses every file from before the living map.)
func test_old_save_without_farm() -> void:
	var c := Campaign.create(1)
	c.state.cities[0].size = "village"
	c.state.cities[0].buildings = {
		keep = 3,
		barracks = 1,
		range = 1,
		stable = 1,
		market = 1,
		wall = 1,
	}
	var d := c.state.to_dict()
	for ct: Dictionary in d.cities:
		ct.buildings.erase("farm")
		ct.erase("slots")
	T.eq(
		SaveGame.write_file(
			SAVES.path_join("slot1.save"),
			CampaignData.SAVE_OLDEST,
			{ version = CampaignData.SAVE_OLDEST, saved_at = 1.0, turn = 1, state = d },
		),
		OK,
		"a SAVE_OLDEST file is written",
	)
	T.eq(SaveGame.load_slot("slot1", SAVES).error, "old_version", "and refused: no conversion any more")
	var g := Campaign.from_state(CampaignState.from_dict(d))
	T.eq(g.support(0), CampaignData.SUPPORT_BASE, "no farm key is level 0")
	T.eq(g.free_places(0), 0, "a village over its place limit has no free place")
	T.eq(g.can_build(0, "farm"), "No free place", "so the farm cannot start there")
	T.eq(g.can_build(0, "barracks"), "", "but what stands can be upgraded")
	T.ok(g.upkeep(0) > 0, "upkeep counts")


## The Humans besiege Duskhallow (city 3). Its owner is a food faction (a faction with no upkeep never deserts: phase 8
## Part 2) whose other city holds so many troops it cannot pay for them.
func _siege_of_duskhallow() -> Campaign:
	var c := Campaign.create(1)
	c.state.factions[1].key = "humans"
	c.state.armies[0].cell = c.node_cell(9)
	_garrison(c, 2, { swarm = 20000 })
	_garrison(c, 3, { swarm = 20000 })
	c.state.factions[1].gold = 0
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	T.eq(c.move_to_node(0, 3).get("kind"), "siege_started", "the march starts a siege")
	return c


func test_desertion_in_a_besieged_garrison() -> void:
	var c := _siege_of_duskhallow()
	c.state.factions[0].gold = 100000 # the besiegers pay
	_round(c)
	T.eq(_counts(c.state.cities[3].garrison_regiments).swarm, 19000, "the besieged garrison deserts like any other")
	T.eq(c.state.cities[3].owner, 1, "and holds")


## Phase D Part 2 Task 2: every army keeps its hero, so an army emptied by desertion stays on its cell with only the
## hero — and still defends the city.
func test_a_defender_army_emptied_by_desertion_keeps_the_city() -> void:
	var c := _siege_of_duskhallow()
	_garrison(c, 3, { })
	var id := c.add_army(1, 3, { recruit = 1 })
	c.state.factions[0].gold = 100000
	_round(c)
	T.ok(c.army_index(id) >= 0, "the army keeps its hero")
	T.ok(c.state.armies[c.army_index(id)].regiments.is_empty(), "of one deserted, only the hero is left")
	T.eq(c.state.cities[3].owner, 1, "the hero alone still defends the city")


func test_help_tells_the_upkeep_rule_from_the_data() -> void:
	var t := CampaignHelp.text()
	T.ok(t.contains("Upkeep"), "the help has the upkeep paragraph")
	T.ok(t.contains("supports %d troops" % CampaignData.SUPPORT_BASE), "support from the data")
	var farms := 0
	for key: String in CampaignData.BUILDINGS:
		var b: Dictionary = CampaignData.BUILDINGS[key]
		if b.has("support"):
			farms += 1
			var levels: Array = b.support.slice(1)
			T.ok(
				t.contains("A %s adds %s" % [b.name, " / ".join(levels.map(str))]),
				"%s support levels from the data" % b.name,
			)
	T.ok(farms > 0, "a building gives support")
	T.ok(
		t.contains("%d times" % CampaignData.OVER_SUPPORT_UPKEEP),
		"over-support factor from the data",
	)
	T.ok(
		t.contains("%d %%" % roundi(CampaignData.DESERT_SHARE * 100)),
		"desertion share from the data",
	)


func test_the_start_is_affordable() -> void:
	var c := Campaign.create(1) # from CampaignData.START, the way a new campaign is made
	for f in c.state.factions.size():
		var name: String = c.state.factions[f].key
		T.ok(
			c.feed(f) <= c.support(f),
			"%s: troops within the support at the start (%s of %d)"
			% [name, c.feed(f), c.support(f)],
		)
		T.ok(
			c.upkeep(f) <= 0.4 * c.income(f),
			"%s: upkeep %d is at most 40 %% of the income %d" % [name, c.upkeep(f), c.income(f)],
		)


func test_a_doubled_army_needs_farms_or_gold() -> void:
	var c := Campaign.create(1)
	for ct: Dictionary in c.state.cities:
		ct.garrison_regiments = c.state.new_regiments(_doubled(_counts(ct.garrison_regiments)))
	for a: Dictionary in c.state.armies:
		a.regiments = c.state.new_regiments(_doubled(_counts(a.regiments)))
	for f in c.state.factions.size():
		if not CampaignData.economy(c.state.factions[f].key).get("food", true):
			continue # a faction whose economy has no food rule has no support and no upkeep (the Dead: phase 8 Part 2)
		T.ok(c.feed(f) > c.support(f), "faction %d doubled: over the support" % f)
		T.ok(
			c.upkeep(f) > 0.5 * c.income(f),
			"faction %d doubled: the upkeep is more than half the income" % f,
		)
	for ct: Dictionary in c.state.cities: # a level 3 farm in every city: the Humans' doubled army is fed again
		ct.buildings.farm = 3
	T.ok(c.feed(0) <= c.support(0), "farm 3 feeds the doubled Humans")
	T.ok(c.upkeep(0) <= 0.8 * c.income(0), "and their upkeep is back under 80 % of the income")


func test_light_eaters_count_less_for_the_support() -> void:
	var c := _camp({ swarm = 4 * CampaignData.SUPPORT_BASE })
	T.eq(c.feed(0), float(CampaignData.SUPPORT_BASE), "swarm count a quarter")
	T.eq(
		c.upkeep(0),
		ceili(4 * CampaignData.SUPPORT_BASE / 10 * GameData.UNITS.swarm.upkeep),
		"so no over-support",
	)
