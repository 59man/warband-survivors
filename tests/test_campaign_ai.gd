extends RefCounted
## The computer's campaign turn (CampaignAI). The Dead are faction 1; their cities are at nodes 2 and 3, the ruin at 1.
##
## These cases are about the computer's gold, building and marching decisions with the Dead's old fixtures, whose
## garrisons are hundreds of men. The Dead now pay for their troops with bones and are capped by the men their buildings
## bind (phase 8 Part 2), and those fixtures are far over that cap, so the cap is lifted for this file and their bone
## store filled: the bones, the cap and its refusal are tested in tests/test_bones.gd, and the fit of the campaign's own
## start is measured in docs/plans/phase-8-notes.md (Part 2 Task 1).

const BONES := 100000 # the Dead's bone store in these cases: a hoard, since gold is what they are about

var tree: SceneTree # run.gd gives every test that asks for a tree one (see setup)
var _dead := { } # the Dead's own building blocks in the data, put back in teardown


## run.gd only calls setup / teardown for a test that asks for a tree.
func needs_tree() -> bool:
	return true


## Widens the Dead's `binding` lists so their old garrisons fit (see the header); teardown puts the data back.
func setup() -> void:
	_dead = T.wide_binding()


func teardown() -> void:
	T.restore_binding("dead", _dead)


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


## The men per key of a regiment list (phase E: armies and garrisons hold regiments {id, key, men}).
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


## Gives `faction` knowledge of the whole map (phase D Task 5): it has seen every cell, knows every town as it stands and
## remembers every foe army where it stands. The AI still reads its choices through the fog (known_city, sees_army,
## last_seen); the case only fills in what it knows, so it keeps the guarantee it tests. The fog itself is tested in
## tests/test_ai_fog.gd.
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


## Campaign.create(seed) with every faction given sight of the whole map (see _reveal) and the Dead a hoard of bones.
func _made(seed: int) -> Campaign:
	var c := Campaign.create(seed)
	c.state.factions[1].bones = BONES
	_reveal(c, 0)
	_reveal(c, 1)
	return c


## A cell about `turns` turns' march from `city`, found along the way to the person's home.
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


## Sets city `city`'s whole garrison / army `i` from unit counts (they become regiments).
func _garrison(c: Campaign, city: int, units: Dictionary) -> void:
	c.state.cities[city].garrison_regiments = c.state.new_regiments(units)


func _army(c: Campaign, i: int, units: Dictionary) -> void:
	c.state.armies[i].regiments = c.state.new_regiments(units)


## Sets one key's men of a city's garrison, keeping the other keys.
func _set_garrison(c: Campaign, city: int, key: String, n: int) -> void:
	var u := Regiments.counts(c.state.cities[city].garrison_regiments)
	u[key] = n
	if n <= 0:
		u.erase(key)
	c.state.cities[city].garrison_regiments = c.state.new_regiments(u)


## What the computer keeps back before a building: 10 men of its cheapest troop.
func _batch(c: Campaign, f: int) -> int:
	return CampaignAI._cheapest_batch(f, c)


func test_ai_recruits_with_its_gold() -> void:
	var c := _made(1)
	var before := [count(_counts(c.state.cities[2].garrison_regiments)), count(_counts(c.state.cities[3].garrison_regiments))]
	var cheapest: int = GameData.UNITS.swarm.cost * Regiments.size_of("swarm") # a whole regiment now (was a batch of 10)
	c.state.factions[1].gold = cheapest
	CampaignAI.recruit(c, 1)
	T.eq(CampaignAI.muster(c, 1), 2, "setup: city 2 is the muster (equal garrisons, the lower index)")
	T.ok(count(_counts(c.state.cities[2].garrison_regiments)) > before[0], "the muster city grew")
	T.eq(count(_counts(c.state.cities[3].garrison_regiments)), before[1], "it takes the gold first: the second city did not grow")
	T.ok(c.state.factions[1].gold < cheapest, "gold below the cheapest regiment (%d)" % cheapest)
	T.ok(c.state.factions[1].gold >= 0, "never overspent")


func test_no_attack_before_the_first_attack_turn() -> void:
	var c := _made(1)
	for t in range(1, CampaignData.AI.first_attack_turn):
		c.state.turn = t
		CampaignAI.take_turn(c, 1)
		T.eq(dead_armies(c).size(), 0, "no dead army on turn %d" % t)


func test_attack_schedule_and_first_sortie() -> void:
	T.eq(CampaignData.AI.first_attack_turn, 3, "first sortie on turn 3")
	T.eq(CampaignData.AI.attack_every, 2, "then every second turn")
	var c := _made(1)
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST # the price of the sortie's captain, nothing to hire with
	c.state.turn = CampaignData.AI.first_attack_turn
	var sent := Regiments.counts(CampaignAI._sortie_regiments(c.state.cities[2].garrison_regiments)) # whole regiments, before the sortie takes them
	CampaignAI.take_turn(c, 1)
	var armies := dead_armies(c)
	T.eq(armies.size(), 1, "one dead army on the first attack turn")
	var a: Dictionary = armies[0]
	T.eq(a.target, c.node_cell(1), "the empty ruin: the best odds there are")
	T.eq(a.cell, Vector2i(67, 11), "measured: 8 points of road from Vellmoor (was node 6 in two road steps)")
	T.eq(_counts(a.regiments).get("swarm", 0), sent.get("swarm", 0), "all but keep_home in whole swarm regiments")
	T.eq(_counts(c.state.cities[2].garrison_regiments).get("swarm", 0), 600 - sent.get("swarm", 0), "garrison dropped by the whole regiments")
	T.eq(_counts(c.state.cities[2].garrison_regiments).get("shooter", 0), 60 - sent.get("shooter", 0), "every key")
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
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST
	CampaignAI.take_turn(c, 1)
	T.eq(dead_armies(c).size(), 1, "a new sortie two turns later")


