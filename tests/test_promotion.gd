extends RefCounted
## Phase 7 Task 6, Rulings 6, 7, 8, 9, 14, 15: promotion with a choice (`next` is a list), the tier rule (tier t needs barracks
## level t), `unit_value` through the lists, the hiring batches and the computer's promotion. Harrowgate (city 0) is the
## Humans', Vellmoor (city 2) the Dead's. Phase E Task 13: promotion moves one whole regiment (its id), so the
## expected numbers are the regiment sizes from the data.


func _rich() -> Campaign:
	var c := Campaign.create(1)
	for i in [0, 2]:
		c.state.cities[i].buildings = { keep = 3, barracks = 3 }
		c.state.cities[i].garrison_regiments = c.state.new_regiments({ })
	c.state.factions[0].gold = 1000000
	c.state.factions[1].gold = 1000000
	return c


## Sets `city`'s whole garrison from unit counts (phase E: they become regiments).
func _garrison(c: Campaign, city: int, counts: Dictionary) -> void:
	c.state.cities[city].garrison_regiments = c.state.new_regiments(counts)


## The men per key of a regiment list.
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


## Every (source, target) pair of the data.
func _pairs() -> Array:
	var out := []
	for k: String in GameData.UNITS:
		for to: String in GameData.UNITS[k].get("next", []):
			out.append([k, to])
	return out


## Whether `key` is a troop of a faction that holds a town in the campaign (a foreign regiment promotes nowhere:
## phase D Part 2 mixed armies).
func _campaign_troop(key: String) -> bool:
	return String(GameData.UNITS[key].faction) in ["humans", "dead"]


func test_next_is_a_list_of_units_one_tier_up() -> void:
	T.ok(_pairs().size() == 30, "the four rosters have their promotions (the Beasts 5, the Cult 4; the Dead's second choices add 6, the Crown 3): %d" % _pairs().size())
	for p in _pairs():
		var src: Dictionary = GameData.UNITS[p[0]]
		var dst: Dictionary = GameData.UNITS[p[1]]
		T.ok(src.has("up"), p[0] + " has a promotion price")
		T.eq(dst.tier, src.tier + 1, "%s to %s is one tier up" % p)
		T.eq(dst.faction, src.faction, "%s to %s stays in the faction" % p)
		T.ok(not dst.has("cost"), p[1] + " is not hired")


func test_every_choice_promotes_into_its_target_at_the_sources_price() -> void:
	for p in _pairs():
		if not _campaign_troop(p[0]):
			continue # a troop of a faction with no town is not promoted at home (phase D Part 2 mixed armies)
		var c := _rich()
		var f: int = 0 if GameData.UNITS[p[0]].faction == "humans" else 1
		var city := 0 if f == 0 else 2
		var n := Regiments.size_of(p[0]) # one whole regiment (phase E)
		_garrison(c, city, { p[0]: n })
		var rid: int = c.state.cities[city].garrison_regiments[0].id
		var gold: int = c.state.factions[f].gold
		T.ok(c.promote(city, rid, p[1]), "%s to %s" % p)
		T.eq(_counts(c.state.cities[city].garrison_regiments).get(p[1], 0), n, "%s arrived" % p[1])
		T.ok(not _counts(c.state.cities[city].garrison_regiments).has(p[0]), "%s left" % p[0])
		T.eq(gold - c.state.factions[f].gold, n * GameData.UNITS[p[0]].up, "%s: the source's up, the whole regiment" % p[0])


## Phase D Part 2 mixed armies: a regiment of another faction's troop is not promoted in a town that is not its own.
func test_a_foreign_regiment_is_not_promoted_at_home() -> void:
	var c := _rich()
	var n := Regiments.size_of("brute")
	_garrison(c, 2, { brute = n }) # a Beasts troop in a Dead town
	var rid: int = c.state.cities[2].garrison_regiments[0].id
	var gold: int = c.state.factions[1].gold
	T.ok(not c.promote(2, rid, "gorehorn"), "a Beasts regiment is not promoted in a Dead town")
	T.eq(_counts(c.state.cities[2].garrison_regiments), { brute = n }, "nothing moved")
	T.eq(c.state.factions[1].gold, gold, "and no gold paid")


