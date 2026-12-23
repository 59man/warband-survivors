extends RefCounted
## Phase 9 UI Task 4: an army is drawn as its hero's model (else its faction's base troop) with a men shield; the figure
## never shows smaller than MapView.FIGURE_MIN_PX on screen; each seen town has a plate with its name, garrison, wall and
## towers; the right-click hint shows on the plate of a hovered foe town.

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


func _map(c: Campaign) -> MapScreen:
	var m := MapScreen.new()
	vp.add_child(m)
	m.size = Vector2(1280, 800)
	m.open(c)
	return m


func _foe_town(c: Campaign) -> int:
	for i in c.state.cities.size():
		if c.state.cities[i].owner != c.state.current:
			return i
	return -1


func test_army_model_is_the_hero_else_the_base_troop() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var a: Dictionary = c.state.armies[0]
	if a.hero != "":
		T.eq(m._army_model(a), a.hero, "the hero's own model")
	var kind := c.faction_kind(a.faction)
	var heroless := a.duplicate()
	heroless.hero = ""
	T.eq(m._army_model(heroless), String(GameData.FACTIONS[kind].recruits[0][0]), "no hero: the faction's base troop")


func test_men_text_exact_for_own_rounded_for_foes() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var a: Dictionary = c.state.armies[0]
	var n := Regiments.men(a.regiments)
	T.eq(m._men_text(a, a.faction), str(n), "own army: the exact number")
	T.eq(m._men_text(a, a.faction + 1), "~%d" % m._rough(n), "a foe's: rounded as in the army panel, with a tilde")


func test_figure_never_below_min_px() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var id: int = c.state.armies[0].id
	for d in [60.0, 300.0, 1200.0]:
		m._rig.distance = d
		m._view.update_figures()
		T.ok(m._view.figure_px(id) >= MapView.FIGURE_MIN_PX - 1.0, "distance %s: figure %s px" % [d, m._view.figure_px(id)])


## An army the camera looks down on from right above keeps its size (its pole has no drawn length there, and it once grew into
## the camera: a banner over the whole screen, playtest 2026-12).
func test_a_figure_under_the_camera_does_not_grow() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var node := m._view.army_node(c.state.armies[0].id)
	m._rig.distance = 80.0
	var cam: Camera3D = m._rig.camera
	m._rig.focus += Vector2(node.global_position.x - cam.global_position.x, node.global_position.z - cam.global_position.z)
	m._view.update_figures()
	T.near((node.get_node("Figure") as Node3D).scale.x, 1.0, 0.01, "its own size")


## The wash of an army's reach lies on the land: every corner of it just above the land's corner.
func test_the_reach_follows_the_land() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var cells: Array[Vector2i] = []
	for x in c.grid.size.x:
		for y in c.grid.size.y:
			cells.append(Vector2i(x, y))
	m._view.show_reach(cells)
	var mi: MeshInstance3D = m._view._reach_root.get_child(0)
	var worst := 0.0
	for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		worst = maxf(worst, absf(v.y - MapView.REACH_LIFT - m._view.ground_height_at(Vector2(v.x, v.z))))
	T.ok(worst < 0.01, "at most %f m off the land" % worst)
	# each cell is cut along the same diagonal as the land, or the land shows through its middle
	var cuts := func(mesh: Mesh) -> Dictionary:
		var arr := mesh.surface_get_arrays(0)
		var out := { }
		for i in range(0, arr[Mesh.ARRAY_INDEX].size(), 3):
			var mid := Vector2.ZERO
			for k in 3:
				var v: Vector3 = arr[Mesh.ARRAY_VERTEX][arr[Mesh.ARRAY_INDEX][i + k]]
				mid += Vector2(v.x, v.z)
			out[(mid / 3.0).snapped(Vector2(0.1, 0.1))] = true
		return out
	var land: Dictionary = cuts.call(m._view.terrain.mesh)
	T.eq(cuts.call(mi.mesh).keys().filter(func(at: Vector2) -> bool: return not land.has(at)).size(), 0, "the wash's triangles are the land's")


func test_every_seen_town_has_a_plate() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var own := -1
	for i in c.state.cities.size():
		if c.state.cities[i].owner == c.state.current:
			own = i
			break
	var p := m.town_plate(own)
	T.ok(p != null, "own town has a plate")
	if p != null:
		T.eq(p._name.text, c.map().nodes[c.state.cities[own].node].city, "named for the town")


