extends RefCounted
## The map is part of the campaign state: the fixed map for a START campaign and for a save from before it existed, a
## changed map survives a save, and the campaign's readers use the state's map, never CampaignData.MAP.

const DIR := "user://test_map_saves"
## The files allowed to name CampaignData.MAP: its state, its data and the tests.
const ALLOWED := ["campaign/campaign_state.gd", "data/campaign_data.gd"]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))


func test_start_campaign_has_the_fixed_map() -> void:
	var c := Campaign.create(1)
	T.eq(c.state.map, CampaignData.MAP, "state.map is the fixed map")
	T.eq(c.map(), c.state.map, "Campaign.map() is the state's map")
	c.state.map.nodes[0].pos = Vector2(1, 2)
	T.eq(CampaignData.MAP.nodes[0].pos, Vector2(150, 420), "a deep copy: the constant is not touched")


func test_a_changed_map_survives_a_save() -> void:
	var s := CampaignState.create(1)
	s.map.nodes[4].pos = Vector2(281, 381)
	s.map.roads.append([4, 10])
	T.eq(SaveGame.save(s, "slot1", DIR), OK, "saved")
	var got := SaveGame.load_slot("slot1", DIR)
	T.eq(got.error, "", "loads")
	T.eq(got.state.map.nodes[4].pos, Vector2(281, 381), "the moved node")
	T.eq(got.state.map.roads.size(), CampaignData.MAP.roads.size() + 1, "the extra road")
	T.eq(got.state.to_dict(), s.to_dict(), "identical")
	T.eq(Campaign.from_state(got.state)._neighbours(10).has(4), true, "the road graph reads the state's map")


func test_a_save_without_a_map_loads_the_fixed_map() -> void:
	var d := CampaignState.create(1).to_dict()
	d.erase("map")
	var version: int = CampaignData.SAVE_VERSION - 1
	T.eq(
		SaveGame.write_file(
			DIR.path_join("slot2.save"),
			version,
			{ version = version, saved_at = 1.0, turn = 1, state = d },
		),
		OK,
		"written",
	)
	var got := SaveGame.load_slot("slot2", DIR)
	T.eq(got.error, "", "the previous version loads")
	T.eq(got.state.map, CampaignData.MAP, "with the fixed map")


func test_nothing_but_the_state_reads_the_fixed_map() -> void:
	var offenders: Array[String] = []
	for dir in ["campaign", "game", "ui", "view", "sim", "data"]:
		for f in DirAccess.get_files_at("res://" + dir):
			var path: String = dir + "/" + f
			if not f.ends_with(".gd") or path in ALLOWED:
				continue
			if FileAccess.get_file_as_string("res://" + path).contains("CampaignData.MAP."):
				offenders.append(path)
	T.eq(offenders, [] as Array[String], "files reading CampaignData.MAP")
