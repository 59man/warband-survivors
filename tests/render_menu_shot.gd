extends SceneTree
## Dev picture of a menu scene, not a test. Run on a virtual display (never on the desktop):
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_menu_shot.gd -- --out=build/shots/menu.png [--scene=main_menu|quick_battle|options] [--focus=<n>]
## [--picture=humans|dead|beasts|cult] the faction whose picture the menu shows (without it drawn by lot, as in the game).
## --focus=N (quick battle): focuses the N-th button, so the side panel shows that preset's text.
## army_builder: [--faction0=<key>] [--faction1=<key>] [--ground=plain|hills|forest|marsh|river|siege] [--budget=<gold>]
## [--hover=<unit key>] shows that card's info line on the left side, [--spend=<share>] buys every troop type in turn until that share of each side's gold is spent; in a siege
## [--towers=<level>] [--wall=<level>] [--ladders=<n>] set the town.


func _initialize() -> void:
	var out := "build/shots/menu.png"
	var scene := "main_menu"
	var focus := 0
	var opt := { }
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--scene="):
			scene = a.get_slice("=", 1)
		elif a.begins_with("--focus="):
			focus = int(a.get_slice("=", 1))
		elif a.begins_with("--"):
			opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	UiTheme.menu_kind = opt.get("picture", "")
	var m: Node = OptionsScreen.new() if scene == "options" else load("res://game/%s.tscn" % scene).instantiate()
	root.add_child(m)
	for i in 3:
		await process_frame
	if scene == "options" and opt.get("tab", "") != "":
		m.show_tab(opt.tab)
	if scene == "army_builder":
		_set_up_builder(m, opt)
	if scene == "quick_battle":
		m._buttons[focus].grab_focus()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " err=", root.get_texture().get_image().save_png(out))
	quit()


func _set_up_builder(m: ArmyBuilder, opt: Dictionary) -> void:
	for i in 2:
		if opt.has("faction%d" % i):
			m.set_faction(i, opt["faction%d" % i])
	if opt.has("weather"):
		m.weather = opt.weather
		m._refresh()
	if opt.has("budget"):
		m.set_budget(int(opt.budget))
	if opt.has("ground"):
		m.set_ground(opt.ground)
	if opt.has("wall"):
		m.step_wall(int(opt.wall) - m.wall)
	if opt.has("towers"):
		m.step_towers(int(opt.towers) - m.towers)
	if opt.has("ladders"):
		m.step_ladders(int(opt.ladders) - m.ladders)
	var share := float(opt.get("spend", 0.0))
	var hover: String = opt.get("hover", "")
	for i in 2:
		var list := ArmyBuilder.buyable(m.sides[i].faction)
		var tries := 0
		while m.left(i) > (1.0 - share) * m.budget and tries < 400:
			m.buy(i, list[tries % list.size()])
			tries += 1
	if hover != "":
		m._describe(0, hover)
