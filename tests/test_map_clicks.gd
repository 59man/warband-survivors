extends RefCounted
## Phase 6 Task 1 and phase D Task 7: on the 3D campaign map a left click on one of your armies selects it, a left click
## on the land shows the march and a second left click on the same spot marches, a left click on a foe army you can see
## orders an attack, a right click deselects and never marches, Esc deselects. Input goes through the viewport like real
## input; the click tests project a map cell to the screen with the camera (MapScreen.screen_of).

const SCREEN := Rect2(0, 0, 1280, 800)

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
	m.size = Vector2(SCREEN.size) # a map loose in a viewport has no size; in the scene its parent gives it one
	m.open(c)
	# The tests click to march: a whole turn's points and more, so a march reaches its place.
	for a: Dictionary in c.state.armies:
		if a.faction == c.state.current:
			a.points = CampaignData.ARMY_POINTS * 30.0
	return m


func _send(e: InputEvent) -> void:
	vp.push_input(e, true)


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.shift_pressed = shift
		e.position = pos
		e.global_position = pos
		_send(e)


## Brings map node `n` into the frame and returns its screen point.
func _at(m: MapScreen, n: int) -> Vector2:
	m.focus_node(n)
	return m.node_pos(n)


## A double click: a press and release twice, the second press carrying double_click.
func _double_click(pos: Vector2) -> void:
	for double in [false, true]:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.double_click = double
			e.position = pos
			e.global_position = pos
			_send(e)


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		_send(e)


## A cell `dist` cells from `from` (Chebyshev), inside the grid, with no city on it.
func _cell_near(c: Campaign, from: Vector2i, dist: int) -> Vector2i:
	for cell: Vector2i in c.grid.circle(from, float(dist) + 0.5):
		if c.grid.inside(cell) and maxi(absi(cell.x - from.x), absi(cell.y - from.y)) == dist:
			if c.state.city_at_cell(cell) < 0:
				return cell
	return from


func test_second_click_marches() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	var p := _at(m, 4)
	_click(p)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "the first click only shows the march")
	T.ok(not m.path_points().is_empty(), "the path is drawn")
	_click(p)
	T.eq(c.state.armies[0].cell, c.node_cell(4), "the second click on the same spot marches")


func test_left_click_on_an_own_army_selects_it() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_click(_at(m, 0))
	T.eq(m.selected, c.state.armies[0].id, "left click on the army's cell selects it")
	T.eq(c.state.armies[0].cell, c.node_cell(0), "and moves nothing")


func test_left_click_with_nothing_selected_marches_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var p := _at(m, 4)
	_click(p)
	_click(p)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "an unselected army stays")
	T.eq(m.selected, -1, "and nothing got selected")


func test_right_click_deselects_and_never_marches() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4), MOUSE_BUTTON_RIGHT)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "a right click on a place moves nothing")
	T.eq(m.selected, -1, "it deselects")
	m.selected = c.state.armies[0].id
	_click(Vector2(900, 700), MOUSE_BUTTON_RIGHT)
	T.eq(m.selected, -1, "a right click on empty map deselects")
	T.eq(c.state.armies[0].cell, c.node_cell(0), "still home")


func test_esc_deselects_and_a_left_click_on_empty_map_does_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(Vector2(900, 700))
	T.eq(m.selected, c.state.armies[0].id, "a left click on empty map keeps the selection")
	_key(KEY_ESCAPE)
	T.eq(m.selected, -1, "Esc deselects")


func test_left_click_march_guards() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	var p := _at(m, 4)
	_click(p)
	_click(p)
	T.eq(c.state.armies[0].cell, c.node_cell(4), "marched")
	var left: float = c.state.armies[0].points
	T.ok(m.playing(), "the walk is playing")
	_click(_at(m, 5))
	T.eq(c.state.armies[0].cell, c.node_cell(4), "a click during the walk moves nothing")
	T.eq(c.state.armies[0].points, left, "and costs nothing")
	_click(_at(m, 4))
	_click(_at(m, 4))
	T.eq(c.state.armies[0].points, left, "a click on the army's own cell costs nothing")
	m.selected = c.state.armies[0].id
	c.state.armies[0].points = 0.0
	var q := _at(m, 5)
	_click(q)
	_click(q)
	T.eq(c.state.armies[0].cell, c.node_cell(4), "no move with 0 moves left")


## Phase D Part 2 Task 2: every army has a hero, so a raised army (a lone hero) may march at once; the map moves it.
func test_a_hero_only_army_may_march() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var id := c.raise_army(0)
	var m := _map(c)
	m.select_army(id)
	m._move_selected(4)
	T.ok(c.state.armies[c.army_index(id)].cell != c.node_cell(0), "the lone hero marches")
	T.ok(not m._msg.text.contains("nobody"), "no 'nobody in it' reason any more: " + m._msg.text)


