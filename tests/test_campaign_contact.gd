extends RefCounted
## Contact on the living map (phase D Task 3): a holding-ground rule round armies a faction can see, an attack order that
## follows a moving foe, a march that stops when a new foe comes into sight, orders that clear when the target is gone,
## the nearby armies that join a field battle, the ground a field battle is fought on, and the move log.
##
## Campaigns are built the way production does (Campaign.generated / Campaign.from_state, add_city / add_army) and the
## armies are put on chosen cells.

const OPEN_RUN := 60 # a wide open hand-made map's run of plain cells


## A generated campaign with no armies: a test sets up exactly the ones it asks about.
func _made(seed: int, factions: int) -> Campaign:
	var c := Campaign.from_state(Campaign.generated(seed, "small", "humans", factions))
	c.state.armies.clear()
	return c


## A hand-made open plain map (no rivers): two towns on one open plain, so any cell is walkable and nothing blocks a
## detour. Built as production does: a CampaignState, add_city, add_army, Campaign.from_state.
func _open_campaign() -> Campaign:
	var m := {
		nodes = [
			{ pos = Vector2(100, 100), city = "West", ground = "plain" },
			{ pos = Vector2(100 + OPEN_RUN * CampaignData.MAP_CELL, 100), city = "East", ground = "plain" },
		],
		roads = [[0, 1]],
		rivers = [],
	}
	var s := CampaignState.new()
	s.map = m
	s.factions = [
		{ key = "humans", controller = "human", gold = 0, home = 0, alive = true },
		{ key = "dead", controller = "ai", gold = 0, home = 1, alive = true },
	]
	var grid := MapGrid.of(m)
	s.add_city({ node = 0, owner = 0, size = "town", buildings = { keep = 1 }, garrison = { } }, grid)
	s.add_city({ node = 1, owner = 1, size = "town", buildings = { keep = 1 }, garrison = { } }, grid)
	return Campaign.from_state(s)


## The first land cell of `faction`, from the west edge of the open map.
func _west_cell(c: Campaign) -> Vector2i:
	var home: int = c.state.factions[0].home
	return c.state.cities[c.state.city_at(home)].cell


func _army(c: Campaign, faction: int, cell: Vector2i, men := 40) -> int:
	var id: int = c.state.next_army_id
	c.state.add_army({ faction = faction, cell = cell, units = { recruit = men } })
	return id


func _at(c: Campaign, id: int) -> Dictionary:
	return c.state.armies[c.army_index(id)]


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## The first walkable cell of a generated map whose `battle_ground_key` is `key`.
func _cell_with(c: Campaign, key: String) -> Vector2i:
	for y in c.grid.size.y:
		for x in c.grid.size.x:
			var cell := Vector2i(x, y)
			if c.grid.cost(cell) < INF and c.battle_ground_key(cell) == key:
				return cell
	return Campaign.NO_CELL


## A walkable cell next to `cell`.
func _land_neighbor(c: Campaign, cell: Vector2i) -> Vector2i:
	for o: Vector2i in c.grid.circle(cell, 1.0):
		if o != cell and c.grid.cost(o) < INF:
			return o
	return Campaign.NO_CELL


# ---- attack orders ----

## An attack order follows the foe: it re-plans to the foe's current cell each step and each turn.
func test_attack_order_follows_moving_foe() -> void:
	var c := _open_campaign()
	var a0 := _west_cell(c)
	var mover := _army(c, 0, a0)
	var foe := _army(c, 1, Vector2i(a0.x + 6, a0.y))
	T.ok(c.sees_army(0, foe), "the foe is in sight")
	_at(c, mover).points = 0.6 # one road step, then it stops with points left short
	c.attack_army(mover, foe)
	T.eq(_at(c, mover).cell, Vector2i(a0.x + 1, a0.y), "it walked one step toward the foe")
	T.eq(_at(c, mover).target, Vector2i(a0.x + 6, a0.y), "the order follows the foe's cell")
	T.eq(_at(c, mover).target_army, foe, "against that army")
	# the foe moves; the order re-plans to its new cell, not the old one
	_at(c, foe).cell = Vector2i(a0.x + 5, a0.y)
	_at(c, mover).points = 0.6
	c.attack_army(mover, foe)
	T.eq(_at(c, mover).cell, Vector2i(a0.x + 2, a0.y), "it followed the moving foe")
	T.eq(_at(c, mover).target, Vector2i(a0.x + 5, a0.y), "to the foe's new cell")
	# enough points to reach it: a field battle when it stands next to the foe
	_at(c, mover).points = CampaignData.ARMY_POINTS * 10.0
	var r: Dictionary = c.attack_army(mover, foe)
	T.eq(c.state.pending_battle.get("kind", ""), "field", "a field battle")
	T.eq(_at(c, mover).cell, Vector2i(a0.x + 4, a0.y), "on the cell next to the foe")
	T.eq(_at(c, mover).target_army, -1, "the order clears once the battle is queued")
	T.ok(r.get("attacker_armies", []).has(mover), "the mover attacks")


