extends RefCounted
## Phase 7 Task 6, Rulings 6, 7, 8, 9, 14, 15: promotion with a choice (`next` is a list), the tier rule (tier t needs barracks
## level t), `unit_value` through the lists, the hiring batches and the computer's promotion. Harrowgate (city 0) is the
## Humans', Vellmoor (city 2) the Dead's.


func _rich() -> Campaign:
	var c := Campaign.create(1)
	for i in [0, 2]:
		c.state.cities[i].buildings = { keep = 3, barracks = 3 }
		c.state.cities[i].garrison = { }
	c.state.factions[0].gold = 1000000
	c.state.factions[1].gold = 1000000
	return c


## Every (source, target) pair of the data.
func _pairs() -> Array:
	var out := []
	for k: String in GameData.UNITS:
		for to: String in GameData.UNITS[k].get("next", []):
			out.append([k, to])
	return out


func test_next_is_a_list_of_units_one_tier_up() -> void:
	T.ok(_pairs().size() == 21, "the four rosters have their promotions (the Beasts 5, the Cult 4): %d" % _pairs().size())
	for p in _pairs():
		var src: Dictionary = GameData.UNITS[p[0]]
		var dst: Dictionary = GameData.UNITS[p[1]]
		T.ok(src.has("up"), p[0] + " has a promotion price")
		T.eq(dst.tier, src.tier + 1, "%s to %s is one tier up" % p)
		T.eq(dst.faction, src.faction, "%s to %s stays in the faction" % p)
		T.ok(not dst.has("cost"), p[1] + " is not hired")


func test_every_choice_promotes_into_its_target_at_the_sources_price() -> void:
	for p in _pairs():
		var c := _rich()
		var f: int = 0 if GameData.UNITS[p[0]].faction == "humans" else 1
		var city := 0 if f == 0 else 2
		c.state.cities[city].garrison = { p[0]: 10 }
		var gold: int = c.state.factions[f].gold
		T.eq(c.promote(city, p[0], 10, p[1]), 10, "%s to %s" % p)
		T.eq(c.state.cities[city].garrison.get(p[1], 0), 10, "%s arrived" % p[1])
		T.ok(not c.state.cities[city].garrison.has(p[0]), "%s left" % p[0])
		T.eq(gold - c.state.factions[f].gold, 10 * GameData.UNITS[p[0]].up, "%s: the source's up, ten times" % p[0])


func test_a_target_that_is_not_a_choice_is_refused() -> void:
	var c := _rich()
	c.state.cities[0].garrison = { recruit = 10 }
	T.eq(c.promote(0, "recruit", 10, "knight"), 0, "knight is not a choice of the recruit")
	T.eq(c.promote(0, "recruit", 10, "nonsense"), 0, "nor a key that does not exist")
	T.eq(c.state.cities[0].garrison, { recruit = 10 }, "nothing moved")
	T.eq(c.promote(0, "recruit", 10), 10, "no target given: the first choice")
	T.eq(c.state.cities[0].garrison, { spearman = 10 }, "which is the spearman")


func test_tier_three_needs_barracks_three() -> void:
	for p in _pairs():
		var tier: int = GameData.UNITS[p[1]].tier
		var f: int = 0 if GameData.UNITS[p[0]].faction == "humans" else 1
		var city := 0 if f == 0 else 2
		for level in range(1, 4):
			var c := _rich()
			c.state.cities[city].buildings.barracks = level
			c.state.cities[city].garrison = { p[0]: 10 }
			var want := 10 if level >= tier else 0
			T.eq(c.promote(city, p[0], 10, p[1]), want, "%s to %s (tier %d) with barracks %d" % [p[0], p[1], tier, level])


func test_barracks_has_three_levels_and_no_old_constant() -> void:
	T.eq(CampaignData.BUILDINGS.barracks.levels.size(), 3, "barracks level 3")
	T.eq(CampaignData.BUILDINGS.barracks.levels[2].cost, 500, "500 gold")
	T.eq(CampaignData.BUILDINGS.barracks.levels[2].turns, 4, "4 turns")
	T.ok(not (load("res://data/campaign_data.gd") as GDScript).get_script_constant_map().has("PROMOTE_BARRACKS"), "PROMOTE_BARRACKS is gone")
	var c := Campaign.create(1)
	c.state.cities[0].buildings = { keep = 2, barracks = 2 }
	c.state.factions[0].gold = 10000
	T.eq(c.can_build(0, "barracks"), "Needs keep level 3", "barracks 3 needs keep 3 as every building")


func test_a_type_with_no_next_has_no_promotion() -> void:
	var c := _rich()
	for k in ["knight", "halberdier", "lamp_sister", "ram", "gravedigger", "ossuary_guard"]:
		var f: int = 0 if GameData.UNITS[k].faction == "humans" else 1
		var city := 0 if f == 0 else 2
		c.state.cities[city].garrison = { k: 10 }
		T.eq(c.promote(city, k, 10), 0, k + " goes no further")
		T.eq(c.state.cities[city].garrison, { k: 10 }, k + " is untouched")


