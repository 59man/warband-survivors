extends RefCounted
## Every troop has the model the game draws (assets/models/<key>_ss.glb, one mesh with a surface) and the new
## buildings have their town pictures. The Dead's new keys (phase 7, Ruling 9) are checked by list here.

const DEAD_NEW := ["ossuary_guard", "gravebow", "barrow_rider", "corpse_candle", "rot_cantor", "gravedigger"]
const DEAD_BUILDING_PICTURES := ["sanctum_0", "sanctum_1", "sanctum_2", "workshop_0", "workshop_1", "workshop_2", "barracks_3"]


func _mesh_height(key: String) -> float:
	var path := "res://assets/models/%s_ss.glb" % key
	T.ok(ResourceLoader.exists(path), "%s exists" % path)
	if not ResourceLoader.exists(path):
		return -1.0
	var root: Node = (load(path) as PackedScene).instantiate()
	var stack: Array[Node] = [root]
	var height := -1.0
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is MeshInstance3D and c.mesh != null:
			T.ok(c.mesh.get_surface_count() == 1, "%s: one surface" % key)
			height = maxf(height, c.mesh.get_aabb().size.y)
		stack.append_array(c.get_children())
	root.free()
	return height


func test_dead_models_exist() -> void:
	for k in DEAD_NEW:
		var h := _mesh_height(k)
		T.ok(h > 1.4 and h < 3.2, "%s: a person-sized model, %.2f m high" % [k, h])
		T.ok(ResourceLoader.exists("res://assets/models/%s.glb" % k), "%s: the plain model too" % k)


func test_dead_building_pictures_exist() -> void:
	for n in DEAD_BUILDING_PICTURES:
		T.ok(ResourceLoader.exists("res://assets/ui/buildings/%s.png" % n), "picture %s" % n)
