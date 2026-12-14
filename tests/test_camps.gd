extends RefCounted
## Neutral camps on a campaign (phase D Part 2 Task 4): fog (a camp is read only through known_camp, and its prize never
## before it is beaten), ordering an army onto a camp starts a field battle with the camp as side 1, a win takes its loot
## (gold, experience, item, recruits within the army's regiment room), a second army finds a beaten camp gone, a camp never
## joins another battle, and a foreign regiment neither refills nor promotes at home. Campaigns are built the way
## production does (Campaign.generated + Campaign.from_state; add_army).


func _made(seed: int, size: String, count: int) -> Campaign:
	return Campaign.from_state(Campaign.generated(seed, size, "humans", count))


## The men of a camp's guards.
func _guard_men(c: Campaign, camp: int) -> int:
	var n := 0
	for v: int in Regiments.counts(c.state.camps[camp].regiments).values():
		n += v
	return n


## The garrison regiment with id `rid` of city `city`.
func _reg(c: Campaign, city: int, rid: int) -> Dictionary:
	for r: Dictionary in c.state.cities[city].garrison_regiments:
		if r.id == rid:
			return r
	return { }


## A walkable land cell next to `cell` (a spot to stand an army on).
func _beside(c: Campaign, cell: Vector2i) -> Vector2i:
	for o: Vector2i in c.grid.circle(cell, 1.0):
		if o != cell and c.grid.cost(o) < INF:
			return o
	return Campaign.NO_CELL


## Puts army `id` on a cell beside the camp and gives it the points to march in.
func _stand_beside(c: Campaign, id: int, camp: int) -> Vector2i:
	var spot := _beside(c, c.state.camps[camp].cell)
	var a: Dictionary = c.state.armies[c.army_index(id)]
	a.cell = spot
	a.points = 100.0
	return spot


# ---- fog: a camp is known only through known_camp, and its prize only after it is beaten ----

