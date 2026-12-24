extends RefCounted
## The campaign's pending battle into a BattleSetup and a BattleResult back; calculated battles.


## Sends an army to a map node's cell with a whole turn's points and more (the tests are about what happens on arrival).
func _send(c: Campaign, id: int, node: int) -> Dictionary:
	c.state.armies[c.army_index(id)].points = CampaignData.ARMY_POINTS * 30.0
	return c.move_to_node(id, node)


## The humans' army (id 0, at Harrowgate) attacks a dead army on the next road stop.
func with_field_battle(dead := { swarm = 100 }) -> Campaign:
	var c := Campaign.create(1)
	c.add_army(1, 4, dead)
	_send(c, 0, 4)
	return c


## A dead army next to Harrowgate (garrison plus the humans' army inside) attacks it.
func with_siege(dead := { swarm = 300, shooter = 40, charger = 20 }) -> Campaign:
	var c := Campaign.create(1)
	var id := c.add_army(1, 4, dead)
	_send(c, id, 0)
	T.storm(c, 0)
	return c


## A result in which every unit of the setup is alive.
func all_alive(st: BattleSetup, winner := 0) -> BattleResult:
	var r := BattleResult.new()
	r.winner = winner
	for d in st.sides:
		var s: Dictionary = d.units.duplicate()
		if d.hero != "":
			s[d.hero] = 1
		r.survivors.append(s)
		r.losses.append({ })
	return r


func total(units: Dictionary) -> int:
	var n := 0
	for v: int in units.values():
		n += v
	return n


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## The men per key of a regiment list (phase E: campaign armies and garrisons hold regiments; BattleSetup sides still
## hold counts).
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


func test_field_setup_has_both_armies() -> void:
	var c := with_field_battle()
	T.eq(c.state.pending_battle.kind, "field", "pending field battle")
	var st := c.battle_setup(1.0)
	T.eq(st.kind, "field", "kind")
	T.eq(st.sides[0].units, _counts(c.state.armies[0].regiments), "attacker as is")
	T.eq(st.sides[0].hero, "hero", "Captain")
	T.eq(st.sides[1].faction, "dead", "faction key")
	T.eq(st.sides[1].units, { swarm = 100 }, "defender army")
	T.eq(st.sides[0].controller, "human", "controller from the faction")
	T.ok(st.terrain.size() > 0, "terrain")
	T.near(st.sides[0].at.x, 0.3 * st.arena.size.x, 0.01, "attacker at 0.3")
	T.near(st.sides[1].at.x, 0.7 * st.arena.size.x, 0.01, "defender at 0.7")


## A campaign field battle's arena is FIELD_ARENA_SCALE (twice) as long and wide as a siege's open arena for the same units.
func test_field_arena_is_twice_a_sieges() -> void:
	var st := with_field_battle({ swarm = 600 }).battle_setup(1.0) # more than ARENA_BASE_UNITS: it grows
	T.ok(st.total_units() > GameData.ARENA_BASE_UNITS, "a battle big enough to grow the arena")
	var open := BattleSetup.arena_for(st.total_units())
	T.eq(st.arena.size, open.size * GameData.FIELD_ARENA_SCALE, "field arena = scale x the siege's")
	T.eq(GameData.FIELD_ARENA_SCALE, 2.0, "twice")
	T.eq(BattleSetup.arena_for(st.total_units(), true).size, st.arena.size, "as arena_for says")


func test_siege_pools_garrison_and_army() -> void:
	var c := with_siege()
	T.eq(c.state.pending_battle.kind, "siege", "pending siege")
	var st := c.battle_setup(1.0)
	T.eq(st.kind, "siege", "kind")
	T.eq(st.defender, 1, "defender side")
	T.eq(st.sides[1].faction, "humans", "defender faction")
	T.eq(st.sides[1].units.recruit, 120, "garrison 60 + army 60")
	T.eq(st.sides[1].units.hunter, 80, "garrison 40 + army 40")
	T.eq(st.sides[1].units.spearman, 60, "army only")
	T.eq(st.sides[1].hero, "hero", "the defending army's hero")
	T.eq(st.gates[0].hp, CampaignData.BUILDINGS.wall.gate_hp[1], "wall level 1 gate")


