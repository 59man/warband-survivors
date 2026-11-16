extends RefCounted
## The computer's campaign turn (CampaignAI). The Dead are faction 1; their cities are at nodes 2 and 3, the ruin at 1.


func dead_armies(c: Campaign) -> Array:
	return c.state.armies.filter(
		func(a):
			return a.faction == 1,
	)


func count(units: Dictionary) -> int:
	var n := 0
	for v: int in units.values():
		n += v
	return n


func test_ai_recruits_with_its_gold() -> void:
	var c := Campaign.create(1)
	var before := [count(c.state.cities[2].garrison), count(c.state.cities[3].garrison)]
	CampaignAI.recruit(c, 1)
	T.ok(count(c.state.cities[2].garrison) > before[0], "first city grew")
	T.ok(count(c.state.cities[3].garrison) > before[1], "second city grew")
	var cheapest: int = GameData.UNITS.swarm.cost * CampaignData.RECRUIT_BATCH
	T.ok(c.state.factions[1].gold < cheapest, "gold below the cheapest batch (%d)" % cheapest)
	T.ok(c.state.factions[1].gold >= 0, "never overspent")


func test_no_attack_before_the_first_attack_turn() -> void:
	var c := Campaign.create(1)
	for t in range(1, CampaignData.AI.first_attack_turn):
		c.state.turn = t
		CampaignAI.take_turn(c, 1)
		T.eq(dead_armies(c).size(), 0, "no dead army on turn %d" % t)


func test_attack_schedule_and_first_sortie() -> void:
	T.eq(CampaignData.AI.first_attack_turn, 3, "first sortie on turn 3")
	T.eq(CampaignData.AI.attack_every, 2, "then every second turn")
	var c := Campaign.create(1)
	c.state.factions[1].gold = 0
	c.state.turn = CampaignData.AI.first_attack_turn
	CampaignAI.take_turn(c, 1)
	var armies := dead_armies(c)
	T.eq(armies.size(), 1, "one dead army on the first attack turn")
	var a: Dictionary = armies[0]
	T.eq(a.target, 1, "the empty ruin: the best odds there are")
	T.eq(a.node, 6, "moved two steps at once")
	T.eq(a.units.swarm, 360, "60 % of 600 left")
	T.eq(c.state.cities[2].garrison.swarm, 240, "garrison dropped by 60 %")
	T.eq(c.state.cities[2].garrison.shooter, 24, "every key")
	# not on the off turn, and not while an army is out
	c.state.turn += 1
	CampaignAI.take_turn(c, 1)
	T.eq(dead_armies(c).size(), 1, "no sortie on the off turn")
	c.state.turn += 1
	CampaignAI.take_turn(c, 1)
	T.eq(dead_armies(c).size(), 1, "no second sortie while the first is in the field")
	# the army has arrived and joined the garrison of the ruin it took; the next attack turn sends a new one
	c.state.armies.clear()
	c.state.turn += 2
	CampaignAI.take_turn(c, 1)
	T.eq(dead_armies(c).size(), 1, "a new sortie two turns later")


## Dead city 2 (node 2) with a barracks, a market and a wall to build; keep 2; gold given.
func builder(gold: int, barracks: int, market: int, wall: int) -> Campaign:
	var c := Campaign.create(1)
	c.state.factions[1].gold = gold
	c.state.cities[3].buildings = { keep = 2, barracks = 2, market = 2, wall = 2 } # nothing left to build there
	c.state.cities[2].buildings = { keep = 2, barracks = barracks, market = market, wall = wall }
	return c


func test_ai_builds_barracks_then_market_then_wall() -> void:
	var c := builder(1000, 1, 0, 0)
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "barracks", "barracks first")
	T.eq(c.state.factions[1].gold, 1000 - 300, "paid level 2")
	c = builder(1000, 2, 0, 0)
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "market", "then the market")
	c = builder(1000, 2, 2, 0)
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "wall", "then the wall")
	c = builder(1000, 2, 2, 2)
	CampaignAI.build(c, 1)
	T.ok(c.state.cities[2].building.is_empty(), "nothing left to build")
	T.eq(c.state.factions[1].gold, 1000, "nothing spent")


## A city at keep 1 with every building at level 1 builds the keep, then (keep 2) the next level of the first building.
func test_ai_builds_the_keep_when_it_gates_the_next_level() -> void:
	var c := builder(1000, 1, 1, 1)
	c.state.cities[2].buildings.keep = 1
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "keep", "keep 1 caps barracks 2: the keep first")
	c.state.cities[2].building = { }
	c.state.cities[2].buildings.keep = 2
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "barracks", "keep 2: barracks 2")
	c = builder(1000, 1, 1, 1)
	c.state.cities[2].buildings.keep = 1
	c.state.cities[0].buildings = { keep = 1, barracks = 1, market = 1, wall = 1 } # the Humans, a computer for once
	c.state.factions[0].controller = "ai"
	c.state.factions[0].gold = 1000
	CampaignAI.build(c, 0)
	T.eq(c.state.cities[0].building.get("key"), "keep", "faction 0 as the computer builds its keep")


