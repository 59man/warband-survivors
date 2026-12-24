extends RefCounted
## Task 6: the battle minimap (ui/minimap.gd, Task 3 reused). Marks for both sides' bands, the view polygon from the
## camera, and jump moving the camera's focus.

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(200, 200)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func test_marks_both_sides_view_polygon_and_jump() -> void:
	var mm := Minimap.new()
	vp.add_child(mm)
	mm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var world := Rect2(0, 0, 160, 100)
	mm.set_world(world)
	# both sides' bands as marks
	mm.set_marks([
		{ pos = Vector2(30, 40), colour = Color("#3f5f9e"), size = 5.0 },
		{ pos = Vector2(130, 60), colour = Color("#a63a34"), size = 5.0 },
	])
	var camera := CameraRig.new()
	vp.add_child(camera)
	camera.bounds = world
	await tree.process_frame # CameraRig._ready: its camera is live in the viewport
	# the view polygon from the camera: its four corners on the ground
	mm.set_view(camera.view_corners())
	# start the camera somewhere else so a jump is measurable
	camera.focus = Vector2(10.0, 20.0)
	mm.jump.connect(func(p: Vector2) -> void: camera.focus = p)
	# click the image centre -> the arena centre
	var centre := mm.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = centre
	down.pressed = true
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = centre
	up.pressed = false
	mm._gui_input(down)
	mm._gui_input(up)
	T.near(camera.focus.x, 80.0, 0.5, "jump is the world point under the pointer")
	T.near(camera.focus.y, 50.0, 0.5, "jump is the world point under the pointer")


## PLAY-15: dragging with the button down keeps jumping; the ground picture draws terrain and the river.
func test_drag_pans_and_the_ground_shows_terrain() -> void:
	var mm := Minimap.new()
	vp.add_child(mm)
	mm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mm.set_world(Rect2(0, 0, 160, 100))
	var jumps: Array[Vector2] = []
	mm.jump.connect(func(p: Vector2) -> void: jumps.append(p))
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(100, 100)
	mm._gui_input(press)
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = Vector2(110, 100)
	mm._gui_input(move)
	T.eq(jumps.size(), 2, "the press and the drag both jump")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	mm._gui_input(up)
	mm._gui_input(move)
	T.eq(jumps.size(), 2, "after the release a move does nothing")


## Playtest round 2 (2026-12): y ran up the minimap and down the field, so it showed the battle as a mirror does.
func test_the_minimap_is_no_mirror_image() -> void:
	var mm := Minimap.new()
	vp.add_child(mm)
	mm.size = Vector2(200, 200)
	mm.set_world(Rect2(0, 0, 160, 100))
	var rig := CameraRig.new()
	vp.add_child(rig)
	rig.bounds = Rect2(0, 0, 160, 100)
	rig.focus = Vector2(80, 50)
	await tree.process_frame
	await tree.process_frame
	var turns: Array[float] = []
	for to_px: Callable in [func(p: Vector2) -> Vector2: return rig.camera.unproject_position(Vector3(p.x, 0, p.y)), mm._to_local]:
		var o: Vector2 = to_px.call(Vector2(80, 50))
		turns.append(signf((to_px.call(Vector2(90, 50)) - o).cross(to_px.call(Vector2(80, 60)) - o)))
	T.eq(turns[0], turns[1], "a turn to the right is one on the minimap too")


## The main square is marked on the field and the map (owner note 25): the ring is as wide as the ground that counts, the
## holder's flag sinks and the taker's rises with the clock, both sides in it flash it.
func test_the_square_shows_who_takes_the_town() -> void:
	var s := BattleSim.new(Presets.make("siege", 1))
	var v := BattleView.new()
	vp.add_child(v)
	v.setup(s, [Color.BLUE, Color.RED] as Array[Color])
	T.ok(v.square != null, "a siege has the mark")
	T.eq(v.square.ring.get_shader_parameter("radius"), s.keep.r, "as wide as the square that counts")
	T.ok(SquareMark.POLE > GameData.TOWER_HEIGHT + SquareMark.FLAG.y, "the flag shows over walls and towers")
	var top := v.square.flag.position.y
	s.keep_by = 0
	s.keep_hold = GameData.KEEP_TAKE_TIME * 0.4
	v.square.refresh(s, 100.0)
	T.ok(v.square.flag.position.y < top * 0.5, "the holder's flag sinks")
	T.eq(v.square._cloth.get_shader_parameter("colour"), Color.RED, "still his")
	s.keep_hold = GameData.KEEP_TAKE_TIME
	v.square.refresh(s, 100.0)
	T.near(v.square.flag.position.y, top, 0.01, "a flag flies at the top again")
	T.eq(v.square._cloth.get_shader_parameter("colour"), Color.BLUE, "the taker's")
	v.free()