func test_open_city_without_wall() -> void:
	var c := with_siege()
	c.state.cities[0].buildings.wall = 0
	var st := c.battle_setup(1.0)
	T.eq(st.gates.size(), 0, "no gate")
	T.ok(st.blocks.size() > 0, "buildings block")
	T.ok(
		st.blocks.all(
			func(b):
				return b.piece != "wall" and b.piece != "gate",
		),
		"only buildings and keep",
	)


func test_size_scales_and_maps_back() -> void:
	var c := with_field_battle({ swarm = 45 })
	var before: Dictionary = _counts(c.state.armies[0].regiments)
	var st := c.battle_setup(0.5)
	T.eq(st.sides[0].units.spearman, 30, "60 halved")
	T.eq(st.sides[1].units.swarm, 22, "45 halved, rounded down")
	c.apply_result(st, all_alive(st))
	T.eq(_counts(c.state.armies[0].regiments), before, "attacker unchanged")
	T.eq(_counts(c.state.armies[1].regiments), { swarm = 45 }, "odd count unchanged")
	T.eq(c.state.pending_battle, { }, "cleared")


func test_survivors_never_exceed_what_went_in() -> void:
	var c := with_field_battle()
	var st := c.battle_setup(0.5)
	var r := all_alive(st)
	r.survivors[0].spearman = 500
	r.survivors[0].squire = 999
	c.apply_result(st, r)
	T.eq(_counts(c.state.armies[0].regiments).spearman, 60, "clamped")
	T.eq(_counts(c.state.armies[0].regiments).squire, 30, "clamped")


func test_cap_keeps_the_size_and_holds_regiments_back() -> void: # phase E Task 6: was "cap lowers the size"
	var c := Campaign.create(1)
	c.state.armies[0].regiments = c.state.new_regiments({ spearman = 5000 })
	c.add_army(1, 4, { swarm = 5000 })
	_send(c, 0, 4)
	var st := c.battle_setup(3.0)
	T.ok(st.field_units() <= GameData.MAX_BATTLE_UNITS, "field under the ceiling: %d" % st.field_units())
	T.eq(st.size, 3.0, "size kept: the rest of the men wait")
	T.ok(st.total_units() > GameData.MAX_BATTLE_UNITS, "all the men are in the setup")
	c.apply_result(st, all_alive(st))
	T.eq(_counts(c.state.armies[0].regiments), { spearman = 5000 }, "exact")
	T.eq(_counts(c.state.armies[1].regiments), { swarm = 5000 }, "exact")


func test_loser_army_removed() -> void:
	var c := with_field_battle()
	var st := c.battle_setup(1.0)
	var r := all_alive(st)
	r.losses[1] = r.survivors[1]
	r.survivors[1] = { }
	var out := c.apply_result(st, r)
	T.eq(c.state.armies.size(), 2, "the beaten army's hero escapes home with no troops")
	T.eq(c.state.armies[c.army_index(0)].id, 0, "the humans' army stays")
	T.ok(
		c.state.armies.filter(func(a: Dictionary) -> bool: return a.faction == 1)[0].regiments.is_empty(),
		"the beaten army has no troops",
	)
	T.eq(out.winner_faction, 0, "summary winner")
	T.eq(out.lost[1], { swarm = 100 }, "summary losses")
	T.eq(out.city_taken, false, "field")


func test_assault_win_takes_the_city() -> void:
	var c := with_siege()
	var id: int = c.state.pending_battle.attacker
	var gold: int = c.state.factions[1].gold
	var st := c.battle_setup(1.0)
	var r := all_alive(st)
	r.losses[1] = r.survivors[1]
	r.survivors[1] = { }
	var out := c.apply_result(st, r)
	T.eq(c.state.cities[0].owner, 1, "owner changed")
	T.eq(_counts(c.state.cities[0].garrison_regiments), { }, "garrison emptied")
	T.eq(c.state.armies[c.army_index(id)].cell, c.node_cell(0), "attacker on the city's cell")
	for a: Dictionary in c.state.armies: # the defenders' main hero survives his last town, wounded, off its cell
		if a.faction != 1:
			T.ok(bool(a.champion.get("main", false)), "only a main hero of the defenders is left")
			T.ok(a.cell != c.node_cell(0), "not on the taken town's cell")
			T.eq(int(a.champion.wounded), CampaignData.HERO_WOUND_TURNS, "wounded")
	T.ok(out.city_taken, "summary")
	# loser lost 120 recruits (20), 80 hunters (25), 60 spearmen (20 + 30), 40 archers (25 + 35), 30 squires (30)
	var value := 120 * 20 + 80 * 25 + 60 * 50 + 40 * 60 + 30 * 30
	T.eq(c.state.factions[1].gold, gold + floori(value * CampaignData.LOOT_SHARE), "gold + loot")


