extends RefCounted
## A campaign on a generated map (Campaign.generated, phase 6 Task 11): one home and one army a faction, neutral cities
## that grow with the distance from the homes, rivals from the other kinds first, and a neutral garrison that fights.

const DIR := "user://test_generated_saves"


## Land cells from one map node's cell to another, the unit Campaign.generated sizes neutral towns by.
func _cells(c: Campaign, a: int, b: int) -> int:
	return c.grid.path(c.node_cell(a), c.node_cell(b)).size() - 1


## Road steps between two map nodes: the roads' graph hops, the unit CampaignData.MAP_HOME_GAP is measured in.
func _steps(c: Campaign, a: int, b: int) -> int:
	var adj := { }
	for r: Array in c.map().roads:
		if not adj.has(r[0]):
			adj[r[0]] = []
		if not adj.has(r[1]):
			adj[r[1]] = []
		adj[r[0]].append(r[1])
		adj[r[1]].append(r[0])
	var d := { a: 0 }
	var queue: Array[int] = [a]
	var head := 0
	while head < queue.size():
		var n: int = queue[head]
		head += 1
		for o: int in adj.get(n, []):
			if not d.has(o):
				d[o] = d[n] + 1
				queue.append(o)
	return d.get(b, -1)


## Whether a faction's kind starts with a home town (a horde, the Beasts, holds none: CampaignData.HOME[key].town).
func _towned(f: Dictionary) -> bool:
	return CampaignData.HOME[f.key].get("town", true)


func _made(seed: int, size: String, kind: String, count: int) -> Campaign:
	return Campaign.from_state(Campaign.generated(seed, size, kind, count))


## The men per key of a regiment list (phase E: campaign armies and garrisons hold regiments).
func _counts(regs: Array) -> Dictionary:
	return Regiments.counts(regs)


func test_each_faction_has_one_home_and_one_army() -> void:
	var c := _made(7, "medium", "humans", 3)
	T.eq(c.state.factions.size(), 3, "three factions")
	for i in 3:
		var f: Dictionary = c.state.factions[i]
		var own := c.state.cities.filter(
			func(ct: Dictionary) -> bool:
				return ct.owner == i,
		)
		T.eq(f.home, c.map().homes[i], "faction %d starts at the map's home %d" % [i, i])
		if not _towned(f):
			T.eq(own.size(), 0, "faction %d (a horde) holds no city" % i)
		else:
			T.eq(own.size(), 1, "faction %d holds one city" % i)
			T.eq(own[0].node, f.home, "... its home")
			T.eq(own[0].size, "town", "... a town")
			T.eq(own[0].buildings, CampaignData.HOME[f.key].buildings, "... with its kind's buildings")
			T.eq(_counts(own[0].garrison_regiments), CampaignData.HOME[f.key].garrison, "... and garrison")
		var armies := c.state.armies.filter(
			func(a: Dictionary) -> bool:
				return a.faction == i,
		)
		T.eq(armies.size(), 1, "faction %d has one army" % i)
		T.eq(armies[0].cell, c.node_cell(f.home), "... standing at home")
		T.eq(_counts(armies[0].regiments), CampaignData.HOME[f.key].army, "... of its kind's troops")
		T.eq(armies[0].hero, GameData.FACTIONS[f.key].heroes[0], "... with the kind's first hero type")
		T.eq(armies[0].champion.type, armies[0].hero, "... as its champion")
		T.ok(armies[0].champion.name != "", "... with a captain's name")
		T.eq(f.gold, CampaignData.HOME[f.key].gold, "its gold")
		T.eq(f.controller, "human" if i == 0 else "ai", "only the first is a person's")
	T.eq(
		c.state.cities.size(),
		c.map().nodes.filter(
			func(n: Dictionary) -> bool:
				return n.city != "",
		).size() - c.state.factions.filter(
			func(f: Dictionary) -> bool:
				return not _towned(f),
		).size(),
		"a city for every city node but a horde's home",
	)
	T.eq(c.state.map.seed, 7, "the map's seed")
	T.eq(c.state.seed, 7, "the campaign's seed")


