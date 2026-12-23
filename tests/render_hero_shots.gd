extends SceneTree
## Dev pictures of the phase 9 Part 2 hero screens, not a test. Run on a virtual display (never on the desktop):
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_hero_shots.gd -- --out=build/shots/hero [--size=1280x800]
## Writes <out>_exchange.png (the two strips), <out>_story.png (the story panel), <out>_wounded.png (a wounded hero: card, panel), <out>_map.png (the wounded mark on the map).


func _initialize() -> void:
	CampaignScene.save_dir = "user://shot_saves" # never the owner's saves
	var out := "build/shots/hero"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	Settings.tips = false
	var c := Campaign.create(1)
	var cell: Vector2i = c.state.armies[0].cell
	var a: int = c.state.armies[0].id
	c.state.add_army({ faction = 0, cell = cell + Vector2i(1, 0), units = { archer = 40, hunter = 40 }, hero = "hero" })
	var b: int = c.state.armies[-1].id
	CampaignScene.current = c
	var s: CampaignScene = load("res://game/campaign_scene.tscn").instantiate()
	root.add_child(s)
	await _frames()
	s.story_panel.pick(0) if s.story_panel.is_open() else null
	var m: MapScreen = s.map
	m.select_army(a)
	await _frames()
	m._army_panel.exchange_button().pressed.emit()
	await _frames()
	await _shot(out + "_exchange.png")
	# wounded
	c.state.armies[c.army_index(a)].champion.wounded = 2
	c.state.armies[c.army_index(a)].champion.traits.append({ army_morale = 0.1 })
	c.state.armies[c.army_index(a)].champion.traits.append({ upkeep = -0.08 })
	m._army_panel.exchange_button().pressed.emit()
	m.refresh()
	m._open_hero_panel()
	await _frames()
	await _shot(out + "_wounded.png")
	# story
	m._hero_overlay.visible = false
	await _frames()
	await _shot(out + "_map.png")
	c.stories = { hero = [GameData.HERO_STORIES.hero[0]] }
	c.state.armies[c.army_index(a)].champion.story = 0
	c.state.armies[c.army_index(a)].champion.level = 2
	s.story_panel.open_for(c, 0)
	await _frames()
	await _shot(out + "_story.png")
	quit()


func _frames() -> void:
	for i in 4:
		await process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	print("SHOT ", path, " err=", root.get_texture().get_image().save_png(path))
