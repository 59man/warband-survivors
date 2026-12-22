extends RefCounted
## The siege on the campaign map: an army that marches onto a walled enemy city besieges it; each round costs food,
## builds ladders, wears the besieger down; assault starts the battle. Empty cities are taken on arrival.

const DIR := "user://test_campaign_siege"
const TOWN := 3 # Duskhallow: Dead, a town, wall 1; node 3, the Humans' army starts three steps away at node 9


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


## The Humans' army (id 0) has marched onto Duskhallow and besieges it.
func besieging() -> Campaign:
	var c := Campaign.create(1)
	for f: Dictionary in c.state.factions:
		f.gold = 1000000 # the start armies are far above the support: with no gold to pay they would desert (test_upkeep)
	# the besieged side must eat for these food and hunger rules: a rival Humans holder (the Dead never starve, test_bones)
	c.state.factions[1].key = "humans"
	c.state.armies[0].cell = c.node_cell(9)
	var r := _go(c, 0, TOWN)
	T.eq(r.get("kind"), "siege_started", "the march starts a siege")
	return c


## Moves an army with the whole turn (and more) of points: the old two road steps, on cells.
func _go(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 10.0
	return c.move_to_node(id, node)


func men(a: Dictionary) -> int:
	return Regiments.men(a.regiments)


## The men per key of a regiment list (phase E: armies and garrisons hold regiments).
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


## Sets city `city`'s whole garrison / army `i` from unit counts (they become regiments).
func _garrison(c: Campaign, city: int, units: Dictionary) -> void:
	c.state.cities[city].garrison_regiments = c.state.new_regiments(units)


func _army(c: Campaign, i: int, units: Dictionary) -> void:
	c.state.armies[i].regiments = c.state.new_regiments(units)


func test_march_onto_a_walled_city_besieges_it() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	var r := _go(c, 0, TOWN)
	T.eq(r, { kind = "siege_started", city = TOWN }, "returned")
	T.eq(c.state.armies[0].cell, c.node_cell(3), "the army stands on the city's node")
	T.eq(c.state.pending_battle, { }, "no battle")
	T.eq(c.siege_of(TOWN).armies, [0], "the siege has the army")
	T.eq(c.siege_of(TOWN).faction, 0, "of its faction")
	T.eq(c.besieged_city(0), TOWN, "the army knows its city")
	T.eq(c.state.armies[0].target, Campaign.NO_CELL, "no target: it stays")
	T.eq(c.state.cities[TOWN].food, CampaignData.FOOD.town, "the city starts with full food")
	T.eq(c.siege_of(0), { }, "an own city is not besieged")
	T.eq(c.besieged_city(99), -1, "no such army")


func test_a_round_costs_food_and_builds_ladder_points() -> void:
	var c := besieging()
	var n := men(c.state.armies[0])
	c._new_round()
	T.eq(c.state.cities[TOWN].food, CampaignData.FOOD.town - 1, "food down by one")
	T.near(
		c.siege_of(TOWN).ladder_points,
		n * CampaignData.LADDER_POINTS,
		0.001,
		"points by the men",
	)
	T.eq(c.siege_of(TOWN).turns, 1, "one turn")


func test_assault_needs_ladders() -> void:
	var c := besieging()
	T.ok(not c.can_assault(TOWN), "no ladders")
	T.eq(c.ladders(TOWN), 0, "0 ladders")
	c.state.cities[TOWN].siege.ladder_points = CampaignData.LADDER_COST * CampaignData.LADDERS_TO_ASSAULT
	T.eq(c.ladders(TOWN), CampaignData.LADDERS_TO_ASSAULT, "ladders from points")
	T.ok(c.can_assault(TOWN), "enough ladders")
	c.state.cities[TOWN].siege.ladder_points = 100000.0
	T.eq(
		c.ladders(TOWN),
		CityLayouts.BY_SIZE.town.ladders.size(),
		"capped at the layout's ladder spots",
	)
	T.ok(not c.can_assault(0), "not a siege")


func test_a_charger_can_assault_on_arrival() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	var id := c.add_army(1, 4, { charger = 1 })
	T.eq(_go(c, id, 0).get("kind"), "siege_started", "Harrowgate is besieged")
	T.eq(c.ladders(0), 0, "no ladders yet")
	T.ok(c.can_assault(0), "a unit that breaks walls is enough on the arrival turn")
	T.ok(not besieging().can_assault(TOWN), "without one not")


func test_starvation_after_the_food_is_gone() -> void:
	var c := besieging()
	_garrison(c, TOWN, { swarm = 600, shooter = 60, charger = 3 })
	c.state.cities[TOWN].food = 1
	c._new_round()
	T.eq(
		_counts(c.state.cities[TOWN].garrison_regiments),
		{ swarm = 600, shooter = 60, charger = 3 },
		"last food: nobody dies yet",
	)
	T.eq(c.state.cities[TOWN].food, 0, "food gone")
	c._new_round()
	var g: Dictionary = _counts(c.state.cities[TOWN].garrison_regiments)
	T.eq(g.swarm, 510, "15 % of 600")
	T.eq(g.shooter, 51, "15 % of 60")
	T.eq(g.charger, 2, "a small group loses one man")


func test_starvation_empties_a_tiny_garrison() -> void:
	var c := besieging()
	_garrison(c, TOWN, { swarm = 1 })
	c.state.cities[TOWN].food = 0
	c._new_round()
	T.eq(_counts(c.state.cities[TOWN].garrison_regiments), { }, "the last man goes")


func test_the_besieger_loses_men_each_round() -> void:
	var c := besieging()
	_army(c, 0, { spearman = 100, recruit = 10 })
	c._new_round()
	T.eq(_counts(c.state.armies[0].regiments).spearman, 100 - roundi(100 * CampaignData.SIEGE_ATTRITION), "3 %")
	T.eq(_counts(c.state.armies[0].regiments).recruit, 10, "a small group rounds to nothing")


func test_an_empty_garrison_falls_at_the_next_round() -> void:
	var c := besieging()
	_garrison(c, TOWN, { })
	c._new_round()
	T.eq(c.state.cities[TOWN].owner, 0, "the besieger holds the city")
	T.eq(c.state.cities[TOWN].siege, { }, "siege over")
	T.eq(c.state.armies[0].cell, c.node_cell(3), "army stays")
	T.eq(c.state.pending_battle, { }, "no battle")


## A city that falls inside the round change ends the campaign before anybody acts: no turn for a lost home.
func test_a_home_city_lost_in_the_round_change_ends_the_campaign() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	var id := c.add_army(1, 4, { swarm = 300 })
	_go(c, id, 0)
	_garrison(c, 0, { })
	c.state.current = c.state.factions.size() # the round is over, the next one starts in advance()
	T.eq(c.advance(), { kind = "over", winner = 1 }, "game over, not a turn")


func test_a_faction_that_loses_its_last_city_in_the_round_change_is_dead_before_it_acts() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	c.state.factions[0].controller = "ai"
	for i in c.state.cities.size(): # the Dead hold everything but Duskhallow, which the Humans' army besieges
		if i != TOWN:
			c.state.cities[i].owner = 1
	c.state.cities[TOWN].owner = 0
	var id := c.add_army(1, 9, { swarm = 300 })
	_go(c, id, TOWN)
	_garrison(c, TOWN, { })
	c.state.current = c.state.factions.size()
	var r := c.advance()
	T.eq(r.get("kind"), "over", "the Humans have no city left")
	T.ok(not c.state.factions[0].alive, "and are marked dead")


func test_an_empty_garrison_with_a_defending_army_does_not_fall() -> void:
	var c := Campaign.create(1)
	c.add_army(1, 3, { swarm = 20 })
	c.state.armies[0].cell = c.node_cell(9)
	_garrison(c, TOWN, { })
	T.eq(_go(c, 0, TOWN).get("kind"), "siege_started", "a defending army does not stop the siege")
	c._new_round()
	T.eq(c.state.cities[TOWN].owner, 1, "still the Dead's")
	T.ok(not c.siege_of(TOWN).is_empty(), "siege goes on")


func test_marching_away_ends_the_siege() -> void:
	var c := besieging()
	c._new_round()
	c.state.armies[0].points = CampaignData.ARMY_POINTS
	_go(c, 0, 9)
	T.eq(c.siege_of(TOWN), { }, "siege over")
	T.eq(c.besieged_city(0), -1, "army free")
	_go(c, 0, TOWN) # back: a new siege from nothing
	T.eq(c.siege_of(TOWN).ladder_points, 0.0, "the ladders are gone")


func test_a_destroyed_besieger_ends_the_siege() -> void:
	var c := besieging()
	c.state.armies.clear()
	T.eq(c.siege_of(TOWN), { }, "no army, no siege")
	c._new_round()
	T.eq(c.state.cities[TOWN].owner, 1, "city untouched")


func test_a_second_army_joins_the_siege() -> void:
	var c := besieging()
	var id := c.add_army(0, 9, { spearman = 50 })
	T.eq(_go(c, id, TOWN).get("city"), TOWN, "joined")
	T.eq(c.siege_of(TOWN).armies, [0, id], "two armies")
	T.eq(c.state.pending_battle, { }, "no battle")
	var n := men(c.state.armies[0]) + men(c.state.armies[1])
	c._new_round()
	T.near(
		c.siege_of(TOWN).ladder_points,
		n * CampaignData.LADDER_POINTS,
		0.001,
		"both armies' men count",
	)


func test_an_army_sent_to_the_city_it_already_besieges_is_not_added_twice() -> void:
	var c := besieging()
	c.state.armies[0].points = CampaignData.ARMY_POINTS
	var men_before: int = c.siege_of(TOWN).men
	_go(c, 0, TOWN)
	T.eq(c.siege_of(TOWN).armies, [0], "still once")
	T.eq(c.siege_of(TOWN).men, men_before, "its men not counted twice")


func test_a_third_faction_fights_the_besieger_first() -> void:
	var c := besieging()
	c.state.factions.append(
		{ key = "dead", controller = "human", gold = 0, home = 2, alive = true }
	)
	var id := c.add_army(2, 9, { swarm = 30 })
	var r := _go(c, id, TOWN)
	T.eq(r.get("kind"), "field", "a field battle on the node")
	T.eq(r.get("defender_armies"), [0], "against the besieger")
	T.eq(c.state.armies[c.army_index(id)].cell, c.node_cell(3), "it stands on the node")
	T.ok(not c.siege_of(TOWN).is_empty(), "the siege waits for the result")


## The third faction won its field battle on the city's node (the besieger is gone): on its next move to that node
## it besieges the city instead of standing there for good (review of Task 3).
func test_the_winner_of_a_field_battle_on_a_city_node_besieges_it_next() -> void:
	var c := besieging()
	c.state.factions.append(
		{ key = "dead", controller = "human", gold = 0, home = 2, alive = true }
	)
	var id := c.add_army(2, 9, { swarm = 30 })
	_go(c, id, TOWN)
	c.state.pending_battle = { } # as if the field battle was fought and the besieger destroyed
	c.state.armies.remove_at(c.army_index(0))
	var a: Dictionary = c.state.armies[c.army_index(id)]
	a.points = 3.0
	var r := c.move_army(id, c.node_cell(TOWN)) # arriving next to the foe cleared its order; it orders again
	T.eq(r, { kind = "siege_started", city = TOWN }, "it besieges the city it stands on")
	T.eq(c.siege_of(TOWN).faction, 2, "its own siege")


## An army of a third faction standing on a besieged city's node is not the city's defender: an empty garrison still
## falls and the assault does not put it on the defender's side.
func test_a_third_faction_army_on_the_node_does_not_defend_the_city() -> void:
	var c := besieging()
	c.state.factions.append(
		{ key = "dead", controller = "human", gold = 0, home = 2, alive = true }
	)
	var id := c.add_army(2, 3, { swarm = 30 })
	c.siege_of(TOWN).ladder_points = 1000.0
	var r := c.assault(TOWN)
	T.ok(id not in r.get("defender_armies", []), "not among the defenders")
	c.state.pending_battle = { }
	_garrison(c, TOWN, { })
	c._new_round()
	T.eq(c.state.cities[TOWN].owner, 0, "the empty city fell to the besieger")


func test_the_defender_relieving_the_city_fights_the_besieger() -> void:
	var c := besieging()
	var id := c.add_army(1, 9, { swarm = 30 })
	var r := _go(c, id, TOWN)
	T.eq(r.get("kind"), "field", "a field battle")
	T.eq(r.get("defender_faction"), 0, "against the besieger")
	T.eq(r.get("defender_armies"), [0], "its armies")


func test_assault_writes_a_siege_battle() -> void:
	var c := besieging()
	T.eq(c.assault(TOWN), { }, "refused without ladders")
	T.eq(c.state.pending_battle, { }, "nothing pending")
	c.state.cities[TOWN].siege.ladder_points = CampaignData.LADDER_COST * 3.5
	c.state.cities[TOWN].food = 5
	var pb := c.assault(TOWN)
	T.eq(pb.get("kind"), "siege", "a siege battle")
	T.eq(pb.get("city"), TOWN, "of the city")
	T.eq(pb.get("attacker_armies"), [0], "the besieging armies attack")
	T.eq(pb.get("defender_faction"), 1, "the owner defends")
	T.eq(c.state.pending_battle, pb, "pending")
	var st := c.battle_setup(0.25)
	T.eq(st.ladders, 3, "the battle gets the ladders")
	T.ok(not st.sides[1].get("hungry", false), "not hungry with food left")
	c.state.cities[TOWN].food = 0
	T.ok(c.battle_setup(0.25).sides[1].get("hungry", false), "hungry at food 0")
	T.eq(c.assault(TOWN), { }, "no second battle while one is pending")


func test_a_won_assault_takes_the_city_and_ends_the_siege() -> void:
	var c := besieging()
	c.state.cities[TOWN].siege.ladder_points = 1000.0
	c.assault(TOWN)
	var st := c.battle_setup(0.25)
	var r := BattleResult.new()
	r.winner = 0
	for d in st.sides:
		r.survivors.append(d.units.duplicate())
		r.losses.append({ })
	r.gate_hp = -1.0
	c.apply_result(st, r)
	T.eq(c.state.cities[TOWN].owner, 0, "taken")
	T.eq(c.state.cities[TOWN].siege, { }, "siege over")


func test_a_taken_city_keeps_its_buildings_and_gate_damage() -> void:
	var c := besieging()
	var ct: Dictionary = c.state.cities[TOWN]
	ct.buildings = { keep = 1, wall = 1, barracks = 1, range = 1, stable = 2, smithy = 1 }
	var kept: Dictionary = ct.buildings.duplicate()
	ct.siege.ladder_points = 1000.0
	c.assault(TOWN)
	var st := c.battle_setup(0.25)
	var r := BattleResult.new()
	r.winner = 0
	for d in st.sides:
		r.survivors.append(d.units.duplicate())
		r.losses.append({ })
	r.gate_hp = 20.0 * st.size # the gate came out of the battle at 20 hit points
	c.apply_result(st, r)
	T.eq(ct.owner, 0, "taken")
	T.eq(ct.buildings, kept, "every building stands as it did")
	T.near(ct.gate_hp, 20.0, 0.01, "the gate stays as damaged as the battle left it")
	T.ok(c.place_of(TOWN, "range") >= 0 and c.place_of(TOWN, "stable") >= 0, "and they keep their places")
	T.ok(CampaignHelp.text().contains("keeps its buildings and the damage to its gate"), "the campaign help says so")


func test_computers_besieger_assaults_when_it_can_and_waits_when_not() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].controller = "ai" # nobody is a person: the assault is calculated at once
	c.state.armies.clear()
	var id := c.add_army(1, 4, { swarm = 600, shooter = 60 })
	_garrison(c, 0, { recruit = 20 })
	T.eq(_go(c, id, 0).get("kind"), "siege_started", "the Dead besiege Harrowgate")
	CampaignAI.take_turn(c, 1)
	T.ok(not c.siege_of(0).is_empty(), "no ladders: it waits")
	T.eq(_counts(c.state.cities[0].garrison_regiments), { recruit = 20 }, "no battle")
	c.state.cities[0].siege.ladder_points = 1000.0
	CampaignAI.take_turn(c, 1)
	T.eq(c.state.pending_battle, { }, "calculated, nothing left pending")
	T.eq(c.state.cities[0].owner, 1, "the Dead took the weak town")