func test_every_faction_count_of_every_size() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var range: Array = CampaignData.MAP_SIZES[size].factions
		for n in range(range[0], range[1] + 1):
			for seed in 3:
				var c := _made(seed + 100, size, "humans", n)
				var tag := "%s %d factions seed %d" % [size, n, seed]
				T.eq(c.state.factions.size(), n, tag + ": count")
				var names := { }
				var colours := { }
				for i in n:
					names[c.faction_name(i)] = true
					colours[c.faction_colour(i)] = true
				T.eq(names.size(), n, tag + ": distinct names")
				T.eq(colours.size(), n, tag + ": distinct colours")
				for i in n:
					T.ok(
						c.faction_colour(i) != CampaignData.UNOWNED,
						tag + ": no faction wears the unclaimed colour",
					)
					for j in range(i + 1, n):
						T.ok(
							_steps(c, c.state.factions[i].home, c.state.factions[j].home)
							>= CampaignData.MAP_HOME_GAP[size],
							"%s: homes %d and %d keep the gap" % [tag, i, j],
						)
				var neutral := c.state.cities.filter(
					func(ct: Dictionary) -> bool:
						return ct.owner == -1,
				)
				T.eq(
					neutral.size(),
					c.state.cities.size() - c.state.factions.filter(_towned).size(),
					tag + ": every other city is neutral",
				)


func test_rivals_come_from_the_other_kinds_first() -> void:
	var kinds := GameData.campaign_factions()
	for kind: String in kinds:
		var got := Campaign.faction_kinds(kind, kinds.size() * 2)
		T.eq(got[0].key, kind, "%s: the person's kind first" % kind)
		T.eq(got.size(), kinds.size() * 2, "%s: every kind and a rival of every kind" % kind)
		var base := got.slice(0, kinds.size())
		T.eq(
			base.all(
				func(f: Dictionary) -> bool:
					return not f.has("name"),
			),
			true,
			"%s: every kind once, with its own name" % kind,
		)
		T.eq(
			base.map(
				func(f: Dictionary) -> String:
					return f.key,
			).size(),
			kinds.size(),
			"%s: the kinds" % kind,
		)
		var rivals := got.slice(kinds.size())
		T.eq(
			rivals.all(
				func(f: Dictionary) -> bool:
					return f.has("name") and f.has("colour"),
			),
			true,
			"%s: the rest are rivals" % kind,
		)
		T.eq(rivals[0].key != kind, true, "%s: the first rival is of another kind" % kind)
		T.eq(rivals[rivals.size() - 1].key, kind, "%s: the person's own kind comes last" % kind)
		var count := { }
		for r: Dictionary in rivals:
			count[r.key] = count.get(r.key, 0) + 1
			T.ok(
				r.name in GameData.FACTIONS[r.key].rivals.map(
					func(d: Dictionary) -> String:
						return d.name,
				),
				"%s: a listed rival name" % r.name,
			)
		for k: String in kinds:
			T.ok(
				count.get(k, 0) <= GameData.FACTIONS[k].rivals.size(),
				"%s: no rival used twice" % k,
			)
	for k: String in kinds:
		T.ok(GameData.FACTIONS[k].rivals.size() >= 2, "%s has at least 2 rivals" % k)
	# the largest map fits: every kind twice
	T.eq(
		Campaign.faction_kinds("humans", CampaignData.MAP_SIZES.large.factions[1]).size(),
		CampaignData.MAP_SIZES.large.factions[1],
		"the largest count is met",
	)
	var five := Campaign.faction_kinds("humans", 5)
	T.eq(
		five.map(
			func(f: Dictionary) -> String:
				return f.key,
		),
		["humans", "dead", "beasts", "cult", "dead"],
		"five: every kind once, then the Dead's rival before a second human faction",
	)