func test_plate_shows_the_siege_hint_on_a_hovered_foe_town() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var foe := _foe_town(c)
	var fc: Vector2i = c.state.cities[foe].cell
	c.state.armies[0].cell = fc + Vector2i(1, 0) # beside the town, so its fog lifts
	c.update_sight(c.state.current)
	m.select_army(c.state.armies[0].id)
	m.focus_on_cell(fc)
	var p := m.town_plate(foe)
	T.ok(p != null, "the foe town is seen")
	if p == null:
		return
	T.ok(p.hint_kind == "", "no hint before hovering")
	m.hover_at(m.screen_of(c.state.cities[foe].cell) - Vector2(0.0, MapScreen.TOP_H))
	T.ok(p.hint_kind == "siege", "hint on the hovered foe town")
	T.eq(p._hint_text.text, "siege" if p.has_wall else "attack", "a siege where a wall stands")
	p.show_town("Emberfall", Color.RED, "20", not p.has_wall, 0) # playtest round 3: a ladder and "siege" over an unwalled village
	p.set_hint("siege")
	T.eq(p._hint_text.text, "siege" if p.has_wall else "attack", "and the other way round")
	T.eq(p._hint.get_child(1).visible, p.has_wall, "the ladder goes with the wall")
	m.hover_at(Vector2(-50, -50))
	T.ok(p.hint_kind == "", "gone when the mouse leaves")


## Review fix: a refresh rebuilds the plates; the hovered town keeps its siege hint on the new plate.
func test_siege_hint_survives_a_refresh() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var foe := _foe_town(c)
	var fc: Vector2i = c.state.cities[foe].cell
	c.state.armies[0].cell = fc + Vector2i(1, 0)
	c.update_sight(c.state.current)
	m.select_army(c.state.armies[0].id)
	m.focus_on_cell(fc)
	m.hover_at(m.screen_of(fc) - Vector2(0.0, MapScreen.TOP_H))
	T.ok(m.town_plate(foe) != null and m.town_plate(foe).hint_kind == "siege", "hint before the refresh")
	m.refresh()
	var p := m.town_plate(foe)
	T.ok(p != null and p.hint_kind == "siege", "hint still on the rebuilt plate")
	m.selected = -1 # playtest round 3: with no army left to go there the hint stayed
	m.refresh()
	T.eq(m.town_plate(foe).hint_kind, "", "no army picked: no hint")


## A hound is low and long: scaled by its height it stood three times as large as a man, banner and all (2026-12).
func test_far_away_every_army_has_a_banner_of_one_size() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m._view.set_armies([
		{ id = 1, cell = Vector2i(10, 10), model = "spearman", men = 10 },
		{ id = 2, cell = Vector2i(12, 10), model = "war_hound", men = 10 },
	] as Array[Dictionary])
	var poles: Array[float] = []
	for id: int in [1, 2]:
		var f: Dictionary = m._view._figures[id]
		var pin: Node3D = f.node.get_child(f.node.get_child_count() - 1)
		poles.append(pin.scale.y / float(f.height))
	T.ok(is_equal_approx(poles[0], poles[1]), "banner to figure: %s" % [poles])
	T.ok(float(m._view._figures[2].height) > 0.5 * float(m._view._figures[1].height), "the hound counts by its length")


func test_a_towns_plate_leaves_room_for_the_army_in_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var city := c.state.city_at_cell(c.state.armies[0].cell)
	T.ok(city >= 0 and m._view.army_in_town(city), "the start army stands in its town")
	m._rig.zoom_by(100.0) # all the way out
	m._plates_cam = Transform3D()
	m._place_plates()
	var foot := m._rig.camera.unproject_position(m._view.town_foot(city)).y
	var p := m.town_plate(city)
	T.ok(p.position.y + p.size.y <= foot - 60.0 or p.position.y <= 0.0, "plate ends at %s, the town's foot is at %s" % [p.position.y + p.size.y, foot])


## Playtest round 3 (2026-12): the plate of a town lay over the number of the foe behind it.
func test_a_plate_keeps_clear_of_the_number_of_an_army_behind_its_town() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var city := c.state.city_at_cell(c.state.armies[0].cell)
	var home: Vector2i = c.state.cities[city].cell
	var covered := 0
	for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, -2), Vector2i(0, -2), Vector2i(-2, -3)]:
		c.state.armies[0].cell = home + d
		m.refresh()
		var p := m.town_plate(city)
		p.hang_at(m._rig.camera.unproject_position(m._view.town_top(city, "city")), 4.0)
		var plain := Rect2(p.position, p.size)
		m._plates_cam = Transform3D()
		m._place_plates()
		var numbers := m._view.shield_rects(m._rig.camera)
		T.ok(not numbers.is_empty() and numbers[0].size.x > 20.0 and numbers[0].size.x < 120.0, "a number on the screen: %s" % [numbers])
		covered += int(numbers.any(func(n: Rect2) -> bool: return n.intersects(plain)))
		if p.position.y > 0.0: # not pushed down by the top of the screen
			T.ok(not numbers.any(func(n: Rect2) -> bool: return n.intersects(Rect2(p.position, p.size))), "clear of it, the army at %s" % d)
	T.ok(covered > 0, "one of the places was a bad one")