func test_food_comes_back_when_nobody_besieges() -> void:
	var c := Campaign.create(1)
	c.state.cities[TOWN].food = 2
	c._new_round()
	T.eq(c.state.cities[TOWN].food, 3, "plus one")
	c.state.cities[TOWN].food = CampaignData.FOOD.town
	c._new_round()
	T.eq(c.state.cities[TOWN].food, CampaignData.FOOD.town, "capped")
	var s := besieging()
	s.state.cities[TOWN].food = 0
	s._new_round()
	s.state.armies[0].points = 2.0
	_go(s, 0, 9)
	s._new_round()
	T.eq(s.state.cities[TOWN].food, 1, "refills after the siege ends")


func test_an_empty_walled_city_is_taken_on_arrival() -> void:
	var c := Campaign.create(1)
	_garrison(c, TOWN, { })
	c.state.armies[0].cell = c.node_cell(9)
	var r := _go(c, 0, TOWN)
	T.eq(r, { }, "no battle, no siege")
	T.eq(c.state.cities[TOWN].owner, 0, "taken")
	T.eq(c.state.pending_battle, { }, "nothing pending")
	T.eq(c.siege_of(TOWN), { }, "no siege")


func test_an_empty_unwalled_city_is_taken_on_arrival() -> void:
	var c := Campaign.create(1)
	c.state.cities[1].owner = 1
	_garrison(c, 1, { })
	var r := _go(c, 0, 1)
	for i in 2:
		c._new_round()
		r = _go(c, 0, 1)
	T.eq(c.state.cities[1].owner, 0, "taken")
	T.eq(c.state.pending_battle, { }, "no battle")