func test_neutral_garrisons_grow_with_distance() -> void:
	for size in ["medium", "large"]:
		var best := 0
		for seed in 6:
			var c := _made(seed + 1, size, "dead", CampaignData.MAP_SIZES[size].factions[1])
			var rows := []
			for ct: Dictionary in c.state.cities:
				if ct.owner != -1:
					continue
				var d := 1 << 30 # cells: how Campaign.generated sizes the town
				var hops := 1 << 30 # road steps
				for f: Dictionary in c.state.factions:
					d = mini(d, _cells(c, ct.node, f.home))
					hops = mini(hops, _steps(c, ct.node, f.home))
				var men := Regiments.men(ct.garrison_regiments)
				T.ok(men > 0, "%s: a neutral city is held" % size)
				T.eq(
					_counts(ct.garrison_regiments),
					CampaignData.NEUTRAL_GARRISON[ct.size],
					"the garrison of its size",
				)
				rows.append([d, men, ct.size, hops])
			for a in rows:
				for b in rows:
					if a[0] < b[0]:
						T.ok(
							a[1] <= b[1],
							"%s seed %d: a city %d cells out holds no more than one %d cells out"
							% [size, seed, a[0], b[0]],
						)
						best = maxi(best, b[1] - a[1])
			var near_home := rows.filter(
				func(r: Array) -> bool:
					return r[3] <= 2,
			)
			T.ok(not near_home.is_empty(), "a neutral city within 2 road steps of a home")
		T.ok(best > 0, "%s: some city is held harder than a nearer one" % size)


func test_the_person_may_pick_any_faction() -> void:
	for kind: String in GameData.campaign_factions():
		var c := _made(5, "medium", kind, 3)
		T.eq(c.state.factions[0].key, kind, "%s: first faction" % kind)
		T.eq(c.state.factions[0].controller, "human", "%s: the person's" % kind)
		T.eq(
			c
			.state
			.factions
			.filter(
				func(f: Dictionary) -> bool:
					return f.controller == "human",
			)
			.size(),
			1,
			"one person",
		)
		T.eq(c.advance().kind, "turn", "%s: the first turn is the person's" % kind)
		T.eq(c.state.current, 0, "%s: faction 0 moves first" % kind)


func test_the_same_seed_makes_the_same_campaign() -> void:
	T.eq(
		Campaign.generated(9, "small", "humans", 2).to_dict(),
		Campaign.generated(9, "small", "humans", 2).to_dict(),
		"deterministic",
	)
	T.ok(
		Campaign.generated(9, "small", "humans", 2).to_dict()
		!= Campaign.generated(10, "small", "humans", 2).to_dict(),
		"another seed another campaign",
	)


