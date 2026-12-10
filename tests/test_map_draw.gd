extends RefCounted
## Drawing a generated map (phase 6 task 10): the map screen builds for the fixed map and every generated size, nodes
## inside the map rect, no two city labels overlapping, rivers and their crossings, drawn terrain features, and a map
## larger than the frame panning and zooming without ever showing the backdrop.

const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]

var tree: SceneTree
var vp: SubViewport


func needs_tree() -> bool:
	return true


func setup() -> void:
	Controls.ensure()
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 800)
	tree.root.add_child(vp)


func teardown() -> void:
	vp.free()


func _gen(size: String, map_seed: int) -> Campaign:
	return load("res://tests/gen_campaign.gd").campaign(map_seed, size, 2)


func _open(c: Campaign) -> MapScreen:
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800) # a map loose in a viewport has no size; in the scene its parent gives it one
	m.open(c)
	return m


func _rect(c: Campaign) -> Rect2:
	return c.map().get("rect", Rect2(0, 0, 1000, 600))


func test_the_screen_builds_for_every_map() -> void:
	var camps: Array[Campaign] = [Campaign.create(1)]
	for size: String in CampaignData.MAP_SIZES:
		for s in SEEDS.slice(0, 3):
			camps.append(_gen(size, s))
	for c in camps:
		var m := _open(c)
		var nodes: Array = c.map().nodes
		T.eq(m.node_buttons.size(), nodes.size(), "a button per node")
		for n in nodes.size():
			T.ok(_rect(c).has_point(nodes[n].pos), "node %d inside the map rect" % n)
		T.ok(m.is_inside_tree() and m.get_child_count() > 3, "the screen stands")


func test_city_labels_do_not_overlap() -> void:
	for size: String in CampaignData.MAP_SIZES:
		for s in SEEDS:
			var c := _gen(size, s)
			var m := _open(c)
			var plates: Array[Rect2] = []
			for ct in c.state.cities:
				plates.append(m.city_plate(ct.node, ct.buildings.get("keep", 1)))
			for i in plates.size():
				for j in range(i + 1, plates.size()):
					T.ok(
						not plates[i].intersects(plates[j]),
						"%s seed %d: labels of cities %d and %d overlap" % [size, s, i, j],
					)


func test_fixed_map_is_drawn_where_it_was() -> void:
	var m := _open(Campaign.create(1))
	T.eq(m.node_pos(0), Vector2(16, 68 + 73) + Vector2(150, 420) * 0.95, "node 0 at the old place")
	T.eq(m.node_pos(3), Vector2(16, 68 + 73) + Vector2(840, 470) * 0.95, "node 3 at the old place")
	T.eq(m.river_marks().size(), 2, "the hand-made map keeps its two river marks")
	T.eq(m.crossings().size(), 0, "and no crossing marks")


func test_rivers_and_crossings_come_from_the_map() -> void:
	for size: String in CampaignData.MAP_SIZES:
		for s in SEEDS.slice(0, 3):
			var c := _gen(size, s)
			var m := _open(c)
			var stops := 0
			for n in c.map().nodes:
				if n.ground == "river":
					stops += 1
			var marks: Array[Dictionary] = m.crossings()
			T.eq(marks.size(), stops, "%s seed %d: a mark on every river stop" % [size, s])
			T.eq(
				m.river_lines().size(),
				c.map().rivers.size(),
				"%s seed %d: every river is a line" % [size, s],
			)
			for k in marks:
				T.eq(
					k.bridge,
					(c.map().seed + k.node) % 2 == 0,
					"bridge or ford by (seed + node) % 2",
				)
				T.ok(
					(k.river as Vector2).is_normalized() and (k.road as Vector2).is_normalized(),
					"unit directions",
				)
				var line: PackedVector2Array = m.river_lines()[0]
				T.ok(line.size() > 3, "a river has points")


## Phase D Task 1: `map.features` is empty (kept for old readers); the drawings come from the land grid's own grounds.
func _ground_kind(ground: String) -> String:
	return { hills = "mountain", forest = "forest", marsh = "marsh" }.get(ground, "")


