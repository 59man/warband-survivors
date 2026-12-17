extends SceneTree
## Mockup aid: one portrait PNG per unit model (3/4 view, transparent), for tools/mockups/ui_overhaul.py.
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tools/mockups/model_portraits.gd -- --keys=a,b --out=build/shots/ui_mock/portraits

var _keys: PackedStringArray = []
var _out := "build/shots/ui_mock/portraits"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--keys="):
			_keys = a.substr(7).split(",")
		elif a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 320)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.72, 0.68)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	for k in _keys:
		var scene: PackedScene = load("res://assets/models/%s.glb" % k)
		if scene == null:
			push_error("no model " + k)
			continue
		var m := scene.instantiate() as Node3D
		vp.add_child(m)
		var box := _bounds(m)
		var c := box.get_center()
		var r := box.size.length() * 0.5
		var eye := c + Vector3(0.6, 0.35, 0.8).normalized() * r * 3.6
		cam.look_at_from_position(eye, c + Vector3(0, r * 0.12, 0))
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s.png" % [_out, k])
		print("PORTRAIT ", k)
		m.queue_free()
		await process_frame
	quit()


func _bounds(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
