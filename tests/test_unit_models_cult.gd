extends RefCounted
## The Cult's 14 models (phase 7 Task 13c), a fixed list (written before Task 13d put the keys in GameData.UNITS).
## Each has assets/models/<key>.glb and <key>_ss.glb (one mesh, one surface) standing on y = 0.

const CULT := [
	"zealot", "flagellant", "ashguard", "pyre_warden", "slinger", "penitent_xbow", "pyre_priest", "veiled_seer",
	"ember_mother", "fiend_caller", "horror_binder", "ash_fiend", "bound_horror", "martyr_ram",
]


func _mesh_of(key: String) -> MeshInstance3D:
	var path := "res://assets/models/%s_ss.glb" % key
	if not ResourceLoader.exists(path):
		return null
	var root: Node = (load(path) as PackedScene).instantiate()
	var stack: Array[Node] = [root]
	var found: MeshInstance3D = null
	while not stack.is_empty() and found == null:
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			found = c
		stack.append_array(c.get_children())
	if found != null:
		found.get_parent().remove_child(found)
	root.free()
	return found


func test_cult_models_exist_with_one_surface():
	for key in CULT:
		T.ok(ResourceLoader.exists("res://assets/models/%s.glb" % key), key + ".glb")
		var mi := _mesh_of(key)
		T.ok(mi != null, "%s_ss.glb has a mesh" % key)
		if mi != null:
			T.eq(mi.mesh.get_surface_count(), 1, "%s_ss.glb is one surface" % key)
			mi.free()


func test_cult_models_stand_on_the_ground_and_have_a_size():
	for key in CULT:
		var mi := _mesh_of(key)
		if mi == null:
			continue
		var box := mi.mesh.get_aabb()
		T.near(box.position.y, 0.0, 0.01, "%s stands on y = 0" % key)
		T.ok(box.size.y > 1.3 and box.size.y < 4.2, "%s is %.2f m high" % [key, box.size.y])
		mi.free()
