extends RefCounted
## Phase 8 Part 3 Task 4: the computer plays the Beasts' horde (CampaignAI._horde_turn). A horde holds no towns: each army
## grows its camp (encamping to build and hire), raids the foe land it knows and burns the towns it beats. The fog holds:
## it reads only what it has seen. Seeded small maps, the Humans the person's (so only the horde acts, and the round change
## still runs: a campaign with no human faction ends at once, `_check_over`).


## A small map with the Humans the person's and the Beasts a computer's: the Beasts hold no town (HOME.beasts.town = false).
func _plan() -> Array[Dictionary]:
	return [
		{ key = "humans", controller = "human", hero = "" },
		{ key = "beasts", controller = "ai", hero = "" },
	]


func _campaign(seed := 1) -> Campaign:
	return Campaign.from_state(Campaign.setup(seed, "small", _plan(), "normal"))


## The factions index whose key is "beasts".
func _beast(c: Campaign) -> int:
	for i in c.state.factions.size():
		if c.state.factions[i].key == "beasts":
			return i
	return -1


## The first army of `faction` ({ } when it has none).
func _army(c: Campaign, faction: int) -> Dictionary:
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			return a
	return { }


## The first city `faction` does not own (a foe of the horde), -1 when there is none.
func _foe_town(c: Campaign, faction: int) -> int:
	for i in c.state.cities.size():
		if c.state.cities[i].owner != faction:
			return i
	return -1


## The first city nobody owns (a ruin-to-be the horde may burn), -1 when there is none.
func _neutral_town(c: Campaign) -> int:
	for i in c.state.cities.size():
		if c.state.cities[i].owner < 0:
			return i
	return -1


## The round change alone (the camp's growth and building), as test_horde does: no faction turn runs.
func _round(c: Campaign) -> void:
	c.state.current = c.state.factions.size()
	c.advance()


# ---- the camp grows, builds and hires on its own (encamp, then recruit within 20 turns) ----


## A cell no town or camp lies within HORDE_NEAR turns of (nothing to march at: the AI must encamp).
func _far_cell(c: Campaign, faction: int) -> Vector2i:
	for y in c.grid.size.y:
		for x in c.grid.size.x:
			var cell := Vector2i(x, y)
			var far := true
			for i in c.state.cities.size():
				var t := CampaignAI._turns(c, faction, cell, c.state.cities[i].cell)
				if t >= 0 and t <= CampaignData.HORDE_NEAR:
					far = false
					break
			if far:
				for i in c.state.camps.size():
					var t2 := CampaignAI._turns(c, faction, cell, c.state.camps[i].cell)
					if t2 >= 0 and t2 <= CampaignData.HORDE_NEAR:
						far = false
						break
			if far:
				return cell
	return c.node_cell(c.state.factions[faction].home)


func test_ai_horde_recruits() -> void:
	var c := _campaign()
	var beast := _beast(c)
	var a := _army(c, beast)
	c.state.factions[beast].gold = 100000 # the camp pays gold (a town recruit); give it a hoard to prove the path
	c.state.factions[beast].meat = 100000 # and meat enough that it stays to grow (it need not flee to foe land)
	a.cell = _far_cell(c, beast) # no target near: the AI must encamp, not march
	a.points = c.army_points(a)
	var before := Campaign.men(Regiments.counts(a.regiments))
	for i in 20:
		CampaignAI.take_turn(c, beast)
		_round(c)
		if int(c.recruited.get(beast, 0)) > 0:
			break
	T.ok(int(c.camp_of(a.id).buildings.get("pens", 0)) >= 1, "it raised the Pens first (the camp's hiring building)")
	T.ok(int(c.recruited.get(beast, 0)) > 0, "and hired its own troops within 20 turns")
	T.ok(Campaign.men(Regiments.counts(a.regiments)) > before, "the army grew")
	T.eq(c.camp_of(a.id).encamped, true, "it stayed encamped while it grew")


# ---- the fog holds: it raids only a town it has seen ----


func test_ai_horde_raids_seen_towns_only() -> void:
	var c := _campaign()
	var beast := _beast(c)
	var a := _army(c, beast)
	var city := _foe_town(c, beast)
	a.cell = c.state.cities[city].cell
	a.points = c.army_points(a)
	var gold: int = c.state.factions[beast].gold
	var meat := c.meat(beast) # the start herds (HOME.beasts.meat)
	c.state.seen[beast] = PackedByteArray() # it has seen nothing yet
	c.state.known_cities[beast] = { }
	T.ok(c.in_foe_land(a.id), "the army stands in foe land")
	T.ok(not CampaignAI._horde_raid(c, beast, a), "an unseen town is no raid target (the fog holds)")
	T.eq(c.state.factions[beast].gold, gold, "so no gold is taken")
	T.eq(c.meat(beast), meat, "and no meat")
	c.update_sight(beast) # what the turn's sight gives it (the town is well within SIGHT.army)
	a.points = c.army_points(a)
	T.ok(CampaignAI._horde_raid(c, beast, a), "having seen it, the horde raids")
	T.eq(c.state.factions[beast].gold, gold + CampaignData.RAID_GOLD, "and takes RAID_GOLD")
	T.eq(c.meat(beast), meat + CampaignData.RAID_MEAT, "with RAID_MEAT")
	T.eq(a.points, 0.0, "a raid ends the army's move")


# ---- it burns the town it beats ----


func test_ai_horde_burns_a_town() -> void:
	var c := _campaign()
	var beast := _beast(c)
	var a := _army(c, beast)
	var city := _neutral_town(c)
	T.ok(city >= 0, "the map has a town nobody holds")
	var ct: Dictionary = c.state.cities[city]
	ct.garrison_regiments = []
	ct.buildings = { keep = 1 } # a keep, no wall and no garrison: an undefended town the horde walks into and burns
	a.cell = _neighbour(c, ct.cell)
	a.points = c.army_points(a)
	c.state.factions[beast].meat = CampaignData.HORDE_MEAT_LOW * 4 # fed: it may march at the town
	for i in 40:
		if ct.ruin:
			break
		var r := c.advance()
		if r.kind == "over":
			break
		if r.kind == "turn":
			c.end_turn()
	if ct.ruin:
		T.eq(ct.owner, -1, "the ruin is nobody's")
		T.eq(ct.buildings, { }, "its buildings are gone")
		T.ok(c.state.factions[beast].gold > 0, "and the horde took the burn's gold")
	T.ok(ct.ruin, "the computer horde burns the town it beats (a ruin)")


## A walkable land cell next to `cell` (the horde starts there and marches in).
func _neighbour(c: Campaign, cell: Vector2i) -> Vector2i:
	for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
		var n := cell + off
		if not c.grid.inside(n):
			continue
		if not c.grid.path(n, cell, { }, PackedByteArray()).is_empty():
			return n
	return cell
