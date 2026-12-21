extends SceneTree
## Dev script, not a test: writes tests/saves/v<SAVE_VERSION>.save, a real save of this version after five rounds of a new
## campaign (Campaign.create(1)), on the person's turn 6. Run it once after raising CampaignData.SAVE_VERSION and commit the
## file: tests/test_save_versions.gd needs a file for every version from SAVE_LOADABLE on (the older ones are only refused), and loads those.
## godot --headless --path . -s tests/make_save_fixture.gd


func _init() -> void:
	var c := Campaign.create(1)
	for i in 5:
		var r: Dictionary = c.advance()
		if r.kind != "turn":
			break
		c.end_turn()
	c.advance()
	var v := CampaignData.SAVE_VERSION
	var err := SaveGame.save(c.state, "v%d" % v, ProjectSettings.globalize_path("res://tests/saves"))
	print("SAVED tests/saves/v%d.save err=%d turn=%d" % [v, err, c.state.turn])
	quit()
