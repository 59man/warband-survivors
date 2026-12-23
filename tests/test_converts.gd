extends RefCounted
## Phase 8 Part 4 Task 1: the Cult's converts. A won battle gives the Cult CONVERT_SHARE of the beaten living men (no
## undead, summons or engines), a taken town CONVERT_TOWN[size]; the pool is placed as full regiments of
## ECONOMY.cult.convert_unit in own land only. Every rule is data (CampaignData.ECONOMY.cult); nothing names the faction.


var gains: Array = [] # what the result panel says the winner of the last _fight has


func _plan(foe: String) -> Array[Dictionary]:
	return [
		{ key = foe, controller = "human", hero = "" },
		{ key = "cult", controller = "ai", hero = "" },
	]


func _camp(foe := "humans") -> Campaign:
	return Campaign.from_state(Campaign.setup(1, "small", _plan(foe), "normal"))


func _idx(c: Campaign, key: String) -> int:
	for i in c.state.factions.size():
		if c.state.factions[i].key == key:
			return i
	return -1


## Runs a field battle between the person's army and the Cult's, the way test_bones does: the person's army attacks the
## Cult's, the battle is queued, and a result with the survivors given is applied. Returns the cult's faction index.
func _fight(c: Campaign, winner: int, foe_lost: Dictionary, cult_lost: Dictionary) -> int:
	var cult := _idx(c, "cult")
	var foe := 1 - cult
	var cell := Vector2i(10, 10)
	var a := c.add_army(foe, 0, { spearman = 100 })
	var b := c.add_army(cult, 0, { zealot = 100 })
	c.state.armies[c.army_index(a)].cell = cell
	c.state.armies[c.army_index(b)].cell = cell + Vector2i(1, 0)
	c.state.armies[c.army_index(a)].points = CampaignData.ARMY_POINTS * 30.0
	c.attack_army(a, b)
	T.eq(c.state.pending_battle.get("kind", ""), "field", "setup: a field battle")
	var st := c.battle_setup(1.0) # side 0 is the person's army (it attacks), side 1 the Cult's
	var r := BattleResult.new()
	r.winner = winner # 0 the person's, 1 the Cult's, -1 a draw
	r.survivors = [
		_minus(Regiments.counts(BattleSetup.regiments_of(st.sides[0])), foe_lost),
		_minus(Regiments.counts(BattleSetup.regiments_of(st.sides[1])), cult_lost),
	]
	gains = c.apply_result(st, r).gains
	return cult


func _minus(counts: Dictionary, lost: Dictionary) -> Dictionary:
	var out := counts.duplicate()
	for k: String in lost:
		out[k] = int(out.get(k, 0)) - int(lost[k])
	return out


func test_won_battle_gives_converts() -> void:
	var c := _camp()
	var cult := _fight(c, 1, { spearman = 60 }, { })
	T.eq(
		c.converts_of(cult),
		floori(60 * CampaignData.CONVERT_SHARE),
		"15 per cent of the 60 beaten men",
	)
	T.eq(c.converts_of(1 - cult), 0, "the beaten side takes none")
	T.ok(gains.any(func(g: String) -> bool: return g.begins_with("%d converts" % c.converts_of(cult))), "and the result says so: %s" % [gains])


func test_lost_or_draw_gives_none() -> void:
	var c := _camp()
	var cult := _fight(c, 0, { }, { zealot = 60 })
	T.eq(c.converts_of(cult), 0, "a battle the Cult loses gives none")
	var d := _camp()
	cult = _fight(d, -1, { spearman = 50 }, { zealot = 50 })
	T.eq(d.converts_of(cult), 0, "a draw gives none")


func test_dead_foes_give_none() -> void:
	var c := _camp("dead")
	var cult := _fight(c, 1, { swarm = 200, shooter = 20 }, { })
	T.eq(c.converts_of(cult), 0, "the Dead crumble: nobody to turn")
	T.eq(Campaign.convert_worth({ swarm = 50 }), 0, "convert_worth: crumblers")
	T.ok(
		Campaign.convert_worth({ spearman = 50, swarm = 50 }) == 50,
		"convert_worth: the living count",
	)
	for k: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[k]
		if u.get("engine", false) or u.get("summoned", false):
			T.eq(Campaign.convert_worth({ k: 10 }), 0, "%s is no convert" % k)


func test_town_gives_converts_by_size() -> void:
	for size: String in CampaignData.CONVERT_TOWN:
		var c := _camp()
		var cult := _idx(c, "cult")
		var ci := -1
		for i in c.state.cities.size():
			if c.state.cities[i].owner == -1:
				ci = i
				break
		c.state.cities[ci].size = size
		c._claim(ci, cult)
		T.eq(c.converts_of(cult), CampaignData.CONVERT_TOWN[size], "a %s gives its people" % size)


