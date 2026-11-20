extends RefCounted
## Campaign rules: city actions, roads, turn loop, win and loss.


func fresh() -> Campaign:
	return Campaign.create(1)


func next_turn(c: Campaign) -> Dictionary:
	c.end_turn()
	return c.advance()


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


func test_recruit_batch() -> void:
	var c := fresh()
	T.ok(c.recruit(0, "recruit"), "ok")
	T.eq(c.state.cities[0].garrison.recruit, 70, "+10")
	T.eq(c.state.factions[0].gold, 200, "400 - 200")


func test_recruit_needs_barracks_level() -> void:
	var c := fresh()
	T.eq(c.can_recruit(0, "squire"), "Needs barracks level 2", "squire needs barracks 2")
	T.ok(not c.recruit(0, "squire"), "refused")
	T.eq(c.can_recruit(0, "swarm"), "Not available here", "not a Humans troop")


func test_recruit_without_gold_changes_nothing() -> void:
	var c := fresh()
	c.state.factions[0].gold = 199
	T.ok(not c.recruit(0, "recruit"), "refused")
	T.eq(c.state.factions[0].gold, 199, "gold same")
	T.eq(c.state.cities[0].garrison.recruit, 60, "garrison same")


func test_promote() -> void:
	var c := fresh()
	c.state.cities[0].buildings.barracks = 2
	T.eq(c.promote(0, "recruit", 10), 10, "ten promoted")
	T.eq(c.state.cities[0].garrison.recruit, 50, "recruits left")
	T.eq(c.state.cities[0].garrison.spearman, 10, "spearmen made")
	T.eq(c.state.factions[0].gold, 100, "400 - 300")
	c.state.factions[0].gold = 65
	T.eq(c.promote(0, "recruit", 10), 2, "gold limits it")


func test_promote_needs_barracks_level() -> void:
	T.eq(fresh().promote(0, "recruit", 10), 0, "barracks 1")


func test_transfer_only_in_own_city() -> void:
	var c := fresh()
	var id: int = c.state.armies[0].id
	T.eq(c.transfer(id, "recruit", 20, false), 20, "army to garrison")
	T.eq(c.state.cities[0].garrison.recruit, 80, "garrison")
	T.eq(c.state.armies[0].units.recruit, 40, "army")
	T.eq(c.transfer(id, "recruit", 15, true), 15, "garrison to army")
	T.eq(c.transfer(id, "recruit", 999, false), 55, "limited to what is there")
	c.state.armies[0].node = 4
	T.eq(c.transfer(id, "recruit", 5, false), 0, "army off the city")
	c.state.armies[0].node = 2 # an enemy city
	T.eq(c.transfer(id, "recruit", 5, true), 0, "not own city")


func test_path_and_move() -> void:
	var c := fresh()
	T.eq(c.path(0, 1), [0, 4, 5, 1] as Array[int], "road")
	T.eq(c.path(2, 9), [2, 12, 3, 9] as Array[int], "tie by lower index")
	var r := c.move_army(0, 1)
	T.eq(r, { }, "no battle")
	T.eq(c.state.armies[0].node, 5, "two steps a turn")
	T.eq(c.state.armies[0].moves_left, 0, "spent")
	T.eq(c.state.armies[0].target, 1, "target kept")
	T.eq(c.move_army(0, 1), { }, "no moves left, nothing happens")
	T.eq(c.state.armies[0].node, 5, "stayed")


func test_take_the_empty_ruin() -> void:
	var c := fresh()
	c.move_army(0, 1)
	next_turn(c)
	T.eq(c.move_army(0, 1), { }, "no battle")
	T.eq(c.state.armies[0].node, 1, "arrived")
	T.eq(c.state.cities[1].owner, 0, "taken")
	T.eq(c.state.armies[0].target, -1, "target cleared on arrival")


func test_income() -> void:
	var c := fresh()
	for i in [2, 3]: # the computer would spend the Dead's gold in its turn on troops and buildings
		for b in ["barracks", "range", "stable", "keep"]:
			c.state.cities[i].buildings[b] = 0
	for ct: Dictionary in c.state.cities:
		ct.garrison = { } # no troops, no upkeep (test_upkeep has the sums)
	c.state.armies[0].units = { }
	next_turn(c)
	T.eq(c.state.turn, 2, "new round")
	T.eq(c.state.factions[0].gold, 400 + 50 + 40, "one city, market 1")
	T.eq(c.state.factions[1].gold, 300 + 100 + 80, "two cities, market 1 each")
	T.eq(c.state.armies[0].moves_left, CampaignData.ARMY_MOVES, "moves reset")


func test_enemy_city_starts_a_siege() -> void:
	var c := fresh()
	c.state.armies[0].node = 9
	var r := c.move_army(0, 3)
	T.eq(r, { kind = "siege_started", city = 3 }, "a siege, no battle")
	T.eq(c.state.armies[0].node, 3, "the army stands on the city's node")
	T.eq(c.state.pending_battle, { }, "nothing pending")
	T.eq(c.siege_of(3).armies, [0], "besieging")
	T.eq(c.advance().kind, "turn", "the turn goes on")
	T.ok(T.storm(c, 3).has("kind"), "the assault is the battle")
	T.eq(c.advance().kind, "battle", "advance hands it over first")


func test_enemy_army_starts_a_field_battle() -> void:
	var c := fresh()
	var d := c.add_army(1, 4, { swarm = 10 })
	var b := c.move_army(0, 1)
	T.eq(c.state.armies[0].node, 4, "stops on the enemy")
	T.eq(b.kind, "field", "field")
	T.eq(b.city, -1, "no city")
	T.eq(b.defender_armies, [d], "defender armies")
	T.eq(b.defender_faction, 1, "defender faction")
	T.eq(c.move_army(0, 1), { }, "no second battle while one is pending")


func test_lose_when_home_falls() -> void:
	var c := fresh()
	c.state.cities[0].owner = 1
	T.eq(c.advance(), { kind = "over", winner = 1 }, "lost")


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
	c.state.armies[0].units = { spearman = 60, archer = 30 }
	c.add_army(1, 4, { swarm = 200 })
	var field := 0
	for round in 10:
		for id in [0, 1]:
			var i := c.army_index(id)
			var j := c.army_index(1 - id)
			if i < 0 or j < 0:
				continue
			c.move_army(id, c.state.armies[j].node)
			if not c.state.pending_battle.is_empty():
				field += 1 if c.state.pending_battle.kind == "field" else 0
				c.auto_resolve()
		var seen := { }
		for a: Dictionary in c.state.armies:
			if c.state.city_at(a.node) < 0:
				T.ok(
					seen.get(a.node, a.faction) == a.faction,
					"round %d: hostile armies on node %d" % [round, a.node],
				)
			seen[a.node] = a.faction
		c._new_round()
	T.ok(field >= 1, "a field battle was fought (%d)" % field)
