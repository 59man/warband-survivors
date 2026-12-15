extends RefCounted
## Phase 8 Part 4 Task 2 (Review Focus 5): the computer Cult places its converts every turn it can and never lets the
## pool grow past one regiment (the men that do not fill one). Seeded small map, the Humans the person's.


func _campaign(seed := 1) -> Campaign:
	var plan: Array[Dictionary] = [
		{ key = "humans", controller = "human", hero = "" },
		{ key = "cult", controller = "ai", hero = "" },
	]
	return Campaign.from_state(Campaign.setup(seed, "small", plan, "normal"))


func _cult(c: Campaign) -> int:
	for i in c.state.factions.size():
		if c.state.factions[i].key == "cult":
			return i
	return -1


## Every man of `faction` in a garrison or an army.
func _men(c: Campaign, faction: int) -> int:
	var n := 0
	for ct: Dictionary in c.state.cities:
		if ct.owner == faction:
			n += Regiments.men(ct.garrison_regiments)
	for a: Dictionary in c.state.armies:
		if a.faction == faction:
			n += Regiments.men(a.regiments)
	return n


func test_ai_places_converts() -> void:
	var c := _campaign()
	var cult := _cult(c)
	var unit: String = CampaignData.ECONOMY.cult.convert_unit
	var size := Regiments.size_of(unit)
	c.state.factions[cult].converts = size * 3 + 7
	var before := _men(c, cult)
	CampaignAI.take_turn(c, cult)
	T.eq(
		c.converts_of(cult),
		7,
		"three regiments placed, the remainder under one regiment stays in the pool",
	)
	T.ok(_men(c, cult) >= before + size * 3, "the placed men are in a garrison or an army")


func test_ai_pool_stays_small() -> void:
	var c := _campaign()
	var cult := _cult(c)
	var size := Regiments.size_of(CampaignData.ECONOMY.cult.convert_unit)
	for turn in 30:
		c.state.factions[cult].converts += 23 # a battle's worth every turn
		CampaignAI.take_turn(c, cult)
		T.ok(
			c.converts_of(cult) < size,
			"turn %d: the pool is under one regiment (%d)" % [turn, c.converts_of(cult)],
		)
