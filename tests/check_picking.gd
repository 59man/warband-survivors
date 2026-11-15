extends SceneTree
## Dev check, not a test: does a real right click (the Hold order) land on the ground point under the pointer at this window size?
## Never on the desktop: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1280x800 -s tests/check_picking.gd
## Warps the virtual pointer to a pixel, sends a real (buffered, window-coordinate) click through the engine's input path, then compares the
## hold anchor with the ground point the camera maps that pixel to, and with a known ground point projected to the screen.


func _initialize() -> void:
	Controls.ensure()
	var b: Battle = load("res://game/battle.tscn").instantiate()
	root.add_child(b)
	b.start(Presets.make("skirmish", 1))
	for i in 5:
		await process_frame
	var failures := 0
	for yaw in [0.0, 0.9]:
		b.camera.yaw = yaw
		var known: Vector2 = b.camera.focus + Vector2(9, 5).rotated(-yaw) # a ground point on screen, inside the arena margin
		var vp_pos: Vector2 = b.camera.camera.unproject_position(Vector3(known.x, 0, known.y)) # viewport coordinates
		var pixel: Vector2 = root.get_final_transform() * vp_pos # window pixels: what the OS would report
		b.select_group("inf")
		b.sim.give_order(0, "inf", BattleSim.Order.FOLLOW) # a fresh HOLD each time
		root.warp_mouse(vp_pos) # moves the (virtual) X pointer, which is where get_mouse_position reads from
		await process_frame
		await process_frame
		_send_click(pixel)
		await process_frame
		await process_frame
		var anchor: Vector2 = b.sim.anchor_of(0, "inf")
		var held: bool = b.sim.order_of(0, "inf") == BattleSim.Order.HOLD
		var seen: Vector2 = root.get_mouse_position()
		var by_camera: Vector2 = b.camera.ground_point(seen)
		var e1 := anchor.distance_to(known)
		var e2 := anchor.distance_to(by_camera)
		var ok := held and e1 < 0.5 and e2 < 0.5
		if not ok:
			failures += 1
		print(
			"PICK window=%s visible=%s yaw=%.1f pixel=%s mouse_in_viewport=%s held=%s anchor=%s known=%s err_known=%.3f err_ground_point=%.3f %s"
			% [
				root.size,
				root.get_visible_rect().size,
				yaw,
				pixel.round(),
				seen.round(),
				held,
				anchor.snappedf(0.01),
				known.snappedf(0.01),
				e1,
				e2,
				"OK" if ok else "FAIL",
			]
		)
	b.free()
	await process_frame
	quit(1 if failures > 0 else 0)


func _send_click(pixel: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_RIGHT
		e.position = pixel
		e.global_position = pixel
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_RIGHT if down else 0
		Input.parse_input_event(e)