func test_a_target_that_is_not_a_choice_is_refused() -> void:
	var c := _rich()
	var n := Regiments.size_of("recruit")
	_garrison(c, 0, { recruit = n })
	var rid: int = c.state.cities[0].garrison_regiments[0].id
	T.ok(not c.promote(0, rid, "knight"), "knight is not a choice of the recruit")
	T.ok(not c.promote(0, rid, "nonsense"), "nor a key that does not exist")
	T.eq(_counts(c.state.cities[0].garrison_regiments), { recruit = n }, "nothing moved")
	T.ok(c.promote(0, rid), "no target given: the first choice")
	T.eq(_counts(c.state.cities[0].garrison_regiments), { spearman = n }, "which is the spearman")


func test_tier_three_needs_barracks_three() -> void:
	for p in _pairs():
		if not _campaign_troop(p[0]):
			continue # no town of its own to be promoted in (phase D Part 2 mixed armies)
		var tier: int = GameData.UNITS[p[1]].tier
		var f: int = 0 if GameData.UNITS[p[0]].faction == "humans" else 1
		var city := 0 if f == 0 else 2
		for level in range(1, 4):
			var c := _rich()
			c.state.cities[city].buildings.barracks = level
			_garrison(c, city, { p[0]: Regiments.size_of(p[0]) })
			var rid: int = c.state.cities[city].garrison_regiments[0].id
			var want := level >= tier
			T.eq(c.promote(city, rid, p[1]), want, "%s to %s (tier %d) with barracks %d" % [p[0], p[1], tier, level])


## Phase 8 Part 2 Task 3: a Dead tier 2 troop promotes to its tier 3 (its `next`) with the promoting building (barracks) at 3.
func test_a_dead_t2_promotes_to_its_tier_three_at_barracks_three() -> void:
	for pair: Array in [["ossuary_guard", "deathless_guard"], ["gravebow", "wight_archer"], ["barrow_rider", "doom_rider"]]:
		var c := _rich()
		var n := Regiments.size_of(pair[0])
		_garrison(c, 2, { pair[0]: n })
		var rid: int = c.state.cities[2].garrison_regiments[0].id
		c.state.cities[2].buildings.barracks = 2
		T.ok(not c.promote(2, rid, pair[1]), "%s needs barracks 3" % pair[1])
		T.eq(_counts(c.state.cities[2].garrison_regiments).get(pair[0], 0), n, "%s still there" % pair[0])
		c.state.cities[2].buildings.barracks = 3
		var gold: int = c.state.factions[1].gold
		T.ok(c.promote(2, rid, pair[1]), "%s promotes at barracks 3" % pair[1])
		T.eq(_counts(c.state.cities[2].garrison_regiments).get(pair[1], 0), n, "%s arrived" % pair[1])
		T.eq(gold - c.state.factions[1].gold, n * GameData.UNITS[pair[0]].up, "%s paid the whole regiment's up" % pair[0])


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
	for k in ["knight", "halberdier", "lamp_sister", "ram", "gravedigger", "deathless_guard", "bone_spear"]:
		var f: int = 0 if GameData.UNITS[k].faction == "humans" else 1
		var city := 0 if f == 0 else 2
		var n := Regiments.size_of(k)
		_garrison(c, city, { k: n })
		var rid: int = c.state.cities[city].garrison_regiments[0].id
		T.ok(not c.promote(city, rid), k + " goes no further")
		T.eq(_counts(c.state.cities[city].garrison_regiments), { k: n }, k + " is untouched")


## The independent count: the hire price of the root plus the `up` of each step on the way.
func _walk(key: String) -> Array:
	for k: String in GameData.UNITS:
		if key in GameData.UNITS[k].get("next", []):
			var up: Array = _walk(k)
			return [up[0], up[1] + GameData.UNITS[k].up]
	return [GameData.UNITS[key].get("cost", 0), 0]


func test_unit_value_is_hire_plus_the_promotions_on_the_path() -> void:
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("structure", false) or GameData.UNITS[k].cls == "hero" or GameData.UNITS[k].get("summoned", false):
			continue # a summoned troop is never hired, so it has no value; a hero type is not hired by price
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