## Dead city 2 (node 2) with a barracks, a market and a wall to build; keep 2; gold given. City 2 is the muster
## (barracks 1 at least, the larger garrison), where the hiring buildings and the wall are built.
func builder(gold: int, barracks: int, market: int, wall: int) -> Campaign:
	var c := _made(1)
	c.state.factions[1].gold = gold
	c.state.cities[3].buildings = {
		keep = 2,
		barracks = 2,
		range = 1,
		stable = 2,
		market = 2,
		smithy = 2,
		wall = 2,
		graveyard = 3,
	} # nothing left to build there (a town of five places: the sanctum and workshop are only wanted in the muster), and the best smithy for the faction
	c.state.cities[3].garrison_regiments = c.state.new_regiments({ swarm = 100 }) # the smaller garrison: city 2 is the muster once it has a barracks
	c.state.cities[2].buildings = {
		keep = 2,
		barracks = barracks,
		range = 1,
		stable = 2,
		sanctum = 2, # phase 7: the mage and siege buildings are wanted after the other hiring buildings; done here
		workshop = 2, # the Dead's siege workshop 2 hires the Gravedigger and the Bone Catapult (phase 8 Part 2 Task 3)
		market = market,
		wall = wall,
	}
	return c


## Phase 7 Ruling 15: the sanctum (to level 2, for the second mage) and the workshop (to level 2, the Gravedigger and the
## Dead's Bone Catapult since phase 8 Part 2 Task 3) come with the other hiring buildings, before the market.
func test_ai_builds_the_sanctum_and_workshop_with_the_hiring_buildings() -> void:
	var c := builder(5000, 2, 0, 1)
	c.state.cities[2].buildings.erase("sanctum")
	c.state.cities[2].buildings.erase("workshop")
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "sanctum", "the sanctum before the market")
	c.state.cities[2].building = { }
	c.state.cities[2].buildings.sanctum = 2
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "workshop", "then the workshop")
	c.state.cities[2].building = { }
	c.state.cities[2].buildings.workshop = 2
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "market", "then the rest")


## Mages stop at AI.mage_share of the men, siege troops at AI.rams batches in the city (Ruling 15).
func test_ai_caps_its_mages_and_its_rams() -> void:
	var c := builder(100000, 2, 1, 1)
	_garrison(c, 2, { swarm = 400 })
	c.state.cities[2].buildings.sanctum = 2
	c.state.cities[2].buildings.workshop = 1
	CampaignAI.recruit(c, 1)
	var all := c.troops(1)
	var mages: int = all.get("corpse_candle", 0) + all.get("rot_cantor", 0)
	var gar := _counts(c.state.cities[2].garrison_regiments)
	T.ok(mages > 0, "it hires some mages")
	T.ok(mages <= CampaignData.AI.mage_share * Campaign.men(all) + Regiments.size_of("corpse_candle"), "but no more than %s of its men (a whole regiment): %d of %d" % [CampaignData.AI.mage_share, mages, Campaign.men(all)])
	T.ok(gar.get("gravedigger", 0) <= CampaignData.AI.rams * Regiments.size_of("gravedigger"), "at most %d sapper regiments: %s" % [CampaignData.AI.rams, gar])
	T.ok(gar.get("gravedigger", 0) > 0, "and some")


## A sortie takes every engine and sapper of the garrison (and all but keep_home of the rest, in whole regiments).
func test_a_sortie_takes_the_siege_troops_whole() -> void:
	var c := _made(1)
	var sent := Regiments.counts(CampaignAI._sortie_regiments(c.state.new_regiments({ swarm = 480, gravedigger = 20, rot_cantor = 2 })))
	T.eq(sent.gravedigger, 20, "all the diggers (a rear class goes whole)")
	T.eq(sent.swarm, 360, "three of the four swarm regiments; a quarter stays")


## The building order, read from the data: the barracks up to the level its troops need, then the market, then a graveyard
## (the Dead's own bones income: phase 8 Part 2 Task 1), the wall last (a city has seven places: the graveyard fills the
## muster's, so no smithy fits there, though the armour comes before the wall in the order).
func test_ai_builds_barracks_market_graveyard_then_wall() -> void:
	var gold := 10000 # enough above the whole-regiment batch the computer keeps back
	var c := builder(gold, 1, 0, 0)
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "barracks", "barracks first: level 2, the first promotion")
	c = builder(gold, 2, 0, 0)
	CampaignAI.build(c, 1)
	T.eq(
		c.state.cities[2].building.get("key"),
		"market",
		"level 2 is all the Dead hire and promote there: the market",
	)
	c = builder(gold, 2, 2, 0)
	CampaignAI.build(c, 1)
	T.eq(
		c.state.cities[2].building.get("key"),
		"graveyard",
		"then a graveyard: the Dead's own bones income comes before the smithy (phase 8 Part 2 Task 1)",
	)
	c = builder(gold, 2, 2, 0)
	c.state.cities[2].buildings.graveyard = 3 # its graveyard holds the muster's last place (a city has seven)
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "wall", "no place left for a smithy there: the wall takes none")
	T.ok(
		CampaignAI._wanted(c, 1).find("smithy") < CampaignAI._wanted(c, 1).find("wall"),
		"but the armour is wanted before the wall",
	)
	c = builder(gold, 2, 2, 2)
	c.state.cities[2].buildings.graveyard = 3
	CampaignAI.build(c, 1)
	T.ok(c.state.cities[2].building.is_empty(), "nothing left to build")
	T.eq(c.state.factions[1].gold, gold, "nothing spent")


