extends SceneTree
## Dev picture of the city screen, not a test: any layout size, optionally fully built. Run on a virtual display:
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_city_shot.gd -- --out=build/shots/t4/town.png
##   [--size=village|town|city] [--have=barracks,market] [--built] [--focus=<building key>] [--city=<index>] [--gold=N] [--panel [--full]]
## --panel opens the garrison and recruits panel; --full puts every troop type at 4 digits in the garrison and the army.
## --have=a,b keeps the keep and the wall and gives exactly these buildings level 1 (empty places stay empty).
## --built gives every building its highest level (and the faction's gold), --focus puts the cursor on that place.


func _initialize() -> void:
	Controls.ensure()
	var out := "build/shots/t4/city.png"
	var size := ""
	var focus := "keep"
	var built := false
	var have := ""
	var idx := 0
	var gold := -1
	var panel := false
	var full := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--size="):
			size = a.get_slice("=", 1)
		elif a.begins_with("--focus="):
			focus = a.get_slice("=", 1)
		elif a.begins_with("--city="):
			idx = int(a.get_slice("=", 1))
		elif a.begins_with("--gold="):
			gold = int(a.get_slice("=", 1))
		elif a.begins_with("--have="):
			have = a.get_slice("=", 1)
		elif a == "--built":
			built = true
		elif a == "--panel":
			panel = true
		elif a == "--full":
			full = true
	var camp := Campaign.create(1)
	var ct: Dictionary = camp.state.cities[idx]
	if size != "":
		ct.size = size
	if have != "":
		ct.buildings = { keep = 1, wall = 1 }
		for key in have.split(","):
			ct.buildings[key] = 1
	if built:
		for key: String in CampaignData.BUILDINGS:
			ct.buildings[key] = CampaignData.BUILDINGS[key].levels.size()
	if gold >= 0:
		camp.state.factions[ct.owner].gold = gold
	if full:
		ct.buildings.barracks = 2
		ct.buildings.range = 1
		ct.buildings.stable = 2
		var gar := { }
		var army := { }
		for k: String in GameData.UNITS:
			if k != "hero" and GameData.UNITS[k].has("icon"):
				gar[k] = 1234
				army[k] = 4321
		ct.garrison_regiments = camp.state.new_regiments(gar)
		camp.state.armies[0].regiments = camp.state.new_regiments(army)
	var screen := CityScreen.new()
	root.add_child(screen)
	await process_frame # focus needs the screen in the tree
	screen.open(camp, idx)
	screen.build_button(focus).grab_focus()
	if panel:
		screen.open_panel()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " err=", root.get_texture().get_image().save_png(out))
	quit()
