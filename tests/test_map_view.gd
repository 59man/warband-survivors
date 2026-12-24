extends RefCounted
## MapView (view/map_view.gd, phase D Task 6): the 3D campaign map's terrain build, fog texture, picking and army walk.
## Needs the tree: picking uses a real Camera3D and walking uses a tween.

var tree: SceneTree
var grid: MapGrid
var view: MapView
var camera: Camera3D


func needs_tree() -> bool:
	return true


func setup() -> void:
	grid = MapGrid.of(MapGen.make(5, "large", 4))
	view = MapView.new()
	tree.root.add_child(view)
	view.build(grid)
	camera = Camera3D.new()
	view.add_child(camera)
	# A fixed, near top-down camera on cell (20, 15): a straight ray hits the terrain there and nothing occludes it.
	var c := Vector2i(20, 15)
	var p := grid.centre(c)
	camera.position = Vector3(p.x, 400.0, p.y)
	camera.look_at(Vector3(p.x, 0.0, p.y), Vector3(0.0, 0.0, -1.0))
	camera.current = true


func teardown() -> void:
	tree.root.remove_child(view)
	view.queue_free()


func test_build_large_under_time() -> void:
	var t := Time.get_ticks_usec()
	var v := MapView.new()
	tree.root.add_child(v)
	v.build(grid)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	print("MAPVIEW build large ms=%.1f" % ms)
	T.ok(ms < 1500.0, "a large grid builds under 1500 ms (%.1f ms)" % ms)
	v.free()


func test_pick_returns_cell_under_point() -> void:
	var c := Vector2i(20, 15)
	var p := grid.centre(c)
	var world := Vector3(p.x, view.ground_height(c), p.y)
	var screen := camera.unproject_position(world)
	var got := view.pick(screen)
	T.eq(got.cell, c, "the ray through the cell's centre returns the cell")


func test_fog_texture_matches() -> void:
	var n := grid.size.x * grid.size.y
	var seen := PackedByteArray()
	seen.resize(n)
	var sight := PackedByteArray()
	sight.resize(n)
	var seen_cell := Vector2i(5, 5)
	var sight_cell := Vector2i(6, 6)
	var dark_cell := Vector2i(7, 7)
	seen[grid.idx(seen_cell)] = 1
	seen[grid.idx(sight_cell)] = 1
	sight[grid.idx(sight_cell)] = 1
	view.set_fog(seen, sight)
	T.near(view.fog_image.get_pixel(seen_cell.x, seen_cell.y).r, 0.5, 0.01, "seen before is greyed")
	T.near(view.fog_image.get_pixel(sight_cell.x, sight_cell.y).r, 1.0, 0.01, "in sight is clear")
	T.near(view.fog_image.get_pixel(dark_cell.x, dark_cell.y).r, 0.0, 0.01, "never seen is dark")


func test_walk_ends_on_last_cell() -> void:
	var cells: Array[Vector2i] = [Vector2i(5, 5), Vector2i(6, 5), Vector2i(6, 6)]
	view.set_armies([{ id = 1, cell = cells[0], model = "spearman", colour = Color.RED, count = 10, selected = false }])
	view.walk(1, cells, 0.05)
	await view.walked
	var node := view.army_node(1)
	var p := grid.centre(cells[2])
	T.ok(node != null, "the army has a node")
	if node == null:
		return
	T.near(node.position.x, p.x, 0.01, "ends on the last cell x")
	T.near(node.position.z, p.y, 0.01, "ends on the last cell z")
	T.near(node.position.y, view.ground_height(cells[2]), 0.01, "at the ground height")


func test_rivers_kept_in_order() -> void:
	T.ok(not grid.rivers.is_empty(), "the grid keeps its rivers")
	for cells: Array in grid.rivers:
		for c: Vector2i in cells:
			T.ok(grid.has(c, MapGrid.RIVER), "every chain cell carries the RIVER flag")
		for i in range(1, cells.size()):
			var step: Vector2i = cells[i] - cells[i - 1]
			T.ok(absi(step.x) <= 1 and absi(step.y) <= 1, "chain neighbours are at most one cell apart")


func test_river_ribbon_smooth() -> void:
	var mesh := view.river_mesh()
	T.ok(mesh != null, "the map has a river ribbon")
	if mesh == null:
		return
	for s in mesh.get_surface_count():
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for i in range(0, verts.size() - 2, 2): # vertices alternate sides; i and i + 2 are the same side
			var jump := absf(verts[i].y - verts[i + 2].y)
			T.ok(jump <= 2.0, "no stair step between ribbon vertices (%.2f m)" % jump)


func test_props_read_fog() -> void:
	var n := grid.size.x * grid.size.y
	var seen := PackedByteArray()
	seen.resize(n)
	var sight := PackedByteArray()
	sight.resize(n)
	view.set_fog(seen, sight)
	var props := view.prop_materials()
	T.ok(not props.is_empty(), "the map has props that read the fog (trees, bridges, ford stones)")
	for m in props:
		T.eq((m as ShaderMaterial).get_shader_parameter(&"fog_texture"), view.fog_texture, "a prop reads the view's fog texture")


