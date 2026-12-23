extends RefCounted
## Campaign state from data, and versioned saves that refuse old, damaged or missing files without an error.

const DIR := "user://test_saves"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))


func test_new_campaign_matches_data() -> void:
	var s := CampaignState.create(1)
	T.eq(s.cities.size(), 4, "four cities")
	T.eq(
		s.cities.map(
			func(c):
				return c.owner,
		),
		[0, -1, 1, 1],
		"owners",
	)
	T.eq(s.factions[0].controller, "human", "humans played")
	T.eq(s.factions[1].controller, "ai", "dead computer-played")
	T.eq(s.armies[0].hero, "hero", "Captain's army")
	T.eq(s.armies[0].points, CampaignData.ARMY_POINTS, "points ready")
	T.eq(s.city_at(0), 0, "Harrowgate is city 0")
	T.eq(s.city_at(4), -1, "road stop")
	T.eq(s.city_at_cell(s.cities[0].cell), 0, "the city on its cell")
	T.eq(s.armies_on(s.armies[0].cell), [s.armies[0].id] as Array[int], "army at home")


func test_new_campaign_is_deterministic_from_seed() -> void:
	T.eq(
		CampaignState.create(5).to_dict(),
		CampaignState.create(5).to_dict(),
		"same seed, same state",
	)
	T.ok(
		CampaignState.create(5).rng_state != CampaignState.create(6).rng_state,
		"seed moves the generator",
	)


func test_round_trip() -> void:
	var s := CampaignState.create(1)
	s.turn = 7
	s.cities[0].building = { key = "market", turns_left = 2 }
	T.eq(SaveGame.save(s, "slot1", DIR), OK, "saved")
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.error, "", "no error")
	var back: CampaignState = got.state
	T.eq(back.to_dict(), s.to_dict(), "identical")


func test_types_survive() -> void:
	SaveGame.save(CampaignState.create(1), "slot2", DIR)
	var back: CampaignState = SaveGame.load_slot("slot2", DIR).state
	T.eq(typeof(back.cities[0].node), TYPE_INT, "int stays int")
	T.eq(typeof(back.factions[0].gold), TYPE_INT, "gold")
	T.eq(typeof(Regiments.counts(back.cities[0].garrison_regiments).recruit), TYPE_INT, "troop count")
	back.cities.append({ }) # still a typed array that takes dictionaries
	T.eq(back.cities.size(), 5, "cities array usable")


func test_old_version_refused() -> void:
	var path := DIR.path_join("slot3.save")
	T.eq(SaveGame.write_file(path, 0, { version = 0 }), OK, "old file written")
	var got := SaveGame.load_slot("slot3", DIR)
	T.eq(got.state, null, "no state")
	T.eq(got.error, "old_version", "error")


func test_damaged_file_refused() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var f := FileAccess.open(DIR.path_join("slot1.save"), FileAccess.WRITE)
	for i in 40:
		f.store_8(rng.randi_range(0, 255))
	f.close()
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.state, null, "no state")
	T.eq(got.error, "damaged", "error")


func test_cut_off_save_refused() -> void:
	SaveGame.save(CampaignState.create(1), "slot2", DIR)
	var path := DIR.path_join("slot2.save")
	var bytes := FileAccess.get_file_as_bytes(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes.slice(0, bytes.size() / 2))
	f.close()
	T.eq(SaveGame.load_slot("slot2", DIR).error, "damaged", "half a file")


func test_missing_slot() -> void:
	var got := SaveGame.load_slot("auto", DIR)
	T.eq(got.state, null, "no state")
	T.eq(got.error, "missing", "error")


func test_slots_newest_first() -> void:
	var s := CampaignState.create(1)
	s.turn = 2
	SaveGame.save(s, "slot1", DIR)
	s.turn = 3
	SaveGame.save(s, "auto", DIR)
	SaveGame.write_file(DIR.path_join("slot3.save"), 0, { }) # unloadable: listed last, with its error
	var list := SaveGame.slots(DIR)
	T.eq(
		list.map(
			func(e):
				return e.slot,
		),
		["auto", "slot1", "slot3"],
		"newest first",
	)
	T.eq(list[0].turn, 3, "turn shown")
	T.eq(list[0].side, GameData.FACTIONS.humans.name, "whose campaign it is")
	T.ok(CampaignScene.describe(list[0]).begins_with(list[0].side + ", turn 3, "), "and the list says so: " + CampaignScene.describe(list[0]))
	T.eq(list[2].side, "", "nothing known of an unloadable one")
	T.eq(list[0].error, "", "loadable")
	T.eq(list[2].error, "old_version", "old file marked")


func test_message_for_old_version() -> void:
	T.eq(
		SaveGame.message("old_version"),
		"This save is from an older version of the game and cannot be loaded.",
		"copy",
	)
	T.ok(SaveGame.message("damaged") != "", "damaged has a message")
	T.ok(SaveGame.message("missing") != "", "missing has a message")


func test_names_live_in_data() -> void:
	T.ok(GameData.TITLE != "", "title")
	for key in GameData.FACTIONS:
		var f: Dictionary = GameData.FACTIONS[key]
		T.ok(f.get("name", "") != "", key + " name")
		T.ok(f.get("colour") is Color, key + " colour")
		for tier in f.recruits:
			for unit in tier:
				var hired: bool = GameData.UNITS.has(unit) and GameData.UNITS[unit].has("cost")
				T.ok(hired, unit + " can be hired")
	for c in CampaignData.START.cities:
		T.ok(CampaignData.MAP.nodes[c.node].city != "", "city node %d has a name" % c.node)
	for sf in CampaignData.START.factions:
		T.ok(GameData.FACTIONS.has(sf.key), sf.key + " is a faction")