## The Dead want their graveyard and never a farm: their economy has no food rule (phase 8 Part 2 Task 1), so no amount
## of troops makes them want a farm, and one building of a kind is started at a time.
func test_ai_builds_a_graveyard_and_never_a_farm() -> void:
	var c := builder(10000, 2, 2, 2) # above the whole-regiment batch the computer keeps back
	_set_garrison(c, 3, "swarm", 9000) # far more men than any support would hold
	T.ok(not CampaignAI._needed(c, 1, 2, "farm"), "no food rule: never a farm")
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "graveyard", "its bones income takes the muster's last place")
	T.eq(c.state.cities[3].building.get("key"), null, "the full town beside it starts nothing")
	var graves := 0
	for ct: Dictionary in c.state.cities:
		graves += 1 if ct.building.get("key", "") == "graveyard" else 0
	T.eq(graves, 1, "one graveyard at a time")


## The building it cannot pay yet is saved for: hiring leaves its price and a whole regiment in the gold.
func test_ai_saves_for_a_building_it_cannot_pay_yet() -> void:
	var c := builder(100, 2, 1, 2)
	var price: int = CampaignData.BUILDINGS.market.levels[1].cost + _batch(c, 1) + CampaignData.CAPTAIN_COST # market 2, a whole regiment and the captain's price kept back
	c.state.factions[1].gold = price - 1
	var before: Dictionary = _counts(c.state.cities[2].garrison_regiments)
	CampaignAI.economy(c, 1)
	T.ok(c.state.cities[2].building.is_empty(), "cannot build yet")
	T.eq(c.state.factions[1].gold, price - 1, "and nothing is hired with the gold it needs")
	T.eq(_counts(c.state.cities[2].garrison_regiments), before, "garrison unchanged")
	c.state.factions[1].gold = price
	CampaignAI.economy(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "market", "now it builds")


## It never hires past what the income pays: upkeep stays under income and no troops desert, over 60 turns.
func test_the_computer_keeps_upkeep_under_income() -> void:
	var c := _made(1)
	for turn in 60:
		for f in c.state.factions.size():
			CampaignAI.economy(c, f)
			T.ok(c.state.factions[f].gold >= 0, "gold never below 0")
			T.ok(
				c.upkeep(f) <= c.income(f) * CampaignData.AI.upkeep_share,
				"faction %d turn %d: upkeep %d under %s of income %d"
				% [f, turn, c.upkeep(f), CampaignData.AI.upkeep_share, c.income(f)],
			)
		c.state.current = c.state.factions.size() # the round changes: income in, upkeep out
		c.advance()
	T.eq(c.stats.deserted, { }, "nobody deserted")
	for f in c.state.factions.size():
		T.ok(Campaign.men(c.troops(f)) > 100, "faction %d still has troops" % f)


## The captain's price is kept back on every turn a city could raise an army, so the due turn has it.
func test_ai_keeps_the_captains_price_between_sorties() -> void:
	var c := _made(1)
	c.state.turn = CampaignData.AI.first_attack_turn + 1 # an off turn
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST + 50
	CampaignAI.take_turn(c, 1)
	T.ok(
		c.state.factions[1].gold >= CampaignData.CAPTAIN_COST,
		"kept: %d" % c.state.factions[1].gold,
	)


## With a hoard of gold (and Harrowgate's small support) it hires until the upkeep would pass its share of the income,
## not until the gold is gone.
func test_the_computer_does_not_spend_a_hoard_into_bankruptcy() -> void:
	var c := _made(1)
	c.state.factions[0].gold = 20000
	CampaignAI.economy(c, 0)
	T.ok(
		c.upkeep(0) <= c.income(0) * CampaignData.AI.upkeep_share,
		"upkeep %d, income %d" % [c.upkeep(0), c.income(0)],
	)
	T.ok(c.state.factions[0].gold > 5000, "gold is left: %d" % c.state.factions[0].gold)


## A second army goes out while the first is in the field, from the other city, when a city can raise and fill it.
func test_ai_raises_a_second_army_when_allowed() -> void:
	var c := _made(1)
	c.state.armies.clear()
	c.add_army(1, 6, { swarm = 300 }) # a Dead army out in the field, strong enough for walled Harrowgate
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 10 }) # a target for both, so neither stops and joins a garrison
	c.state.cities[1].owner = 1 # the ruin is theirs already
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST
	c.state.turn = CampaignData.AI.first_attack_turn
	CampaignAI.take_turn(c, 1)
	T.eq(dead_armies(c).size(), 2, "a second army is raised")
	T.ok(c.state.factions[1].gold < CampaignData.CAPTAIN_COST, "and paid for")


func test_ai_raises_no_army_it_cannot_fill() -> void:
	var c := _made(1)
	c.state.armies.clear()
	for ct: Dictionary in c.state.cities:
		ct.garrison_regiments = c.state.new_regiments({ swarm = CampaignData.AI.min_garrison - 1 })
	sortie_turn(c)
	T.eq(dead_armies(c).size(), 0, "garrisons under min_garrison send nobody")
	# guard (green before this task too: the limit was already kept by _sortie_due)
	var limit_c := Campaign.create(1)
	limit_c.state.armies.clear()
	var limit := limit_c.army_limit(1)
	for i in limit:
		limit_c.add_army(1, 6, { swarm = 10 }) # standing in the field
	sortie_turn(limit_c)
	# idle armies go home and join the muster garrison, so a new army may take their place: the count is what is capped
	T.ok(dead_armies(limit_c).size() <= limit, "and none past the limit (%d)" % limit)


