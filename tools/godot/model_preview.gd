extends Node3D
# Standalone asset test: all unit models as built (back row), then the same models with the "team"
# surface overridden (front row: player units dark red, enemies deep blue). Prints facts per model.
# Run off-screen: xvfb-run -a -s "-screen 0 1280x800x24" godot --path . res://tools/godot/model_preview.tscn -- --out=/tmp/x.png

## QA-07: every unit of GameData.UNITS that has a model file, the structures (tower, gate, ...) left out.
static func _keys() -> Array[String]:
	var out: Array[String] = []
	for key: String in GameData.UNITS:
		if GameData.UNITS[key].cls != "structure" and ResourceLoader.exists("res://assets/models/%s.glb" % key):
			out.append(key)
	return out


var KEYS: Array[String] = _keys()
const ENEMIES := ["swarm", "charger", "shooter"]
const SPACING := 2.8


func _args() -> Dictionary:
	var d := { }
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			d[a.get_slice("=", 0).substr(2)] = a.get_slice("=", 1)
	return d


func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)


func _flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


# Returns [surface count, team surfaces found, AABB of the instance]
func _facts(root: Node3D) -> Array:
	var ms: Array = []
	_meshes(root, ms)
	var surfaces := 0
	var team := 0
	var box := AABB()
	var first := true
	for m: MeshInstance3D in ms:
		var bb: AABB = m.global_transform * m.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
		surfaces += m.mesh.get_surface_count()
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s)
			if mat and mat.resource_name == "team":
				team += 1
	return [ms.size(), surfaces, team, box.size]


func _recolour(root: Node3D, c: Color) -> int:
	var ms: Array = []
	_meshes(root, ms)
	var done := 0
	var mat := _flat_mat(c)
	for m: MeshInstance3D in ms:
		for s in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(s)
			if sm and sm.resource_name == "team":
				m.set_surface_override_material(s, mat)
				done += 1
	return done


func _ready() -> void:
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	ground.material_override = _flat_mat(Color(0.20, 0.16, 0.11))
	add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.40, 0.46)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.50, 0.58)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var width := SPACING * (KEYS.size() - 1)
	var i := 0
	for key in KEYS:
		var scene: PackedScene = load("res://assets/models/%s.glb" % key)
		if scene == null:
			print("MODEL ", key, " LOAD FAILED")
			i += 1
			continue
		var x := i * SPACING - width / 2.0
		# back row: as built
		var a: Node3D = scene.instantiate()
		a.position = Vector3(x, 0, -3.0)
		add_child(a)
		var f := _facts(a)
		# front row: team surface overridden
		var b: Node3D = scene.instantiate()
		b.position = Vector3(x, 0, 3.0)
		add_child(b)
		var recoloured := _recolour(
			b,
			Color(0.20, 0.30, 0.55) if key in ENEMIES else Color(0.45, 0.05, 0.05),
		)
		var sz: Vector3 = f[3]
		print(
			"MODEL %-9s meshinstances=%d surfaces=%d team_found=%s team_surfaces=%d recoloured=%d aabb=(%.2f, %.2f, %.2f)"
			% [key, f[0], f[1], str(f[2] > 0), f[2], recoloured, sz.x, sz.y, sz.z]
		)
		i += 1

	var cam := Camera3D.new()
	cam.fov = 32
	add_child(cam)
	var pitch := deg_to_rad(55.0)
	var dist := width * 1.3 + 3.0
	cam.position = Vector3(0, sin(pitch) * dist, cos(pitch) * dist)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	print("CAMERA pitch_deg=", -cam.rotation_degrees.x)

	for n in 8:
		await get_tree().process_frame
	var out: String = _args().get("out", "/tmp/model_preview.png")
	var err := get_viewport().get_texture().get_image().save_png(out)
	print("SAVED ", out, " err=", err)
	get_tree().quit()