# ---- holding ground ----

## A plan never enters a cell within Chebyshev 1 of a foe army the mover's faction sees.
func test_held_ground_not_entered() -> void:
	var c := _open_campaign()
	var a0 := _west_cell(c)
	var mover := _army(c, 0, Vector2i(a0.x, a0.y))
	var foe := _army(c, 1, Vector2i(a0.x + 5, a0.y + 1))
	var target := Vector2i(a0.x + 11, a0.y)
	T.ok(c.sees_army(0, foe), "the foe is seen")
	var p := c.plan(mover, target)
	T.ok(p.reason == "", "there is a way round: " + p.reason)
	T.ok(not p.cells.is_empty(), "the plan has cells")
	for cell: Vector2i in p.cells:
		T.ok(_cheb(cell, _at(c, foe).cell) > 1, "the plan holds off the foe at %s" % cell)
	var straight := c.grid.path(a0, target)
	var entered := false
	for cell: Vector2i in straight:
		if _cheb(cell, _at(c, foe).cell) <= 1:
			entered = true
	T.ok(entered, "without the rule the straight road would pass the foe")


## A foe next to the only bridge holds the way: the plan says why, the move does nothing.
func test_held_bridge_blocks_the_way() -> void:
	var c := _bridge_campaign()
	var bridges: Array[Vector2i] = []
	for y in c.grid.size.y:
		for x in c.grid.size.x:
			var cell := Vector2i(x, y)
			if c.grid.has(cell, MapGrid.RIVER) and c.grid.has(cell, MapGrid.BRIDGE):
				bridges.append(cell)
	T.ok(not bridges.is_empty(), "the map has a bridge")
	if bridges.is_empty():
		return
	var bridge: Vector2i = bridges[bridges.size() / 2] # the middle of the bridge's run: one foe's held ground covers it all
	var west := Vector2i(bridge.x - 5, bridge.y)
	var east := Vector2i(bridge.x + 5, bridge.y)
	var mover := _army(c, 0, west)
	var foe := _army(c, 1, Vector2i(bridge.x - 1, bridge.y)) # its held ground covers the bridge
	_at(c, mover).points = CampaignData.ARMY_POINTS * 10.0
	T.ok(c.sees_army(0, foe), "the mover sees the foe by the bridge")
	T.ok(c.grid.cost(west) < INF and c.grid.cost(east) < INF, "land on both banks")
	var p := c.plan(mover, east)
	T.ok(p.reason != "", "the plan says why not: " + p.reason)
	var before: Vector2i = _at(c, mover).cell
	T.eq(c.move_army(mover, east), { }, "nothing moves")
	T.eq(_at(c, mover).cell, before, "the army stays")


## A hand-made map with one river and one bridge over it, no ford: the bridge is the only crossing.
func _bridge_campaign() -> Campaign:
	var m := {
		nodes = [
			{ pos = Vector2(100, 100), city = "West", ground = "plain" },
			{ pos = Vector2(500, 100), city = "East", ground = "plain" },
		],
		roads = [[0, 1]],
		rivers = [PackedVector2Array([Vector2(300, -200), Vector2(300, 400)])],
	}
	var s := CampaignState.new()
	s.map = m
	s.factions = [
		{ key = "humans", controller = "human", gold = 0, home = 0, alive = true },
		{ key = "dead", controller = "ai", gold = 0, home = 1, alive = true },
	]
	var grid := MapGrid.of(m)
	s.add_city({ node = 0, owner = 0, size = "town", buildings = { keep = 1 }, garrison = { } }, grid)
	s.add_city({ node = 1, owner = 1, size = "town", buildings = { keep = 1 }, garrison = { } }, grid)
	return Campaign.from_state(s)


