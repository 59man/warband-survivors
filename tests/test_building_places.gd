extends RefCounted
## Phase 4 Task 10, Ruling 12: a city has places for its buildings (village 3, town 5, city 7; the keep, the wall and
## the towers have their own). A place holds one building; starting a new building needs a free place, upgrading a
## built one does not. Harrowgate (city 0) is the Humans' and is made a village here.

const DIR := "user://test_places_saves"


func setup() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


## City 0 as a village with these buildings (keep 3 unless given) and plenty of gold.
func _village(buildings: Dictionary) -> Campaign:
	var c := Campaign.create(1)
	c.state.cities[0].size = "village"
	c.state.cities[0].buildings = { keep = 3 }.merged(buildings)
	c.assign_places()
	c.state.factions[0].gold = 100000
	return c


func test_places_per_size() -> void:
	T.eq(CityLayouts.VILLAGE.places.size(), 3, "village")
	T.eq(CityLayouts.TOWN.places.size(), 5, "town")
	T.eq(CityLayouts.CITY.places.size(), 7, "city")


func test_places_clear_of_the_fixed_blocks_and_each_other() -> void:
	for size: String in CityLayouts.BY_SIZE:
		var l: Dictionary = CityLayouts.BY_SIZE[size]
		var fixed: Array[Rect2] = [l.keep.rect, CityLayouts.gate_rect(l)]
		for y: float in l.towers:
			fixed.append(CityLayouts.tower_rect(l, y))
		for i in l.places.size():
			var p: Rect2 = l.places[i]
			T.ok(p.size.x >= 8.0 and p.size.y >= 6.0, "%s place %d is big enough" % [size, i])
			for f in fixed:
				T.ok(not p.intersects(f), "%s place %d is clear of %s" % [size, i, f])
			for j in range(i + 1, l.places.size()):
				T.ok(
					not p.intersects(l.places[j]),
					"%s places %d and %d do not meet" % [size, i, j],
				)


func test_a_village_with_three_buildings_cannot_start_a_fourth() -> void:
	var c := _village({ barracks = 1, market = 1, range = 1 })
	T.eq(c.free_places(0), 0, "no place free")
	T.eq(c.can_build(0, "stable"), "No free place", "the reason")
	var gold: int = c.state.factions[0].gold
	T.ok(not c.start_build(0, "stable"), "start_build refuses")
	T.eq(c.state.factions[0].gold, gold, "and takes no gold")
	T.ok(c.state.cities[0].building.is_empty(), "and starts nothing")


func test_a_free_place_lets_a_new_building_start() -> void:
	var c := _village({ barracks = 1, market = 1 })
	T.eq(c.free_places(0), 1, "one free")
	T.eq(c.can_build(0, "stable"), "", "a fourth kind may start")
	T.ok(c.start_build(0, "stable"), "started")


func test_upgrading_and_structures_need_no_place() -> void:
	var c := _village({ barracks = 1, market = 1, range = 1 })
	T.eq(c.can_build(0, "barracks"), "", "barracks level 2 on its own place")
	T.eq(c.can_build(0, "market"), "", "market level 2")
	T.eq(c.can_build(0, "keep"), "Highest level", "keep (level 3 is the last)")
	c.state.cities[0].buildings.keep = 1
	T.eq(c.can_build(0, "keep"), "", "the keep takes no place")
	T.eq(c.can_build(0, "wall"), "", "the wall takes no place")
	c.state.cities[0].buildings.wall = 1
	T.eq(c.can_build(0, "towers"), "", "the towers take no place")


func test_a_building_keeps_its_place() -> void:
	var c := _village({ market = 1, barracks = 1 })
	var market := c.place_of(0, "market")
	var barracks := c.place_of(0, "barracks")
	T.ok(market >= 0 and barracks >= 0 and market != barracks, "two built, two places")
	T.eq(c.place_of(0, "range"), -1, "an unbuilt one has none")
	c.state.cities[0].buildings.range = 1 # built later, although it comes before the market in the list
	c.assign_places()
	var range_at := c.place_of(0, "range")
	T.ok(
		range_at >= 0 and range_at != market and range_at != barracks,
		"the new one takes the free place",
	)
	T.eq(c.place_of(0, "market"), market, "the market did not move")
	T.eq(c.place_of(0, "barracks"), barracks, "nor the barracks")


