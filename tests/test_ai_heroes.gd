extends RefCounted
## Phase D Part 2 Task 5: the computer plays heroes and camps. It hires the hero type its plan wants (pick_hire), picks
## its level-up skills by the type's weights (pick_skill), wears its better gear (equip) and treats a seen camp as a
## target (best_camp, camp_odds) while never one it has not seen. Campaigns are built the way production does
## (Campaign.generated + Campaign.from_state, Campaign.create); the fog itself is tested in tests/test_ai_fog.gd.


## A generated campaign, the way the game makes one.
func _made(seed: int, size: String, count: int) -> Campaign:
	return Campaign.from_state(Campaign.generated(seed, size, "humans", count))


## The fixed hand-made map (no camps): the Dead (faction 1) are at nodes 2 and 3.
func _fixed(seed: int) -> Campaign:
	return Campaign.create(seed)


## Gives `faction` knowledge of the whole map (as tests/test_campaign_ai.gd does): seen every cell, every town as it
## stands, every foe army where it stands. The AI still reads its choices through the fog; the case fills what it knows.
func _reveal(c: Campaign, faction: int) -> void:
	var n := c.grid.size.x * c.grid.size.y
	var seen := PackedByteArray()
	seen.resize(n)
	seen.fill(1)
	c.state.seen[faction] = seen
	var known := { }
	var last := { }
	for i in c.state.cities.size():
		known[i] = c.city_seen(c.state.cities[i])
	for a: Dictionary in c.state.armies:
		if a.faction != faction:
			last[a.id] = c.army_seen(a)
	c.state.known_cities[faction] = known
	c.state.last_seen[faction] = last


## Marks every camp but `keep` beaten, so a test that is about one camp is not confused by the map's others (a beaten camp
## is gone: known_camp is empty and camp_at finds none).
func _only_camp(c: Campaign, keep: int) -> void:
	for i in c.state.camps.size():
		c.state.camps[i].beaten = i != keep


## The faction's first army, { } when it has none.
func _army(c: Campaign, faction: int) -> Dictionary:
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			return a
	return { }


# ---- camps as targets: a weak seen camp is taken, a strong one is left alone ----

func test_ai_takes_a_weak_seen_camp() -> void:
	var c := _made(7, "small", 2)
	var camp := 0
	_only_camp(c, camp) # only the camp under test is left on the map
	var ct: Dictionary = c.state.camps[camp]
	ct.regiments = c.state.new_regiments({ recruit = 4 }) # a token guard: the odds are easy
	ct.loot = { gold = 100, item = "rusted_falchion" }
	c.state.known_camps[0][camp] = c.camp_seen(ct) # the faction has seen it
	c.state.known_cities[0] = { } # no town target, so the camp is what is left
	var a := _army(c, 0)
	var units := Regiments.counts(a.regiments)
	T.ok(
		CampaignAI.camp_odds(c, 0, units, a.hero, c.known_camp(0, camp)) >= CampaignData.AI.attack_odds,
		"setup: the guards are easy pickings",
	)
	T.eq(CampaignAI.best_camp(c, 0, a.cell, units, a.hero), camp, "best_camp picks the weak seen camp")
	T.eq(CampaignAI._best_dest(c, 0, a.cell, units, a.hero), ct.cell, "and that is where the army goes")


func test_ai_skips_a_strong_camp() -> void:
	var c := _made(7, "small", 2)
	var camp := 0
	_only_camp(c, camp)
	var ct: Dictionary = c.state.camps[camp]
	ct.regiments = c.state.new_regiments({ spearman = 2000 }) # far more than the army can beat
	c.state.known_camps[0][camp] = c.camp_seen(ct)
	var a := _army(c, 0)
	a.regiments = c.state.new_regiments({ recruit = 4 }) # a weak army
	var units := Regiments.counts(a.regiments)
	T.ok(
		CampaignAI.camp_odds(c, 0, units, a.hero, c.known_camp(0, camp)) < CampaignData.AI.attack_odds,
		"setup: the odds are against it",
	)
	T.eq(CampaignAI.best_camp(c, 0, a.cell, units, a.hero), -1, "a strong camp is no target")
	T.ok(CampaignAI._best_dest(c, 0, a.cell, units, a.hero) != ct.cell, "and the army does not march at it")