# ---- a new foe stops the march ----

## A march stops (the order kept, the points kept) when a foe comes into sight that was not seen when the step began.
func test_new_foe_in_sight_stops_march() -> void:
	var c := _open_campaign()
	var a0 := _west_cell(c)
	var start := Vector2i(a0.x + 30, a0.y) # far from the home, so the foe is not seen by a city either
	var mover := _army(c, 0, start)
	var foe := _army(c, 1, Vector2i(start.x + int(CampaignData.SIGHT.army) + 1, start.y)) # one past sight: unseen
	var target := Vector2i(start.x + 12, start.y)
	T.ok(not c.sees_army(0, foe), "the foe starts unseen")
	_at(c, mover).points = CampaignData.ARMY_POINTS * 20.0
	c.move_army(mover, target)
	T.eq(_at(c, mover).cell, Vector2i(start.x + 1, start.y), "it stops after the step that brings the foe into sight")
	T.eq(_at(c, mover).target, target, "the order is kept")
	T.ok(_at(c, mover).points > 0.0, "the points are kept")
	var moves: Array[Dictionary] = c.take_moves()
	T.eq(moves.size(), 1, "one move logged")
	T.eq(moves[0].end, "sighted", "logged as sighted")


# ---- the target is gone ----

## A target army that no longer exists clears the order; the army stays.
func test_target_gone_clears_order() -> void:
	var c := _open_campaign()
	var a0 := _west_cell(c)
	var mover := _army(c, 0, a0)
	var foe := _army(c, 1, Vector2i(a0.x + 5, a0.y))
	_at(c, mover).points = 0.6
	c.attack_army(mover, foe)
	T.eq(_at(c, mover).target_army, foe, "an attack order")
	var stay: Vector2i = _at(c, mover).cell
	c.state.armies.remove_at(c.army_index(foe))
	c._continue_marches()
	T.eq(_at(c, mover).target_army, -1, "the order clears")
	T.eq(_at(c, mover).target, Campaign.NO_CELL, "and its cell")
	T.eq(_at(c, mover).cell, stay, "the army stays")


## An attack order whose target leaves sight marches to the last cell it was seen on and clears there.
func test_target_lost_from_sight_stops_at_last_seen() -> void:
	var c := _open_campaign()
	var a0 := _west_cell(c)
	var mover := _army(c, 0, a0)
	var foe := _army(c, 1, Vector2i(a0.x + 6, a0.y))
	T.ok(c.sees_army(0, foe), "the foe starts in sight")
	_at(c, mover).points = 0.6 # one step only, so the order is left unfinished
	c.attack_army(mover, foe)
	var last_seen: Vector2i = _at(c, mover).target
	T.eq(last_seen, Vector2i(a0.x + 6, a0.y), "the order follows the foe's cell")
	# the foe leaves sight
	_at(c, foe).cell = Vector2i(a0.x + 30, a0.y)
	T.ok(not c.sees_army(0, foe), "the foe is out of sight now")
	_at(c, mover).points = CampaignData.ARMY_POINTS * 10.0
	c._continue_marches()
	T.eq(_at(c, mover).cell, last_seen, "it marched to the last cell the foe was seen on")
	T.eq(_at(c, mover).target_army, -1, "the attack order clears")
	T.eq(_at(c, mover).target, Campaign.NO_CELL, "and its cell")


# ---- who joins a field battle ----