func test_a_finished_build_takes_a_place() -> void:
	var c := _village({ barracks = 1, market = 1 })
	c.start_build(0, "stable")
	for i in 3:
		c._new_round()
	T.eq(c.state.cities[0].buildings.get("stable", 0), 1, "built")
	T.ok(c.place_of(0, "stable") >= 0, "and standing on a place")
	T.eq(c.free_places(0), 0, "village full")


## A version 4 file as SaveGame.save writes it (no `slots` in the cities) with more buildings than the village has places.
func test_old_save_over_the_limit_keeps_everything() -> void:
	var c := _village({ barracks = 1, range = 1, stable = 1, market = 1, wall = 1 })
	var d := c.state.to_dict()
	for ct: Dictionary in d.cities:
		ct.erase("slots")
	T.eq(
		SaveGame.write_file(
			DIR.path_join("slot1.save"),
			4,
			{ version = 4, saved_at = 1.0, turn = 1, state = d },
		),
		OK,
		"written",
	)
	T.eq(SaveGame.load_slot("slot1", DIR).error, "old_version", "a file from before the living map is refused")
	var g := Campaign.from_state(CampaignState.from_dict(d))
	T.eq(g.state.cities[0].buildings, c.state.cities[0].buildings, "every building and level kept")
	T.eq(g.free_places(0), 0, "no place free")
	var placed := 0
	for key in ["barracks", "range", "stable", "market"]:
		placed += 1 if g.place_of(0, key) >= 0 else 0
	T.eq(placed, 3, "three of the four stand on a place, the fourth has none")
	T.eq(g.can_build(0, "barracks"), "", "it can upgrade")
	T.eq(g.can_build(0, "stable"), "", "also the one without a place")
	T.eq(g.can_build(0, "keep"), "Highest level", "keep 3 is the top")
	T.eq(g.can_build(0, "towers"), "", "towers need no place")


## A file whose slot is past the village's three places (a hand-edited or damaged save, a layout that shrank): it loads,
## the slot is dropped and the building takes a free place; place_of itself only reads, and says "no place" for it.
func test_a_slot_past_the_places_is_dropped() -> void:
	var c := _village({ barracks = 1, market = 1 })
	var d := c.state.to_dict()
	d.cities[0].slots = { barracks = 9, market = 1 }
	T.eq(
		SaveGame.write_file(
			DIR.path_join("slot1.save"),
			CampaignData.SAVE_VERSION,
			{ version = CampaignData.SAVE_VERSION, saved_at = 1.0, turn = 1, state = d },
		),
		OK,
		"written",
	)
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.error, "", "loads")
	var raw := Campaign.new() # not through from_state: nothing has tidied the slots
	raw.state = got.state
	T.eq(raw.place_of(0, "barracks"), -1, "read only: a slot past the layout is no place")
	T.eq(raw.state.cities[0].slots.barracks, 9, "and place_of changed nothing")
	var g := Campaign.from_state(got.state)
	var at := g.place_of(0, "barracks")
	T.ok(at >= 0 and at < 3 and at != g.place_of(0, "market"), "from_state gives it a free place: %d" % at)
	T.eq(g.place_of(0, "market"), 1, "the market kept its own")


func test_slots_survive_a_save() -> void:
	var c := _village({ barracks = 1, market = 1 })
	var market := c.place_of(0, "market")
	var d := c.state.to_dict()
	T.eq(CampaignState.from_dict(d).to_dict(), d, "round trip")
	var g := Campaign.from_state(CampaignState.from_dict(d))
	g.state.cities[0].buildings.range = 1
	g.assign_places()
	T.eq(g.place_of(0, "market"), market, "the market is still where it was")


## The computer meets a full village: it neither starts a building there nor loops on it.
func test_the_computer_skips_a_full_city() -> void:
	var c := _village({ barracks = 1, market = 1, range = 1 })
	c.state.cities[0].owner = 1 # the Dead hold it
	c.state.factions[1].gold = 100000
	CampaignAI.build(c, 1)
	T.ok(c.state.cities[0].building.get("key", "") != "stable", "no stable in a full village")
	c.state.cities[0].building = { }
	T.eq(c.can_build(0, "stable"), "No free place", "still refused")


## Every building that stands on a place has a city kit model, or a siege draws nothing there (CityView._mesh_of).
func test_every_placed_building_has_a_kit_model() -> void:
	for key: String in CampaignData.BUILDINGS:
		if CampaignData.needs_place(key):
			T.ok(ResourceLoader.exists("res://assets/models/city/%s.glb" % key), "%s has a model" % key)
