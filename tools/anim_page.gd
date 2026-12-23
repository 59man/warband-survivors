extends SceneTree
## Every clip of GameData.ANIM as moving pictures for a page (tools/anim_page.sh cuts the sheets up and writes the page): all clips
## in one grid, one picture of the whole sheet per frame, drawn by the game's own shader and models.
## xvfb-run -a -s "-screen 0 1920x1680x24" godot --path . --resolution 1920x1680 -s tools/anim_page.gd -- --out=DIR [--speed=0.5]
## Writes DIR/f_000.png ... and DIR/cells.txt (clip, rig, troop, length in s, frames, x, y; tab separated).

const FPS := 20
const COLS := 8
const CELL := Vector2i(240, 240) # px
const WORLD := 4.0 # metres a cell is wide and high; a bigger model is drawn smaller
const REST := 0.4 # s a blow waits before it comes round again
const SHOWN_BY := { man = "swordsman", mount = "knight", rider = "squire", beast = "war_hound", giant = "colossus", engine = "mangonel" }
const SHOWN_BY_CLIP := { switch = "archer", rider_switch = "centaur_bow", engine_push = "ram" }


func _initialize() -> void:
	_run.call_deferred()


## The troop that shows clip `clip`: one whose own blow it is, else the usual one of its rig.
func _troop(clip: String) -> String:
	if SHOWN_BY_CLIP.has(clip):
		return SHOWN_BY_CLIP[clip]
	var rig: String = GameData.ANIM[clip].rig
	for key: String in [SHOWN_BY[rig]] + GameData.UNITS.keys():
		if GameData.UNITS[key].get("cls", "") != "hero" and GameData.rig_of(key) == rig:
			var c := GameData.clip_for(rig, GameData.attack_clip_of(key))
			if c == clip or (c != "" and GameData.ANIM[c].get("alts", []).has(clip)):
				return key
	return SHOWN_BY[rig]


func _run() -> void:
	var args := { out = "build/animations", speed = "1" }
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1]
	var speed := float(args.speed)
	var renderer := UnitRenderer.new()
	root.add_child(renderer)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/team_colour_mm.gdshader")
	mat.set_shader_parameter("clip_tex", renderer.anim_tables().texture)
	mat.set_shader_parameter("side_color", Color("#3f6fc4"))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = WORLD * root.size.y / CELL.y
	cam.far = 200.0
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 12, 60), Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8d9182")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var list := FileAccess.open(args.out + "/cells.txt", FileAccess.WRITE)
	var shown: Array[MultiMesh] = []
	var frames := 0
	var i := 0
	for clip: String in GameData.ANIM:
		var a: Dictionary = GameData.ANIM[clip]
		var key := _troop(clip)
		var mesh: Mesh = load("res://assets/models/%s_ss.glb" % GameData.model_of(key)).instantiate().find_children("*", "MeshInstance3D", true, false)[0].mesh
		var box := mesh.get_aabb()
		var small := minf(1.0, WORLD * 0.62 / maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.8))
		var px := Vector2i(i % COLS, i / COLS) * CELL
		var mid := (Vector2(px) + Vector2(CELL) * Vector2(0.5, 0.88) - Vector2(root.size) / 2.0) * WORLD / CELL.y
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = 1
		var turned := Basis(Vector3.UP, deg_to_rad(65)).scaled(Vector3.ONE * small)
		var middle := turned * (box.get_center() * Vector3(1, 0, 1))
		mm.set_instance_transform(0, Transform3D(turned, cam.basis * Vector3(mid.x, -mid.y, 0) - Vector3(middle.x, 0, 0)))
		mm.set_instance_color(0, Color.WHITE)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		node.custom_aabb = AABB(Vector3.ONE * -500, Vector3.ONE * 1000)
		root.add_child(node)
		shown.append(mm)
		var n := ceili((a.length + (0.0 if a.loop else REST)) / speed * FPS)
		frames = maxi(frames, n)
		list.store_line("\t".join([clip, a.rig, GameData.UNITS[key].name, str(a.length), str(n), str(px.x), str(px.y)]))
		i += 1
	list.close()
	assert(ceili(float(i) / COLS) * CELL.y <= root.size.y, "more clips than the window holds: raise its height")
	for f in frames:
		i = 0
		for clip: String in GameData.ANIM:
			shown[i].set_instance_custom_data(0, Color(0, 2, GameData.ANIM[clip].id, float(f) / FPS * speed))
			i += 1
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/f_%03d.png" % [args.out, f])
	print("ANIM_PAGE clips=%d frames=%d" % [shown.size(), frames])
	quit()