## Saving is not capped by the price: the keep's third level (600) is built when the graveyard 3 behind it is wanted
## (the graveyard's third level needs keep 3, Campaign.can_build: the keep is built first).
func test_ai_reaches_keep_3_when_it_is_wanted() -> void:
	var c := _made(1)
	for i in [2, 3]:
		c.state.cities[i].buildings = {
			keep = 2,
			barracks = 2,
			range = 1,
			stable = 2,
			market = 2,
			graveyard = 2,
			smithy = 2,
			wall = 2,
		}
	_set_garrison(c, 3, "swarm", 3000) # a quarter of a troop each: near the support of 1300
	for turn in 15:
		CampaignAI.economy(c, 1)
		c.state.current = c.state.factions.size()
		c.advance()
	T.ok(
		c.state.cities[2].buildings.keep == 3 or c.state.cities[3].buildings.keep == 3,
		"keep 3 within 15 turns",
	)


## Once it saves for a building, no lower one spends the savings.
func test_ai_saving_is_not_spent_on_a_lower_building() -> void:
	var c := builder(250, 2, 1, 0) # market 2 (250 and a batch of the Dead's cheap troops) is out of reach, the wall (200) would fit
	T.eq(CampaignAI.build(c, 1), CampaignData.BUILDINGS.market.levels[1].cost + _batch(c, 1), "saves price and the batch")
	T.ok(c.state.cities[2].building.is_empty(), "no wall out of the savings")
	T.eq(c.state.factions[1].gold, 250, "gold kept")


## A 3-place village over its support gets the farm before the market.
func test_ai_builds_a_farm_before_a_market_over_support() -> void:
	var c := _made(1)
	c.state.armies.clear()
	c.state.cities[0].size = "city" # seven places: the hiring buildings (sanctum and workshop too, the workshop at 2 for the Mangonel) take five, two are free
	c.state.cities[0].buildings = { keep = 2, barracks = 2, range = 1, stable = 2, sanctum = 2, workshop = 2, wall = 1 }
	c.assign_places()
	c.state.factions[0].gold = 5000 # above the Humans' whole-regiment batch the computer keeps back
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 100 })
	T.ok(c.feed(0) < CampaignData.AI.farm_near * c.support(0), "setup: under the support")
	CampaignAI.build(c, 0)
	T.eq(c.state.cities[0].building.get("key"), "market", "under the support: the market")
	c.state.cities[0].building = { }
	c.state.factions[0].gold = 5000
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 600 })
	T.ok(c.feed(0) >= CampaignData.AI.farm_near * c.support(0), "setup: over the support")
	CampaignAI.build(c, 0)
	T.eq(c.state.cities[0].building.get("key"), "farm", "over the support: the farm takes the place")


## Saving cannot deadlock: a city that cannot take its graveyard (no free place, highest level) saves nothing, and the
## gold hires.
func test_ai_saving_never_deadlocks() -> void:
	var c := builder(10000, 2, 2, 2) # above the whole-regiment batch the computer keeps back
	c.state.cities[2].buildings.graveyard = 3 # the highest level
	c.state.cities[3].buildings = {
		keep = 2,
		barracks = 1,
		range = 1,
		stable = 2,
		market = 2,
		smithy = 2,
		wall = 2,
		graveyard = 3,
	} # five places, all held
	T.eq(CampaignAI.build(c, 1), 0, "no graveyard can start: nothing to save for")
	_set_garrison(c, 3, "swarm", 3000)
	var muster := CampaignAI.muster(c, 1)
	T.eq(muster, 3, "setup: the 3000 swarm city is the muster")
	var before: int = Regiments.men(c.state.cities[muster].garrison_regiments)
	CampaignAI.economy(c, 1)
	T.ok(Regiments.men(c.state.cities[muster].garrison_regiments) > before, "and the gold hires")


## No barracks anywhere (no muster, CampaignAI.muster is -1): the faction still wants one, or it could never hire again.
func test_ai_wants_a_barracks_when_it_has_no_muster() -> void:
	var c := Campaign.from_state(Campaign.generated(5, "medium", "humans", 3))
	for ct: Dictionary in c.state.cities:
		if ct.owner == 1:
			ct.buildings.erase("barracks")
	T.eq(CampaignAI.muster(c, 1), -1, "setup: no muster")
	var home := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == 1:
			home = i
			break
	T.ok(home >= 0, "setup: faction 1 owns a city")
	T.ok(CampaignAI._needed(c, 1, home, "barracks"), "it wants a barracks again")


## A faction with no cities has no income: economy neither crashes nor hires nor spends.
func test_economy_with_no_cities() -> void:
	var c := _made(1)
	for ct: Dictionary in c.state.cities:
		if ct.owner == 1:
			ct.owner = -1
	c.state.factions[1].gold = 1000
	CampaignAI.economy(c, 1)
	T.eq(c.state.factions[1].gold, 1000, "nothing spent")
	T.eq(c.income(1), 0, "no income")


## troops / feed / upkeep with an `extra` count the extra men and leave the state alone; without it they are the old sums.
func test_troops_feed_upkeep_with_extra() -> void:
	var c := _made(1)
	var base := 0.0
	var load := 0.0
	var all := c.troops(0)
	for k: String in all:
		base += ceili(all[k] / 10.0) * float(GameData.UNITS[k].upkeep)
		load += all[k] * float(GameData.UNITS[k].get("food", 1.0))
	T.eq(c.troops(0, { }), all, "empty extra: the same troops")
	T.eq(c.feed(0), load, "feed is the sum of the food")
	T.eq(c.feed(0, { }), load, "empty extra: the same feed")
	T.ok(c.feed(0) <= c.support(0), "setup: under the support")
	T.eq(c.upkeep(0), ceili(base - 0.000001), "upkeep is the sum of the tens")
	T.eq(c.upkeep(0, { }), c.upkeep(0), "empty extra: the same upkeep")
	var garrison: Dictionary = _counts(c.state.cities[0].garrison_regiments)
	var extra := { recruit = 100 }
	T.eq(c.troops(0, extra).recruit, all.recruit + 100, "the extra men are counted")
	T.eq(c.feed(0, extra), load + 100.0, "and weigh their food")
	T.ok(c.upkeep(0, extra) > c.upkeep(0), "and cost upkeep")
	T.eq(_counts(c.state.cities[0].garrison_regiments), garrison, "the state is untouched")
	T.eq(extra, { recruit = 100 }, "so is the extra")