func test_a_neutral_garrison_fights_and_an_empty_city_is_taken() -> void:
	var c := _made(3, "medium", "humans", 2)
	var home: int = c.state.factions[0].home
	var ci := -1
	for i in c.state.cities.size():
		if (
			c.state.cities[i].owner == -1
			and (ci < 0
			or _steps(c, home, c.state.cities[i].node) < _steps(c, home, c.state.cities[ci].node))
		):
			ci = i
	var node: int = c.state.cities[ci].node
	var army: int = c.state.armies[0].id
	var cells := c.grid.path(c.node_cell(home), c.node_cell(node))
	c.state.armies[0].cell = cells[cells.size() - 2] # the cell before it
	c.state.armies[0].points = 9.0
	var garrison: Dictionary = _counts(c.state.cities[ci].garrison_regiments)
	c.move_to_node(army, node)
	T.eq(c.state.cities[ci].owner, -1, "a garrisoned neutral city is not taken by walking in")
	var pb := c.state.pending_battle
	T.eq(pb.get("defender_faction", -2), -1, "the garrison defends as nobody's")
	T.eq(pb.kind, "siege", "fought at the city")
	var st := c.battle_setup(0.25)
	T.eq(st.sides[1].faction, CampaignData.NEUTRAL_KEY, "the neutral side's key")
	T.eq(st.sides[1].controller, "ai", "the computer plays the garrison")
	T.eq(st.sides[0].controller, "human", "the person attacks")
	T.ok(c.odds() > 0.0, "odds against the garrison")
	var res := c.auto_resolve()
	T.eq(
		res.winner_faction,
		0 if res.winner_side == 0 else -1,
		"a neutral win is winner_faction -1",
	)
	if res.winner_side == 0:
		T.eq(c.state.cities[ci].owner, 0, "won: the city is the attacker's")
		T.ok(c.state.cities[ci].garrison_regiments.is_empty(), "... and its garrison is gone")
	else:
		T.eq(c.state.cities[ci].owner, -1, "lost: still neutral")
	T.eq(c.state.pending_battle, { }, "the battle is done")
	# an empty one is taken on entering, as on the fixed map
	c.state.cities[ci].owner = -1
	c.state.cities[ci].garrison_regiments = c.state.new_regiments({ })
	cells = c.grid.path(c.node_cell(home), c.node_cell(node))
	c.state.armies[0].cell = cells[cells.size() - 2]
	c.state.armies[0].points = 9.0
	if not c.state.armies.is_empty():
		c.move_to_node(army, node)
		T.eq(c.state.cities[ci].owner, 0, "an empty neutral city is taken on entering")


func test_ten_turns_with_every_faction_computer_played() -> void:
	for spec in [["small", 2], ["medium", 3], ["large", 6]]:
		var c := _made(21, spec[0], "humans", spec[1])
		for f: Dictionary in c.state.factions:
			f.controller = "ai"
		var guard := 0
		while c.state.turn <= 10 and guard < 400:
			var r := c.advance()
			guard += 1
			if r.kind == "over":
				break
		T.ok(c.state.turn > 10 or guard < 400, "%s: 10 turns played" % spec[0])
		T.ok(c.state.turn >= 10, "%s: the campaign ran on (turn %d)" % [spec[0], c.state.turn])
		for ct: Dictionary in c.state.cities:
			T.ok(
				ct.owner >= -1 and ct.owner < c.state.factions.size(),
				"%s: every owner is a faction or nobody" % spec[0],
			)
		DirAccess.make_dir_recursive_absolute(DIR)
		T.eq(SaveGame.save(c.state, "slot1", DIR), OK, "%s: saved" % spec[0])
		var got := SaveGame.load_slot("slot1", DIR)
		T.eq(got.error, "", "%s: loads" % spec[0])
		T.eq(got.state.to_dict(), c.state.to_dict(), "%s: the same state back" % spec[0])
		T.eq(
			c.faction_name(c.state.factions.size() - 1),
			Campaign.from_state(got.state).faction_name(c.state.factions.size() - 1),
			"%s: rival names survive" % spec[0],
		)


## Phase 7 Task 13: a faction with `campaign = false` is never on a generated map (none has it since phase 8 Part 4).
func test_no_generated_campaign_has_a_faction_kept_out_of_the_campaign() -> void:
	var out: Array[String] = []
	for k: String in GameData.FACTIONS:
		if not GameData.FACTIONS[k].get("campaign", true):
			out.append(k)
	var allowed := GameData.campaign_factions()
	for k: String in GameData.FACTIONS:
		T.eq(k in allowed, k not in out, "%s: a campaign faction exactly when it is not kept out" % k)
	for kind: String in GameData.campaign_factions():
		for size: String in CampaignData.MAP_SIZES:
			var most: int = CampaignData.MAP_SIZES[size].factions[1]
			var c := _made(3, size, kind, most)
			for f: Dictionary in c.state.factions:
				T.ok(not (f.key in out), "%s %s: %s is a campaign faction" % [kind, size, f.key])
