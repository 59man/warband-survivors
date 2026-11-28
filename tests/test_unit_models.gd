extends RefCounted
## Every troop has its model: assets/models/<key>_ss.glb, one mesh with one surface (what UnitRenderer draws).
## Phase 7 Task 6 switched the checks from a fixed list of new keys to every non-structure key of GameData.UNITS (the
## rosters of Rulings 8 and 9 are in it now), so a type added later is checked too. The new buildings have their town pictures.

## Troop keys: everything in GameData.UNITS that is not a structure (the gate and the towers have no model of their own).
static func troop_keys() -> Array[String]:
	var out: Array[String] = []
	for k: String in GameData.UNITS:
		if not GameData.UNITS[k].get("structure", false):
			out.append(k)
	return out


const MUST_HAVE := [
	"swordsman", "halberdier", "crossbowman", "longbowman", "outrider", "knight", "lamp_sister", "chaplain", "ram",
	"ossuary_guard", "gravebow", "barrow_rider", "corpse_candle", "rot_cantor", "gravedigger",
]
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
	for key in troop_keys():
		var mi := _mesh_of(key)
		T.ok(mi != null, "%s_ss.glb has a mesh" % key)
		if mi != null:
			T.eq(mi.mesh.get_surface_count(), 1, "%s_ss.glb is one surface" % key)
			mi.free()


func test_models_stand_on_the_ground_and_are_human_sized():
	for key in MUST_HAVE: # the new types; the Captain on his horse (4.3 m) and the hunched Ghoul (1.2 m) are older art
		var mi := _mesh_of(key)
		if mi == null:
			continue
		var box := mi.mesh.get_aabb()
		T.near(box.position.y, 0.0, 0.01, "%s stands on y = 0" % key)
		T.ok(box.size.y > 1.5 and box.size.y < 4.0, "%s is %.2f m high" % [key, box.size.y])
		mi.free()


func test_the_new_types_are_in_the_roster():
	for key in MUST_HAVE:
		T.ok(GameData.UNITS.has(key), key + " is in GameData.UNITS")


func test_every_unit_key_has_a_model():
	for key in GameData.UNITS:
		if GameData.UNITS[key].get("structure", false):
			continue
		T.ok(ResourceLoader.exists("res://assets/models/%s_ss.glb" % key), "%s has its _ss.glb" % key)


func test_new_types_have_the_plain_model_too():
	for key in troop_keys():
		T.ok(ResourceLoader.exists("res://assets/models/%s.glb" % key), "%s.glb" % key)


func test_new_building_pictures_exist():
	for n in BUILDING_PICTURES:
		T.ok(ResourceLoader.exists("res://assets/ui/buildings/%s.png" % n), "picture %s" % n)


## The Beasts' ten models (phase 7 Task 13b); their data blocks come with Task 13, so this is a fixed list, not GameData.UNITS.
const BEASTS := [
	"brute", "gorehorn", "bramblehide", "colossus", "centaur", "centaur_lancer", "centaur_bow", "stampede_lord", "war_hound",
	"horn_caller",
]


func test_beasts_models_exist():
	for key in BEASTS:
		T.ok(ResourceLoader.exists("res://assets/models/%s.glb" % key), "%s.glb" % key)
		var mi := _mesh_of(key)
		T.ok(mi != null, "%s_ss.glb has a mesh" % key)
		if mi != null:
			T.eq(mi.mesh.get_surface_count(), 1, "%s_ss.glb is one surface" % key)
			var box := mi.mesh.get_aabb()
			T.near(box.position.y, 0.0, 0.01, "%s stands on y = 0" % key)
			T.ok(box.size.y > 1.0 and box.size.y < 7.0, "%s is %.2f m high" % [key, box.size.y])
			mi.free()