func test_an_unwalled_city_with_a_garrison_is_attacked_at_once() -> void:
	var c := Campaign.create(1)
	c.state.cities[1].owner = 1
	_garrison(c, 1, { swarm = 10 })
	_go(c, 0, 1)
	c._new_round() # the order goes on by itself: it reaches the unwalled town and fights
	var r := c.state.pending_battle
	T.eq(r.get("kind"), "siege", "a battle at once")
	T.ok(c.state.armies[0].cell != c.node_cell(1), "from outside the town")
	T.eq(c.siege_of(1), { }, "no siege")


func test_a_siege_round_trips_through_a_save() -> void:
	var c := besieging()
	c.state.cities[TOWN].food = 2
	c._new_round()
	c.state.cities[TOWN].siege.ladder_points = 7.5
	T.eq(SaveGame.save(c.state, "slot1", DIR), OK, "saved")
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.error, "", "loaded")
	T.eq(got.state.to_dict(), c.state.to_dict(), "equal")
	var back := Campaign.from_state(got.state)
	T.eq(back.siege_of(TOWN).armies, c.siege_of(TOWN).armies, "armies")
	T.eq(back.state.cities[TOWN].food, 1, "food")
	T.near(back.siege_of(TOWN).ladder_points, 7.5, 0.001, "points")
	T.eq(typeof(back.state.cities[TOWN].food), TYPE_INT, "food stays an int")