## An army of either side within JOIN_REACH cells of either fighter joins; one farther does not.
func test_nearby_armies_join() -> void:
	var c := _open_campaign()
	var a0 := _west_cell(c)
	var mover := _army(c, 0, Vector2i(a0.x + 20, a0.y))
	var foe := _army(c, 1, Vector2i(a0.x + 21, a0.y))
	var own_join := _army(c, 0, Vector2i(a0.x + 18, a0.y)) # 2 cells from the mover
	var own_far := _army(c, 0, Vector2i(a0.x + 16, a0.y)) # 4 cells
	var foe_join := _army(c, 1, Vector2i(a0.x + 23, a0.y)) # 2 cells from the foe
	c.attack_army(mover, foe)
	var pb := c.state.pending_battle
	T.eq(pb.get("kind", ""), "field", "a field battle")
	T.ok(mover in pb.attacker_armies, "the mover attacks")
	T.ok(own_join in pb.attacker_armies, "an own army 2 cells away joins")
	T.ok(not own_far in pb.attacker_armies, "an own army 4 cells away does not")
	T.ok(foe in pb.defender_armies, "the foe defends")
	T.ok(foe_join in pb.defender_armies, "a foe army 2 cells away joins")


# ---- the ground a field battle is fought on ----

## A field battle in a forest circle is fought on forest ground.
func test_forest_battle_on_forest_ground() -> void:
	var c := _made(3, 2)
	var spot := _cell_with(c, "forest")
	T.ok(c.grid.inside(spot), "a forest spot")
	if not c.grid.inside(spot):
		return
	var neighbor := _land_neighbor(c, spot)
	T.ok(c.grid.inside(neighbor), "a way in")
	if not c.grid.inside(neighbor):
		return
	var mover := _army(c, 0, spot)
	var foe := _army(c, 1, neighbor)
	c.attack_army(mover, foe)
	T.eq(c.state.pending_battle.get("kind", ""), "field", "a field battle")
	var st := c.battle_setup(1.0)
	T.ok(not st.terrain.is_empty(), "terrain")
	T.eq(st.terrain[0].kind, "forest", "the first feature is the ground's own kind")
	T.eq(c.battle_ground(spot).name, "Forest", "the ground is forest")


## A river cell in the circle round the spot gives a battle across a river.
func test_river_between_gives_river_battle() -> void:
	var c := _made(3, 2)
	var spot := _cell_with(c, "river")
	T.ok(c.grid.inside(spot), "a riverside spot")
	if not c.grid.inside(spot):
		return
	var neighbor := _land_neighbor(c, spot)
	T.ok(c.grid.inside(neighbor), "a way in")
	if not c.grid.inside(neighbor):
		return
	var mover := _army(c, 0, spot)
	var foe := _army(c, 1, neighbor)
	c.attack_army(mover, foe)
	T.eq(c.state.pending_battle.get("kind", ""), "field", "a field battle")
	var st := c.battle_setup(1.0)
	T.ok(st.rivers.size() > 0, "the field has a river")
	T.eq(c.battle_ground(spot).get("river", false), true, "the ground is a river ground")


# ---- the move log ----

## Every walk appends a move-log entry (first cell the start), take_moves returns it and clears it.
func test_move_log_records_walk() -> void:
	var c := _open_campaign()
	var a0 := _west_cell(c)
	var mover := _army(c, 0, Vector2i(a0.x + 5, a0.y))
	var target := Vector2i(a0.x + 9, a0.y)
	_at(c, mover).points = CampaignData.ARMY_POINTS * 10.0
	c.move_army(mover, target)
	var moves: Array[Dictionary] = c.take_moves()
	T.eq(moves.size(), 1, "one walk logged")
	T.eq(moves[0].army, mover, "its army")
	T.eq(moves[0].faction, 0, "its faction")
	T.eq(moves[0].cells[0], Vector2i(a0.x + 5, a0.y), "the first cell is the start")
	T.eq(moves[0].cells[moves[0].cells.size() - 1], target, "the last is where it ended")
	T.eq(moves[0].end, "", "a plain walk ends in nothing")
	T.eq(c.take_moves(), [], "take_moves clears it")