## The Dead hire ranged troops and cavalry too: after the barracks the computer builds the range and the stable.
func test_ai_builds_range_and_stable_for_the_troops_it_hires() -> void:
	var c := builder(10000, 2, 0, 0) # above the whole-regiment batch the computer keeps back
	c.state.cities[2].buildings.erase("range")
	c.state.cities[2].buildings.erase("stable")
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "range", "range after the barracks")
	c.state.cities[2].building = { }
	c.state.cities[2].buildings.range = 1
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "stable", "then the stable")
	c = builder(10000, 2, 0, 0)
	c.state.cities[2].buildings.range = 0
	c.state.cities[2].garrison_regiments = c.state.new_regiments({ })
	c.state.cities[3].buildings.erase("barracks") # so city 2 is the muster (the only city with a barracks)
	c.state.factions[1].gold = GameData.UNITS.swarm.cost * Regiments.size_of("swarm") # one whole swarm regiment
	CampaignAI.recruit(c, 1)
	T.eq(_counts(c.state.cities[2].garrison_regiments).get("shooter", 0), 0, "no range, no shooters")
	T.ok(_counts(c.state.cities[2].garrison_regiments).get("swarm", 0) > 0, "the barracks still hires")


## A city at keep 1 with every building at level 1 builds the keep, then (keep 2) the next level of the market.
func test_ai_builds_the_keep_when_it_gates_the_next_level() -> void:
	var c := builder(10000, 2, 1, 1) # above the whole-regiment batch the computer keeps back
	c.state.cities[2].buildings.keep = 1
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "keep", "keep 1 caps market 2: the keep first")
	c.state.cities[2].building = { }
	c.state.cities[2].buildings.keep = 2
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "market", "keep 2: market 2")
	c = builder(10000, 2, 1, 1)
	c.state.cities[2].buildings.keep = 1
	c.state.cities[0].buildings = { keep = 1, barracks = 1, range = 1, stable = 1, market = 1, wall = 1 } # the Humans, a computer for once (stable 2 wants keep 2)
	c.state.factions[0].controller = "ai"
	c.state.factions[0].gold = 10000
	CampaignAI.build(c, 0)
	T.eq(c.state.cities[0].building.get("key"), "keep", "faction 0 as the computer builds its keep")


func test_ai_keeps_a_recruit_batch_when_building() -> void:
	var c := _made(1)
	var batch: int = _batch(c, 1) # a whole regiment now (was a batch of 10)
	var cost: int = CampaignData.BUILDINGS.market.levels[0].cost
	c = builder(cost + batch - 1, 2, 0, 2)
	CampaignAI.build(c, 1)
	T.ok(c.state.cities[2].building.is_empty(), "one gold short of cost + a regiment: no building")
	c = builder(cost + batch, 2, 0, 2)
	CampaignAI.build(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "market", "cost + a regiment: builds")
	T.eq(c.state.factions[1].gold, batch, "one regiment kept")


func test_ai_takes_buildings_into_its_turn() -> void:
	var c := builder(10000, 2, 0, 0) # above the whole-regiment batch the computer keeps back
	CampaignAI.take_turn(c, 1)
	T.eq(c.state.cities[2].building.get("key"), "market", "take_turn builds")
	T.ok(count(_counts(c.state.cities[2].garrison_regiments)) > 640, "and still hires with the rest")


## The Dead may attack from node 2 (garrison 600 swarm, 60 shooters, 40 chargers); Harrowgate is far, the ruin near.
func sortie_turn(c: Campaign) -> void:
	_reveal(c, 1) # the sortie needs a town to go at: give the faction sight of the map (see _reveal)
	c.state.factions[1].gold = CampaignData.CAPTAIN_COST # the price of the sortie's captain, nothing to hire with
	c.state.turn = CampaignData.AI.first_attack_turn
	CampaignAI.take_turn(c, 1)


func test_ai_picks_the_best_odds_not_the_nearest() -> void:
	var c := _made(1)
	c.state.cities[1].owner = 0 # the ruin, nearest, held by a strong human garrison
	c.state.cities[1].garrison_regiments = c.state.new_regiments({ spearman = 1500, archer = 500 })
	c.state.armies.clear()
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 10 }) # weak
	# from Duskhallow: Vellmoor's road to Harrowgate runs through the ruin, which a march would have to fight first
	c.state.cities[2].garrison_regiments = c.state.new_regiments({ swarm = 200 })
	sortie_turn(c)
	var armies := dead_armies(c)
	T.eq(armies.size(), 1, "attacks")
	T.eq(armies[0].target, c.node_cell(0), "Harrowgate, the weak far city, not the strong near ruin")


func test_ai_does_not_attack_below_the_odds() -> void:
	var c := _made(1)
	c.state.cities[1].owner = 0
	c.state.cities[1].garrison_regiments = c.state.new_regiments({ spearman = 1500, archer = 500 })
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ spearman = 1500, archer = 500 })
	sortie_turn(c)
	T.eq(dead_armies(c).size(), 0, "no army: every target is too strong")
	T.eq(_counts(c.state.cities[2].garrison_regiments).swarm, 600, "garrison untouched")


