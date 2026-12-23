extends RefCounted
## Armies on the living map's cells (phase D Task 2): movement points, a plan's turns, orders that cannot be walked,
## towns taken or besieged on their cell, and a save from before the new map refused with a plain message.

const DIR := "res://tests/saves"


func _made(seed: int, factions: int) -> Campaign:
	return Campaign.from_state(_towns(seed, "small", factions))


func _army(c: Campaign, faction: int, cell: Vector2i, men := 40) -> int:
	var id: int = c.state.next_army_id
	c.state.add_army({ faction = faction, cell = cell, units = { recruit = men } })
	return id


func _at(c: Campaign, id: int) -> Dictionary:
	return c.state.armies[c.army_index(id)]


## A pair of cells with a plain way between them at least `steps` long, far from roads and crossings.
func _plain_run(g: MapGrid, steps: int) -> Array[Vector2i]:
	for y in g.size.y:
		for x in range(0, g.size.x - steps):
			var a := Vector2i(x, y)
			var b := a + Vector2i(steps, 0)
			if not g.inside(b):
				continue
			var cells := g.path(a, b)
			if cells.size() - 1 < steps:
				continue
			var plain := true
			for cell: Vector2i in cells:
				if (
					g.ground_at(cell) != "plain"
					or g.has(cell, MapGrid.ROAD)
					or g.has(cell, MapGrid.RIVER)
					or g.has(cell, MapGrid.TOWN)
				):
					plain = false
					break
			if plain:
				return [a, b]
	return [] as Array[Vector2i]


## A player's army standing on the first plain cell found.
func test_army_walks_its_points() -> void:
	var c := _made(3, 2)
	var run := _plain_run(c.grid, 30)
	T.ok(run.size() == 2, "the map has 30 plain cells in a line")
	if run.size() != 2:
		return
	c.state.armies.clear()
	var id := _army(c, 0, run[0])
	var a := _at(c, id)
	c.move_army(id, run[1])
	var walked := c.grid.path(run[0], a.cell)
	T.ok(c.grid.path_cost(walked) <= CampaignData.ARMY_POINTS + 0.0001, "the walk fits the turn's points")
	var onward := c.grid.path(a.cell, run[1])
	T.ok(onward.size() > 1, "the order is not finished")
	T.ok(a.points < c.grid.path_cost([onward[0], onward[1]]), "the next cell costs more than is left")
	T.eq(a.target, run[1], "the target is kept")
	T.ok(not c.can_march_on(id), "what is left pays for no step: no March on") # playtest round 3: offered with 0 of 8 moves
	var before: Vector2i = a.cell
	c._new_round()
	T.eq(a.cell, before, "a person's army waits for his word in the next round")
	T.ok(c.has_order(id), "and keeps its order")
	T.ok(c.can_march_on(id), "which can go on")
	c.march_on(id)
	T.ok(a.cell != before, "march on goes on with it")
	var rounds := 0
	while a.target != Campaign.NO_CELL and rounds < 10:
		c._new_round()
		c.march_on(id)
		rounds += 1
	T.eq(a.cell, run[1], "the army reaches its target")
	T.eq(a.target, Campaign.NO_CELL, "and the order clears")


func test_a_computer_army_marches_on_by_itself_and_an_order_can_be_dropped() -> void:
	var c := _made(3, 2)
	var run := _plain_run(c.grid, 30)
	c.state.armies.clear()
	var foe := _army(c, 1, run[0])
	c.move_army(foe, run[1])
	var before: Vector2i = _at(c, foe).cell
	c._new_round()
	T.ok(_at(c, foe).cell != before, "the computer's army goes on")
	c.cancel_march(foe)
	T.ok(not c.has_order(foe), "cancel drops the order")


func test_plan_ends_per_turn() -> void:
	var c := _made(3, 2)
	var run := _plain_run(c.grid, 30)
	T.ok(run.size() == 2, "the map has 30 plain cells in a line")
	if run.size() != 2:
		return
	c.state.armies.clear()
	var id := _army(c, 0, run[0])
	var p := c.plan(id, run[1])
	var turns := ceili(c.grid.path_cost(p.cells) / CampaignData.ARMY_POINTS)
	T.ok(abs(p.ends.size() - turns) <= 1, "one march end a turn (%d ends, %d turns)" % [p.ends.size(), turns])


