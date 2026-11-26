extends RefCounted
## Every troop has its model: assets/models/<key>_ss.glb, one mesh with one surface (what UnitRenderer draws).
## Phase 7 Tasks 7 and 8 check the Humans' and the Dead's new keys of Rulings 8 and 9 by list; Task 6 adds them to
## GameData.UNITS (the lists then only have to stay a subset of it). The new buildings have their town pictures.

const HUMANS_NEW := [
	"swordsman", "halberdier", "crossbowman", "longbowman", "outrider", "knight", "lamp_sister", "chaplain", "ram",
]
const DEAD_NEW := ["ossuary_guard", "gravebow", "barrow_rider", "corpse_candle", "rot_cantor", "gravedigger"]
const NEW := HUMANS_NEW + DEAD_NEW
const BUILDING_PICTURES := [
	"sanctum_0", "sanctum_1", "sanctum_2", "workshop_0", "workshop_1", "workshop_2", "barracks_3",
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
		found.get_parent().remove_child(found) # keep the mesh alive, drop the rest of the scene
	root.free()
	return found


func test_new_types_have_single_surface_models():
	for key in NEW:
		var mi := _mesh_of(key)
		T.ok(mi != null, "%s_ss.glb has a mesh" % key)
		if mi != null:
			T.eq(mi.mesh.get_surface_count(), 1, "%s_ss.glb is one surface" % key)
			mi.free()


func test_models_stand_on_the_ground_and_are_human_sized():
	for key in NEW:
		var mi := _mesh_of(key)
		if mi == null:
			continue
		var box := mi.mesh.get_aabb()
		T.near(box.position.y, 0.0, 0.01, "%s stands on y = 0" % key)
		T.ok(box.size.y > 1.5 and box.size.y < 4.0, "%s is %.2f m high" % [key, box.size.y])
		mi.free()


func test_every_unit_key_has_a_model():
	for key in GameData.UNITS:
		if GameData.UNITS[key].get("structure", false):
			continue
		T.ok(ResourceLoader.exists("res://assets/models/%s_ss.glb" % key), "%s has its _ss.glb" % key)


func test_new_types_have_the_plain_model_too():
	for key in NEW:
		T.ok(ResourceLoader.exists("res://assets/models/%s.glb" % key), "%s.glb" % key)


func test_new_building_pictures_exist():
	for n in BUILDING_PICTURES:
		T.ok(ResourceLoader.exists("res://assets/ui/buildings/%s.png" % n), "picture %s" % n)
