extends Node3D
# THROWAWAY (deleted in Task 11). 400 units on 160 x 100 m, drawn by approach A, B or C, for N seconds.
# Run: godot --rendering-method gl_compatibility --path . res://spikes/perf3d/perf.tscn -- --approach=B --seconds=20
# Optional: --shot=/tmp/x.png saves one picture after 1.5 s.

const MIX := "ALBEDO = mix(COLOR.rgb, %s, COLOR.a); ROUGHNESS = 0.9;"
const SHADER_B := "shader_type spatial;\nuniform vec3 side_color : source_color;\nvoid fragment() { " + MIX % "side_color" + " }"
const SHADER_C := "shader_type spatial;\nvarying flat vec3 side;\nvoid vertex() { side = INSTANCE_CUSTOM.rgb; }\nvoid fragment() { " + MIX % "side" + " }"
const SIDE_COLORS := [Color("#27365a"), Color("#62191a")]
const COUNTS := { "swarm": 300, "spearman": 40, "archer": 30, "rider": 20, "charger": 10 }
const SIDE_OF := { "swarm": 1, "charger": 1 } # the rest are side 0

var approach := "A"
var seconds := 20.0
var shot := ""
var requested := "" # renderer perf.sh asked for (--renderer=); a different actual one marks the run failed
var last_us := 0
var units: Array = [] # {key, node/index, center, r, phase, w, side}
var multis := { } # MultiMesh -> its PackedFloat32Array buffer (approach C)
var times: Array[float] = []
var elapsed := 0.0
var warmup := 2.0
var shot_done := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--approach="):
			approach = a.get_slice("=", 1)
		elif a.begins_with("--seconds="):
			seconds = float(a.get_slice("=", 1))
		elif a.begins_with("--renderer="):
			requested = a.get_slice("=", 1)
		elif a.begins_with("--shot="):
			shot = a.get_slice("=", 1)
	warmup = 2.0 if seconds >= 4.0 else 0.5
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_viewport().mesh_lod_threshold = 0.0 # LOD off for all approaches (MultiMesh LOD parity not confirmed)
	_build_world()
	_build_units()


func _build_world() -> void:
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.rotation_degrees = Vector3(-55, 0, 0)
	cam.position = Vector3(0, 92, 64)
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 200.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 100)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#3a4a2a")
	ground.material_override = gm
	add_child(ground)


func _mesh_of(key: String) -> Mesh:
	var n: Node = (load("res://assets/models/%s_ss.glb" % key) as PackedScene).instantiate()
	var found: Mesh = null
	var stack: Array = [n]
	while stack and not found:
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			found = c.mesh
		stack.append_array(c.get_children())
	n.free()
	return found


func _shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _build_units() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mats: Array = []
	if approach == "B":
		for c in SIDE_COLORS:
			var m := _shader_mat(SHADER_B)
			m.set_shader_parameter("side_color", c)
			mats.append(m)
	var c_mat := _shader_mat(SHADER_C) if approach == "C" else null
	for key: String in COUNTS:
		var side: int = SIDE_OF.get(key, 0)
		var mesh: Mesh = _mesh_of(key) if approach != "A" else null
		var mm: MultiMesh = null
		var buf: PackedFloat32Array
		if approach == "C":
			mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true # without it the instance colour reads 0 and multiplies the vertex colour to black
			mm.use_custom_data = true
			mm.mesh = mesh
			mm.instance_count = COUNTS[key]
			buf = PackedFloat32Array()
			buf.resize(COUNTS[key] * 20) # per instance: 12 transform, 4 colour, 4 custom
			multis[mm] = buf
			mm.custom_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 20, 200))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = c_mat
			add_child(mmi)
		for i in COUNTS[key]:
			# side 0 on the left half, side 1 on the right half
			var cx := rng.randf_range(-70, -6) if side == 0 else rng.randf_range(6, 70)
			var u := {
				"center": Vector3(cx, 0, rng.randf_range(-42, 42)),
				"r": rng.randf_range(1, 2),
				"phase": rng.randf() * TAU,
				"w": rng.randf_range(0.8, 1.6),
				"mm": mm,
				"i": i,
				"buf": buf,
			}
			if approach == "C":
				var c: Color = SIDE_COLORS[side] # sRGB as is: in Compatibility this renders the same as B's source_color uniform (linear values came out too dark)
				buf[i * 20 + 12] = 1.0
				buf[i * 20 + 13] = 1.0
				buf[i * 20 + 14] = 1.0
				buf[i * 20 + 15] = 1.0 # white instance colour
				buf[i * 20 + 16] = c.r
				buf[i * 20 + 17] = c.g
				buf[i * 20 + 18] = c.b
			else:
				var node: Node3D
				if approach == "A":
					node = (load("res://assets/models/%s.glb" % key) as PackedScene).instantiate()
				else:
					var mi := MeshInstance3D.new()
					mi.mesh = mesh
					mi.material_override = mats[side]
					node = mi
				add_child(node)
				u["node"] = node
			units.append(u)


