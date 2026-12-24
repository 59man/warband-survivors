extends SceneTree
## Dev picture of the city screen, not a test: any layout size, optionally fully built. Run on a virtual display:
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_city_shot.gd -- --out=build/shots/t4/town.png
##   [--hour=21] [--weather=rain] [--winter] [--work=<building key>] [--open=<building key>|list] [--kind=dead|cult|beasts (a camp)] [--wait=2]
##   [--size=village|town|city] [--have=barracks,market] [--built] [--focus=<building key>] [--city=<index>] [--gold=N] [--panel [--full] [--mauled]]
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
	var mauled := false
	var opt := { hour = "", weather = "", work = "", open = "", kind = "", wait = "0" }
	var winter := false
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
		elif opt.has(a.trim_prefix("--").get_slice("=", 0)):
			opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
		elif a == "--winter":
			winter = true
		elif a == "--built":
			built = true
		elif a == "--panel":
			panel = true
		elif a == "--mauled":
			mauled = true
		elif a == "--full":
			full = true
	var camp := Campaign.create(1)
	var ct: Dictionary = camp.state.cities[idx]
	var owner: int = ct.owner # a camp has none of its own
	if opt.kind != "":
		camp.state.factions[ct.owner].key = opt.kind
		ct.buildings = { }
	if opt.kind == "beasts":
		camp.state.armies[0].faction = ct.owner
		camp.state.armies[0].camp = { buildings = { }, building = { }, encamped = true }
		ct = camp.state.armies[0].camp
	elif size != "":
		ct.size = size
	if have != "":
		ct.buildings = { keep = 1, wall = 1 }
		for key in have.split(","):
			ct.buildings[key] = 1
	if built:
		for key: String in CampaignData.buildings_of(opt.kind):
			ct.buildings[key] = CampaignData.building(opt.kind, key).levels.size()
	if opt.work != "":
		ct.buildings[opt.work] = ct.buildings.get(opt.work, 1) - 1
		ct.building = { key = opt.work, turns_left = 2 }
	if gold >= 0:
		camp.state.factions[owner].gold = gold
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
	if opt.kind == "beasts":
		screen.open_camp(camp, camp.state.armies[0].id)
	else:
		screen.open(camp, idx)
	if opt.hour != "":
		screen._picture.hour = float(opt.hour)
	if opt.weather != "":
		screen._picture.set_weather(opt.weather, winter)
	if screen.build_button(focus) != null:
		screen.build_button(focus).grab_focus()
	if opt.open == "list":
		screen._toggle_list()
	elif opt.open != "":
		screen._open_building(opt.open)
	if mauled: # every regiment short of men, to see what each gains next turn
		for regs: Array in camp.state.armies.map(func(x: Dictionary) -> Array: return x.regiments) + camp.state.cities.map(func(x: Dictionary) -> Array: return x.garrison_regiments):
			for i in regs.size():
				regs[i].men = maxi(1, Regiments.size_of(regs[i].key) * (i % 4 + 1) / 5)
		screen.refresh()
	if panel:
		if screen.is_camp():
			screen._toggle_recruits()
		else:
			screen.open_panel()
	await create_timer(maxf(0.2, float(opt.wait))).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " err=", root.get_texture().get_image().save_png(out))
	quit()
