extends RefCounted
## Campaign rules: city actions, roads, turn loop, win and loss.


func fresh() -> Campaign:
	return Campaign.create(1)


func next_turn(c: Campaign) -> Dictionary:
	c.end_turn()
	return c.advance()


## The men per key of a regiment list (phase E: armies and garrisons hold regiments `{id, key, men}`).
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


## Replaces `city`'s garrison / army `i` from unit counts.
func _garrison(c: Campaign, city: int, counts: Dictionary) -> void:
	c.state.cities[city].garrison_regiments = c.state.new_regiments(counts)


func _army(c: Campaign, i: int, counts: Dictionary) -> void:
	c.state.armies[i].regiments = c.state.new_regiments(counts)


## The first garrison regiment of `key` in `city`, {} when there is none.
func _reg(c: Campaign, city: int, key: String) -> Dictionary:
	for r: Dictionary in c.state.cities[city].garrison_regiments:
		if r.key == key:
			return r
	return { }


func test_build_takes_turns_and_gold() -> void:
	var c := fresh()
	c.state.cities[0].buildings.keep = 2 # the plan's test builds market 2 under keep 1, which the keep rule forbids
	T.ok(c.start_build(0, "market"), "started")
	T.eq(c.state.factions[0].gold, 150, "400 - 250")
	for i in 2:
		next_turn(c)
	T.eq(c.state.cities[0].buildings.market, 1, "not done after 2 turns")
	next_turn(c)
	T.eq(c.state.cities[0].buildings.market, 2, "done after 3 turns")
	T.eq(c.state.cities[0].building, { }, "slot free again")


func test_one_build_at_a_time() -> void:
	var c := fresh()
	c.state.cities[0].buildings.keep = 2
	c.start_build(0, "market")
	T.eq(c.can_build(0, "barracks"), "Already building", "second refused")
	T.ok(not c.start_build(0, "barracks"), "start_build refuses too")


func test_building_capped_by_keep() -> void:
	T.eq(fresh().can_build(0, "barracks"), "Needs keep level 2", "keep 1")


func test_highest_level_and_gold() -> void:
	var c := fresh()
	c.state.cities[0].buildings.keep = 3
	c.state.cities[0].buildings.wall = 2
	T.eq(c.can_build(0, "wall"), "Highest level", "wall maxed")
	c.state.factions[0].gold = 10
	T.eq(c.can_build(0, "market"), "Not enough gold", "poor")
	T.eq(c.state.factions[0].gold, 10, "nothing paid")
	T.eq(c.can_build(0, "nonsense"), "Unknown building", "bad key")


func test_recruit_whole_regiment() -> void:
	var c := fresh()
	var size := Regiments.size_of("recruit")
	var before: int = _counts(c.state.cities[0].garrison_regiments).get("recruit", 0)
	c.state.factions[0].gold = 10000 # a whole regiment of 60 costs 1200, more than the start gold of 400
	var gold: int = c.state.factions[0].gold
	T.ok(c.recruit(0, "recruit"), "ok")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), before + size, "one whole regiment of %d (was +10)" % size)
	T.eq(gold - c.state.factions[0].gold, GameData.UNITS.recruit.cost * size, "cost x size (was 10 x cost)")


func test_recruit_needs_stable_level() -> void:
	var c := fresh()
	T.eq(c.can_recruit(0, "squire"), "Needs stable level 2", "squire needs stable 2")
	T.ok(not c.recruit(0, "squire"), "refused")
	T.eq(c.can_recruit(0, "swarm"), "Not available here", "not a Humans troop")


func test_recruit_without_gold_changes_nothing() -> void:
	var c := fresh()
	c.state.factions[0].gold = GameData.UNITS.recruit.cost * Regiments.size_of("recruit") - 1 # one gold short of a whole regiment
	var before: int = _counts(c.state.cities[0].garrison_regiments).get("recruit", 0)
	T.ok(not c.recruit(0, "recruit"), "refused")
	T.eq(c.state.factions[0].gold, GameData.UNITS.recruit.cost * Regiments.size_of("recruit") - 1, "gold same")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), before, "garrison same")


func test_promote() -> void:
	var c := fresh()
	c.state.cities[0].buildings.barracks = 2
	var reg := _reg(c, 0, "recruit") # the start garrison has one recruit regiment of 60
	var size: int = reg.men
	c.state.factions[0].gold = 10000 # a whole regiment costs size x up, more than the start gold
	var gold: int = c.state.factions[0].gold
	T.ok(c.promote(0, reg.id), "the whole recruit regiment promoted (was ten)")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), 60 - size, "recruits left")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("spearman", 0), size, "spearmen made")
	T.eq(gold - c.state.factions[0].gold, size * GameData.UNITS.recruit.up, "up x the regiment's men")
	# a whole regiment or nothing: one gold short and nothing changes
	var hunter := _reg(c, 0, "hunter")
	c.state.factions[0].gold = hunter.men * GameData.UNITS.hunter.up - 1
	var before := _counts(c.state.cities[0].garrison_regiments)
	T.ok(not c.promote(0, hunter.id), "gold short of the whole regiment: refused")
	T.eq(_counts(c.state.cities[0].garrison_regiments), before, "nothing changed")


