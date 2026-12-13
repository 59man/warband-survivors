extends RefCounted
## Saves kept across versions: version 8 (the living map, armies on cells) loads and plays a turn; every save from
## before the new map (1 to 7) is refused with a plain message and never converted.

const DIR := "res://tests/saves"
const TMP := "user://test_save_versions"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(TMP)
	for f in DirAccess.get_files_at(TMP):
		DirAccess.remove_absolute(TMP.path_join(f))


func test_v8_has_a_save_file() -> void:
	T.ok(FileAccess.file_exists(DIR.path_join("v8.save")), "version 8 has a save file")


func test_v8_loads_and_plays_a_turn() -> void:
	var got := SaveGame.load_slot("v8", DIR)
	T.eq(got.error, "", "version 8 loads without error")
	T.ok(got.state != null, "it gives a state")
	if got.state == null:
		return
	var state: CampaignState = got.state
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
		T.ok(a.leader is String, "an army has a leader")
		T.ok(a.cell is Vector2i, "an army stands on a cell")
	for city in c.state.cities:
		T.ok(city.slots is Dictionary, "a city has slots")
		T.ok(city.cell is Vector2i, "a city stands on a cell")
		T.ok(not city.has("garrison"), "a city has regiments, not counts")


func test_v1_to_v7_are_refused() -> void:
	for v in range(1, 8):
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
			"This save is from before the new map and cannot be loaded.",
			"version %d's plain message" % v,
		)