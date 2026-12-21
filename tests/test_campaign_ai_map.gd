extends RefCounted
## The computer on a generated map (phase 6 Ruling 11, Task 12): it scores every city it does not own, takes a weak near
## neutral before a far strong one, keeps its garrison and brings its army home when a strong foe army is near, attacks
## another computer faction as readily as the person, stores its plan on the army (`target`), and earns more from
## AI.pressure_turn on. Medium map, seed 5, three factions: 0 the person's Humans, 1 the Dead, 2 a rival of the Dead.

const DIR := "user://test_ai_map_saves"


func _made() -> Campaign:
	var c := Campaign.from_state(_towns(5, "medium", 3))
	for f in c.state.factions.size():
		_reveal(c, f)
	for i in c.state.camps.size(): # this file is about towns; camps are Task 5's own tests (so a camp is never the target)
		c.state.camps[i].beaten = true
	return c


## Gives `faction` knowledge of the whole map (phase D Task 5): seen every cell, every town as it stands, every foe army
## where it stands. The AI still reads its choices through the fog; the case only fills in what it knows.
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


func _steps(c: Campaign, a: int, b: int) -> int:
	return c.turns_between(c.node_cell(a), c.node_cell(b))


func _army_of(c: Campaign, faction: int) -> Dictionary:
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			return a
	return { }


## A cell about `turns` turns' march from the city at `city`, found along the way to the person's home.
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


## A node a march of 1 to `most` turns from `from`, not in `avoid`; -1 if none.
func _node_within(c: Campaign, from: int, most: int, avoid: Array = []) -> int:
	var best := -1
	var best_steps := 1 << 30
	for n in c.map().nodes.size():
		if n in avoid:
			continue
		var steps := _steps(c, from, n)
		if steps >= 1 and steps <= most and steps < best_steps:
			best = n
			best_steps = steps
	return best


## A node `steps` road steps from `from`, a road stop before a city, not in `avoid`; -1 if none.
func _node_at(c: Campaign, from: int, steps: int, avoid: Array = []) -> int:
	var found := -1
	for n in c.map().nodes.size():
		if n in avoid or _steps(c, from, n) != steps:
			continue
		if c.map().nodes[n].city == "":
			return n
		found = n if found < 0 else found
	return found


func _strong(units: Dictionary, times: float) -> Dictionary:
	var out := { }
	for k: String in units:
		out[k] = roundi(units[k] * times)
	return out


## The men per key of a regiment list (phase E: armies and garrisons hold regiments).
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


func test_a_weak_near_neutral_before_a_far_strong_one() -> void:
	var c := _made()
	c.state.factions[0].controller = "ai" # the computer may play any faction
	var a := _army_of(c, 0)
	var near_steps := 1 << 30
	for i in c.state.cities.size():
		if (
			c.state.cities[i].owner == -1
			and CampaignAI.sortie_odds(c, 0, _counts(a.regiments), i, a.hero) >= CampaignData.AI.attack_odds
		):
			near_steps = mini(near_steps, c.turns_between(a.cell, c.state.cities[i].cell))
	var far := -1 # a bigger neutral farther off that the army could still take, at lower odds
	for i in c.state.cities.size():
		var ct: Dictionary = c.state.cities[i]
		var odds := CampaignAI.sortie_odds(c, 0, _counts(a.regiments), i, a.hero)
		if (
			ct.owner == -1 and ct.size != "village" and odds >= CampaignData.AI.attack_odds
			and c.turns_between(a.cell, ct.cell) > near_steps
		):
			far = i
	T.ok(far >= 0, "setup: a far, stronger neutral the army could take")
	var best := CampaignAI.best_target(c, 0, a.cell, _counts(a.regiments), a.hero)
	T.ok(best >= 0, "a target")
	T.ok(c.turns_between(a.cell, c.state.cities[best].cell) <= near_steps + 1, "a weak neutral near the army (measured: %d turns, nearest %d)" % [c.turns_between(a.cell, c.state.cities[best].cell), near_steps])
	T.ok(best != far, "not the far strong one")
	CampaignAI.take_turn(c, 0)
	var after := _army_of(c, 0)
	T.ok(
		c.state.cities[best].owner == 0 or after.get("target", Campaign.NO_CELL) == c.state.cities[best].cell,
		"the army marched there (owner %d)" % c.state.cities[best].owner,
	)