## The independent count: the hire price of the root plus the `up` of each step on the way.
func _walk(key: String) -> Array:
	for k: String in GameData.UNITS:
		if key in GameData.UNITS[k].get("next", []):
			var up: Array = _walk(k)
			return [up[0], up[1] + GameData.UNITS[k].up]
	return [GameData.UNITS[key].get("cost", 0), 0]


func test_unit_value_is_hire_plus_the_promotions_on_the_path() -> void:
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("structure", false) or k == "hero" or GameData.UNITS[k].get("summoned", false):
			continue # a summoned troop is never hired, so it has no value
		var w := _walk(k)
		T.eq(Campaign.unit_value(k), w[0] + w[1], k + " is worth its hire plus its steps")
		T.ok(Campaign.unit_value(k) > 0, k + " is worth something")
	T.eq(Campaign.unit_value("knight"), 30 + 40 + 60, "squire, rider, knight: 30 + 40 + 60 = 130")
	T.eq(Campaign.unit_value("outrider"), 30 + 40, "squire to outrider")
	T.eq(Campaign.unit_value("longbowman"), 25 + 35 + 50, "hunter, archer, longbowman")
	T.eq(Campaign.unit_value("halberdier"), 20 + 30 + 50, "recruit, spearman, halberdier")


func test_batches() -> void:
	T.eq(Campaign.batch("recruit"), CampaignData.RECRUIT_BATCH, "troops: the default")
	T.eq(Campaign.batch("lamp_sister"), 2, "mages two")
	T.eq(Campaign.batch("rot_cantor"), 2, "mages two")
	T.eq(Campaign.batch("ram"), 1, "engines one")
	T.eq(Campaign.batch("gravedigger"), CampaignData.RECRUIT_BATCH, "sappers the default")


# ---- the computer promotes ----


func _men_of(c: Campaign, f: int, key: String) -> int:
	return c.troops(f).get(key, 0)


## 100 promotions (ten batches) of a faction with 1000 recruits and gold: the two choices split within 10 %.
func test_the_computer_splits_its_promotions_between_the_choices() -> void:
	var c := _rich()
	c.state.cities[0].garrison = { recruit = 1000 }
	c.state.armies = c.state.armies.filter(func(a: Dictionary) -> bool: return a.faction != 0)
	c.state.factions[0].gold = 300 + 100 * 30 # exactly 100 promotions above the floor
	T.eq(CampaignAI.promote(c, 0, 0, 300), 100, "100 promoted")
	var s := _men_of(c, 0, "spearman")
	var w := _men_of(c, 0, "swordsman")
	T.eq(s + w, 100, "100 promoted")
	T.ok(absi(s - w) <= 10, "split %d / %d" % [s, w])


func test_the_computer_fills_the_thinner_choice_first() -> void:
	var c := _rich()
	c.state.cities[0].garrison = { recruit = 100, spearman = 60 }
	c.state.armies = c.state.armies.filter(func(a: Dictionary) -> bool: return a.faction != 0)
	c.state.factions[0].gold = 300 + 300 # one batch of ten at 30 g, then the floor
	T.eq(CampaignAI.promote(c, 0, 0, 300), 10, "one batch")
	T.eq(_men_of(c, 0, "swordsman"), 10, "into the swordsman: none of them yet")


func test_the_computer_keeps_its_gold_above_the_floor() -> void:
	var c := _rich()
	c.state.cities[0].garrison = { recruit = 100 }
	c.state.factions[0].gold = 1100 # batches of ten at 30 g: 800, 500, then 200 is under the floor
	var n := CampaignAI.promote(c, 0, 0, CampaignData.AI.promote_keep)
	T.eq(n, 20, "two batches, the third would take the gold under the floor")
	T.ok(c.state.factions[0].gold >= CampaignData.AI.promote_keep, "gold stays at or above promote_keep")


func test_the_computer_respects_the_barracks_tier() -> void:
	var c := _rich()
	c.state.cities[0].buildings.barracks = 1
	c.state.cities[0].garrison = { recruit = 100 }
	T.eq(CampaignAI.promote(c, 0, 0, 0), 0, "barracks 1 promotes nobody")
	c.state.cities[0].buildings.barracks = 2
	c.state.cities[0].garrison = { spearman = 100 }
	T.eq(CampaignAI.promote(c, 0, 0, 0), 0, "a tier 3 target needs barracks 3")


func test_the_dead_computer_promotes_too() -> void:
	var c := _rich()
	c.state.cities[2].garrison = { swarm = 100 }
	T.eq(CampaignAI.promote(c, 1, 2, 0), 100, "a Ghoul has one choice")
	T.eq(c.state.cities[2].garrison, { ossuary_guard = 100 }, "the Ossuary Guard")


func test_economy_promotes_in_the_muster_city_after_hiring() -> void:
	var c := _rich()
	c.state.cities[2].garrison = { swarm = 300 }
	c.state.cities[2].buildings = { keep = 3, barracks = 2 } # hires only ghouls at barracks 1
	c.state.factions[1].gold = 100000 # more than the upkeep rule lets it hire
	var before: int = c.state.factions[1].gold
	CampaignAI.economy(c, 1)
	T.ok(_men_of(c, 1, "ossuary_guard") > 0, "some Ossuary Guards: %s" % [c.troops(1)])
	T.ok(c.state.factions[1].gold < before, "gold was spent")