func test_ai_keeps_a_recruit_batch_when_building() -> void:
	var batch: int = GameData.UNITS.swarm.cost * CampaignData.RECRUIT_BATCH
	var cost: int = CampaignData.BUILDINGS.barracks.levels[1].cost
	var c := builder(cost + batch - 1, 1, 2, 2)
	CampaignAI.build(c, 1)
	T.ok(c.state.cities[2].building.is_empty(), "one gold short of cost + a batch: no building")
	c = builder(cost + batch, 1, 2, 2)
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "barracks", "cost + a batch: builds")
	T.eq(c.state.factions[1].gold, batch, "one batch kept")


func test_ai_takes_buildings_into_its_turn() -> void:
	var c := builder(1000, 1, 0, 0)
	CampaignAI.take_turn(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "barracks", "take_turn builds")
	T.ok(count(c.state.cities[2].garrison) > 640, "and still hires with the rest")


## The Dead may attack from node 2 (garrison 600 swarm, 60 shooters, 40 chargers); Harrowgate is far, the ruin near.
func sortie_turn(c: Campaign) -> void:
	c.state.factions[1].gold = 0
	c.state.turn = CampaignData.AI.first_attack_turn
	CampaignAI.take_turn(c, 1)


func test_ai_picks_the_best_odds_not_the_nearest() -> void:
	var c := Campaign.create(1)
	c.state.cities[1].owner = 0 # the ruin, nearest, held by a strong human garrison
	c.state.cities[1].garrison = { spearman = 1500, archer = 500 }
	c.state.armies.clear()
	c.state.cities[0].garrison = { recruit = 10 } # weak
	sortie_turn(c)
	var armies := dead_armies(c)
	T.eq(armies.size(), 1, "attacks")
	T.eq(armies[0].target, 0, "Harrowgate, the weak far city, not the strong near ruin")


func test_ai_does_not_attack_below_the_odds() -> void:
	var c := Campaign.create(1)
	c.state.cities[1].owner = 0
	c.state.cities[1].garrison = { spearman = 1500, archer = 500 }
	c.state.cities[0].garrison = { spearman = 1500, archer = 500 }
	sortie_turn(c)
	T.eq(dead_armies(c).size(), 0, "no army: every target is too strong")
	T.eq(c.state.cities[2].garrison.swarm, 600, "garrison untouched")


func test_ai_odds_use_the_attack_odds_of_the_data() -> void:
	# a sortie of 3 x the strength of the defender is sent, 1 x is not
	var c := Campaign.create(1)
	c.state.cities[1].owner = 0
	var army := { swarm = 360, shooter = 36, charger = 24 } # what city 2 sends
	var odds := CampaignAI.sortie_odds(c, 1, army, 1)
	T.ok(odds > CampaignData.AI.attack_odds, "an undefended city is far above the threshold: %s" % odds)
	c.state.cities[1].garrison = { spearman = 400, archer = 400 }
	T.ok(CampaignAI.sortie_odds(c, 1, army, 1) < CampaignData.AI.attack_odds, "a strong garrison is below it")


func test_ai_keeps_a_threatened_garrison_home() -> void:
	var c := Campaign.create(1)
	c.add_army(0, 7, { spearman = 60 }) # one road step from Vellmoor (node 2)
	sortie_turn(c)
	T.eq(c.state.cities[2].garrison.swarm, 600, "Vellmoor, with an army at its gate, keeps everyone")
	var armies := dead_armies(c)
	T.eq(armies.size(), 1, "the other city sends")
	T.eq(armies[0].node != 2, true, "from Duskhallow")
	T.ok(c.state.cities[3].garrison.swarm < 600, "its garrison dropped")
	# two steps away still counts, three do not
	c = Campaign.create(1)
	c.add_army(0, 6, { spearman = 60 }) # 6 -> 7 -> 2
	sortie_turn(c)
	T.eq(c.state.cities[2].garrison.swarm, 600, "two road steps: threatened")
	c = Campaign.create(1)
	c.add_army(0, 1, { spearman = 60 }) # 1 -> 6 -> 7 -> 2
	sortie_turn(c)
	T.ok(c.state.cities[2].garrison.swarm < 600, "three road steps: free to send")


func test_human_city_wins_a_tie() -> void:
	var c := Campaign.create(1)
	c.state.cities[2].owner = 0 # a human city three steps from Duskhallow, like the ruin
	c.state.cities[2].node = 7
	T.eq(CampaignAI.target_city(c, 1, 3), 2, "the human city, not the ruin with the lower index")
	c.state.cities[2].owner = 1
	T.eq(CampaignAI.target_city(c, 1, 3), 1, "no human city: the ruin")


func test_dead_army_arrives() -> void:
	var c := Campaign.create(1)
	c.state.armies.clear() # Harrowgate is weak, so that the Dead's odds allow the siege
	c.state.cities[0].garrison = { recruit = 10 }
	var took_ruin := false
	for i in 30:
		var r := c.advance()
		if r.kind == "battle":
			break
		took_ruin = took_ruin or c.state.cities[1].owner == 1
		c.end_turn()
	T.ok(took_ruin, "the ruin falls to the dead")
	var pb: Dictionary = c.state.pending_battle
	T.eq(pb.get("kind"), "siege", "then Harrowgate is besieged")
	T.eq(pb.get("city"), 0, "city 0")


func test_computer_plays_the_humans_too() -> void:
	var c := Campaign.create(1)
	for f in c.state.factions:
		f.controller = "ai"
	for i in 40:
		var r := c.advance()
		T.ok(r.kind != "turn" and r.kind != "battle", "no person needed: %s" % r.kind)
		if r.kind == "over":
			break
