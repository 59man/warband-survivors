extends RefCounted
## Towns drawn in their owner's style (phase 8 Part 5 Task 2): the map's keep by owner, the siege view's kit, the town screen's pictures.

var tree: SceneTree
var grid: MapGrid
var view: MapView


func needs_tree() -> bool:
	return true


func setup() -> void:
	grid = MapGrid.of(MapGen.make(5, "large", 4))
	view = MapView.new()
	tree.root.add_child(view)
	view.build(grid)


func teardown() -> void:
	tree.root.remove_child(view)
	view.queue_free()


func _town(style: String, ruin := false) -> Dictionary:
	return { city = 0, cell = Vector2i(10, 10), size = "town", colour = Color.RED, name = "T", style = style, ruin = ruin }


## The mesh of the keep standing on the map for city 0 (null: nothing but a ruin or no keep).
func _drawn() -> Mesh:
	var root: Node3D = view.find_child("Towns", false, false).get_child(0)
	for n in root.get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).mesh.get_aabb().size.y > 5.0:
			return (n as MeshInstance3D).mesh
	return null


func test_owner_change_redraws() -> void:
	for style: String in ["", "dead", "beasts", "cult"]:
		view.set_towns([_town(style)] as Array[Dictionary])
		T.ok(_drawn() == view._city_mesh("keep", style), "a '%s' town draws that style's keep" % style)
	T.ok(view._city_mesh("keep", "dead") != view._city_mesh("keep", ""), "the Dead's keep is not the Humans'")
	view.set_towns([_town("dead")] as Array[Dictionary])
	view.set_towns([_town("cult")] as Array[Dictionary])
	T.ok(_drawn() == view._city_mesh("keep", "cult"), "a town that changed owner shows its new owner's keep")


func test_neutral_and_ruin_use_base() -> void:
	T.eq(GameData.town_style(""), "", "no faction, the base kit")
	T.eq(GameData.town_style("humans"), "", "the Humans use the base kit")
	T.eq(GameData.town_style("nonsense"), "", "an unknown kind uses the base kit")
	for k: String in ["dead", "beasts", "cult"]:
		T.eq(GameData.town_style(k), k, "%s has its own kit" % k)
	view.set_towns([_town("")] as Array[Dictionary])
	T.ok(_drawn() == view._city_mesh("keep"), "a neutral town draws the base keep")
	view.set_towns([_town("dead", true)] as Array[Dictionary])
	T.ok(_drawn() == null, "a ruin draws no keep, whatever its former owner")


func test_picture_fallback() -> void:
	T.ok(CityScreen.picture("barracks", 1, "dead") != CityScreen.picture("barracks", 1, "humans"), "the Dead's barracks has its own picture")
	T.ok(CityScreen.picture("barracks", 1, "dead").atlas.resource_path.contains("/dead/"), "it comes from the style folder")
	var own := CityScreen.picture("graveyard", 1, "dead")
	T.ok(own != null and not own.atlas.resource_path.contains("/dead/"), "the Dead's own building has no style copy: the base folder's picture")
	T.ok(CityScreen.picture("den", 1, "beasts") != null, "a faction's own building loads")
	T.ok(CityScreen.picture("market", 99, "cult").atlas.resource_path.contains("market_%d" % CampaignData.building("cult", "market").levels.size()), "a level above the highest shows the highest")


func test_siege_view_uses_the_defenders_kit() -> void:
	var blocks: Array[Dictionary] = [{ rect = Rect2(0, 0, 20, 20), piece = "keep" }]
	var meshes := { }
	for kind: String in ["humans", "dead", "beasts", "cult"]:
		var cv := CityView.new()
		cv.setup(blocks, { }, PackedVector2Array(), kind)
		meshes[kind] = cv._mesh_of("keep")
		cv.free()
	T.ok(meshes.humans != meshes.dead and meshes.dead != meshes.beasts and meshes.beasts != meshes.cult, "each kind's siege keep is its own model")