func test_an_assault_win_with_no_survivors_does_not_take_the_city() -> void:
	var c := with_siege()
	var st := c.battle_setup(1.0)
	var r := all_alive(st)
	r.losses[0] = r.survivors[0]
	r.survivors[0] = { }
	r.losses[1] = r.survivors[1]
	r.survivors[1] = { }
	var out := c.apply_result(st, r)
	T.ok(not out.city_taken, "nobody left to hold it")
	T.eq(c.state.cities[0].owner, 0, "still the owner's")
	T.eq(_counts(c.state.cities[0].garrison_regiments), { }, "both sides' losses stand")


## Phase D Part 2 Task 2: a hero is never killed in battle — his unit falling leaves the champion on the army — and a
## wiped-out army's hero escapes to the nearest own town at once (the old HERO_OUT_TURNS field is gone).
func test_a_fallen_hero_keeps_his_army() -> void:
	var c := with_field_battle()
	var st := c.battle_setup(1.0)
	var r := all_alive(st)
	r.survivors[0].erase("hero")
	r.losses[0] = { hero = 1 }
	r.losses[1] = r.survivors[1]
	r.survivors[1] = { }
	c.apply_result(st, r)
	var a: Dictionary = c.state.armies[c.army_index(0)]
	T.eq(a.hero, "hero", "the Captain's unit fell, but his army keeps him")
	T.ok(not a.champion.is_empty(), "his champion record stays")
	T.eq(c.state.armies.size(), 2, "the wiped-out foe's hero is an army of his own")


func test_the_hero_of_a_lost_army_comes_home() -> void:
	var c := with_field_battle({ swarm = 2000 })
	var st := c.battle_setup(1.0)
	var r := all_alive(st, 1)
	r.losses[0] = r.survivors[0]
	r.survivors[0] = { }
	c.apply_result(st, r)
	var home: Dictionary = c.state.armies[c.army_index(0)]
	T.ok(c.army_index(0) >= 0, "the army is not gone")
	T.eq(home.cell, c.node_cell(c.state.factions[0].home), "his hero is home at once")
	T.ok(home.regiments.is_empty(), "with no troops")
	T.eq(home.hero, "hero", "and keeps the Captain")


func test_auto_resolve_stronger_wins_mostly() -> void:
	var wins := 0
	for s in range(1, 101):
		var st := BattleSetup.new()
		st.sides = [
			{ faction = "humans", hero = "", units = { spearman = 200 } },
			{ faction = "dead", hero = "", units = { swarm = 100 } },
		]
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		if AutoResolve.resolve(st, rng).winner == 0:
			wins += 1
	T.ok(wins >= 95, "side 0 wins %d of 100" % wins)


func test_auto_resolve_is_deterministic() -> void:
	var a := with_siege({ swarm = 900 })
	var b := with_siege({ swarm = 900 })
	T.eq(a.auto_resolve(), b.auto_resolve(), "same summary")
	T.eq(a.state.to_dict(), b.state.to_dict(), "same state")