func test_humans_get_no_converts() -> void:
	var c := _camp()
	var h := _idx(c, "humans")
	T.eq(c.converts_of(h), 0, "none to start")
	var ci := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == -1:
			ci = i
			break
	c._claim(ci, h)
	T.eq(c.converts_of(h), 0, "a taken town gives the Humans none")
	c.state.factions[h].converts = 100
	var home := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == h:
			home = i
	T.eq(c.place_converts({ city = home }, 100), 0, "and they cannot place any")
	T.eq(c.state.factions[h].converts, 100, "the pool is untouched")


func test_place_in_own_land_only() -> void:
	var c := _camp()
	var cult := _idx(c, "cult")
	c.state.factions[cult].converts = 200
	var home := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == cult:
			home = i
	var size := Regiments.size_of("zealot")
	# in a besieged town: refused
	c.state.cities[home].siege = { armies = [999], men = 10, turns = 1 }
	T.eq(c.place_converts({ city = home }, 200), 0, "a besieged town refuses")
	c.state.cities[home].siege = { }
	# an army beside a foe town: refused
	var foe_city := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner != cult:
			foe_city = i
			break
	var far := c.add_army(cult, 0, { zealot = 40 })
	c.state.armies[c.army_index(far)].cell = c.state.cities[foe_city].cell
	T.ok(c.in_foe_land(far), "setup: the army stands in foe land")
	T.eq(c.place_converts({ army = far }, 200), 0, "foe land refuses")
	T.eq(c.converts_of(cult), 200, "nothing left the pool")
	# an army in open country (no town of any faction in reach): refused
	var open := Vector2i(-1, -1)
	for x in 40:
		for y in 40:
			var cell := Vector2i(x, y)
			if c.own_town_near(cell, cult) < 0 and c.foe_town_near(cell, cult) < 0:
				open = cell
	T.ok(open != Vector2i(-1, -1), "setup: the map has open country")
	c.state.armies[c.army_index(far)].cell = open
	T.eq(c.place_converts({ army = far }, 200), 0, "open country refuses")
	c.state.armies[c.army_index(far)].cell = c.state.cities[home].cell
	T.ok(c.own_town_near(c.state.cities[home].cell, cult) == home, "setup: an own town is in reach")
	T.eq(c.place_converts({ army = far }, size), size, "an army by an own town takes one regiment")
	c.state.factions[cult].converts = 200
	c.state.armies[c.army_index(far)].regiments.pop_back()
	# own town: placed
	var before := Regiments.men(c.state.cities[home].garrison_regiments)
	T.eq(c.place_converts({ city = home }, size), size, "an own town takes one regiment")
	T.eq(Regiments.men(c.state.cities[home].garrison_regiments), before + size, "into its garrison")
	T.eq(c.converts_of(cult), 200 - size, "out of the pool")


func test_place_fills_full_regiments_rest_stays() -> void:
	var c := _camp()
	var cult := _idx(c, "cult")
	var unit: String = CampaignData.economy("cult").convert_unit
	var size := Regiments.size_of(unit)
	var home := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == cult:
			home = i
	c.state.factions[cult].converts = size * 3 + size / 2
	c.state.cities[home].garrison_regiments = []
	T.eq(c.place_converts({ city = home }, 1000), size * 3, "whole regiments only")
	T.eq(c.converts_of(cult), size / 2, "the part regiment stays in the pool")
	for reg: Dictionary in c.state.cities[home].garrison_regiments:
		T.eq([reg.key, reg.men], [unit, size], "each is a full regiment of the convert unit")
	# an army with one place left
	var id := c.add_army(cult, 0, { })
	var a: Dictionary = c.state.armies[c.army_index(id)]
	while a.regiments.size() < CampaignData.ARMY_LIMIT - 1:
		a.regiments.append({ id = c.state.next_regiment, key = unit, men = size })
		c.state.next_regiment += 1
	c.state.cities[home].garrison_regiments = []
	var cell: Vector2i = c.state.cities[home].cell
	a.cell = cell
	c.state.factions[cult].converts = size * 5
	T.eq(
		c.place_converts({ army = id }, size * 5),
		size,
		"an army with one place left takes one regiment",
	)
	T.eq(a.regiments.size(), CampaignData.ARMY_LIMIT, "now full")
	T.eq(c.converts_of(cult), size * 4, "the rest stays in the pool")
	T.eq(c.place_converts({ army = id }, size), 0, "a full army takes none")
