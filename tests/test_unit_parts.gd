extends RefCounted
## Phase 10 Part 2 Task 1: every unit model carries part tags for the shader's clips. UV0 = (part id, 0), UV1 = (pivot
## height, pivot depth) in Godot axes; ids are BODY 0, LEG_L 1, LEG_R 2, ARM_L 3, ARM_R 4, mount legs 5 to 8, mount neck 9,
## engine arm 10, wheel 11 (tools/blender/units.py). Same mesh as before the tags: tests/unit_part_baseline.json holds the
## vertex count of every _ss.glb (variants too) taken before they were added.

const BASELINE := "res://tests/unit_part_baseline.json"
const MAN := [1, 2, 3, 4]
const MOUNT := [5, 6, 7, 8]

## Models that differ from the class default, with the exact part ids (besides body 0) they must have (reason beside each).
const EXACT := {
	# robed casters: the hem hides the legs, only the arms swing
	"pale_herald": [3, 4], "ash_prophet": [3, 4], "veil_mother": [3, 4], "shooter": [3, 4], "lamp_sister": [3, 4],
	"corpse_candle": [3, 4], "rot_cantor": [3, 4], "pyre_priest": [3, 4], "veiled_seer": [3, 4], "ember_mother": [3, 4],
	"fiend_caller": [3, 4], "horror_binder": [3, 4],
	# horned half-men: four horse legs and two arms, no human legs, no neck
	"centaur": [3, 4, 5, 6, 7, 8], "centaur_lancer": [3, 4, 5, 6, 7, 8], "centaur_bow": [3, 4, 5, 6, 7, 8],
	"stampede_lord": [3, 4, 5, 6, 7, 8], "brood_chief": [3, 4, 5, 6, 7, 8],
	# riderless beasts: four legs only (the charger is a horse with a neck and no rider)
	"ghoul_hound": [5, 6, 7, 8], "war_hound": [5, 6, 7, 8], "charger": [5, 6, 7, 8, 9],
	# engines: the throwing arm or the wheels, and the crew's legs and arms where it has a crew
	"mangonel": [1, 2, 3, 4, 10, 11], "bone_catapult": [1, 2, 3, 4, 10, 11],
	"ram": [1, 2, 3, 4, 10, 11], "martyr_ram": [1, 2, 3, 4, 10, 11], # the ram's beam on its chains is the engine arm
	# the rock thrower is a giant whose right arm is the engine arm (the boulder in its hand)
	"rock_thrower": [1, 2, 3, 10],
}
const HORSES := ["squire", "rider", "outrider", "knight", "barrow_rider", "doom_rider"]  # man on a horse: man parts + 5 to 9


## {count, ids, uv_ok, uv2_ok, integral, pivots_ok} of one single-surface model.
func _parts_of(path: String) -> Dictionary:
	var root: Node = (load(path) as PackedScene).instantiate()
	var stack: Array[Node] = [root]
	var mi: MeshInstance3D = null
	while not stack.is_empty() and mi == null:
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			mi = c
		stack.append_array(c.get_children())
	var a: Array = mi.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var box := mi.mesh.get_aabb().grow(0.01)
	var ids := {}
	var pivots_ok := true
	var integral := uv.size() > 0
	for i in uv.size():
		var id := int(round(uv[i].x))
		ids[id] = true
		if absf(uv[i].x - id) > 0.001 or absf(uv[i].y) > 0.001:
			integral = false
		if id != 0 and uv2.size() > i:
			if uv2[i].x < box.position.y or uv2[i].x > box.end.y or uv2[i].y < box.position.z or uv2[i].y > box.end.z:
				pivots_ok = false
	root.free()
	return {"count": n, "ids": ids, "uv_ok": uv.size() == n, "uv2_ok": uv2.size() == n, "integral": integral, "pivots_ok": pivots_ok}


## The part ids a unit's model must have: the class default unless EXACT names it.
func _required(key: String) -> Array:
	if EXACT.has(key):
		return EXACT[key]
	if GameData.UNITS[key].get("cls", "") == "cav":
		return MAN + MOUNT + ([9] if HORSES.has(key) else [])
	return MAN


func test_every_model_has_its_parts():
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("structure", false):
			continue
		var r := _parts_of("res://assets/models/%s_ss.glb" % GameData.model_of(key))
		var want := _required(key)
		for id: int in want:
			T.ok(r.ids.has(id), "%s has part %d" % [key, id])
		for id: int in r.ids:
			T.ok(id == 0 or want.has(id), "%s has no unexpected part %d" % [key, id])
		T.ok(r.ids.has(0), "%s keeps body vertices" % key)
		if u.get("engine", false) and u.get("missile", "") != "":
			T.ok(r.ids.has(10), "%s (engine with a missile) has the throwing arm part 10" % key)


func test_vertex_counts_and_tags_of_every_model_and_variant():
	var f := FileAccess.open(BASELINE, FileAccess.READ)
	T.ok(f != null, "baseline file exists")
	if f == null:
		return
	var base: Dictionary = JSON.parse_string(f.get_as_text())
	T.ok(base.size() >= 130, "baseline lists every model (%d)" % base.size())
	for name: String in base:
		var r := _parts_of("res://assets/models/%s_ss.glb" % name)
		T.eq(r.count, int(base[name]), "%s keeps its vertex count" % name)
		T.ok(r.uv_ok and r.uv2_ok, "%s has UV0 and UV2 for every vertex" % name)
		T.ok(r.integral, "%s part ids are whole numbers with v 0" % name)
		T.ok(r.pivots_ok, "%s pivots lie inside the model's box" % name)
		for id: int in r.ids:
			T.ok(id >= 0 and id <= 11, "%s part id %d is 0..11" % [name, id])