func test_a_computer_besieger_round_trips_through_a_save() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear()
	c.state.factions[0].controller = "ai"
	var id := c.add_army(1, 4, { swarm = 300 })
	_go(c, id, 0)
	c._new_round()
	SaveGame.save(c.state, "slot2", DIR)
	var got := SaveGame.load_slot("slot2", DIR)
	T.eq(got.state.to_dict(), c.state.to_dict(), "equal")
	T.eq(Campaign.from_state(got.state).besieged_city(id), 0, "still besieging")


func test_a_version_2_save_is_refused() -> void:
	T.ok(CampaignData.SAVE_OLDEST > 2, "version 2 is too old")
	var path := DIR.path_join("slot3.save")
	T.eq(SaveGame.write_file(path, 2, { version = 2 }), OK, "old file written")
	var got := SaveGame.load_slot("slot3", DIR)
	T.eq(got.state, null, "no state")
	T.eq(got.error, "old_version", "refused cleanly")


func test_charger_breaks_walls_in_data() -> void:
	T.ok(GameData.UNITS.charger.get("breaks_walls", false), "the Charger")
	T.ok(not GameData.UNITS.swarm.get("breaks_walls", false), "not the swarm")

# ---- sally ----


## Humans besiege Duskhallow (the Dead's), the Dead have an army of 50 swarm inside, and it is the Dead's turn.
func sallying() -> Campaign:
	var c := besieging()
	c.add_army(1, TOWN, { swarm = 50 })
	c.state.current = 1
	return c