func test_ai_odds_use_the_attack_odds_of_the_data() -> void:
	# a sortie of 3 x the strength of the defender is sent, 1 x is not
	var c := _made(1)
	c.state.cities[1].owner = 0
	var army := { swarm = 360, shooter = 36, charger = 24 } # what city 2 sends
	var odds := CampaignAI.sortie_odds(c, 1, army, 1)
	T.ok(
		odds > CampaignData.AI.attack_odds,
		"an undefended city is far above the threshold: %s" % odds,
	)
	c.state.cities[1].garrison_regiments = c.state.new_regiments({ spearman = 400, archer = 400 })
	_reveal(c, 1) # fog: the odds weigh the garrison as last seen, so faction 1 sees the new one
	T.ok(
		CampaignAI.sortie_odds(c, 1, army, 1) < CampaignData.AI.attack_odds,
		"a strong garrison is below it",
	)


## Phase 6 Ruling 11: a threat is a foe army whose odds against the city are AI.threat_odds or better; the Humans' start
## army is one against Vellmoor, 60 spearmen are not.
func test_ai_keeps_a_threatened_garrison_home() -> void:
	var c := _made(1)
	var start: Dictionary = CampaignData.START.armies[0]
	T.ok(
		CampaignAI.sortie_odds(c, 0, start.units, 2, start.hero) >= CampaignData.AI.threat_odds,
		"setup: a threat",
	)
	T.ok(
		CampaignAI.sortie_odds(c, 0, { spearman = 60 }, 2) < CampaignData.AI.threat_odds,
		"setup: no threat",
	)
	c.state.armies[0].cell = _cell_at_turns(c, 2, 1) # one turn from Vellmoor (node 2)
	sortie_turn(c)
	T.eq(
		_counts(c.state.cities[2].garrison_regiments).swarm,
		600,
		"Vellmoor, with an army at its gate, keeps everyone",
	)
	var armies := dead_armies(c)
	T.eq(armies.size(), 1, "the other city sends")
	T.eq(armies[0].cell != c.node_cell(2), true, "from Duskhallow")
	T.ok(_counts(c.state.cities[3].garrison_regiments).swarm < 600, "its garrison dropped")
	# two steps away still counts, three do not, and a weak army at the gate does not
	c = Campaign.create(1)
	c.state.armies[0].cell = _cell_at_turns(c, 2, 2) # two turns from Vellmoor
	sortie_turn(c)
	T.eq(_counts(c.state.cities[2].garrison_regiments).swarm, 600, "two road steps: threatened")
	c = Campaign.create(1)
	c.state.armies[0].cell = _cell_at_turns(c, 2, 3) # three turns from Vellmoor: free to send
	sortie_turn(c)
	T.ok(_counts(c.state.cities[2].garrison_regiments).swarm < 600, "three road steps: free to send")
	c = Campaign.create(1)
	c.state.armies.clear()
	c.add_army(0, 7, { spearman = 60 })
	sortie_turn(c)
	T.ok(_counts(c.state.cities[2].garrison_regiments).swarm < 600, "a weak army at the gate: free to send")


func test_human_city_wins_a_tie() -> void:
	var c := _made(1)
	c.state.cities[2].owner = 0 # a human city three steps from Duskhallow, like the ruin
	c.state.cities[2].node = 7
	c.state.cities[2].cell = c.node_cell(7)
	_reveal(c, 1) # the faction must know the city's new owner (see _reveal)
	T.eq(CampaignAI.target_city(c, 1, c.node_cell(3)), 2, "the human city, not the ruin with the lower index")
	c.state.cities[2].owner = 1
	_reveal(c, 1)
	T.eq(CampaignAI.target_city(c, 1, c.node_cell(3)), 1, "no human city: the ruin")


func test_dead_army_arrives() -> void:
	var c := _made(1)
	c.state.armies.clear() # Harrowgate is weak, so that the Dead's odds allow the siege
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 10 })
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
	var c := _made(1)
	for f in c.state.factions:
		f.controller = "ai"
	for i in 40:
		var r := c.advance()
		T.ok(r.kind != "turn" and r.kind != "battle", "no person needed: %s" % r.kind)
		if r.kind == "over":
			break


# ---- sieges (phase B, Task 7) ----
const TOWN := 3 # Duskhallow: Dead, a town, wall 1; the Humans' army can march on it from node 9


## Every faction played by the computer; the Humans' army (id 0) at node 9, marching on Duskhallow.
func computer_siege() -> Campaign:
	var c := _made(1)
	for f in c.state.factions:
		f.controller = "ai"
	c.state.armies[0].cell = c.node_cell(9)
	c.state.armies[0].target = c.node_cell(TOWN)
	return c


## The same, with the Humans' army already besieging (it arrived this turn: moves 0) and its next turn begun.
func besieging() -> Campaign:
	var c := computer_siege()
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 10.0
	c.move_to_node(0, TOWN)
	c.state.armies[0].points = CampaignData.ARMY_POINTS
	return c


func ladders_ready(c: Campaign) -> void:
	c.state.cities[TOWN].siege.ladder_points = CampaignData.LADDER_COST * CampaignData.LADDERS_TO_ASSAULT


func test_ai_data_for_sieges() -> void:
	T.ok(CampaignData.AI.assault_odds >= 1.0, "an assault needs odds in its favour")
	T.ok(
		CampaignData.AI.sally_odds >= CampaignData.AI.assault_odds,
		"a sally is not riskier than an assault",
	)
	T.ok(
		CampaignData.AI.give_up_share > 0.0 and CampaignData.AI.give_up_share < 1.0,
		"give-up share is a share",
	)


