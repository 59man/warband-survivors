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


func test_no_attack_before_turn_5() -> void:
	var c := Campaign.create(1)
	for t in range(1, CampaignData.AI.first_attack_turn):
		c.state.turn = t
		CampaignAI.take_turn(c, 1)
		T.eq(dead_armies(c).size(), 0, "no dead army on turn %d" % t)


func test_attack_every_four_turns() -> void:
	var c := Campaign.create(1)
	c.state.factions[1].gold = 0
	c.state.turn = CampaignData.AI.first_attack_turn
	CampaignAI.take_turn(c, 1)
	var armies := dead_armies(c)
	T.eq(armies.size(), 1, "one dead army on turn 5")
	var a: Dictionary = armies[0]
	T.eq(c.state.cities[c.state.city_at(a.target)].owner != 1, true, "target not owned by the dead")
	T.eq(a.target, 1, "nearest city is the ruin")
	T.eq(a.node, 6, "moved two steps at once")
	T.eq(a.units.swarm, 360, "60 % of 600 left")
	T.eq(c.state.cities[2].garrison.swarm, 240, "garrison dropped by 60 %")
	T.eq(c.state.cities[2].garrison.shooter, 24, "every key")
	# the next sortie is four turns later, and only with no army in the field
	c.state.turn = 6
	CampaignAI.take_turn(c, 1)
	c.state.turn = 8
	CampaignAI.take_turn(c, 1)
	T.eq(
		dead_armies(c).size(),
		0 if c.state.cities[1].owner == 1 else 1,
		"still one army or merged",
	)
	c.state.turn = 9
	CampaignAI.take_turn(c, 1)
	T.eq(dead_armies(c).size(), 1, "second sortie on turn 9")


func test_human_city_wins_a_tie() -> void:
	var c := Campaign.create(1)
	c.state.cities[2].owner = 0 # a human city three steps from Duskhallow, like the ruin
	c.state.cities[2].node = 7
	T.eq(CampaignAI.target_city(c, 1, 3), 2, "the human city, not the ruin with the lower index")
	c.state.cities[2].owner = 1
	T.eq(CampaignAI.target_city(c, 1, 3), 1, "no human city: the ruin")


func test_dead_army_arrives() -> void:
	var c := Campaign.create(1)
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