## A result in which side `winner` wins; `kept` is the share of each side's setup counts that survives.
func sally_result(st: BattleSetup, winner: int, kept: Array[float]) -> BattleResult:
	var r := BattleResult.new()
	r.winner = winner
	for i in 2:
		var s := { }
		for k: String in st.sides[i].units:
			s[k] = floori(st.sides[i].units[k] * kept[i])
		r.survivors.append(s)
		r.losses.append(
			{ st.sides[i].hero: true } if kept[i] == 0.0 and st.sides[i].hero != "" else { }
		)
	r.gate_hp = -1.0
	return r


func test_only_the_owner_on_its_turn_can_sally() -> void:
	var c := sallying()
	T.ok(c.can_sally(TOWN), "the Dead on their turn")
	c.state.current = 0
	T.ok(not c.can_sally(TOWN), "not the besieger's turn")
	c.state.current = 1
	T.ok(not c.can_sally(0), "a city that is not besieged")
	_garrison(c, TOWN, { })
	T.ok(c.can_sally(TOWN), "an army inside is enough")
	c.state.armies.remove_at(c.army_index(1))
	T.ok(not c.can_sally(TOWN), "no men inside")
	T.eq(c.sally(TOWN), { }, "refused")
	var d := sallying()
	d.state.pending_battle = { kind = "field" }
	T.ok(not d.can_sally(TOWN), "not with a battle pending")


