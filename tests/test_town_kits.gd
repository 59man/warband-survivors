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


## Playtest round 3 (2026-12): the Cult's own buildings and the Dead's graveyard had no model, so a fought town had an empty
## plot nobody could walk on.
func test_every_building_of_a_town_has_a_model_in_a_battle() -> void:
	for kind: String in GameData.campaign_factions():
		if CampaignData.economy(kind).get("horde", false):
			continue # no towns
		var style := GameData.town_style(kind)
		for key: String in CampaignData.buildings_of(kind):
			if not CampaignData.needs_place(key, kind):
				continue
			var st := BattleSetup.new()
			st.sides.assign([{ }, { }])
			st.add_city(CityLayouts.TOWN, 1, 0, 0.0, 0, { key: 0 }, kind)
			var piece: String = st.blocks.filter(func(b: Dictionary) -> bool: return b.piece not in ["house", "keep"])[0].piece
			T.ok(
				ResourceLoader.exists("res://assets/models/city/%s/%s.glb" % [style, piece]) or ResourceLoader.exists("res://assets/models/city/%s.glb" % piece),
				"%s: %s stands as '%s'" % [kind, key, piece],
			)
			var view := CityView.new()
			view.setup(st.blocks, { }, PackedVector2Array(), kind)
			var place: Vector2 = CityLayouts.TOWN.places[0].size
			var foot: Vector3 = view._mesh_of(piece).get_aabb().size * view.piece_transforms(piece)[0].basis.get_scale()
			T.near(foot.x, place.x, 0.01, "%s fills its place, x" % key)
			T.near(foot.z, place.y, 0.01, "%s fills its place, z" % key)
			view.free()