func test_a_pending_battle_blocks_a_left_click_march() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(5)
	c.add_army(1, 6, { swarm = 100 })
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(c.state.armies[0].id, 6) # the way a battle comes about: the march meets a hostile army
	T.ok(not c.state.pending_battle.is_empty(), "a battle is pending")
	var m := _map(c)
	m.selected = c.state.armies[0].id
	var cell: Vector2i = c.state.armies[0].cell
	var left: float = c.state.armies[0].points
	var p := _at(m, 4)
	_click(p)
	_click(p)
	T.eq(c.state.armies[0].cell, cell, "a left click marches nothing while a battle is pending")
	T.eq(c.state.armies[0].points, left, "and costs nothing")


## Again on the same cell: the next army there.
func test_click_cycles_armies_on_cell() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(5)
	var other: int = c.add_army(0, 5, { recruit = 20 })
	var m := _map(c)
	var p := _at(m, 5)
	_click(p)
	var first := m.selected
	T.ok(first == c.state.armies[0].id or first == other, "the first click selects one army there")
	_click(p)
	T.ok(m.selected != first, "the second click steps to the next")
	T.ok(m.selected == c.state.armies[0].id or m.selected == other, "it is one of the two")


## A foe army the viewer can see: a left click on it orders an attack.
func test_click_foe_attacks() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var cell := _cell_near(c, a0.cell, 5)
	var foe: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = cell, units = { spearman = 100 }, hero = "" })
	T.ok(c.sees_army(0, foe), "the viewer sees the foe")
	var m := _map(c)
	a0.points = 2.0 # not enough to reach: the attack order is kept
	m.select_army(a0.id)
	m.focus_on_cell(cell)
	_click(m.screen_of(cell))
	T.eq(c.state.armies[c.army_index(a0.id)].target_army, foe, "the click ordered an attack on the foe")


## A foe army outside the viewer's sight is not drawn and not clickable.
func test_unseen_army_not_clickable() -> void:
	var c := Campaign.create(1)
	var a0: Dictionary = c.state.armies[0]
	var cell := _cell_near(c, a0.cell, 14)
	var foe: int = c.state.next_army_id
	c.state.add_army({ faction = 1, cell = cell, units = { spearman = 100 }, hero = "" })
	T.ok(not c.sees_army(0, foe), "the viewer does not see the foe")
	var m := _map(c)
	m.select_army(a0.id)
	m.focus_on_cell(cell)
	_click(m.screen_of(cell))
	T.eq(m.selected, a0.id, "the click did not change the selection")
	T.eq(c.state.armies[c.army_index(a0.id)].target_army, -1, "and ordered no attack")


func test_a_left_click_on_another_own_armys_place_switches_the_selection() -> void:
	var c := Campaign.create(1)
	var other: int = c.add_army(0, 5, { recruit = 20 })
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 5))
	T.eq(m.selected, other, "the click selected the army standing there")
	T.eq(c.state.armies[0].cell, c.node_cell(0), "the first army did not march")
	T.eq(c.state.armies[c.army_index(other)].cell, c.node_cell(5), "nor the second")


func test_leaving_a_siege_by_left_click_asks_first() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(9)
	c.state.armies[0].points = CampaignData.ARMY_POINTS * 30.0
	c.move_to_node(0, 3) # Duskhallow: the army besieges it
	T.eq(c.besieged_city(0), 3, "the army besieges the town")
	var m := _map(c) # the march used the turn up; a new turn gives the points back
	m.selected = 0
	var p := _at(m, 9)
	_click(p)
	_click(p)
	T.ok(m._confirm.is_open, "a left click on another place asks before leaving the siege")
	T.eq(c.state.armies[0].cell, c.node_cell(3), "nothing moved yet")
	m._confirm.no.pressed.emit()
	T.eq(c.state.armies[0].cell, c.node_cell(3), "No keeps the siege")
	_click(p)
	_click(p)
	m._confirm.yes.pressed.emit()
	T.eq(c.state.armies[0].cell, c.node_cell(9), "Leave marches")


## The first press of a double click on an own city must not march the army (a march spends the move and cannot be
## undone). A plain left click on an own city only says how; Shift + left click marches into it.
func test_double_click_on_an_own_city_opens_it_without_marching() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(4)
	var m := _map(c)
	var opened := []
	m.city_opened.connect(opened.append)
	m.selected = c.state.armies[0].id
	var left: float = c.state.armies[0].points
	var p := _at(m, 0) # Harrowgate, the human's own city
	_double_click(p)
	T.eq(opened, [0], "the double click opened the city")
	T.eq(c.state.armies[0].cell, c.node_cell(4), "and the army did not march")
	T.eq(c.state.armies[0].points, left, "no move spent")
	_click(p, MOUSE_BUTTON_LEFT, true)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "Shift + left click marches into an own city")


## A click during a playback skips to the end.
func test_playback_skip() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	var a0: Dictionary = c.state.armies[0]
	var to := _cell_near(c, a0.cell, 3)
	m.play([{ army = a0.id, faction = 0, cells = [a0.cell, to], end = "" }])
	T.ok(m.playing(), "the playback runs")
	m.skip_playback()
	T.ok(not m.playing(), "skip ends it")