func test_sally_makes_a_field_battle_of_garrison_and_army_against_the_besiegers() -> void:
	var c := sallying()
	var garrison: Dictionary = _counts(c.state.cities[TOWN].garrison_regiments)
	var pb := c.sally(TOWN)
	T.eq(pb.get("kind"), "field", "a field battle")
	T.ok(pb.get("sally", false), "a sally")
	T.eq(pb.get("city"), TOWN, "from the city")
	T.eq(pb.get("attacker"), -1, "no attacking army")
	T.eq(pb.get("attacker_armies"), [1], "the owner's army goes out")
	T.eq(pb.get("defender_faction"), 0, "against the besieger")
	T.eq(pb.get("defender_armies"), [0], "its army")
	T.eq(c.state.pending_battle, pb, "pending")
	var st := c.battle_setup(1.0)
	T.eq(st.kind, "field", "no walls")
	T.ok(st.gate.is_empty(), "no gate")
	T.eq(st.sides[0].faction, c.state.factions[1].key, "side 0 is the city's owner")
	T.eq(st.sides[1].faction, "humans", "side 1 the besiegers")
	var want := garrison.duplicate()
	want.swarm = want.get("swarm", 0) + 50
	T.eq(st.sides[0].units, want, "garrison plus the army inside")
	T.eq(st.arena, BattleSetup.arena_for(st.total_units(), true), "the doubled field arena")
	T.eq(c.sally(TOWN), { }, "no second battle while one is pending")


func test_a_sally_is_fought_on_the_ground_of_the_city_node() -> void:
	var c := sallying()
	c.sally(TOWN)
	var st := c.battle_setup(1.0)
	var g: Dictionary = CampaignData.GROUND[CampaignData.MAP.nodes[TOWN].ground]
	var area := 0.0
	for f in st.terrain:
		area += PI * TerrainShape.AREA * f.r * f.r
	var cover := area / (st.arena.size.x * st.arena.size.y)
	T.ok(
		cover <= g.cover + 0.05 and cover > g.cover * 0.5,
		"the terrain covers about the node's share",
	)
	T.ok(cover < 0.12, "Duskhallow stands on a plain: open ground for the sally")


func test_a_third_faction_army_does_not_sally() -> void:
	var c := sallying()
	c.state.factions.append({ key = "dead", controller = "ai", gold = 0, home = 2, alive = true })
	var id := c.add_army(2, TOWN, { swarm = 30 })
	T.ok(id not in c.sally(TOWN).get("attacker_armies", []), "not among the sallying armies")


func test_a_won_sally_ends_the_siege() -> void:
	var c := sallying()
	c.sally(TOWN)
	var st := c.battle_setup(1.0)
	c.apply_result(st, sally_result(st, 0, [1.0, 0.0]))
	T.eq(c.state.pending_battle, { }, "done")
	T.eq(c.siege_of(TOWN), { }, "the besiegers are gone, so is the siege")
	T.eq(c.state.armies.size(), 2, "the Dead's army and the beaten Human hero home")
	var home: Dictionary = c.state.armies[c.army_index(0)]
	T.eq(home.cell, c.node_cell(c.state.factions[0].home), "the beaten hero escapes to his home city")
	T.ok(home.regiments.is_empty(), "with no troops")
	T.eq(c.state.cities[TOWN].owner, 1, "still the Dead's")
	T.ok(not c.state.cities[TOWN].garrison_regiments.is_empty(), "garrison back")


func test_a_lost_sally_keeps_the_siege_and_the_losses() -> void:
	var c := sallying()
	var before: int = _counts(c.state.cities[TOWN].garrison_regiments).get("swarm", 0)
	c.sally(TOWN)
	var st := c.battle_setup(1.0)
	var res := c.apply_result(st, sally_result(st, 1, [0.5, 1.0]))
	T.eq(res.winner_faction, 0, "the besiegers won")
	T.ok(not c.siege_of(TOWN).is_empty(), "the siege goes on")
	T.eq(c.state.cities[TOWN].owner, 1, "the city is not taken")
	# half of the 650 sallying swarm survives (325); whole-regiment losses come off the fullest regiments first, so the
	# 5 x 120 garrison regiments lose all 325 and the army's single thinner 50-man regiment is untouched
	var total := before + 50 # the garrison and the army inside
	var lost_men := total - total / 2
	T.eq(_counts(c.state.cities[TOWN].garrison_regiments).get("swarm", 0), before - lost_men, "garrison lost the whole-regiment share")
	T.eq(_counts(c.state.armies[c.army_index(1)].regiments).get("swarm", 0), 50, "the army's thinner regiment is untouched")
	T.ok(res.lost[0].swarm > 0, "lost is reported for the sally side")


