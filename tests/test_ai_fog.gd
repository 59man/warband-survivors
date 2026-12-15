extends RefCounted
## Computer factions on the fog of war (phase D Task 5): an AI faction knows only what it has seen, so it never targets a
## town or an army it has not seen, it explores when it has nothing to do, and its turn stays fast. Campaigns are built
## the way production does (Campaign.generated + Campaign.from_state), with every faction played by the computer.

const NO_CELL := Vector2i(-1, -1)


## A generated campaign, the way the game makes one, with every faction played by the computer.
func _made(seed: int, size: String, count: int) -> Campaign:
	var c := Campaign.from_state(Campaign.generated(seed, size, "humans", count))
	for f: Dictionary in c.state.factions:
		f.controller = "ai"
	return c


## Plays `turns` rounds with every faction played by the computer, calling `check` after each faction's turn (a round is
## closed the way advance does, so income, upkeep and sight run as in the game). A person is never waited for.
func _play(c: Campaign, turns: int, check := Callable()) -> void:
	for t in turns:
		for f in c.state.factions.size():
			if not c.state.factions[f].alive:
				continue
			c.update_sight(f)
			CampaignAI.take_turn(c, f)
			if not c.state.pending_battle.is_empty():
				c.auto_resolve()
			if check.is_valid():
				check.call(c)
		c.state.current = c.state.factions.size()
		if c.advance().kind == "over":
			return


## The cells a faction has seen (its `seen` bytes).
func _seen_cells(c: Campaign, faction: int) -> int:
	var n := 0
	for b: int in c.state.seen[faction]:
		n += 1 if b != 0 else 0
	return n


## Whether `faction` still has army `id` in mind: it sees it now or saw it within AI_MEMORY turns.
func _remembered(c: Campaign, faction: int, id: int) -> bool:
	if faction >= c.state.last_seen.size() or not c.state.last_seen[faction].has(id):
		return false
	return c.state.turn - int(c.state.last_seen[faction][id].turn) <= CampaignData.AI_MEMORY


## The faction's own army (the first one), -1 when it has none.
func _own_army(c: Campaign, faction: int) -> int:
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			return a.id
	return -1


## A walkable cell `faction` has never seen (a place to hide a camp from it).
func _unseen_cell(c: Campaign, faction: int) -> Vector2i:
	var seen: PackedByteArray = c.state.seen[faction]
	for i in seen.size():
		if seen[i] == 0:
			var cell := Vector2i(i % c.grid.size.x, i / c.grid.size.x)
			if c.grid.cost(cell) < INF:
				return cell
	return Vector2i(0, 0)


# ---- a foe town it has not seen is never a target ----

func test_ai_never_targets_unseen_town() -> void:
	var c := _made(7, "small", 2)
	var checked := [0]
	var check := func(cc: Campaign) -> void:
		for a: Dictionary in cc.state.armies:
			if a.target == NO_CELL:
				continue
			var ci := cc.state.city_at_cell(a.target)
			if ci < 0 or cc.state.cities[ci].owner == a.faction:
				continue
			checked[0] += 1
			T.ok(
				not cc.known_city(a.faction, ci).is_empty(),
				"turn %d: army %d of faction %d targets town %d it has seen" % [cc.state.turn, a.id, a.faction, ci],
			)
	_play(c, 12, check)
	# direct: a foe town the faction has never seen is never chosen, while one it has seen is
	var d := _made(7, "small", 2)
	var foe_towns: Array[int] = []
	for i in d.state.cities.size():
		if d.state.cities[i].owner != 0:
			foe_towns.append(i)
	T.ok(foe_towns.size() >= 2, "setup: two towns that are not faction 0's")
	var known: int = foe_towns[0]
	var unseen: int = foe_towns[1]
	d.state.known_cities[0][known] = d.city_seen(d.state.cities[known])
	T.ok(d.known_city(0, known) != { }, "setup: town %d known" % known)
	T.ok(d.known_city(0, unseen).is_empty(), "setup: town %d unseen" % unseen)
	var from: Vector2i = d.state.cities[d.state.city_at(d.state.factions[0].home)].cell
	T.eq(CampaignAI.target_city(d, 0, from), known, "target_city picks the town it knows, not the unseen one")
	var army := _own_army(d, 0)
	T.ok(
		CampaignAI.best_target(d, 0, from, Regiments.counts(d.state.armies[d.army_index(army)].regiments), "") != unseen,
		"best_target never picks a town it has not seen",
	)


