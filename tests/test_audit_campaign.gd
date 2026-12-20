extends RefCounted
## Audit fixes of the campaign rules (BUG-23 and following): each case builds the state the way production does.

const TOWN := 3 # Duskhallow


func _besieging() -> Campaign:
	var c := Campaign.create(1)
	for f: Dictionary in c.state.factions:
		f.gold = 1000000
	c.state.factions[1].key = "humans" # the besieged side eats
	c.state.armies[0].cell = c.node_cell(9)
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 10.0
	c.move_to_node(0, TOWN)
	return c


func test_a_hero_alone_does_not_starve_a_city() -> void:
	var c := _besieging()
	T.ok(not c.state.cities[TOWN].siege.is_empty(), "setup: the siege stands")
	c.state.armies[0].regiments = []
	c.state.cities[TOWN].garrison_regiments = c.state.new_regiments({ swarm = 120 })
	var food: int = c.state.cities[TOWN].food
	var before := Regiments.counts(c.state.cities[TOWN].garrison_regiments)
	for i in 6:
		c._new_round()
	T.eq(int(c.state.cities[TOWN].food), food, "no food taken")
	T.eq(Regiments.counts(c.state.cities[TOWN].garrison_regiments), before, "no garrison starved")
	T.ok(c.state.cities[TOWN].siege.get("ladder_points", 0.0) == 0.0, "no ladders built")


## An open plain with two Humans / Dead factions and no cities, a far node so sight has room.
func _open() -> Campaign:
	var m := {
		nodes = [
			{ pos = Vector2(500, 300), city = "", ground = "plain" },
			{ pos = Vector2(2500, 300), city = "", ground = "plain" },
		],
		roads = [],
		rivers = [],
	}
	var s := CampaignState.new()
	s.map = m
	s.factions = [
		{ key = "humans", controller = "human", gold = 0, home = 0, alive = true },
		{ key = "dead", controller = "ai", gold = 0, home = 0, alive = true },
	]
	return Campaign.from_state(s)


func test_a_remembered_army_is_forgotten_when_its_cell_is_seen_empty() -> void:
	var c := _open()
	var cell := c.node_cell(0)
	var mine := c.add_army(0, 0, { recruit = 40 })
	var foe := c.add_army(1, 0, { recruit = 40 })
	c.update_sight(0)
	T.ok(c.state.last_seen[0].has(foe), "setup: the foe was seen")
	c.state.armies[c.army_index(foe)].cell = c.node_cell(1) # it walks off where nobody looks
	c.update_sight(0)
	T.ok(not c.state.last_seen[0].has(foe), "its old cell is in sight and empty: forgotten")
	T.ok(c.army_index(mine) >= 0 and cell == c.node_cell(0), "setup holds")


func test_an_army_following_a_foe_it_lost_sight_of_marches_to_the_last_seen_cell() -> void:
	var c := _open()
	var mine := c.add_army(0, 0, { recruit = 40 })
	var foe := c.add_army(1, 0, { recruit = 40 })
	var a: Dictionary = c.state.armies[c.army_index(mine)]
	a.cell = c.node_cell(0) + Vector2i(-4, 0)
	var last_cell: Vector2i = c.state.armies[c.army_index(foe)].cell
	a.target_army = foe
	a.target = last_cell
	c.state.armies[c.army_index(foe)].cell = c.node_cell(1) # far away and unseen
	T.ok(not c.sees_army(0, foe), "setup: the foe is out of sight")
	a.points = CampaignData.ARMY_POINTS * 100.0
	c.attack_army(mine, foe)
	T.eq(c.state.armies[c.army_index(mine)].cell, last_cell, "it went to where it last saw the foe, no further")


## BUG-28: a key of one regiment sorties (at keep_home 0.5 it used to stay); of two, one stays.
func test_one_regiment_of_a_key_sorties_and_two_leave_one() -> void:
	var c := Campaign.create(1)
	var full := Regiments.size_of("spearman")
	T.eq(CampaignAI._sortie_regiments(c.state.new_regiments({ spearman = full })).size(), 1, "the lone regiment goes")
	T.eq(CampaignAI._sortie_regiments(c.state.new_regiments({ spearman = full * 2 })).size(), 1, "of two, one stays")


## BUG-28: the gather partner is the nearest other army with troops, not the first listed.
func test_gather_picks_the_nearest_partner_with_troops() -> void:
	var c := _open()
	var mine := c.add_army(0, 0, { spearman = 40 })
	var empty := c.add_army(0, 0, { spearman = 40 })
	c.state.armies[c.army_index(empty)].regiments = []
	var far := c.add_army(0, 1, { spearman = 40 })
	var near := c.add_army(0, 0, { spearman = 40 })
	c.state.armies[c.army_index(near)].cell = c.node_cell(0) + Vector2i(3, 0)
	T.eq(CampaignAI._partner(c, c.state.armies[c.army_index(mine)]), near, "the near one with men")
	T.ok(far != near, "setup")