func test_a_sally_that_wipes_out_the_inside_lets_the_city_fall() -> void:
	var c := sallying()
	c.sally(TOWN)
	var st := c.battle_setup(1.0)
	c.apply_result(st, sally_result(st, 1, [0.0, 1.0]))
	var escaped: Dictionary = c.state.armies[c.army_index(1)]
	T.eq(escaped.cell, c.state.cities[2].cell, "the beaten hero escapes to the Dead's other town")
	T.ok(escaped.regiments.is_empty(), "with no troops")
	T.ok(c.state.cities[TOWN].garrison_regiments.is_empty(), "the garrison is gone")
	T.eq(c.state.cities[TOWN].owner, 1, "not taken at once")
	T.ok(not c.siege_of(TOWN).is_empty(), "siege stands")
	c._new_round()
	T.eq(c.state.cities[TOWN].owner, 0, "falls at the next round")


func test_a_calculated_sally_works() -> void:
	var c := sallying()
	c.state.factions[0].controller = "ai" # nobody is a person: calculated at once
	_garrison(c, TOWN, { swarm = 600, shooter = 60, charger = 40 })
	_army(c, 0, { swarm = 10 })
	c.sally(TOWN)
	T.eq(c.state.pending_battle, { }, "nothing left pending")
	T.eq(c.siege_of(TOWN), { }, "the besiegers were destroyed, the siege is over")
	T.ok(_counts(c.state.cities[TOWN].garrison_regiments).swarm > 500, "most of the garrison is back")
	var d := sallying()
	d.state.factions[0].controller = "ai"
	_garrison(d, TOWN, { }) # the loser keeps AUTO_ROUT_KEEP of a troop type, rounded down: of 1 man in all, none (any keep under 1)
	_army(d, d.army_index(1), { swarm = 1 })
	_army(d, 0, { spearman = 300, archer = 100 })
	d.sally(TOWN)
	T.eq(d.state.pending_battle, { }, "a lost one resolves too")
	T.ok(d.state.cities[TOWN].garrison_regiments.is_empty(), "the weak garrison is gone")


## Task 11: a won sally is a won field battle, so the besiegers that are left retreat to their rally city, and with
## nobody left on the node the siege is over. Intended: a won sally lifts the siege.
func test_a_won_sally_sends_the_besiegers_home_and_lifts_the_siege() -> void:
	var c := sallying() # calculated: the Dead win with the garrison and the army, the besiegers keep a quarter
	c.state.factions[0].controller = "ai"
	_garrison(c, TOWN, { swarm = 600, shooter = 60, charger = 40 })
	_army(c, 0, { swarm = 40 })
	c.sally(TOWN)
	T.ok(c.army_index(0) >= 0, "the besiegers have survivors")
	T.eq(c.state.armies[c.army_index(0)].cell, c.node_cell(c._rally_node(0)), "they retreat to their rally city")
	T.eq(c.state.armies[c.army_index(0)].points, 0.0, "no moves left")
	T.eq(c.siege_of(TOWN), { }, "the siege is over")
	var d := sallying() # fought: the result hands the sally to the Dead with survivors on both sides
	d.sally(TOWN)
	var st := d.battle_setup(1.0)
	d.apply_result(st, sally_result(st, 0, [1.0, 0.5]))
	T.eq(d.state.armies[d.army_index(0)].cell, d.node_cell(d._rally_node(0)), "fought: the besiegers retreat")
	T.eq(d.siege_of(TOWN), { }, "fought: the siege is over")
	T.eq(d.state.armies[d.army_index(1)].cell, d.node_cell(TOWN), "the sallying army stays on its city")


func test_a_city_sallies_at_most_once_per_round() -> void:
	var c := sallying()
	c.sally(TOWN)
	var st := c.battle_setup(1.0)
	c.apply_result(st, sally_result(st, 1, [0.5, 1.0])) # lost, but men are left inside
	T.ok(not c.state.cities[TOWN].garrison_regiments.is_empty(), "men are left inside")
	T.ok(not c.can_sally(TOWN), "no second sally in the same round")
	T.eq(c.sally(TOWN), { }, "refused")
	SaveGame.save(c.state, "slot6", DIR)
	var back := Campaign.from_state(SaveGame.load_slot("slot6", DIR).state)
	T.ok(not back.can_sally(TOWN), "the limit survives a save and load")
	c.state.current = 0
	c._new_round() # the Dead's turn again, a new round
	c.state.current = 1
	T.ok(c.can_sally(TOWN), "a new round resets it")


