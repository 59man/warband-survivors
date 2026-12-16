extends RefCounted
## Every troop has its model: assets/models/<key>_ss.glb, one mesh with one surface (what UnitRenderer draws). A block's
## `model` names another key's model (a hero type until Task 6); the checks read GameData.model_of(key).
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
	"bone_spear", "deathless_guard", "bone_crossbow", "wight_archer", "doom_rider", # phase 8 Part 2 Task 3 (the hound and the catapult are not human-sized)
]
const BUILDING_PICTURES := [
	"sanctum_0", "sanctum_1", "sanctum_2", "workshop_0", "workshop_1", "workshop_2", "barracks_3",
]


func _mesh_of(key: String) -> MeshInstance3D:
	var path := "res://assets/models/%s_ss.glb" % GameData.model_of(key)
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
		T.ok(
			ResourceLoader.exists("res://assets/models/%s_ss.glb" % GameData.model_of(key)),
			"%s has its _ss.glb" % key,
		)


func test_new_types_have_the_plain_model_too():
	for key in troop_keys():
		T.ok(ResourceLoader.exists("res://assets/models/%s.glb" % GameData.model_of(key)), "%s.glb" % key)


func test_new_building_pictures_exist():
	for n in BUILDING_PICTURES:
		T.ok(ResourceLoader.exists("res://assets/ui/buildings/%s.png" % n), "picture %s" % n)


## The Beasts' fourteen models (phase 7 Task 13b, the rock thrower and three heroes phase 8 Part 3 Task 4), read from their
## GameData.UNITS blocks (Task 13).
func test_beasts_models_exist():
	var keys: Array[String] = []
	for key: String in GameData.UNITS:
		if GameData.UNITS[key].get("faction", "") == "beasts":
			keys.append(key)
	T.eq(keys.size(), 14, "fourteen Beasts types")
	for key in keys:
		T.ok(ResourceLoader.exists("res://assets/models/%s.glb" % key), "%s.glb" % key)
		var mi := _mesh_of(key)
		T.ok(mi != null, "%s_ss.glb has a mesh" % key)
		if mi != null:
			T.eq(mi.mesh.get_surface_count(), 1, "%s_ss.glb is one surface" % key)
			var box := mi.mesh.get_aabb()
			T.near(box.position.y, 0.0, 0.01, "%s stands on y = 0" % key)
			T.ok(box.size.y > 1.0 and box.size.y < 7.0, "%s is %.2f m high" % [key, box.size.y])
			mi.free()


## Phase E Task 10: variety inside a regiment. Troops with a human head have the plain model plus <key>_v1 and <key>_v2
## (tools/blender/units.py --variants 3); the Captain, engines and monsters keep one look.
const VARIED := [
	"recruit", "spearman", "hunter", "archer", "squire", "rider", "swordsman", "halberdier", "crossbowman", "longbowman",
	"outrider", "knight", "lamp_sister", "chaplain", "ossuary_guard", "gravebow", "barrow_rider", "zealot", "flagellant",
	"ashguard", "pyre_warden", "slinger", "penitent_xbow", "pyre_priest", "veiled_seer", "ember_mother", "horror_binder",
	"bone_spear", "deathless_guard", "bone_crossbow", "wight_archer", "doom_rider", # phase 8 Part 2 Task 3 (the hound and the catapult keep one look)
]


func test_every_troop_has_at_least_one_model_and_the_varied_ones_three():
	for key in troop_keys():
		var r := UnitRenderer.new()
		T.ok(r.variant_count(key) >= 1, "%s has >= 1 model" % key)
		T.eq(r.variant_count(key), 3 if key in VARIED else 1, "%s model count" % key)
		r.free()


func test_variants_are_one_surface_and_the_same_size_as_the_plain_model():
	for key in VARIED:
		var base := _mesh_of(key)
		for i in [1, 2]:
			var mi := _mesh_of("%s_v%d" % [key, i])
			T.ok(mi != null, "%s_v%d_ss.glb has a mesh" % [key, i])
			if mi == null:
				continue
			T.eq(mi.mesh.get_surface_count(), 1, "%s_v%d is one surface" % [key, i])
			var a := base.mesh.get_aabb()
			var b := mi.mesh.get_aabb()
			T.near(b.size.y, a.size.y, a.size.y * 0.1, "%s_v%d is as high as the plain one" % [key, i])
			T.near(b.position.y, 0.0, 0.01, "%s_v%d stands on y = 0" % [key, i])
			T.ok(mi.mesh.get_faces() != base.mesh.get_faces(), "%s_v%d differs from the plain model" % [key, i])
			mi.free()
		base.free()


## A regiment shows all its looks, by id % count, and the jitter stays small.
func test_a_regiment_draws_variants_by_id_and_small_jitter():
	var r := UnitRenderer.new()
	r.setup([Color.BLUE, Color.RED] as Array[Color])
	var us: Array[SimUnit] = []
	for i in 60:
		us.append(SimUnit.from_data("spearman", 0, Vector2(i, 0), i + 1))
	var hero := SimUnit.from_data("hero", 0, Vector2(0, 5), 99)
	us.append(hero)
	r.sync(us, 1.0, 0.016, 0.0)
	var meshes := { }
	var scales := { }
	var mats := { }
	for u in us:
		var n: MeshInstance3D = r.node_of(u.id)
		if u == hero:
			T.near(n.basis.get_scale().x, UnitRenderer.HERO_SCALE, 0.0001, "the Captain has no size jitter")
			continue
		meshes[n.mesh] = true
		scales[snappedf(n.basis.get_scale().x, 0.001)] = true
		mats[n.material_override] = true
		T.ok(absf(n.basis.get_scale().x - 1.0) <= UnitRenderer.SIZE_JITTER + 0.0001, "size jitter small")
		T.ok(n.mesh == r.node_of(((u.id - 1) % 3) + 1).mesh, "unit %d draws look %d" % [u.id, u.id % 3])
	T.eq(meshes.size(), 3, "three looks in a regiment of 60")
	T.ok(scales.size() > 5, "sizes differ")
	T.ok(mats.size() > 1 and mats.size() <= UnitRenderer.TINTS, "a few tints")
	r.free()


## Phase D Part 2 Task 6: each hero type has a model of its own (not the Captain's or a trooper's), one surface.
func test_every_hero_type_has_a_model() -> void:
	var n := 0
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].get("cls", "") != "hero" or k == "hero":
			continue
		n += 1
		T.eq(GameData.model_of(k), k, "%s is drawn with its own model" % k)
		T.ok(ResourceLoader.exists("res://assets/models/%s_ss.glb" % k), "%s has a single-surface model" % k)
	T.ok(n >= 5, "the five hero types were checked (%d)" % n)