func test_promote_needs_barracks_level() -> void:
	var c := fresh()
	T.ok(not c.promote(0, _reg(c, 0, "recruit").id), "barracks 1")


func test_transfer_only_in_own_city() -> void:
	var c := fresh()
	var id: int = c.state.armies[0].id
	var army: Array = c.state.armies[0].regiments
	var reg := { }
	for r: Dictionary in army:
		if r.key == "recruit":
			reg = r
	T.ok(c.transfer(id, reg.id, false), "the army's recruit regiment to the garrison")
	T.eq(_counts(c.state.cities[0].garrison_regiments).get("recruit", 0), 60 + reg.men, "garrison grew by the regiment's men")
	T.eq(_counts(army).get("recruit", 0), 60 - reg.men, "the army lost them")
	T.ok(c.transfer(id, reg.id, true), "the same regiment back to the army")
	T.eq(_counts(army).get("recruit", 0), 60, "the army has its regiment again")
	T.ok(not c.transfer(id, 99999, false), "an unknown regiment id moves nothing")
	c.state.armies[0].cell = c.node_cell(4)
	T.ok(not c.transfer(id, reg.id, false), "army off the city")
	c.state.armies[0].cell = c.node_cell(2) # an enemy city
	T.ok(not c.transfer(id, reg.id, true), "not own city")


func test_path_and_move() -> void:
	var c := fresh()
	var r := c.move_to_node(0, 1)
	T.eq(r, { }, "no battle")
	var a: Dictionary = c.state.armies[0]
	var at: Vector2i = c.node_cell(1)
	if a.cell != at: # measured: the 33 cells of road cost more than 8 points
		T.eq(a.target, at, "target kept")
		T.ok(a.points < CampaignData.ARMY_POINTS, "the turn's points are spent")
	var stuck: Vector2i = a.cell
	a.points = 0.0
	T.eq(c.move_to_node(a.id, 1), { }, "no points, nothing happens")
	T.eq(a.cell, stuck, "stayed")


func test_take_the_empty_ruin() -> void:
	var c := fresh()
	var rounds := 0
	while c.state.armies[0].cell != c.node_cell(1) and rounds < 6:
		c.move_to_node(0, 1)
		if c.state.armies[0].cell == c.node_cell(1):
			break
		next_turn(c)
		rounds += 1
	T.eq(c.state.armies[0].cell, c.node_cell(1), "arrived")
	T.eq(c.state.cities[1].owner, 0, "taken")
	T.eq(c.state.armies[0].target, Campaign.NO_CELL, "target cleared on arrival")


func test_income() -> void:
	var c := fresh()
	for i in [2, 3]: # the computer would spend the Dead's gold in its turn on troops and buildings
		for b in ["barracks", "range", "stable", "keep"]:
			c.state.cities[i].buildings[b] = 0
	for ct: Dictionary in c.state.cities:
		ct.garrison_regiments = c.state.new_regiments({ }) # no troops, no upkeep (test_upkeep has the sums)
	c.state.armies[0].regiments = c.state.new_regiments({ })
	next_turn(c)
	T.eq(c.state.turn, 2, "new round")
	# the lone hero left in the Humans' army pays HERO_UPKEEP (phase D Part 2)
	T.eq(c.state.factions[0].gold, 400 + 50 + 40 - ceili(CampaignData.HERO_UPKEEP), "one city, market 1, a hero's upkeep")
	T.eq(c.state.factions[1].gold, 300 + 100 + 80, "two cities, market 1 each")
	T.eq(c.state.armies[0].points, CampaignData.ARMY_POINTS, "points reset")


func test_enemy_city_starts_a_siege() -> void:
	var c := fresh()
	c.state.armies[0].cell = c.node_cell(9)
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 10.0
	var r := c.move_to_node(0, 3)
	T.eq(r, { kind = "siege_started", city = 3 }, "a siege, no battle")
	T.eq(c.state.armies[0].cell, c.node_cell(3), "the army stands on the city's cell")
	T.eq(c.state.pending_battle, { }, "nothing pending")
	T.eq(c.siege_of(3).armies, [0], "besieging")
	T.eq(c.advance().kind, "turn", "the turn goes on")
	T.ok(T.storm(c, 3).has("kind"), "the assault is the battle")
	T.eq(c.advance().kind, "battle", "advance hands it over first")