## A hand-made map with one camp far from both towns, so nobody has seen it at the start (fog is the point here).
func _hidden_camp_campaign() -> Campaign:
	var m := {
		nodes = [
			{ pos = Vector2(100, 100), city = "West", ground = "plain" },
			{ pos = Vector2(900, 500), city = "East", ground = "plain" },
		],
		roads = [[0, 1]],
		rivers = [],
		camps = [
			{
				cell = Vector2i(95, 25),
				units = { recruit = 50 },
				loot = { gold = 100, xp = 60, item = "rusted_falchion", recruits = { key = "hunter", men = 40 } },
			},
		],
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
	s.add_army({ faction = 0, cell = grid.town_cell(m, 0), units = { recruit = 10 } })
	return Campaign.from_state(s)


func test_camp_unseen_unknown() -> void:
	var c := _hidden_camp_campaign()
	var camp := 0
	T.ok(not c.sees_cell(0, c.state.camps[camp].cell), "setup: the camp is out of sight")
	T.eq(c.known_camp(0, camp), { }, "a camp never seen is unknown")
	# seen: its guards and the kinds of loot, but never the item's key
	c.state.armies[0].cell = _beside(c, c.state.camps[camp].cell)
	c.update_sight(0)
	var known := c.known_camp(0, camp)
	T.ok(not known.is_empty(), "a camp in sight is known")
	T.eq(known.get("guards", { }), Regiments.counts(c.state.camps[camp].regiments), "its guards, as last seen")
	T.ok("item" in known.loot_kinds, "it is known to guard an item")
	T.ok(not known.has("item"), "but never the item's key")
	T.ok(not str(known).contains("rusted_falchion"), "the item's key never leaks")


# ---- ordering an army onto a camp starts a field battle ----

func test_attack_camp_starts_battle() -> void:
	var c := _made(7, "small", 2)
	var camp := 0
	var cell: Vector2i = c.state.camps[camp].cell
	var id: int = c.state.armies[0].id
	_stand_beside(c, id, camp)
	var r := c.move_army(id, cell)
	var pb := c.state.pending_battle
	T.eq(pb.get("kind", ""), "field", "a camp is fought in the field")
	T.eq(pb.get("defender_faction", -2), -1, "the camp defends as nobody's")
	T.eq(pb.get("camp", -1), camp, "the camp is the defender")
	T.eq(pb.get("attacker", -1), id, "the order's army attacks")
	T.eq(c.state.armies[c.army_index(id)].cell, cell, "the attacker stands on the camp's cell")
	T.eq(r, pb, "move_army returns the battle")
	var st := c.battle_setup(1.0)
	T.eq(st.sides[1].controller, "ai", "the computer plays the camp")
	T.eq(st.sides[1].colour, CampaignData.CAMP_COLOUR, "the camp's neutral grey")
	T.eq(st.sides[1].hero, "", "a camp has no hero")
	T.eq(st.sides[1].smithy, 0, "and no smithy")
	T.ok(not st.sides[1].units.is_empty(), "the camp fields its guards")
	T.eq(st.holder, 1, "the camp holds its spot")


## A camp never joins another battle: a fight between two armies on and beside the camp's cell draws nothing from it.
func test_camp_never_joins_other_battles() -> void:
	var c := _made(7, "small", 2)
	var camp := 0
	var cell: Vector2i = c.state.camps[camp].cell
	var guards_before := _guard_men(c, camp)
	var camp_ids := { }
	for r: Dictionary in c.state.camps[camp].regiments:
		camp_ids[r.id] = true
	var a0: int = c.state.armies[0].id
	var a1 := c.state.next_army_id
	c.state.add_army({ faction = 1, cell = cell, units = { recruit = 40 } })
	c.state.armies[c.army_index(a0)].cell = cell
	c.state.armies[c.army_index(a0)].points = 100.0
	c.attack_army(a0, a1)
	var pb := c.state.pending_battle
	T.eq(pb.get("kind", ""), "field", "the two armies meet in the field")
	T.ok(not pb.has("camp"), "the camp is not in it")
	for side: Array in c.battle_regiments():
		for r: Dictionary in side:
			T.ok(not camp_ids.has(r.id), "a camp regiment does not join another battle")
	T.eq(c.state.camps[camp].get("beaten", false), false, "the camp is untouched")
	T.eq(_guard_men(c, camp), guards_before, "its guards are unchanged")


# ---- a win takes the loot ----

func test_win_takes_loot() -> void:
	var c := _made(7, "small", 2)
	var camp := 0
	c.state.camps[camp].regiments = c.state.new_regiments({ recruit = 4 }) # a token guard: the attacker wins
	c.state.camps[camp].loot = { gold = 300, xp = 120, item = "rusted_falchion", recruits = { key = "swarm", men = 60 } }
	var id: int = c.state.armies[0].id
	_stand_beside(c, id, camp)
	var a: Dictionary = c.state.armies[c.army_index(id)]
	var gold_before: int = c.state.factions[0].gold
	var xp_before: int = int(a.champion.xp)
	c.move_army(id, c.state.camps[camp].cell)
	var res := c.auto_resolve()
	T.eq(res.winner_side, 0, "the attacker wins")
	T.eq(c.state.camps[camp].get("beaten", false), true, "the camp is beaten")
	T.eq(c.state.factions[0].gold - gold_before, 300, "the faction takes the camp's gold")
	T.ok(int(a.champion.xp) - xp_before >= 120, "the hero takes its experience (the loot's 120 and the battle's): %d" % (int(a.champion.xp) - xp_before))
	T.eq(String(a.champion.gear.get("weapon", "")), "rusted_falchion", "the item goes on the empty slot")
	var counts := Regiments.counts(a.regiments)
	T.eq(counts.get("swarm", 0), 60, "the recruits join as a regiment (a foreign troop)")
	T.eq(c.camp_at(c.state.camps[camp].cell), -1, "a beaten camp is gone")
	T.eq(c.known_camp(0, camp), { }, "and nothing more is known of it")


## Phase D2 review fix: a camp's loot goes to the first winning army with a hero, not the first army (a hero-less mover
## used to lose the experience and the item).
func test_loot_goes_to_an_army_with_a_hero() -> void:
	var c := _made(7, "small", 2)
	var camp := 0
	c.state.camps[camp].regiments = c.state.new_regiments({ recruit = 4 })
	c.state.camps[camp].loot = { gold = 0, xp = 120, item = "rusted_falchion", recruits = { key = "swarm", men = 60 } }
	var a0: int = c.state.armies[0].id
	var mover: Dictionary = c.state.armies[c.army_index(a0)]
	mover.champion = { } # the mover has no hero
	mover.hero = ""
	var a1 := c.state.next_army_id
	c.state.add_army({ faction = 0, cell = c.state.camps[camp].cell, units = { spearman = 10 } })
	var helper: Dictionary = c.state.armies[c.army_index(a1)]
	c.state.pending_battle = {
		kind = "field",
		cell = c.state.camps[camp].cell,
		city = -1,
		camp = camp,
		attacker = a0,
		attacker_faction = 0,
		attacker_armies = [a0, a1],
		defender_faction = -1,
		defender_armies = [],
	}
	var xp_before := int(helper.champion.xp)
	c.auto_resolve()
	T.eq(c.state.camps[camp].get("beaten", false), true, "the camp is beaten")
	T.eq(c.state.camps[camp].beaten_by, 0, "the hero's army's faction beat it")
	T.ok(int(helper.champion.xp) - xp_before >= 120, "the hero's army takes the experience")
	T.eq(String(helper.champion.gear.get("weapon", "")), "rusted_falchion", "and the item")
	T.eq(Regiments.counts(helper.regiments).get("swarm", 0), 60, "and the recruits")
	T.eq(Regiments.counts(mover.regiments).get("swarm", 0), 0, "the hero-less mover takes none of the recruits")


## Phase D2 review fix: a camp left with no guards (a draw, both sides routed) is beaten with no loot, so no army marches
## at an empty camp (camp_odds would be INF).
func test_empty_camp_after_a_draw_is_beaten() -> void:
	var c := _made(7, "small", 2)
	var camp := 0
	var cell: Vector2i = c.state.camps[camp].cell
	var id: int = c.state.armies[0].id
	_stand_beside(c, id, camp)
	c.move_army(id, cell)
	T.eq(c.state.pending_battle.get("camp", -1), camp, "setup: the fight is queued")
	var st := c.battle_setup(1.0)
	var r := BattleResult.new()
	r.winner = -1 # a draw: both sides routed off the field
	for _i in 2:
		r.survivors.append({ })
		r.losses.append({ })
	c.apply_result(st, r)
	T.eq(_guard_men(c, camp), 0, "the camp's guards are gone")
	T.eq(c.state.camps[camp].get("beaten", false), true, "an empty camp is beaten")
	T.eq(c.state.camps[camp].beaten_by, -1, "nobody beat it")
	T.eq(c.camp_at(cell), -1, "the camp is gone")
	T.eq(c.state.pending_battle, { }, "the fight is over")


# ---- Review Focus 2: recruits beyond the regiment limit and the lowest item are dropped, nothing duplicated ----

func test_loot_overflow_drops() -> void:
	# an army already at its regiment limit takes none of the camp's recruits
	var c := _made(7, "small", 2)
	var camp := 0
	c.state.camps[camp].regiments = c.state.new_regiments({ recruit = 4 })
	c.state.camps[camp].loot = { gold = 0, xp = 0, item = "", recruits = { key = "spearman", men = 120 } }
	var id: int = c.state.armies[0].id
	var a: Dictionary = c.state.armies[c.army_index(id)]
	a.regiments = c.state.new_regiments({ recruit = CampaignData.ARMY_LIMIT * 60 }) # exactly the limit in regiments
	T.eq(a.regiments.size(), CampaignData.ARMY_LIMIT, "setup: the army is at its regiment limit")
	_stand_beside(c, id, camp)
	c.move_army(id, c.state.camps[camp].cell)
	c.auto_resolve()
	T.eq(a.regiments.size(), CampaignData.ARMY_LIMIT, "no room: the recruits are dropped")
	T.eq(Regiments.counts(a.regiments).get("spearman", 0), 0, "... and nothing of them is added")
	var ids := { }
	for r: Dictionary in a.regiments:
		T.ok(not ids.has(r.id), "no regiment id is duplicated")
		ids[r.id] = true
	# a hero with a full pack past the item: the lowest-value item is dropped
	var d := _made(7, "small", 2)
	var d_camp := 0
	d.state.camps[d_camp].regiments = d.state.new_regiments({ recruit = 4 })
	d.state.camps[d_camp].loot = { gold = 0, xp = 0, item = "warden_glaive", recruits = { } }
	var did: int = d.state.armies[0].id
	var da: Dictionary = d.state.armies[d.army_index(did)]
	da.champion.gear = { weapon = "oathbreaker_axe" }
	da.champion.pack = ["bone_charm", "iron_helm", "oaken_targe", "torn_standard"]
	_stand_beside(d, did, d_camp)
	d.move_army(did, d.state.camps[d_camp].cell)
	d.auto_resolve()
	T.eq(da.champion.pack.size(), CampaignData.HERO_PACK, "a full pack stays at HERO_PACK")
	T.ok("warden_glaive" in da.champion.pack, "the won item takes the lowest item's place")
	T.ok(not ("bone_charm" in da.champion.pack), "the lowest-value item is dropped")
	T.eq(da.champion.gear.weapon, "oathbreaker_axe", "the worn item is kept")


# ---- Review Focus 3: two armies onto one camp on a turn, one fight, the second finds it gone ----

func test_second_army_finds_camp_gone() -> void:
	var c := _made(7, "small", 2)
	var camp := 0
	c.state.camps[camp].regiments = c.state.new_regiments({ recruit = 4 })
	c.state.camps[camp].loot = { gold = 0, xp = 0, item = "", recruits = { } }
	var cell: Vector2i = c.state.camps[camp].cell
	var a0: int = c.state.armies[0].id
	c.state.armies[c.army_index(a0)].cell = cell
	c.state.armies[c.army_index(a0)].regiments = c.state.new_regiments({ spearman = 200 })
	c.state.armies[c.army_index(a0)].points = 100.0
	c.move_army(a0, cell)
	T.eq(c.state.pending_battle.get("camp", -1), camp, "the first army fights the camp")
	# a second faction's army is ordered onto the camp the same turn: the pending fight blocks it (one at a time)
	var a1 := c.state.next_army_id
	c.state.add_army({ faction = 1, cell = _beside(c, cell), units = { recruit = 40 } })
	c.state.armies[c.army_index(a1)].points = 100.0
	c.move_army(a1, cell)
	T.eq(c.state.pending_battle.get("attacker", -1), a0, "still the first army's fight, and only one")
	# resolve, move the winner aside, and the second army finds the camp gone
	c.auto_resolve()
	T.eq(c.state.camps[camp].get("beaten", false), true, "the camp is beaten")
	c.state.armies[c.army_index(a0)].cell = Vector2i(0, 0) # out of the way
	c.state.armies[c.army_index(a1)].points = 100.0
	c.move_army(a1, cell)
	T.eq(c.state.pending_battle, { }, "the second army finds no camp to fight")
	T.eq(c.state.armies[c.army_index(a1)].cell, cell, "it takes the empty spot")
	T.eq(c.camp_at(cell), -1, "the camp is gone")


# ---- mixed armies: a foreign regiment does not refill or promote at home ----

func test_foreign_regiment_not_refilled_at_home() -> void:
	var c := _made(3, "small", 2)
	var city := c.state.city_at(c.state.factions[0].home)
	T.ok(city >= 0, "setup: the home city")
	c.state.cities[city].buildings.barracks = 3 # enough for any promotion
	c.state.cities[city].buildings.range = 1
	c.state.factions[0].gold = 100000
	# a foreign (Dead) regiment and a native one stand in the town
	var foreign := c.state.new_regiments({ brute = 40 }) # a Beasts troop, never a Human one
	var native := c.state.new_regiments({ recruit = 20 })
	c.state.cities[city].garrison_regiments.append_array(foreign)
	c.state.cities[city].garrison_regiments.append_array(native)
	var foreign_id: int = foreign[0].id
	var native_id: int = native[0].id
	var foreign_before: int = foreign[0].men
	var native_before: int = native[0].men
	c.refill(0)
	T.eq(_reg(c, city, foreign_id).men, foreign_before, "a foreign regiment does not refill at home")
	T.ok(
		_reg(c, city, native_id).men > native_before,
		"a native regiment does refill (so the test says something)",
	)
	T.eq(c.promote(city, foreign_id), false, "a foreign regiment is not promoted at home")
	T.eq(c.promote(city, native_id, "spearman"), true, "a native one is")
