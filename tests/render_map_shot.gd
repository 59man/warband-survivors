extends SceneTree
## Dev picture of the campaign war map, not a test. Run on a virtual display (never on the desktop):
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_map_shot.gd -- --out=build/shots/m.png [--size=fixed|small|medium|large] [--seed=N] [--factions=N] [--zoom=F] [--pan=X,Y] [--select]
## `fixed` is the hand-made map of a new campaign; the others are MapGen maps (tests/gen_campaign.gd). --zoom=F zooms
## about the middle of the map frame by F, --pan=X,Y drags the map by X,Y pixels, --select selects the first army and
## puts the cursor on the farthest place.


func _initialize() -> void:
	var out := "build/shots/m.png"
	var size := "fixed"
	var map_seed := 1
	var factions := 3
	var zoom := 1.0
	var pan := Vector2.ZERO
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
		elif a.begins_with("--zoom="):
			zoom = float(a.get_slice("=", 1))
		elif a.begins_with("--pan="):
			pan = Vector2(float(a.get_slice(",", 0).get_slice("=", 1)), float(a.get_slice(",", 1)))
		elif a == "--select":
			select = true
	await process_frame
	Controls.ensure()
	var camp: Campaign = (
		Campaign.create(map_seed)
		if size == "fixed"
		else load("res://tests/gen_campaign.gd").campaign(map_seed, size, factions)
	)
	var m := MapScreen.new()
	root.add_child(m)
	m.open(camp)
	for i in 3:
		await process_frame
	if zoom != 1.0:
		m.zoom_at(MapScreen.MAP_RECT.get_center(), zoom)
	if pan != Vector2.ZERO:
		m.pan_by(pan)
	if select:
		m.army_pin(camp.state.armies[0].id).pressed.emit()
		m.node_buttons[m.node_buttons.size() - 1].grab_focus()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " err=", root.get_texture().get_image().save_png(out))
	quit()
