extends RefCounted
## Fog of war in the campaign rules (phase D Task 4): what a faction has seen, sees now, and remembers, and the panels
## that show only what the viewer sees.
##
## Campaigns are built the way production does (Campaign.generated + Campaign.from_state; a hand-made map through
## CampaignState.add_city / Campaign.from_state).


## A generated campaign the way the game makes one (Campaign.generated + Campaign.from_state).
func _made(seed: int, size: String, count: int) -> Campaign:
	return Campaign.from_state(Campaign.generated(seed, size, "humans", count))


## A hand-made open plain map (no rivers): two towns on one open plain, three factions (the third has no city, so a city
## can change hands out of the viewer's sight). Built as production does.
func _open() -> Campaign:
	var m := {
		nodes = [
			{ pos = Vector2(100, 100), city = "West", ground = "plain" },
			{ pos = Vector2(700, 100), city = "East", ground = "plain" },
		],
		roads = [[0, 1]],
		rivers = [],
	}
	var s := CampaignState.new()
	s.map = m
	s.factions = [
		{ key = "humans", controller = "human", gold = 0, home = 0, alive = true },
		{ key = "dead", controller = "ai", gold = 0, home = 1, alive = true },
		{ key = "dead", controller = "ai", gold = 0, home = 1, alive = true },
	]
	var grid := MapGrid.of(m)
	s.add_city({ node = 0, owner = 0, size = "town", buildings = { keep = 1 }, garrison = { } }, grid)
	s.add_city({ node = 1, owner = 1, size = "town", buildings = { keep = 1 }, garrison = { } }, grid)
	return Campaign.from_state(s)