func test_enemy_army_starts_a_field_battle() -> void:
	var c := fresh()
	var plan := c.plan(0, c.node_cell(1))
	var stop: Vector2i = plan.cells[plan.ends[0]]
	var d: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = stop, units = { swarm = 10 }, hero = "" })
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 10.0
	c.attack_army(0, d) # the new rule: an attack order follows the foe and fights it in the field
	var b := c.state.pending_battle
	T.eq(_cheb(c.state.armies[0].cell, stop), 1, "stops next to the enemy")
	T.eq(b.kind, "field", "field")
	T.eq(b.city, -1, "no city")
	T.eq(b.defender_armies, [d], "defender armies")
	T.eq(b.defender_faction, 1, "defender faction")
	T.eq(c.move_to_node(0, 1), { }, "no second battle while one is pending")


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func test_lose_when_home_falls() -> void:
	var c := fresh()
	c.state.cities[0].owner = 1
	T.eq(c.advance(), { kind = "over", winner = 1 }, "lost")


## BUG-03 (owner): a lost home town is not the end while the faction holds another town.
func test_home_lost_but_another_town_held_goes_on() -> void:
	var c := fresh()
	c.state.cities[0].owner = 1
	c.state.cities[1].owner = 0
	T.eq(c.advance().get("kind"), "turn", "still playing with one town left")
	T.ok(c.state.factions[0].alive, "alive")
	c.state.cities[1].owner = 1
	T.eq(c.advance(), { kind = "over", winner = 1 }, "out with no town left")


## A burnt home (owner -1) with no other town names the strongest survivor, never -1.
func test_burnt_last_town_names_a_winner() -> void:
	var c := fresh()
	c._burn(0, 1)
	T.eq(c.advance(), { kind = "over", winner = 1 }, "the burner wins")


func test_win_when_no_enemy_city() -> void:
	var c := fresh()
	c.state.cities[2].owner = 0
	c.state.cities[3].owner = 0
	c.add_army(1, 4, { swarm = 10 })
	T.eq(c.advance(), { kind = "over", winner = 0 }, "won")
	T.ok(not c.state.factions[1].alive, "dead faction not alive")
	T.eq(c.state.armies.size(), 1, "its armies removed")


func test_two_human_factions_each_get_a_turn() -> void:
	var c := fresh()
	c.state.factions[1].controller = "human"
	T.eq(c.advance(), { kind = "turn", faction = 0 }, "first")
	T.eq(c.advance(), { kind = "turn", faction = 0 }, "still first until it ends")
	T.eq(next_turn(c), { kind = "turn", faction = 1 }, "second")
	T.eq(c.state.turn, 1, "same round")
	T.eq(next_turn(c), { kind = "turn", faction = 0 }, "next round")
	T.eq(c.state.turn, 2, "round counted")


func test_computer_turn_is_skipped_and_dead_faction_too() -> void:
	var c := fresh()
	T.eq(c.advance(), { kind = "turn", faction = 0 }, "human first")
	c.state.factions[1].alive = false
	c.state.cities[2].owner = 0 # keep the game going: the dead still own city 3
	T.eq(next_turn(c), { kind = "turn", faction = 0 }, "dead skipped, new round")
	T.eq(c.state.turn, 2, "round")


func test_all_computer_advance_returns_each_round() -> void:
	var c := fresh()
	c.state.factions[0].controller = "ai"
	for i in 5:
		T.eq(c.advance(), { kind = "round", turn = i + 2 }, "round %d" % i)


func test_rng_state_survives_a_save() -> void:
	var c := fresh()
	var a := c.next_seed()
	var back := Campaign.from_state(CampaignState.from_dict(c.state.to_dict()))
	T.eq(back.next_seed(), c.next_seed(), "same next number after reload")
	T.ok(a != c.next_seed(), "numbers move on")


## Task 11: beaten armies retreat, so after any field battle no two hostile armies stand on one node that is not a city
## (a siege is such a node). The Humans' and the Dead's armies march at each other for ten rounds; every battle is calculated
## (the guard that it can fail: without Campaign._retreat the loser stays on the battle node). At least one field battle must happen.
func test_no_hostile_armies_share_a_node_after_field_battles() -> void:
	var c := fresh()
	c.state.armies[0].regiments = c.state.new_regiments({ spearman = 60, archer = 30 })
	c.add_army(1, 4, { swarm = 200 })
	var field := 0
	for round in 10:
		for id in [0, 1]:
			var i := c.army_index(id)
			var j := c.army_index(1 - id)
			if i < 0 or j < 0:
				continue
			c.move_army(id, c.state.armies[j].cell)
			if not c.state.pending_battle.is_empty():
				field += 1 if c.state.pending_battle.kind == "field" else 0
				c.auto_resolve()
		var seen := { }
		for a: Dictionary in c.state.armies:
			if c.state.city_at_cell(a.cell) < 0:
				T.ok(
					seen.get(a.cell, a.faction) == a.faction,
					"round %d: hostile armies on cell %s" % [round, a.cell],
				)
			seen[a.cell] = a.faction
		c._new_round()
	T.ok(field >= 1, "a field battle was fought (%d)" % field)