func test_a_sally_round_trips_through_a_save() -> void:
	var c := sallying()
	c.sally(TOWN)
	var st := c.battle_setup(1.0)
	c.apply_result(st, sally_result(st, 1, [0.5, 1.0]))
	c._new_round()
	T.eq(SaveGame.save(c.state, "slot4", DIR), OK, "saved")
	var got := SaveGame.load_slot("slot4", DIR)
	T.eq(got.error, "", "loaded")
	T.eq(got.state.to_dict(), c.state.to_dict(), "equal")
	var back := Campaign.from_state(got.state)
	T.eq(back.siege_of(TOWN).armies, [0], "siege")
	T.eq(_counts(back.state.cities[TOWN].garrison_regiments), _counts(c.state.cities[TOWN].garrison_regiments), "garrison")
	# and in the middle of a sally: the pending battle survives a save, side 0 is still the city's owner
	var d := sallying()
	d.sally(TOWN)
	SaveGame.save(d.state, "slot5", DIR)
	var e := Campaign.from_state(SaveGame.load_slot("slot5", DIR).state)
	T.eq(e.battle_setup(1.0).sides[0].faction, e.state.factions[1].key, "pending sally loads")


func test_gate_repair_waits_for_the_end_of_the_siege() -> void:
	var c := besieging()
	c.state.cities[TOWN].gate_hp = 1200.0
	c._new_round()
	T.near(c.state.cities[TOWN].gate_hp, 1200.0, 0.001, "no repair while besieged")
	c.state.armies[0].points = 2.0
	_go(c, 0, 9)
	c._new_round()
	T.near(
		c.state.cities[TOWN].gate_hp,
		1200.0 + CampaignData.GATE_REPAIR,
		0.001,
		"repair resumes when the siege is over",
	)


func test_sortie_odds_and_odds_agree_for_the_same_siege() -> void:
	var c := besieging()
	c.state.armies[0].hero = ""
	c.state.cities[TOWN].siege.ladder_points = CampaignData.LADDER_COST * 3
	c.state.cities[TOWN].food = 0
	c.assault(TOWN)
	var army: Dictionary = _counts(c.state.armies[0].regiments)
	T.near(CampaignAI.sortie_odds(c, 0, army, TOWN), c.odds(), 0.0001, "the same ratio")


## The ETA is the formula `_siege_round` uses: men x LADDER_POINTS points a round, LADDER_COST a ladder.
func test_ladder_eta() -> void:
	var c := besieging()
	c.state.armies[0].regiments = c.state.new_regiments({ swarm = 230 })
	var e := c.ladder_eta(TOWN)
	T.near(e.per_turn, 230 * CampaignData.LADDER_POINTS / CampaignData.LADDER_COST, 0.0001, "ladders a turn")
	T.eq(e.turns, 3, "10 points at 4.6 a round: the third round")
	c.siege_of(TOWN).ladder_points = 8.0
	T.eq(c.ladder_eta(TOWN).turns, 1, "2 points short: next round")
	var before := c.ladders(TOWN)
	c._siege_round()
	T.eq(c.ladders(TOWN), before + 1, "the round the ETA named builds it")
	var none := Campaign.create(1)
	T.eq(none.ladder_eta(TOWN).turns, -1, "no siege, none coming")
	c.siege_of(TOWN).ladder_points = 1000.0
	T.eq(c.ladder_eta(TOWN).turns, -1, "every ladder spot built: none coming")


## Review fix (phase C close): the ETA plays the rounds with their attrition, so it names the round that really builds
## the next ladder, however many rounds away (the plain points / rate sum was one round short for long waits).
func test_ladder_eta_matches_the_rounds() -> void:
	for n in [40, 90, 150, 230, 400]:
		var c := besieging()
		c.state.armies[0].regiments = c.state.new_regiments({ swarm = n })
		var eta: int = c.ladder_eta(TOWN).turns
		var before := c.ladders(TOWN)
		var rounds := 0
		while c.ladders(TOWN) == before and rounds < 50 and not c.siege_of(TOWN).is_empty():
			c._siege_round()
			rounds += 1
		T.eq(eta, rounds, "%d swarm: the ETA is the round that builds it" % n)
