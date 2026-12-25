extends SceneTree
## Dev picture of a menu scene, not a test. Run on a virtual display (never on the desktop):
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_menu_shot.gd -- --out=build/shots/menu.png [--scene=main_menu|quick_battle|options] [--focus=<n>]
## [--picture=humans|dead|beasts|cult] the faction whose picture the menu shows (without it drawn by lot, as in the game).
## --focus=N (quick battle): focuses the N-th button, so the side panel shows that preset's text.
## army_builder: [--faction0=<key>] [--faction1=<key>] [--ground=plain|hills|forest|marsh|river|siege] [--budget=<gold>]
## [--hover=<unit key>] shows that card's info line on the left side, [--spend=<share>] buys every troop type in turn until that share of each side's gold is spent; in a siege
## [--towers=<level>] [--wall=<level>] [--ladders=<n>] set the town.
## ending (the end of a campaign, through the campaign scene): [--kind=<faction>] [--look=victory|defeat] [--t=<seconds>, else
## when the movement is over]. battle_end (a battle's ending, in the battle): [--kind=<faction of the person>]
## [--look=victory|defeat] [--fight=<seconds before one side falls>] [--t=<seconds after it>]
## [--distance=<camera metres, to look at the cheer>]. Run with XDG_DATA_HOME set to a scratch folder to leave the
## owner's settings alone.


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
	if scene == "ending" or scene == "battle_end":
		if scene == "ending":
			await _ending(opt)
		else:
			await _battle_end(opt)
		await _save(out)
		return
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
	await _save(out)


func _save(out: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " ", root.size, " err=", root.get_texture().get_image().save_png(out))
	quit()


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout # real seconds, as the end screens' tweens count them


func _ending(opt: Dictionary) -> void:
	var won: bool = opt.get("look", "victory") == "victory"
	var c := Campaign.from_state(Campaign.generated(1, "small", opt.get("kind", "humans"), CampaignData.MAP_SIZES.small.factions[2]))
	var gone: Array = range(1, c.state.factions.size()) if won else [0]
	for city: Dictionary in c.state.cities:
		if city.owner in gone:
			city.owner = 0 if won else 1
	c.state.armies.assign(c.state.armies.filter(func(a: Dictionary) -> bool: return not a.faction in gone))
	CampaignScene.current = c
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	root.add_child(s)
	await create_timer(float(opt.get("t", "6.0"))).timeout # game seconds: its tween counts those, and slow frames stretch them
	print("ENDING ", s.ending.texts().replace("\n", " | "), " moving=", s.ending.moving())


## Both armies deployed (the person's --kind against another faction), a few seconds of fight, then one side falls.
func _battle_end(opt: Dictionary) -> void:
	var kind: String = opt.get("kind", "humans")
	var sides: Array[Dictionary] = []
	for faction: String in [kind, "dead" if kind != "dead" else "humans"]:
		var units := { }
		for key: String in GameData.FACTIONS[faction].recruits[0]:
			units[key] = 30
		sides.append({ faction = faction, controller = "human" if sides.is_empty() else "ai", units = units })
	var st := Presets.built(sides, "plain", { }, 1)
	await process_frame # the tree is up only after the first frame
	var b: Battle = load("res://game/battle.tscn").instantiate()
	root.add_child(b)
	b.start(st)
	b._deploy_done()
	if opt.has("distance"):
		b.camera.distance = float(opt.distance)
	for i in ceili(float(opt.get("fight", "6.0")) / BattleSim.STEP):
		b._process(BattleSim.STEP)
	var falls := 1 if opt.get("look", "victory") == "victory" else 0
	for u in b.sim.units:
		if u.side == falls:
			u.dead = true
	await _wait(float(opt.get("t", "1.5")))
	print("BATTLE_END over=", b.over, " cheering=", b.view.renderer.cheering(), " banner=", is_instance_valid(b.hud.end_banner))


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
