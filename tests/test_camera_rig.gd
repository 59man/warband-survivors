extends RefCounted
## Camera rig maths + ground picking. Needs a viewport, so run.gd gives us the tree.

var tree: SceneTree
var rig: CameraRig

func needs_tree() -> bool:
	return true

func setup() -> void:
	tree.root.size = Vector2i(1280, 800)
	rig = CameraRig.new()
	tree.root.add_child(rig)

func teardown() -> void:
	rig.free()

func settle() -> void:
	pass  # rig applies its transform on every change, no frames needed

func set_viewport_size(size: Vector2i) -> void:
	tree.root.size = size

func screen_of(p: Vector2) -> Vector2:
	return rig.camera.unproject_position(Vector3(p.x, 0, p.y))

func test_centre_point_is_focus():
	rig.focus = Vector2(80, 50); settle()
	T.ok(rig.centre_point().distance_to(Vector2(80, 50)) < 0.2, "centre ray hits focus")
func test_centre_point_at_other_window_sizes():
	for size in [Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(800, 600)]:
		set_viewport_size(size); rig.focus = Vector2(30, 70); rig.yaw = 1.1; settle()
		T.ok(rig.centre_point().distance_to(Vector2(30, 70)) < 0.2, str(size))
func test_ground_point_round_trip():       # project a known ground point to the screen and back
	var p := Vector2(90, 40)
	T.ok(rig.ground_point(screen_of(p)).distance_to(p) < 0.2, "round trip")
func test_pan_is_view_relative():
	rig.yaw = PI / 2; var before: Vector2 = rig.focus; rig.pan(Vector2.UP, 1.0)
	T.ok(absf((rig.focus - before).angle_to(Vector2.UP.rotated(-rig.yaw))) < 0.05, "forward follows yaw")
func test_focus_stays_in_bounds():
	for i in 200: rig.pan(Vector2.LEFT, 0.5)
	T.ok(rig.bounds.has_point(rig.focus), "clamped")
func test_zoom_limits():
	rig.zoom_by(-1000); T.near(rig.distance, 10.0, 0.01, "min")
	rig.zoom_by(1000); T.near(rig.distance, 70.0, 0.01, "max")
func test_forward_is_away_from_camera():
	rig.yaw = 0.7; var f := Vector2.UP.rotated(-rig.yaw)
	var cam := Vector2(rig.camera.global_position.x, rig.camera.global_position.z)
	T.ok((rig.focus - cam).normalized().distance_to(f) < 0.01, "camera looks along pan-forward")
func test_follow_eases_and_clamps():
	rig.focus = Vector2(10, 10); rig.follow(Vector2(500, 10), 10.0)
	T.ok(rig.focus.x > 100 and rig.focus.x <= 160.0, "eases toward point, clamped")