# ---- a foe army it has not seen is never attacked ----

func test_ai_never_walks_at_unseen_army() -> void:
	var c := _made(7, "small", 2)
	var check := func(cc: Campaign) -> void:
		for a: Dictionary in cc.state.armies:
			if a.target_army == -1:
				continue
			T.ok(
				cc.sees_army(a.faction, a.target_army) or _remembered(cc, a.faction, a.target_army),
				"turn %d: army %d of faction %d attacks %d it sees or saw" % [cc.state.turn, a.id, a.faction, a.target_army],
			)
	_play(c, 12, check)
	# direct: a free army attacks a foe standing on its city (attack_army) and that foe is one it sees
	var d := _made(7, "small", 2)
	var home: int = d.state.factions[0].home
	var c0: Vector2i = d.state.cities[d.state.city_at(home)].cell
	var own := _own_army(d, 0)
	d.state.armies[d.army_index(own)].cell = d.node_cell(d.state.factions[1].home) # far from home
	var foe: int = d.state.next_army_id
	d.state.add_army({ faction = 1, cell = c0, units = { swarm = 40 } })
	d.update_sight(0)
	CampaignAI.take_turn(d, 0)
	T.eq(d.state.armies[d.army_index(own)].target_army, foe, "the free army attacks the foe on its city")
	T.ok(d.sees_army(0, foe), "and it is a foe the faction sees")


# ---- a camp it has not seen is never a target ----

func test_ai_never_targets_unseen_camp() -> void:
	var c := _made(7, "small", 2)
	var checked := [0]
	var check := func(cc: Campaign) -> void:
		for a: Dictionary in cc.state.armies:
			if a.target == NO_CELL:
				continue
			var camp := cc.camp_at(a.target)
			if camp < 0:
				continue
			checked[0] += 1
			T.ok(
				not cc.known_camp(a.faction, camp).is_empty(),
				"turn %d: army %d of faction %d targets camp %d it has seen" % [cc.state.turn, a.id, a.faction, camp],
			)
	_play(c, 12, check)
	# direct: a camp the faction has never seen is never chosen, while one it has seen is
	var d := _made(7, "small", 2)
	var army: Dictionary = d.state.armies[d.army_index(_own_army(d, 0))]
	var camp := 0
	for i in d.state.camps.size():
		d.state.camps[i].beaten = i != camp # only this camp is left, so the test is about it
	d.state.camps[camp].regiments = d.state.new_regiments({ recruit = 4 }) # weak, but its prize hidden by the fog
	d.state.camps[camp].loot = { gold = 100 }
	d.state.camps[camp].cell = _unseen_cell(d, 0)
	var units := Regiments.counts(army.regiments)
	T.ok(d.known_camp(0, camp).is_empty(), "setup: the camp is out of sight")
	T.eq(CampaignAI.best_camp(d, 0, army.cell, units, army.hero), -1, "an unseen camp is never a target")
	d.state.known_camps[0][camp] = d.camp_seen(d.state.camps[camp])
	T.eq(CampaignAI.best_camp(d, 0, army.cell, units, army.hero), camp, "seen, it is")


# ---- a faction with nothing to do explores ----