## Faction 1 (the Dead, computer) on a sortie turn, with faction 2's army `times` as strong 2 steps from its home.
func _threat_turn(times: float) -> Campaign:
	var c := _made()
	var home: int = c.state.factions[1].home
	var foe := _army_of(c, 2)
	foe.cell = _cell_at_turns(c, c.state.city_at(home), 2)
	foe.regiments = c.state.new_regiments(_strong(_counts(foe.regiments), times)) # whole regiments now
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST
	c.state.turn = CampaignData.AI.first_attack_turn
	_reveal(c, 1) # the case moved the foe: give the faction fresh sight of where it stands (see _reveal)
	return c


func test_the_garrison_stays_when_a_strong_foe_stands_two_steps_away() -> void:
	var c := _threat_turn(3)
	var home: int = c.state.factions[1].home
	var city := c.state.city_at(home)
	var foe := _army_of(c, 2)
	T.ok(
		CampaignAI.sortie_odds(c, 2, _counts(foe.regiments), city, foe.hero) >= CampaignData.AI.threat_odds,
		"setup: the foe's odds against the city are a threat",
	)
	var before: Dictionary = _counts(c.state.cities[city].garrison_regiments)
	CampaignAI.take_turn(c, 1)
	T.eq(_counts(c.state.cities[city].garrison_regiments), before, "the garrison stays home")
	var own := c.state.armies.filter(
		func(x: Dictionary) -> bool:
			return x.faction == 1,
	)
	T.eq(own.size(), 1, "no army raised from it")
	T.eq(own[0].cell, c.node_cell(home), "and its army stays to defend")
	# a weak foe at the same place is no threat: the army is free and marches out (phase D Part 2: every army has a hero,
	# so an idle home army no longer dissolves into the garrison; a weak foe does not hold it)
	c = _threat_turn(0.25)
	foe = _army_of(c, 2)
	T.ok(
		CampaignAI.sortie_odds(c, 2, _counts(foe.regiments), city, foe.hero) < CampaignData.AI.threat_odds,
		"setup: the weak foe's odds are below the threat",
	)
	T.eq(CampaignAI._threat_steps(c, city, 1), -1, "so the city is not held")
	CampaignAI.take_turn(c, 1)
	T.ok(
		_army_of(c, 1).cell != c.node_cell(home),
		"a weak foe does not hold the army home",
	)


## Faction 1's army 2 steps out from its home, faction 2's army `times` as strong 2 steps from that home on another road.
func _away_from_home(times: float) -> Campaign:
	var c := _made()
	var home: int = c.state.factions[1].home
	var own := _army_of(c, 1)
	var city := c.state.city_at(home)
	own.cell = _cell_at_turns(c, city, 1)
	var foe := _army_of(c, 2)
	foe.cell = _cell_at_turns(c, city, 2)
	foe.regiments = c.state.new_regiments(_strong(_counts(foe.regiments), times))
	_reveal(c, 1) # the case moved both armies: give the faction fresh sight (see _reveal)
	return c


func test_the_army_comes_home_when_its_home_is_threatened() -> void:
	var c := _away_from_home(3)
	var home: int = c.state.factions[1].home
	T.ok(
		c.grid.inside(_army_of(c, 2).cell) and _army_of(c, 2).cell != _army_of(c, 1).cell,
		"setup: two places 2 steps out",
	)
	CampaignAI.take_turn(c, 1)
	T.eq(_army_of(c, 1).cell, c.node_cell(home), "it marched home")
	T.eq(_army_of(c, 1).target, Campaign.NO_CELL, "and arrived")
	# a weak foe: it goes on with its own plan
	c = _away_from_home(0.25)
	CampaignAI.take_turn(c, 1)
	var weak_own := _army_of(c, 1)
	T.ok(weak_own.is_empty() or weak_own.cell != c.node_cell(home), "no need to go home")


