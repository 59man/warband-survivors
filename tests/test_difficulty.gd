extends RefCounted
## Difficulty levels (phase 8 Part 1 Task 3): CampaignData.AI_LEVELS holds decision knobs only, Normal is the computer's
## today, Easy turns some of its tricks off (no flank plan), and Hard turns some on (it gathers and defends).

const A_AT := Vector2(40, 100)
const B_AT := Vector2(280, 100)


## The campaign on the fixed map with every faction given sight of the whole map (as tests/test_campaign_ai.gd does): the
## AI still reads its choices through the fog, this only fills in what it knows.
func _made(seed: int) -> Campaign:
	var c := Campaign.create(seed)
	_reveal(c, 0)
	_reveal(c, 1)
	return c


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


## A cell about `turns` turns' march from `city`, found along the way to the person's home (a copy of the helper in
## tests/test_campaign_ai.gd).
func _cell_at_turns(c: Campaign, city: int, turns: int) -> Vector2i:
	var from: Vector2i = c.state.cities[city].cell
	var cells := c.grid.path(from, c.node_cell(c.state.factions[0].home))
	if cells.size() < 2:
		return from
	for i in range(1, cells.size()):
		if c.turns_between(cells[i], from) == turns:
			return cells[i]
	for i in range(1, cells.size()):
		if c.turns_between(cells[i], from) >= turns:
			return cells[i]
	return cells[cells.size() - 1]


## Plays `turns` rounds with the computer on every side (they are all "ai"): battles are auto-resolved, as
## tests/scripted_campaign.gd does for the calculated ones.
func _play(c: Campaign, turns: int) -> void:
	var guard := 0
	while c.state.turn <= turns and guard < 5000:
		guard += 1
		var r := c.advance()
		if r.kind == "over":
			break
		if r.kind == "battle":
			c.auto_resolve()


## Side 0 at the west, side 1 at the east, both with spearmen and riders; side 0 holds (an equal non-holder would
## advance). `level` is side 1's difficulty (absent: normal).
func duel(level := "", army := { spearman = 60, rider = 12 }) -> BattleSim:
	var st := BattleSetup.new()
	st.seed = 4
	st.arena = Rect2(0, 0, 320, 200)
	var one := { faction = "humans", controller = "ai", hero = "", units = army, at = A_AT }
	var two: Dictionary = { faction = "humans", controller = "ai", hero = "", units = army, at = B_AT }
	if level != "":
		two.ai_level = CampaignData.ai_level(level)
	st.sides = [one, two]
	st.holder = 0
	return BattleSim.new(st)


func run_to(s: BattleSim, t: float) -> void:
	while s.time < t and not s.over():
		s.step()


## No level's knobs name a resource: difficulty never changes gold, income, troops, sight or knowledge (the owner).
func test_levels_have_no_resource_keys() -> void:
	var banned := ["gold", "income", "troop", "sight", "recruit", "upkeep"]
	for level: String in CampaignData.AI_LEVELS:
		for key: String in CampaignData.AI_LEVELS[level]:
			for word: String in banned:
				T.ok(not key.contains(word), "%s.%s names no resource ('%s')" % [level, key, word])


## Normal is the computer's today: a 10-turn small campaign at Normal (through Campaign.setup) is the same state as one
## whose difficulty was never set (Campaign.generated), so a run through the AI comes out identical.
func test_normal_matches_today() -> void:
	var kinds := Campaign.faction_kinds("humans", 3)
	var plan: Array[Dictionary] = []
	for i in kinds.size():
		var entry: Dictionary = kinds[i].duplicate()
		entry.controller = "ai"
		entry.hero = ""
		plan.append(entry)
	var a := Campaign.from_state(Campaign.generated(3, "small", "humans", 3)) # the wrapper: no difficulty named
	var b := Campaign.from_state(Campaign.setup(3, "small", plan, "normal"))
	for f: Dictionary in a.state.factions:
		f.controller = "ai"
	for f: Dictionary in b.state.factions:
		f.controller = "ai"
	_play(a, 10)
	_play(b, 10)
	T.eq(a.state.to_dict(), b.state.to_dict(), "Normal after 10 turns is the campaign that ran before this task")


## Easy (AI_LEVELS.flank false): the battle computer lays out no flank plan, so its riders keep no wing point. Normal
## does (the knob is what turns it off).
func test_easy_no_flank() -> void:
	var easy := duel("easy")
	run_to(easy, 20.0)
	T.ok(not easy.sides[1].plan.is_empty(), "Easy side 1 still has a plan")
	T.eq(easy.sides[1].plan.get("wing", Vector2.INF), Vector2.INF, "Easy: the riders have no wing point")
	var normal := duel()
	run_to(normal, 20.0)
	T.ok(
		normal.sides[1].plan.get("wing", Vector2.INF) != Vector2.INF,
		"Normal: the riders do have a wing point (the knob matters)",
	)