## Whole regiments (phase E): two full recruit regiments, gold for both, split evenly between the two choices.
func test_the_computer_splits_its_promotions_between_the_choices() -> void:
	var c := _rich()
	var size := Regiments.size_of("recruit")
	_garrison(c, 0, { recruit = 2 * size })
	c.state.armies = c.state.armies.filter(func(a: Dictionary) -> bool: return a.faction != 0)
	c.state.factions[0].gold = CampaignData.AI.promote_keep + 2 * size * GameData.UNITS.recruit.up # enough for both whole regiments
	T.eq(CampaignAI.promote(c, 0, 0, CampaignData.AI.promote_keep), 2 * size, "both whole regiments promoted (was 100 in tens)")
	var s := _men_of(c, 0, "spearman")
	var w := _men_of(c, 0, "swordsman")
	T.eq(s + w, 2 * size, "both regiments promoted")
	T.ok(absi(s - w) <= size, "split %d / %d" % [s, w])


## One whole regiment of recruits: the thinnest choice (the swordsman, none yet) gets it.
func test_the_computer_fills_the_thinner_choice_first() -> void:
	var c := _rich()
	var size := Regiments.size_of("recruit")
	_garrison(c, 0, { recruit = size, spearman = size })
	c.state.armies = c.state.armies.filter(func(a: Dictionary) -> bool: return a.faction != 0)
	c.state.factions[0].gold = CampaignData.AI.promote_keep + size * GameData.UNITS.recruit.up # one whole regiment, then the floor
	T.eq(CampaignAI.promote(c, 0, 0, CampaignData.AI.promote_keep), size, "one whole regiment (was a batch of ten)")
	T.eq(_men_of(c, 0, "swordsman"), size, "into the swordsman: none of them yet")


## Gold for one whole regiment above the floor: the second would take it under.
func test_the_computer_keeps_its_gold_above_the_floor() -> void:
	var c := _rich()
	var size := Regiments.size_of("recruit")
	_garrison(c, 0, { recruit = 2 * size })
	var keep: int = CampaignData.AI.promote_keep
	c.state.factions[0].gold = keep + size * GameData.UNITS.recruit.up # one whole regiment, the second would take the gold under the floor
	var n := CampaignAI.promote(c, 0, 0, keep)
	T.eq(n, size, "one whole regiment (was two batches), the third would take the gold under the floor")
	T.ok(c.state.factions[0].gold >= keep, "gold stays at or above promote_keep")


func test_the_computer_respects_the_barracks_tier() -> void:
	var c := _rich()
	var size := Regiments.size_of("recruit")
	c.state.cities[0].buildings.barracks = 1
	_garrison(c, 0, { recruit = size })
	T.eq(CampaignAI.promote(c, 0, 0, 0), 0, "barracks 1 promotes nobody")
	c.state.cities[0].buildings.barracks = 2
	_garrison(c, 0, { spearman = size })
	T.eq(CampaignAI.promote(c, 0, 0, 0), 0, "a tier 3 target needs barracks 3")


func test_the_dead_computer_promotes_too() -> void:
	var c := _rich()
	_garrison(c, 2, { swarm = 100 })
	T.eq(CampaignAI.promote(c, 1, 2, 0), 200, "a Ghoul goes up its line: to the Ossuary Guard, then its tier 3")
	T.eq(_counts(c.state.cities[2].garrison_regiments), { deathless_guard = 100 }, "the Deathless Guard")


func test_economy_promotes_in_the_muster_city_after_hiring() -> void:
	var c := _rich()
	_garrison(c, 2, { swarm = 300 })
	c.state.cities[2].buildings = { keep = 3, barracks = 2 } # hires only ghouls at barracks 1
	c.state.factions[1].gold = 100000 # more than the upkeep rule lets it hire
	var before: int = c.state.factions[1].gold
	CampaignAI.economy(c, 1)
	T.ok(_men_of(c, 1, "ossuary_guard") > 0, "some Ossuary Guards: %s" % [c.troops(1)])
	T.ok(c.state.factions[1].gold < before, "gold was spent")
