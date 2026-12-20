extends SceneTree
## Unit pictures for the cards (phase 9 Task 5): one 256x256 transparent PNG per GameData.UNITS key that is not a structure,
## from the model of GameData.model_of(key): head and chest of an upright figure, the whole body of a low or wide one
## (a hound, a ram, a catapult). Writes res://assets/ui/portraits/<key>.png; then `godot --headless --path . --import`.
## xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tools/make_portraits.gd [-- --only=a,b]

const OUT := "res://assets/ui/portraits"
const PX := 256
const UPPER := 0.55 # the top share of an upright figure's height that the crop frames
const TOP := 0.88 # the quantile of height taken as the head top (a banner or spear tip is above it)
const UPRIGHT := 0.9 # height over the larger footprint side from which a model counts as upright

var _only := PackedStringArray()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(PX, PX)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.72, 0.68)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var dir := Vector3(0.5, 0.3, 0.8).normalized() # three quarters from the front, a little above
	var done := 0
	for key: String in GameData.UNITS:
		if GameData.UNITS[key].cls == "structure" or (not _only.is_empty() and not _only.has(key)):
			continue
		var path := "res://assets/models/%s.glb" % GameData.model_of(key)
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("no model " + path)
			continue
		var m := scene.instantiate() as Node3D
		vp.add_child(m)
		var v := _verts(m)
		var lo := Vector3(_pct(v, 0, 0.08), _pct(v, 1, 0.0), _pct(v, 2, 0.08)) # props (spear, staff, banner) reach past the body
		var hi := Vector3(_pct(v, 0, 0.92), _pct(v, 1, TOP), _pct(v, 2, 0.92))
		var size3 := hi - lo
		var foot := maxf(size3.x, size3.z)
		var upright := size3.y >= UPRIGHT * foot
		var frame_h := size3.y * UPPER if upright else maxf(size3.y, foot) * 1.05
		var centre := (lo + hi) * 0.5
		if upright: # the middle of the vertices in the band, so a staff to one side does not pull the frame off the head
			var band := PackedVector3Array()
			for p in v:
				if p.y >= hi.y - frame_h:
					band.append(p)
			centre = Vector3(_pct(band, 0, 0.5), hi.y - frame_h * 0.42, _pct(band, 2, 0.5))
		cam.size = frame_h * 1.2
		cam.look_at_from_position(centre + dir * size3.length() * 3.0, centre)
		cam.near = 0.05
		cam.far = size3.length() * 8.0
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT, key]))
		print("PORTRAIT ", key, " upright=", upright)
		done += 1
		m.queue_free()
		await process_frame
	print("PORTRAITS written=", done)
	quit()


## Every vertex of the model's meshes in world space.
func _verts(n: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			for p: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				out.append(mi.global_transform * p)
	return out


## The `q` quantile (0..1) of axis `axis` over `v`.
func _pct(v: PackedVector3Array, axis: int, q: float) -> float:
	var a := PackedFloat32Array()
	for p in v:
		a.append(p[axis])
	a.sort()
	return a[int(q * (a.size() - 1))]