## Hard (AI_LEVELS.reserve and focus): the field plan still runs the reserve and shared-target paths without error, and
## the reserve holds a band of a four-band line back.
func test_hard_battle_keeps_a_reserve() -> void:
	var s := duel("hard", { spearman = 240, archer = 60 }) # a four-regiment line (spearman's regiment is 60)
	T.ok(s.sides[1].ai_level.reserve > 0.0, "setup: Hard keeps a reserve")
	var reserve := SideAI._reserve_ids(s, s.place_ids(1, "front"), s.sides[1].ai_level.reserve)
	T.ok(reserve.size() > 0, "a band of the four-regiment line is held back")
	run_to(s, 25.0)
	T.ok(not s.sides[1].plan.is_empty(), "the Hard side planned (reserve and focus ran without error)")
	T.eq(SideAI.knobs(s, 1).focus, true, "and it decides at Hard's knobs")


## Hard (AI_LEVELS.defend): a known foe army one turn from an own town turns the nearest army home, even when it cannot
## arrive in time; at Normal it marches at a target of its own instead.
func test_hard_defends() -> void:
	var c := _made(1)
	c.state.difficulty = "hard"
	c.state.armies.clear()
	var town := 2 # the Dead's Vellmoor (node 2)
	var foe_cell := _cell_at_turns(c, town, 1) # a foe one turn west of it (it can reach it next turn)
	var foe := c.add_army(0, 5, { recruit = 200 })
	var mine := c.add_army(1, 7, { swarm = 300 }) # the Dead's army at node 7: two turns from the town, so it cannot arrive in time
	c.state.armies[c.army_index(foe)].cell = foe_cell
	c.state.armies[c.army_index(mine)].points = CampaignData.ARMY_POINTS * 10.0
	T.ok(c.turns_between(c.node_cell(7), c.state.cities[town].cell) > 1, "setup: the army is over a turn away")
	_reveal(c, 1) # the foe one turn out is what the Dead see now
	CampaignAI.take_turn(c, 1)
	T.eq(
		c.state.armies[c.army_index(mine)].cell,
		c.state.cities[town].cell,
		"Hard: the army turns home for the town a foe can reach next turn",
	)


## Hard (AI_LEVELS.gather): a seen town stronger than one army alone but weaker than two is no target for a single army,
## which waits to gather with the other instead.
func test_hard_gathers() -> void:
	var c := _made(1)
	c.state.difficulty = "hard"
	c.state.armies.clear()
	var one := { swarm = 300, shooter = 30, charger = 20 }
	# the ruin (node 1): one army alone loses (odds 350 / 385 < 1), two win (700 / 385 >= attack_odds) and it must be
	# reached to be worth gathering for
	c.state.cities[1].garrison_regiments = c.state.new_regiments({ swarm = 330, shooter = 33, charger = 22 })
	var first := c.add_army(1, 5, one)
	var second := c.add_army(1, 4, one)
	c.state.armies[c.army_index(first)].points = CampaignData.ARMY_POINTS * 10.0
	c.state.armies[c.army_index(second)].points = CampaignData.ARMY_POINTS * 10.0
	var other_cell: Vector2i = c.state.armies[c.army_index(second)].cell
	_reveal(c, 1)
	CampaignAI.take_turn(c, 1)
	T.eq(
		c.state.armies[c.army_index(first)].cell,
		other_cell,
		"Hard: the single army gathers with the other instead of attacking alone",
	)
	T.ok(
		c.state.armies[c.army_index(first)].cell != c.state.cities[1].cell,
		"and it did not go at the stronger town alone",
	)


## Review fix: two armies that have gathered on one cell do not keep "gathering" in place; the pair goes on.
func test_gathered_armies_do_not_wait_on_each_other() -> void:
	var c := _made(1)
	c.state.difficulty = "hard"
	c.state.armies.clear()
	var one := { swarm = 300, shooter = 30, charger = 20 }
	c.state.cities[1].garrison_regiments = c.state.new_regiments({ swarm = 330, shooter = 33, charger = 22 })
	var first := c.add_army(1, 4, one)
	var second := c.add_army(1, 4, one)
	_reveal(c, 1)
	var a: Dictionary = c.state.armies[c.army_index(first)]
	T.eq(a.cell, c.state.armies[c.army_index(second)].cell, "both armies stand on one cell")
	T.eq(CampaignAI._gather(c, a), Campaign.NO_CELL, "gathered already: no gather point")
