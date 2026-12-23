extends RefCounted
## Camera rig maths + ground picking. Needs a viewport, so run.gd gives us the tree.

var tree: SceneTree
var rig: CameraRig
var vp: SubViewport # exact-size viewport: the root window is stretched by project settings


func needs_tree() -> bool:
	return true


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)
	rig = CameraRig.new()
	vp.add_child(rig)


func teardown() -> void:
	vp.free()


func settle() -> void:
	pass # rig applies its transform on every change, no frames needed


func set_viewport_size(size: Vector2i) -> void:
	vp.size = size
	T.eq(
		Vector2i(rig.camera.get_viewport().get_visible_rect().size),
		size,
		"viewport really resized",
	)


func screen_of(p: Vector2) -> Vector2:
	return rig.camera.unproject_position(Vector3(p.x, 0, p.y))


func test_centre_point_is_focus():
	rig.focus = Vector2(80, 50)
	settle()
	T.ok(rig.centre_point().distance_to(Vector2(80, 50)) < 0.2, "centre ray hits focus")


func test_centre_point_at_other_window_sizes():
	for size in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(800, 600)]:
		set_viewport_size(size)
		rig.focus = Vector2(30, 70)
		rig.yaw = 1.1
		settle()
		T.ok(rig.centre_point().distance_to(Vector2(30, 70)) < 0.2, str(size))


func test_ground_point_round_trip(): # project a known ground point to the screen and back
	var checked := 0
	for size in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(800, 600)]:
		set_viewport_size(size)
		for yaw in [0.0, 1.1, PI / 2]:
			for p in [Vector2(20, 20), Vector2(140, 80), Vector2(90, 40)]:
				rig.focus = Vector2(80, 50)
				rig.yaw = yaw
				var s := screen_of(p)
				if not Rect2(Vector2.ZERO, Vector2(size)).has_point(s):
					continue # off screen at this yaw: picking is not meaningful
				checked += 1
				T.ok(
					rig.ground_point(s).distance_to(p) < 0.2,
					"round trip %s yaw %s %s" % [size, yaw, p],
				)
	T.ok(checked >= 12, "enough on-screen cases (%d)" % checked)


func test_pan_is_view_relative():
	rig.yaw = PI / 2
	var before: Vector2 = rig.focus
	rig.pan(Vector2.UP, 1.0)
	T.ok(absf((rig.focus - before).angle_to(Vector2.UP.rotated(-rig.yaw))) < 0.05, "forward follows yaw")


func test_focus_stays_in_bounds():
	for i in 200:
		rig.pan(Vector2.LEFT, 0.5)
	T.ok(rig.bounds.has_point(rig.focus), "clamped left")
	for i in 200:
		rig.pan(Vector2.RIGHT, 0.5)
	T.ok(rig.bounds.has_point(rig.focus), "clamped right")
	for i in 200:
		rig.pan(Vector2.DOWN, 0.5)
	T.ok(rig.bounds.has_point(rig.focus), "clamped down")
	for i in 200:
		rig.pan(Vector2.UP, 0.5)
	T.ok(rig.bounds.has_point(rig.focus), "clamped up")


func test_bounds_setter_reclamps_focus():
	rig.focus = Vector2(150, 90)
	rig.bounds = Rect2(0, 0, 50, 50)
	T.ok(rig.bounds.has_point(rig.focus), "focus re-clamped")


func test_zoom_limits():
	rig.zoom_by(-1000)
	T.near(rig.distance, 10.0, 0.01, "min")
	rig.zoom_by(1000)
	T.near(rig.distance, CameraRig.MAX_DISTANCE, 0.01, "max")


func test_forward_is_away_from_camera():
	rig.yaw = 0.7
	var f := Vector2.UP.rotated(-rig.yaw)
	var cam := Vector2(rig.camera.global_position.x, rig.camera.global_position.z)
	T.ok((rig.focus - cam).normalized().distance_to(f) < 0.01, "camera looks along pan-forward")


func test_follow_eases_and_clamps():
	rig.focus = Vector2(10, 10)
	rig.follow(Vector2(500, 10), 10.0)
	T.ok(rig.focus.x > 100 and rig.bounds.has_point(rig.focus), "eases toward point, clamped")


func test_follow_is_gradual():
	rig.focus = Vector2(10, 10)
	rig.follow(Vector2(110, 10), 0.05)
	T.ok(rig.focus.x > 10.0 and rig.focus.x < 110.0, "strictly between start and target")


## Zoomed in the camera comes down and its lens narrows, and even the top corners of the screen still look at the ground.
func test_the_close_view_is_lower_and_every_ray_meets_the_ground() -> void:
	var rig := CameraRig.new()
	vp.add_child(rig)
	for d: float in [CameraRig.MIN_DISTANCE, 20.0, 35.0, 50.0, CameraRig.FAR_VIEW, CameraRig.MAX_DISTANCE]:
		rig.distance = d
		var up := -rig.camera.project_ray_normal(Vector2.ZERO).y
		T.ok(up > 0.05, "at %.0f m the top corner looks down: %.3f" % [d, up])
	T.near(-rig.camera.rotation_degrees.x, rig.pitch_deg, 0.01, "far away: the old pitch")
	T.near(rig.camera.fov, CameraRig.FAR_FOV, 0.01, "and lens")
	rig.distance = CameraRig.MIN_DISTANCE
	T.near(-rig.camera.rotation_degrees.x, CameraRig.CLOSE_PITCH, 0.01, "close: low")
	T.near(rig.camera.fov, CameraRig.CLOSE_FOV, 0.01, "and narrow")
	rig.close_view = false
	rig.distance = 20.0
	T.near(-rig.camera.rotation_degrees.x, rig.pitch_deg, 0.01, "switched off: always the same")

