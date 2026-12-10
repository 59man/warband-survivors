extends RefCounted
## Phase 6 Task 1 (owner: left click selects and marches, right click unselects): on the campaign map a left click on an
## army selects it, a left click on a place with an army selected marches there, a right click anywhere or Esc deselects
## and a right click never marches. The pad keeps A (march) and B (deselect). Input goes through the viewport like real input.

const SCREEN := Rect2(0, 0, 1280, 800)
const EMPTY := Vector2(900, 700) # inside the map, on no place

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
	# The tests click to march: a whole turn's points and more, so a march reaches its place (a cell path is longer
	# than the old two road steps).
	for a: Dictionary in c.state.armies:
		if a.faction == c.state.current:
			a.points = CampaignData.ARMY_POINTS * 30.0
	return m


func _send(e: InputEvent) -> void:
	vp.push_input(e, true)


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = pos
		e.global_position = pos
		_send(e)


func _at(m: MapScreen, n: int) -> Vector2:
	return m.node_buttons[n].get_global_rect().get_center()


func _key(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		_send(e)


func test_left_click_on_a_place_marches_the_selected_army_and_the_path_follows_the_pointer() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	m.node_buttons[4].mouse_entered.emit()
	T.ok(not m.path_points().is_empty(), "the path is drawn while the pointer is over a place")
	_click(_at(m, 4))
	T.eq(c.state.armies[0].cell, c.node_cell(4), "left click marched the army")


func test_left_click_on_a_banner_selects_and_on_an_own_army_place_selects() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_click(_at(m, 0))
	T.eq(m.selected, c.state.armies[0].id, "left click on the army's place selects the army")
	T.eq(c.state.armies[0].cell, c.node_cell(0), "and moves nothing")
	m.selected = -1
	_click(m.army_pin(c.state.armies[0].id).get_global_rect().get_center())
	T.eq(m.selected, c.state.armies[0].id, "a click on the banner selects it")


func test_left_click_with_nothing_selected_marches_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_click(_at(m, 4))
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
	_click(EMPTY, MOUSE_BUTTON_RIGHT)
	T.eq(m.selected, -1, "a right click on empty map deselects")
	m.selected = c.state.armies[0].id
	_click(m.army_pin(c.state.armies[0].id).get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	T.eq(m.selected, -1, "a right click on the banner deselects")
	T.eq(c.state.armies[0].cell, c.node_cell(0), "still home")


func test_esc_deselects_and_a_left_click_on_empty_map_does_nothing() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(EMPTY)
	T.eq(m.selected, c.state.armies[0].id, "a left click on empty map keeps the selection")
	_key(KEY_ESCAPE)
	T.eq(m.selected, -1, "Esc deselects")


func test_left_click_march_guards() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	m.selected = c.state.armies[0].id
	_click(_at(m, 4))
	T.eq(c.state.armies[0].cell, c.node_cell(4), "marched")
	var left: float = c.state.armies[0].points
	T.ok(not m._glide.is_empty(), "the pin is gliding")
	_click(_at(m, 5))
	T.eq(c.state.armies[0].cell, c.node_cell(4), "a left click while the march glides moves nothing")
	T.eq(c.state.armies[0].points, left, "and costs nothing")
	m._glide.clear()
	_click(_at(m, 4))
	T.eq(c.state.armies[0].points, left, "a left click on the army's own place costs nothing")
	m.selected = c.state.armies[0].id
	c.state.armies[0].points = 0.0
	_click(_at(m, 5))
	T.eq(c.state.armies[0].cell, c.node_cell(4), "no move with 0 moves left")


func test_the_pad_still_marches_with_a_and_b_deselects() -> void:
	var c := Campaign.create(1)
	var m := _map(c)
	_key(KEY_ENTER) # A on Harrowgate selects its army
	T.eq(m.selected, c.state.armies[0].id, "A selects")
	m.node_buttons[5].grab_focus()
	_key(KEY_ENTER)
	T.eq(c.state.armies[0].cell, c.node_cell(5), "A on a place marches the selected army")
	m.selected = c.state.armies[0].id
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_B
	e.pressed = true
	_send(e)
	T.eq(m.selected, -1, "B deselects")


func test_empty_army_says_why_it_cannot_march() -> void:
	var c := Campaign.create(1)
	c.state.factions[0].gold = 1000
	var id := c.raise_army(0)
	var m := _map(c)
	m.army_pin(id).pressed.emit()
	m._move_selected(4)
	T.eq(c.state.armies[c.army_index(id)].cell, c.node_cell(0), "it stays")
	T.ok("nobody" in m._msg.text, "the map says why: " + m._msg.text)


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
	_click(_at(m, 4))
	T.eq(c.state.armies[0].cell, cell, "a left click marches nothing while a battle is pending")
	T.eq(c.state.armies[0].points, left, "and costs nothing")


func test_a_crowded_pin_steps_through_its_armies_on_each_click() -> void:
	var c := Campaign.create(1)
	var ids: Array[int] = [c.state.armies[0].id]
	for i in MapScreen.RING_MAX: # one more than RING_MAX: they share one pin
		ids.append(c.add_army(0, 0, { recruit = 10 + i }))
	var m := _map(c)
	T.ok(m.stack_count(ids[0]) > 1, "the armies share a pin")
	var seen := { }
	var last := -1
	for i in ids.size():
		_click(m.army_pin(ids[0]).get_global_rect().get_center())
		T.ok(m.selected in ids, "a click on the shared pin selects one of its armies")
		T.ok(m.selected != last, "each click steps to another army")
		last = m.selected
		seen[m.selected] = true
	T.eq(seen.size(), ids.size(), "after one click per army every army has been selected")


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
	_click(_at(m, 9))
	T.ok(m._confirm.is_open, "a left click on another place asks before leaving the siege")
	T.eq(c.state.armies[0].cell, c.node_cell(3), "nothing moved yet")
	m._confirm.no.pressed.emit()
	T.eq(c.state.armies[0].cell, c.node_cell(3), "No keeps the siege")
	_click(_at(m, 9))
	m._confirm.yes.pressed.emit()
	T.eq(c.state.armies[0].cell, c.node_cell(9), "Leave marches")


## Part 1 review: the first press of a double click on an own city must not march the army (a march spends the move and
## cannot be undone). A plain left click on an own city only says how; Shift + left click marches into it.
func test_double_click_on_an_own_city_opens_it_without_marching() -> void:
	var c := Campaign.create(1)
	c.state.armies[0].cell = c.node_cell(4)
	var m := _map(c)
	var opened := []
	m.city_opened.connect(opened.append)
	m.selected = c.state.armies[0].id
	var left: float = c.state.armies[0].points
	var p := _at(m, 0) # Harrowgate, the human's own city
	for double in [false, true]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = p
		e.global_position = p
		e.double_click = double
		_send(e)
	T.eq(opened, [0], "the double click opened the city")
	T.eq(c.state.armies[0].cell, c.node_cell(4), "and the army did not march")
	T.eq(c.state.armies[0].points, left, "no move spent")
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.shift_pressed = true
	e.position = p
	e.global_position = p
	_send(e)
	T.eq(c.state.armies[0].cell, c.node_cell(0), "Shift + left click marches into an own city")
