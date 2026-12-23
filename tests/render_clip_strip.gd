extends SceneTree
## Film strips of animation clips: one row per "troop:clip", eight moments of it from left to right, drawn by the game's own
## shader. Look at them after changing GameData.ANIM or view/unit_anim.gdshaderinc:
##   xvfb-run -a -s "-screen 0 1600x1200x24" godot --path . --resolution 1600x1200 -s tests/render_clip_strip.gd -- \
##     --out=build/shots/clips.png --rows=swordsman:strike,archer:strike:armed [--turn=-50 (degrees the camera goes round)]

const COLS := 8


func _initialize() -> void:
	var args := { out = "build/shots/clips.png", rows = "swordsman:strike", turn = "-50" }
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1]
	var rows: PackedStringArray = args.rows.split(",")
	var world := Node3D.new()
	root.add_child(world)
	var renderer := UnitRenderer.new()
	world.add_child(renderer)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/team_colour_mm.gdshader")
	mat.set_shader_parameter("clip_tex", renderer.anim_tables().texture)
	mat.set_shader_parameter("side_color", Color("#3f6fc4"))
	var turn := deg_to_rad(float(args.turn))
	var view := Basis(Vector3.UP, turn)
	var top := 0.0
	var width := 0.0
	var at := 0.0
	for r in rows.size():
		var key := rows[r].get_slice(":", 0)
		var a: Dictionary = GameData.ANIM[rows[r].get_slice(":", 1)]
		var mesh: Mesh = load("res://assets/models/%s_ss.glb" % GameData.model_of(key)).instantiate().find_children("*", "MeshInstance3D", true, false)[0].mesh
		var box := mesh.get_aabb()
		var step := maxf(maxf(box.size.x, box.size.z) * 0.95, 2.2)
		width = maxf(width, step * COLS)
		at += maxf(box.size.y * 1.25, 2.9)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = COLS
		for i in COLS:
			mm.set_instance_transform(i, Transform3D(Basis(), view * Vector3((i - (COLS - 1) / 2.0) * step, -at, 0)))
			mm.set_instance_color(i, Color.WHITE)
			var t: float = a.length * i / (COLS if a.loop else COLS - 1.0)
			mm.set_instance_custom_data(i, Color(0, 2, -a.id if rows[r].get_slice(":", 2) == "armed" else a.id, t))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		node.custom_aabb = AABB(Vector3.ONE * -500, Vector3.ONE * 1000)
		world.add_child(node)
		top = at
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var aspect := root.size.x / float(root.size.y)
	cam.size = maxf(top + 1.5, width / aspect)
	world.add_child(cam)
	cam.far = 200.0
	cam.look_at_from_position(view * Vector3(0, -top / 2.0 + 0.9, 60) + Vector3(0, 12, 0), Vector3(0, -top / 2.0 + 0.9, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, turn + 0.7, 0)
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8d9182")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	world.add_child(env)
	for f in 6:
		await process_frame
	root.get_texture().get_image().save_png(args.out)
	print("CLIPS ", args.out)
	quit()