func test_unreachable_order_moves_nothing() -> void:
	var c := _made(3, 2)
	var run := _plain_run(c.grid, 4)
	T.ok(run.size() == 2, "a plain start")
	if run.size() != 2:
		return
	c.state.armies.clear()
	var id := _army(c, 0, run[0])
	var a := _at(c, id)
	var river := Campaign.NO_CELL
	for y in c.grid.size.y:
		for x in c.grid.size.x:
			var cell := Vector2i(x, y)
			if c.grid.has(cell, MapGrid.RIVER) and not c.grid.has(cell, MapGrid.BRIDGE) and not c.grid.has(cell, MapGrid.FORD):
				river = cell
				break
		if river != Campaign.NO_CELL:
			break
	T.ok(c.grid.inside(river), "the map has a river cell with no crossing")
	if not c.grid.inside(river):
		return
	T.ok(c.plan(id, river).reason != "", "the plan says why not")
	var before: Vector2i = a.cell
	T.eq(c.move_army(id, river), { }, "nothing moves")
	T.eq(a.cell, before, "the army stays")


func test_enter_empty_neutral_town_takes_it() -> void:
	var c := _made(3, 3)
	c.state.armies.clear()
	var city := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == -1:
			city = i
			break
	T.ok(city >= 0, "a neutral town")
	if city < 0:
		return
	c.state.cities[city].garrison_regiments.clear()
	c.state.cities[city].buildings.wall = 0
	var cell: Vector2i = c.state.cities[city].cell
	var start := Campaign.NO_CELL
	for o in c.grid.circle(cell, 1.0):
		if o != cell and c.grid.cost(o) < INF:
			start = o
			break
	T.ok(c.grid.inside(start), "a way in")
	if not c.grid.inside(start):
		return
	var id := _army(c, 0, start)
	_at(c, id).points = 100.0
	c.move_army(id, cell)
	T.eq(c.state.cities[city].owner, 0, "the mover owns it")


func test_walled_foe_town_starts_siege_on_its_cell() -> void:
	var c := _made(3, 3)
	c.state.armies.clear()
	var city := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner != 0 and not c.state.cities[i].garrison_regiments.is_empty():
			city = i
			break
	T.ok(city >= 0, "a held foe town")
	if city < 0:
		return
	c.state.cities[city].buildings.wall = 1
	var cell: Vector2i = c.state.cities[city].cell
	var start := Campaign.NO_CELL
	for o in c.grid.circle(cell, 1.0):
		if o != cell and c.grid.cost(o) < INF:
			start = o
			break
	T.ok(c.grid.inside(start), "a way in")
	if not c.grid.inside(start):
		return
	var id := _army(c, 0, start)
	_at(c, id).points = 100.0
	var r := c.move_army(id, cell)
	T.eq(r.get("kind"), "siege_started", "a siege")
	T.ok(id in c.state.cities[city].siege.get("armies", []), "the army besieges")
	T.eq(_at(c, id).cell, cell, "it stands on the town's cell")


func test_two_factions_at_one_town_fight_first() -> void:
	var c := _made(3, 3)
	c.state.armies.clear()
	var city := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == 2:
			city = i
			break
	T.ok(city >= 0, "a town of a third faction")
	if city < 0:
		return
	var ct: Dictionary = c.state.cities[city]
	ct.buildings.wall = 1
	var cell: Vector2i = ct.cell
	var besieger := _army(c, 1, cell, 80)
	ct.siege = { faction = 1, armies = [besieger], turns = 0, ladder_points = 0.0, men = 80 }
	var start := Campaign.NO_CELL
	for o in c.grid.circle(cell, 1.0):
		if o != cell and c.grid.cost(o) < INF:
			start = o
			break
	T.ok(c.grid.inside(start), "a way in")
	if not c.grid.inside(start):
		return
	var arriving := _army(c, 0, start)
	_at(c, arriving).points = 100.0
	c.move_army(arriving, cell)
	var pb := c.state.pending_battle
	T.eq(pb.get("kind", ""), "field", "the arriving army fights the besieger in the field first")
	T.eq(pb.get("defender_faction", -1), 1, "the besieger is the defender")
	T.ok(besieger in pb.get("defender_armies", []), "the besieger is in the fight")


func test_old_save_refused_plainly() -> void:
	var got := SaveGame.load_slot("v7", DIR)
	T.eq(got.state, null, "no state")
	T.eq(got.error, "old_version", "refused")
	T.eq(
		SaveGame.message(got.error),
		"This save is from an older version of the game and cannot be loaded.",
		"the plain message",
	)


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
