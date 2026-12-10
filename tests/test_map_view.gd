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