## BUG-05: a battle that starts during the round change must not drop the march of the armies after it.
func test_a_battle_in_the_round_change_keeps_the_later_marches() -> void:
	var c := _open_campaign()
	var a0 := _west_cell(c)
	var first := _army(c, 0, a0)
	var foe := _army(c, 1, Vector2i(a0.x + 5, a0.y))
	var b := _army(c, 0, Vector2i(a0.x, a0.y + 3))
	var d := _army(c, 0, Vector2i(a0.x, a0.y - 3))
	_at(c, first).points = 0.6
	c.attack_army(first, foe) # a one-step start: the order goes on at the next round change
	for id in [b, d]:
		_at(c, id).points = 0.6
		c.move_to_node(id, 1) # a long march, one step this turn
	var from_b: Vector2i = _at(c, b).cell
	var from_d: Vector2i = _at(c, d).cell
	for a: Dictionary in c.state.armies:
		a.points = CampaignData.ARMY_POINTS * 10.0
	c._continue_marches()
	T.ok(not c.state.pending_battle.is_empty(), "the first army's order started a battle")
	T.eq(c.state.march_queue.size(), c.state.armies.size() - 1 - c.state.armies.find_custom(func(a): return a.id == first), "the later armies wait in the queue")
	T.eq(_at(c, b).cell, from_b, "the second army has not moved yet")
	c.state.pending_battle = { } # the battle is resolved
	c.advance()
	T.ok(c.state.march_queue.is_empty(), "the queue is used up")
	T.ok(_at(c, b).cell != from_b, "the second army marched on")
	T.ok(_at(c, d).cell != from_d, "and the third")


## Phase 9 Part 3 Task 2: the battles the current faction can start this turn, tried on a copy.
func test_battle_options() -> void:
	var c := _open_campaign()
	var at := _west_cell(c) + Vector2i(6, 0)
	var me := _army(c, 0, at, 60)
	var near := _army(c, 1, at + Vector2i(3, 0), 40)
	var far := _army(c, 1, at + Vector2i(30, 0), 40)
	c.update_sight(0)
	var before := JSON.stringify(c.state.to_dict()).hash()
	var list := c.battle_options()
	T.eq(JSON.stringify(c.state.to_dict()).hash(), before, "listing changes nothing")
	T.eq(list.map(func(o: Dictionary) -> int: return o.target), [near], "the near foe only, not the far one %d" % far)
	T.eq([list[0].kind, list[0].army, list[0].men], ["army", me, [60, 40]], "who fights whom")
	T.ok(not c.start_option(list[0]).is_empty(), "the order starts the battle")
	T.ok(is_equal_approx(c.odds(), list[0].odds), "the odds shown are the odds of the battle")
	T.eq(c.forecast(), list[0].forecast, "and so is the forecast")
	var f := c.forecast()
	var inside := 0
	for i in 40:
		c.rng.seed = i
		var r := AutoResolve.resolve(c._base_setup(1.0, Campaign.NO_CAP), c.rng)
		var lost: int = r.losses[0].get("recruit", 0) + r.losses[0].get("spearman", 0) + r.losses[0].get("swordsman", 0)
		inside += int(lost >= f.lost[0] and lost <= f.lost[1])
	T.ok(inside >= 26, "most calculated battles land in the range told: %d of 40, %s" % [inside, f])
	T.eq(c.battle_options(), [] as Array[Dictionary], "no list while a battle waits")
	c.state.pending_battle = { }
	T.eq(c.battle_options(), [] as Array[Dictionary], "an army that attacked is spent")


## A real large map: every option listed starts a battle, whatever order they are taken in, and the list is quick.
func test_battle_options_on_a_large_map() -> void:
	var c := Campaign.from_state(Campaign.generated(3, "large", "humans", 4))
	var a: Dictionary = c.state.armies.filter(func(x: Dictionary) -> bool: return x.faction == 0)[0]
	c.state.current = 0
	var camp: Dictionary = c.state.camps[0]
	a.cell = _land_neighbor(c, camp.cell)
	a.points = 8.0
	c.update_sight(0)
	var t0 := Time.get_ticks_msec()
	var list := c.battle_options()
	print("battle_options: %d in %d ms" % [list.size(), Time.get_ticks_msec() - t0])
	T.ok(list.any(func(o: Dictionary) -> bool: return o.kind == "camp" and o.target == 0), "the camp beside him is listed")
	for o in list:
		T.ok(not c._trial().start_option(o).is_empty(), "starts: %s" % o)