func _move(t: float) -> void:
	for u in units:
		var a: float = u.phase + u.w * t
		var pos: Vector3 = u.center + Vector3(cos(a), 0.1 * sin(a * 5.0), sin(a)) * Vector3(
			u.r,
			1,
			u.r,
		)
		# travel direction is (-sin a, cos a); the model faces +Z
		var tr := Transform3D(Basis(Vector3.UP, atan2(-sin(a), cos(a))), pos)
		if u.mm:
			var b: PackedFloat32Array = u.buf
			var o: int = u.i * 20
			var m := tr.basis
			b[o] = m.x.x
			b[o + 1] = m.y.x
			b[o + 2] = m.z.x
			b[o + 3] = pos.x
			b[o + 4] = m.x.y
			b[o + 5] = m.y.y
			b[o + 6] = m.z.y
			b[o + 7] = pos.y
			b[o + 8] = m.x.z
			b[o + 9] = m.y.z
			b[o + 10] = m.z.z
			b[o + 11] = pos.z
		else:
			u.node.transform = tr
	for mm: MultiMesh in multis:
		mm.buffer = multis[mm]


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var delta := (now - last_us) / 1e6 if last_us > 0 else 0.0
	last_us = now
	if delta == 0.0:
		return
	elapsed += delta
	_move(elapsed)
	if shot != "" and not shot_done and elapsed > 1.5:
		shot_done = true
		get_viewport().get_texture().get_image().save_png(shot)
	if elapsed >= warmup:
		times.append(delta)
	if elapsed >= seconds + warmup:
		_finish()


func _finish() -> void:
	set_process(false)
	var sorted := times.duplicate()
	sorted.sort()
	var total := 0.0
	for x in times:
		total += x
	var n := times.size()
	var p99: float = sorted[mini(int(ceil(0.99 * n)) - 1, n - 1)]
	var renderer := RenderingServer.get_current_rendering_method()
	var text := ""
	if requested != "" and renderer != requested:
		text = "approach=%s\nFAILED: requested renderer %s but the engine used %s\n" % [
			approach,
			requested,
			renderer,
		]
		renderer = requested
	else:
		text = _numbers(renderer, n, total, p99)
	print(text)
	DirAccess.make_dir_recursive_absolute("res://build/perf")
	var f := FileAccess.open("res://build/perf/%s_%s.txt" % [approach, renderer], FileAccess.WRITE)
	f.store_string(text)
	f.close()
	get_tree().quit()


func _numbers(renderer: String, n: int, total: float, p99: float) -> String:
	return "approach=%s\nrenderer=%s\nadapter=%s\nwindow=%s\nunits=%d\nframes=%d\nseconds_measured=%.1f\navg_fps=%.1f\navg_frame_ms=%.2f\np99_frame_ms=%.2f\nlow1pct_fps=%.1f\n" % [
		approach,
		renderer,
		RenderingServer.get_video_adapter_name(),
		get_window().size,
		units.size(),
		n,
		total,
		n / total,
		1000.0 * total / n,
		1000.0 * p99,
		1.0 / p99,
	]