func test_blind_faction_explores() -> void:
	var c := _made(3, "small", 2)
	var at1: Array[int] = []
	for f in c.state.factions.size():
		at1.append(_seen_cells(c, f))
	T.ok(at1[0] > 0, "setup: a faction starts having seen its home")
	_play(c, 5)
	for f in c.state.factions.size():
		var now := _seen_cells(c, f)
		T.ok(
			now >= at1[f] * 1.3,
			"faction %d: seen %d cells at turn 1, %d by turn %d" % [f, at1[f], now, c.state.turn],
		)


# ---- a computer faction's turn stays under a second ----

func test_ai_turn_time() -> void:
	var c := _made(5, "large", 4)
	for turn in range(1, 11):
		c.state.turn = turn
		for a: Dictionary in c.state.armies:
			a.points = CampaignData.ARMY_POINTS
		for f in c.state.factions.size():
			if not c.state.factions[f].alive:
				continue
			c.update_sight(f)
			var t0 := Time.get_ticks_msec()
			CampaignAI.take_turn(c, f)
			var ms := Time.get_ticks_msec() - t0
			T.ok(ms < 1000, "faction %d turn %d: take_turn took %d ms" % [f, turn, ms])
			if not c.state.pending_battle.is_empty():
				c.auto_resolve()


# ---- a computer faction finds a town and takes it ----

func test_ai_finds_and_takes_a_town() -> void:
	var c := _made(3, "small", 2)
	var before: Array[int] = []
	for ct: Dictionary in c.state.cities:
		before.append(ct.owner)
	var changed := [false]
	var check := func(cc: Campaign) -> void:
		for i in cc.state.cities.size():
			if cc.state.cities[i].owner != before[i]:
				changed[0] = true
	_play(c, 30, check)
	T.ok(
		changed[0],
		"a town changed hands within 30 turns (owners were %s, are %s)"
		% [str(before), str(c.state.cities.map(func(ct): return ct.owner))],
	)


# ---- a town out of sight is weighed as last seen ----

## A garrison that grows while the town is out of sight does not change the computer's odds against it, and once the
## faction sees the town again the odds follow the town as it stands.
func test_ai_weighs_town_as_last_seen() -> void:
	var c := _made(7, "small", 2)
	var town := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner != 0 and not c.sees_cell(0, c.state.cities[i].cell):
			town = i
			break
	T.ok(town >= 0, "setup: a town faction 0 does not see")
	if town < 0:
		return
	var ct: Dictionary = c.state.cities[town]
	c.state.known_cities[0][town] = c.city_seen(ct)
	var units := Regiments.counts(c.state.armies[c.army_index(_own_army(c, 0))].regiments)
	var before := CampaignAI.sortie_odds(c, 0, units, town)
	ct.garrison_regiments.append_array(c.state.new_regiments({ spearman = 400 }))
	T.eq(CampaignAI.sortie_odds(c, 0, units, town), before, "a garrison grown out of sight is not known")
	c.state.known_cities[0][town] = c.city_seen(ct) # in sight again: update_sight refreshes the snapshot
	T.ok(CampaignAI.sortie_odds(c, 0, units, town) < before, "seen again, the bigger garrison counts")


## A foe army out of sight but remembered is weighed by what it was when last seen: men it gains later are not known.
func test_ai_weighs_army_as_last_seen() -> void:
	var c := _made(7, "small", 2)
	var foe: Dictionary = { }
	for a: Dictionary in c.state.armies:
		if a.faction != 0 and not c.sees_army(0, a.id):
			foe = a
			break
	T.ok(not foe.is_empty(), "setup: a foe army faction 0 does not see")
	if foe.is_empty():
		return
	c.state.last_seen[0][foe.id] = c.army_seen(foe)
	var before: Dictionary = CampaignAI._known_army(c, 0, foe).units.duplicate()
	foe.regiments.append_array(c.state.new_regiments({ spearman = 400 }))
	T.eq(CampaignAI._known_army(c, 0, foe).units, before, "men gained out of sight are not known")
	c.state.turn += CampaignData.AI_MEMORY + 1
	T.eq(CampaignAI._known_army(c, 0, foe), { }, "after AI_MEMORY turns it is forgotten")