# ---- skills: the computer picks the type's weighted skill ----

func test_ai_picks_skill_by_weights() -> void:
	var c := _made(1, "small", 2)
	var a := _army(c, 0)
	T.eq(a.hero, "hero", "setup: the Humans' Captain (weights blade_master 3, forced_march 1)")
	a.champion.pending = 1
	a.champion.offer = ["forced_march", "blade_master"]
	T.eq(CampaignAI.pick_skill(c, a.id), "blade_master", "the skill the type's weight favours")
	T.ok(c.choose_skill(a.id, "blade_master"), "the pick goes through")
	T.eq(a.champion.skills, ["blade_master"] as Array[String], "and lands on the record")
	# a skill the type does not weight (weight -1) loses to one it does
	a.champion.pending = 1
	a.champion.offer = ["shield_drill", "forced_march"]
	T.eq(CampaignAI.pick_skill(c, a.id), "forced_march", "an unweighted skill is picked only when nothing else is offered")
	# no pending pick: nothing to choose
	a.champion.pending = 0
	T.eq(CampaignAI.pick_skill(c, a.id), "", "no level pending: no pick")


# ---- gear: the computer wears the better item ----

func test_ai_wears_the_better_item() -> void:
	var c := _made(1, "small", 2)
	var a := _army(c, 0)
	a.champion.gear = { weapon = "rusted_falchion" } # value 100
	a.champion.pack = ["oathbreaker_axe", "bone_charm"] # weapon 350, trinket 80
	CampaignAI.equip(c, a.id)
	T.eq(a.champion.gear.get("weapon", ""), "oathbreaker_axe", "the better weapon goes on")
	T.eq(a.champion.gear.get("trinket", ""), "bone_charm", "an empty slot takes its item too")
	T.ok("rusted_falchion" in a.champion.pack, "the item it replaced drops back into the pack")
	# a worse item does not replace a better one
	a.champion.gear.helmet = "death_mask" # value 330
	a.champion.pack = ["iron_helm"] # value 90
	CampaignAI.equip(c, a.id)
	T.eq(a.champion.gear.get("helmet", ""), "death_mask", "a worse item does not go on")
	T.ok("iron_helm" in a.champion.pack, "it stays in the pack")


# ---- hiring: the type fits the plan, and a sortie raises it ----

func test_ai_hires_from_the_offer() -> void:
	# the weighted choice among the offer (ranger: sight 2 + points 2 beats marshal: army_morale 0.15)
	var c := _made(1, "small", 2)
	var city := c.state.city_at(c.state.factions[0].home)
	c.state.cities[city].hire_offer = { turn = c.state.turn, owner = 0, types = ["ranger", "marshal"] }
	var picked := CampaignAI.pick_hire(c, city)
	T.ok(picked in ["ranger", "marshal"], "the picked type is one of the offer")
	T.eq(picked, "ranger", "the type whose start the weights favour")
	# a sortie raises an army of an offered type
	var d := _fixed(1)
	_reveal(d, 1)
	d.state.factions[1].gold = CampaignData.CAPTAIN_COST
	d.state.turn = CampaignData.AI.first_attack_turn
	for i in [2, 3]:
		d.state.cities[i].hire_offer = { turn = d.state.turn, owner = 1, types = ["cairn_lord", "pale_herald"] }
	CampaignAI.take_turn(d, 1)
	var raised := d.state.armies.filter(
		func(a: Dictionary) -> bool:
			return a.faction == 1,
	)
	T.eq(raised.size(), 1, "the sortie raised an army")
	T.eq(raised[0].champion.type, "cairn_lord", "it carries the offered type pick_hire chose")