func test_auto_resolve_losses_bounded() -> void:
	var st := BattleSetup.new()
	st.sides = [
		{ faction = "humans", hero = "hero", units = { spearman = 50, archer = 31 } },
		{ faction = "dead", hero = "", units = { swarm = 80 } },
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var r := AutoResolve.resolve(st, rng)
	T.eq(r.winner, 0, "stronger wins")
	T.ok(r.survivors[0].spearman >= 25 and r.survivors[0].archer >= 16, "keeps at least half")
	T.eq(r.survivors[0].spearman + r.losses[0].get("spearman", 0), 50, "nothing made up")
	T.eq(
		r.survivors[1].get("swarm", 0),
		floori(80 * CampaignData.AUTO_ROUT_KEEP),
		"the loser of a field battle keeps its rout share",
	)
	T.eq(r.losses[1].get("swarm", 0), 80 - floori(80 * CampaignData.AUTO_ROUT_KEEP), "and loses the rest")


func test_odds_from_the_persons_side() -> void:
	var c := with_field_battle({ swarm = 10 })
	T.ok(c.odds() >= CampaignData.AUTO_RESOLVE_ODDS, "humans much stronger: %f" % c.odds())
	var d := with_siege({ swarm = 10 })
	T.ok(d.odds() >= CampaignData.AUTO_RESOLVE_ODDS, "the humans defend: their side counts")


func test_real_battle_round_trip() -> void:
	var c := with_siege()
	var before := total(_counts(c.state.armies[1].regiments)) + total(_counts(c.state.armies[0].regiments)) + total(
		_counts(c.state.cities[0].garrison_regiments)
	)
	var st := c.battle_setup(0.25)
	for d in st.sides:
		d.controller = "ai"
	var sim := BattleSim.new(st)
	while not sim.over() and sim.time < 600.0:
		sim.step()
	c.apply_result(st, sim.result())
	var after := total(_counts(c.state.cities[0].garrison_regiments))
	for a in c.state.armies:
		after += total(_counts(a.regiments))
		T.ok(
			_counts(a.regiments).values().all(
				func(v):
					return v > 0,
			),
			"no zero or negative counts",
		)
	T.ok(after <= before, "troops %d <= %d" % [after, before])
	T.eq(c.state.pending_battle, { }, "cleared")


func test_ai_vs_ai_is_resolved_at_once() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].controller = "ai"
	c.add_army(1, 4, { swarm = 100 })
	T.eq(_send(c, 0, 4), { }, "no battle returned")
	T.eq(c.state.pending_battle, { }, "nothing pending")
	T.ok(c.state.armies.size() >= 1, "the winner stays")
	var cells := { }
	for a: Dictionary in c.state.armies: # the loser keeps a few troops and retreated: no two hostile armies on one cell
		T.ok(not cells.has(a.cell), "one army at cell %s" % a.cell)
		cells[a.cell] = true

# ---- ground from the map node (phase B task 8) ----


## The Humans' army (id 0) attacks a dead army that stands on `node`, from a cell next to it on the way home.
func _field_on(node: int) -> Campaign:
	var c := Campaign.create(1)
	c.add_army(1, node, { swarm = 100 })
	var cells := c.grid.path(c.node_cell(0), c.node_cell(node))
	c.state.armies[0].cell = cells[cells.size() - 2] # one cell from the target on the way home
	_send(c, 0, node)
	return c


func _cover_of(st: BattleSetup) -> float:
	var area := 0.0
	for f in st.terrain:
		area += TerrainShape.area(f, st.arena)
	return area / (st.arena.size.x * st.arena.size.y)


func _node_with(ground: String) -> int:
	for n in CampaignData.MAP.nodes.size():
		if CampaignData.MAP.nodes[n].ground == ground and CampaignData.MAP.nodes[n].city == "":
			return n
	return -1


func test_a_field_battle_takes_the_ground_of_its_node() -> void:
	var plain := _node_with("plain")
	var forest := _node_with("forest")
	T.ok(plain >= 0 and forest >= 0, "the map has a plain and a forest road stop")
	var p := _field_on(plain)
	T.eq(p.state.pending_battle.kind, "field", "a field battle on the plain stop")
	T.ok(_cover_of(p.battle_setup(1.0)) < 0.21, "a plain field leaves open ground")
	var f := _field_on(forest)
	T.ok(_cover_of(f.battle_setup(1.0)) > 0.18, "a forest field is crowded")


func test_two_battles_on_one_node_differ() -> void:
	var node := _node_with("forest")
	var a := _field_on(node).battle_setup(1.0)
	var c := _field_on(node)
	c.next_seed() # the campaign's generator has moved on
	var b := c.battle_setup(1.0)
	T.ok(a.terrain != b.terrain, "another seed, another field")
	T.ok(a.terrain.size() > 0, "terrain at all")

# ---- river grounds (phase 3 task 10) ----


