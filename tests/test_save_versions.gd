extends RefCounted
## Saves kept across versions: version 12 (the state's weather, phase 10 Part 3), version 11 (the hero record's main / wounded / won / took / story / traits, phase 9 Part 2)
## and version 10 (the state's difficulty, phase 8 Part 1; its heroes get the defaults) load and play a turn; every save
## from before the new map (1 to 7), version 8 (the leader field, before the champion) and version 9 (before the
## difficulty) is refused with a plain message and never converted.

const DIR := "res://tests/saves"
const TMP := "user://test_save_versions"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(TMP)
	for f in DirAccess.get_files_at(TMP):
		DirAccess.remove_absolute(TMP.path_join(f))


func test_a_slot_must_be_a_plain_file_name() -> void:
	var c := Campaign.create(1)
	T.eq(SaveGame.save(c.state, "../escape", DIR), ERR_INVALID_PARAMETER, "a path is refused")
	T.eq(SaveGame.save(c.state, "", DIR), ERR_INVALID_PARAMETER, "an empty slot is refused")


func test_v10_and_v11_have_save_files() -> void:
	T.ok(FileAccess.file_exists(DIR.path_join("v10.save")), "version 10 has a save file")
	T.ok(FileAccess.file_exists(DIR.path_join("v11.save")), "version 11 has a save file")
	T.ok(FileAccess.file_exists(DIR.path_join("v12.save")), "version 12 has a save file")


func test_v10_loads_and_plays_a_turn() -> void:
	_loads_and_plays("v10")


func test_v11_loads_and_plays_a_turn() -> void:
	_loads_and_plays("v11")


func test_v12_loads_and_plays_a_turn() -> void:
	_loads_and_plays("v12")


func test_v12_keeps_its_weather() -> void:
	var s: CampaignState = SaveGame.load_slot("v12", DIR).state
	T.eq(s.weather.now.size(), s.weather.next.size(), "a now and a forecast for every region")
	T.ok(not s.weather.now.is_empty(), "the weather is saved")


## A save of version 11 has no weather: it opens clear everywhere with the forecast rolled.
func test_v11_opens_clear_with_a_forecast() -> void:
	var s: CampaignState = SaveGame.load_slot("v11", DIR).state
	T.ok(s.weather.is_empty(), "version 11 has no weather")
	var c := Campaign.from_state(s)
	T.ok(c.state.weather.now.all(func(k: String) -> bool: return k == "clear"), "clear everywhere")
	T.eq(c.state.weather.next.size(), c.state.weather.now.size(), "the forecast is rolled")


func test_v10_heroes_get_the_defaults() -> void:
	var s: CampaignState = SaveGame.load_slot("v10", DIR).state
	var first := { }
	for a: Dictionary in s.armies:
		T.eq(a.champion.traits, [], "traits default")
		T.eq(a.champion.wounded, 0, "wounded default")
		if not first.has(a.faction):
			first[a.faction] = a.id
		T.eq(a.champion.main, first[a.faction] == a.id, "the first army of a faction is its main hero")


func _loads_and_plays(slot: String) -> void:
	var got := SaveGame.load_slot(slot, DIR)
	T.eq(got.error, "", "%s loads without error" % slot)
	T.ok(got.state != null, "it gives a state")
	if got.state == null:
		return
	var state: CampaignState = got.state
	T.eq(state.difficulty, "normal", "it has a difficulty")
	T.eq(state.turn, 6, "it is at turn 6")
	T.ok(state.cities.size() > 0, "it has a city")
	T.ok(state.armies.size() > 0, "it has an army")
	T.ok(Campaign.from_state(state).map().nodes.size() > 0, "it has a map")
	var c := Campaign.from_state(state)
	T.eq(c.advance().kind, "turn", "it starts on the person's turn")
	c.end_turn()
	T.eq(c.advance().kind, "turn", "it plays a turn")
	T.eq(c.state.turn, 7, "it reaches turn 7")
	for a in c.state.armies:
		T.ok(a.champion is Dictionary, "an army has a champion")
		T.ok(a.champion.name is String and a.champion.name != "", "with a name")
		T.eq(a.hero, a.champion.type, "its hero is the champion's type")
		T.ok(a.cell is Vector2i, "an army stands on a cell")
	for city in c.state.cities:
		T.ok(city.slots is Dictionary, "a city has slots")
		T.ok(city.cell is Vector2i, "a city stands on a cell")
		T.ok(not city.has("garrison"), "a city has regiments, not counts")


func test_v9_fixture_is_refused() -> void:
	var got := SaveGame.load_slot("v9", DIR)
	T.eq(got.state, null, "version 9 gives no state")
	T.eq(got.error, "old_version", "version 9 is refused")
	T.eq(
		SaveGame.message(got.error),
		"This save is from an older version of the game and cannot be loaded.",
		"version 9's plain message",
	)


func test_v1_to_v9_are_refused() -> void:
	for v in range(1, 10):
		var path := TMP.path_join("v%d.save" % v)
		T.eq(
			SaveGame.write_file(path, v, { version = v, saved_at = 1.0, turn = 1, state = { } }),
			OK,
			"version %d written" % v,
		)
		var got := SaveGame.load_slot("v%d" % v, TMP)
		T.eq(got.state, null, "version %d gives no state" % v)
		T.eq(got.error, "old_version", "version %d is refused" % v)
		T.eq(
			SaveGame.message(got.error),
			"This save is from an older version of the game and cannot be loaded.",
			"version %d's plain message" % v,
		)
