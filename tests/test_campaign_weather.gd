extends RefCounted
## Phase 10 Part 3 Task 3: campaign weather (seasons, regions, forecast, map costs, sight, the battle hand-over, saves).


func _made(seed := 3, size := "medium") -> Campaign:
	return Campaign.from_state(Campaign.generated(seed, size, "humans", 3))


## A plain 100 x 60 cell map with two stops far apart, so a path has room to go round a patch of weather.
func _open() -> Campaign:
	var m := {
		nodes = [
			{ pos = Vector2(100, 100), city = "West", ground = "plain" },
			{ pos = Vector2(900, 100), city = "East", ground = "plain" },
		],
		roads = [],
		rect = Rect2(0, 0, 1000, 600),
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
	s.add_army({ faction = 0, node = 0, units = CampaignData.HOME.humans.army, hero = "", main = true }, grid)
	s.add_army({ faction = 1, node = 1, units = CampaignData.HOME.dead.army, hero = "", main = true }, grid)
	return Campaign.from_state(s)


func _all(c: Campaign, side: int, kind: String) -> void:
	var n := c.grid.regions(side)
	var kinds: Array[String] = []
	kinds.resize(n.x * n.y)
	kinds.fill(kind)
	c.grid.set_weather(side, kinds)


func test_seasons_follow_turns() -> void:
	var c := _made()
	var t := CampaignData.TURNS_PER_SEASON
	T.eq(c.season(), "spring", "turn 1 is spring")
	T.eq(c.season(t), "spring", "the sixth turn is still spring")
	T.eq(c.season(t + 1), "summer", "then summer")
	T.eq(c.season(2 * t + 1), "autumn", "then autumn")
	T.eq(c.season(3 * t + 1), "winter", "then winter")
	T.eq(c.season(4 * t + 1), "spring", "and the year turns")


func test_a_medium_map_has_six_to_twelve_regions() -> void:
	var n := _made().grid.regions(CampaignData.WEATHER_REGION)
	T.ok(n.x * n.y >= 6 and n.x * n.y <= 12, "a medium map has %d regions" % (n.x * n.y))


func test_a_new_campaign_opens_clear_with_a_forecast() -> void:
	var c := _made()
	var n := c.grid.regions(CampaignData.WEATHER_REGION)
	T.eq(c.state.weather.now.size(), n.x * n.y, "one weather per region")
	T.eq(c.state.weather.next.size(), n.x * n.y, "one forecast per region")
	T.ok(c.state.weather.now.all(func(k: String) -> bool: return k == "clear"), "turn 1 is clear")
	T.eq(c.weather_at(Vector2i(5, 5)), "clear", "weather_at reads it")
	T.ok(GameData.WEATHER.has(c.forecast_at(Vector2i(5, 5))), "the forecast is a weather kind")


func test_the_forecast_becomes_the_weather_next_round() -> void:
	var c := _made()
	var cells: Array[Vector2i] = [Vector2i(3, 3), Vector2i(80, 40), Vector2i(150, 80)]
	var want: Array[String] = []
	for cell in cells:
		want.append(c.forecast_at(cell))
	T.eq(c.advance().kind, "turn", "the person's turn")
	c.end_turn()
	T.eq(c.advance().kind, "turn", "the next round")
	T.eq(c.state.turn, 2, "it is round 2")
	for i in cells.size():
		T.eq(c.weather_at(cells[i]), want[i], "the forecast of round 1 is round 2's weather")


func test_the_same_seed_gives_the_same_skies_without_moving_the_rng() -> void:
	var a := _made(7)
	var b := _made(7)
	T.eq(a.state.weather, b.state.weather, "the same seed rolls the same forecast")
	T.eq(a._roll_weather(9), b._roll_weather(9), "and the same later rounds")
	var before := a.rng.state
	a._roll_weather(10)
	T.eq(a.rng.state, before, "rolling weather does not draw from the campaign's generator")


func test_odds_are_respected() -> void:
	var c := _made()
	var summer := _count(c, 7)
	var winter := _count(c, 19)
	T.ok(summer.clear > 0.5 * summer.all, "summer is mostly clear (%d of %d)" % [summer.clear, summer.all])
	T.ok(winter.storm > winter.clear and winter.storm > 0.3 * winter.all, "winter is stormy (%d of %d)" % [winter.storm, winter.all])
	T.ok(summer.storm < winter.storm, "storms are commoner in winter")


## Counts the kinds rolled for the same season over many years (round `first` of each year).
func _count(c: Campaign, first: int) -> Dictionary:
	var out := { clear = 0, rain = 0, fog = 0, storm = 0, all = 0 }
	for year in 40:
		for k: String in c._roll_weather(first + year * 24):
			out[k] += 1
			out.all += 1
	return out


func test_a_storm_cell_costs_more_on_a_path() -> void:
	var c := _open()
	var a := c.node_cell(0)
	var b := a + Vector2i(10, 0)
	var way := c.grid.path(a, b)
	var clear_cost := c.grid.path_cost(way)
	_all(c, 20, "storm")
	T.near(c.grid.path_cost(way), clear_cost * GameData.WEATHER.storm.map_cost_mult, 0.001, "a storm costs map_cost_mult times more")
	_all(c, 20, "rain")
	T.near(c.grid.path_cost(way), clear_cost * GameData.WEATHER.rain.map_cost_mult, 0.001, "rain costs its own multiple")
	_all(c, 20, "clear")
	T.near(c.grid.path_cost(way), clear_cost, 0.001, "clear changes nothing")


func test_fog_takes_a_cell_of_sight() -> void:
	var c := _open()
	var cell := c.node_cell(0)
	var base := Fog.radius(c.grid, cell, CampaignData.SIGHT.army)
	_all(c, 20, "fog")
	T.near(Fog.radius(c.grid, cell, CampaignData.SIGHT.army), base + GameData.WEATHER.fog.sight, 0.001, "fog lowers sight")
	_all(c, 20, "storm")
	T.near(Fog.radius(c.grid, cell, CampaignData.SIGHT.army), base + GameData.WEATHER.storm.sight, 0.001, "storm uses its own sight")


## The computer walks round a storm that lies across the straight way when the detour is barely longer.
func test_the_path_avoids_a_storm_when_a_clear_way_is_barely_longer() -> void:
	var c := _open()
	var a := Vector2i(10, 10)
	var b := Vector2i(26, 10)
	var n := c.grid.regions(4)
	var kinds: Array[String] = []
	kinds.resize(n.x * n.y)
	kinds.fill("clear")
	for rx in range(3, 6): # the storm: regions 12 to 23 across, cells 8 to 11 down, the straight way's band
		kinds[2 * n.x + rx] = "storm"
	c.grid.set_weather(4, kinds)
	var seen := PackedByteArray()
	seen.resize(c.grid.size.x * c.grid.size.y)
	seen.fill(1)
	var way := c.grid.path(a, b, { }, seen)
	T.ok(not way.is_empty(), "there is a way")
	for cell in way:
		T.ok(c.weather_at(cell) != "storm", "the way keeps out of the storm (%s)" % str(cell))
	var through := 0.0 # what the straight way would cost
	for x in range(a.x + 1, b.x + 1):
		through += c.grid.cost(Vector2i(x, 10))
	T.ok(c.grid.path_cost(way) < through, "the detour is cheaper than wading through")
	T.ok(c.grid.path_cost(way) < 1.3 * (b.x - a.x) * 1.2, "and barely longer than the straight way in clear weather")
	T.ok(CampaignAI._turns(c, 0, a, b) >= 1, "the computer's march reads the same costs")


func test_the_battle_takes_the_weather_of_its_cell_or_town() -> void:
	var c := _open()
	var city: Dictionary = c.state.cities[1]
	_all(c, 20, "clear")
	var n := c.grid.regions(20)
	var kinds: Array[String] = []
	kinds.resize(n.x * n.y)
	kinds.fill("clear")
	kinds[c.grid.region_of(city.cell)] = "fog"
	var field_cell: Vector2i = city.cell + Vector2i(-30, 0)
	kinds[c.grid.region_of(field_cell)] = "rain"
	c.grid.set_weather(20, kinds)
	var a: Dictionary = c.state.armies[0]
	c.state.pending_battle = { kind = "field", node = -1, cell = field_cell, city = -1, attacker = a.id, attacker_faction = 0, attacker_armies = [a.id], defender_faction = 1, defender_armies = [c.state.armies[1].id] }
	T.eq(c._base_setup(1.0, 100).weather, "rain", "a field battle takes its cell's weather")
	c.state.pending_battle = { kind = "siege", node = city.node, cell = field_cell, city = 1, attacker = a.id, attacker_faction = 0, attacker_armies = [a.id], defender_faction = 1, defender_armies = [c.state.armies[1].id] }
	T.eq(c._base_setup(1.0, 100).weather, "fog", "a siege takes the town's region, not the attacker's")
	c.state.pending_battle = { }


func test_weather_survives_a_save() -> void:
	var c := _made()
	c.advance()
	c.end_turn()
	c.advance()
	var dir := "user://test_campaign_weather"
	T.eq(SaveGame.save(c.state, "w", dir), OK, "it saves")
	var back := Campaign.from_state(SaveGame.load_slot("w", dir).state)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join("w.save")))
	T.eq(back.state.weather, c.state.weather, "now and next are saved")
	T.eq(back.weather_at(Vector2i(60, 30)), c.weather_at(Vector2i(60, 30)), "and applied again on load")