## Godot culls back faces and a front face winds clockwise seen from its front, so a ribbon seen from above has
## (v1 - v0) x (v2 - v0) pointing down. The first ribbon (2026-12-11) wound the other way and drew nothing.
func test_river_ribbon_faces_up() -> void:
	var mesh := view.river_mesh()
	T.ok(mesh != null, "the map has a river ribbon")
	if mesh == null:
		return
	for s in mesh.get_surface_count():
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var n := (verts[1] - verts[0]).cross(verts[2] - verts[0])
		T.ok(n.y < 0.0, "ribbon %d winds to face the camera above" % s)


## Phase D Part 2 Task 6: camps are drawn (more tents with strength, marks only when sized up), read the fog, and
## a second set replaces the first without piling materials into the fog list.
func test_camps_drawn_and_fogged() -> void:
	var a := Vector2i(10, 10)
	var b := Vector2i(14, 12)
	var camps: Array[Dictionary] = [{ id = 1, cell = a, strength = 3 }, { id = 2, cell = b, strength = 0 }]
	view.set_camps(camps)
	var root := view.get_node("Camps")
	T.eq(root.get_child_count(), 2, "one node per camp")
	var strong: Node3D = root.get_child(0)
	var weak: Node3D = root.get_child(1)
	T.ok(strong.get_child_count() > weak.get_child_count(), "a strong camp has more tents and marks than a weak one")
	var mat := (strong.get_child(0) as MeshInstance3D).material_override as ShaderMaterial
	T.ok(mat != null and view.fog_materials().has(mat), "the tents read the fog")
	T.eq(mat.get_shader_parameter(&"fog_texture"), view.fog_texture, "and have its texture")
	var before := view.fog_materials().size()
	view.set_camps(camps)
	T.eq(view.fog_materials().size(), before, "a second set does not pile materials up")
	T.eq(view.get_node("Camps").get_child_count(), 2, "and replaces the first")
	view.set_camps([] as Array[Dictionary])
	T.eq(view.get_node("Camps").get_child_count(), 0, "no camps, none drawn")



## Phase 10 Part 3 Task 4: one node per region that has rain, fog or a storm; clear regions get none; a repeat is free.
func test_weather_nodes_follow_the_regions() -> void:
	var side := CampaignData.WEATHER_REGION
	var n := grid.regions(side)
	var kinds := []
	kinds.resize(n.x * n.y)
	kinds.fill("clear")
	kinds[0] = "rain"
	kinds[1] = "fog"
	kinds[2] = "storm"
	view.set_weather(side, kinds)
	var root: Node = view.get_node("Weather")
	T.eq(root.get_child_count(), 3, "three regions with weather get a node each")
	T.ok(root.get_node("Region0").get_node_or_null("Streaks") != null, "rain falls")
	T.ok(root.get_node("Region1").get_node_or_null("Streaks") == null, "fog does not")
	T.ok(root.get_node("Region2").get_node_or_null("Streaks") != null, "a storm does")
	view.set_weather(side, kinds)
	T.ok(view.get_node("Weather") == root, "the same weather builds nothing again")
	kinds.fill("clear")
	view.set_weather(side, kinds)
	T.eq(view.get_node("Weather").get_child_count(), 0, "clear weather clears the nodes")


## Owner 2026-12-23: a diagonal road is one line, not a bead per cell.
func test_a_diagonal_road_does_not_break() -> void:
	var g := MapGrid.of(MapGen.make(5, "small", 2))
	g.flags.fill(0)
	for i in 4:
		g.flags[g.idx(Vector2i(4 + i, 4 + i))] = MapGrid.ROAD
	var v := MapView.new()
	v.grid = g
	var img := v._roads_image()
	for k in 13: # along the middle, from the first cell's centre to the last one's
		var at := (4.5 + k * 0.25) * MapView.ROAD_TEXELS
		T.ok(img.get_pixel(int(at), int(at)).r > 0.7, "road at step %d" % k)
	T.eq(img.get_pixel(int(6.5 * MapView.ROAD_TEXELS), int(4.5 * MapView.ROAD_TEXELS)).r, 0.0, "none beside it")
	v.free()


## Owner 2026-12-23 (note 26): three bridges side by side, sunk in the banks and none along the road. One for each crossing, on dry land at
## both ends, its deck over the water, and an army on the river stands on it.
func test_one_bridge_for_each_crossing_from_bank_to_bank() -> void:
	T.ok(view.bridges.size() > 0, "the map has bridges")
	var width := MapView.RIVER_WIDTH
	for i in view.bridges.size():
		var b: Dictionary = view.bridges[i]
		var middle: Vector2 = (b.from + b.to) * 0.5
		T.ok(b.from.distance_to(b.to) > width and b.from.distance_to(b.to) < 4.5 * CampaignData.MAP_CELL, "bridge %d is as long as the river is wide, and not much more" % i)
		for p: Vector2 in [b.from, b.to]:
			T.ok(view.ground_height_at(p) - view._land_height_at(p) < 0.5, "bridge %d ends on the ground" % i)
		T.ok(view.ground_height_at(middle) > view._land_height_at(middle) + 1.0, "bridge %d stands over the water" % i)
		for k in i:
			T.ok(middle.distance_to((view.bridges[k].from + view.bridges[k].to) * 0.5) > 1.5 * CampaignData.MAP_CELL, "bridges %d and %d are not side by side" % [k, i])
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y)
			if grid.has(c, MapGrid.RIVER) and grid.has(c, MapGrid.BRIDGE):
				var p := view.spot(c)
				T.ok(view.ground_height_at(p) > view._land_height_at(p), "an army on river cell %s stands on a deck" % c)