## Phase D Task 2: a field battle's ground is the cell's own `MAP_TERRAIN` battle key, so a former river node's cell
## (made plain under its road) gives open ground with no river. Task 3's `battle_ground` (a circle round the cell,
## `river = true` when a RIVER cell lies in it) brings the river terrain back; until then this is the rule.
func test_river_ground_field_battle_gets_no_river() -> void:
	T.eq(CampaignData.GROUND.river.get("river", false), true, "GROUND.river is marked")
	for n in [6, 11]:
		T.eq(CampaignData.MAP.nodes[n].ground, "river", "node %d is a river ground" % n)
		var st := _field_at(n).battle_setup(1.0)
		T.eq(st.rivers.size(), 0, "node %d: the cell's ground is plain, so no river" % n)
		T.eq(st.crossings.size(), 0, "node %d: no crossings" % n)
		T.ok(st.holder == 1, "the defender holds")
	var forest := _field_at(4).battle_setup(1.0)
	T.ok(forest.rivers.is_empty() and forest.crossings.is_empty(), "a forest node has no river")


func test_river_ground_same_seed_same_setup() -> void:
	var a := _field_at(6).battle_setup(1.0)
	var b := _field_at(6).battle_setup(1.0)
	T.eq(a.terrain, b.terrain, "same terrain")
	T.eq(a.rivers, b.rivers, "same river")
	T.eq(a.crossings, b.crossings, "same crossings")


func test_river_ground_never_in_a_siege_or_sally() -> void: # the battle is moved onto river node 6, so only the guard keeps the river out
	T.ok(CampaignData.GROUND[CampaignData.MAP.nodes[6].ground].get("river", false), "node 6 is a river ground")
	var siege := with_siege()
	siege.state.pending_battle.node = 6
	T.eq(siege.state.pending_battle.kind, "siege", "a siege")
	T.ok(siege.battle_setup(1.0).rivers.is_empty(), "a siege has no river")
	var c := with_siege() # a real sally: the city's owner sallies out of the besieged city (kind "field", sally = true)
	var city: int = c.state.pending_battle.city
	c.state.pending_battle = { }
	c.state.current = c.state.cities[city].owner
	var pb := c.sally(city)
	T.ok(not pb.is_empty(), "the sally is pending")
	T.eq(pb.kind, "field", "a sally is a field battle")
	T.ok(pb.get("sally", false), "flagged as a sally")
	pb.node = 6
	T.ok(c.battle_setup(1.0).rivers.is_empty(), "a sally has no river")


func test_river_ground_save_unchanged() -> void:
	T.ok(CampaignData.SAVE_VERSION >= 9, "save version")
	var c := Campaign.create(1)
	var d := c.state.to_dict()
	T.eq(CampaignState.from_dict(d).to_dict(), d, "round trip")
	d.erase("map") # the map's node grounds are named "river"; the battle itself is not saved
	T.ok(not JSON.stringify(d).contains("river"), "the save names no river")


func _field_at(node: int) -> Campaign:
	var c := Campaign.create(1)
	c.add_army(1, node, { swarm = 100 })
	var cells := c.grid.path(c.node_cell(0), c.node_cell(node))
	c.state.armies[0].cell = cells[cells.size() - 2]
	_send(c, 0, node)
	return c


## Task 11 (ruling 10): a beaten army that still has troops retreats to its faction's rally city after a field battle.
func _beaten(winner: int, left := 30) -> Array:
	var c := with_field_battle()
	var st := c.battle_setup(1.0)
	var r := all_alive(st, winner)
	var loser := 1 - winner
	r.losses[loser] = { } # the loser keeps `left` of its first troop type
	var key: String = st.sides[loser].units.keys()[0]
	r.survivors[loser] = { key: left }
	return [c, st, r]


