extends RefCounted
## Saves kept from older versions: every version from SAVE_OLDEST to SAVE_VERSION has a file in tests/saves,
## and each one still loads and plays a turn after the data and state code have moved on.

const DIR := "res://tests/saves"


func test_every_kept_version_has_a_save_file() -> void:
	for v in range(CampaignData.SAVE_OLDEST, CampaignData.SAVE_VERSION + 1):
		var name := "v%d.save" % v
		T.ok(FileAccess.file_exists(DIR.path_join(name)), "version %d has a save file (%s)" % [v, name])


func test_each_old_save_loads() -> void:
	for file in _save_files():
		var got := SaveGame.load_slot(file.get_basename(), DIR)
		T.eq(got.error, "", "%s loads without error" % file)
		T.ok(got.state != null, "%s gives a state" % file)
		if got.state == null:
			continue
		var state: CampaignState = got.state
		T.eq(state.turn, 6, "%s is at turn 6" % file)
		T.ok(state.cities.size() > 0, "%s has a city" % file)
		T.ok(state.armies.size() > 0, "%s has an army" % file)
		T.ok(Campaign.from_state(state).map().nodes.size() > 0, "%s has a map" % file)


func test_each_old_save_plays_a_turn() -> void:
	for file in _save_files():
		var got := SaveGame.load_slot(file.get_basename(), DIR)
		if got.state == null:
			continue
		var c := Campaign.from_state(got.state)
		var r0 := c.advance()
		T.eq(r0.kind, "turn", "%s starts on the person's turn" % file)
		c.end_turn()
		var r1 := c.advance()
		T.eq(c.state.turn, 7, "%s reaches turn 7" % file)
		T.eq(r1.kind, "turn", "%s plays a turn" % file)
		for a in c.state.armies:
			T.ok(a.leader is String, "%s army has a leader" % file)
		for city in c.state.cities:
			T.ok(city.slots is Dictionary, "%s city has slots" % file)
			T.ok(not city.has("garrison"), "%s city has regiments, not counts" % file)
			for g: Dictionary in city.garrison_regiments:
				T.ok(g.men > 0 and g.id < c.state.next_regiment, "%s garrison regiment %s" % [file, g])


func _save_files() -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".save"):
			out.append(f)
	out.sort()
	return out