## A bare map (no cities) with a chosen ground at its first node, so sight over terrain can be told apart. A second far
## node widens the grid, so sight farther than the one-node 8-cell margin can be tested.
func _bare(ground: String) -> Campaign:
	var m := {
		nodes = [
			{ pos = Vector2(500, 300), city = "", ground = ground },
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


func _army(c: Campaign, faction: int, cell: Vector2i, men := 40) -> int:
	var id: int = c.state.next_army_id
	c.state.add_army({ faction = faction, cell = cell, units = { recruit = men } })
	return id


func _at(c: Campaign, id: int) -> Dictionary:
	return c.state.armies[c.army_index(id)]


## The node cell farthest from `from` (so a foe there is out of the viewer's sight).
func _far_cell(c: Campaign, from: Vector2i) -> Vector2i:
	var best := from
	for n in c.map().nodes.size():
		var cell: Vector2i = c.node_cell(n)
		if c.turns_between(from, cell) > c.turns_between(from, best):
			best = cell
	return best


# ---- what a new campaign has seen ----

## A new generated campaign sees only round its home towns: every faction has seen its own home, none has seen another's.
func test_start_sees_only_home() -> void:
	var c := _made(7, "medium", 3)
	for i in c.state.factions.size():
		var home := c.node_cell(c.state.factions[i].home)
		T.ok(c.has_seen(i, home), "faction %d has seen its own home" % i)
		for j in c.state.factions.size():
			if j == i:
				continue
			var other := c.node_cell(c.state.factions[j].home)
			T.ok(not c.has_seen(i, other), "faction %d has not seen faction %d's home" % [i, j])


# ---- walking reveals and remembers ----

## A walk reveals the land it passes and remembers it after the army has gone.
func test_walk_reveals_and_remembers() -> void:
	var c := _open()
	var a0: Vector2i = c.state.cities[0].cell
	var id := _army(c, 0, a0)
	_at(c, id).points = CampaignData.ARMY_POINTS * 6.0
	var target := Vector2i(a0.x + 12, a0.y)
	c.move_army(id, target)
	T.eq(_at(c, id).cell, target, "the army walked the whole way")
	T.ok(c.has_seen(0, target), "the far cell has been seen")
	T.ok(c.sees_cell(0, target), "and is in sight now")
	# the army marches away: the far cell is out of sight, but remembered
	_at(c, id).cell = Vector2i(a0.x + 50, a0.y + 20)
	c.update_sight(0)
	T.ok(not c.sees_cell(0, target), "out of sight once the army has gone")
	T.ok(c.has_seen(0, target), "but still remembered")


# ---- armies in and out of sight ----

## A foe army out of sight is not seen; one within sight is; a faction always sees its own.
func test_army_out_of_sight_not_seen() -> void:
	var c := _open()
	var a0: Vector2i = c.state.cities[0].cell
	_army(c, 0, a0)
	var near := _army(c, 1, Vector2i(a0.x + 5, a0.y))
	var far := _army(c, 1, Vector2i(a0.x + 20, a0.y))
	T.ok(c.sees_army(0, near), "a foe within sight is seen")
	T.ok(not c.sees_army(0, far), "a foe out of sight is not")
	T.ok(c.sees_army(1, far), "a faction always sees its own armies")


# ---- terrain widens sight ----

## Hills see farther than plain: a cell one beyond SIGHT.army away is seen from hills (SIGHT.army + 2) but not from plain.
func test_hills_see_farther() -> void:
	var far := int(CampaignData.SIGHT.army) + 1
	var hill := _bare("hills")
	var h0 := hill.grid.town_cell(hill.map(), 0)
	T.eq(hill.grid.ground_at(h0), "hills", "the viewer stands on hills")
	_army(hill, 0, h0)
	var hfoe := _army(hill, 1, Vector2i(h0.x + far, h0.y))
	T.ok(hill.sees_army(0, hfoe), "hills see %d cells" % far)
	var plain := _bare("plain")
	var p0 := plain.grid.town_cell(plain.map(), 0)
	T.eq(plain.grid.ground_at(p0), "plain", "the plain viewer stands on plain")
	_army(plain, 0, p0)
	var pfoe := _army(plain, 1, Vector2i(p0.x + far, p0.y))
	T.ok(not plain.sees_army(0, pfoe), "plain does not see %d cells" % far)


# ---- remembered towns ----

## A town that changes hands out of sight is still known by its last seen owner.
func test_known_city_is_last_seen() -> void:
	var c := _made(5, "medium", 3)
	var viewer := -1
	for a: Dictionary in c.state.armies:
		if a.faction == 0:
			viewer = a.id
			break
	var city := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == -1:
			city = i
			break
	T.ok(viewer >= 0 and city >= 0, "a viewer and an unclaimed city")
	if viewer < 0 or city < 0:
		return
	# the army stands in the city and sees it
	_at(c, viewer).cell = c.state.cities[city].cell
	c.update_sight(0)
	T.eq(c.known_city(0, city).get("owner", -2), -1, "the city is known as unclaimed")
	# it changes hands while out of sight
	c.state.cities[city].owner = 1
	_at(c, viewer).cell = c.node_cell(c.state.factions[0].home)
	c.update_sight(0)
	T.ok(not c.sees_cell(0, c.state.cities[city].cell), "the city is out of sight now")
	T.eq(c.known_city(0, city).get("owner", -2), -1, "still remembered as unclaimed")
	T.eq(c.state.cities[city].owner, 1, "though it is faction 1's now")


# ---- the panels hide unseen armies ----

## An unseen army marching on the viewer is not shown; a viewer in range brings it into the marks.
func test_attack_marks_hide_unseen_armies() -> void:
	var c := _made(5, "medium", 3)
	var target: Vector2i = c.node_cell(c.state.factions[0].home)
	var foe := _army(c, 1, _far_cell(c, target))
	_at(c, foe).target = target
	T.eq(c.attack_marks(0).size(), 0, "an unseen march is not shown")
	_army(c, 0, Vector2i(_at(c, foe).cell.x + 2, _at(c, foe).cell.y)) # a viewer in range
	var marks := c.attack_marks(0)
	T.eq(marks.size(), 1, "the march is shown once the viewer sees it")
	T.eq(marks[0].army, foe, "it is that army's")


func test_fog_survives_a_save() -> void:
	var c := _made(3, "medium", 3)
	var home := c.node_cell(c.state.factions[0].home)
	var far := _far_cell(c, home)
	c.update_sight(0)
	var seen_before: PackedByteArray = c.state.seen[0].duplicate()
	var known_before: Dictionary = c.state.known_cities[0].duplicate(true)
	var back := Campaign.from_state(CampaignState.from_dict(bytes_to_var(var_to_bytes(c.state.to_dict()))))
	T.eq(back.state.seen[0], seen_before, "seen cells come back as saved")
	T.eq(back.state.known_cities[0], known_before, "remembered towns come back with int keys")
	T.ok(back.has_seen(0, home), "home still seen after loading")
	T.ok(not back.has_seen(0, far), "far land still unseen after loading")


## A town the faction lost out of sight: it knows the town is no longer its own (and who took it), and nothing newer
## of it than its last look: never the taker's garrison or buildings (review 2026-12-11: the stale snapshot kept
## owner == the faction, so the map panel showed the foe town's live garrison and buildings as its own).
func test_a_lost_town_is_known_as_lost() -> void:
	var c := Campaign.create(1)
	var town := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner < 0:
			town = i
			break
	T.ok(town >= 0, "setup: a neutral town")
	if town < 0:
		return
	var ct: Dictionary = c.state.cities[town]
	ct.owner = 0
	c.update_sight(0)
	var mine := Regiments.counts(ct.garrison_regiments)
	ct.owner = 1
	ct.garrison_regiments = c.state.new_regiments({ swarm = 900 })
	if c.sees_cell(0, ct.cell):
		return # the town is in sight anyway: nothing stale to check
	var known := c.known_city(0, town)
	T.eq(known.get("owner", -1), 1, "the faction knows it lost the town")
	T.eq(known.get("garrison", { }), mine, "the taker's garrison is not known")