func test_features_are_drawn_from_the_maps_grounds() -> void:
	for size: String in CampaignData.MAP_SIZES:
		var c := _gen(size, 2)
		var m := _open(c)
		var kinds := { }
		for d in m.decoration():
			kinds[d.kind] = true
		T.ok(
			kinds.has("mountain") and kinds.has("forest") and kinds.has("marsh"),
			"%s: all three kinds drawn" % size,
		)
		for d in m.decoration():
			var ok := false
			for cell in c.grid.circle(c.grid.cell_of(d.map), d.map_radius / CampaignData.MAP_CELL):
				if _ground_kind(c.grid.ground_at(cell)) == d.kind:
					ok = true
					break
			T.ok(ok, "%s: a %s drawn only where the land is such" % [size, d.kind])
		for d in m.decoration():
			for n in c.map().nodes.size():
				T.ok(
					m.node_pos(n).distance_to(d.centre) >= d.radius,
					"%s: decoration clear of node %d" % [size, n],
				)


func test_a_large_map_pans_and_zooms_inside_the_frame() -> void:
	var c := _gen("large", 3)
	var m := _open(c)
	var frame := MapScreen.MAP_RECT
	var covers := func() -> bool:
		var r := Rect2(m.node_pos_at(Vector2.ZERO), _rect(c).size * m.view_zoom())
		return (
				r.position.x <= frame.position.x + 0.01 and r.position.y <= frame.position.y + 0.01 \
					and r.end.x >= frame.end.x - 0.01
			and r.end.y >= frame.end.y - 0.01
		)
	T.ok(covers.call(), "the map covers the frame when opened")
	var z0: float = m.view_zoom()
	m.pan_by(Vector2(5000, 5000))
	T.ok(covers.call(), "panned far right and down: still covers")
	m.pan_by(Vector2(-9000, -9000))
	T.ok(covers.call(), "panned far left and up: still covers")
	var p := m.node_pos(0)
	m.zoom_at(frame.get_center(), 1.5)
	T.ok(m.view_zoom() > z0, "zoomed in")
	T.ok(covers.call(), "zoomed in: covers")
	m.zoom_at(frame.get_center(), 0.01)
	T.ok(
		m.view_zoom() <= z0 + 0.0001 and m.view_zoom() >= frame.size.y / _rect(c).size.y - 0.0001,
		"zoom out stops at the whole map",
	)
	T.ok(covers.call(), "zoomed out: covers")
	m.zoom_at(frame.get_center(), 100.0)
	T.ok(m.view_zoom() <= MapScreen.ZOOM_MAX + 0.0001, "zoom in stops")
	T.ok(p != m.node_pos(0), "nodes moved")


func test_wheel_and_middle_drag_move_the_view() -> void:
	var c := _gen("large", 3)
	var m := _open(c)
	var e := InputEventMouseButton.new()
	e.position = MapScreen.MAP_RECT.get_center()
	e.global_position = e.position
	e.button_index = MOUSE_BUTTON_WHEEL_UP
	e.pressed = true
	vp.push_input(e, true)
	T.ok(m.view_zoom() > MapScreen.ZOOM_MIN, "the wheel zooms in")
	var z: float = m.view_zoom()
	var down := InputEventMouseButton.new()
	down.position = MapScreen.MAP_RECT.get_center()
	down.global_position = down.position
	down.button_index = MOUSE_BUTTON_MIDDLE
	down.pressed = true
	vp.push_input(down, true)
	var mv := InputEventMouseMotion.new()
	mv.position = down.position + Vector2(-60, -40)
	mv.global_position = mv.position
	mv.relative = Vector2(-60, -40)
	mv.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	var at := m.node_pos(0)
	vp.push_input(mv, true)
	T.near(m.view_zoom(), z, 0.0001, "a drag does not zoom")
	T.ok(m.node_pos(0) != at, "a middle drag pans")
	var up := down.duplicate()
	up.pressed = false
	vp.push_input(up, true)


func test_focus_on_a_far_node_brings_it_into_the_frame() -> void:
	var c := _gen("large", 3)
	var m := _open(c)
	for n in m.node_buttons.size():
		m.node_buttons[n].grab_focus()
		T.ok(MapScreen.MAP_RECT.has_point(m.node_pos(n)), "node %d is in the frame once it has the focus"
			% n)
