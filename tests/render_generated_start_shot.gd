extends SceneTree
## Dev picture, not a test: the first turn of a campaign on a generated map. Run on a virtual display:
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_generated_start_shot.gd -- --out=build/shots/g.png [--size=medium] [--seed=N] [--factions=N] [--faction=humans] [--select]
## --select selects the person's army, so its reach shows.


func _initialize() -> void:
	CampaignScene.save_dir = "user://shot_saves" # never the owner's saves
	var out := "build/shots/g.png"
	var size := "medium"
	var map_seed := 1
	var factions := -1
	var kind := "humans"
	var select := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--size="):
			size = a.get_slice("=", 1)
		elif a.begins_with("--seed="):
			map_seed = int(a.get_slice("=", 1))
		elif a.begins_with("--factions="):
			factions = int(a.get_slice("=", 1))
		elif a.begins_with("--faction="):
			kind = a.get_slice("=", 1)
		elif a == "--select":
			select = true
	if factions < 0:
		factions = CampaignData.MAP_SIZES[size].factions[2]
	CampaignScene.current = Campaign.from_state(Campaign.generated(map_seed, size, kind, factions))
	var scene: Node = load("res://game/campaign_scene.tscn").instantiate()
	root.add_child(scene)
	for i in 5:
		await process_frame
	if select:
		var c: Campaign = CampaignScene.current
		scene.map.select_army(c.state.armies[0].id)
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " err=", root.get_texture().get_image().save_png(out))
	quit()
