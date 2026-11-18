extends SceneTree
## Dev picture of a menu scene, not a test. Run on a virtual display (never on the desktop):
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_menu_shot.gd -- --out=build/shots/menu.png [--scene=main_menu|quick_battle] [--focus=<n>]
## --focus=N (quick battle): focuses the N-th button, so the side panel shows that preset's text.


func _initialize() -> void:
	var out := "build/shots/menu.png"
	var scene := "main_menu"
	var focus := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--scene="):
			scene = a.get_slice("=", 1)
		elif a.begins_with("--focus="):
			focus = int(a.get_slice("=", 1))
	var m: Node = load("res://game/%s.tscn" % scene).instantiate()
	root.add_child(m)
	for i in 3:
		await process_frame
	if scene == "quick_battle":
		m._buttons[focus].grab_focus()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	print("SHOT ", out, " err=", root.get_texture().get_image().save_png(out))
	quit()