func test_a_beaten_army_retreats_to_its_rally_city() -> void:
	var x := _beaten(0)
	var c: Campaign = x[0]
	c.apply_result(x[1], x[2])
	var dead: Dictionary = c.state.armies[c.army_index(1)]
	T.eq(dead.cell, c.node_cell(c._rally_node(1)), "the Dead army is at its rally city")
	T.ok(dead.cell != c.node_cell(4), "it left the field")
	T.eq(dead.points, 0.0, "no moves left this round")
	T.eq(_counts(dead.regiments), { swarm = 30 }, "its survivors came along")
	var humans: Dictionary = c.state.armies[c.army_index(0)]
	T.eq(_cheb(humans.cell, c.node_cell(4)), 1, "the winner stays next to the foe it met")
	T.ok(humans.cell != c.node_cell(4), "and not on its cell")
	c._new_round()
	T.eq(
		c.state.armies[c.army_index(1)].points,
		CampaignData.ARMY_POINTS,
		"moves are back next round",
	)


func test_a_drawn_field_battle_sends_both_surviving_armies_home() -> void:
	var c := with_field_battle()
	var st := c.battle_setup(1.0)
	var r := all_alive(st, -1) # both sides fully routed: no winner, survivors on both
	c.apply_result(st, r)
	for f in 2:
		var a: Dictionary = c.state.armies[c.army_index(f)]
		T.eq(a.cell, c.node_cell(c._rally_node(f)), "faction %d is at its rally city" % f)
		T.eq(a.points, 0.0, "faction %d has no moves left" % f)
	T.ok(c.state.pending_battle.is_empty(), "the battle is closed")


func test_the_rule_is_the_same_for_every_faction() -> void:
	var x := _beaten(1) # the Dead win, the Humans' attacker retreats
	var c: Campaign = x[0]
	c.apply_result(x[1], x[2])
	var humans: Dictionary = c.state.armies[c.army_index(0)]
	T.eq(humans.cell, c.node_cell(c._rally_node(0)), "the Humans' army is at its rally city")
	T.eq(humans.points, 0.0, "no moves left")
	T.eq(c.state.armies[c.army_index(1)].cell, c.node_cell(4), "the winner stays where it stood")


func test_a_loser_on_its_own_city_stays() -> void:
	var x := _beaten(0)
	var c: Campaign = x[0]
	var home := c._rally_node(1)
	c.state.armies[c.army_index(1)].cell = c.node_cell(home)
	c.state.armies[c.army_index(1)].points = 2.0
	c.apply_result(x[1], x[2])
	var dead: Dictionary = c.state.armies[c.army_index(1)]
	T.eq(dead.cell, c.node_cell(home), "already home: it stays")
	T.eq(dead.points, 2.0, "nothing changes")


## Phase D Part 2 Task 2: an army with no troops left keeps its hero (he escapes to the nearest own town).
func test_a_loser_with_no_troops_keeps_its_hero_home() -> void:
	var x := _beaten(0, 0)
	var c: Campaign = x[0]
	x[2].survivors[1] = { }
	c.apply_result(x[1], x[2])
	var escaped: Dictionary = c.state.armies[c.army_index(1)]
	T.ok(
		escaped.cell == c.state.cities[2].cell or escaped.cell == c.state.cities[3].cell,
		"the beaten hero escapes to one of the Dead's towns, not removed",
	)
	T.ok(escaped.regiments.is_empty(), "with no troops")
	T.ok(not escaped.champion.is_empty(), "and his champion record")


func test_a_siege_result_moves_nobody() -> void:
	var c := with_siege()
	var st := c.battle_setup(1.0)
	var r := all_alive(st, 1) # the defenders hold; the besiegers keep troops
	r.survivors[0] = { swarm = 30 }
	r.losses[0] = { swarm = 270 }
	var cell: Vector2i = c.state.armies[c.army_index(c.state.pending_battle.attacker)].cell
	c.apply_result(st, r)
	var besieger: Dictionary = c.state.armies[c.army_index(1)]
	T.eq(besieger.cell, cell, "the beaten besieger stays at the city")


func test_a_calculated_field_battle_retreats_too() -> void:
	var c := with_field_battle({ swarm = 40 })
	c.state.armies[0].regiments = c.state.new_regiments({ spearman = 400 })
	c.auto_resolve()
	var dead: Dictionary = c.state.armies[c.army_index(1)] if c.army_index(1) >= 0 else { }
	T.ok(not dead.is_empty(), "the loser keeps AUTO_ROUT_KEEP of its troops: an army remains")
	T.eq(dead.cell, c.node_cell(c._rally_node(1)), "it is at its rally city")
	T.eq(dead.points, 0.0, "no moves left")
