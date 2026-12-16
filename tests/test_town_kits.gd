extends RefCounted
## The town kits per faction (phase 8 Part 5 Task 1): every style has every piece of the Humans' kit at the same size
## (the sim and the siege code never change for a kit), and every faction's own building has a picture per level.

const STYLES := ["dead", "beasts", "cult"]
const PIECES := [
	"wall", "wall_broken", "gate", "gate_open", "gate_broken", "tower", "tower_broken", "keep", "door", "house",
	"barracks", "market", "range", "stable", "smithy", "farm", "sanctum", "workshop",
]
const SIZE_TOLERANCE := 0.05


func _mesh_size(path: String) -> Vector3:
	var scene := load(path) as PackedScene
	if scene == null:
		return Vector3.ZERO
	var root := scene.instantiate()
	var box := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		box = mi.mesh.get_aabb() if first else box.merge(mi.mesh.get_aabb())
		first = false
	root.free()
	return box.size


func test_every_style_has_every_piece_at_the_humans_size() -> void:
	for piece: String in PIECES:
		var base := _mesh_size("res://assets/models/city/%s.glb" % piece)
		T.ok(base != Vector3.ZERO, "the Humans' %s loads" % piece)
		for style: String in STYLES:
			var path := "res://assets/models/city/%s/%s.glb" % [style, piece]
			T.ok(ResourceLoader.exists(path), "%s exists" % path)
			var size := _mesh_size(path)
			T.ok(size != Vector3.ZERO, "%s loads with a mesh" % path)
			for axis in 3:
				T.ok(
					absf(size[axis] - base[axis]) <= base[axis] * SIZE_TOLERANCE,
					"%s/%s axis %d: %.2f against the Humans' %.2f" % [style, piece, axis, size[axis], base[axis]],
				)


## A faction's own building keys (not in the base set) and the shared keys it keeps.
func _own_and_shared(kind: String) -> Array:
	var own: Array[String] = []
	var shared: Array[String] = []
	var set: Dictionary = CampaignData.buildings_of(kind)
	for k: String in set:
		if CampaignData.BUILDINGS.has(k):
			shared.append(k)
		else:
			own.append(k)
	return [own, shared]


func test_every_own_building_has_a_picture_per_level() -> void:
	for kind: String in STYLES:
		var set: Dictionary = CampaignData.buildings_of(kind)
		var parts := _own_and_shared(kind)
		for k: String in parts[0]:
			for lv in range(set[k].levels.size() + 1):
				var path := "res://assets/ui/buildings/%s_%d.png" % [k, lv]
				T.ok(FileAccess.file_exists(path), "%s: %s" % [kind, path])
		for k: String in parts[1]:
			if kind == "beasts":
				continue
			for lv in range(set[k].levels.size() + 1):
				var path := "res://assets/ui/buildings/%s/%s_%d.png" % [kind, k, lv]
				T.ok(FileAccess.file_exists(path), "%s: %s" % [kind, path])