func test_computer_army_besieges_a_walled_city_without_a_battle() -> void:
	var c := computer_siege()
	# since phase 6 Ruling 11 an army re-plans each turn and goes only at attack_odds: a garrison it may attack
	c.state.cities[TOWN].garrison_regiments = c.state.new_regiments({ swarm = 200, shooter = 20 })
	_reveal(c, 0) # fog: the Humans see the garrison they weigh
	CampaignAI.take_turn(c, 0)
	T.eq(c.state.pending_battle, { }, "no battle")
	T.eq(c.siege_of(TOWN).get("faction"), 0, "the Humans (as computer) besiege the town")
	T.eq(c.state.cities[TOWN].owner, 1, "not taken")
	T.eq(c.stats.sieges, 1, "counted")
	T.eq(c.stats.assaults, 0, "no ladders: no assault")


func test_computer_besieger_waits_without_ladders() -> void:
	var c := besieging()
	_garrison(c, TOWN, { swarm = 5 }) # weak: only the ladders are missing
	CampaignAI.take_turn(c, 0)
	T.eq(c.stats.assaults, 0, "no ladders, no assault")
	T.ok(not c.siege_of(TOWN).is_empty(), "the siege goes on")


func test_computer_besieger_assaults_with_ladders_and_odds() -> void:
	var c := besieging()
	_garrison(c, TOWN, { swarm = 5 })
	ladders_ready(c)
	CampaignAI.take_turn(c, 0)
	T.eq(c.stats.assaults, 1, "storms")
	T.eq(c.state.cities[TOWN].owner, 0, "and wins the weak town")


func test_computer_besieger_waits_below_the_odds() -> void:
	var c := besieging()
	ladders_ready(c)
	# Since phase 4 Task 3 (bows 50 to 90 m) the 230 men with 80 bows beat the start garrison of 700 (odds 2.0; fought: 135
	# such men take a town of 600), so the garrison here is half as big again (odds 0.96).
	_garrison(c, TOWN, { swarm = 900, shooter = 90, charger = 60 })
	var odds := CampaignAI.sortie_odds(c, 0, Regiments.counts(c.state.armies[0].regiments), TOWN)
	T.ok(odds < CampaignData.AI.assault_odds, "setup: odds %s are below the threshold" % odds)
	CampaignAI.take_turn(c, 0)
	T.eq(c.stats.assaults, 0, "waits")
	T.ok(not c.siege_of(TOWN).is_empty(), "still besieging")


func test_computer_assaults_when_the_city_starves() -> void:
	# the same army: with the garrison starved down, the odds reach the threshold and it storms
	var c := besieging()
	ladders_ready(c)
	c.state.cities[TOWN].food = 0
	_garrison(c, TOWN, { swarm = 20, shooter = 2 })
	CampaignAI.take_turn(c, 0)
	T.eq(c.stats.assaults, 1, "storms the starved city")


func test_computer_lifts_a_siege_when_worn_down() -> void:
	var c := besieging()
	ladders_ready(c)
	c.state.armies[0].regiments = c.state.new_regiments({ spearman = 10 }) # a tenth of what it came with
	CampaignAI.take_turn(c, 0)
	T.eq(c.besieged_city(0), -1, "the siege is lifted")
	T.eq(c.siege_of(TOWN), { }, "the city is free")
	T.eq(c.stats.assaults, 0, "it did not storm")
	var a: Dictionary = c.state.armies[c.army_index(0)]
	T.ok(a.target == c.node_cell(0) or a.cell != c.node_cell(3), "it marches home (Harrowgate, node 0)")


func test_computer_keeps_besieging_when_not_worn_down() -> void:
	var c := besieging()
	var n := Regiments.men(c.state.armies[0].regiments)
	var keep := ceili(n * (CampaignData.AI.give_up_share + 0.1))
	c.state.armies[0].regiments = c.state.new_regiments({ spearman = keep })
	CampaignAI.take_turn(c, 0)
	T.eq(c.besieged_city(0), TOWN, "above the give-up share: stays")


func test_charger_army_assaults_on_the_turn_it_arrives() -> void:
	var c := _made(1)
	for f in c.state.factions:
		f.controller = "ai"
	c.state.armies.clear()
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ recruit = 5 }) # Harrowgate, walled, nearly empty
	var path := c.grid.path(c.node_cell(2), c.node_cell(0))
	var id: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = path[path.size() - 2], units = { swarm = 300, charger = 40 }, hero = "" })
	c.state.armies[c.army_index(id)].target = c.node_cell(0)
	CampaignAI.take_turn(c, 1)
	T.eq(c.stats.sieges, 1, "arrives and besieges")
	T.eq(c.stats.assaults, 1, "and storms at once: chargers need no ladders")
	T.eq(c.state.cities[0].owner, 1, "Harrowgate falls")


func test_computer_defender_sallies_with_strong_odds() -> void:
	var c := besieging()
	c.state.armies[0].regiments = c.state.new_regiments({ recruit = 10 }) # a token besieger
	c.state.current = 1
	CampaignAI.take_turn(c, 1)
	T.eq(c.stats.sallies, 1, "the Dead sally")


func test_computer_defender_does_not_sally_with_weak_odds() -> void:
	var c := besieging()
	c.state.armies[0].regiments = c.state.new_regiments({ spearman = 5000 })
	c.state.current = 1
	CampaignAI.take_turn(c, 1)
	T.eq(c.stats.sallies, 0, "waits behind the walls")
	T.ok(not c.siege_of(TOWN).is_empty(), "still besieged")


func test_computer_humans_sally_too() -> void:
	var c := _made(1)
	for f in c.state.factions:
		f.controller = "ai"
	c.state.armies.clear()
	var path := c.grid.path(c.node_cell(2), c.node_cell(0))
	var id: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = path[path.size() - 2], units = { swarm = 60 }, hero = "" })
	c.move_to_node(id, 0)
	T.eq(c.siege_of(0).get("faction"), 1, "the Dead besiege Harrowgate")
	c.state.cities[0].garrison_regiments = c.state.new_regiments({ spearman = 400, archer = 200 })
	c.state.current = 0
	CampaignAI.take_turn(c, 0)
	T.eq(c.stats.sallies, 1, "faction 0 as computer sallies")