## Faction 1 has taken every neutral city (taken cities stand empty), faction 2's army is gone and its home nearly
## empty: faction 1 marches on it, not on the person's home.
func _rival_weak() -> Campaign:
	var c := _made()
	for ct: Dictionary in c.state.cities:
		if ct.owner == -1:
			ct.owner = 1
			ct.garrison_regiments = c.state.new_regiments({ })
	c.state.armies.erase(_army_of(c, 2))
	c.state.cities[c.state.city_at(c.state.factions[2].home)].garrison_regiments = c.state.new_regiments({ swarm = 20 })
	_reveal(c, 1) # the case changed owners and garrisons: give the faction fresh knowledge (see _reveal)
	return c


func test_two_computer_factions_attack_each_other() -> void:
	var c := _rival_weak()
	T.ok(
		c.is_human(0) and not c.is_human(1) and not c.is_human(2),
		"setup: one person, two computer factions",
	)
	T.ok(
		_steps(c, c.state.factions[1].home, c.state.factions[2].home) > 2,
		"setup: a march of several turns",
	)
	CampaignAI.take_turn(c, 1)
	T.eq(_army_of(c, 1).target, c.node_cell(c.state.factions[2].home), "faction 1 marches on faction 2's home")


func test_the_target_survives_a_save() -> void:
	var c := _rival_weak()
	CampaignAI.take_turn(c, 1)
	T.ok(_army_of(c, 1).target != Campaign.NO_CELL, "setup: a plan on the way")
	DirAccess.make_dir_recursive_absolute(DIR)
	T.eq(SaveGame.save(c.state, "slot1", DIR), OK, "saved")
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.error, "", "loads")
	var back := Campaign.from_state(got.state)
	T.eq(_army_of(back, 1).target, _army_of(c, 1).target, "the same target back")


func test_income_pressure_from_turn_15_up_to_double() -> void:
	T.eq(CampaignData.AI.pressure_turn, 15, "from turn 15")
	T.eq(CampaignData.AI.pressure_rate, 0.03, "3 % a turn")
	T.eq(CampaignData.ai_level("hard").pressure_cap, 2.0, "at most double on Hard")
	T.eq(CampaignData.ai_level("normal").pressure_cap, 1.5, "one and a half times on Normal")
	T.eq(CampaignData.ai_level("easy").pressure_cap, 1.0, "none on Easy")
	var c := Campaign.create(1) # faction 0 a person, faction 1 the computer
	var person := c.income(0)
	var base := c.income(1)
	c.state.turn = CampaignData.AI.pressure_turn - 1
	T.eq(c.income(1), base, "none before")
	c.state.turn = CampaignData.AI.pressure_turn
	T.eq(c.income(1), roundi(base * 1.03), "3 % on its first turn")
	c.state.turn = CampaignData.AI.pressure_turn + 9
	T.eq(c.income(1), roundi(base * 1.3), "30 % ten turns on")
	c.state.turn = CampaignData.AI.pressure_turn + 100
	T.eq(c.income(1), roundi(base * 1.5), "capped at one and a half on Normal")
	c.state.difficulty = "hard"
	T.eq(c.income(1), roundi(base * 2.0), "capped at double on Hard")
	c.state.difficulty = "easy"
	T.eq(c.income(1), base, "none on Easy")
	c.state.difficulty = "normal"
	T.eq(c.income(0), person, "a person's faction feels none")


## A generated campaign of `count` town factions, the person's Humans first (a horde has no town to march on or hold;
## these tests are about towns). Like Campaign.generated, with the horde kinds left out.
static func _towns(seed: int, size: String, count: int) -> CampaignState:
	var kinds := Campaign.faction_kinds("humans", count + 4).filter(
		func(e: Dictionary) -> bool: return not CampaignData.economy(e.key).get("horde", false)
	)
	var plan: Array[Dictionary] = []
	for i in mini(count, kinds.size()):
		var entry: Dictionary = kinds[i].duplicate()
		entry.controller = "human" if i == 0 else "ai"
		entry.hero = ""
		plan.append(entry)
	return Campaign.setup(seed, size, plan, "normal")