func test_siege_remembers_what_it_started_with() -> void:
	var c := besieging()
	var n := Regiments.men(c.state.armies[0].regiments)
	T.eq(c.siege_of(TOWN).men, n, "the siege keeps the starting strength")


## A computer army that takes an empty village without barracks stays an army (it does not join the village's garrison,
## where it would be stranded: _sortie needs barracks and _plan only moves armies) and marches on to the muster.
func test_a_conquering_army_does_not_stay_in_a_village_without_barracks() -> void:
	var c := Campaign.from_state(Campaign.generated(5, "medium", "humans", 3))
	_reveal(c, 1) # the army must know the neutral village to take it (see _reveal)
	for i in c.state.camps.size(): # a camp is a new alternative to the village: this test is about the village
		c.state.camps[i].beaten = true
	var dead := dead_armies(c)
	T.ok(not dead.is_empty(), "setup: faction 1 has an army")
	var a: Dictionary = dead[0]
	var best := -1
	var best_steps := 1 << 30
	for i in c.state.cities.size():
		if c.state.cities[i].owner != -1:
			continue
		var steps := c.turns_between(a.cell, c.state.cities[i].cell)
		if steps >= 0 and steps < best_steps:
			best = i
			best_steps = steps
	T.ok(best >= 0, "setup: a neutral city")
	for i in c.state.cities.size():
		if c.state.cities[i].owner == -1:
			c.state.cities[i].garrison_regiments = c.state.new_regiments({ } if i == best else { spearman = 5000 })
	_reveal(c, 1) # again: the garrisons it weighs are the ones just set
	a.cell = c.node_cell(c._neighbours(c.state.cities[best].node)[0])
	a.points = CampaignData.ARMY_POINTS * 10.0
	var men := Regiments.men(a.regiments)
	CampaignAI.take_turn(c, 1)
	T.eq(c.state.cities[best].owner, 1, "the army took the village")
	T.ok(c.army_index(a.id) >= 0, "the army is still an army")
	T.eq(Regiments.men(c.state.cities[best].garrison_regiments), 0, "it did not join the village's garrison")
	T.ok(CampaignAI.muster(c, 1) != best, "the village is not the muster")
	for i in 6:
		c.state.turn += 1
		for army: Dictionary in c.state.armies:
			army.points = CampaignData.ARMY_POINTS
		CampaignAI.take_turn(c, 1)
	T.ok(Regiments.men(c.state.cities[best].garrison_regiments) < men, "the men did not get stuck in the village")
	var held := 0
	var m := CampaignAI.muster(c, 1)
	if m >= 0:
		held = Regiments.men(c.state.cities[m].garrison_regiments)
	for army: Dictionary in c.state.armies:
		if army.faction == 1:
			held += Regiments.men(army.regiments)
	T.ok(held >= men, "the muster and the armies hold the men")


## A faction whose troops can be promoted wants barracks level 2 (the first promotion, Ruling 6); level 3 it does not chase.
func test_ai_wants_the_barracks_for_the_first_promotion() -> void:
	var c := _made(1)
	for f: int in c.state.factions.size():
		T.eq(CampaignAI._hired_level(c, f, "barracks"), 2, "faction %d" % f)


## Phase E Task 15: the computer hires whole regiments at the price x size, and keeps its gold while it cannot pay one.
func test_ai_hires_regiments() -> void:
	var c := builder(5000, 2, 2, 2)
	var before: int = c.state.cities[2].garrison_regiments.size()
	c.state.factions[1].gold = 3 # under the price of every whole regiment (the Dead's cheapest is a 4 g Gravedigger)
	CampaignAI.recruit(c, 1)
	T.eq(c.state.cities[2].garrison_regiments.size(), before, "short of a regiment: nothing hired")
	T.eq(c.state.factions[1].gold, 3, "the gold is kept")
	c.state.factions[1].gold = 2000
	CampaignAI.recruit(c, 1)
	var hired: Array = c.state.cities[2].garrison_regiments.slice(before)
	T.ok(not hired.is_empty(), "with the gold for regiments it hires")
	var paid := 0
	for g: Dictionary in hired:
		T.eq(g.men, Regiments.size_of(g.key), "%s: a full regiment" % g.key)
		paid += g.men * GameData.UNITS[g.key].cost
	T.eq(c.state.factions[1].gold, 2000 - paid, "paid the price x size of each")


## Phase E Task 15: two regiments of a key in one place that fit into one are merged; a pair that does not fit, and a
## pair of different keys, stay.
func test_ai_merges_half_empty() -> void:
	var c := _made(1)
	var full := Regiments.size_of("swarm")
	var g: Array = c.state.cities[2].garrison_regiments
	g.clear()
	g.append_array(c.state.new_regiments({ swarm = full / 4 }))
	g.append_array(c.state.new_regiments({ swarm = full / 2 }))
	g.append_array(c.state.new_regiments({ shooter = 5 }))
	g.append_array(c.state.new_regiments({ swarm = full * 3 / 4 }))
	T.eq(CampaignAI.merge_regiments(c, 1), 1, "the quarter joins the half; three quarters and the rest do not fit")
	T.eq(Regiments.counts(g), { swarm = full * 3 / 2, shooter = 5 }, "no man lost")
	T.eq(g.size(), 3, "three regiments left")
	T.eq(CampaignAI.merge_regiments(c, 1), 0, "nothing more to merge")
